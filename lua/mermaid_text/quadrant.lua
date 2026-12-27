---@brief The parser of quadrant charts: the lines of a source to the labels of the axes and the quadrants, and the points.
--- It follows the grammar of Mermaid 13 (packages/diagram-quadrant/grammar/quadrant.ebnf of its repository).
---
--- A statement ends with its line or a `;`, and the first one may be on the line of the keyword. The keywords of the
--- statements are read in any case. A text outside quotes has no brackets and no `:`; a quoted one may be on several
--- lines. The styles of points and the statements of styling, of which Mermaid has only `classDef` here, are ignored.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Blanks = require("mermaid_text.blanks")
local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

---@class mermaid_text.quadrant.Axis
---@field low? string the label at its start, one line, not empty
---@field high? string the label at its end

---@class mermaid_text.quadrant.Point
---@field name string one line; may be empty
---@field x number from 0 to 1
---@field y number from 0 to 1

---@class mermaid_text.Quadrant
---@field x mermaid_text.quadrant.Axis
---@field y mermaid_text.quadrant.Axis
---@field titles table<integer, string[]> the lines of the titles, by quadrant: 1 is at the top right, 2 at the top left, 3 at the bottom left and 4 at the bottom right
---@field points mermaid_text.quadrant.Point[] in the order of the source
---@field title? string one line, not empty

---A text as it is written.
---@class mermaid_text.quadrant.Raw
---@field text string without its quotes
---@field markdown boolean

-- What a text outside quotes goes on with: anything but the end of a statement and what Mermaid allows in quotes only.
local PLAIN = '^[^\n;:"()<>%[%]{}@^~|]*()'

-- What an axis with an arrow and no label after it has at the end of its label, as in Mermaid.
local TRAILING_ARROW = " ⟶"

---The error for the statement at `pos` of `text`, which quotes the rest of its line.
---@param text string the lines of the source, joined by "\n"
---@param pos integer
---@param measure mermaid_text.Measure
---@return mermaid_text.Error
local function cannot_parse(text, pos, measure)
  local _, breaks = text:sub(1, pos - 1):gsub("\n", "")
  return errors.cannot_parse(Blanks.strip(text:match("^[^\n]*", pos)), measure, breaks + 1)
end

---The position of the first character at `pos` or after it that is no white space on the line.
---@param text string
---@param pos integer
---@return integer
local function skip_in_line(text, pos)
  return (Blanks.skip(text, pos, true))
end

---The position after the statement that ends at `pos`, or nil when something else is there. Classes and icons are skipped.
---@param text string
---@param pos integer
---@return integer|nil
local function after_statement(text, pos)
  local stop = Text.skip_decorations(text, pos, Blanks.skip)
  if stop > #text or text:sub(stop, stop) == ";" or text:sub(pos, stop - 1):find("\n", 1, true) then
    return stop
  end
end

---Read the text in quotes at `pos`.
---@param text string
---@param pos integer
---@return mermaid_text.quadrant.Raw|nil raw nil when nothing closes it, or it is empty
---@return integer after
local function read_quoted(text, pos)
  local inner, after = text:match('^"`([^`"]+)`"()', pos)
  if inner then
    return { text = inner, markdown = true }, after
  end
  inner, after = text:match('^"([^`"][^"]*)"()', pos)
  if inner then
    return { text = inner, markdown = false }, after
  end
  return nil, pos
end

---Read a text: plain, or quoted with more plain text after it. It ends before what cannot be in it, and before an arrow
---(`-->`).
---@param text string
---@param pos integer
---@return mermaid_text.quadrant.Raw|nil raw nil when no text starts there
---@return integer after
local function read_text(text, pos)
  local raw, from = read_quoted(text, pos)
  if not raw and text:find('^["%-]', pos) then
    return nil, pos
  end
  local after = from
  while true do
    after = text:match(PLAIN, after)
    -- The `;` of an entity code (`#35;`) is a part of the text.
    local start = after - 1
    while start >= from and text:find("^[%w_]", start) do
      start = start - 1
    end
    if text:sub(after, after) ~= ";" or start < from or start == after - 1 or text:sub(start, start) ~= "#" then
      break
    end
    after = after + 1
  end
  if text:sub(after, after) == ">" and text:sub(math.max(after - 2, from), after - 1) == "--" then
    while after > from and text:sub(after - 1, after - 1) == "-" do
      after = after - 1
    end
  end
  local plain = text:sub(from, after - 1)
  local stripped = Blanks.strip(plain)
  if raw then
    -- The white space between the two is a part of the text.
    plain = plain:sub(1, Blanks.skip(plain, 1) - 1) .. stripped
    return { text = raw.text .. (stripped ~= "" and plain or ""), markdown = raw.markdown }, after
  elseif stripped == "" then
    return nil, pos
  end
  return { text = stripped, markdown = false }, after
end

---The lines of a text, without those that are blank.
---@param raw mermaid_text.quadrant.Raw
---@return string[]
local function lines_of(raw)
  local lines = {}
  for _, line in ipairs(Text.label_lines(raw.markdown and Text.strip_markers(raw.text) or raw.text) or {}) do
    if Blanks.strip(line) ~= "" then
      lines[#lines + 1] = line
    end
  end
  return lines
end

---The same as one line.
---@param raw mermaid_text.quadrant.Raw
---@return string line may be empty
local function line_of(raw)
  return table.concat(lines_of(raw), " ")
end

---Read what follows the keyword of an axis.
---@param text string
---@param pos integer
---@param axis mermaid_text.quadrant.Axis changed in place; as in Mermaid, one that is there again without a label at its end keeps the one it has
---@return integer|nil after nil when it cannot be parsed
local function read_axis(text, pos, axis)
  local low, after = read_text(text, skip_in_line(text, pos))
  if not low then
    return nil
  end
  local label = line_of(low)
  local arrow_end = text:match("^%-%-+>()", after)
  if arrow_end then
    ---@type mermaid_text.quadrant.Raw|nil
    local high
    after = skip_in_line(text, arrow_end)
    high, after = read_text(text, after)
    if high then
      local high_label = line_of(high)
      axis.high = high_label ~= "" and high_label or nil
    elseif label ~= "" then
      label = label .. TRAILING_ARROW
    end
  end
  axis.low = label ~= "" and label or nil
  return after_statement(text, after)
end

---Where the coordinates of a point start, after its name and its class: the position after the `[`.
---@param text string
---@param pos integer after the name
---@return integer|nil
local function coordinates_start(text, pos)
  pos = Blanks.skip(text, pos)
  pos = text:match("^:::[%w_%-]+()", pos) or pos
  local colon = Blanks.skip(text, pos)
  local bracket = text:sub(colon, colon) == ":" and Blanks.skip(text, colon + 1)
  return bracket and text:sub(bracket, bracket) == "[" and bracket + 1 or nil
end

---Read a coordinate of a point.
---@param text string
---@param pos integer
---@param closer string what is after it
---@return number|nil value nil when there is none
---@return integer after the position after `closer`
---@return string digits as they are written
local function read_coordinate(text, pos, closer)
  local digits, after = text:match("^([%-+]?[%d%.]+)()", (Blanks.skip(text, pos)))
  local value = digits and tonumber(digits)
  after = after and Blanks.skip(text, after)
  if not value or text:sub(after, after) ~= closer then
    return nil, pos, ""
  end
  return value, after + 1, digits
end

---Read a point from its coordinates on.
---@param text string
---@param pos integer after the `[`
---@param name string
---@param measure mermaid_text.Measure
---@return mermaid_text.quadrant.Point|nil
---@return integer after
---@return string|nil message why there is no point, when its syntax is right
local function read_point(text, pos, name, measure)
  local x, y, x_digits, y_digits
  x, pos, x_digits = read_coordinate(text, pos, ",")
  if x then
    y, pos, y_digits = read_coordinate(text, pos, "]")
  end
  if not x or not y then
    return nil, pos
  end
  local wrong = (x < 0 or x > 1) and x_digits or (y < 0 or y > 1) and y_digits
  if wrong then
    return nil, pos, ("the coordinates of a point must be from 0 to 1, not %s"):format(Text.clip(wrong, measure))
  end
  local after = after_statement(text, pos)
  if not after then
    -- Its styles: `radius: 10, color: #ff0000`.
    pos = skip_in_line(text, pos)
    local property_end = text:match("^%a[%a%-]*()", pos)
    local colon = property_end and skip_in_line(text, property_end)
    after = colon and text:sub(colon, colon) == ":" and text:match("^[^\n;]*()", pos) or nil
  end
  if not after then
    return nil, pos
  end
  return { name = name, x = x, y = y }, after
end

---Whether a statement that styles the diagram may be at `pos`: one of its words with white space after it.
---@param text string
---@param pos integer
---@return boolean
local function starts_styling(text, pos)
  local word, after = text:match("^(%a+)()", pos)
  return Text.STYLING_WORDS[word] == true and Blanks.after(text, after) ~= nil
end

---The position after the keyword of the diagram.
---@param text string
---@param measure mermaid_text.Measure
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_header(text, measure)
  local start = Blanks.skip(text, 1)
  if start > #text then
    return nil, errors.syntax("the diagram is empty")
  end
  local word, after = text:match("^([%w%-]*)()", start)
  if
    not Source.is_keyword(word, { "quadrantChart" })
    or not (after > #text or text:sub(after, after) == ";" or Blanks.after(text, after))
  then
    return nil, cannot_parse(text, start, measure)
  end
  return after
end

---Read the source of a quadrant chart.
---@param lines string[] as `read()` of lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@return mermaid_text.Quadrant|nil
---@return mermaid_text.Error|nil err
function M.parse(lines, measure)
  -- In one text, as a text in quotes and a point may be on several lines.
  local text = Text.quote_attributes(table.concat(lines, "\n"))
  local pos, err = read_header(text, measure)
  if not pos then
    return nil, err
  end
  ---@type mermaid_text.Quadrant
  local chart = { x = {}, y = {}, titles = {}, points = {} }
  while true do
    local start = Text.skip_decorations(text, pos, Blanks.skip)
    if start > #text then
      break
    end
    -- As long as the longest keyword with the character after it.
    local head = text:sub(start, start + 9):lower()
    local axis = head:match("^([xy])%-axis")
    local quadrant = head:match("^quadrant%-([1-4])")
    ---@type integer|nil
    local after
    if head:sub(1, 1) == ";" then
      after = start + 1
    elseif head:find("^title%f[^%w_]") then
      local value = Blanks.strip(text:match("^[^\n]*", start + #"title"))
      local title = Text.quoted_line(value:match('^"(`.*`)"$') or value)
      chart.title = title ~= "" and title or nil
      after = text:find("\n", start, true) or #text + 1
    elseif axis then
      after = read_axis(text, start + #"x-axis", chart[axis])
    elseif quadrant then
      local raw, raw_end = read_text(text, skip_in_line(text, start + #"quadrant-1"))
      if raw then
        chart.titles[tonumber(quadrant)] = lines_of(raw)
        after = after_statement(text, raw_end)
      end
    elseif head:find("^classdef%f[^%w_]") then
      after = text:match("^[^\n;]*()", start)
    else
      local raw, raw_end = read_text(text, start)
      local inside = raw and coordinates_start(text, raw_end)
      if raw and inside then
        local point, point_end, message = read_point(text, inside, line_of(raw), measure)
        if message then
          local _, breaks = text:sub(1, point_end - 1):gsub("\n", "")
          return nil, errors.at_line(errors.syntax(message), breaks + 1)
        end
        chart.points[#chart.points + 1] = point
        after = point and point_end
      elseif starts_styling(text, start) then
        -- Not for the name of a point, which may start with such a word (`style guide: [0.1, 0.2]`): with coordinates on
        -- the line, it is a point with a mistake.
        local line = Blanks.mask(text:match("^[^\n]*", start))
        if not line:find(":%s*%[") and not line:find("%[%s*[%d%.%-+]+%s*,") then
          after = start + #line
        end
      end
    end
    if not after then
      return nil, cannot_parse(text, start, measure)
    end
    pos = after
  end
  return chart
end

return M
