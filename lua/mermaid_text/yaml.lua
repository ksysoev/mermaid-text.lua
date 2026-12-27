---@brief The parser of Mermaid's YAML diagrams: statements, then a YAML document (lua/mermaid_text/yaml_reader.lua). The
--- statements are those of a JSON diagram (lua/mermaid_text/json.lua) and mean the same, but they are before the document
--- only, as nothing marks its end: it starts on the first line that is no statement, or after a `---`.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local json = require("mermaid_text.json")
local util = require("mermaid_text.util")

local M = {}

---The words that statements start with. Those whose text has no `: ` in it are true.
---@type table<string, boolean>
local KEYWORDS = { direction = true, classDef = false, class = true, style = false, click = true }

---Whether `line` is a statement for a path that is none, as it needs quotes: `runs-on` or `a key`.
---@param line string
---@return boolean
local function has_bad_path(line)
  local at = line:find("@{", 1, true)
  if not at then
    return line:find("^[^ \t:#]+:::[ \t]*[%w_%-]+$") ~= nil
  end
  -- Not an item, brackets, quotes or a comment.
  local path = line:sub(1, at - 1)
  return path:find("^[^:#\"'%[%]{},]+$") ~= nil
    and not path:find("^%-[ \t]")
    and line:find("}", at, true) == #line
    and line:find(":", at, true) ~= nil
end

---Whether a statement is at the position of `state`, and not the first line of the document: the key of a mapping may be
---one of the keywords, or start with one.
---@param state mermaid_text.json.State
---@return boolean
local function is_statement(state)
  local line = state.text:match("^[^\n]*", state.pos):gsub(Text.NBSP, " ")
  local after_path = json.path_end(line, 1)
  if after_path > 1 and line:find("^@{", after_path) then
    return true
  end
  line = Text.trim((line:gsub("%%%%.*", "")))
  if after_path > 1 and line:find("^:::[ \t]*[%w_%-]+$", after_path) then
    return true
  elseif has_bad_path(line) then
    return true
  end
  local word, rest = line:match("^(%a+)(.*)$")
  if KEYWORDS[word] == nil or rest ~= "" and not rest:find("^[ \t]+[^ \t:#]") then
    return false
  end
  rest = rest:gsub('"[^"]*"', "") .. " "
  return not rest:find(KEYWORDS[word] and ":[ \t]" or "^[ \t]+[^ \t]*:[ \t]")
end

---Whether `line` has nothing but a comment.
---@param line string
---@return boolean
local function is_blank(line)
  return not line:find("^[ \t]*[^ \t#]")
end

---The marker of a document that `line` starts with: `---` before one, `...` after it.
---@param line string
---@return string|nil
local function marker_of(line)
  line = line .. " "
  return line:match("^(%-%-%-)[ \t]") or line:match("^(%.%.%.)[ \t]")
end

---The lines from the position of `state` on. The first one is whole when only white space is before it.
---@param state mermaid_text.json.State
---@return string[]
---@return integer lnum of the first one
local function rest_of(state)
  local text, start = state.text, state.pos
  while true do
    if text:find("^[ \t]", start - 1) then
      start = start - 1
    elseif text:sub(start - #Text.NBSP, start - 1) == Text.NBSP then
      start = start - #Text.NBSP
    else
      break
    end
  end
  if text:sub(start - 1, start - 1) ~= "\n" then
    start = state.pos
  end
  local lines = util.split(text:sub(start), "\n")
  for index, line in ipairs(lines) do
    lines[index] = line:gsub("\r$", "")
  end
  local _, breaks = text:sub(1, start - 1):gsub("\n", "")
  return lines, state.lnum + breaks
end

---Read the document at the position of `state`.
---@param state mermaid_text.json.State
---@param blank integer the empty lines after the text of `state`
---@return mermaid_text.json.Value|nil
---@return mermaid_text.Error|nil err
local function read_document(state, blank)
  local raw, lnum = rest_of(state)
  -- A block scalar at the end may keep them.
  for _ = 1, blank do
    raw[#raw + 1] = ""
  end
  local reader = require("mermaid_text.yaml_reader")
  local cuts
  raw, cuts = reader.without_directives(raw)
  local index = 1
  ---The line of the diagram that `raw[at]` starts on, after the directives before its text.
  ---@param at integer
  ---@return integer
  local function lnum_of(at)
    local number = lnum + at - 1
    for _, cut in ipairs(cuts) do
      if cut.index < at or cut.index == at and is_blank(raw[at]:sub(1, cut.column - 1)) then
        number = number + cut.breaks
      end
    end
    return number
  end
  ---@param err mermaid_text.Error
  ---@return mermaid_text.Error
  local function at_index(err)
    return errors.at_line(err, lnum_of(index))
  end
  local function skip_blank()
    while raw[index] and is_blank(raw[index]) do
      index = index + 1
    end
  end
  ---@return integer
  local function indent_of()
    return #(raw[index] or ""):match("^ *")
  end

  skip_blank()
  if raw[index] and raw[index]:find("^%%[A-Z]") then
    return nil, at_index(errors.unsupported("directives of YAML are not supported yet"))
  end
  local marker_indent = indent_of()
  if raw[index] and marker_of(raw[index]:sub(marker_indent + 1)) == "---" then
    if not is_blank(raw[index]:sub(marker_indent + 4)) then
      return nil, at_index(errors.syntax("expected the end of the line after `---`"))
    end
    index = index + 1
    skip_blank()
  end

  local first, indent = index, indent_of()
  ---@type string[]
  local lines = {}
  while raw[index] do
    local line, spaces = raw[index], indent_of()
    if not is_blank(line) then
      -- The document may be indented more than its markers.
      local marker = (spaces == indent or spaces == marker_indent or spaces == 0) and marker_of(line:sub(spaces + 1))
      if marker == "..." then
        if not is_blank(line:sub(spaces + 4)) then
          return nil, at_index(errors.syntax("expected the end of the line after `...`"))
        end
        index = index + 1
        skip_blank()
        marker = raw[index]
      end
      if marker then
        return nil, at_index(errors.unsupported("several documents are not supported yet"))
      elseif not raw[index] then
        break
      elseif spaces < indent then
        return nil, at_index(errors.syntax("bad indentation"))
      end
    end
    lines[#lines + 1] = line:sub(math.min(spaces, indent) + 1)
    index = index + 1
  end
  if #lines == 0 then
    state.pos = #state.text + 1
    return nil, json.expected(state, "a YAML value")
  end
  -- As `lines` has them: from `first` on, and without the indentation.
  ---@type mermaid_text.yaml_reader.Cut[]
  local cuts_below = {}
  local lnum_first = lnum + first - 1
  for _, cut in ipairs(cuts) do
    local line = lines[cut.index - first + 1]
    if cut.index < first then
      lnum_first = lnum_first + cut.breaks
    elseif line then
      local column = cut.column - (#raw[cut.index] - #line)
      cuts_below[#cuts_below + 1] = { index = cut.index - first + 1, column = column, breaks = cut.breaks }
    end
  end
  return reader.read(lines, lnum_first, cuts_below, state.measure)
end

---Read a YAML diagram.
---@param lines string[] as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure what cuts the text an error quotes
---@return mermaid_text.json.Value|nil root
---@return mermaid_text.Error|nil err
function M.parse(lines, measure)
  local state, err = json.open(lines, "yaml", measure)
  if not state then
    return nil, err
  end
  ---@type mermaid_text.json.Fold[]
  local folds = {}
  repeat
    err = json.skip_to_statement(state)
    local read = false
    if not err and is_statement(state) then
      read, err = json.read_statement(state, folds)
      if not read and not err then
        local got = ("`%s`"):format(Text.clip(state.text:match("^[^\n@:]*", state.pos), measure))
        err = json.expected(state, 'a path such as `key[0].other` or `["a key"]`', got)
      end
    end
    if err then
      return nil, err
    end
  until not read
  local root
  local last = #lines
  while Text.trim(lines[last]) == "" do
    last = last - 1
  end
  -- What is after the last line break is no line.
  root, err = read_document(state, math.max(#lines - last - 1, 0))
  if not root then
    return nil, err
  end
  json.fold(root, folds)
  return root
end

return M
