---@brief The metadata of nodes, `@{ key: value }`, on one line or several: the YAML that Mermaid's documentation uses
--- there, read without a YAML parser. The parsers of agentflow diagrams (lua/mermaid_text/agentflow.lua) and kanban
--- boards (lua/mermaid_text/kanban.lua) share it; what a key means is each one's own.
---
--- Inside the braces only ASCII white space is a blank, as in Mermaid, which has a reader of its own for this YAML: any
--- other is a part of the value. Around them the blanks are those of lua/mermaid_text/blanks.lua.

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
---@class mermaid_text.metadata.Scanner: mermaid_text.flowchart.Scanner
---@field left_out? table<integer, boolean> the lines that are left out, by their number

---The keys of metadata by name, each with its text; false for one without a value.
---@alias mermaid_text.metadata.Data table<string, string|false>

---Where the text in single quotes that goes on at `pos` of `text` ends. A `''` in it is a quote.
---@param text string
---@param pos integer
---@return integer|nil close the position of the quote that closes it
local function closing_quote(text, pos)
  local close = text:find("'", pos, true)
  while close and text:sub(close + 1, close + 1) == "'" do
    close = text:find("'", close + 2, true)
  end
  return close
end

---The entries of `row`, metadata on one line: they end at the commas that are not in
---quotes or brackets.
---@param row string
---@return string[]
local function split_row(row)
  local entries = {}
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
    elseif found == 1 or row:find("^[%s:,%[{]", found - 1) then
      -- A quote in a word (`don't`) opens nothing.
      local close = row:find(char, pos, true)
      if char == "'" then
        close = closing_quote(row, pos)
      end
      pos = close and close + 1 or pos
    end
  end
  entries[#entries + 1] = row:sub(start)
  return entries
end

---`value` without the YAML comment at its end. An entity code (`#amp;`) starts none.
---@param value string
---@return string
local function without_comment(value)
  local from = 1
  while true do
    local pos = value:find("#", from, true)
    if not pos then
      return value
    elseif (pos == 1 or value:find("^%s", pos - 1)) and not value:find("^#%w+;", pos) then
      return value:sub(1, pos - 1)
    end
    from = pos + 1
  end
end

---Where the value on `row`, one line of metadata on several, starts: after its key, or after the `-` of an item.
---@param row string
---@return integer column how far the key or the `-` is indented
---@return integer pos the first character that is no blank when the row has neither
---@return boolean has_value whether it has one of them
local function value_start(row)
  ---@type integer
  local pos = row:match("^%s*()")
  local column, has_value = pos - 1, false
  -- A key may be the last thing on its row.
  row = row .. " "
  while row:find("^%-%s", pos) do
    column, pos, has_value = pos - 1, row:match("^%-%s+()", pos), true
  end
  local after = row:match('^"[^"]*"%s*:%s*()', pos)
    or row:match("^'[^']*'%s*:%s*()", pos)
    or row:match("^[^%s\"'%[%]{}#|>][^%[%]{}]-:%s+()", pos)
  if after then
    return pos - 1, after, true
  end
  return column, pos, has_value
end

---The text in single quotes that is open at the end of `rows[index]`, on one line. As in YAML, a space joins its lines,
---and blank ones between them are one line break.
---@param rows string[]
---@param index integer
---@param pos integer where the text starts on its row, after the quote
---@return string|nil joined with all that is before it on its row, to its closing quote; nil when nothing closes it
---@return integer last the row it ends on
---@return string rest what is after it there
local function join_rows(rows, index, pos)
  local pieces = { (rows[index]:gsub("%s+$", "")) }
  local has_text, blank = rows[index]:find("%S", pos) ~= nil, false
  for last = index + 1, #rows do
    local row = rows[last]:match("^%s*(.*)$")
    if row == "" then
      blank = true
    else
      local close = closing_quote(row, 1)
      -- Blank lines at the start and the end of the text are not drawn.
      pieces[#pieces + 1] = blank and has_text and close ~= 1 and "<br>" or " "
      has_text, blank = true, false
      if close then
        pieces[#pieces + 1] = row:sub(1, close)
        return table.concat(pieces), last, row:sub(close + 1)
      end
      pieces[#pieces + 1] = util.trim(row)
    end
  end
  return nil, index, ""
end

---The rows of metadata on several lines, with each text in single quotes on one of them.
---@param rows string[]
---@return string[]|nil joined nil when a key is on the line of a text over several, after its closing quote
local function join_quoted(rows)
  ---@type string[]
  local joined = {}
  -- The column of the key whose text goes on over the rows that are indented more. A quote opens nothing in them.
  ---@type integer|nil
  local above
  -- The least indentation of that text, once it is known.
  ---@type integer|nil
  local base
  -- The column of the key, or of the `-`, whose value is still to come.
  ---@type integer|nil
  local pending
  -- Whether the first row has a plain text, which may go on below it. How far its key is indented is not known, as it is
  -- after the `@{`, but a `-` starts no item there.
  local after_plain = false
  local index = 1
  while rows[index] do
    local row = rows[index]
    local indent = #row:match("^%s*")
    if above and indent > above and indent >= (base or 0) and row:find("%S") then
      base = base or indent
    elseif row:find("^%s*[^%s#]") and not (after_plain and row:find("^%s*%-%s")) then
      above, base, after_plain = nil, nil, false
      local column, pos, has_value = value_start(row)
      local first = row:sub(pos, pos)
      if first == "'" and (has_value or pending) then
        if not closing_quote(row, pos + 1) then
          local text, last, rest = join_rows(rows, index, pos + 1)
          if text and without_comment(rest):find(":", 1, true) then
            return nil
          end
          row, index = text or row, last
        end
        pending = nil
      elseif has_value and (first == "" or first == "#") then
        pending = column
      else
        if
          index == 1
          and has_value
          and not row:find("^[|>][%d%+%-]*%s*$", pos)
          and not row:find("^[|>][%d%+%-]*%s+#", pos)
        then
          after_plain = true
        elseif has_value then
          above, base = column, index > 1 and 0 or nil
        elseif pending then
          -- The text starts on the line below its key.
          above, base = pending, indent
        end
        pending = nil
      end
    end
    joined[#joined + 1] = row
    index = index + 1
  end
  return joined
end

---The entries of metadata on several lines: those that are indented the least, each with the deeper lines
---below it after line breaks.
---@param rows string[]
---@return string[]
local function top_rows(rows)
  -- The lines of each entry.
  ---@type string[][]
  local entries = { { rows[1] } }
  local from = 2
  -- The first row starts after the `@{`: its indentation says nothing, unless its value is below it.
  if rows[1]:find(":%s*$") or rows[1]:find(":%s+[|>][%d%+%-]*%s*$") then
    local above = #rows[1]:match("^%s*")
    local base = math.huge
    while rows[from] do
      local indent = #rows[from]:match("^%s*")
      if rows[from]:find("%S") then
        if indent <= above or (base < math.huge and indent < base) then
          break
        end
        base = math.min(base, indent)
        table.insert(entries[1], util.trim(rows[from]))
      end
      from = from + 1
    end
  end
  -- A comment, or the end of a list or a mapping, may be indented less than the keys.
  local no_key = "^%s*[#%]}]"
  local least = math.huge
  for index = from, #rows do
    if rows[index]:find("%S") and not rows[index]:find(no_key) then
      least = math.min(least, #rows[index]:match("^%s*"))
    end
  end
  for index = from, #rows do
    local row = rows[index]
    local indent = #row:match("^%s*")
    if row:find("%S") and indent > least then
      local entry = entries[#entries]
      entry[#entry + 1] = util.trim(row)
    elseif indent == least and not row:find(no_key) then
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

---The text of the YAML scalar `value`, or false for none.
---@param value string what follows the key, with "\1" for `\\`, "\2" for `\"` and Text.ATTRIBUTE_QUOTE
---@return string|false
local function read_scalar(value)
  value = util.trim(value)
  local quoted = value:match('^"([^"]*)"')
  if quoted then
    -- As in Mermaid, which puts all attributes in single quotes. In any other text they stay as they are written.
    quoted = unescape(quoted):gsub(Text.ATTRIBUTE_QUOTE, "'")
    return quoted ~= "" and quoted
  end
  value = value:gsub("\1", "\\\\"):gsub("\2", '\\"'):gsub(Text.ATTRIBUTE_QUOTE, '"')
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
  value = util.trim(without_comment(value)):gsub(",$", "")
  return not NO_VALUE[value] and value
end

---What a scanner leaves out at the end of its line: a blank that is not of ASCII is a part of the metadata.
---@param scanner mermaid_text.metadata.Scanner
---@return string
local function line_end(scanner)
  local line = util.trim(scanner.lines[scanner.lnum])
  local first = Blanks.skip(line, 1)
  return line:sub(first + #Blanks.strip(line))
end

---Read a block of metadata from after its `@{` at the scanner's position to its `}`. Quoted text may hold a
---`}`, and may go on over lines. The double quotes around the attributes of an HTML tag in it do not end it.
---@param scanner mermaid_text.metadata.Scanner
---@return string[]|nil rows its text, by line; a quoted text of several lines is on one, with `<br>` in it
---@return mermaid_text.Error|nil err
local function read_rows(scanner)
  -- As it is written: there are plain spaces for other blanks in the scanner's `text`.
  local text, pos, lnum = scanner.raw, scanner.pos + 2, scanner.lnum
  ---@type string[]
  local rows = {}
  -- The row being read, in pieces.
  ---@type string[]
  local pieces = {}
  local quoted = false
  ---@param number integer
  ---@return boolean
  local function is_left_out(number)
    return scanner.left_out ~= nil and scanner.left_out[number] == true
  end
  while true do
    local found = text:find(quoted and '["<]' or '["}]', pos)
    local char = found and text:sub(found, found)
    if found and char == "}" then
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
    if found and char == "<" then
      pos = found + 1
      local line = text
      if lnum == scanner.lnum and not text:find("[<>]", pos) then
        line = text .. line_end(scanner)
      end
      local tag, last, after = Text.open_tag(line, found, scanner.lines, lnum, is_left_out)
      local marked = tag and Text.mark_attributes(tag)
      if marked then
        pieces[#pieces + 1] = marked:sub(2):gsub("\n", "<br>")
        text, pos, lnum = last > lnum and scanner.lines[last] or text, after, last
      end
    elseif found then
      pos = found + 1
      quoted = not quoted
    else
      if lnum == scanner.lnum then
        pieces[#pieces + 1] = line_end(scanner)
      end
      repeat
        lnum = lnum + 1
      until not is_left_out(lnum)
      if not scanner.lines[lnum] then
        return fail(scanner, "`@{` is not closed")
      end
      text, pos = scanner.lines[lnum], 1
      if quoted then
        pieces[#pieces + 1] = "<br>"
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
    local one_line = #rows == 1
    if not one_line then
      local joined = join_quoted(rows)
      if not joined then
        local message = "a key after a text in single quotes over several lines must be on a line of its own"
        return nil, errors.at_line(errors.syntax(message), lnum)
      end
      rows = joined
    end
    for _, entry in ipairs(one_line and split_row(rows[1]) or top_rows(rows)) do
      local key, value = entry:match("^%s*[\"']([%w_%-]+)[\"']%s*:(.*)$")
      if not key then
        key, value = entry:match("^%s*([%w_%-]+)%s*:%s(.*)$")
      end
      if key then
        local text = read_scalar(value)
        data[key] = text and text:gsub(Text.SINGLE_QUOTE, "'")
      elseif strict and not one_line and not may_be_yaml(entry) then
        local message = "`@{` is not closed, or has a line that is no `key: value`"
        return nil, errors.at_line(errors.syntax(message), lnum)
      end
    end
  end
  return data
end

return M
