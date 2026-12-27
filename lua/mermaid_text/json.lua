---@brief The parser of Mermaid's JSON diagrams: a JSON value, and the statements on lines of their own before and after
--- it. The value is strict JSON (RFC 8259), without comments or trailing commas. Its entries keep the order of the
--- source, and a key that is there twice has two. Of the statements only `path@{ view: collapsed }` changes the drawing;
--- `direction` and the styling ones (`classDef`, `class`, `style`, `click`, `path:::name`) are read and ignored.
--- The parser of YAML diagrams (lua/mermaid_text/yaml.lua) has the same statements and reads them here.
---
--- As a string of the value may hold any text, lua/mermaid_text/source.lua leaves the lines below the keyword as they
--- are: what it takes out in the other types (comments, directives, `accTitle` and `accDescr`) is skipped here, and only
--- outside the value. Directives are skipped in the value too, but not in its strings.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local M = {}

---A value of a document, JSON or YAML.
---@class mermaid_text.json.Value
---@field kind "object"|"array"|"string"|"literal" a literal is a number, `true`, `false` or `null`
---@field text string of a string, with its escapes decoded, or of a literal, as written; else empty
---@field entries mermaid_text.json.Entry[] of an object or an array, in the order of the source; else empty
---@field collapsed? boolean whether its entries are left out of the drawing
---@field alias? boolean whether it stands for a value of a YAML document that is elsewhere: `entries` is that one's
---@field cyclic? boolean of an alias, whether it is somewhere in the value it stands for, and so has no end

---@class mermaid_text.json.Entry
---@field key? string nil in an array
---@field value mermaid_text.json.Value

---Where the reading of a diagram is.
---@class mermaid_text.json.State
---@field text string the diagram from the line of its keyword on, without the white space at its end
---@field pos integer
---@field lnum integer the line that `text` starts on
---@field measure mermaid_text.Measure what cuts the text an error quotes
---@field cuts? mermaid_text.json.Cut[] what was taken out of `text`

---A place where line breaks were taken out of a text.
---@class mermaid_text.json.Cut
---@field pos integer the position of what follows it
---@field breaks integer

---A statement `path@{ view: … }`.
---@class mermaid_text.json.Fold
---@field path (string|integer)[] a key for each object and an index, from 0, for each array on the way to the value
---@field collapsed boolean

-- How deep values may be nested, as in Mermaid: the parser calls itself for each level.
local MAX_NESTING = 256

---@type table<string, string>
local ESCAPES = {
  ['"'] = '"',
  ["\\"] = "\\",
  ["/"] = "/",
  b = "\b",
  f = "\f",
  n = "\n",
  r = "\r",
  t = "\t",
}

-- What stands for half of a character over U+FFFF without its other half.
local REPLACEMENT = "\239\191\189"

---@type table<string, boolean>
local LITERALS = { ["true"] = true, ["false"] = true, ["null"] = true }

---@type table<string, boolean>
local STYLING = { classDef = true, class = true, style = true, click = true }

---@type table<string, boolean>
local DIRECTIONS = { TB = true, TD = true, BT = true, LR = true, RL = true }

---`err` with the line of the position `pos` in front, or of the last text when that is after the end.
---@param state mermaid_text.json.State
---@param err mermaid_text.Error
---@param pos integer
---@return mermaid_text.Error
function M.at_position(state, err, pos)
  pos = math.min(pos, #state.text)
  local _, breaks = state.text:sub(1, pos - 1):gsub("\n", "")
  for _, cut in ipairs(state.cuts or {}) do
    breaks = breaks + (cut.pos <= pos and cut.breaks or 0)
  end
  return errors.at_line(err, state.lnum + breaks)
end

---What is at the position of `state`, for an error.
---@param state mermaid_text.json.State
---@return string
local function found(state)
  local text, pos = state.text, state.pos
  if pos > #text then
    return "the end of the text"
  end
  local char = text:sub(pos, pos)
  if char == '"' then
    return "a string"
  elseif char == "\n" or char == "\r" then
    return "the end of the line"
  elseif char:find("%c") then
    return "a control character"
  elseif char == "`" then
    return "a backtick"
  end
  local token = text:match("^[%w_%$%+%.%-]+", pos) or text:match("^[^\128-\191][\128-\191]*", pos) or char
  return ("`%s`"):format(Text.clip(token, state.measure))
end

---The error for a text that is not what must be at the position of `state`.
---@param state mermaid_text.json.State
---@param what string
---@param got? string default: what is there
---@return mermaid_text.Error
function M.expected(state, what, got)
  return M.at_position(state, errors.syntax(("expected %s, got %s"):format(what, got or found(state))), state.pos)
end

---The code unit of the escape `\uXXXX` at `pos`.
---@param text string
---@param pos integer
---@return integer|nil
local function code_unit(text, pos)
  local digits = text:match("^\\u(%x%x%x%x)", pos)
  return digits and tonumber(digits, 16) --[[@as integer|nil]]
end

---The character of the escape at `pos`, which starts with a backslash.
---@param text string
---@param pos integer
---@return string|nil char nil when JSON has no such escape
---@return integer after
function M.read_escape(text, pos)
  local char = ESCAPES[text:sub(pos + 1, pos + 1)]
  if char then
    return char, pos + 2
  end
  local unit = code_unit(text, pos)
  if not unit then
    return nil, pos
  elseif unit < 0xD800 or unit > 0xDFFF then
    return util.utf8_char(unit), pos + 6
  end
  -- A character over U+FFFF is written as two halves.
  local low = unit < 0xDC00 and code_unit(text, pos + 6)
  if low and low >= 0xDC00 and low <= 0xDFFF then
    return util.utf8_char(0x10000 + (unit - 0xD800) * 0x400 + low - 0xDC00), pos + 12
  end
  return REPLACEMENT, pos + 6
end

---Read the string at the position of `state`, which is that of its first quote.
---@param state mermaid_text.json.State
---@return string|nil text
---@return mermaid_text.Error|nil err
local function read_string(state)
  local text = state.text
  local pieces = {}
  local from, pos = state.pos + 1, state.pos + 1
  while true do
    local stop = text:find('[%c"\\]', pos)
    local char = stop and text:sub(stop, stop) or ""
    if not stop or char == "\n" or text:find("^\r\n", stop) then
      return nil,
        M.expected(state, 'a `"` at the end of the string', stop and "the end of the line" or "the end of the text")
    elseif char == '"' then
      pieces[#pieces + 1] = text:sub(from, stop - 1)
      state.pos = stop + 1
      return table.concat(pieces)
    elseif char == "\\" then
      local decoded, after = M.read_escape(text, stop)
      if not decoded then
        state.pos = stop
        local got = text:match("^\\u%x*", stop) or text:match("^\\[%g ]", stop) or "\\"
        return nil, M.expected(state, 'an escape of JSON (`\\"`, `\\\\`, `\\n`, `\\u0041`, ...)', ("`%s`"):format(got))
      end
      pieces[#pieces + 1] = text:sub(from, stop - 1)
      pieces[#pieces + 1] = decoded
      from, pos = after, after
    elseif char == "\127" then
      -- The one control character that JSON allows.
      pos = stop + 1
    else
      state.pos = stop
      return nil, M.expected(state, "an escape such as `\\t` in the string")
    end
  end
end

---Whether `text` is a number of JSON.
---@param text string
---@return boolean
local function is_number(text)
  local pos = text:match("^%-?0()") or text:match("^%-?[1-9]%d*()")
  pos = pos and (text:match("^%.%d+()", pos) or pos)
  pos = pos and (text:match("^[eE][%+%-]?%d+()", pos) or pos)
  return pos == #text + 1
end

---The position after the directive at `pos`, which may be on several lines, or nil when none starts there or nothing
---closes it before the next one.
---@param text string
---@param pos integer
---@return integer|nil
function M.after_directive(text, pos)
  if not text:find("^%%%%{", pos) then
    return nil
  end
  local other = text:find("%%{", pos + 3, true)
  -- The `%%` of its end and a brace after it look like the start of one: `%%{a}%%{`.
  local _, last = text:sub(pos, other and other + 1):find("}%%", 1, true)
  return last and pos + last
end

---Move `state` over the white space of JSON and over directives.
---@param state mermaid_text.json.State
---@return string char the one after it, empty at the end
local function skip_space(state)
  local text = state.text
  ---@type integer|nil
  local after = state.pos
  while after do
    state.pos = text:match("^[ \t\r\n]*()", after) --[[@as integer]]
    after = M.after_directive(text, state.pos)
  end
  return text:sub(state.pos, state.pos)
end

---Read a string, a number, `true`, `false` or `null`.
---@param state mermaid_text.json.State
---@return mermaid_text.json.Value|nil
---@return mermaid_text.Error|nil err
local function read_scalar(state)
  if state.text:sub(state.pos, state.pos) == '"' then
    local text, err = read_string(state)
    return text and { kind = "string", text = text, entries = {} } or nil, err
  end
  local token = state.text:match("^[%w_%$%+%.%-]+", state.pos) or ""
  if token:find("^%-?%d") then
    if not is_number(token) then
      return nil, M.expected(state, "a number of JSON, such as `12`, `-0.5` or `1e3`")
    end
  elseif not LITERALS[token] then
    return nil, M.expected(state, "a value")
  end
  state.pos = state.pos + #token
  return { kind = "literal", text = token, entries = {} }
end

---Read the key of an entry and the colon after it.
---@param state mermaid_text.json.State
---@param first boolean whether it may be the end of the object too
---@return string|nil key
---@return mermaid_text.Error|nil err
local function read_key(state, first)
  if skip_space(state) ~= '"' then
    return nil, M.expected(state, first and "a key in double quotes or `}`" or "a key in double quotes")
  end
  local key, err = read_string(state)
  if not key then
    return nil, err
  end
  if skip_space(state) ~= ":" then
    return nil, M.expected(state, "`:` after the key")
  end
  state.pos = state.pos + 1
  return key
end

---Read the value at the position of `state` or after the white space there.
---@param state mermaid_text.json.State
---@param level integer how many objects and arrays it is in
---@return mermaid_text.json.Value|nil
---@return mermaid_text.Error|nil err
local function read_value(state, level)
  local opener = skip_space(state)
  if opener ~= "{" and opener ~= "[" then
    return read_scalar(state)
  elseif level >= MAX_NESTING then
    local message = ("too large to draw (nested deeper than %d levels)"):format(MAX_NESTING)
    return nil, M.at_position(state, errors.too_large(message), state.pos)
  end
  local closer = opener == "{" and "}" or "]"
  ---@type mermaid_text.json.Value
  local value = { kind = opener == "{" and "object" or "array", text = "", entries = {} }
  state.pos = state.pos + 1
  if skip_space(state) == closer then
    state.pos = state.pos + 1
    return value
  end
  while true do
    ---@type string|nil, mermaid_text.json.Value|nil, mermaid_text.Error|nil
    local key, item, err
    if opener == "{" then
      key, err = read_key(state, #value.entries == 0)
      if not key then
        return nil, err
      end
    end
    item, err = read_value(state, level + 1)
    if not item then
      return nil, err
    end
    value.entries[#value.entries + 1] = { key = key, value = item }
    local char = skip_space(state)
    if char ~= closer and char ~= "," then
      return nil, M.expected(state, ("`,` or `%s`"):format(closer))
    end
    state.pos = state.pos + 1
    if char == closer then
      return value
    end
  end
end

---The position after the directive or the comment at `pos`, or nil when neither starts there. A directive may be on
---several lines; one that nothing closes is a comment, which ends with its line.
---@param text string
---@param pos integer
---@return integer|nil
local function after_comment(text, pos)
  if not text:find("^%%%%", pos) then
    return nil
  end
  return M.after_directive(text, pos) or text:find("\n", pos, true) or #text + 1
end

---The position of the first character at `pos` or after it that is no white space, on the same line. Around the value
---no-break spaces are white space, as in the other types.
---@param text string
---@param pos integer
---@return integer
local function skip_blanks(text, pos)
  while true do
    pos = text:match("^[ \t\r\v\f]*()", pos) --[[@as integer]]
    if text:sub(pos, pos + #Text.NBSP - 1) ~= Text.NBSP then
      return pos
    end
    pos = pos + #Text.NBSP
  end
end

---Move `state` to the next statement or value: over white space, comments, directives, and the texts for screen readers.
---@param state mermaid_text.json.State
---@return mermaid_text.Error|nil err
function M.skip_to_statement(state)
  local text = state.text
  while true do
    state.pos = Text.skip_blanks(text, state.pos)
    local after = after_comment(text, state.pos)
    if not after then
      local word, word_end = text:match("^(%a+)()", state.pos)
      word = word and word:lower()
      local sign_pos = word and skip_blanks(text, word_end) or state.pos
      local sign = text:sub(sign_pos, sign_pos)
      if (word == "acctitle" or word == "accdescr") and sign == ":" then
        after = text:find("\n", sign_pos, true) or #text + 1
      elseif word == "accdescr" and sign == "{" then
        local close = text:find("}", sign_pos, true)
        if not close then
          return M.at_position(state, errors.syntax("`accDescr` is not closed"), state.pos)
        end
        after = close + 1
      else
        return nil
      end
    end
    state.pos = after
  end
end

---Check that nothing but a comment is between the position of `state` and the end of its line.
---@param state mermaid_text.json.State
---@param what string what ends there
---@return mermaid_text.Error|nil err
function M.check_line_end(state, what)
  local text = state.text
  while true do
    state.pos = skip_blanks(text, state.pos)
    local after = after_comment(text, state.pos)
    if not after then
      break
    end
    state.pos = after
  end
  if state.pos <= #text and text:sub(state.pos, state.pos) ~= "\n" then
    return M.expected(state, "the end of the line after " .. what)
  end
end

---Where the path at `pos` ends that a statement starts with, or something like one.
---@param text string
---@param pos integer
---@return integer after `pos` when there is none
function M.path_end(text, pos)
  while true do
    local after = text:match("^[%w_%$%.%[%]]+()", pos)
    if not after and text:find('^"', pos) then
      after = pos + 1
      repeat
        after = text:match('^[^\n"\\]*()', after) --[[@as integer]]
        local escape = text:match("^\\[^\n]()", after)
        after = escape or after
      until not escape
      after = text:match('^"()', after)
    end
    if not after then
      return pos
    end
    pos = after
  end
end

---Read the path at the position of `state`, up to `last`: `key`, `key[0].other`, `["a key"]`, or `$` for the document.
---@param state mermaid_text.json.State
---@param last integer
---@return (string|integer)[]|nil path
---@return mermaid_text.Error|nil err
local function read_path(state, last)
  local text, start = state.text, state.pos
  local path = {}
  -- A key without a dot before it may only be the first.
  local pos = text:match("^%$()%f[%.%[@:]", start) or start
  while pos <= last do
    local bare, after = text:match((pos == start and "^" or "^%.") .. "([%a_%$][%w_%$]*)()", pos)
    ---@type string|integer|nil
    local step = bare
    if not step then
      local index, index_after = text:match("^%[(%d+)%]()", pos)
      if index and (index == "0" or not index:find("^0")) then
        step, after = tonumber(index), index_after
      elseif text:find('^%["', pos) then
        state.pos = pos + 1
        local err
        step, err = read_string(state)
        if not step then
          return nil, err
        end
        after = text:match("^%]()", state.pos)
      end
    end
    if not step or not after then
      state.pos = start
      local got = ("`%s`"):format(Text.clip(text:sub(start, last), state.measure))
      return nil, M.expected(state, 'a path such as `key[0].other` or `["a key"]`', got)
    end
    path[#path + 1] = step
    pos = after --[[@as integer]]
  end
  state.pos = pos
  return path
end

---Read the statement at the position of `state`, a line, if there is one.
---@param state mermaid_text.json.State
---@param folds mermaid_text.json.Fold[] gets the one of the statement
---@return boolean read
---@return mermaid_text.Error|nil err
function M.read_statement(state, folds)
  local text = state.text
  local after_path = M.path_end(text, state.pos)
  local class_end = after_path > state.pos and text:match("^:::[ \t]*[%w_%-]+()", after_path)
  if after_path > state.pos and text:find("^@{", after_path) then
    local path, err = read_path(state, after_path - 1)
    if not path then
      return false, err
    end
    local data = text:match("^@[^\r\n}]*}?", state.pos) --[[@as string]]
    local view = data:gsub(Text.NBSP, " "):match("^@{%s*[\"']?view[\"']?%s*:%s*[\"']?(%a+)[\"']?%s*,?%s*}$")
    if view ~= "collapsed" and view ~= "expanded" then
      local got = ("`%s`"):format(Text.clip(data, state.measure))
      return false, M.expected(state, "`@{ view: collapsed }` or `@{ view: expanded }`", got)
    end
    folds[#folds + 1] = { path = path, collapsed = view == "collapsed" }
    state.pos = state.pos + #data
    return true, M.check_line_end(state, "the statement")
  elseif class_end then
    state.pos = class_end
    return true, M.check_line_end(state, "the statement")
  end
  local word, after = text:match("^(%a+)()%f[^%w_%-]", state.pos)
  if word == "direction" then
    state.pos = skip_blanks(text, after)
    local direction = text:match("^%a+%f[^%w_%-]", state.pos)
    if not DIRECTIONS[direction] then
      return false, M.expected(state, "`TB`, `TD`, `BT`, `LR` or `RL` after `direction`")
    end
    state.pos = state.pos + #direction
    return true, M.check_line_end(state, "the statement")
  elseif STYLING[word] then
    state.pos = text:find("\n", after, true) or #text + 1
    return true
  end
  return false
end

---The value that `path` leads to. Of a key that is there twice it is the first, and no path leads on from an alias, as in
---Mermaid.
---@param root mermaid_text.json.Value
---@param path (string|integer)[]
---@return mermaid_text.json.Value|nil
local function value_at(root, path)
  local value = root
  for _, step in ipairs(path) do
    ---@type mermaid_text.json.Value|nil
    local below
    if value.kind == "array" and type(step) == "number" then
      local entry = value.entries[step + 1]
      below = entry and entry.value
    elseif value.kind == "object" and type(step) == "string" then
      for _, entry in ipairs(value.entries) do
        if entry.key == step then
          below = entry.value
          break
        end
      end
    end
    if not below or value.alias then
      return nil
    end
    value = below
  end
  return value
end

---Do what the statements `path@{ view: … }` say.
---@param root mermaid_text.json.Value
---@param folds mermaid_text.json.Fold[] in the order of the source
function M.fold(root, folds)
  for _, fold in ipairs(folds) do
    local value = value_at(root, fold.path)
    -- As in Mermaid, the document itself cannot be collapsed.
    if value and value ~= root then
      value.collapsed = fold.collapsed
    end
  end
end

---Read the line of the keyword.
---@param lines string[] as lua/mermaid_text/source.lua gives them
---@param keyword string
---@param measure mermaid_text.Measure what cuts the text an error quotes
---@return mermaid_text.json.State|nil state at the end of that line
---@return mermaid_text.Error|nil err
function M.open(lines, keyword, measure)
  local lnum = 1
  while lines[lnum] and Text.trim(lines[lnum]) == "" do
    lnum = lnum + 1
  end
  local header = Text.trim(lines[lnum] or "")
  local word = header:match("^[^%s;]*") --[[@as string]]
  if not Source.is_keyword(word, { keyword }) then
    return nil, errors.cannot_parse(header, measure, lnum)
  end
  -- Without the no-break spaces around the keyword.
  local below = table.concat(lines, "\n", lnum + 1)
  ---@type mermaid_text.json.State
  local state = { text = Text.trim(header .. "\n" .. below), pos = #word + 1, lnum = lnum, measure = measure }
  local err = M.check_line_end(state, "`" .. word .. "`")
  if err then
    return nil, err
  end
  return state
end

---Read a JSON diagram.
---@param lines string[] as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure what cuts the text an error quotes
---@return mermaid_text.json.Value|nil root
---@return mermaid_text.Error|nil err
function M.parse(lines, measure)
  local state, err = M.open(lines, "json", measure)
  if not state then
    return nil, err
  end

  ---@type mermaid_text.json.Value|nil
  local root
  ---@type mermaid_text.json.Fold[]
  local folds = {}
  while true do
    err = M.skip_to_statement(state)
    if err then
      return nil, err
    end
    if state.pos > #state.text then
      break
    end
    local read
    read, err = M.read_statement(state, folds)
    if not read and not err then
      if root then
        return nil, M.expected(state, "nothing more after the JSON value")
      end
      root, err = read_value(state, 0)
      err = err or M.check_line_end(state, "the JSON value")
    end
    if err then
      return nil, err
    end
  end
  if not root then
    return nil, M.expected(state, "a JSON value")
  end
  M.fold(root, folds)
  return root
end

return M
