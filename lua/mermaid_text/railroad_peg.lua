---@brief The parser of Mermaid's `railroad-peg` diagrams, to the model of lua/mermaid_text/railroad.lua: parsing expression
--- grammars with a `;` at the end of every rule, and with classes of characters (`[a-z]`), which Mermaid does not read. What
--- is around the expressions is read by lua/mermaid_text/railroad_scanner.lua.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Scanner = require("mermaid_text.railroad_scanner")
local Text = require("mermaid_text.text")

local M = {}

---What a sign before an element makes of it.
---@type table<string, mermaid_text.railroad.GroupKind>
local PREDICATES = { ["&"] = "followed_by", ["!"] = "not_followed_by" }

---A class of characters on one line, as it is written.
---@param scanner mermaid_text.railroad.Scanner
---@return mermaid_text.railroad.Node|nil node nil when none starts here, or it is empty or not closed
local function read_class(scanner)
  scanner:skip()
  local text, pos = scanner.text, scanner.pos
  if not text:find("^%[", pos) or text:find("^%[%^?%]", pos) then
    return nil
  end
  local found = text:find("[%]\\\n]", pos + 1)
  while found and text:find("^\\[^\n]", found) do
    found = text:find("[%]\\\n]", found + 2)
  end
  if not found or not text:find("^%]", found) then
    return nil
  end
  scanner.pos, scanner.last = found + 1, found + 1
  return scanner:leaf("characters", (text:sub(pos, found):gsub("#(%w+);", Text.entity)))
end

---@type fun(scanner: mermaid_text.railroad.Scanner): mermaid_text.railroad.Node|nil
local read_choice

---A text, a class of characters, any character, a name or an expression in brackets.
---@param scanner mermaid_text.railroad.Scanner
---@return mermaid_text.railroad.Node|nil node nil without an error when none starts here
local function read_primary(scanner)
  local quoted = scanner:quoted()
  if quoted then
    return scanner:leaf("terminal", quoted)
  end
  local class = read_class(scanner)
  if class then
    return class
  elseif scanner:take("^%.") then
    return scanner:leaf("characters", "any character")
  elseif scanner:take("^%(") then
    return scanner:enclosed("^%)", read_choice)
  end
  local name = scanner:reference()
  return name and scanner:leaf("nonterminal", name)
end

---An element with the sign before it and the one after it, which counts first.
---@param scanner mermaid_text.railroad.Scanner
---@return mermaid_text.railroad.Node|nil node nil without an error when none starts here
local function read_element(scanner)
  local predicate = scanner:take("^[&!]")
  local node = read_primary(scanner)
  if not node then
    return predicate and scanner:fail() or nil
  end
  scanner:skip_classes()
  local sign = scanner:take("^[?*+]")
  if sign then
    node = scanner:group(Scanner.POSTFIXES[sign], { node })
    scanner:skip_classes()
  end
  return node and predicate and scanner:group(PREDICATES[predicate], { node }) or node
end

---@param scanner mermaid_text.railroad.Scanner
---@return mermaid_text.railroad.Node|nil
local function read_sequence(scanner)
  return scanner:sequence(read_element)
end

---@param scanner mermaid_text.railroad.Scanner
---@return mermaid_text.railroad.Node|nil
function read_choice(scanner)
  return scanner:choice(read_sequence, "^/")
end

---@type mermaid_text.railroad.Form
local FORM = {
  comments = {},
  line_comment = function(text, pos)
    return text:find("^#", pos) ~= nil
  end,
  defines = { "<%-" },
  expression = read_choice,
}

---Parse the source of a `railroad-peg` diagram.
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
