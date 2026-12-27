---@brief The parser of Mermaid requirement diagrams: the lines of a `requirementDiagram` in, a
--- mermaid_text.Graph out. A requirement of any type (`requirement`, `designConstraint`, …) and an element
--- are nodes with their fields as rows of a compartment, and a relation, in either notation
--- (`a - satisfies -> b`, `b <- satisfies - a`), is an edge labelled with its type. The syntax is the one
--- of Mermaid 13: names and texts are quoted, or end at one of `: , { < > - =`; keywords are read in any case;
--- a `#` or a `%` where a word may start begins a comment.
---
--- As in Mermaid, the first of two definitions of a name is kept, and so is the first of two values of a
--- field. A relation may come before what it joins. One that names something not defined is not drawn,
--- and a name that a requirement and an element share is the requirement in a relation.
---
--- Styles, classes and click actions are read and left out. Errors are returned, not thrown.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Blanks = require("mermaid_text.blanks")
local Graph = require("mermaid_text.graph")
local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

---The words a requirement diagram may start with.
---@type string[]
M.KEYWORDS = { "requirementDiagram" }

---The words that start a definition, in lower case, and what the box calls them.
---@type table<string, string>
local KINDS = {
  requirement = "requirement",
  functionalrequirement = "functionalRequirement",
  interfacerequirement = "interfaceRequirement",
  performancerequirement = "performanceRequirement",
  physicalrequirement = "physicalRequirement",
  designconstraint = "designConstraint",
  element = "element",
}

---A field of a definition: its name in the box, and, when it takes one of a few words, what each is
---in the box.
---@class mermaid_text.requirement.Field
---@field key string its keyword in lower case
---@field name string
---@field values? table<string, string>

---The fields of a requirement, in the order they are drawn in.
---@type mermaid_text.requirement.Field[]
local REQUIREMENT_FIELDS = {
  { key = "id", name = "ID" },
  { key = "text", name = "Text" },
  { key = "risk", name = "Risk", values = { low = "Low", medium = "Medium", high = "High" } },
  {
    key = "verifymethod",
    name = "Verification",
    values = { analysis = "Analysis", demonstration = "Demonstration", inspection = "Inspection", test = "Test" },
  },
}

---The fields of an element.
---@type mermaid_text.requirement.Field[]
local ELEMENT_FIELDS = { { key = "type", name = "Type" }, { key = "docref", name = "Doc Ref" } }

---The types of a relation, and the line of each: solid for `contains`, dashed for the others, as in Mermaid.
---@type table<string, mermaid_text.Line>
local RELATIONS = {
  contains = "normal",
  copies = "dotted",
  derives = "dotted",
  satisfies = "dotted",
  verifies = "dotted",
  refines = "dotted",
  traces = "dotted",
}

---Statements that only style the diagram or make it clickable, skipped to the end of the line. Mermaid has
---`click` and the links in other types only.
---@type table<string, boolean>
local IGNORED =
  { style = true, classdef = true, class = true, click = true, link = true, links = true, linkstyle = true }

---@type table<string, mermaid_text.Direction>
local DIRECTIONS = { TB = "TB", BT = "BT", LR = "LR", RL = "RL" }

-- An unquoted name or text: a letter, a digit, `_` or any non-ASCII character, then all but what ends it.
local UNQUOTED = "^[%w_\128-\255][^:,{<>%-=]*()"

---The line being read, and how far it is read.
---@class mermaid_text.requirement.Scanner
---@field text string the line, trimmed, with plain spaces for its other blanks: what the syntax is matched in
---@field raw string the same as it is written, as long as `text`: what the labels are cut out of
---@field pos integer byte index of the next character to read
---@field lnum integer the line's number in the diagram, from 1
---@field measure mermaid_text.Measure what cuts the text an error quotes
---@field lines string[] every line of the diagram

---A requirement or an element whose `}` is not read yet.
---@class mermaid_text.requirement.Box
---@field id string its id in the graph
---@field label string[]
---@field element boolean
---@field lnum integer the line of its definition
---@field values table<string, string[]> the lines of each field, by its key

---@class mermaid_text.requirement.Relation
---@field from string the name of what it leaves
---@field to string
---@field kind string

---What the parser keeps while it reads.
---@class mermaid_text.requirement.State
---@field graph mermaid_text.Graph
---@field open? mermaid_text.requirement.Box the definition being read
---@field relations mermaid_text.requirement.Relation[]

---The error for text that is no syntax this parser knows, from `pos` on.
---@param scanner mermaid_text.requirement.Scanner
---@param pos? integer default the scanner's position
---@return nil
---@return mermaid_text.Error
local function cannot_parse(scanner, pos)
  local rest = scanner.raw:sub(pos or scanner.pos)
  if rest == "" then
    rest = scanner.raw
  end
  return nil, errors.cannot_parse(rest, scanner.measure, scanner.lnum)
end

---Skip white space, and a comment, which ends with the line. An entity code (`#quot;`) is no comment.
---@param scanner mermaid_text.requirement.Scanner
local function skip_spaces(scanner)
  local text = scanner.text
  scanner.pos = text:match("^%s*()", scanner.pos)
  if text:find("^[#%%]", scanner.pos) and not text:find("^#%w+;", scanner.pos) then
    scanner.pos = #text + 1
  end
end

---Whether nothing but white space and a comment is left of the line.
---@param scanner mermaid_text.requirement.Scanner
---@return boolean
local function at_end(scanner)
  skip_spaces(scanner)
  return scanner.pos > #scanner.text
end

---Read `sign` at the scanner's position, after white space.
---@param scanner mermaid_text.requirement.Scanner
---@param sign string
---@return boolean read
local function accept(scanner, sign)
  skip_spaces(scanner)
  if scanner.text:sub(scanner.pos, scanner.pos + #sign - 1) ~= sign then
    return false
  end
  scanner.pos = scanner.pos + #sign
  return true
end

---The error for a quote at the scanner's position that nothing on the line closes. Mermaid lets the text go on
---over the lines below.
---@param scanner mermaid_text.requirement.Scanner
---@return nil
---@return mermaid_text.Error
local function not_closed(scanner)
  for index = scanner.lnum + 1, #scanner.lines do
    if scanner.lines[index]:find('"', 1, true) then
      return nil, errors.not_supported("quoted texts of several lines are", scanner.lnum)
    end
  end
  return nil, errors.at_line(errors.syntax("a quoted text is not closed"), scanner.lnum)
end

---Read a name or a text at the scanner's position: `"quoted"`, which may hold any character but `"`, or
---unquoted.
---@param scanner mermaid_text.requirement.Scanner
---@return string|nil raw without the quotes; nil on an error
---@return mermaid_text.Error|nil err
local function read_text(scanner)
  skip_spaces(scanner)
  local text, pos = scanner.text, scanner.pos
  if text:sub(pos, pos) ~= '"' then
    local stop = text:match(UNQUOTED, pos)
    if not stop then
      return cannot_parse(scanner)
    end
    scanner.pos = stop
    return (Blanks.strip(scanner.raw:sub(pos, stop - 1)))
  end
  local quote = text:find('"', pos + 1, true)
  if not quote then
    return not_closed(scanner)
  end
  local raw = scanner.raw:sub(pos + 1, quote - 1)
  if raw == "" then
    return cannot_parse(scanner)
  end
  if raw:find("^`[^`]*`$") then
    return nil, errors.not_supported("markdown strings are", scanner.lnum)
  end
  scanner.pos = quote + 1
  return raw
end

---Skip the classes after a `:::`: names between commas, which may have dashes.
---@param scanner mermaid_text.requirement.Scanner
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function skip_classes(scanner)
  repeat
    skip_spaces(scanner)
    local after = scanner.text:match("^[%w_\128-\255][^:,{<>=]*()", scanner.pos)
    if after then
      scanner.pos = after
    else
      local name, err = read_text(scanner)
      if not name then
        return nil, err
      end
    end
  until not accept(scanner, ",")
  return true
end

---Read a definition up to its `{`, from the scanner's position after the keyword.
---@param scanner mermaid_text.requirement.Scanner
---@param state mermaid_text.requirement.State
---@param kind string a value of KINDS
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function open_box(scanner, state, kind)
  local name, err = read_text(scanner)
  if not name then
    return nil, err
  end
  if accept(scanner, ":::") then
    local ok
    ok, err = skip_classes(scanner)
    if not ok then
      return nil, err
    end
  end
  if not accept(scanner, "{") or not at_end(scanner) then
    return cannot_parse(scanner)
  end
  local lines = Text.label_lines(Text.without_blank_lines(name))
  if not lines then
    -- Mermaid draws it.
    return nil, errors.at_line(errors.unsupported("a name is blank"), scanner.lnum)
  end
  local element = kind == "element"
  local label = { "«" .. kind .. "»" }
  for _, line in ipairs(lines) do
    label[#label + 1] = line
  end
  state.open = {
    id = (element and "element:" or "requirement:") .. Blanks.spaced(name),
    label = label,
    element = element,
    lnum = scanner.lnum,
    values = {},
  }
  return true
end

---Add the definition that is read to the graph, unless its name has one already.
---@param state mermaid_text.requirement.State
---@param box mermaid_text.requirement.Box
local function close_box(state, box)
  state.open = nil
  if state.graph:node(box.id) then
    return
  end
  ---@type string[][]
  local rows = {}
  for _, field in ipairs(box.element and ELEMENT_FIELDS or REQUIREMENT_FIELDS) do
    for index, line in ipairs(box.values[field.key] or {}) do
      rows[#rows + 1] = { index == 1 and field.name .. ": " .. line or line }
    end
  end
  state.graph:add_node(box.id, box.label, nil, { { rows = rows } })
end

---Read a line of the definition that is open, or its `}`.
---@param scanner mermaid_text.requirement.Scanner
---@param state mermaid_text.requirement.State
---@param box mermaid_text.requirement.Box
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_body(scanner, state, box)
  if accept(scanner, "}") then
    close_box(state, box)
    return true
  end
  local start = scanner.pos
  local word, after = scanner.text:match("^(%a+)%s*:()", start)
  local key = word and word:lower()
  for _, field in ipairs(box.element and ELEMENT_FIELDS or REQUIREMENT_FIELDS) do
    if field.key == key then
      scanner.pos = after
      ---@type string[]|nil
      local lines
      if field.values then
        local value, stop = scanner.text:match("^%s*(%a+)()", after)
        local shown = value and field.values[value:lower()]
        if not shown then
          return cannot_parse(scanner, start)
        end
        scanner.pos = stop
        lines = { shown }
      else
        if at_end(scanner) then
          return cannot_parse(scanner, start)
        end
        local raw, err = read_text(scanner)
        if not raw then
          return nil, err
        end
        lines = Text.label_lines(Text.without_blank_lines(raw)) or { "" }
      end
      if not at_end(scanner) then
        return cannot_parse(scanner)
      end
      box.values[field.key] = box.values[field.key] or lines
      return true
    end
  end
  return cannot_parse(scanner)
end

---Read a statement that starts with a name: a relation, or the classes of a box (`a:::name`).
---@param scanner mermaid_text.requirement.Scanner
---@param state mermaid_text.requirement.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_relation(scanner, state)
  local start = scanner.pos
  local left, err = read_text(scanner)
  if not left then
    return nil, err
  end
  if accept(scanner, ":::") then
    return skip_classes(scanner)
  end
  local reversed = accept(scanner, "<-")
  if not reversed and not accept(scanner, "-") then
    return cannot_parse(scanner, start)
  end
  skip_spaces(scanner)
  local word, after = scanner.text:match("^(%a+)()", scanner.pos)
  local kind = word and word:lower()
  if not RELATIONS[kind or ""] then
    return cannot_parse(scanner)
  end
  scanner.pos = after
  if not accept(scanner, reversed and "-" or "->") then
    return cannot_parse(scanner)
  end
  local right
  right, err = read_text(scanner)
  if not right then
    return nil, err
  end
  state.relations[#state.relations + 1] =
    { from = reversed and right or left, to = reversed and left or right, kind = kind }
  return true
end

---Whether `statement`, which starts with a word of IGNORED, is a relation of a name that starts with it:
---`link budget - traces -> a`, `link budget <- traces - a`, also with a type that does not exist.
---@param statement string
---@return boolean
local function is_relation(statement)
  local name = '^[^":,{<>=%-]*'
  return statement:find(name .. "%-%s*%a+%s*%->") ~= nil or statement:find(name .. "<%-%s*%a+%s*%-") ~= nil
end

---Read one statement outside a definition.
---@param scanner mermaid_text.requirement.Scanner
---@param state mermaid_text.requirement.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_statement(scanner, state)
  local text = scanner.text
  local word, after = text:match("^([%w_]+)()", scanner.pos)
  word = word and word:lower() or ""
  if IGNORED[word] and (after > #text or text:find("^%s", after)) and not is_relation(text:sub(scanner.pos)) then
    scanner.pos = #text + 1
    return true
  end
  if KINDS[word] then
    scanner.pos = after
    return open_box(scanner, state, KINDS[word])
  end
  if word == "direction" and scanner.pos == 1 then
    local name, stop = text:match("^%s+([%w_]+)()", after)
    local direction = name and DIRECTIONS[name:upper()]
    if direction then
      scanner.pos = stop
      if not at_end(scanner) then
        return cannot_parse(scanner)
      end
      state.graph.direction = direction
      return true
    end
  end
  return read_relation(scanner, state)
end

---Read the statements of a line. Nothing needs to part two of them: `"a" - traces -> "b" "c" - traces -> "d"`
---is two relations.
---@param scanner mermaid_text.requirement.Scanner
---@param state mermaid_text.requirement.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_line(scanner, state)
  while not at_end(scanner) do
    local ok, err
    if state.open then
      ok, err = read_body(scanner, state, state.open)
    else
      ok, err = read_statement(scanner, state)
    end
    if not ok then
      return nil, err
    end
  end
  return true
end

---Add the relations to the graph, now that every name is known.
---@param state mermaid_text.requirement.State
local function add_relations(state)
  local graph = state.graph
  ---@param name string
  ---@return string|nil id
  local function id_of(name)
    for _, prefix in ipairs({ "requirement:", "element:" }) do
      if graph:node(prefix .. name) then
        return prefix .. name
      end
    end
  end
  for _, relation in ipairs(state.relations) do
    local from, to = id_of(Blanks.spaced(relation.from)), id_of(Blanks.spaced(relation.to))
    if from and to then
      graph:add_edge(from, to, { line = RELATIONS[relation.kind], head = "arrow", label = { relation.kind } })
    end
  end
end

---Parse a requirement diagram.
---@param lines string[] the lines of the diagram, as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@return mermaid_text.Graph|nil graph
---@return mermaid_text.Error|nil err a short reason, with the line it is about when there is one
function M.parse(lines, measure)
  ---@type mermaid_text.requirement.State|nil
  local state
  for lnum, line in ipairs(lines) do
    local raw = Blanks.strip(line)
    ---@type mermaid_text.requirement.Scanner
    local scanner = { text = Blanks.mask(raw), raw = raw, pos = 1, lnum = lnum, measure = measure, lines = lines }
    if state then
      local ok, err = read_line(scanner, state)
      if not ok then
        return nil, err
      end
    elseif scanner.text ~= "" then
      local word, after = scanner.text:match("^([^%s;]+)()")
      if not Source.is_keyword(word, M.KEYWORDS) then
        return nil, errors.unknown_type(word, measure)
      end
      scanner.pos = after
      if not at_end(scanner) then
        return cannot_parse(scanner)
      end
      state = { graph = Graph.new(), relations = {} }
    end
  end
  if not state then
    return nil, errors.syntax("the diagram is empty")
  end
  if state.open then
    local what = state.open.element and "an element" or "a requirement"
    return nil, errors.at_line(errors.syntax(what .. " is not closed"), state.open.lnum)
  end
  if #state.graph.nodes == 0 then
    return nil, errors.syntax("the diagram has no requirements or elements")
  end
  add_relations(state)
  return state.graph
end

return M
