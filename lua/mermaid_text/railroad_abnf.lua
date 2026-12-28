---@brief The parser of Mermaid's `railroad-abnf` diagrams, to the model of lua/mermaid_text/railroad.lua: the ABNF of RFC 5234,
--- with a `;` at the end of every rule, as Mermaid has it. A `;` with more text on its line starts a comment instead. What is
--- around the expressions is read by lua/mermaid_text/railroad_scanner.lua.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Scanner = require("mermaid_text.railroad_scanner")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

---The bases of numeric values, by their letters.
---@type table<string, integer>
local BASES = { b = 2, d = 10, x = 16 }

---The ranges of characters that are shown as such.
---@type string[]
local RANGES = { "^[0-9][0-9]$", "^[A-Z][A-Z]$", "^[a-z][a-z]$" }

---The syntax of ABNF that is not drawn, by its pattern.
---@type table<string, string>
local NOT_DRAWN = {
  ["^<[^>\n]*>"] = "prose values (`<...>`) are not supported yet",
  ['^%%[sSiI]"'] = 'texts with `%s"` or `%i"` are not supported yet',
}

---The character of a number: one of ASCII that has a shape or that the drawing has an escape for.
---@param digits string
---@param base integer
---@return string|nil
local function character(digits, base)
  digits = digits:gsub("^0+", "")
  -- Seven digits are enough in every base, and a longer number may be more than Lua can hold.
  local code = #digits <= 7 and tonumber(digits, base)
  if code and ((code >= 32 and code < 127) or code == 9 or code == 10 or code == 13) then
    return string.char(code)
  end
  return nil
end

---A numeric value: the text it stands for, or a range of characters. One that cannot be shown stays as it is written.
---@param scanner mermaid_text.railroad.Scanner
---@return mermaid_text.railroad.Node|nil node nil when none starts here
local function read_number(scanner)
  local written = scanner:take("^%%[xXdDbB]%x+")
  if not written then
    return nil
  end
  local parts = { written }
  local more = scanner.text:match("^[%-%.]%x+", scanner.pos)
  while more do
    parts[#parts + 1] = more
    scanner.pos = scanner.pos + #more
    more = scanner.text:match("^[%-%.]%x+", scanner.pos)
  end
  scanner.last = scanner.pos
  written = table.concat(parts)
  local base, value = BASES[written:sub(2, 2):lower()], written:sub(3)
  local first, last = value:match("^(%x+)%-(%x+)$")
  if first and last then
    local from, to = character(first, base), character(last, base)
    for _, range in ipairs(from and to and from <= to and RANGES or {}) do
      if (from .. to):find(range) then
        return scanner:leaf("characters", ("[%s-%s]"):format(from, to))
      end
    end
    return scanner:leaf("characters", written)
  end
  local characters = {}
  for digits in value:gmatch("[^%.]+") do
    local found = character(digits, base)
    if not found then
      return scanner:leaf("characters", written)
    end
    characters[#characters + 1] = found
  end
  return scanner:leaf("terminal", table.concat(characters))
end

---@type fun(scanner: mermaid_text.railroad.Scanner): mermaid_text.railroad.Node|nil
local read_alternation

---A text, a numeric value, a name or an expression in brackets.
---@param scanner mermaid_text.railroad.Scanner
---@return mermaid_text.railroad.Node|nil node nil without an error when none starts here
local function read_primary(scanner)
  local quoted = scanner:take('^"[^"]*"')
  if quoted then
    local first = scanner.pos - #quoted + 1
    quoted = Text.without_left_out(scanner.text, first, scanner.pos - 2, scanner.left_out)
    return scanner:leaf("terminal", (quoted:gsub("#(%w+);", Text.entity)))
  end
  local number = read_number(scanner)
  if number then
    return number
  end
  local bracket = scanner:take("^[%(%[]")
  if bracket then
    local inner = scanner:enclosed(bracket == "(" and "^%)" or "^%]", read_alternation)
    return inner and bracket == "[" and scanner:group("optional", { inner }) or inner
  end
  for pattern, message in pairs(NOT_DRAWN) do
    if scanner.text:find(pattern, scanner.pos) then
      return scanner:stop(errors.unsupported(message), scanner.pos)
    end
  end
  local name = scanner:reference()
  return name and scanner:leaf("nonterminal", name)
end

---`node` as often as `range` says: `n*m`, where both numbers may be missing, or `n`.
---@param scanner mermaid_text.railroad.Scanner
---@param node mermaid_text.railroad.Node
---@param range string whose first number is not above the second one
---@return mermaid_text.railroad.Node|nil
local function repeated(scanner, node, range)
  range = range:gsub("0*(%d+)", "%1")
  local least, most = range:match("^(%d*)%*(%d*)$")
  if not least then
    least, most = range, range
  end
  least = least == "" and "0" or least
  local kind = least == "0" and "zero_or_more" or "one_or_more"
  if most == "" then
    local count = least ~= "0" and least ~= "1" and least .. "+" or nil
    return scanner:group(kind, { node }, count)
  elseif most == "1" then
    return least == "1" and node or scanner:group("optional", { node })
  end
  return scanner:group(kind, { node }, least == most and least or least .. ".." .. most)
end

---An element with how often it is repeated before it.
---@param scanner mermaid_text.railroad.Scanner
---@return mermaid_text.railroad.Node|nil node nil without an error when none starts here
local function read_element(scanner)
  scanner:skip()
  local pos = scanner.pos
  local range = scanner:take("^%d*%*%d*") or scanner:take("^%d+")
  local least, most = (range or ""):match("^(%d+)%*(%d+)$")
  if least and tonumber(least) > tonumber(most) then
    scanner.pos = pos
    return scanner:fail()
  elseif range and tonumber(range:match("^%d*%*(%d+)$") or range) == 0 then
    return scanner:stop(errors.unsupported("repetitions of zero times are not supported yet"), pos)
  end
  local node = read_primary(scanner)
  if range and not node then
    return scanner:fail()
  end
  scanner:skip_classes()
  return range and node and repeated(scanner, node, range) or node
end

---@param scanner mermaid_text.railroad.Scanner
---@return mermaid_text.railroad.Node|nil
local function read_concatenation(scanner)
  return scanner:sequence(read_element)
end

---@param scanner mermaid_text.railroad.Scanner
---@return mermaid_text.railroad.Node|nil
function read_alternation(scanner)
  return scanner:choice(read_concatenation, "^/")
end

---Whether a comment is at `pos`: a `;` with more on its line than a comment of Mermaid (`%%`), or any outside of a rule.
---@param text string
---@param pos integer
---@param in_rule boolean
---@return boolean
local function is_comment(text, pos, in_rule)
  if not text:find("^;", pos) then
    return false
  elseif not in_rule then
    return true
  end
  local rest = Text.skip_blanks(text, pos + 1)
  return rest <= #text and not text:find("^%%%%", rest) and not text:sub(pos, rest - 1):find("\n", 1, true)
end

---@type mermaid_text.railroad.Form
local FORM = {
  comments = {},
  line_comment = is_comment,
  name = "^%a[%w%-]*",
  plain_quotes = true,
  defines = { "=/", "=" },
  ending = "at the end of a line",
  expression = read_alternation,
}

---Parse the source of a `railroad-abnf` diagram.
---@param lines string[] the lines of a mermaid_text.Source
---@param measure mermaid_text.Measure what cuts the text an error quotes
---@param max_depth? integer how deep expressions may be nested; default no limit
---@param left_out? table<integer, boolean> the lines that are no part of a text, as `read()` gives them
---@return mermaid_text.Railroad|nil
---@return mermaid_text.Error|nil err
function M.parse(lines, measure, max_depth, left_out)
  return Scanner.parse(lines, measure, FORM, max_depth, left_out)
end

return M
