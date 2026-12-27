---@brief Mermaid diagrams as text: the source of a diagram in, the lines of a Unicode drawing
--- out. `render()` reads the source (lua/mermaid_text/source.lua), finds the diagram's type from its first
--- word, parses it, lays it out and draws it, all in Lua and at once, and keeps nothing between calls. A diagram of
--- a type this package does not draw, or one it cannot parse, gives an error instead
--- (lua/mermaid_text/errors.lua). A diagram type is a module that declares its keywords, its limits and
--- how it is drawn, with a parser and a layout (lua/mermaid_text/types/, listed in TYPES): CONTRIBUTING.md
--- says how to add one. The reading of the source, the canvas
--- (lua/mermaid_text/canvas.lua) and the reading of labels (lua/mermaid_text/text.lua) are shared.
--- Nothing here touches a buffer: the host shows the drawing.

local Source = require("mermaid_text.source")
local errors = require("mermaid_text.errors")

local M = {}

---A diagram type this package draws.
---@class mermaid_text.Type
---@field name string also its key in `opts.limits`
---@field keywords string[] the words a diagram of the type starts with; each is read with `-beta` after it too
---@field limits table<string, integer> its size limits by name, with their defaults; a host overrides them per call
---@field draw fun(source: mermaid_text.Source, measure: mermaid_text.Measure, limits: table<string, integer>, width: integer): mermaid_text.Canvas|nil, mermaid_text.Error|nil the canvas, or nil and why there is none. Only a scaled type reads `width`, the cells its drawing never exceeds

---A drawn diagram.
---@class mermaid_text.Diagram
---@field lines string[] its rows as text
---@field chunks mermaid_text.canvas.Chunk[][] its rows as runs of one kind, for highlighting
---@field width integer screen columns of its widest row
---@field height integer the number of rows

---What a host may choose for a call of `render()`.
---@class mermaid_text.Options
---@field measure? mermaid_text.Measure how to measure text; default `mermaid_text.measure`
---@field width? integer the cells the drawing of a scaled type may take; the other types ignore it; default 80
---@field limits? table<string, table<string, integer>> size limits by the name of a type and of a limit; default the type's own

---The width that the drawings of scaled types may take, unless the host asks for another.
local DEFAULT_WIDTH = 80

---The diagram types this package draws.
---@type mermaid_text.Type[]
M.TYPES = {
  -- In parentheses: Lua 5.4's require() returns the path of the module's file too.
  (require("mermaid_text.types.flowchart")),
  (require("mermaid_text.types.sequence")),
  (require("mermaid_text.types.state")),
  (require("mermaid_text.types.class")),
  (require("mermaid_text.types.requirement")),
  (require("mermaid_text.types.swimlane")),
  (require("mermaid_text.types.er")),
  (require("mermaid_text.types.agentflow")),
  (require("mermaid_text.types.c4")),
  (require("mermaid_text.types.architecture")),
  (require("mermaid_text.types.usecase")),
  (require("mermaid_text.types.block")),
  (require("mermaid_text.types.treeview")),
  (require("mermaid_text.types.mindmap")),
  (require("mermaid_text.types.kanban")),
  (require("mermaid_text.types.gitgraph")),
  (require("mermaid_text.types.packet")),
  (require("mermaid_text.types.cynefin")),
  (require("mermaid_text.types.ishikawa")),
  (require("mermaid_text.types.timeline")),
  (require("mermaid_text.types.journey")),
  (require("mermaid_text.types.json")),
  (require("mermaid_text.types.yaml")),
  (require("mermaid_text.types.eventmodeling")),
  (require("mermaid_text.types.railroad")),
  (require("mermaid_text.types.zenuml")),
  (require("mermaid_text.types.pie")),
  (require("mermaid_text.types.gantt")),
  (require("mermaid_text.types.quadrant")),
  (require("mermaid_text.types.xychart")),
  (require("mermaid_text.types.radar")),
  (require("mermaid_text.types.wardley")),
  (require("mermaid_text.types.treemap")),
  (require("mermaid_text.types.venn")),
  (require("mermaid_text.types.sankey")),
}

---The type of a diagram that starts with `word`.
---@param word string
---@return mermaid_text.Type|nil
local function type_of(word)
  for _, kind in ipairs(M.TYPES) do
    if Source.is_keyword(word, kind.keywords) then
      return kind
    end
  end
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

---The error of a drawing whose glyphs would not take one screen cell each.
---@return mermaid_text.Error
local function wide_glyphs()
  return errors.glyph_width("needs single-width box characters")
end

---Draw the diagram `text`. An error in a parser or a layout is thrown.
---@param text string
---@param measure mermaid_text.Measure
---@param limits table<string, table<string, integer>> of every type
---@param width integer of a scaled type's drawing
---@return mermaid_text.Diagram|nil
---@return mermaid_text.Error|nil err
local function build(text, measure, limits, width)
  local source, source_err = Source.read(text, measure)
  if not source then
    return nil, source_err
  end
  local kind = type_of(source.word)
  if not kind then
    return nil, errors.unknown_type(source.word, measure)
  end
  local canvas, err = kind.draw(source, measure, limits[kind.name], width)
  if not canvas then
    return nil, err or errors.internal("cannot draw the diagram", kind.name .. ": no drawing and no error")
  end
  local chunks = canvas:chunks()
  if not canvas:fits() then
    return nil, wide_glyphs()
  end
  return { lines = canvas:lines(chunks), chunks = chunks, width = canvas:width(), height = canvas:height() }
end

---`build()`, with an error thrown in it as an `internal` one: a bug in a parser or a layout must not take
---the rest of the host's rendering with it.
---@param text string
---@param measure mermaid_text.Measure
---@param limits table<string, table<string, integer>> of every type
---@param width integer of a scaled type's drawing
---@return mermaid_text.Diagram|nil
---@return mermaid_text.Error|nil err
local function safe_build(text, measure, limits, width)
  local ok, result, err = xpcall(function()
    return build(text, remembering(measure), limits, width)
  end, function(thrown)
    return debug.traceback(tostring(thrown))
  end)
  if not ok then
    return nil, errors.internal("cannot draw the diagram", tostring(result))
  end
  return result, err
end

---Why no diagram can be drawn at all now, or nil when one can: the glyphs of a drawing must take
---one screen cell each. Asked on every call, as the answer may change with an option of the host.
---@param measure mermaid_text.Measure
---@return mermaid_text.Error|nil
local function unfit(measure)
  if require("mermaid_text.canvas").single_width(measure) then
    return nil
  end
  return wide_glyphs()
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

---Whether `value` is an integer from 1 on. NaN and infinity are none.
---@param value any
---@return boolean
local function is_positive_integer(value)
  return type(value) == "number" and value >= 1 and value % 1 == 0
end

---`value`, a bad one of an option, as a message shows it.
---@param value any
---@return string
local function shown(value)
  return type(value) == "string" and ('"%s"'):format(value) or tostring(value)
end

---The width `opts` asks for. One that is no positive integer is thrown as `measure_of()` does.
---@param opts mermaid_text.Options|nil
---@return integer
local function width_of(opts)
  local width = opts and opts.width
  if width == nil then
    return DEFAULT_WIDTH
  end
  if not is_positive_integer(width) then
    error(("mermaid_text: opts.width must be a positive integer, not %s"):format(shown(width)), 3)
  end
  return width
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
      if not is_positive_integer(value) then
        local message = "mermaid_text: opts.limits.%s.%s must be a positive integer, not %s"
        error(message:format(type_name, name, shown(value)), 3)
      end
      known[name] = value
    end
  end
  return limits
end

---Draw a Mermaid diagram as text. A bad diagram gives an error, returned and never thrown; an
---`opts.measure` without both of its functions, an `opts.width` that is no positive integer, and an
---unknown name or a bad value in `opts.limits`, throw one. Nothing is kept between calls: each one draws
---the diagram again, and its result is the caller's own to change or to cache. No diagram is drawn while
---the measure gives a box-drawing character another width than one cell. The default measure never does:
---it does not know Neovim's 'ambiwidth' and setcellwidths().
---@param text string the diagram's source, its lines joined by "\n"
---@param opts? mermaid_text.Options
---@return mermaid_text.Diagram|nil diagram
---@return mermaid_text.Error|nil err why there is no diagram
function M.render(text, opts)
  local measure = measure_of(opts)
  local width = width_of(opts)
  local limits = limits_of(opts)
  local width_err = unfit(measure)
  if width_err then
    return nil, width_err
  end
  return safe_build(text, measure, limits, width)
end

return M
