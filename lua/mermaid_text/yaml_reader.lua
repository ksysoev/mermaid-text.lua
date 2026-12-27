---@brief A reader of one YAML document, for YAML diagrams (lua/mermaid_text/yaml.lua). It is not a general YAML library: it
--- reads the subset that Mermaid draws, block and flow mappings and sequences, plain and quoted scalars, block scalars,
--- comments, anchors and aliases. Tags and complex keys are errors. The values are those of a JSON diagram, so that both
--- are drawn the same.
---
--- What is in blocks is read line by line, as its indentation counts. What is in brackets or quotes is read from the text,
--- whatever its lines.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local json = require("mermaid_text.json")
local util = require("mermaid_text.util")

local M = {}

---Where the reading of a document is. Blocks go by `index`, brackets and quotes by `pos`.
---@class mermaid_text.yaml_reader.Reader: mermaid_text.json.State
---@field lines string[] those of `text`; the `- ` before a collection on the same line is replaced by spaces
---@field starts integer[] the position in `text` of each line
---@field index integer the line that is read next
---@field anchor? string the name of the value that is read next
---@field anchors table<string, mermaid_text.json.Value> by name, the last one of each
---@field unfinished table<mermaid_text.json.Value, boolean> the collections whose entries are being read

---A directive over several lines that was taken out of a line.
---@class mermaid_text.yaml_reader.Cut
---@field index integer the line
---@field column integer the position in the line of what followed the directive
---@field breaks integer the line breaks in it

-- How deep collections may be nested, as in Mermaid: the reader calls itself for each level.
local MAX_NESTING = 64

---The plain scalars that are no string and no number, as they are drawn.
---@type table<string, string>
local LITERALS = {
  [""] = "null",
  ["~"] = "null",
  null = "null",
  Null = "null",
  NULL = "null",
  ["true"] = "true",
  True = "true",
  TRUE = "true",
  ["false"] = "false",
  False = "false",
  FALSE = "false",
}

---The escapes that JSON does not have.
---@type table<string, string>
local ESCAPES = {
  ["0"] = "\0",
  a = "\a",
  e = "\27",
  v = "\v",
  [" "] = " ",
  ["\t"] = "\t",
  N = util.utf8_char(0x85),
  _ = Text.NBSP,
  L = util.utf8_char(0x2028),
  P = util.utf8_char(0x2029),
}

---The number of hex digits of the escapes that have some, but for `\u`, which JSON has too.
---@type table<string, integer>
local HEX_DIGITS = { x = 2, U = 8 }

---@param reader mermaid_text.yaml_reader.Reader
---@param pos integer
---@return mermaid_text.Error
local function bad_indentation(reader, pos)
  return json.at_position(reader, errors.syntax("bad indentation"), pos)
end

---@param reader mermaid_text.yaml_reader.Reader
---@param what string with its verb, as in lua/mermaid_text/errors.lua
---@param pos integer
---@return mermaid_text.Error
local function not_supported(reader, what, pos)
  return json.at_position(reader, errors.unsupported(what .. " not supported yet"), pos)
end

---`text` without the spaces and tabs at its end.
---@param text string
---@return string
local function trim_end(text)
  return text:match("^.*[^ \t]") or ""
end

---A line without the comment at its end. Not for lines with quotes or brackets around a `#`.
---@param text string
---@return string text without the blanks at its end
---@return boolean commented
local function cut_comment(text)
  local first = text:sub(1, 1) == "#" and 1 or text:find("[ \t]#")
  return trim_end(first and text:sub(1, first - 1) or text), first ~= nil
end

---The position of the first `:` that ends a key: one with a blank or nothing after it.
---@param text string one line
---@param from integer
---@return integer|nil
local function find_colon(text, from)
  return text:find(":[ \t]", from) or text:match("():$", math.max(from, #text))
end

---Whether `text` starts with an item of a block sequence.
---@param text string
---@return boolean
local function is_item(text)
  return text == "-" or text:find("^%-[ \t]") ~= nil
end

---The position after the quoted text that starts at `pos`.
---@param text string
---@param pos integer of the first quote
---@return integer|nil after nil when it is not closed
local function after_quoted(text, pos)
  local quote = text:sub(pos, pos)
  local stops = quote == '"' and '["\\]' or "'"
  pos = pos + 1
  while true do
    local stop = text:find(stops, pos)
    if not stop then
      return nil
    elseif text:sub(stop, stop) == "\\" or quote == "'" and text:sub(stop + 1, stop + 1) == "'" then
      pos = stop + 2
    else
      return stop + 1
    end
  end
end

---Split a line that starts with a key and a colon.
---@param text string the line from the key on
---@return string|nil key as written, nil when the line is no entry of a block mapping
---@return integer|nil after the position of what follows the colon, or of the end of the line
local function split_key(text)
  local colon, key_end
  if text:find("^[\"']") then
    local after = after_quoted(text, 1)
    colon = after and (text:match("^[ \t]*():[ \t]", after) or text:match("^[ \t]*():$", after))
    key_end = after
  elseif text:find("^[^ \t#:,%[%]{}&*!|>'\"%%@`?%-]") or text:find("^[?:%-][^ \t:#]") then
    colon = find_colon(text, 2)
    key_end = colon
  end
  if not colon then
    return nil
  end
  local key = trim_end(text:sub(1, key_end - 1))
  if key:find("^[^\"']") and key:find("[ \t]#") then
    return nil
  end
  return key, text:match("^[ \t]*()", colon + 1) --[[@as integer]]
end

---Whether a plain scalar is a number of YAML.
---@param text string
---@return boolean
local function is_number(text)
  if text == ".nan" or text == ".NaN" or text == ".NAN" then
    return true
  end
  text = text:match("^[%+%-]?(.*)$") --[[@as string]]
  if not text:find("^[%d%.]") then
    return false
  elseif text == ".inf" or text == ".Inf" or text == ".INF" then
    return true
  elseif text:find("^0x%x+$") or text:find("^0o[0-7]+$") or text:find("^0b[01]+$") then
    return true
  end
  local mantissa = text:match("^([%d%.]+)[eE][%+%-]?%d+$") or text
  return mantissa:find("^%d+%.?%d*$") ~= nil or mantissa:find("^%.%d+$") ~= nil
end

---The lines of a scalar as one text: a line break is a space, and one of several after each other is dropped.
---@param text string
---@return string
local function fold(text)
  if not text:find("\n", 1, true) then
    return text
  end
  local lines = util.split(text, "\n")
  local pieces, breaks = {}, 0
  for index, line in ipairs(lines) do
    if index > 1 then
      line = line:match("^[ \t]*(.*)$") --[[@as string]]
      breaks = breaks + 1
    end
    if index < #lines then
      line = trim_end(line)
    end
    if breaks > 0 and (line ~= "" or index == #lines) then
      pieces[#pieces + 1] = breaks == 1 and " " or ("\n"):rep(breaks - 1)
      breaks = 0
    end
    pieces[#pieces + 1] = line
  end
  return table.concat(pieces)
end

---The character of the escape at `pos`, which starts with a backslash.
---@param text string
---@param pos integer
---@return string|nil char nil when YAML has no such escape
---@return integer after
local function read_escape(text, pos)
  local name = text:sub(pos + 1, pos + 1)
  if ESCAPES[name] then
    return ESCAPES[name], pos + 2
  elseif not HEX_DIGITS[name] then
    return json.read_escape(text, pos)
  end
  local after = pos + 2 + HEX_DIGITS[name]
  local digits = text:sub(pos + 2, after - 1)
  local code = #digits == HEX_DIGITS[name] and not digits:find("%X") and tonumber(digits, 16)
  if not code or code > 0x10FFFF then
    return nil, pos
  end
  -- Half of a character is none.
  code = code >= 0xD800 and code <= 0xDFFF and 0xFFFD or code
  return util.utf8_char(code --[[@as integer]]), after
end

---The text of a quoted scalar.
---@param reader mermaid_text.yaml_reader.Reader at the scalar, for an error
---@param written string with its quotes
---@return string|nil text
---@return mermaid_text.Error|nil err
local function unquote(reader, written)
  local body = written:sub(2, -2)
  if written:sub(1, 1) == "'" then
    return (fold(body):gsub("''", "'"))
  end
  -- A backslash that ends a line joins it to the next one. One that is escaped does not.
  body = body:gsub("%f[\\](\\+)\n[ \t]*", function(slashes)
    return #slashes % 2 == 1 and slashes:sub(2) or nil
  end)
  body = fold(body)
  local pieces = {}
  local pos = 1
  while true do
    local slash = body:find("\\", pos, true)
    if not slash then
      pieces[#pieces + 1] = body:sub(pos)
      return table.concat(pieces)
    end
    local char, after = read_escape(body, slash)
    if not char then
      local got = body:match("^\\[xuU]%x*", slash) or body:match("^\\[%g ]", slash) or "\\"
      return nil,
        json.expected(reader, 'an escape of YAML (`\\"`, `\\\\`, `\\n`, `\\u0041`, ...)', ("`%s`"):format(got))
    end
    pieces[#pieces + 1] = body:sub(pos, slash - 1)
    pieces[#pieces + 1] = char
    pos = after
  end
end

---A value without entries yet. The anchor that was read before it is its name.
---@param reader mermaid_text.yaml_reader.Reader
---@param kind "object"|"array"|"string"|"literal"
---@param text string
---@return mermaid_text.json.Value
local function new_value(reader, kind, text)
  ---@type mermaid_text.json.Value
  local value = { kind = kind, text = text, entries = {} }
  if reader.anchor then
    reader.anchors[reader.anchor] = value
    reader.anchor = nil
  end
  return value
end

---@param reader mermaid_text.yaml_reader.Reader
---@param kind "object"|"array"
---@param level integer how many collections it is in, itself included
---@param pos integer
---@return mermaid_text.json.Value|nil value one of `reader.unfinished`, until its reader takes it out
---@return mermaid_text.Error|nil err
local function new_collection(reader, kind, level, pos)
  if level > MAX_NESTING then
    local message = ("too large to draw (nested deeper than %d levels)"):format(MAX_NESTING)
    return nil, json.at_position(reader, errors.too_large(message), pos)
  end
  local value = new_value(reader, kind, "")
  reader.unfinished[value] = true
  return value
end

---The value of a plain scalar.
---@param reader mermaid_text.yaml_reader.Reader
---@param text string
---@return mermaid_text.json.Value
local function plain_value(reader, text)
  if LITERALS[text] or is_number(text) then
    return new_value(reader, "literal", LITERALS[text] or text)
  end
  return new_value(reader, "string", text)
end

---Move `reader` over white space, line breaks and comments.
---@param reader mermaid_text.yaml_reader.Reader
---@return string char the one after them, empty at the end
local function skip_space(reader)
  local text, pos = reader.text, reader.pos
  while true do
    pos = text:match("^[ \t\n]*()", pos) --[[@as integer]]
    if text:sub(pos, pos) ~= "#" or pos > 1 and not text:find("^[ \t\n]", pos - 1) then
      reader.pos = pos
      return text:sub(pos, pos)
    end
    pos = text:find("\n", pos, true) or #text + 1
  end
end

---Read the name of an anchor or an alias.
---@param reader mermaid_text.yaml_reader.Reader at its `&` or `*`
---@return string|nil name
---@return mermaid_text.Error|nil err
local function read_name(reader)
  local name = reader.text:match("^[^ \t\n,%[%]{}]+", reader.pos + 1)
  if not name then
    local what = reader.text:sub(reader.pos, reader.pos)
    reader.pos = reader.pos + 1
    return nil, json.expected(reader, ("a name after `%s`"):format(what))
  end
  reader.pos = reader.pos + 1 + #name
  return name
end

---Read an anchor, for the value after it.
---@param reader mermaid_text.yaml_reader.Reader
---@return mermaid_text.Error|nil err
local function read_anchor(reader)
  if reader.anchor then
    return json.expected(reader, "one anchor for a value", "a second one")
  end
  local name, err = read_name(reader)
  reader.anchor = name
  return err
end

---Read an alias.
---@param reader mermaid_text.yaml_reader.Reader
---@return mermaid_text.json.Value|nil value with the entries of the one it stands for
---@return mermaid_text.Error|nil err
local function read_alias(reader)
  if reader.anchor then
    return nil, json.expected(reader, "a value after the anchor", "an alias")
  end
  local pos = reader.pos
  local name, err = read_name(reader)
  if not name then
    return nil, err
  end
  local value = reader.anchors[name]
  if not value then
    local message = ("the alias `*%s` has no anchor before it"):format(Text.clip(name, reader.measure))
    return nil, json.at_position(reader, errors.syntax(message), pos)
  end
  return {
    kind = value.kind,
    text = value.text,
    entries = value.entries,
    alias = true,
    cyclic = reader.unfinished[value],
  }
end

---Check that the value that starts at the position of `reader` has no tag and is no complex key.
---@param reader mermaid_text.yaml_reader.Reader
---@return mermaid_text.Error|nil err
local function check_supported(reader)
  local text, pos = reader.text, reader.pos
  if text:find("^!", pos) then
    return not_supported(reader, "tags are", pos)
  elseif text:find("^%?[ \t\n]", pos) or pos == #text and text:sub(pos) == "?" then
    return not_supported(reader, "complex keys are", pos)
  end
end

---Read a quoted scalar.
---@param reader mermaid_text.yaml_reader.Reader
---@return mermaid_text.json.Value|nil
---@return mermaid_text.Error|nil err
local function read_quoted(reader)
  local pos = reader.pos
  local after = after_quoted(reader.text, pos)
  if not after then
    local message = ("the quote `%s` is not closed"):format(reader.text:sub(pos, pos))
    return nil, json.at_position(reader, errors.syntax(message), pos)
  end
  local text, err = unquote(reader, reader.text:sub(pos, after - 1))
  if not text then
    return nil, err
  end
  reader.pos = after
  return new_value(reader, "string", text)
end

---Read a plain scalar in brackets. It is empty, so null, where a value may be left out.
---@param reader mermaid_text.yaml_reader.Reader
---@param in_mapping boolean whether a `:` ends it
---@return mermaid_text.json.Value|nil
---@return mermaid_text.Error|nil err
local function read_flow_plain(reader, in_mapping)
  local text, pos = reader.text, reader.pos
  if text:find("^[|>%%@`#]", pos) or text:find("^%-[ \t\n,%[%]{}]", pos) or text:find("^%?[,%[%]{}]", pos) then
    return nil, json.expected(reader, "a value")
  end
  local stop = pos
  while true do
    stop = text:find("[,%[%]{}:#]", stop) or #text + 1
    local char = text:sub(stop, stop)
    if char == ":" then
      if in_mapping and (stop == #text or text:find("^[ \t\n,%[%]{}]", stop + 1)) then
        break
      end
    elseif char ~= "#" or text:find("^[ \t\n]", stop - 1) then
      break
    end
    stop = stop + 1
  end
  reader.pos = stop
  return plain_value(reader, fold(util.trim(text:sub(pos, stop - 1))))
end

local read_flow

---Read a mapping or a sequence in brackets.
---@param reader mermaid_text.yaml_reader.Reader at its bracket
---@param level integer how many collections it is in, itself included
---@return mermaid_text.json.Value|nil
---@return mermaid_text.Error|nil err
local function read_flow_collection(reader, level)
  local start = reader.pos
  local opener = reader.text:sub(start, start)
  local is_mapping = opener == "{"
  local closer = is_mapping and "}" or "]"
  local value, err = new_collection(reader, is_mapping and "object" or "array", level, start)
  if not value then
    return nil, err
  end
  reader.pos = start + 1
  local char = skip_space(reader)
  while char ~= closer do
    if char:find("^[,%]}]") then
      return nil, json.expected(reader, ("a value or `%s`"):format(closer))
    end
    local key_pos = reader.pos
    ---@type mermaid_text.json.Value|nil, string|nil
    local item, key
    if char ~= "" then
      item, err = read_flow(reader, level + 1, is_mapping)
      if not item then
        return nil, err
      end
      char = skip_space(reader)
    end
    if item and is_mapping then
      if item.kind == "object" or item.kind == "array" then
        return nil, not_supported(reader, "complex keys are", key_pos)
      end
      key = item.text
      if char == ":" then
        reader.pos = reader.pos + 1
        item, err = read_flow(reader, level + 1, true)
        if not item then
          return nil, err
        end
        char = skip_space(reader)
      else
        item = new_value(reader, "literal", "null")
      end
    end
    if char == "" then
      local message = ("the bracket `%s` is not closed"):format(opener)
      return nil, json.at_position(reader, errors.syntax(message), start)
    elseif char == "," then
      reader.pos = reader.pos + 1
      char = skip_space(reader)
    elseif char == ":" and not is_mapping then
      return nil, not_supported(reader, "keys in `[...]` are", key_pos)
    elseif char ~= closer then
      return nil, json.expected(reader, ("`,` or `%s`"):format(closer))
    end
    value.entries[#value.entries + 1] = {
      key = key,
      value = item --[[@as mermaid_text.json.Value]],
    }
  end
  reader.pos = reader.pos + 1
  reader.unfinished[value] = nil
  return value
end

---Read a value in brackets, or one that has brackets or quotes.
---@param reader mermaid_text.yaml_reader.Reader
---@param level integer how many collections it is in, itself included if it is one
---@param in_mapping boolean whether a `:` ends a plain scalar
---@return mermaid_text.json.Value|nil
---@return mermaid_text.Error|nil err
function read_flow(reader, level, in_mapping)
  local char = skip_space(reader)
  while char == "&" do
    local err = read_anchor(reader)
    if err then
      return nil, err
    end
    char = skip_space(reader)
  end
  local err = check_supported(reader)
  if err then
    return nil, err
  elseif char == "*" then
    return read_alias(reader)
  elseif char == "{" or char == "[" then
    return read_flow_collection(reader, level)
  elseif char == '"' or char == "'" then
    return read_quoted(reader)
  end
  return read_flow_plain(reader, in_mapping)
end

---Check the start of an entry that is not one that is read: its key may be one that is not supported.
---@param reader mermaid_text.yaml_reader.Reader
---@param text string the line from the key on
---@param pos integer that of `text`
---@return mermaid_text.Error|nil err
local function check_key(reader, text, pos)
  local after_anchor = text:match("^&[^ \t]+[ \t]+(.*)$")
  if
    after_anchor and split_key(after_anchor)
    or text:find("^%*[^ \t]+[ \t]+:[ \t]")
    or text:find("^%*[^ \t]+[ \t]+:$")
  then
    return not_supported(reader, "anchors and aliases of keys are", pos)
  end
end

---Go on with the line after the one that `reader.pos` is on, where nothing but a comment may follow.
---@param reader mermaid_text.yaml_reader.Reader
---@return mermaid_text.Error|nil err
local function end_line(reader)
  reader.pos = reader.text:match("^[ \t]*()", reader.pos) --[[@as integer]]
  if reader.pos <= #reader.text and not reader.text:find("^[\n#]", reader.pos) then
    return json.expected(reader, "the end of the line after the value")
  end
  while reader.starts[reader.index] and reader.starts[reader.index] <= reader.pos do
    reader.index = reader.index + 1
  end
end

---Read a block scalar, `|` or `>`.
---@param reader mermaid_text.yaml_reader.Reader with its first line as the next one, and at its position there
---@param indent integer that of the block it is in: its lines have more
---@return mermaid_text.json.Value|nil
---@return mermaid_text.Error|nil err
local function read_block_scalar(reader, indent)
  local style, marks, after = reader.text:match("^([|>])([%d%+%-]*)[ \t]*()", reader.pos)
  if not (marks:find("^[%+%-]?[1-9]?$") or marks:find("^[1-9][%+%-]$")) then
    reader.pos = reader.pos + 1
    return nil, json.expected(reader, ("an indentation from 1 to 9, `+` or `-` after `%s`"):format(style))
  end
  reader.pos = after --[[@as integer]]
  local err = end_line(reader)
  if err then
    return nil, err
  end

  local digit = marks:match("%d")
  ---@type integer|nil
  local width = digit and indent + tonumber(digit) or nil
  -- The text so far, the line breaks after it, and whether a line break next to its last line is not folded.
  local pieces, breaks, keeps = {}, 0, true
  while reader.lines[reader.index] do
    local line = reader.lines[reader.index]
    local spaces = #line:match("^ *")
    if line:find("[^ \t]") then
      width = width or spaces > indent and spaces or nil
      if not width or spaces < width then
        break
      end
      line = line:sub(width + 1)
      local starts_blank = line:find("^[ \t]") ~= nil
      if style == "|" or keeps or starts_blank then
        pieces[#pieces + 1] = ("\n"):rep(breaks)
      else
        pieces[#pieces + 1] = breaks == 1 and " " or ("\n"):rep(breaks - 1)
      end
      pieces[#pieces + 1] = line
      breaks, keeps = 0, starts_blank
    end
    breaks = breaks + 1
    reader.index = reader.index + 1
  end
  if marks:find("+", 1, true) then
    pieces[#pieces + 1] = ("\n"):rep(breaks)
  elseif #pieces > 0 and not marks:find("-", 1, true) then
    pieces[#pieces + 1] = "\n"
  end
  return new_value(reader, "string", table.concat(pieces))
end

---Read a plain scalar that is not in brackets. It goes on over the lines that are indented more than its block.
---@param reader mermaid_text.yaml_reader.Reader with its first line as the next one, and at its position there
---@param indent integer that of the block it is in
---@return mermaid_text.json.Value|nil
---@return mermaid_text.Error|nil err
local function read_plain(reader, indent)
  local text, commented = cut_comment(reader.text:match("^[^\n]*", reader.pos) --[[@as string]])
  if text:find("^[%]},%%@`]") or text:find("^%-[ \t]") or text == "-" then
    return nil, json.expected(reader, "a value")
  end
  if find_colon(text, 1) then
    return nil, json.at_position(reader, errors.syntax("a value with `: ` in it must be in quotes"), reader.pos)
  end
  local pieces, breaks = { text }, 0
  reader.index = reader.index + 1
  while reader.lines[reader.index] do
    local line = reader.lines[reader.index]
    local first = line:find("[^ \t]")
    if not first then
      breaks = breaks + 1
    elseif first - 1 <= indent then
      break
    elseif line:sub(first, first) == "#" then
      commented = true
    else
      reader.pos = reader.starts[reader.index] + first - 1
      if #line:match("^ *") <= indent then
        return nil, json.expected(reader, "spaces for the indentation", "a tab")
      end
      local more, more_commented = cut_comment(line:sub(first))
      if commented or find_colon(more, 1) then
        return nil, bad_indentation(reader, reader.pos)
      end
      pieces[#pieces + 1] = breaks == 0 and " " or ("\n"):rep(breaks)
      pieces[#pieces + 1] = more
      breaks, commented = 0, more_commented
    end
    reader.index = reader.index + 1
  end
  return plain_value(reader, table.concat(pieces))
end

---Go to the next line that has more than a comment.
---@param reader mermaid_text.yaml_reader.Reader
---@param first? boolean whether it is the first one of the document, which a tab may indent when it starts no block
---@return integer|nil indent the spaces it starts with, nil at the end of the document
---@return mermaid_text.Error|nil err
local function next_line(reader, first)
  while reader.lines[reader.index] and not reader.lines[reader.index]:find("^[ \t]*[^ \t#]") do
    reader.index = reader.index + 1
  end
  local line = reader.lines[reader.index]
  if not line then
    return nil
  end
  local indent = #line:match("^ *")
  local text = line:match("^[ \t]*(.*)$") --[[@as string]]
  if
    indent + #text < #line and not (first and not is_item(text) and not split_key(text) and not text:find("^[|>]"))
  then
    reader.pos = reader.starts[reader.index] + indent
    return nil, json.expected(reader, "spaces for the indentation", "a tab")
  end
  return indent
end

local read_block

---Read a value that starts on a line after something else, or that is no block collection.
---@param reader mermaid_text.yaml_reader.Reader with that line as the next one
---@param column integer where the value starts in the line
---@param indent integer that of the block the value is in
---@param level integer how many collections it is in, itself included if it is one
---@param after_key boolean whether it is that of a key, so that a sequence below it needs no more indentation
---@return mermaid_text.json.Value|nil
---@return mermaid_text.Error|nil err
local function read_rest(reader, column, indent, level, after_key)
  reader.pos = reader.starts[reader.index] + column - 1
  local text = reader.text
  while text:find("^&", reader.pos) do
    local err = read_anchor(reader)
    if err then
      return nil, err
    end
    reader.pos = text:match("^[ \t]*()", reader.pos) --[[@as integer]]
  end
  local char = text:sub(reader.pos, reader.pos)
  if char == "" or char == "\n" or char == "#" then
    -- An anchor alone on its line.
    reader.index = reader.index + 1
    return read_block(reader, indent + 1, level, after_key)
  end
  local err = check_supported(reader)
  if err then
    return nil, err
  elseif char == "|" or char == ">" then
    return read_block_scalar(reader, indent)
  elseif not char:find("[*{%[\"']") then
    return read_plain(reader, indent)
  end
  local value
  local start = reader.pos
  -- Only dashes are before a value that could be a key.
  local starts_entry = char:find("[%[{]") and reader.lines[reader.index]:find("^[ \t%-]*[%[{]")
  value, err = read_flow(reader, level, false)
  if value and starts_entry and text:find("^[ \t]*:[ \t\n]", reader.pos) then
    return nil, not_supported(reader, "complex keys are", start)
  end
  err = err or end_line(reader)
  return not err and value or nil, err
end

---Read the items of a block sequence.
---@param reader mermaid_text.yaml_reader.Reader with the line of the first one as the next one
---@param indent integer
---@param level integer how many collections it is in, itself included
---@return mermaid_text.json.Value|nil
---@return mermaid_text.Error|nil err
local function read_sequence(reader, indent, level)
  local value, err = new_collection(reader, "array", level, reader.starts[reader.index] + indent)
  if not value then
    return nil, err
  end
  repeat
    local line = reader.lines[reader.index]
    local column = line:match("^[ \t]*()", indent + 2) --[[@as integer]]
    local text = line:sub(column)
    ---@type mermaid_text.json.Value|nil
    local item
    if text == "" or text:sub(1, 1) == "#" then
      reader.index = reader.index + 1
      item, err = read_block(reader, indent + 1, level + 1, false)
    elseif is_item(text) or split_key(text) then
      local tab = line:sub(1, column - 1):find("\t", 1, true)
      if tab then
        reader.pos = reader.starts[reader.index] + tab - 1
        return nil, json.expected(reader, "spaces for the indentation", "a tab")
      end
      reader.lines[reader.index] = (" "):rep(column - 1) .. text
      item, err = read_block(reader, column - 1, level + 1, false)
    else
      err = check_key(reader, text, reader.starts[reader.index] + column - 1)
      if err then
        return nil, err
      end
      item, err = read_rest(reader, column, indent, level + 1, false)
    end
    if not item then
      return nil, err
    end
    value.entries[#value.entries + 1] = { value = item }
    local next_indent
    next_indent, err = next_line(reader)
    if err then
      return nil, err
    end
  until next_indent ~= indent or not is_item(reader.lines[reader.index]:sub(indent + 1))
  reader.unfinished[value] = nil
  return value
end

---Read the entries of a block mapping.
---@param reader mermaid_text.yaml_reader.Reader with the line of the first one as the next one
---@param indent integer
---@param level integer how many collections it is in, itself included
---@return mermaid_text.json.Value|nil
---@return mermaid_text.Error|nil err
local function read_mapping(reader, indent, level)
  local value, err = new_collection(reader, "object", level, reader.starts[reader.index] + indent)
  if not value then
    return nil, err
  end
  ---@type integer|nil
  local next_indent = indent
  repeat
    local line = reader.lines[reader.index]:sub(indent + 1)
    reader.pos = reader.starts[reader.index] + indent
    if next_indent > indent then
      return nil, bad_indentation(reader, reader.pos)
    end
    err = check_supported(reader)
    if err then
      return nil, err
    end
    local key, after = split_key(line)
    if not key or not after then
      if line:find("^[%[{].*[%]}][ \t]*:[ \t]") or line:find("^[%[{].*[%]}][ \t]*:$") then
        return nil, not_supported(reader, "complex keys are", reader.pos)
      end
      return nil, check_key(reader, line, reader.pos) or json.expected(reader, "a key and `:`")
    end
    if not key:find("^[\"']") then
      key = LITERALS[key] or key
    else
      key, err = unquote(reader, key)
      if not key then
        return nil, err
      end
    end
    ---@type mermaid_text.json.Value|nil
    local item
    if after > #line or line:sub(after, after) == "#" then
      reader.index = reader.index + 1
      item, err = read_block(reader, indent + 1, level + 1, true)
    else
      item, err = read_rest(reader, indent + after, indent, level + 1, true)
    end
    if not item then
      return nil, err
    end
    value.entries[#value.entries + 1] = { key = key, value = item }
    next_indent, err = next_line(reader)
    if err then
      return nil, err
    end
  until not next_indent or next_indent < indent
  reader.unfinished[value] = nil
  return value
end

---Read the value on the next lines. It is null when they are not indented enough.
---@param reader mermaid_text.yaml_reader.Reader
---@param min_indent integer
---@param level integer how many collections it is in, itself included if it is one
---@param after_key boolean whether it is that of a key: a sequence may then be indented one space less
---@return mermaid_text.json.Value|nil
---@return mermaid_text.Error|nil err
function read_block(reader, min_indent, level, after_key)
  local indent, err = next_line(reader, level == 1)
  if err then
    return nil, err
  end
  local text = indent and reader.lines[reader.index]:sub(indent + 1) or ""
  local item = is_item(text)
  if not indent or indent < min_indent - (item and after_key and 1 or 0) then
    return new_value(reader, "literal", "null")
  elseif item then
    return read_sequence(reader, indent, level)
  elseif split_key(text) then
    return read_mapping(reader, indent, level)
  end
  err = check_key(reader, text, reader.starts[reader.index] + indent)
  if err then
    return nil, err
  end
  local column = text:match("^[ \t]*()") --[[@as integer]]
  return read_rest(reader, indent + column, min_indent - 1, level, after_key)
end

---What a line of blocks ends with, after its dashes and its key.
---@param line string not one that goes on with the value of another
---@param parent integer the indentation of the block that a value on a line of its own is in
---@return integer indent that of the block which the value on this line, or below it, is in
---@return string value without an anchor and a comment
local function split_line(line, parent)
  local indent = parent
  local column = #line:match("^[ \t]*")
  local text = line:sub(column + 1)
  while is_item(text) do
    indent = column
    local after = text:match("^%-[ \t]*()") --[[@as integer]]
    column = column + after - 1
    text = text:sub(after)
  end
  local key, after = split_key(text)
  if key then
    indent = column
    text = text:sub(after --[[@as integer]])
  end
  return indent, (cut_comment((text:gsub("^&[^ \t]+[ \t]*", ""))))
end

---Take the directives, `%%{…}%%`, out of a document. As in Mermaid, what is around one is on one line then, also when the
---directive is on several. Those in quotes and in block scalars stay, as they are text.
---@param lines string[]
---@return string[] lines
---@return mermaid_text.yaml_reader.Cut[] cuts one for each directive over several lines, in their order
function M.without_directives(lines)
  local text = table.concat(lines, "\n")
  if not text:find("%%{", 1, true) then
    return lines, {}
  end
  ---@type string[], mermaid_text.yaml_reader.Cut[]
  local kept, cuts = {}, {}
  -- The pieces of the line that is read, and the length of them all.
  ---@type string[]
  local pieces, length = {}, 0
  -- Whether a value or a key may start here, whether a comment may, whether this is one, and in how many brackets it is.
  local fresh, spaced, commented, depth = true, true, false, 0
  -- What the last part was that is no white space: a colon or a dash, after which a blank starts a value, a quoted text or
  -- an alias in brackets, where the colon after it needs no blank, or an anchor, whose name goes on until a blank.
  local before_value, after_quotes, in_anchor = false, false, false
  -- Whether the line has a part yet, and whether it is one of blocks, not of a value that started above it.
  local started, structural = false, true
  -- The indentation of the block that a value on the next line is in, and the same of the plain scalar that may go on.
  local parent = -1
  ---@type integer|nil
  local plain
  -- The indentation that the next line of a block scalar has at least, and whether a line above it or a digit set it.
  ---@type integer|nil
  local width
  local exact = false
  ---@type table<string, boolean> the quotes that nothing closes from here on
  local unclosed = {}

  ---@param piece string
  local function keep(piece)
    pieces[#pieces + 1] = piece
    length = length + #piece
  end
  local function keep_line()
    kept[#kept + 1] = table.concat(pieces)
    pieces, length = {}, 0
  end
  ---@param part string
  local function keep_lines(part)
    for index, line in ipairs(util.split(part, "\n")) do
      if index > 1 then
        keep_line()
        structural = false
      end
      keep(line)
    end
  end

  local pos = 1
  while pos <= #text do
    if width and not started then
      local spaces_end, first, line_end = text:match("^ *()[ \t]*()[^\n]*()", pos)
      local spaces = length + spaces_end - pos
      if first < line_end and spaces >= width then
        width, exact = exact and width or spaces, true
        keep(text:sub(pos, line_end - 1))
        pos, started, structural = line_end, true, false
      elseif first < line_end and not json.after_directive(text, first) then
        width = nil
      else
        -- A blank line, or one that may be blank or a part of the scalar without its directive.
        keep(text:sub(pos, first - 1))
        pos = first
      end
    end
    if pos > #text then
      break
    end
    local char = text:sub(pos, pos)
    local after = char == "%" and json.after_directive(text, pos) or nil
    if after then
      local _, breaks = text:sub(pos, after - 1):gsub("\n", "")
      if breaks > 0 then
        cuts[#cuts + 1] = { index = #kept + 1, column = length + 1, breaks = breaks }
      end
    elseif char == "\n" then
      after = pos + 1
      keep_line()
      local line = kept[#kept]
      if depth == 0 and started and structural then
        local value
        parent, value = split_line(line, parent)
        local marks = value:match("^[|>]([%d%+%-]*)$")
        if value == "---" and line:find("^[ \t]*%-%-%-") then
          parent = -1
        elseif marks then
          local digit = marks:match("%d")
          width, exact = parent + (digit and tonumber(digit) or 1), digit ~= nil
        elseif value ~= "" and not value:find("^[\"'%[{*]") then
          plain = parent
        end
      end
      fresh = depth == 0 or fresh or before_value
      spaced, commented, before_value, in_anchor = true, false, false, false
      started, structural = false, depth == 0
    elseif char == " " or char == "\t" then
      after = text:match("^[ \t]+()", pos) --[[@as integer]]
      keep(text:sub(pos, after - 1))
      fresh, spaced, in_anchor = fresh or before_value, true, false
    elseif commented or char == "#" and spaced then
      commented = true
      after = text:match("^[^%%\n]+()", pos) or pos + 1
      keep(text:sub(pos, after - 1))
    else
      if not started and depth == 0 and structural then
        -- What is indented more than the block of a plain scalar goes on with it, whatever it starts with.
        if plain and length > plain then
          fresh, structural = false, false
        else
          plain = nil
        end
      end
      started = true
      in_anchor = fresh and (char == "&" or in_anchor and not char:find("[,%[%]{}]"))
      local quoted = fresh and not in_anchor and (char == '"' or char == "'")
      if quoted and not unclosed[char] then
        after = after_quoted(text, pos)
        unclosed[char] = not after
      end
      if quoted and after then
        keep_lines(text:sub(pos, after - 1))
        fresh, before_value, after_quotes = false, false, depth > 0
      elseif fresh and not in_anchor and char == "*" then
        after = text:match("^[^ \t\n,%[%]{}%%]+()", pos)
        while text:find("^%%", after) and not json.after_directive(text, after) do
          after = text:match("^[^ \t\n,%[%]{}%%]*()", after + 1)
        end
        keep(text:sub(pos, after - 1))
        fresh, before_value, after_quotes = false, false, depth > 0
      elseif in_anchor then
        after = text:match("^[^ \t\n,%[%]{}%%]+()", pos) or pos + 1
        keep(text:sub(pos, after - 1))
      else
        after = text:match("^[^ \t\n%%\"',:%[%]{}]+()", pos) or pos + 1
        local piece = text:sub(pos, after - 1)
        keep(piece)
        before_value = char == ":" or fresh and depth == 0 and piece == "-"
        if char == "[" or char == "{" then
          depth = (fresh or depth > 0) and depth + 1 or 0
          fresh = depth > 0
        elseif char == "]" or char == "}" then
          depth, fresh = math.max(depth - 1, 0), false
        elseif char == "," then
          fresh = depth > 0
        elseif char == ":" then
          fresh = after_quotes
        else
          fresh = false
        end
        after_quotes = false
      end
      spaced = false
    end
    pos = after --[[@as integer]]
  end
  keep_line()
  return kept, cuts
end

---Read a document.
---@param lines string[] without the indentation they share; one at least has more than a comment
---@param lnum integer the line of the diagram that the first one is
---@param cuts mermaid_text.yaml_reader.Cut[] what was taken out of `lines`; a column may be before the start of its line
---@param measure mermaid_text.Measure what cuts the text an error quotes
---@return mermaid_text.json.Value|nil
---@return mermaid_text.Error|nil err
function M.read(lines, lnum, cuts, measure)
  ---@type mermaid_text.yaml_reader.Reader
  local reader = {
    text = table.concat(lines, "\n"),
    pos = 1,
    lnum = lnum,
    measure = measure,
    lines = util.copy(lines),
    starts = {},
    index = 1,
    anchors = {},
    unfinished = {},
  }
  local start = 1
  for index, line in ipairs(lines) do
    reader.starts[index] = start
    start = start + #line + 1
  end
  reader.cuts = {}
  for index, cut in ipairs(cuts) do
    reader.cuts[index] = { pos = reader.starts[cut.index] + math.max(cut.column, 1) - 1, breaks = cut.breaks }
  end
  -- Tabs and line breaks aside, and the one that JSON allows too.
  local control = reader.text:find("[^%C\t\n\127]")
  if control then
    reader.pos = control
    return nil, json.expected(reader, "text")
  end

  local value, err = read_block(reader, 0, 1, false)
  if not value then
    return nil, err
  end
  local indent
  indent, err = next_line(reader)
  if indent then
    reader.pos = reader.starts[reader.index] + indent
    return nil, json.expected(reader, "nothing more after the YAML value")
  end
  return not err and value or nil, err
end

return M
