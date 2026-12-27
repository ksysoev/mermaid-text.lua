---@brief The metadata of nodes, `@{ key: value }`, on one line or several: the YAML that Mermaid's documentation uses
--- there, read without a YAML parser. The parsers of agentflow diagrams (lua/mermaid_text/agentflow.lua) and kanban
--- boards (lua/mermaid_text/kanban.lua) share it; what a key means is each one's own.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Blanks = require("mermaid_text.blanks")
local Scan = require("mermaid_text.flow_scanner")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local fail = Scan.fail

local M = {}

---YAML's ways to write no value.
---@type table<string, boolean>
local NO_VALUE = { [""] = true, ["~"] = true, null = true }

---The line being read. Metadata may go on over several: the scanner is then on the last of them.
---@alias mermaid_text.metadata.Scanner mermaid_text.flowchart.Scanner

---The keys of metadata by name, each with its text; false for one without a value.
---@alias mermaid_text.metadata.Data table<string, string|false>

---The entries of `row`, metadata on one line: they end at the commas that are not in
---quotes or brackets.
---@param row string
---@return string[]
local function split_row(row)
  local entries = {}
  local masked = Blanks.mask(row)
  local start, depth, pos = 1, 0, 1
  while true do
    local found = row:find("[\"',%[%]{}]", pos)
    if not found then
      break
    end
    local char = row:sub(found, found)
    pos = found + 1
    if char == "," then
      if depth == 0 then
        entries[#entries + 1] = row:sub(start, found - 1)
        start = pos
      end
    elseif char == "[" or char == "{" then
      depth = depth + 1
    elseif char == "]" or char == "}" then
      depth = math.max(depth - 1, 0)
    elseif found == 1 or masked:find("^[%s:,%[{]", found - 1) then
      -- A quote in a word (`don't`) opens nothing.
      local close = row:find(char, pos, true)
      -- A `''` in single quotes is a quote.
      while close and char == "'" and row:sub(close + 1, close + 1) == "'" do
        close = row:find(char, close + 2, true)
      end
      pos = close and close + 1 or pos
    end
  end
  entries[#entries + 1] = row:sub(start)
  return entries
end

---The blanks that `row` starts with, in characters.
---@param row string
---@return integer indent
---@return boolean blank whether it has nothing else
local function indent_of(row)
  local after, indent = Blanks.skip(row, 1)
  return indent, after > #row
end

---The entries of metadata on several lines: those that are indented the least, each with the deeper lines
---below it after line breaks.
---@param rows string[]
---@return string[]
local function top_rows(rows)
  local first = Blanks.mask(rows[1])
  -- The lines of each entry.
  ---@type string[][]
  local entries = { { rows[1] } }
  local from = 2
  -- The first row starts after the `@{`: its indentation says nothing, unless its value is below it.
  if first:find(":%s*$") or first:find(":%s+[|>][%d%+%-]*%s*$") then
    local above = indent_of(rows[1])
    local base = math.huge
    while rows[from] do
      local indent, blank = indent_of(rows[from])
      if not blank then
        if indent <= above or (base < math.huge and indent < base) then
          break
        end
        base = math.min(base, indent)
        table.insert(entries[1], (Blanks.strip(rows[from])))
      end
      from = from + 1
    end
  end
  -- A comment, or the end of a list or a mapping, may be indented less than the keys.
  local no_key = "^%s*[#%]}]"
  local least = math.huge
  for index = from, #rows do
    local indent, blank = indent_of(rows[index])
    if not blank and not Blanks.mask(rows[index]):find(no_key) then
      least = math.min(least, indent)
    end
  end
  for index = from, #rows do
    local row = rows[index]
    local indent, blank = indent_of(row)
    if not blank and indent > least then
      local entry = entries[#entries]
      entry[#entry + 1] = Blanks.strip(row)
    elseif indent == least and not Blanks.mask(row):find(no_key) then
      entries[#entries + 1] = { row }
    end
  end
  local texts = {}
  for index, entry in ipairs(entries) do
    texts[index] = table.concat(entry, "\n")
  end
  return texts
end

---The character of an escape, by the hex digits of its code; nil for a control character.
---@param digits string
---@return string|nil
local function escaped(digits)
  return Text.entity(tostring(tonumber(digits, 16)))
end

---A text in double quotes with the characters its escapes stand for. An unknown escape stays.
---@param text string with "\1" for `\\` and "\2" for `\"`
---@return string
local function unescape(text)
  -- A character over U+FFFF may be written as two halves, as in JSON.
  text = text:gsub("\\u([dD][89abAB]%x%x)\\u([dD][c-fC-F]%x%x)", function(high, low)
    return util.utf8_char(0x10000 + (tonumber(high, 16) - 0xD800) * 0x400 + tonumber(low, 16) - 0xDC00)
  end)
  text = text:gsub("\\u(%x%x%x%x)", escaped):gsub("\\x(%x%x)", escaped)
  text = text:gsub("\\n", "<br>"):gsub("\\t", " "):gsub("\\/", "/"):gsub("\1", "\\"):gsub("\2", '"')
  return text
end

---`value` without the YAML comment at its end. An entity code (`#amp;`) starts none.
---@param value string
---@return string
local function without_comment(value)
  local masked = Blanks.mask(value)
  local from = 1
  while true do
    local pos = value:find("#", from, true)
    if not pos then
      return value
    elseif (pos == 1 or masked:find("^%s", pos - 1)) and not value:find("^#%w+;", pos) then
      return value:sub(1, pos - 1)
    end
    from = pos + 1
  end
end

---The text of the YAML scalar `value`, or false for none.
---@param value string what follows the key, with "\1" for `\\` and "\2" for `\"`
---@return string|false
local function read_scalar(value)
  value = Blanks.strip(value)
  local quoted = value:match('^"([^"]*)"')
  if quoted then
    quoted = unescape(quoted)
    return quoted ~= "" and quoted
  end
  value = value:gsub("\1", "\\\\"):gsub("\2", '\\"')
  if value:sub(1, 1) == "'" then
    quoted = value:sub(2):gsub("''", "\1"):match("^([^']*)'")
    if quoted then
      quoted = quoted:gsub("\1", "'")
      return quoted ~= "" and quoted
    end
  end
  -- A text on the lines below the key: `|` keeps its lines, `>` joins them.
  local style, block = value:match("^([|>])[%d%+%-]*[^\n]*\n(.*)$")
  if style then
    return (block:gsub("\n", style == "|" and "<br>" or " "))
  end
  -- Without the comment after it, and the comma that Mermaid forgives at the end of a line.
  value = value:gsub("\n", " ")
  value = Blanks.strip(without_comment(value))
  value = value:gsub(",$", "")
  return not NO_VALUE[value] and value
end

---Read a block of metadata from after its `@{` at the scanner's position to its `}`. Quoted text may hold a
---`}`, and may go on over lines.
---@param scanner mermaid_text.metadata.Scanner
---@return string[]|nil rows its text, by line; a quoted text of several lines is on one, with `<br>` in it
---@return mermaid_text.Error|nil err
local function read_rows(scanner)
  local text, pos, lnum = scanner.raw, scanner.pos + 2, scanner.lnum
  ---@type string[]
  local rows = {}
  -- The row being read, in pieces.
  ---@type string[]
  local pieces = {}
  local quoted = false
  while true do
    local found = text:find(quoted and '"' or '["}]', pos)
    if found and text:sub(found, found) == "}" then
      pieces[#pieces + 1] = text:sub(pos, found - 1)
      rows[#rows + 1] = table.concat(pieces)
      if lnum > scanner.lnum then
        Scan.set_text(scanner, text:sub(found + 1))
        scanner.lnum = lnum
      else
        scanner.pos = found + 1
      end
      return rows
    end
    pieces[#pieces + 1] = text:sub(pos, found)
    if found then
      pos = found + 1
      quoted = not quoted
    else
      lnum = lnum + 1
      if not scanner.lines[lnum] then
        return fail(scanner, "`@{` is not closed")
      end
      text, pos = scanner.lines[lnum], 1
      if quoted then
        -- The indentation is no part of the text.
        pieces[#pieces + 1] = "<br>"
        pos = Blanks.skip(text, 1)
      else
        rows[#rows + 1] = table.concat(pieces)
        pieces = {}
      end
    end
  end
end

---Whether `entry`, one of metadata on several lines, may be YAML though its key is not read here: a key of any other
---characters, an item of a list, a comment or a blank line.
---@param entry string
---@return boolean
local function may_be_yaml(entry)
  entry = Blanks.mask(entry)
  return entry:find("^[^%[%]{}\n]-:%s") ~= nil
    or entry:find("^[^%[%]{}\n]-:$") ~= nil
    or entry:find("^%s*%-%s") ~= nil
    or entry:find("^%s*#") ~= nil
    or not entry:find("%S")
end

---Read the metadata at the scanner's position, `@{ … }`, also several blocks one after the other.
---@param scanner mermaid_text.metadata.Scanner
---@param strict? boolean whether lines that are no `key: value` are an error; without it they are left out
---@return mermaid_text.metadata.Data|nil data empty when there is none; nil on an error
---@return mermaid_text.Error|nil err
function M.read(scanner, strict)
  ---@type mermaid_text.metadata.Data
  local data = {}
  while scanner.text:sub(scanner.pos, scanner.pos + 1) == "@{" do
    local lnum = scanner.lnum
    local rows, err = read_rows(scanner)
    if not rows then
      return nil, err
    end
    for index, row in ipairs(rows) do
      rows[index] = row:gsub("\\\\", "\1"):gsub('\\"', "\2")
    end
    for _, entry in ipairs(#rows == 1 and split_row(rows[1]) or top_rows(rows)) do
      local masked = Blanks.mask(entry)
      local key, value = masked:match("^%s*[\"']([%w_%-]+)[\"']%s*:()")
      if not key then
        key, value = masked:match("^%s*([%w_%-]+)%s*:()%s")
      end
      if key then
        data[key] = read_scalar(entry:sub(value))
      elseif strict and #rows > 1 and not may_be_yaml(entry) then
        local message = "`@{` is not closed, or has a line that is no `key: value`"
        return nil, errors.at_line(errors.syntax(message), lnum)
      end
    end
  end
  return data
end

return M
