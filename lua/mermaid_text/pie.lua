---@brief The parser of pie charts: the lines of a source to slices, each with its label and its value. It follows the
--- grammar of Mermaid 13 (packages/diagram-pie/grammar/pie.ebnf of its repository).
---
--- Every line is a statement: a slice (`"Dogs" : 386`) or the title. The first one may be on the line of the keyword, after
--- the `showData` that may follow it. Styling, which Mermaid does not have here, is ignored as in the other types.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

---@class mermaid_text.pie.Slice
---@field label string one line; may be empty
---@field value number more than 0, not infinite

---@class mermaid_text.Pie
---@field slices mermaid_text.pie.Slice[] in the order of the source; at least one
---@field show_data boolean whether the values are shown
---@field title? string one line, not empty

---The position after `word`, when it is at `pos` of `line` as a whole word.
---@param line string
---@param pos integer
---@param word string
---@return integer|nil
local function after_word(line, pos, word)
  local after = pos + #word
  if line:sub(pos, after - 1) == word and (after > #line or Text.skip_blanks(line, after) > after) then
    return after
  end
end

---Whether a block between two lines `---` starts at `pos` of `text`. Mermaid skips it.
---@param text string
---@param pos integer
---@return boolean
local function opens_block(text, pos)
  local after = text:match("^%-%-%-[ \t\r]*()\n", pos)
  return after ~= nil and text:find("\n%-%-%-%f[%z%s]", after) ~= nil
end

---Read a slice.
---@param text string
---@param pos integer
---@return string|nil label as it is in its quotes, with the escapes read; nil when there is no slice
---@return string digits of its value
---@return integer after the position after the value
local function read_slice(text, pos)
  local label, after = Text.read_quoted(text, pos)
  if not label then
    return nil, "", pos
  end
  local line = text:match("^[^\n]*", after)
  local colon = Text.skip_blanks(line, 1)
  local start = Text.skip_blanks(line, colon + 1)
  local digits = line:match("^%-?%d+%.%d+", start) or line:match("^%-?%d+", start)
  if line:sub(colon, colon) ~= ":" or not digits or digits:find("^%-?0%d+$") then
    return nil, "", pos
  end
  return label, digits, after + start + #digits - 1
end

---The value of a slice.
---@param digits string
---@param measure mermaid_text.Measure
---@return number|nil
---@return mermaid_text.Error|nil err
local function read_value(digits, measure)
  local value = tonumber(digits) --[[@as number]]
  if value <= 0 then
    local message = "the value of a slice must be more than 0, not %s"
    return nil, errors.syntax(message:format(Text.clip(digits, measure)))
  elseif value == math.huge then
    return nil, errors.too_large(("too large to draw (a value of %s)"):format(Text.clip(digits, measure)))
  end
  return value
end

---Read the keyword in `text`, and the `showData` after it.
---@param text string the lines of the source, joined by "\n"
---@param measure mermaid_text.Measure
---@return integer|nil after
---@return boolean show_data
---@return mermaid_text.Error|nil err
local function read_header(text, measure)
  local start = Text.skip_blanks(text, 1)
  if start > #text then
    return nil, false, errors.syntax("the diagram is empty")
  end
  local line = text:match("^[^\n]*", start)
  local word = line:match("^[%w%-]*")
  local after = Source.is_keyword(word, { "pie" }) and after_word(line, 1, word)
  if not after then
    local _, breaks = text:sub(1, start):gsub("\n", "")
    return nil, false, errors.cannot_parse(Text.strip(line), measure, breaks + 1)
  end
  local data = after_word(line, Text.skip_blanks(line, after), "showData")
  return start - 1 + (data or after), data ~= nil
end

---Read the source of a pie chart.
---@param lines string[] as `read()` of lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@return mermaid_text.Pie|nil
---@return mermaid_text.Error|nil err
function M.parse(lines, measure)
  -- In one text, as a label may be on several lines.
  local text = Text.quote_attributes(table.concat(lines, "\n"))
  local pos, show_data, err = read_header(text, measure)
  if not pos then
    return nil, err
  end
  local _, breaks = text:sub(1, pos - 1):gsub("\n", "")
  local lnum = breaks + 1
  ---@type mermaid_text.pie.Slice[]
  local slices = {}
  -- The labels read.
  ---@type table<string, boolean>
  local known = {}
  ---@type string|nil
  local title
  while pos <= #text do
    local line = text:match("^[^\n]*", pos)
    local from = Text.skip_blanks(line, 1)
    local after = pos + #line
    local title_from = after_word(line, from, "title")
    local word = line:match("^%a+", from)
    if title_from then
      local value = Text.strip(line:sub(title_from))
      title = Text.quoted_line(value:match('^"(`.*`)"$') or value)
    elseif
      Text.skip_decorations(line, from) <= #line and not (Text.STYLING_WORDS[word] and after_word(line, from, word))
    then
      local label, digits, slice_end = read_slice(text, pos + from - 1)
      local rest = text:match("^[^\n]*", slice_end)
      local rest_from = Text.skip_decorations(rest, 1)
      if opens_block(text, slice_end + rest_from - 1) then
        _, breaks = text:sub(pos, slice_end):gsub("\n", "")
        return nil, errors.not_supported("blocks between `---` in a diagram are", lnum + breaks)
      elseif not label or rest_from <= #rest then
        return nil, errors.cannot_parse(Text.strip(line), measure, lnum)
      end
      local value, value_err = read_value(digits, measure)
      if not value then
        return nil, value_err and errors.at_line(value_err, lnum)
      end
      -- As in Mermaid, a label that is there again keeps its first value.
      if not known[label] then
        known[label] = true
        slices[#slices + 1] = { label = Text.quoted_line(label), value = value }
      end
      after = slice_end + #rest
    end
    _, breaks = text:sub(pos, after):gsub("\n", "")
    pos, lnum = after + 1, lnum + breaks
  end
  if #slices == 0 then
    return nil, errors.syntax("the diagram has no slices")
  end
  return { slices = slices, show_data = show_data, title = title ~= "" and title or nil }
end

return M
