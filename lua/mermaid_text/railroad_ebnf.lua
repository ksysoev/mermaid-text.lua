---@brief The parser of Mermaid's `railroad-ebnf` diagrams, to the model of lua/mermaid_text/railroad.lua. It reads the EBNF
--- of the W3C (`a b? c* d+`) and that of ISO 14977 (`a , [ b ] , { c }`), also mixed, as Mermaid does. What is around the
--- expressions is read by lua/mermaid_text/railroad_scanner.lua.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Text = require("mermaid_text.text")

local M = {}

---What a sign after an element makes of it.
---@type table<string, mermaid_text.railroad.GroupKind>
local POSTFIXES = { ["?"] = "optional", ["*"] = "zero_or_more", ["+"] = "one_or_more" }

---The brackets: the pattern of the closing one, and what is made of an element in them.
---@type table<string, { closer: string, kind?: mermaid_text.railroad.GroupKind }>
local BRACKETS = {
  ["("] = { closer = "^%)" },
  ["["] = { closer = "^%]", kind = "optional" },
  ["{"] = { closer = "^}", kind = "zero_or_more" },
}

---Whether `text`, between two `?` that may be the signs of elements, has more of the syntax than words: a `|`, a text in
---quotes, a comment, a bracket without its partner, or a sign at its start.
---@param text string
---@return boolean
local function has_syntax(text)
  local rest = text:gsub("%b()", ""):gsub("%b[]", ""):gsub("%b{}", "")
  for _, pattern in ipairs({ '[|"]', "^'", "[%s,%(%[{]'", "^[,%-*+]", "%%%%", "/%*", "%(%*" }) do
    if text:find(pattern) then
      return true
    end
  end
  return rest:find("[%(%)%[%]{}]") ~= nil
end

---The special sequence `? text ?` that is next.
---@param scanner mermaid_text.railroad.Scanner
---@param behind? boolean whether it is behind an element without a `,`, where the `?` may be the sign of that one instead
---@return string|nil text nil when there is none
---@return integer|nil after the position after it
local function find_special(scanner, behind)
  scanner:skip()
  local text, pos = scanner.text, scanner.pos
  if not text:find("^%?", pos) then
    return nil
  end
  local from = pos + 1
  local found = text:find("[?;]", from)
  -- The `;` of an entity code is part of the text.
  while found and text:find("^;", found) and text:sub(from, found):find("#%w+;$") do
    from = found + 1
    found = text:find("[?;]", from)
  end
  if not found or text:find("^;", found) then
    return nil
  end
  local special = Text.strip(text:sub(pos + 1, found - 1))
  if special == "" or (behind and has_syntax(special)) then
    return nil
  end
  return (special:gsub("#(%w+);", Text.entity)), found + 1
end

---@type fun(scanner: mermaid_text.railroad.Scanner): mermaid_text.railroad.Node|nil
local read_choice

---A terminal, a name, a special sequence or an expression in brackets.
---@param scanner mermaid_text.railroad.Scanner
---@return mermaid_text.railroad.Node|nil node nil without an error when none starts here
local function read_primary(scanner)
  local terminal = scanner:quoted()
  if terminal then
    return scanner:leaf("terminal", terminal)
  end
  local special, after = find_special(scanner)
  if special and after then
    scanner.pos, scanner.last = after, after
    return scanner:leaf("special", special)
  end
  local bracket = BRACKETS[scanner:take("^[%(%[{]")]
  if bracket then
    local inner = scanner:enclosed(bracket.closer, read_choice)
    return inner and bracket.kind and scanner:group(bracket.kind, { inner }) or inner
  end
  local name = not scanner:rule_name() and not scanner:at_styling() and scanner:name()
  if not name then
    return nil
  end
  if name:find("[^%-]%-$") then
    -- The sign of an exception, `a- b`, and no part of the name.
    name = name:sub(1, -2)
    scanner.pos, scanner.last = scanner.pos - 1, scanner.last - 1
  end
  return scanner:leaf("nonterminal", name)
end

---An element with the signs after it.
---@param scanner mermaid_text.railroad.Scanner
---@return mermaid_text.railroad.Node|nil node nil without an error when none starts here
local function read_term(scanner)
  local node = read_primary(scanner)
  while node do
    scanner:skip_classes()
    local after = scanner.last
    scanner:skip()
    -- Right after an element, `?` is its sign. After white space it may start a special sequence.
    if scanner.pos > after and find_special(scanner, true) then
      return node
    end
    local sign = scanner:take("^[?*+%-]")
    if not sign then
      return node
    elseif sign == "-" then
      local except = read_primary(scanner)
      if not except then
        return scanner:fail()
      end
      node = scanner:group("exception", { node, except })
    else
      node = scanner:group(POSTFIXES[sign], { node })
    end
  end
  return nil
end

---@param scanner mermaid_text.railroad.Scanner
---@return mermaid_text.railroad.Node|nil
local function read_sequence(scanner)
  local items = {}
  local comma
  repeat
    local item = read_term(scanner)
    if not item then
      if scanner.err or comma or #items == 0 then
        return scanner:fail()
      end
      break
    end
    items[#items + 1] = item
    comma = scanner:take("^,")
  until false
  return scanner:group("sequence", items)
end

---@param scanner mermaid_text.railroad.Scanner
---@return mermaid_text.railroad.Node|nil
function read_choice(scanner)
  local items = {}
  repeat
    local item = read_sequence(scanner)
    if not item then
      return nil
    end
    items[#items + 1] = item
  until not scanner:take("^|")
  return scanner:group("choice", items)
end

---@type mermaid_text.railroad.Form
local FORM = {
  comments = { ["/*"] = "*/", ["(*"] = "*)" },
  defines = { "=", "::=" },
  expression = read_choice,
}

---Parse the source of a `railroad-ebnf` diagram.
---@param lines string[] the lines of a mermaid_text.Source
---@param measure mermaid_text.Measure what cuts the text an error quotes
---@param max_depth? integer how deep expressions may be nested; default no limit
---@return mermaid_text.Railroad|nil
---@return mermaid_text.Error|nil err
function M.parse(lines, measure, max_depth)
  return require("mermaid_text.railroad_scanner").parse(lines, measure, FORM, max_depth)
end

return M
