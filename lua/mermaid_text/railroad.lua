---@brief The model of a railroad diagram, and the parser of the form it is written in as it is: Mermaid's `railroad`, where
--- an expression is `sequence(...)`, `choice(...)`, `optional(...)`, `zeroOrMore(...)`, `oneOrMore(...)`, `terminal("...")`,
--- `nonterminal("...")` or `special("...")`. The parsers of the other forms, such as lua/mermaid_text/railroad_ebnf.lua,
--- give the same model. What is around the expressions is read by lua/mermaid_text/railroad_scanner.lua.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local M = {}

---An expression that is a text: some characters, the name of a rule, a description, or one character of several, such as
---`[a-z]`.
---@alias mermaid_text.railroad.LeafKind "terminal"|"nonterminal"|"special"|"characters"

---An expression made of others. An exception is its first one, but not its second one. The last two take no text: they
---say what must follow, or must not.
---@alias mermaid_text.railroad.GroupKind "sequence"|"choice"|"optional"|"zero_or_more"|"one_or_more"|"exception"|"followed_by"|"not_followed_by"

---@class mermaid_text.railroad.Node
---@field kind mermaid_text.railroad.LeafKind|mermaid_text.railroad.GroupKind
---@field text? string of a leaf
---@field items mermaid_text.railroad.Node[] two or more of a sequence and a choice, two of an exception, none of a leaf, else one
---@field count? string how often one that is repeated comes, when that is limited: `3`, `2..5` or `2+`
---@field height integer how deep expressions are nested in it: 0 for a leaf

---@class mermaid_text.railroad.Rule
---@field name string
---@field expression mermaid_text.railroad.Node

---@class mermaid_text.Railroad
---@field title? string on one line
---@field rules mermaid_text.railroad.Rule[]
---@field items integer the leaves of all rules

---The expressions of any number of others, by their words.
---@type table<string, mermaid_text.railroad.GroupKind>
local LISTS = { sequence = "sequence", choice = "choice" }

---Those of one other.
---@type table<string, mermaid_text.railroad.GroupKind>
local WRAPPERS = { optional = "optional", zeroOrMore = "zero_or_more", oneOrMore = "one_or_more" }

---Those of a text.
---@type table<string, mermaid_text.railroad.LeafKind>
local LEAVES = { terminal = "terminal", nonterminal = "nonterminal", special = "special" }

---@type fun(scanner: mermaid_text.railroad.Scanner): mermaid_text.railroad.Node|nil
local read_expression

---@param scanner mermaid_text.railroad.Scanner
---@return mermaid_text.railroad.Node[]|nil
local function read_list(scanner)
  local items = {}
  repeat
    local item = read_expression(scanner)
    if not item then
      return nil
    end
    items[#items + 1] = item
  until not scanner:take("^,")
  return items
end

---@param scanner mermaid_text.railroad.Scanner
---@return mermaid_text.railroad.Node|nil
function read_expression(scanner)
  scanner:skip()
  local pos = scanner.pos
  local word = not scanner:rule_name() and scanner:name() or ""
  if not (LISTS[word] or WRAPPERS[word] or LEAVES[word]) or not scanner:take("^%(") then
    scanner.pos = pos
    return scanner:fail()
  end
  ---@type mermaid_text.railroad.Node|nil
  local node
  if LEAVES[word] then
    local text = scanner:quoted()
    if not text or not scanner:take("^%)") then
      return scanner:fail()
    end
    node = scanner:leaf(LEAVES[word], text)
  elseif WRAPPERS[word] then
    local item = scanner:enclosed("^%)", read_expression)
    node = item and scanner:group(WRAPPERS[word], { item })
  else
    local items = scanner:enclosed("^%)", read_list)
    node = items and scanner:group(LISTS[word], items)
  end
  scanner:skip_classes()
  return node
end

---@type mermaid_text.railroad.Form
local FORM = { comments = { ["/*"] = "*/" }, defines = { "=" }, expression = read_expression }

---Parse the source of a `railroad` diagram.
---@param lines string[] the lines of a mermaid_text.Source
---@param measure mermaid_text.Measure what cuts the text an error quotes
---@param max_depth? integer how deep expressions may be nested; default no limit
---@param left_out? table<integer, boolean> the lines that are no part of a text, as `read()` gives them
---@return mermaid_text.Railroad|nil
---@return mermaid_text.Error|nil err
function M.parse(lines, measure, max_depth, left_out)
  return require("mermaid_text.railroad_scanner").parse(lines, measure, FORM, max_depth, left_out)
end

return M
