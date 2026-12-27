---@brief The parser of XY charts: the lines of a source to two axes and the series of values between them. It follows the
--- grammar of Mermaid 13 (packages/diagram-xychart/grammar/xychart.ebnf of its repository).
---
--- A statement is the title, an axis (`x-axis "Month" [jan, feb]`, `y-axis Revenue 0 --> 100`) or a series
--- (`bar "2024" [1, 2.5]`). It ends where the next one starts, which may be on the same line. Text without quotes is words of
--- ASCII letters, digits and some signs, and ends before a keyword. The source comes whole from
--- lua/mermaid_text/source.lua, so comments, directives and the texts for screen readers are skipped here. Styling, which
--- Mermaid does not have here, is ignored as in the other types.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

---@class mermaid_text.xychart.Axis
---@field title string one line; may be empty
---@field categories? string[] one line each; of an x axis only, at least one
---@field from? number where its range starts; nil without a range, and with categories
---@field to? number where it ends; may be less than `from`

---@class mermaid_text.xychart.Series
---@field kind "bar"|"line"
---@field name string one line; may be empty
---@field values number[] at least one

---@class mermaid_text.XyChart
---@field horizontal boolean whether the bars grow to the right
---@field title? string one line, not empty
---@field x mermaid_text.xychart.Axis
---@field y mermaid_text.xychart.Axis
---@field series mermaid_text.xychart.Series[] in the order of the source; at least one

---What the reading of a source has found so far.
---@class mermaid_text.xychart.Reader
---@field text string the lines of the source, joined by "\n"
---@field measure mermaid_text.Measure
---@field chart mermaid_text.XyChart
---@field starts integer[] where each series starts
---@field first integer where the statement being read starts

---The keywords of the grammar, by their names, as patterns of text in lower case, but for those of the texts for screen
---readers. A text ends before one.
---@type { [1]: string, [2]: string }[]
local KEYWORDS = {
  { "title", "^title%f[^%w_]()" },
  { "chart", "^xychart%-beta%f[^%w_]()" },
  { "chart", "^xychart%f[^%w_]()" },
  { "vertical", "^vertical()" },
  { "horizontal", "^horizontal()" },
  { "x", "^x%-axis%f[^%w_]()" },
  { "y", "^y%-axis%f[^%w_]()" },
  { "line", "^line%f[^%w_]()" },
  { "bar", "^bar%f[^%w_]()" },
}
-- No keyword is longer, with the character after it.
local KEYWORD_LENGTH = 16

-- The least size of a number that is told from 0, and the largest one that is drawn. What is laid out by them, such as the
-- difference of two, is then a number of full precision too.
local LEAST, MOST = 1e-300, 1e300

---The end of the line that `pos` is on.
---@param text string
---@param pos integer
---@return integer
local function line_end(text, pos)
  return text:find("\n", pos, true) or #text + 1
end

---The position after the directive at `pos`. One that is not closed before the next one starts is a comment.
---@param text string
---@param pos integer
---@return integer|nil
local function after_directive(text, pos)
  if text:sub(pos, pos + 2) ~= "%%{" then
    return nil
  end
  -- What ends the search is looked for at once, so that many that are not closed take no longer.
  local from = pos + 3
  while true do
    local found = text:find("[}%%]%%[%%{]", from)
    local sign = found and text:sub(found, found + 2)
    if sign == "}%%" then
      return found + 3
    elseif not found or sign == "%%{" then
      return nil
    end
    from = found + 1
  end
end

---The position after the white space, the comments and the directives at `pos`.
---@param text string
---@param pos integer
---@param over_lines boolean whether line breaks are white space
---@return integer
local function skip(text, pos, over_lines)
  local blank = over_lines and "^%s+()" or "^[ \t\r\v\f]+()"
  while true do
    local after = text:match(blank, pos)
    if not after then
      if text:sub(pos, pos + 1) == "%%" then
        after = after_directive(text, pos) or line_end(text, pos)
      elseif text:sub(pos, pos + #Text.NBSP - 1) == Text.NBSP then
        after = pos + #Text.NBSP
      elseif text:sub(pos, pos + #Text.WIDE_SPACE - 1) == Text.WIDE_SPACE then
        after = pos + #Text.WIDE_SPACE
      else
        return pos
      end
    end
    pos = after
  end
end

---The keyword at `pos`.
---@param text string
---@param pos integer
---@return string|nil name
---@return integer after
local function keyword_at(text, pos)
  if not text:find("^%a", pos) then
    return nil, pos
  end
  local start = text:sub(pos, pos + KEYWORD_LENGTH):lower()
  for _, keyword in ipairs(KEYWORDS) do
    local after = start:match(keyword[2])
    if after then
      return keyword[1], pos + after - 1
    end
  end
  local word = start:match("^acctitle") or start:match("^accdescr")
  if word then
    local sign_pos = skip(text, pos + #word, false)
    local sign = text:sub(sign_pos, sign_pos)
    if sign == ":" then
      return "accessibility", sign_pos + 1
    elseif sign == "{" and word == "accdescr" then
      return "description", sign_pos + 1
    end
  end
  return nil, pos
end

---The line of the source that `pos` is on.
---@param reader mermaid_text.xychart.Reader
---@param pos integer
---@return integer
local function line_of(reader, pos)
  local _, breaks = reader.text:sub(1, pos - 1):gsub("\n", "")
  return breaks + 1
end

---The error for what is at `pos`, or for the statement being read when it is not complete.
---@param reader mermaid_text.xychart.Reader
---@param pos integer
---@return mermaid_text.Error
local function cannot_parse(reader, pos)
  local text = reader.text
  local rest = Text.strip(text:sub(pos, line_end(text, pos) - 1))
  if rest == "" then
    pos = reader.first
    rest = Text.strip(text:sub(pos, line_end(text, pos) - 1))
  end
  return errors.cannot_parse(rest, reader.measure, line_of(reader, pos))
end

---The number at `pos`, as it is written.
---@param text string
---@param pos integer
---@return string|nil
local function digits_at(text, pos)
  return text:match("^[+-]?%d+%.%d+", pos) or text:match("^[+-]?%d+", pos) or text:match("^[+-]?%.%d+", pos)
end

---Read a number.
---@param reader mermaid_text.xychart.Reader
---@param pos integer
---@return number|nil value nil when there is none, or one too large
---@return integer after
---@return mermaid_text.Error|nil err
local function read_number(reader, pos)
  local digits = digits_at(reader.text, pos)
  if not digits then
    return nil, pos, cannot_parse(reader, pos)
  end
  -- No integer, whose sums may overflow in Lua 5.4.
  local value = tonumber((digits:gsub("^%+", ""))) + 0.0
  if math.abs(value) > MOST then
    local message = ("too large to draw (a value of %s)"):format(Text.clip(digits, reader.measure))
    return nil, pos, errors.at_line(errors.too_large(message), line_of(reader, pos))
  end
  return math.abs(value) < LEAST and 0 or value, pos + #digits
end

---Read a text: in quotes, or words up to what cannot be in one.
---@param reader mermaid_text.xychart.Reader
---@param pos integer
---@param numbers? boolean whether a number ends it, as in an axis
---@return string|nil line nil when there is no text
---@return integer after the position after it and the white space there
local function read_text(reader, pos, numbers)
  local text = reader.text
  if text:sub(pos, pos) == '"' then
    local quoted, after = text:match('^"([^"]*)"()', pos)
    if not quoted then
      return nil, pos
    end
    return Text.quoted_line(quoted), skip(text, after, false)
  end
  ---@type string[]
  local parts = {}
  while not keyword_at(text, pos) and not (numbers and (digits_at(text, pos) or text:find("^%-%->", pos))) do
    local part = text:match("^%a+", pos) or text:match("^%d+", pos) or text:match("^[+=*#_.&-]", pos)
    -- Entity codes are read in quotes only.
    if not part or text:find("^#[%w_]+;", pos) then
      break
    end
    local after = skip(text, pos + #part, false)
    parts[#parts + 1] = part .. (after > pos + #part and " " or "")
    pos = after
  end
  return #parts > 0 and Text.trim(table.concat(parts)) or nil, pos
end

---Read a list in brackets, which may be on several lines.
---@param reader mermaid_text.xychart.Reader
---@param pos integer of its `[`
---@param read_item fun(pos: integer): integer|nil, mermaid_text.Error|nil reads an item, and gives the position after it
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_list(reader, pos, read_item)
  local text = reader.text
  if text:sub(pos, pos) ~= "[" then
    return nil, cannot_parse(reader, pos)
  end
  while true do
    local after, err = read_item(skip(text, pos + 1, true))
    if not after then
      return nil, err
    end
    pos = skip(text, after, true)
    local sign = text:sub(pos, pos)
    if sign == "]" then
      return pos + 1
    elseif sign ~= "," then
      return nil, cannot_parse(reader, pos)
    end
  end
end

---Read an axis after its keyword: a title, categories or a range, or a title and one of them. What it does not give stays as
---an axis before it said.
---@param reader mermaid_text.xychart.Reader
---@param axis mermaid_text.xychart.Axis changed in place
---@param pos integer
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_axis(reader, axis, pos)
  local text = reader.text
  local title, after = read_text(reader, skip(text, pos, false), true)
  axis.title = title or axis.title
  if text:sub(after, after) == "[" and axis == reader.chart.x then
    ---@type string[]
    local categories = {}
    axis.categories, axis.from, axis.to = categories, nil, nil
    return read_list(reader, after, function(from)
      local category, item_end = read_text(reader, from)
      if not category then
        return nil, cannot_parse(reader, from)
      end
      categories[#categories + 1] = category
      return item_end
    end)
  elseif title and not digits_at(text, after) then
    -- What is here instead is the next statement, or an error there.
    return after
  end
  local from, to, err
  from, after, err = read_number(reader, after)
  if not from then
    return nil, err
  end
  after = skip(text, after, false)
  if text:sub(after, after + 2) ~= "-->" then
    return nil, cannot_parse(reader, after)
  end
  to, after, err = read_number(reader, skip(text, after + 3, false))
  if not to then
    return nil, err
  end
  axis.categories, axis.from, axis.to = nil, from, to
  return after
end

---Read a series after its keyword.
---@param reader mermaid_text.xychart.Reader
---@param kind "bar"|"line"
---@param pos integer
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_series(reader, kind, pos)
  local text = reader.text
  local name, start = read_text(reader, skip(text, pos, false))
  ---@type number[]
  local values = {}
  local after, err = read_list(reader, start, function(from)
    local value, item_end, value_err = read_number(reader, from)
    if not value then
      return nil, value_err
    end
    values[#values + 1] = value
    local label_start = skip(text, item_end, true)
    if text:sub(label_start, label_start) ~= '"' then
      return item_end
    end
    local label, label_end = read_text(reader, label_start)
    if not label then
      return nil, cannot_parse(reader, label_start)
    elseif kind == "line" and label ~= "" then
      return nil, errors.not_supported("labels of points are", line_of(reader, label_start))
    end
    -- Mermaid draws none on bars either.
    return label_end
  end)
  if not after then
    return nil, err
  end
  local series = reader.chart.series
  series[#series + 1] = { kind = kind, name = name or "", values = values }
  reader.starts[#series] = reader.first
  return after
end

---Read the statement at `reader.first`.
---@param reader mermaid_text.xychart.Reader
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_statement(reader)
  local text, chart = reader.text, reader.chart
  local name, pos = keyword_at(text, reader.first)
  if name == "title" then
    local title, after = read_text(reader, skip(text, pos, false))
    if not title then
      return nil, cannot_parse(reader, after)
    end
    chart.title = title ~= "" and title or nil
    return after
  elseif name == "x" or name == "y" then
    return read_axis(reader, chart[name], pos)
  elseif name == "bar" or name == "line" then
    return read_series(reader, name, pos)
  elseif name == "accessibility" then
    return line_end(text, pos)
  elseif name == "description" then
    local closer = text:find("}", pos, true)
    if not closer then
      return nil, errors.at_line(errors.syntax("`accDescr` is not closed"), line_of(reader, pos))
    end
    return closer + 1
  elseif Text.STYLING_WORDS[text:match("^(%a+)%f[%z%s\194\227]", reader.first)] then
    return line_end(text, pos)
  end
  return nil, cannot_parse(reader, reader.first)
end

---The start of the next statement at `pos` or after it: past line breaks, `;`, and the classes and icons after a statement.
---@param text string
---@param pos integer
---@return integer
local function next_statement(text, pos)
  while true do
    local after = Text.skip_decorations(text, skip(text, pos, true))
    after = text:match("^;()", after) or after
    if after == pos then
      return pos
    end
    pos = after
  end
end

---Read the keyword at the start, which may be there several times, and the orientation after it.
---@param reader mermaid_text.xychart.Reader
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_header(reader)
  local text = reader.text
  local pos = skip(text, 1, true)
  if pos > #text then
    return nil, errors.syntax("the diagram is empty")
  end
  reader.first = pos
  local name, after = keyword_at(text, pos)
  if name ~= "chart" then
    return nil, cannot_parse(reader, pos)
  end
  while name == "chart" do
    pos = skip(text, after, false)
    name, after = keyword_at(text, pos)
    if name == "horizontal" or name == "vertical" then
      reader.chart.horizontal = name == "horizontal"
      pos = after
    end
    pos = next_statement(text, pos)
    name, after = keyword_at(text, pos)
  end
  return pos
end

---Why the series cannot be drawn together: without categories each one goes over the whole x axis, so bars beside a series
---with another number of values would have no column in common with it.
---@param reader mermaid_text.xychart.Reader
---@return mermaid_text.Error|nil
local function check_lengths(reader)
  local series = reader.chart.series
  local bars, other = false, nil
  for index, item in ipairs(series) do
    bars = bars or item.kind == "bar"
    other = other or (#item.values ~= #series[1].values and index or nil)
  end
  if bars and other and not reader.chart.x.categories then
    local what = "bars beside a series of another length, without categories, are"
    return errors.not_supported(what, line_of(reader, reader.starts[other]))
  end
end

---Read the source of an XY chart.
---@param lines string[] as `read()` of lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@return mermaid_text.XyChart|nil
---@return mermaid_text.Error|nil err
function M.parse(lines, measure)
  ---@type mermaid_text.xychart.Reader
  local reader = {
    text = Text.quote_attributes(table.concat(lines, "\n")),
    measure = measure,
    chart = { horizontal = false, x = { title = "" }, y = { title = "" }, series = {} },
    starts = {},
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
  elseif #reader.chart.series == 0 then
    return nil, errors.syntax("the diagram has no bars or lines")
  end
  err = check_lengths(reader)
  if err then
    return nil, err
  end
  return reader.chart
end

return M
