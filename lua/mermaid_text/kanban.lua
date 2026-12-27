---@brief The parser of Mermaid's kanban boards: source lines to columns with their tasks. An item is a line `id[text]`,
--- or only an id, which is then its text too, or only a text in brackets; `@{ … }` after it is its metadata
--- (lua/mermaid_text/metadata.lua). The items indented like the first one are columns, and those indented more are tasks
--- of the column above them, however deep.
---
--- As in Mermaid, all brackets mean the same, any closing one ends a text, and a column whose id was used before is that
--- column again: its tasks are added there, and a new title replaces the old one. Classes, icons and styling statements
--- are read and left out. Errors are returned, not thrown.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Metadata = require("mermaid_text.metadata")
local Scan = require("mermaid_text.flow_scanner")
local Source = require("mermaid_text.source")
local Styling = require("mermaid_text.styling")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local fail, unsupported, cannot_parse = Scan.fail, Scan.unsupported, Scan.cannot_parse

local M = {}

---@class mermaid_text.kanban.Task
---@field text string[] the lines of its description
---@field details? string its ticket, assignee and priority, on one line

---@class mermaid_text.kanban.Column
---@field title string[] its lines
---@field tasks mermaid_text.kanban.Task[]

---@class mermaid_text.Kanban
---@field columns mermaid_text.kanban.Column[] at least one

---A line that is a column or a task.
---@class mermaid_text.kanban.Item
---@field id string
---@field text string[] its lines
---@field named boolean whether the text is not just the id
---@field data mermaid_text.metadata.Data

---The brackets, the longer ones first.
---@type string[]
local OPENERS = { "^%-%)()", "^%(%-()", "^%(%(()", "^%)%)()", "^{{()", "^%(()", "^%)()", "^%[()" }
---@type string[]
local CLOSERS = { "^%(%-()", "^%(%(()", "^%)%)()", "^}}()", "^%(()", "^%)()", "^%]()" }

-- An id ends at a bracket or an `@`.
local ID = "^[^%[%](){}@]*"
-- What an unquoted text in brackets may not have.
local TEXT = "^[^%](){}]*"
-- Classes after the brackets or the metadata of an item.
local CLASSES = "^%s*:::[^%[%](){}@:]*()"

---The position after the first of `patterns` that `text` has at `pos`.
---@param text string
---@param pos integer
---@param patterns string[] each with a position capture at its end
---@return integer|nil
local function after_any(text, pos, patterns)
  for _, pattern in ipairs(patterns) do
    local after = text:match(pattern, pos)
    if after then
      return after
    end
  end
end

---Whether one of the lines below the scanner's has `quote`.
---@param scanner mermaid_text.metadata.Scanner
---@param quote string
---@return boolean
local function closed_below(scanner, quote)
  for lnum = scanner.lnum + 1, #scanner.lines do
    if scanner.lines[lnum]:find(quote, 1, true) then
      return true
    end
  end
  return false
end

---Whether the unquoted text that is open at the end of the scanner's line goes on over the lines below. One that comes
---to another opening bracket first is taken for a text that nobody closed.
---@param scanner mermaid_text.metadata.Scanner
---@return boolean
local function goes_on(scanner)
  for lnum = scanner.lnum + 1, #scanner.lines do
    local bracket = scanner.lines[lnum]:match("[%[%](){}]")
    if bracket then
      return bracket == "]" or bracket == ")" or bracket == "}"
    end
  end
  return false
end

---Read the text in the brackets that are open at the scanner's position, and their end.
---@param scanner mermaid_text.metadata.Scanner
---@return string|nil raw
---@return mermaid_text.Error|nil err
local function read_text(scanner)
  local text, start = scanner.text, scanner.pos
  ---@type string, integer
  local raw, pos
  if text:sub(start, start) == '"' then
    local close = text:find('"', start + 1, true)
    if not close then
      if closed_below(scanner, '"') then
        return unsupported(scanner, "texts of several lines are")
      end
      return cannot_parse(scanner)
    end
    raw, pos = text:sub(start + 1, close - 1), close + 1
    if raw:sub(1, 1) == "`" then
      return unsupported(scanner, "markdown strings are")
    end
  else
    raw = text:match(TEXT, start)
    pos = start + #raw
    if pos > #text and goes_on(scanner) then
      return unsupported(scanner, "texts of several lines are")
    end
  end
  local after = after_any(text, pos, CLOSERS)
  if not after then
    return cannot_parse(scanner)
  end
  scanner.pos = after
  return raw
end

---The lines of `raw`, a text of an item. A blank one is an error.
---@param scanner mermaid_text.metadata.Scanner
---@param raw string
---@return string[]|nil
---@return mermaid_text.Error|nil err
local function read_lines(scanner, raw)
  local lines = Text.label_lines(Text.keep_nbsp(raw))
  if not lines then
    return Scan.no_text(scanner, raw, "an item has no text")
  end
  return lines
end

---Read the item at the scanner's position, to the end of its line, or of the last line of its metadata.
---@param scanner mermaid_text.metadata.Scanner
---@return mermaid_text.kanban.Item|nil
---@return mermaid_text.Error|nil err
local function read_item(scanner)
  local lnum = scanner.lnum
  local id = ""
  if not scanner.text:find("^%-%)", scanner.pos) then
    id = scanner.text:match(ID, scanner.pos)
    scanner.pos = scanner.pos + #id
    -- To Mermaid the class is a part of the id. A `:::` with more than a name after it is text.
    id = Text.trim(id)
    id = Text.trim(id:match("^(.-):::[%w_%-]+$") or id)
  end
  ---@type string|nil, mermaid_text.Error|nil
  local raw, err = id, nil
  local opened = after_any(scanner.text, scanner.pos, OPENERS)
  if opened then
    scanner.pos = opened
    raw, err = read_text(scanner)
    if not raw then
      return nil, err
    end
  elseif id == "" then
    return cannot_parse(scanner)
  end
  ---@cast raw string
  ---@type string[]|nil
  local lines
  lines, err = read_lines(scanner, raw)
  if not lines then
    return nil, err
  end
  scanner.pos = scanner.text:match(CLASSES, scanner.pos) or scanner.pos
  local data
  data, err = Metadata.read(scanner)
  if not data then
    return nil, err
  end
  scanner.pos = scanner.text:match(CLASSES, scanner.pos) or scanner.pos
  local rest = Text.trim(scanner.text:sub(scanner.pos))
  if rest ~= "" and not rest:find("^::icon%([^)]*%)$") then
    return cannot_parse(scanner)
  end

  local shape, label = data.shape, data.label
  if shape and (shape ~= shape:lower() or shape:find("_", 1, true)) then
    local message = ('"%s" is no node shape'):format(Text.clip(shape, scanner.measure))
    return nil, errors.at_line(errors.syntax(message), lnum)
  end
  if label then
    if label:sub(1, 1) == "`" then
      return nil, errors.not_supported("markdown strings are", lnum)
    end
    lines = Text.label_lines(Text.keep_nbsp(label))
    if not lines then
      return nil, errors.at_line(errors.unsupported("an item has no text"), lnum)
    end
  end
  return { id = id ~= "" and id or raw, text = lines, named = opened ~= nil or label ~= nil, data = data }
end

---`value`, one of the metadata, on one line and after `sign`, unless it starts with it.
---@param value string|false|nil
---@param sign string
---@return string|nil
local function detail(value, sign)
  local lines = value and Text.label_lines(Text.keep_nbsp(value))
  if not lines then
    return nil
  end
  local text = table.concat(lines, " ")
  return text:sub(1, #sign) == sign and text or sign .. text
end

---The last line of a task: `#ticket  @assigned  priority`, or nil when it has none of them.
---@param data mermaid_text.metadata.Data
---@return string|nil
local function details(data)
  local parts = {}
  parts[#parts + 1] = detail(data.ticket, "#")
  parts[#parts + 1] = detail(data.assigned, "@")
  parts[#parts + 1] = detail(data.priority, "")
  return #parts > 0 and table.concat(parts, "  ") or nil
end

---How far `line` is indented: a tab and a no-break space count as one, as in Mermaid.
---@param line string
---@return integer
local function indentation(line)
  return #line:gsub(Text.NBSP, " "):match("^%s*")
end

---Read a kanban board.
---@param source string[] its lines, as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure what cuts the text an error quotes
---@return mermaid_text.Kanban|nil
---@return mermaid_text.Error|nil err
function M.parse(source, measure)
  local lines = util.copy(source)
  local lnum = 1
  while lines[lnum] and Text.trim(lines[lnum]) == "" do
    lnum = lnum + 1
  end
  local header = Text.trim(lines[lnum] or "")
  local word = header:match("^%S*")
  if not Source.is_keyword(word, { "kanban" }) then
    return nil, errors.cannot_parse(header, measure, lnum)
  end
  -- The first column may be on the line of the keyword.
  lines[lnum] = header:sub(#word + 1)

  local classes = Styling.classes(lines)
  ---@type mermaid_text.kanban.Column[]
  local columns = {}
  ---@type table<string, mermaid_text.kanban.Column>
  local by_id = {}
  ---@type mermaid_text.kanban.Column
  local column
  ---@type integer|nil
  local level
  while lnum <= #lines do
    local text = Text.trim(lines[lnum])
    local decorates = text:find("^:::") or text:find("^::icon%(")
    if text ~= "" and not decorates and not Styling.is_statement(text, classes) then
      local indent = indentation(lines[lnum])
      level = level or indent
      ---@type mermaid_text.metadata.Scanner
      local scanner = { text = text, pos = 1, lnum = lnum, measure = measure, lines = lines }
      if indent < level then
        return fail(scanner, "the item is indented less than the first column")
      end
      local item, err = read_item(scanner)
      if not item then
        return nil, err
      end
      if indent > level then
        column.tasks[#column.tasks + 1] = { text = item.text, details = details(item.data) }
      else
        local known = by_id[item.id]
        column = known or { title = item.text, tasks = {} }
        if not known then
          by_id[item.id], columns[#columns + 1] = column, column
        elseif item.named then
          column.title = item.text
        end
      end
      lnum = scanner.lnum
    end
    lnum = lnum + 1
  end
  if #columns == 0 then
    return nil, errors.syntax("the board has no columns")
  end
  return { columns = columns }
end

return M
