---@brief The parser of Mermaid's treeView diagrams: source lines to the entries of a tree
--- (lua/mermaid_text/tree.lua). The levels are given by indentation, or by box-drawing connectors (`├──`, `└──`, `│`
--- and the heavy ones), as `tree` prints them. A diagram with a connector at the start of any of its lines is read in
--- the second way. After a name come its annotations: `## description`, and `icon(name)` and `:::class`, which draw
--- nothing.
---
--- Mermaid puts an entry under the nearest one above it that is indented less, whatever the widths. Here a level is as
--- wide as the first one or less, and a line further to the left is in line with one above it: what is not is a
--- mistake in the source.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local M = {}

---@class mermaid_text.TreeView
---@field entries mermaid_text.tree.Entry[] at least one
---@field title? string the text of its `title` statement, empty for one without a text

---The levels that are open at a line: where a next line may be.
---@class mermaid_text.treeview.Levels
---@field columns integer[] where the entries of each level start, from the outermost
---@field step? integer how much further to the right the first line one level deeper was

---The connectors, light and heavy, by their bytes.
---@type table<string, "branch"|"line"|"dash">
local CONNECTORS = {
  ["├"] = "branch",
  ["└"] = "branch",
  ["┣"] = "branch",
  ["┗"] = "branch",
  ["│"] = "line",
  ["┃"] = "line",
  ["─"] = "dash",
  ["━"] = "dash",
}
-- The bytes of each of them.
local CONNECTOR_BYTES = 3

-- The columns between two tab stops, among connectors.
local TAB_WIDTH = 4

-- A character of a line without a branch that draws nothing: `─`, `━`, `│` or `┃`.
local PLAIN_CONNECTOR = "\226\148[\128-\131]"

---The connector at `pos`.
---@param line string
---@param pos integer
---@return "branch"|"line"|"dash"|nil
local function connector(line, pos)
  return CONNECTORS[line:sub(pos, pos + CONNECTOR_BYTES - 1)]
end

---Read the white space and connectors that `line` starts with.
---@param line string
---@return integer column of the branch, or of the text when there is none
---@return integer pos of the text
---@return boolean branched whether there is a branch (`├──`, `└──`) before the text
local function read_connectors(line)
  local column, pos = 0, 1
  while true do
    local char = line:sub(pos, pos)
    if char == " " then
      column, pos = column + 1, pos + 1
    elseif char == "\t" then
      column, pos = column + TAB_WIDTH - column % TAB_WIDTH, pos + 1
    elseif connector(line, pos) == "line" then
      column, pos = column + 1, pos + CONNECTOR_BYTES
    else
      break
    end
  end
  if connector(line, pos) ~= "branch" then
    return column, pos, false
  end
  repeat
    pos = pos + CONNECTOR_BYTES
  until connector(line, pos) ~= "dash"
  return column, line:match("^%s*()", pos), true
end

---The level of an entry that starts at `column`, 1 for the outermost. The levels below it are closed.
---@param levels mermaid_text.treeview.Levels
---@param column integer
---@return integer|nil level
---@return string|nil message what is wrong with the column
local function level_at(levels, column)
  local columns = levels.columns
  local last = columns[#columns]
  if not last then
    columns[1] = column
  elseif column > last then
    levels.step = levels.step or column - last
    if column - last > levels.step then
      return nil, "the indentation skips a level"
    end
    columns[#columns + 1] = column
  else
    while #columns > 0 and columns[#columns] > column do
      columns[#columns] = nil
    end
    if columns[#columns] ~= column then
      return nil, "the indentation is that of no level above"
    end
  end
  return #columns
end

---`text` as it is drawn: with the characters of its entity codes, and a space for each control character.
---@param text string
---@return string
local function shown(text)
  return (text:gsub("#(%w+);", Text.entity):gsub("%c", " "))
end

---The position after the annotation at `pos`, which is after white space, or nil when there is none.
---@param line string
---@param pos integer
---@return integer|nil after
---@return string|nil description
local function annotation(line, pos)
  local after = line:match("^:::[ \t]*[%a_][%w_%-]*()", pos)
    or line:match("^icon%([%w_%-]*%)()", pos)
    or line:match("^icon%([%w_%-]*:[%w_%-]+%)()", pos)
  if after then
    return after
  end
  local description = line:match("^##(.*)$", pos)
  if description then
    return #line + 1, util.trim(description)
  end
end

---Read the annotations from `pos` to the end of `line` into `entry`.
---@param entry mermaid_text.tree.Entry
---@param line string
---@param pos integer
---@return boolean read whether there is nothing else
local function read_annotations(entry, line, pos)
  while line:find("%S", pos) do
    local start = line:match("^[ \t]+()", pos)
    local after, description = nil, nil
    if start then
      after, description = annotation(line, start)
    end
    if not after then
      return false
    end
    if description then
      entry.description = description ~= "" and shown(description) or nil
    end
    pos = after
  end
  return true
end

---Where a name without quotes that starts at `pos` ends: before the white space in front of an annotation, or of a
---text that starts like an icon.
---@param line string
---@param pos integer
---@return integer last
local function name_end(line, pos)
  local from = pos
  while true do
    local first, last = line:find("[ \t]+", from)
    if not first or not last then
      return #line
    end
    if annotation(line, last + 1) or line:find("^icon%(", last + 1) then
      return first - 1
    end
    from = last + 1
  end
end

---Whether one of the lines after line `lnum` has `quote`.
---@param lines string[]
---@param lnum integer
---@param quote string
---@return boolean
local function closed_below(lines, lnum, quote)
  for index = lnum + 1, #lines do
    if lines[index]:find(quote, 1, true) then
      return true
    end
  end
  return false
end

---Read the entry of line `lnum`, whose name starts at `pos`.
---@param lines string[]
---@param lnum integer
---@param pos integer
---@param measure mermaid_text.Measure
---@return mermaid_text.tree.Entry|nil entry its depth is 0
---@return mermaid_text.Error|nil err
local function read_entry(lines, lnum, pos, measure)
  local line = lines[lnum]
  local quote = line:match("^[\"']", pos)
  ---@type string, integer
  local name, after
  if quote then
    local close = line:find(quote, pos + 1, true)
    if not close then
      if closed_below(lines, lnum, quote) then
        return nil, errors.not_supported("quoted texts of several lines are", lnum)
      end
      return nil, errors.cannot_parse(line:sub(pos), measure, lnum)
    end
    name, after = line:sub(pos + 1, close - 1), close + 1
    if name:find("^`[^`]*`/?$") then
      return nil, errors.not_supported("markdown strings are", lnum)
    elseif Text.trim(name) == "" then
      return nil, errors.not_supported("blank names are", lnum)
    end
  elseif line:find("^:::", pos) or line:find("^icon%(", pos) or line:find("^##", pos) then
    return nil, errors.cannot_parse(line:sub(pos), measure, lnum)
  else
    local last = name_end(line, pos)
    name, after = line:sub(pos, last), last + 1
  end
  local entry = { depth = 0, name = shown(name) }
  if not read_annotations(entry, line, after) then
    return nil, errors.cannot_parse(util.trim(line:sub(after)), measure, lnum)
  end
  return entry
end

---The names of the classes that the `classDef` statements of `lines` define.
---@param lines string[]
---@return table<string, boolean>
local function defined_classes(lines)
  local classes = {}
  for _, line in ipairs(lines) do
    for name in (line:match("^%s*classDef%s+([%w_,%-]+)%s+[%a%-]+%s*:[^:]") or ""):gmatch("[^,]+") do
      classes[name] = true
    end
  end
  return classes
end

---Whether `text`, a line, is a styling statement of the other diagram types. To Mermaid it is a name here, so
---only a line with all the parts of a statement is one: `style guide` and `class notes` are names, and the `:::` of a
---class is no `:` of a style.
---@param text string without white space around it
---@param classes table<string, boolean> the classes that are defined
---@return boolean
local function is_styling(text, classes)
  local class = text:match("^class%s+[^%s\"']+%s+([%w_%-]+);?$")
  return text:find("^classDef%s+[%w_,%-]+%s+[%a%-]+%s*:[^:]") ~= nil
    or text:find("^style%s+%S+%s+[%a%-]+%s*:[^:]") ~= nil
    or text:find('^click%s+%S+%s+"') ~= nil
    or text:find("^click%s+%S+%s+href%s") ~= nil
    or text:find("^click%s+%S+%s+call%s") ~= nil
    or (class ~= nil and classes[class] == true)
end

---The lines of the diagram that have entries or a title: the others are blank. No-break spaces are plain ones, as
---`tree` puts them between its connectors, and no line ends in white space.
---@param lines string[]
---@return string[] kept as many as `lines`
---@return boolean connected whether the levels are given by connectors
local function read_lines(lines)
  local classes = defined_classes(lines)
  local kept = {}
  local connected = false
  for lnum, raw in ipairs(lines) do
    local line = raw:gsub(Text.NBSP, " ")
    kept[lnum] = is_styling(util.trim(line), classes) and "" or line:match("^.*%S") or ""
    connected = connected or select(3, read_connectors(kept[lnum]))
  end
  return kept, connected
end

---Read the lines of a diagram whose levels are given by connectors, from line `from` on.
---@param lines string[]
---@param from integer
---@param measure mermaid_text.Measure
---@return mermaid_text.tree.Entry[]|nil
---@return mermaid_text.Error|nil err
local function read_connected(lines, from, measure)
  ---@type mermaid_text.tree.Entry[]
  local entries = {}
  ---@type mermaid_text.treeview.Levels
  local levels = { columns = {} }
  -- The depth of the entries that the outermost connectors are of, less one: 1 below a root without a connector.
  local base = 0
  for lnum = from, #lines do
    local line = lines[lnum]
    local column, pos, branched = read_connectors(line)
    -- A line of only `│` and `─` is decoration.
    if branched or line:gsub(PLAIN_CONNECTOR, ""):find("%S") then
      if pos > #line then
        return nil, errors.at_line(errors.syntax("a connector has no name after it"), lnum)
      elseif not branched and pos > 1 then
        return nil, errors.at_line(errors.syntax("an indented name has no connector before it"), lnum)
      end
      local entry, err = read_entry(lines, lnum, pos, measure)
      if not entry then
        return nil, err
      end
      if branched then
        local level, message = level_at(levels, column)
        local above = entries[#entries] and entries[#entries].depth or 0
        if level and level + base > above + 1 then
          level, message = nil, "the indentation skips a level"
        end
        if not level then
          return nil, errors.at_line(errors.syntax(message --[[@as string]]), lnum)
        end
        entry.depth = level + base
      else
        entry.depth, base = 1, 1
        levels.columns = { levels.columns[1] }
      end
      entries[#entries + 1] = entry
    end
  end
  return entries
end

---Read the lines of a diagram whose levels are given by indentation, from line `from` on.
---@param lines string[]
---@param from integer
---@param measure mermaid_text.Measure
---@return mermaid_text.tree.Entry[]|nil
---@return mermaid_text.Error|nil err
local function read_indented(lines, from, measure)
  ---@type mermaid_text.tree.Entry[]
  local entries = {}
  ---@type mermaid_text.treeview.Levels
  local levels = { columns = {} }
  -- The white space of the indentation: a tab or a space.
  ---@type string|nil
  local blank
  for lnum = from, #lines do
    local line = lines[lnum]
    local indent, pos = line:match("^(%s*)()")
    local previous = entries[#entries]
    -- Annotations on a line of their own belong to the entry above.
    if pos <= #line and not (previous and pos > 1 and read_annotations(previous, line, 1)) then
      blank = blank or indent:match("^[ \t]")
      if blank and indent:find("[^" .. blank .. "]") then
        return nil, errors.at_line(errors.syntax("the indentation mixes tabs and spaces"), lnum)
      end
      local level, message = level_at(levels, #indent)
      if not level then
        return nil, errors.at_line(errors.syntax(message --[[@as string]]), lnum)
      end
      local entry, err = read_entry(lines, lnum, pos, measure)
      if not entry then
        return nil, err
      end
      entry.depth = level
      entries[#entries + 1] = entry
    end
  end
  return entries
end

---Read a treeView diagram.
---@param source string[] its lines, as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure what cuts the text an error quotes
---@return mermaid_text.TreeView|nil
---@return mermaid_text.Error|nil err
function M.parse(source, measure)
  local lines, connected = read_lines(source)
  local lnum = 1
  while lines[lnum] and util.trim(lines[lnum]) == "" do
    lnum = lnum + 1
  end
  local header = util.trim(lines[lnum] or "")
  if not Source.is_keyword(header, { "treeView" }) then
    return nil, errors.cannot_parse(header, measure, lnum)
  end
  lnum = lnum + 1

  -- As in Mermaid, `title` starts a statement before the first entry only.
  ---@type string|nil
  local title
  while lines[lnum] do
    local text = util.trim(lines[lnum])
    local value = (text .. " "):match("^title%s(.*)$")
    if value then
      title = shown(util.trim(value))
    elseif text ~= "" then
      break
    end
    lnum = lnum + 1
  end

  local read = connected and read_connected or read_indented
  local entries, err = read(lines, lnum, measure)
  if not entries then
    return nil, err
  end
  if #entries == 0 then
    return nil, errors.syntax("the diagram has no entries")
  end
  return { entries = entries, title = title }
end

return M
