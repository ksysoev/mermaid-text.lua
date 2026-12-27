---@brief The parser of Ishikawa (fishbone) diagrams: the lines of a source to an effect and a tree of causes. It follows
--- the grammar of Mermaid 13 (packages/diagram-ishikawa/grammar/ishikawa.ebnf of its repository).
---
--- Every line is a text. The first one is the effect, on the line of the keyword or below it, and the others are its
--- causes. The indentation of a cause, counted in characters, is its place in the tree: its parent is the nearest cause
--- above it that is indented less. One that is indented no more than the first cause is at the top.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Source = require("mermaid_text.source")
local Styling = require("mermaid_text.styling")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

---@class mermaid_text.ishikawa.Cause
---@field label string[] its lines, at least one
---@field depth integer 1 for a cause at the top, else one more than its parent's
---@field parent? integer its index among the causes; nil for a cause at the top

---A cause comes after its parent, and after all that is below the causes above it.
---@class mermaid_text.ishikawa.Diagram
---@field effect string[] its lines, at least one
---@field causes mermaid_text.ishikawa.Cause[]

---The causes that the next one may be below, the last one and those above it in the tree.
---@class mermaid_text.ishikawa.Open
---@field index integer
---@field level integer how far it is to the right of the first cause, 1 for no further

-- The wide space of Chinese and Japanese (U+3000): white space to Mermaid, but not to Lua's `%s`.
local WIDE_SPACE = "\227\128\128"

---The text of a line, without the white space around it.
---@param line string
---@return string text
---@return integer indent the characters of white space before it
local function read_indent(line)
  local first, last, indent = 1, #line, 0
  while first <= last do
    if line:find("^%s", first) then
      first = first + 1
    elseif line:sub(first, first + 1) == Text.NBSP then
      first = first + #Text.NBSP
    elseif line:sub(first, first + 2) == WIDE_SPACE then
      first = first + #WIDE_SPACE
    else
      break
    end
    indent = indent + 1
  end
  while last >= first do
    if line:find("^%s", last) then
      last = last - 1
    elseif line:sub(last - 1, last) == Text.NBSP then
      last = last - #Text.NBSP
    elseif line:sub(last - 2, last) == WIDE_SPACE then
      last = last - #WIDE_SPACE
    else
      break
    end
  end
  return line:sub(first, last), indent
end

---`text` without the classes (`:::name`) and icons (`::icon(name)`) at its end.
---@param text string
---@return string
local function strip_decorations(text)
  -- Where the last classes and icons with nothing between them start and end.
  ---@type integer|nil, integer|nil
  local first, last
  local pos = 1
  while true do
    local found = text:find("::", pos, true)
    if not found then
      break
    end
    local after = text:match("^:::[%w_%-]+()", found)
    if not after and text:find("^::[iI][cC][oO][nN]%(", found) then
      local close = text:find(")", found, true)
      if not close then
        -- Nothing closes an icon further on either, and what is not closed is text.
        return text
      end
      after = close + 1
    end
    if not after then
      first, last = nil, nil
    elseif not first or text:match("^%s*()", last) ~= found then
      first = found
    end
    last = after
    pos = after or found + 1
  end
  if first and last > #text then
    return (read_indent(text:sub(1, first - 1)))
  end
  return text
end

---The lines of a label. Only a text that is a markdown string as a whole (``"`**text**`"``) is read as one.
---@param text string
---@param measure mermaid_text.Measure
---@return string[] lines at least one
local function read_label(text, measure)
  text = Text.keep_nbsp(text)
  local markdown = text:match('^"`(.*)`"$')
  local lines = Text.label_lines(markdown and Text.strip_markers(markdown) or text) or { "" }
  return Text.wrap(lines, Text.NOTE_WIDTH, measure)
end

---The text on the line of the keyword, and the line's number.
---@param lines string[]
---@param measure mermaid_text.Measure
---@return string|nil text
---@return integer lnum
---@return mermaid_text.Error|nil err
local function read_header(lines, measure)
  for lnum, line in ipairs(lines) do
    local header = read_indent(line)
    if header ~= "" then
      local word = header:match("^[^%s;]*")
      if not Source.is_keyword(word, { "ishikawa" }) then
        return nil, lnum, errors.cannot_parse(header, measure, lnum)
      end
      return header:sub(#word + 1), lnum
    end
  end
  return nil, 1, errors.syntax("the diagram is empty")
end

---Read the source of an Ishikawa diagram.
---@param lines string[] as `read()` of lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@return mermaid_text.ishikawa.Diagram|nil
---@return mermaid_text.Error|nil err
function M.parse(lines, measure)
  local header, header_lnum, err = read_header(lines, measure)
  if not header then
    return nil, err
  end
  local classes = Styling.defined_classes(lines)
  ---@type string[]|nil
  local effect
  ---@type mermaid_text.ishikawa.Cause[]
  local causes = {}
  ---@type mermaid_text.ishikawa.Open[]
  local open = {}
  -- The indentation of the first cause.
  ---@type integer|nil
  local baseline
  for lnum = header_lnum, #lines do
    local text, indent = read_indent(lnum == header_lnum and header or lines[lnum])
    if text:lower():find("^ishikawa%f[^%w_]") then
      -- As in Mermaid, where the keyword is one in any case.
      return nil, errors.at_line(errors.syntax("a text starts with the keyword `ishikawa`"), lnum)
    end
    text = Styling.is_statement(text, classes) and "" or strip_decorations(text)
    if text ~= "" and not effect then
      effect = read_label(text, measure)
    elseif text ~= "" then
      baseline = baseline or indent
      local level = math.max(1, indent - baseline + 1)
      while #open > 0 and open[#open].level >= level do
        open[#open] = nil
      end
      local parent = open[#open]
      causes[#causes + 1] =
        { label = read_label(text, measure), depth = #open + 1, parent = parent and parent.index or nil }
      open[#open + 1] = { index = #causes, level = level }
    end
  end
  if not effect then
    return nil, errors.syntax("the diagram has no effect")
  end
  return { effect = effect, causes = causes }
end

return M
