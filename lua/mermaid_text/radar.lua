---@brief The parser of radar charts: the lines of a source to axes, and curves with a value for each axis. It follows the
--- grammar of Mermaid 13 (packages/diagram-radar/grammar/radar.ebnf of its repository).
---
--- A statement is the title, axes (`axis m["Math"], s`), curves (`curve a["Alice"]{85, 90}`, `curve b{s: 75, m: 70}`) or
--- options (`max 100, min 0`). It ends where the next one starts, which may be on the same line. The source comes whole
--- from lua/mermaid_text/source.lua, so comments, directives and the texts for screen readers are skipped here. Styling,
--- which Mermaid does not have here, is ignored as in the other types.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local line_end, skip = Text.line_end, Text.skip_comments

local M = {}

---@class mermaid_text.radar.Curve
---@field label string one line; may be empty
---@field values number[] one for each axis, in their order; from 0 on, not infinite

---@class mermaid_text.Radar
---@field axes string[] their labels, one line each, which may be empty; at least one
---@field curves mermaid_text.radar.Curve[] in the order of the source; at least one
---@field max? number the end of the scale; nil for the largest value
---@field min number the start of the scale
---@field title? string one line, not empty

---An axis or a curve before its values are known to be complete.
---@class mermaid_text.radar.Item
---@field name string
---@field label string

---@class mermaid_text.radar.RawCurve: mermaid_text.radar.Item
---@field start integer where it is in the text
---@field axes? string[] the names of the axes of its values; nil when these are in the order of the axes
---@field values number[] at least one

---What the reading of a source has found so far.
---@class mermaid_text.radar.Reader
---@field text string the lines of the source, joined by "\n"
---@field measure mermaid_text.Measure
---@field axes mermaid_text.radar.Item[]
---@field curves mermaid_text.radar.RawCurve[]
---@field options table<string, number> the last `max` and `min`
---@field title? string
---@field first integer where the statement being read starts

---The options and their values, as patterns; `number` for a number.
---@type table<string, string[]|"number">
local OPTIONS = {
  showLegend = { "^true()", "^false()" },
  graticule = { "^circle()", "^polygon()" },
  ticks = "number",
  max = "number",
  min = "number",
}

---What no name can start with in Mermaid.
---@type string[]
local PREFIXES = { "circle", "polygon", "true", "false", "title" }

---The error for what is at `pos`, or for the statement being read when it is not complete.
---@param reader mermaid_text.radar.Reader
---@param pos integer
---@return mermaid_text.Error
local function cannot_parse(reader, pos)
  local text = reader.text
  local rest = Text.strip(text:sub(pos, line_end(text, pos) - 1))
  if rest == "" then
    pos = reader.first
    rest = Text.strip(text:sub(pos, line_end(text, pos) - 1))
  end
  return errors.cannot_parse(rest, reader.measure, Text.line_of(text, pos))
end

---The word at `pos`: letters, digits, `_` and `-`, but not `-` at its end.
---@param text string
---@param pos integer
---@return string|nil
local function word_at(text, pos)
  local word = text:match("^[%a_][%w_%-]*", pos)
  return word and word:match("^.*[%w_]")
end

---Read the name of an axis or a curve.
---@param reader mermaid_text.radar.Reader
---@param pos integer
---@return string|nil name
---@return integer after
local function read_name(reader, pos)
  local word = word_at(reader.text, pos)
  if not word or OPTIONS[word] or word == "axis" or word == "curve" then
    return nil, pos
  end
  for _, prefix in ipairs(PREFIXES) do
    if word:sub(1, #prefix) == prefix then
      return nil, pos
    end
  end
  return word, pos + #word
end

---Read a number: digits, which may have a point between them.
---@param reader mermaid_text.radar.Reader
---@param pos integer
---@return number|nil
---@return integer after
---@return mermaid_text.Error|nil err
local function read_number(reader, pos)
  local text = reader.text
  local digits = text:match("^%d+%.%d+", pos) or text:match("^0", pos) or text:match("^%d+", pos)
  if not digits or text:find("^[%d.]", pos + #digits) then
    return nil, pos, cannot_parse(reader, pos)
  end
  -- No integer: Lua 5.4 shows and divides those in another way.
  local value = tonumber(digits) + 0.0
  if value == math.huge then
    local message = ("too large to draw (a value of %s)"):format(Text.clip(digits, reader.measure))
    return nil, pos, errors.at_line(errors.too_large(message), Text.line_of(text, pos))
  end
  return value, pos + #digits
end

---The position after the white space, the comments, the classes and the icons after a part of a statement.
---@param text string
---@param pos integer
---@return integer
local function skip_after(text, pos)
  pos = skip(text, pos, false)
  return text:find("^::", pos) and Text.skip_decorations(text, pos) or pos
end

---Read the name and the label of an axis or a curve.
---@param reader mermaid_text.radar.Reader
---@param pos integer
---@return mermaid_text.radar.Item|nil
---@return integer after the position after it and the white space there
---@return mermaid_text.Error|nil err
local function read_item(reader, pos)
  local text = reader.text
  local name, after = read_name(reader, pos)
  if not name then
    return nil, pos, cannot_parse(reader, pos)
  end
  after = skip_after(text, after)
  if text:sub(after, after) ~= "[" then
    return { name = name, label = name }, after
  end
  local start = skip(text, after + 1, false)
  local label, label_end = Text.read_quoted(text, start)
  if not label then
    return nil, start, cannot_parse(reader, start)
  end
  label_end = skip(text, label_end, false)
  if text:sub(label_end, label_end) ~= "]" then
    return nil, label_end, cannot_parse(reader, label_end)
  end
  return { name = name, label = Text.quoted_line(label) }, skip_after(text, label_end + 1)
end

---Read the values of a curve, in braces: numbers, or an axis and a number each.
---@param reader mermaid_text.radar.Reader
---@param curve mermaid_text.radar.RawCurve gets them
---@param pos integer of the `{`
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_values(reader, curve, pos)
  local text = reader.text
  if text:sub(pos, pos) ~= "{" then
    return nil, cannot_parse(reader, pos)
  end
  pos = skip(text, pos + 1, true)
  curve.axes = read_name(reader, pos) and {} or nil
  while true do
    if curve.axes then
      local axis, after = read_name(reader, pos)
      if not axis then
        return nil, cannot_parse(reader, pos)
      end
      curve.axes[#curve.axes + 1] = axis
      pos = skip(text, after, false)
      if text:sub(pos, pos) == ":" then
        pos = skip(text, pos + 1, false)
      end
    end
    local value, after, err = read_number(reader, pos)
    if not value then
      return nil, err
    end
    curve.values[#curve.values + 1] = value
    pos = skip(text, after, false)
    if text:sub(pos, pos) ~= "," then
      pos = skip(text, pos, true)
      if text:sub(pos, pos) ~= "}" then
        return nil, cannot_parse(reader, pos)
      end
      return pos + 1
    end
    pos = skip(text, pos + 1, true)
  end
end

---Read an axis.
---@param reader mermaid_text.radar.Reader
---@param pos integer
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_axis(reader, pos)
  local axis, after, err = read_item(reader, pos)
  if not axis then
    return nil, err
  end
  reader.axes[#reader.axes + 1] = axis
  return after
end

---Read a curve.
---@param reader mermaid_text.radar.Reader
---@param pos integer
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_curve(reader, pos)
  local item, start, err = read_item(reader, pos)
  if not item then
    return nil, err
  end
  ---@type mermaid_text.radar.RawCurve
  local curve = { name = item.name, label = item.label, start = pos, values = {} }
  local after, values_err = read_values(reader, curve, start)
  if not after then
    return nil, values_err
  end
  reader.curves[#reader.curves + 1] = curve
  return skip_after(reader.text, after)
end

---Read an option. Only the scale is kept.
---@param reader mermaid_text.radar.Reader
---@param pos integer
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_option(reader, pos)
  local text = reader.text
  local name = word_at(text, pos) or ""
  local values = OPTIONS[name]
  if not values then
    return nil, cannot_parse(reader, pos)
  end
  local start = skip(text, pos + #name, false)
  if type(values) == "string" then
    local value, after, err = read_number(reader, start)
    if not value then
      return nil, err
    end
    reader.options[name] = value
    return skip_after(text, after)
  end
  for _, pattern in ipairs(values) do
    local after = text:match(pattern, start)
    if after then
      return skip_after(text, after)
    end
  end
  return nil, cannot_parse(reader, start)
end

---Read a list of what `read` reads, with commas between.
---@param reader mermaid_text.radar.Reader
---@param pos integer
---@param read fun(reader: mermaid_text.radar.Reader, pos: integer): integer|nil, mermaid_text.Error|nil
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_list(reader, pos, read)
  while true do
    local after, err = read(reader, skip(reader.text, pos, false))
    if not after or reader.text:sub(after, after) ~= "," then
      return after, err
    end
    pos = after + 1
  end
end

---Read the title, the rest of the line without its comment.
---@param reader mermaid_text.radar.Reader
---@param pos integer after the keyword
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_title(reader, pos)
  local text = reader.text
  local stop = line_end(text, pos)
  if pos < stop and skip(text, pos, false) == pos then
    return nil, cannot_parse(reader, reader.first)
  end
  ---@type string[]
  local parts = {}
  while pos < stop do
    local line = text:sub(pos, stop - 1)
    local sign = line:find("%%", 1, true)
    parts[#parts + 1] = line:sub(1, (sign or #line + 1) - 1)
    -- A directive may end on another line, and the title goes on after it.
    pos = sign and skip(text, pos + sign - 1, false) or stop
    if sign and text:find("^[ \t\r\v\f\160\128]", pos - 1) then
      -- The white space after the directive, or the last byte of a no-break or a wide space.
      parts[#parts + 1] = " "
    end
    stop = line_end(text, pos)
  end
  local value = Text.strip(table.concat(parts))
  local title = Text.quoted_line(value:match('^"(`.*`)"$') or value)
  reader.title = title ~= "" and title or nil
  return pos
end

---The position after the text for screen readers that starts at `pos` with `word`.
---@param reader mermaid_text.radar.Reader
---@param word string
---@param pos integer
---@return integer|nil after nil when there is none
---@return mermaid_text.Error|nil err
local function after_accessibility(reader, word, pos)
  local text = reader.text
  word = word:lower()
  if word ~= "acctitle" and word ~= "accdescr" then
    return nil
  end
  local sign_pos = skip(text, pos + #word, false)
  if text:sub(sign_pos, sign_pos) == ":" then
    return line_end(text, sign_pos)
  end
  sign_pos = skip(text, sign_pos, true)
  if word == "accdescr" and text:sub(sign_pos, sign_pos) == "{" then
    local closer = text:find("}", sign_pos, true)
    if not closer then
      return nil, errors.at_line(errors.syntax("`accDescr` is not closed"), Text.line_of(text, pos))
    end
    return closer + 1
  end
end

---Read the statement at `reader.first`.
---@param reader mermaid_text.radar.Reader
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_statement(reader)
  local text, pos = reader.text, reader.first
  local word = word_at(text, pos) or ""
  if word == "axis" then
    return read_list(reader, pos + #word, read_axis)
  elseif word == "curve" then
    return read_list(reader, pos + #word, read_curve)
  elseif word == "title" then
    return read_title(reader, pos + #word)
  elseif OPTIONS[word] then
    return read_list(reader, pos, read_option)
  elseif Text.STYLING_WORDS[word] and text:find("^%f[%z%s\194\227]", pos + #word) then
    return line_end(text, pos)
  elseif Text.opens_block(text, pos) then
    return nil, errors.not_supported("blocks between `---` in a diagram are", Text.line_of(text, pos))
  end
  local after, err = after_accessibility(reader, word, pos)
  if after or err then
    return after, err
  end
  return nil, cannot_parse(reader, pos)
end

---The start of the next statement at `pos` or after it: past line breaks, and classes and icons on lines of their own.
---@param text string
---@param pos integer
---@return integer
local function next_statement(text, pos)
  while true do
    local after = Text.skip_decorations(text, skip(text, pos, true))
    if after == pos then
      return pos
    end
    pos = after
  end
end

---Read the keyword at the start, and the `:` that may follow it.
---@param reader mermaid_text.radar.Reader
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_header(reader)
  local text = reader.text
  local pos = skip(text, 1, true)
  if pos > #text then
    return nil, errors.syntax("the diagram is empty")
  end
  reader.first = pos
  local word = word_at(text, pos)
  if not word or not Source.is_keyword(word, { "radar" }) then
    return nil, cannot_parse(reader, pos)
  end
  local after = skip(text, pos + #word, false)
  if text:find("^:%f[^:]", after) then
    after = after + 1
  end
  return next_statement(text, after)
end

---The values of a curve in the order of the axes.
---@param reader mermaid_text.radar.Reader
---@param curve mermaid_text.radar.RawCurve
---@return number[]|nil
---@return mermaid_text.Error|nil err
local function values_of(reader, curve)
  ---@type string
  local message
  if not curve.axes then
    if #curve.values == #reader.axes then
      return curve.values
    end
    message = ("a curve needs a value for each axis: %d, not %d"):format(#reader.axes, #curve.values)
  else
    ---@type table<string, number>
    local by_axis = {}
    for index, axis in ipairs(curve.axes) do
      -- As in Mermaid, the first value of an axis counts, and one of an unknown axis does not.
      by_axis[axis] = by_axis[axis] or curve.values[index]
    end
    ---@type number[]
    local values = {}
    for index, axis in ipairs(reader.axes) do
      values[index] = by_axis[axis.name]
      if not values[index] then
        message = ("the curve has no value for the axis %s"):format(Text.clip(axis.name, reader.measure))
        break
      end
    end
    if not message then
      return values
    end
  end
  return nil, errors.at_line(errors.syntax(message), Text.line_of(reader.text, curve.start))
end

---Read the source of a radar chart.
---@param lines string[] as `read()` of lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@param limits table<string, integer> `axes` and `curves`
---@return mermaid_text.Radar|nil
---@return mermaid_text.Error|nil err
function M.parse(lines, measure, limits)
  ---@type mermaid_text.radar.Reader
  local reader = {
    text = Text.quote_attributes(table.concat(lines, "\n")),
    measure = measure,
    axes = {},
    curves = {},
    options = {},
    first = 1,
  }
  local pos, err = read_header(reader)
  while pos and pos <= #reader.text do
    reader.first = pos
    pos, err = read_statement(reader)
    pos = pos and next_statement(reader.text, pos)
  end
  if err then
    return nil, err
  elseif #reader.axes == 0 then
    return nil, errors.syntax("the diagram has no axes")
  elseif #reader.curves == 0 then
    return nil, errors.syntax("the diagram has no curves")
  elseif #reader.axes > limits.axes then
    return nil, errors.too_large(("too large to draw (%d axes)"):format(#reader.axes))
  elseif #reader.curves > limits.curves then
    return nil, errors.too_large(("too large to draw (%d curves)"):format(#reader.curves))
  end

  ---@type mermaid_text.Radar
  local chart =
    { axes = {}, curves = {}, max = reader.options.max, min = reader.options.min or 0, title = reader.title }
  for index, axis in ipairs(reader.axes) do
    chart.axes[index] = axis.label
  end
  for index, curve in ipairs(reader.curves) do
    local values, values_err = values_of(reader, curve)
    if not values then
      return nil, values_err
    end
    chart.curves[index] = { label = curve.label, values = values }
  end
  return chart
end

return M
