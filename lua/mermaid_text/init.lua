---@brief Mermaid diagrams as text: the source of a diagram in, the lines of a Unicode drawing
--- out. `render()` finds the diagram's type from its first word, parses it, lays it out and
--- draws it, all in Lua and at once, and remembers the result until the text changes. A diagram of
--- a type this package does not draw, or one it cannot parse, gives an error instead
--- (lua/mermaid_text/errors.lua). A diagram type is a module that declares its keywords, its limits and
--- how it is drawn, with a parser and a layout (lua/mermaid_text/types/, listed in TYPES). The canvas
--- (lua/mermaid_text/canvas.lua) and the reading of labels (lua/mermaid_text/text.lua) are shared.
--- Nothing here touches a buffer: the host shows the drawing.

local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local M = {}

---A diagram type this package draws.
---@class mermaid_text.Type
---@field name string also its key in `opts.limits`
---@field keywords string[] the words a diagram of the type starts with
---@field limits table<string, integer> its size limits by name, with their defaults; a host overrides them per call
---@field draw fun(lines: string[], measure: mermaid_text.Measure, limits: table<string, integer>): mermaid_text.Canvas|nil, mermaid_text.Error|nil the canvas, or nil and why there is none

---A drawn diagram.
---@class mermaid_text.Diagram
---@field lines string[] its rows as text
---@field chunks mermaid_text.canvas.Chunk[][] its rows as runs of one kind, for highlighting
---@field width integer screen columns of its widest row
---@field height integer the number of rows

---What a host may choose for a call of `render()`.
---@class mermaid_text.Options
---@field measure? mermaid_text.Measure how to measure text; default `mermaid_text.measure`
---@field limits? table<string, table<string, integer>> size limits by the name of a type and of a limit; default the type's own

---What is remembered of a diagram's text: the drawing, or why there is none, the functions that
---measured it and the limits it was held to. A call with other ones draws the text anew.
---@class mermaid_text.Entry
---@field diagram? mermaid_text.Diagram
---@field err? mermaid_text.Error
---@field chars? fun(text: string): string[]
---@field width? fun(text: string): integer
---@field limits? table<string, table<string, integer>>

---The diagram types this package draws.
---@type mermaid_text.Type[]
M.TYPES = {
  require("mermaid_text.types.flowchart"),
  require("mermaid_text.types.sequence"),
}

---Texts remembered before the cache is emptied. An edited diagram is a new text on every
---redraw, so the cache must not grow with them.
M.CACHE_SIZE = 64

---@type table<string, mermaid_text.Entry>
local cache = {}
local cached = 0
---What the width of the text in the cached drawings depended on (`cell_env()`).
---@type string|nil
local cached_env
local stats = { hits = 0, misses = 0 }

---What the number of screen cells a character takes depends on, as one string: 'ambiwidth', 'emoji'
---and setcellwidths(). Neovim has no event for the last one.
---@return string
local function cell_env()
  return table.concat({ vim.o.ambiwidth, tostring(vim.o.emoji), vim.json.encode(vim.fn.getcellwidths()) }, "|")
end

---The type of the diagram `lines`, by its first word: of the first line that is not blank and not a
---`%%` comment. No-break spaces around a line are white space, as they are to the parser of
---sequence diagrams.
---@param lines string[]
---@param measure mermaid_text.Measure
---@return mermaid_text.Type|nil
---@return mermaid_text.Error|nil err
local function type_of(lines, measure)
  local Text = require("mermaid_text.text")
  for lnum, line in ipairs(lines) do
    local text = Text.trim(line)
    if text ~= "" and not util.starts_with(text, "%%") then
      local word = text:match("^[^%s;]+")
      if not word then
        return nil, errors.at_line(errors.syntax(('cannot parse "%s"'):format(Text.clip(text, measure))), lnum)
      end
      if word == "---" then
        return nil, errors.at_line(errors.unsupported("front matter is not supported yet"), lnum)
      end
      for _, kind in ipairs(M.TYPES) do
        if util.contains(kind.keywords, word) then
          return kind
        end
      end
      return nil, errors.unsupported(('"%s" is not supported'):format(Text.clip(word, measure)))
    end
  end
  return nil, errors.syntax("the diagram is empty")
end

---`measure`, with each width it gives remembered. A drawing asks for the width of a line several times and
---of a character for each of its cells, and measuring in Lua is slow. Made anew for every drawing, so
---no width outlasts it.
---@param measure mermaid_text.Measure
---@return mermaid_text.Measure
local function remembering(measure)
  ---@type table<string, integer>
  local widths = {}
  return {
    chars = measure.chars,
    width = function(text)
      local width = widths[text]
      if not width then
        width = measure.width(text)
        widths[text] = width
      end
      return width
    end,
  }
end

---Draw the diagram `text`, without the cache.
---@param text string
---@param measure mermaid_text.Measure
---@param limits table<string, table<string, integer>> of every type
---@return mermaid_text.Entry
local function build(text, measure, limits)
  local lines = util.split(text, "\n")
  local kind, type_err = type_of(lines, measure)
  if not kind then
    return { err = type_err }
  end
  local canvas, err = kind.draw(lines, measure, limits[kind.name])
  if not canvas then
    return { err = err or errors.internal("cannot draw the diagram", kind.name .. ": no drawing and no error") }
  end
  local chunks = canvas:chunks()
  return {
    diagram = { lines = canvas:lines(chunks), chunks = chunks, width = canvas:width(), height = canvas:height() },
  }
end

---`build()`, with an error thrown in it as an `internal` one: a bug in a parser or a layout must not take
---the rest of the host's rendering with it.
---@param text string
---@param measure mermaid_text.Measure
---@param limits table<string, table<string, integer>> of every type
---@return mermaid_text.Entry
local function safe_build(text, measure, limits)
  local ok, result = xpcall(function()
    return build(text, remembering(measure), limits)
  end, function(thrown)
    return debug.traceback(tostring(thrown))
  end)
  if ok then
    return result --[[@as mermaid_text.Entry]]
  end
  return { err = errors.internal("cannot draw the diagram", tostring(result)) }
end

---Why no diagram can be drawn at all now, or nil when one can: the glyphs of a drawing must take
---one screen cell each. Asked on every call, as the answer may change with an option of the host.
---@param measure mermaid_text.Measure
---@return mermaid_text.Error|nil
local function unfit(measure)
  if require("mermaid_text.canvas").single_width(measure) then
    return nil
  end
  return errors.glyph_width("needs single-width box characters")
end

---The measure `opts` asks for. One that is not complete is a mistake in the host's code, not in a
---diagram: an error, thrown where the host called `render()`.
---@param opts mermaid_text.Options|nil
---@return mermaid_text.Measure
local function measure_of(opts)
  local measure = opts and opts.measure
  if measure == nil then
    return require("mermaid_text.measure")
  end
  if type(measure) ~= "table" then
    error("mermaid_text: opts.measure must be a table with the functions chars and width", 3)
  end
  for _, name in ipairs({ "chars", "width" }) do
    if type(measure[name]) ~= "function" then
      error(("mermaid_text: opts.measure.%s must be a function"):format(name), 3)
    end
  end
  return measure
end

---The limits in force for a call: those of every type, by its name, with the ones `opts` overrides.
---A name no type declares and a value that is no limit are mistakes in the host's code, thrown as
---`measure_of()` does.
---@param opts mermaid_text.Options|nil
---@return table<string, table<string, integer>>
local function limits_of(opts)
  ---@type table<string, table<string, integer>>
  local limits = {}
  for _, kind in ipairs(M.TYPES) do
    limits[kind.name] = {}
    for name, default in pairs(kind.limits) do
      limits[kind.name][name] = default
    end
  end
  local overrides = opts and opts.limits
  if overrides == nil then
    return limits
  end
  if type(overrides) ~= "table" then
    error("mermaid_text: opts.limits must be a table of limits by diagram type", 3)
  end
  for type_name, by_name in pairs(overrides) do
    local known = limits[type_name]
    if not known then
      error(("mermaid_text: opts.limits.%s: no such diagram type"):format(tostring(type_name)), 3)
    end
    if type(by_name) ~= "table" then
      error(("mermaid_text: opts.limits.%s must be a table of limits by name"):format(type_name), 3)
    end
    for name, value in pairs(by_name) do
      if not known[name] then
        error(("mermaid_text: opts.limits.%s.%s: no such limit"):format(type_name, tostring(name)), 3)
      end
      -- NaN and infinity are no integers either.
      if type(value) ~= "number" or value < 1 or value % 1 ~= 0 then
        local shown = type(value) == "string" and ('"%s"'):format(value) or tostring(value)
        error(("mermaid_text: opts.limits.%s.%s must be a positive integer, not %s"):format(type_name, name, shown), 3)
      end
      known[name] = value
    end
  end
  return limits
end

---Whether two results of `limits_of()` are the same limits.
---@param a table<string, table<string, integer>>
---@param b table<string, table<string, integer>>
---@return boolean
local function same_limits(a, b)
  for type_name, by_name in pairs(a) do
    for name, value in pairs(by_name) do
      if b[type_name][name] ~= value then
        return false
      end
    end
  end
  return true
end

---Draw a Mermaid diagram as text. A bad diagram gives an error, returned and never thrown; an
---`opts.measure` without both of its functions, and an unknown name or a bad value in `opts.limits`,
---throw one. The result, an error included, is cached by `text`, for the functions that measured it
---and the limits: a host that passes the same functions on every call, not new closures, gets the
---cached drawing. The cache is dropped when the widths of characters change in Neovim
---('emoji', setcellwidths()): a drawing is laid out by them. No diagram is drawn while the measure
---gives a box-drawing character another width than one cell. The default measure never does: it does not
---know Neovim's 'ambiwidth' and setcellwidths().
---@param text string the diagram's source, its lines joined by "\n"
---@param opts? mermaid_text.Options
---@return mermaid_text.Diagram|nil diagram the same table for the same text, measure and limits, while it is cached
---@return mermaid_text.Error|nil err why there is no diagram
function M.render(text, opts)
  local measure = measure_of(opts)
  local limits = limits_of(opts)
  local width_err = unfit(measure)
  if width_err then
    return nil, width_err
  end
  local env = cell_env()
  if env ~= cached_env then
    cache, cached, cached_env = {}, 0, env
  end
  local entry = cache[text]
  if entry and entry.chars == measure.chars and entry.width == measure.width and same_limits(entry.limits, limits) then
    stats.hits = stats.hits + 1
  else
    stats.misses = stats.misses + 1
    if not entry then
      if cached >= M.CACHE_SIZE then
        cache, cached = {}, 0
      end
      cached = cached + 1
    end
    entry = safe_build(text, measure, limits)
    entry.chars, entry.width, entry.limits = measure.chars, measure.width, limits
    cache[text] = entry
  end
  return entry.diagram, entry.err
end

---How often `render()` found its text in the cache, and how often it did not, since `reset()`.
---@return { hits: integer, misses: integer }
function M.stats()
  return { hits = stats.hits, misses = stats.misses }
end

---Forget every cached diagram and the counts of `stats()`.
function M.reset()
  cache, cached = {}, 0
  stats = { hits = 0, misses = 0 }
end

return M
