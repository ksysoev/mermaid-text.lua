---@brief The parser of sankey diagrams: the lines of a source to its flows, by source, and its nodes with what flows in and
--- out of them. It follows the grammar of Mermaid 13 (packages/diagram-sankey/grammar/sankey.ebnf of its repository).
---
--- The body is CSV, with a flow in each row: `source,target,value`. A name may be in double quotes, with commas, line breaks
--- and `""` (a `"`) in it. Styling, which Mermaid does not have here, is ignored as in the other types.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Source = require("mermaid_text.source")
local Styling = require("mermaid_text.styling")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

---@class mermaid_text.sankey.Node
---@field label string one line; may be empty
---@field inflow number the sum of the values that flow into it
---@field outflow number the sum of those that flow out of it

---@class mermaid_text.sankey.Flow
---@field target mermaid_text.sankey.Node
---@field value number 0 or more, not infinite

---The flows out of a node.
---@class mermaid_text.sankey.Group
---@field source mermaid_text.sankey.Node
---@field flows mermaid_text.sankey.Flow[] in the order of the source; at least one

---@class mermaid_text.Sankey
---@field nodes mermaid_text.sankey.Node[] in the order they are first named in
---@field groups mermaid_text.sankey.Group[] in the order of their first flows; at least one
---@field flows integer the number of all flows

---A field of a row as it is written.
---@class mermaid_text.sankey.Field
---@field text string without the white space around it, and with `""` read as `"`
---@field quoted boolean
---@field first integer the position of its text, or of the quote before it

---Read the field at `pos`, in quotes or up to the next comma or the end of the line.
---@param text string
---@param pos integer
---@return mermaid_text.sankey.Field|nil field nil when it is empty, or its quotes are not closed
---@return integer after the position after the field, and the classes, icons and white space after its quotes
local function read_field(text, pos)
  local line = text:match('^[^,"\n]*', pos)
  local blanks = Text.skip_blanks(line, 1) - 1
  if blanks < #line then
    return { text = Text.strip(line), quoted = false, first = pos + blanks }, pos + #line
  elseif text:sub(pos + #line, pos + #line) ~= '"' then
    -- As in Mermaid, a field may be blank, but not empty.
    return #line > 0 and { text = "", quoted = false, first = pos } or nil, pos + #line
  end
  local open = pos + #line
  local close = text:find('"', open + 1, true)
  while close and text:sub(close + 1, close + 1) == '"' do
    close = text:find('"', close + 2, true)
  end
  if not close or close == open + 1 then
    return nil, pos
  end
  local value = Text.strip(text:sub(open + 1, close - 1)):gsub('""', '"')
  local rest = text:match("^[^,\n]*", close + 1)
  return { text = value, quoted = true, first = open }, close + Text.skip_decorations(rest, 1)
end

---`name` without the classes (`:::name`) and icons (`::icon(name)`) at its end.
---@param name string
---@return string
local function without_decorations(name)
  local found = name:find("::", 1, true)
  while found do
    local after = Text.skip_decorations(name, found)
    if after > #name then
      return (Text.strip(name:sub(1, found - 1)))
    end
    found = name:find("::", math.max(after, found + 1), true)
  end
  return name
end

---The name of a node as it is shown. Only one in quotes may be a markdown string.
---@param name string
---@param quoted boolean
---@return string label one line
local function label_of(name, quoted)
  if quoted then
    return Text.quoted_line(name)
  end
  local label = table.concat(Text.label_lines(name) or {}, " "):gsub(" +", " ")
  return (Text.strip(label))
end

---Read a value: the whole of `text` must be a number, where Mermaid leaves out what comes after one.
---@param text string
---@param measure mermaid_text.Measure
---@return number|nil
---@return mermaid_text.Error|nil err
local function read_value(text, measure)
  local after = text:match("^[%+%-]?%d+%.?%d*()") or text:match("^[%+%-]?%.%d+()")
  after = after and (text:match("^[eE][%+%-]?%d+()", after) or after)
  local quoted = Text.clip(text, measure)
  if not after or after <= #text then
    return nil, errors.syntax(('the value of a flow must be a number, not "%s"'):format(quoted))
  end
  -- Lua 5.4 has integers, whose sums may overflow.
  local value = tonumber((text:gsub("^%+", ""))) + 0.0
  if value < 0 then
    return nil, errors.syntax(("the value of a flow must not be negative, not %s"):format(quoted))
  elseif value == math.huge then
    return nil, errors.too_large(("too large to draw (a value of %s)"):format(quoted))
  end
  return value
end

---Whether `line` styles something, as in the other types. To Mermaid it is a row, so one that may be a row with a mistake
---is none: `class action,Power plant`.
---@param line string without white space around it
---@param classes table<string, boolean> the classes that are defined
---@return boolean
local function is_styling(line, classes)
  local word = line:match("^(%a+)%s")
  if not word or not Text.STYLING_WORDS[word] then
    return false
  elseif word == "classDef" then
    return true
  elseif word == "style" or word == "linkStyle" then
    local property = line:match("%s([%a%-]+)%s*:[^:]")
    return property ~= nil and Styling.is_property(property)
  elseif not line:find(",", 1, true) then
    return line:find("^%a+%s+%S+%s+%S") ~= nil
  end
  return Styling.is_statement(line, classes) or line:find("^links%s+[^%s:]+%s*:%s*{") ~= nil
end

---Read the row at `pos`.
---@param text string
---@param pos integer
---@return mermaid_text.sankey.Field[]|nil fields the names of the source and the target; nil when there is no row
---@return mermaid_text.sankey.Field|nil value
---@return integer after the end of the line that the row ends on
local function read_row(text, pos)
  ---@type mermaid_text.sankey.Field[]
  local names = {}
  for index = 1, 2 do
    local field, after = read_field(text, pos)
    if not field or text:sub(after, after) ~= "," then
      return nil, nil, pos
    end
    names[index], pos = field, after + 1
  end
  local value, after = read_field(text, pos)
  if not value then
    return nil, nil, pos
  end
  local extra = not value.quoted and value.text:find("[:%%][:%%]")
  if extra then
    -- A class, an icon or a comment.
    value.text, after = Text.strip(value.text:sub(1, extra - 1)), value.first + extra - 1
  end
  local stop = Text.line_end(text, after)
  local rest = text:sub(after, stop - 1)
  local from = Text.skip_decorations(rest, 1)
  if value.text == "" or (from <= #rest and rest:sub(from, from + 1) ~= "%%") then
    return nil, nil, pos
  end
  return names, value, stop
end

---Read the source of a sankey diagram.
---@param lines string[] as `read()` of lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@return mermaid_text.Sankey|nil
---@return mermaid_text.Error|nil err
function M.parse(lines, measure)
  -- In one text, as a name may be on several lines.
  local text = Text.quote_attributes(table.concat(lines, "\n"))
  local classes = Styling.classes(lines)
  ---@type mermaid_text.Sankey
  local chart = { nodes = {}, groups = {}, flows = 0 }
  ---@type table<string, mermaid_text.sankey.Node>, table<mermaid_text.sankey.Node, mermaid_text.sankey.Group>
  local known, groups = {}, {}

  ---@param field mermaid_text.sankey.Field
  ---@return mermaid_text.sankey.Node
  local function node_of(field)
    local name = field.quoted and field.text or without_decorations(field.text)
    local node = known[name]
    if not node then
      node = { label = label_of(name, field.quoted), inflow = 0, outflow = 0 }
      known[name] = node
      chart.nodes[#chart.nodes + 1] = node
    end
    return node
  end

  local pos, started = 1, false
  while pos <= #text do
    local stop = Text.line_end(text, pos)
    local line = Text.strip(text:sub(pos, stop - 1))
    if not started and line ~= "" then
      if not Source.is_keyword(line, { "sankey" }) then
        return nil, errors.cannot_parse(line, measure, Text.line_of(text, pos))
      end
      started = true
    elseif Text.skip_decorations(line, 1) <= #line and not is_styling(line, classes) then
      if Text.opens_block(text, Text.skip_blanks(text, pos)) then
        return nil, errors.not_supported("blocks between `---` in a diagram are", Text.line_of(text, pos))
      end
      local names, field, after = read_row(text, pos)
      if not names or not field then
        return nil, errors.cannot_parse(line, measure, Text.line_of(text, pos))
      end
      local value, err = read_value(field.text, measure)
      if not value then
        return nil, err and errors.at_line(err, Text.line_of(text, field.first))
      end
      local source, target = node_of(names[1]), node_of(names[2])
      source.outflow, target.inflow = source.outflow + value, target.inflow + value
      if math.max(source.outflow, target.inflow) == math.huge then
        local too_large = errors.too_large("too large to draw (a total too large for a number)")
        return nil, errors.at_line(too_large, Text.line_of(text, field.first))
      end
      local group = groups[source]
      if not group then
        group = { source = source, flows = {} }
        groups[source] = group
        chart.groups[#chart.groups + 1] = group
      end
      group.flows[#group.flows + 1] = { target = target, value = value }
      chart.flows, stop = chart.flows + 1, after
    end
    pos = stop + 1
  end
  if not started then
    return nil, errors.syntax("the diagram is empty")
  elseif chart.flows == 0 then
    return nil, errors.syntax("the diagram has no flows")
  end
  return chart
end

return M
