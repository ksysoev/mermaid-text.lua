---@brief The parser of Mermaid's kanban boards: source lines to columns with their tasks. An item is a line `id[text]`,
--- or only an id, which is then its text too, or only a text in brackets; `@{ … }` after it is its metadata
--- (lua/mermaid_text/metadata.lua). The items indented like the first one are columns, and those indented more are tasks
--- of the column above them, however deep.
---
--- As in Mermaid, all brackets mean the same, any closing one ends a text, and a column whose id was used before is that
--- column again: its tasks are added there, and a new title replaces the old one. A text goes on over lines until it is
--- closed. Classes, icons and styling statements are read and left out. Comments and the texts for screen readers are
--- skipped here, as only the parser knows which lines are in the text of an item. Errors are returned, not thrown.
---
--- White space is all of lua/mermaid_text/blanks.lua, but in metadata.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Blanks = require("mermaid_text.blanks")
local Metadata = require("mermaid_text.metadata")
local Scan = require("mermaid_text.flow_scanner")
local Source = require("mermaid_text.source")
local Styling = require("mermaid_text.styling")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local fail, cannot_parse = Scan.fail, Scan.cannot_parse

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

---The line being read, or the last one of what goes on over several.
---@class mermaid_text.kanban.Scanner: mermaid_text.metadata.Scanner
---@field left_out table<integer, boolean>
---@field plain string[] the lines before their attributes got single quotes, each as long as in `lines`
---@field metadata string[] the lines as they are read in metadata

---The brackets, the longer ones first.
---@type string[]
local OPENERS = { "^%-%)()", "^%(%-()", "^%(%(()", "^%)%)()", "^{{()", "^%(()", "^%)()", "^%[()" }
---@type string[]
local CLOSERS = { "^%(%-()", "^%(%(()", "^%)%)()", "^}}()", "^%(()", "^%)()", "^%]()" }

-- An id ends at a bracket or an `@`.
local ID = "^[^%[(){}@]*"
-- What ends a text in brackets, by what it starts with.
---@type table<string, string>
local ENDS = { [""] = "[%]()}]", ['"'] = '"', ['"`'] = '["`]' }
-- Classes after the brackets or the metadata of an item.
local CLASSES = "^%s*:::[^%[%](){}@:%%]*()"
-- The white space before a comment that ends a line, and all after it.
local COMMENT = "%s%%%%.*$"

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

---`line`, one of metadata, with the attributes of its HTML tags in two single quotes each where a text in single quotes
---is around the tag: one would end that text.
---@param line string with the attributes in single quotes
---@param plain string the same as it is written, as long as `line`
---@return string
local function double_quotes(line, plain)
  return (
    line:gsub("()(<%w[^<>]*>)", function(pos, tag)
      if not plain:sub(1, pos - 1):find(":%s*'[^']*$") then
        return tag
      end
      return (plain:sub(pos, pos + #tag - 1):gsub('="([^"]*)"', "=''%1''"))
    end)
  )
end

---Whether an HTML tag is open after `part`, a piece of a text.
---@param part string
---@param open boolean whether one is open before it
---@return boolean
local function in_tag(part, open)
  local last = part:match(".*()[<>]")
  if not last then
    return open
  end
  return part:find("^<%w", last) ~= nil
end

---Read the text in the brackets that are open at the scanner's position, and their end, which may be on a line below.
---The attributes of a tag on one line have single quotes already. Those of a tag over several lines get them here.
---@param scanner mermaid_text.kanban.Scanner
---@return string|nil raw with its line breaks
---@return boolean|nil markdown whether it is a markdown string
---@return mermaid_text.Error|nil err
local function read_text(scanner)
  local opener = scanner.text:match('^"`?', scanner.pos) or ""
  local closer = opener:reverse()
  local text, pos, lnum = scanner.raw, scanner.pos + #opener, scanner.lnum
  ---@type string[]
  local parts = {}
  local tag, attribute = false, false
  while text do
    local found = text:find(attribute and '"' or ENDS[opener], pos)
    local part = text:sub(pos, found and found - 1)
    parts[#parts + 1] = part
    tag = in_tag(part, tag)
    if found then
      local closed = not attribute and text:sub(found, found + #closer - 1) == closer
      local after = closed and after_any(text, found + #closer, CLOSERS)
      if after then
        scanner.raw, scanner.text, scanner.pos, scanner.lnum = text, Blanks.mask(text), after, lnum
        return table.concat(parts), opener == '"`'
      end
      local quote = text:sub(found, found) == '"'
      if not attribute and not (quote and tag and part:sub(-1) == "=") then
        break
      end
      parts[#parts + 1] = "'"
      attribute, pos = not attribute, found + 1
    else
      parts[#parts + 1] = "\n"
      repeat
        lnum = lnum + 1
      until not scanner.left_out[lnum]
      text, pos = scanner.lines[lnum], 1
    end
  end
  local _, err = cannot_parse(scanner)
  return nil, nil, err
end

---The lines of `raw`, a text of an item.
---@param raw string
---@param markdown boolean|nil
---@return string[]|nil lines nil when it is blank
local function read_lines(raw, markdown)
  return Text.text_lines(Text.keep_nbsp(markdown and Text.strip_markers(raw) or raw))
end

---The lines of `label`, one of the metadata.
---@param label string
---@return string[]|nil lines nil when it is blank
local function label_lines(label)
  -- YAML joins the lines of a text that is not in double quotes. Those of one that is have a `<br>` between them.
  label = label:gsub("\n", " ")
  local markdown = label:match("^`([^`]*)`$")
  return read_lines(markdown or label, markdown ~= nil)
end

---`line`, one of metadata, with a plain space for each no-break or wide space it is indented with or has before a `%%`,
---and without those at its end.
---@param line string
---@return string
local function with_plain_ends(line)
  for _, blank in ipairs({ Text.NBSP, Text.WIDE_SPACE }) do
    line = line:gsub(blank .. "%%%%", " %%%%")
  end
  local last = #line
  while last > 0 do
    if line:find("^%s", last) then
      last = last - 1
    elseif line:sub(last - #Text.NBSP + 1, last) == Text.NBSP then
      last = last - #Text.NBSP
    elseif line:sub(last - #Text.WIDE_SPACE + 1, last) == Text.WIDE_SPACE then
      last = last - #Text.WIDE_SPACE
    else
      break
    end
  end
  line = line:sub(1, last)
  local start, indent = Text.skip_blanks(line, 1)
  return (" "):rep(indent) .. line:sub(start)
end

---Read the metadata at the scanner's position.
---@param scanner mermaid_text.kanban.Scanner
---@return mermaid_text.metadata.Data|nil data empty when there is none
---@return mermaid_text.Error|nil err
local function read_metadata(scanner)
  if scanner.text:sub(scanner.pos, scanner.pos + 1) ~= "@{" then
    return {}
  end
  local rest = scanner.raw:sub(scanner.pos)
  local plain = scanner.plain[scanner.lnum]:sub(-#rest)
  local text = double_quotes(with_plain_ends(rest), with_plain_ends(plain))
  ---@type mermaid_text.metadata.Scanner
  local inner = {
    text = text,
    raw = text,
    pos = 1,
    lnum = scanner.lnum,
    measure = scanner.measure,
    lines = scanner.metadata,
    left_out = scanner.left_out,
  }
  local data, err = Metadata.read(inner, true)
  scanner.raw, scanner.text, scanner.pos, scanner.lnum = inner.raw, Blanks.mask(inner.raw), inner.pos, inner.lnum
  return data, err
end

---Read the item at the scanner's position, to the end of its line, or of the last line of its metadata.
---@param scanner mermaid_text.kanban.Scanner
---@return mermaid_text.kanban.Item|nil
---@return mermaid_text.Error|nil err
local function read_item(scanner)
  local lnum = scanner.lnum
  -- The id, as it is written: it may be the text too.
  local name = ""
  if not scanner.text:find("^%-%)", scanner.pos) then
    -- A comment ends an id, whatever brackets are in it.
    local comment = scanner.text:match(ID):match("%s()%%%%")
    if comment then
      scanner.raw, scanner.text = scanner.raw:sub(1, comment - 1), scanner.text:sub(1, comment - 1)
    end
    name = scanner.raw:match(ID)
    scanner.pos = scanner.pos + #name
    -- To Mermaid the class is a part of the id. A `:::` with more than a name after it is text.
    name = Blanks.strip(name)
    name = Blanks.strip(name:match("^(.-):::[%w_%-]+$") or name)
  end
  local id = Blanks.spaced(name)
  ---@type string|nil, boolean|nil, mermaid_text.Error|nil
  local raw, markdown, err = name, false, nil
  local opened = after_any(scanner.text, scanner.pos, OPENERS)
  if opened then
    scanner.pos = opened
    raw, markdown, err = read_text(scanner)
    if not raw then
      return nil, err
    end
  elseif id == "" then
    return cannot_parse(scanner)
  end
  ---@cast raw string
  local lines = read_lines(raw, markdown)
  if not lines then
    local message = "an item has no text"
    return nil, errors.at_line(raw == "" and errors.syntax(message) or errors.unsupported(message), lnum)
  end
  scanner.pos = scanner.text:match(CLASSES, scanner.pos) or scanner.pos
  local data
  data, err = read_metadata(scanner)
  if not data then
    return nil, err
  end
  scanner.pos = scanner.text:match(CLASSES, scanner.pos) or scanner.pos
  scanner.pos = scanner.text:match("^%s*::icon%([^)]*%)()", scanner.pos) or scanner.pos
  if not scanner.text:find("^%s*$", scanner.pos) and not scanner.text:find("^%s*%%%%", scanner.pos) then
    return cannot_parse(scanner)
  end

  local shape, label = data.shape, data.label
  if shape and (shape ~= shape:lower() or shape:find("_", 1, true)) then
    local message = ('"%s" is no node shape'):format(Text.clip(shape, scanner.measure))
    return nil, errors.at_line(errors.syntax(message), lnum)
  end
  if label then
    lines = label_lines(label)
    if not lines then
      return nil, errors.at_line(errors.unsupported("an item has no text"), lnum)
    end
  end
  return { id = id ~= "" and id or Blanks.spaced(raw), text = lines, named = opened ~= nil or label ~= nil, data = data }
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

---`line` with plain spaces for the blanks it is indented with, one for each, and without those at its end.
---@param line string
---@return string
local function with_plain_indent(line)
  local text, indent = Blanks.strip(line)
  return (" "):rep(indent) .. text
end

---The ids of the items that may be on `lines`.
---@param lines string[] those that statements start on, with plain spaces for their blanks
---@return table<string, boolean>
local function find_ids(lines)
  local ids = {}
  for _, line in ipairs(lines) do
    local id = line:gsub(COMMENT, ""):match("^[^%[(){}@:]*")
    ids[util.trim(id)] = true
  end
  return ids
end

---Go to the next statement at the scanner's line or below it: past blank lines, comments, texts for screen readers, which
---are taken out of the lines, and classes and icons on lines of their own.
---@param scanner mermaid_text.kanban.Scanner
---@return boolean|nil found nil on an error
---@return mermaid_text.Error|nil err
local function next_statement(scanner)
  local lines = scanner.lines
  while lines[scanner.lnum] do
    local lnum = scanner.lnum
    Scan.set_text(scanner, lines[lnum])
    local text = scanner.text
    local what, after = Source.accessibility(text, 1)
    if what == "block" then
      ---@type integer|nil
      local close = text:find("}", after, true)
      text = scanner.raw
      while not close do
        lines[lnum] = ""
        lnum = lnum + 1
        if not lines[lnum] then
          return nil, errors.at_line(errors.syntax("`accDescr` is not closed"), scanner.lnum)
        end
        text = lines[lnum]
        close = text:find("}", 1, true)
      end
      lines[lnum], scanner.lnum = text:sub(close + 1), lnum
    elseif what or text == "" or text:find("^%%%%") or text:find("^:::") or text:find("^::icon%(") then
      scanner.lnum = lnum + 1
    else
      return true
    end
  end
  return false
end

---The classes and the ids that the statements of the board have. The lines that the text or the metadata of an item goes
---on over have none.
---@param scanner mermaid_text.kanban.Scanner at the first statement
---@return table<string, boolean>|nil classes nil on an error
---@return table<string, boolean>|nil ids
---@return mermaid_text.Error|nil err
local function find_names(scanner)
  -- All that may be a class or an id: what is no styling with these is an item.
  local lines = util.split(Blanks.mask(table.concat(scanner.lines, "\n")), "\n")
  local maybe_classes, maybe_ids = Styling.classes(lines), find_ids(lines)
  ---@type string[]
  local starts = {}
  -- Whether a line that may be styling was no item. No other such line is read then: each may look for its end in all of
  -- the lines below.
  local failed = false
  while true do
    local found, err = next_statement(scanner)
    if err then
      return nil, nil, err
    elseif not found then
      break
    end
    starts[#starts + 1] = scanner.text
    local text, lnum = scanner.text:gsub(COMMENT, ""), scanner.lnum
    local styling = Styling.is_statement(text, maybe_classes)
    local skipped = styling and (failed or Styling.applies(text, maybe_classes, maybe_ids))
    if not skipped and not read_item(scanner) then
      -- An error when the board is read, if it is no styling after all.
      if not styling then
        break
      end
      failed, scanner.lnum = true, lnum
    end
    scanner.lnum = scanner.lnum + 1
  end
  return Styling.classes(starts), find_ids(starts)
end

---Read a kanban board.
---@param source string[] its lines, as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure what cuts the text an error quotes
---@param added? table<integer, boolean> the lines that are no part of a text but for the comments, as lua/mermaid_text/source.lua
---gives them
---@return mermaid_text.Kanban|nil
---@return mermaid_text.Error|nil err
function M.parse(source, measure, added)
  local lines = util.copy(source)
  local lnum = 1
  while lines[lnum] and Blanks.strip(lines[lnum]) == "" do
    lnum = lnum + 1
  end
  local header = lines[lnum] or ""
  header = header:sub((Blanks.skip(header, 1)))
  local word = Blanks.mask(header):match("^%S*")
  if not Source.is_keyword(word, { "kanban" }) then
    return nil, errors.cannot_parse(header, measure, lnum)
  end
  -- The first column may be on the line of the keyword.
  lines[lnum] = header:sub(#word + 1)
  ---@type table<integer, boolean>
  local comments = {}
  ---@type string[], string[]
  local quoted, metadata = {}, {}
  for index, line in ipairs(lines) do
    local inner = with_plain_ends(line)
    metadata[index] = double_quotes(Text.quote_attributes(inner), inner)
    line = with_plain_indent(line)
    lines[index], comments[index] = line, line:find("^%s*%%%%") ~= nil
    quoted[index] = Text.quote_attributes(line)
  end
  ---@type mermaid_text.kanban.Scanner
  local scanner = {
    text = "",
    raw = "",
    pos = 1,
    lnum = lnum,
    measure = measure,
    lines = quoted,
    plain = lines,
    metadata = metadata,
    left_out = Source.left_out(lines, comments, added),
  }

  local classes, ids, name_err = find_names(scanner)
  if not classes or not ids then
    return nil, name_err
  end
  scanner.lnum = lnum
  ---@type mermaid_text.kanban.Column[]
  local columns = {}
  ---@type table<string, mermaid_text.kanban.Column>
  local by_id = {}
  ---@type mermaid_text.kanban.Column
  local column
  ---@type integer|nil
  local level
  while true do
    local found, err = next_statement(scanner)
    if err then
      return nil, err
    elseif not found then
      break
    end
    if not Styling.applies(scanner.text:gsub(COMMENT, ""), classes, ids) then
      local _, indent = Blanks.skip(quoted[scanner.lnum], 1)
      level = level or indent
      if indent < level then
        return fail(scanner, "the item is indented less than the first column")
      end
      local item
      item, err = read_item(scanner)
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
    end
    scanner.lnum = scanner.lnum + 1
  end
  if #columns == 0 then
    return nil, errors.syntax("the board has no columns")
  end
  return { columns = columns }
end

return M
