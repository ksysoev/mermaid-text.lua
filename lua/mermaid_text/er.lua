---@brief The parser of Mermaid entity relationship diagrams: the lines of an `erDiagram` in, a
--- mermaid_text.Graph out. An entity is a node, with its attributes as the rows of a compartment: a column each
--- for the types, the names, the keys and the comments. A relationship is an edge with a crow's foot at each
--- end, solid when it is identifying and dotted when it is not.
---
--- The syntax is the one of Mermaid 13, whose lexer takes the first rule that matches, not the longest. So
--- a keyword or a cardinality in words (`one`, `many`, `to`, `class`, …) is no name, unless it is quoted, and
--- `to-do` starts with the word `to`. Keywords are read in any case. Nothing needs to part two statements: `A B` is
--- two entities, and an unquoted label is one word.
---
--- As in Mermaid, the first alias of an entity is kept, and the attributes of all its blocks are drawn.
---
--- A group, `subgraph name [title]` … `end`, is a subgraph. What is in it is up to lua/mermaid_text/subgraphs.lua, as in
--- a flowchart. A name that is a group is no entity, wherever it is used.
---
--- Styles, classes and click actions are read and left out. Errors are returned, not thrown.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Graph = require("mermaid_text.graph")
local Source = require("mermaid_text.source")
local Subgraphs = require("mermaid_text.subgraphs")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local M = {}

---The words an ER diagram may start with.
---@type string[]
M.KEYWORDS = { "erDiagram" }

---What a token of a statement is: a name, a quoted text that is no name, a cardinality, a line, a keyword,
---a sign (`{`, `[`, `]`, `:`, `:::`, `,`), any other character, or the end of the line.
---@alias mermaid_text.er.TokenKind "name"|"quoted"|"cardinality"|"line"|"parent"|"keyword"|"sign"|"other"|"end"

---@class mermaid_text.er.Token
---@field kind mermaid_text.er.TokenKind
---@field first integer where it starts in its line
---@field after integer the position after it
---@field text string a name or a quoted text without the quotes; a keyword in lower case; a sign as it is written
---@field in_quotes? boolean of a name
---@field head? mermaid_text.Head of a cardinality
---@field line? mermaid_text.Line of a line

---A rule of the lexer for a fixed text. One that ends in a letter or a digit must end a word.
---@class mermaid_text.er.Rule
---@field text string in lower case
---@field kind mermaid_text.er.TokenKind
---@field head? mermaid_text.Head
---@field line? mermaid_text.Line

---The rules, the first that matches wins: the order is the one of Mermaid's lexer.
---@type mermaid_text.er.Rule[]
local RULES = {
  { text = "erdiagram", kind = "keyword" },
  { text = "{", kind = "sign" },
  { text = ",", kind = "sign" },
  { text = ":::", kind = "sign" },
  { text = ":", kind = "sign" },
  { text = "[", kind = "sign" },
  { text = "]", kind = "sign" },
  { text = "style", kind = "keyword" },
  { text = "classdef", kind = "keyword" },
  { text = "class", kind = "keyword" },
  { text = "subgraph", kind = "keyword" },
  { text = "end", kind = "keyword" },
  { text = "one or zero", kind = "cardinality", head = "zero_or_one" },
  { text = "one or more", kind = "cardinality", head = "one_or_more" },
  { text = "one or many", kind = "cardinality", head = "one_or_more" },
  { text = "1+", kind = "cardinality", head = "one_or_more" },
  { text = "|o", kind = "cardinality", head = "zero_or_one" },
  { text = "zero or one", kind = "cardinality", head = "zero_or_one" },
  { text = "zero or more", kind = "cardinality", head = "zero_or_more" },
  { text = "zero or many", kind = "cardinality", head = "zero_or_more" },
  { text = "0+", kind = "cardinality", head = "zero_or_more" },
  { text = "}o", kind = "cardinality", head = "zero_or_more" },
  { text = "many(0)", kind = "cardinality", head = "zero_or_more" },
  { text = "many(1)", kind = "cardinality", head = "one_or_more" },
  { text = "many", kind = "cardinality", head = "zero_or_more" },
  { text = "}|", kind = "cardinality", head = "one_or_more" },
  { text = "one", kind = "cardinality", head = "one" },
  { text = "only one", kind = "cardinality", head = "one" },
  { text = "||", kind = "cardinality", head = "one" },
  { text = "o|", kind = "cardinality", head = "zero_or_one" },
  { text = "o{", kind = "cardinality", head = "zero_or_more" },
  { text = "|{", kind = "cardinality", head = "one_or_more" },
  { text = "..", kind = "line", line = "dotted" },
  { text = "--", kind = "line", line = "normal" },
  { text = "to", kind = "line", line = "normal" },
  { text = "optionally to", kind = "line", line = "dotted" },
  { text = ".-", kind = "line", line = "dotted" },
  { text = "-.", kind = "line", line = "dotted" },
}

---The rules by the first character of their text.
---@type table<string, mermaid_text.er.Rule[]>
local RULES_BY_CHAR = {}
for _, rule in ipairs(RULES) do
  local char = rule.text:sub(1, 1)
  RULES_BY_CHAR[char] = RULES_BY_CHAR[char] or {}
  table.insert(RULES_BY_CHAR[char], rule)
end

-- An unquoted name: letters, digits, `_`, `-`, `*`, `.` and any non-ASCII character. Entity codes
-- (`#35;`) may be in it.
local NAME = "^[%w_%-%*%.\128-\255]+()"

---Words that start a statement which makes something clickable or styles a link. Mermaid has them in other
---types only, so they are also names here: `link ||--o{ click : has`.
---@type table<string, boolean>
local ACTIONS = { click = true, link = true, links = true, linkStyle = true }

---@type table<string, mermaid_text.Direction>
local DIRECTIONS = { tb = "TB", bt = "BT", lr = "LR", rl = "RL" }

---The line being read, and how far it is read.
---@class mermaid_text.er.Scanner
---@field text string the line, its no-break spaces made spaces
---@field pos integer byte index of the next character to read
---@field lnum integer the line's number in the diagram, from 1
---@field measure mermaid_text.Measure what cuts the text an error quotes
---@field lines string[] every line of the diagram

---An entity as it is read.
---@class mermaid_text.er.Entity
---@field name string
---@field alias? string[] the lines of its alias
---@field attributes string[][][] the lines of the four cells of each attribute: type, name, keys, comment
---@field described? integer the line of its first alias or attributes: a group has none

---What the parser keeps while it reads.
---@class mermaid_text.er.State
---@field graph mermaid_text.Graph
---@field subgraphs mermaid_text.Subgraphs
---@field entities table<string, mermaid_text.er.Entity> by name, also the groups that a statement names
---@field groups { name: string, lnum: integer }[]
---@field directions { direction: mermaid_text.Direction, lnum: integer }[] those in groups
---@field measure mermaid_text.Measure
---@field max_edges? integer
---@field max_subgraphs? integer
---@field open? mermaid_text.er.Entity the entity whose attributes are being read
---@field open_lnum integer the line of the `{` of `open`

---The error for text that is no syntax this parser knows, from `pos` on.
---@param scanner mermaid_text.er.Scanner
---@param pos integer
---@return nil
---@return mermaid_text.Error
local function cannot_parse(scanner, pos)
  local rest = util.trim(scanner.text:sub(pos))
  if rest == "" then
    rest = util.trim(scanner.text)
  end
  return nil, errors.cannot_parse(rest, scanner.measure, scanner.lnum)
end

---The error for a quote that nothing on its line closes. Mermaid lets a label and a comment go on over the
---lines below.
---@param scanner mermaid_text.er.Scanner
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

---The lines of a name, an alias, a label or a comment; none for a blank one.
---@param scanner mermaid_text.er.Scanner
---@param raw string without its quotes
---@param in_quotes boolean|nil
---@return string[]|nil lines nil on an error
---@return mermaid_text.Error|nil err
local function text_lines(scanner, raw, in_quotes)
  if in_quotes and raw:find("^`[^`]*`$") then
    return nil, errors.not_supported("markdown strings are", scanner.lnum)
  end
  return Text.label_lines(raw) or {}
end

---The lines of a name or an alias, which must have a text.
---@param scanner mermaid_text.er.Scanner
---@param token mermaid_text.er.Token
---@return string[]|nil lines
---@return mermaid_text.Error|nil err
local function name_lines(scanner, token)
  local lines, err = text_lines(scanner, token.text, token.in_quotes)
  if lines and #lines == 0 then
    -- Mermaid draws it.
    return nil, errors.at_line(errors.unsupported("a name is blank"), scanner.lnum)
  end
  return lines, err
end

---The position after the unquoted name at `pos`, or nil when there is none.
---@param text string
---@param pos integer
---@return integer|nil
local function after_name(text, pos)
  local after
  local next_pos = text:match(NAME, pos) or text:match("^#%w+;()", pos)
  while next_pos do
    after = next_pos
    next_pos = text:match(NAME, after) or text:match("^#%w+;()", after)
  end
  return after
end

---The position after the number at `pos` that is a name, or nil when there is none. A `1` before a word or a
---line is a cardinality.
---@param text string
---@param pos integer
---@return integer|nil after
---@return boolean|nil is_cardinality
local function after_number(text, pos)
  local decimal = text:match("^%d+%.%d+()", pos)
  if decimal then
    return decimal
  end
  if text:find("^1%s+[%w_\"']", pos) or text:find("^1[%-%.][%-%.]", pos) then
    return pos + 1, true
  end
  return text:match("^%d+()", pos)
end

---The first rule of RULES that matches at `pos`.
---@param text string
---@param pos integer
---@return mermaid_text.er.Rule|nil
local function rule_at(text, pos)
  for _, rule in ipairs(RULES_BY_CHAR[text:sub(pos, pos):lower()] or {}) do
    local after = pos + #rule.text
    if text:sub(pos, after - 1):lower() == rule.text then
      if not rule.text:find("%w$") or not text:find("^[%w_]", after) then
        return rule
      end
    end
  end
end

---The token at the scanner's position, after white space, which stays unread. The scanner's position is
---moved to its start.
---@param scanner mermaid_text.er.Scanner
---@return mermaid_text.er.Token|nil token nil on an error
---@return mermaid_text.Error|nil err
local function peek(scanner)
  local text = scanner.text
  local pos = text:match("^%s*()", scanner.pos)
  scanner.pos = pos
  local char = text:sub(pos, pos)
  if char == "" then
    return { kind = "end", first = pos, after = pos, text = "" }
  end
  if char == '"' then
    local quote = text:find('"', pos + 1, true)
    if not quote then
      return not_closed(scanner)
    end
    local raw = text:sub(pos + 1, quote - 1)
    -- Mermaid allows no `%` and no `\` in a name, but in a label.
    local kind = (raw == "" or raw:find("[%%\\]")) and "quoted" or "name"
    return { kind = kind, first = pos, after = quote + 1, text = raw, in_quotes = true }
  end
  local rule = rule_at(text, pos)
  if rule then
    local after = pos + #rule.text
    return { kind = rule.kind, first = pos, after = after, text = rule.text, head = rule.head, line = rule.line }
  end
  if text:find("^[uU][%.%-|]", pos) then
    return { kind = "parent", first = pos, after = pos + 1, text = "u" }
  end
  local after, is_cardinality = after_number(text, pos)
  if is_cardinality then
    return { kind = "cardinality", first = pos, after = pos + 1, text = "1", head = "one" }
  end
  after = after or after_name(text, pos)
  if after then
    return { kind = "name", first = pos, after = after, text = text:sub(pos, after - 1) }
  end
  return { kind = "other", first = pos, after = pos + 1, text = char }
end

---Read the token at the scanner's position when it is of the kind `kind`.
---@param scanner mermaid_text.er.Scanner
---@param kind mermaid_text.er.TokenKind
---@return mermaid_text.er.Token|nil token nil on an error
---@return mermaid_text.Error|nil err
local function expect(scanner, kind)
  local token, err = peek(scanner)
  if not token then
    return nil, err
  end
  if token.kind ~= kind then
    return cannot_parse(scanner, token.first)
  end
  scanner.pos = token.after
  return token
end

---Read `sign` at the scanner's position, after white space.
---@param scanner mermaid_text.er.Scanner
---@param sign string a sign of RULES
---@return boolean read
local function accept(scanner, sign)
  local token = peek(scanner)
  if not token or token.kind ~= "sign" or token.text ~= sign then
    return false
  end
  scanner.pos = token.after
  return true
end

---Skip the classes after a name, if there are any: `:::one,two`.
---@param scanner mermaid_text.er.Scanner
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function skip_classes(scanner)
  if not accept(scanner, ":::") then
    return true
  end
  repeat
    local name, err = expect(scanner, "name")
    if not name then
      return nil, err
    end
  until not accept(scanner, ",")
  return true
end

---The entity `token` names, added when it is new. It is no node when it is the name of a group.
---@param scanner mermaid_text.er.Scanner
---@param state mermaid_text.er.State
---@param token mermaid_text.er.Token
---@return mermaid_text.er.Entity|nil entity nil on an error
---@return mermaid_text.Error|nil err
local function entity_of(scanner, state, token)
  state.subgraphs:mention(token.text)
  local entity = state.entities[token.text]
  if entity then
    return entity
  end
  local lines, err = name_lines(scanner, token)
  if not lines then
    return nil, err
  end
  entity = { name = token.text, attributes = {} }
  state.entities[token.text] = entity
  if not state.graph:subgraph(token.text) then
    state.graph:add_node(token.text, lines)
  end
  return entity
end

---Read a cardinality: `||`, `one or more`, ….
---@param scanner mermaid_text.er.Scanner
---@return mermaid_text.Head|nil head nil on an error
---@return mermaid_text.Error|nil err
local function read_cardinality(scanner)
  local token, err = peek(scanner)
  if token and token.kind == "parent" then
    return nil, errors.not_supported("parent ends (`u`) are", scanner.lnum)
  end
  if token then
    token, err = expect(scanner, "cardinality")
  end
  if not token then
    return nil, err
  end
  return token.head
end

---Read the label of a relationship: a quoted text or one word.
---@param scanner mermaid_text.er.Scanner
---@return string[]|nil lines none for a blank label; nil on an error
---@return mermaid_text.Error|nil err
local function read_label(scanner)
  local token, err = peek(scanner)
  if not token then
    return nil, err
  end
  local is_number = not token.in_quotes and token.text:find("^%d")
  if token.kind ~= "quoted" and (token.kind ~= "name" or is_number) then
    return cannot_parse(scanner, token.first)
  end
  scanner.pos = token.after
  return text_lines(scanner, token.text, token.in_quotes)
end

---Read a relationship from the cardinality after its first entity on.
---@param scanner mermaid_text.er.Scanner
---@param state mermaid_text.er.State
---@param from mermaid_text.er.Token the first entity's name
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_relationship(scanner, state, from)
  local tail, err = read_cardinality(scanner)
  if not tail then
    return nil, err
  end
  local line, head, to, ok, label
  line, err = expect(scanner, "line")
  if not line then
    return nil, err
  end
  head, err = read_cardinality(scanner)
  if not head then
    return nil, err
  end
  to, err = expect(scanner, "name")
  if not to then
    return nil, err
  end
  ok, err = skip_classes(scanner)
  if not ok then
    return nil, err
  end
  if not accept(scanner, ":") then
    return cannot_parse(scanner, scanner.pos)
  end
  label, err = read_label(scanner)
  if not label then
    return nil, err
  end
  for _, token in ipairs({ from, to }) do
    ok, err = entity_of(scanner, state, token)
    if not ok then
      return nil, err
    end
  end
  state.graph:add_edge(from.text, to.text, {
    line = line.line,
    head = head,
    tail = tail,
    label = #label > 0 and label or nil,
    lnum = scanner.lnum,
  })
  -- Stop at once: each edge is compared with the others between its two ends.
  if state.max_edges and #state.graph.edges > state.max_edges then
    return nil, errors.too_large(("too large to draw (more than %d edges)"):format(state.max_edges))
  end
  return true
end

---Read a statement that starts with a name: an entity, with or without an alias and attributes, or a
---relationship.
---@param scanner mermaid_text.er.Scanner
---@param state mermaid_text.er.State
---@param name mermaid_text.er.Token the name, which is read
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_entity(scanner, state, name)
  local alias, ok, err
  if accept(scanner, "[") then
    alias, err = expect(scanner, "name")
    if not alias then
      return nil, err
    end
    if not accept(scanner, "]") then
      return cannot_parse(scanner, scanner.pos)
    end
  end
  ok, err = skip_classes(scanner)
  if not ok then
    return nil, err
  end
  local token
  token, err = peek(scanner)
  if not token then
    return nil, err
  end
  if not alias and (token.kind == "cardinality" or token.kind == "parent") then
    return read_relationship(scanner, state, name)
  end
  local entity
  entity, err = entity_of(scanner, state, name)
  if not entity then
    return nil, err
  end
  if alias then
    local lines
    lines, err = name_lines(scanner, alias)
    if not lines then
      return nil, err
    end
    entity.alias = entity.alias or lines
    entity.described = entity.described or scanner.lnum
  end
  if accept(scanner, "{") then
    entity.described = entity.described or scanner.lnum
    state.open = entity
    state.open_lnum = scanner.lnum
  end
  return true
end

---Read the type or the name of an attribute at the scanner's position: `` `quoted` `` or a word.
---@param scanner mermaid_text.er.Scanner
---@return string|nil word nil when there is none
local function read_word(scanner)
  local text = scanner.text
  local pos = text:match("^%s*()", scanner.pos)
  scanner.pos = pos
  if text:find("^[pPfFuU][kK]", pos) and not text:find("^[%w_]", pos + 2) then
    return nil
  end
  local quoted, after_quote = text:match("^`([^`]+)`()", pos)
  if quoted then
    scanner.pos = after_quote
    return quoted
  end
  -- A type with a parameter may have spaces between its first `~` and its last one: `map~string, int~`.
  local after = text:match("^[^%s~]*~.*~%S*()", pos)
    or text:match("^[%*%a_\128-\255][%w%-_%[%]%(%)%.,%*\128-\255]*()", pos)
  if not after then
    return nil
  end
  scanner.pos = after
  return text:sub(pos, after - 1)
end

---The error for an attribute that goes on on a line below, which Mermaid reads.
---@param scanner mermaid_text.er.Scanner
---@return nil
---@return mermaid_text.Error
local function over_lines(scanner)
  return nil, errors.not_supported("attributes of several lines are", scanner.lnum)
end

---Read the keys of an attribute at the scanner's position: `PK`, `PK, FK`, or none.
---@param scanner mermaid_text.er.Scanner
---@return string[]|nil keys nil on an error
---@return mermaid_text.Error|nil err
local function read_keys(scanner)
  ---@type string[]
  local keys = {}
  repeat
    local key, after = scanner.text:match("^%s*([pPfFuU][kK])()", scanner.pos)
    if not key or scanner.text:find("^[%w_]", after) then
      if #keys == 0 then
        return keys
      elseif scanner.pos > #scanner.text then
        return over_lines(scanner)
      end
      return cannot_parse(scanner, scanner.pos)
    end
    keys[#keys + 1] = key
    scanner.pos = after
    local comma = scanner.text:match("^%s*,()", after)
    scanner.pos = comma or after
  until not comma
  return keys
end

---Read an attribute, `type name PK, FK "comment"`, or the `}` that ends them. Nothing needs to part two
---attributes.
---@param scanner mermaid_text.er.Scanner
---@param state mermaid_text.er.State
---@param entity mermaid_text.er.Entity
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_attribute(scanner, state, entity)
  local text = scanner.text
  local first = scanner.pos
  if text:sub(first, first) == "}" then
    scanner.pos = first + 1
    state.open = nil
    return true
  end
  local kind = read_word(scanner)
  if not kind then
    if first == 1 and #entity.attributes > 0 and text:find('^[pPfFuU"]') then
      -- The keys or the comment of the attribute above.
      return over_lines(scanner)
    end
    return cannot_parse(scanner, first)
  end
  local mark = text:match("^%s*%?()", scanner.pos)
  if mark then
    kind = kind .. "?"
    scanner.pos = mark
  end
  local name = read_word(scanner)
  if not name then
    if scanner.pos > #text then
      return over_lines(scanner)
    end
    return cannot_parse(scanner, scanner.pos)
  end
  local keys, err = read_keys(scanner)
  if not keys then
    return nil, err
  end
  ---@type string[]|nil
  local comment = {}
  local quote = text:match('^%s*()"', scanner.pos)
  if quote then
    local close = text:find('"', quote + 1, true)
    if not close then
      return not_closed(scanner)
    end
    comment, err = text_lines(scanner, text:sub(quote + 1, close - 1), true)
    if not comment then
      return nil, err
    end
    scanner.pos = close + 1
  end
  -- Split into lines before its tildes are read: `list~BR~` has no line break.
  local kinds = Text.label_lines(kind) or {}
  for index, line in ipairs(kinds) do
    kinds[index] = Text.generics(line)
  end
  entity.attributes[#entity.attributes + 1] = {
    kinds,
    Text.label_lines(name) or {},
    { table.concat(keys, ", ") },
    comment,
  }
  return true
end

---Whether the statement at the scanner's position, after its keyword, only styles the diagram. `CLASS ||--o{ STUDENT`
---does not: Mermaid cannot parse it, and leaving it out would hide a relationship.
---@param scanner mermaid_text.er.Scanner
---@param keyword string
---@return boolean
local function is_styling(scanner, keyword)
  local rest = scanner.text:sub(scanner.pos)
  if keyword == "class" then
    -- Two lists of names: `class A, B one,two`.
    return rest:gsub("%s*,%s*", ","):find("^%s+[^%s:|{}%[%]]+%s+[^%s:|{}%[%]]+%s*$") ~= nil
  end
  return rest:find('^%s+[%w_%-%*"\128-\255]') ~= nil
end

---Whether the statement that starts with `name` makes something clickable or styles a link: `click A "url"`. Two entities
---on a line are none when the second one has a relationship, attributes, an alias or a class: `link B ||--o{ C : has`. Nor are they before the
---start or the end of a group.
---@param scanner mermaid_text.er.Scanner its position is after `name`, and stays there
---@param name mermaid_text.er.Token
---@return boolean
local function is_action(scanner, name)
  if not ACTIONS[name.text] or name.in_quotes then
    return false
  end
  local target = peek(scanner)
  if not target or target.kind ~= "name" then
    return false
  end
  scanner.pos = target.after
  local following = peek(scanner)
  scanner.pos = name.after
  if not following then
    return true
  end
  local sign = following.kind == "sign" and following.text
  local of_entity = sign == "{" or sign == "[" or sign == ":::"
  if following.kind == "keyword" and (following.text == "end" or following.text == "subgraph") then
    return false
  end
  return not of_entity and following.kind ~= "cardinality" and following.kind ~= "parent"
end

---Read the title of a group after its `[`: names, which a space parts, up to the `]`.
---@param scanner mermaid_text.er.Scanner
---@return string[]|nil lines nil on an error
---@return mermaid_text.Error|nil err
local function read_title(scanner)
  ---@type string[]
  local words = {}
  local in_quotes
  repeat
    local word, err = expect(scanner, "name")
    if not word then
      return nil, err
    end
    words[#words + 1] = word.text
    -- As in Mermaid, a title of several names is no markdown string.
    in_quotes = #words == 1 and word.in_quotes
  until accept(scanner, "]")
  local lines, err = text_lines(scanner, table.concat(words, " "), in_quotes)
  if lines and #lines == 0 then
    -- Mermaid draws it.
    return nil, errors.at_line(errors.unsupported("a subgraph has an empty title"), scanner.lnum)
  end
  return lines, err
end

---Read a group from its name on: `name` or `name [title]`, to the end of the line.
---@param scanner mermaid_text.er.Scanner
---@param state mermaid_text.er.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function open_group(scanner, state)
  if scanner.pos > #scanner.text then
    return nil, errors.at_line(errors.syntax("a subgraph has no name"), scanner.lnum)
  end
  local name, title, line_end, err
  name, err = expect(scanner, "name")
  if not name then
    return nil, err
  end
  title, err = name_lines(scanner, name)
  if title and accept(scanner, "[") then
    title, err = read_title(scanner)
  end
  if not title then
    return nil, err
  end
  line_end, err = expect(scanner, "end")
  if not line_end then
    return nil, err
  end
  -- Mermaid trims the name of a group, but not the one of an entity: `" s "` elsewhere is an entity, not the group `s`.
  local id = util.trim(name.text)
  state.groups[#state.groups + 1] = { name = id, lnum = scanner.lnum }
  -- Stop at once: the time to nest groups that others name grows faster than their number.
  if state.max_subgraphs and #state.groups > state.max_subgraphs then
    return nil, errors.too_large(("too large to draw (more than %d subgraphs)"):format(state.max_subgraphs))
  end
  return state.subgraphs:start(id, title, scanner.lnum)
end

---Read one statement outside the attributes of an entity.
---@param scanner mermaid_text.er.Scanner
---@param state mermaid_text.er.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_statement(scanner, state)
  local direction = scanner.text:match("^[dD][iI][rR][eE][cC][tT][iI][oO][nN]%s+(%a%a)", scanner.pos)
  if direction and DIRECTIONS[direction:lower()] then
    -- Mermaid reads no further on the line.
    if state.subgraphs:is_open() then
      table.insert(state.directions, { direction = DIRECTIONS[direction:lower()], lnum = scanner.lnum })
    else
      state.graph.direction = DIRECTIONS[direction:lower()]
    end
    scanner.pos = #scanner.text + 1
    return true
  end
  local token, err = peek(scanner)
  if not token then
    return nil, err
  end
  scanner.pos = token.after
  if token.kind == "keyword" then
    if token.text == "subgraph" then
      return open_group(scanner, state)
    elseif token.text == "end" then
      return state.subgraphs:finish(scanner.lnum)
    elseif token.text ~= "erdiagram" and is_styling(scanner, token.text) then
      scanner.pos = #scanner.text + 1
      return true
    end
  end
  if token.kind ~= "name" then
    return cannot_parse(scanner, token.first)
  end
  if is_action(scanner, token) then
    scanner.pos = #scanner.text + 1
    return true
  end
  return read_entity(scanner, state, token)
end

---Read the statements, or the attributes, from the scanner's position to the end of its line.
---@param scanner mermaid_text.er.Scanner
---@param state mermaid_text.er.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_line(scanner, state)
  while true do
    scanner.pos = scanner.text:match("^%s*()", scanner.pos)
    if scanner.pos > #scanner.text then
      return true
    end
    local ok, err
    if state.open then
      ok, err = read_attribute(scanner, state, state.open)
    else
      ok, err = read_statement(scanner, state)
    end
    if not ok then
      return nil, err
    end
  end
end

---The rows of the attributes of `entity`, without the columns that are empty in all of them. An attribute
---with a text of several lines takes as many rows.
---@param entity mermaid_text.er.Entity
---@return string[][]
local function attribute_rows(entity)
  ---@type integer[]
  local used = {}
  for column = 1, 4 do
    for _, cells in ipairs(entity.attributes) do
      if (cells[column][1] or "") ~= "" or #cells[column] > 1 then
        used[#used + 1] = column
        break
      end
    end
  end
  ---@type string[][]
  local rows = {}
  for _, cells in ipairs(entity.attributes) do
    local height = 1
    for _, column in ipairs(used) do
      height = math.max(height, #cells[column])
    end
    for index = 1, height do
      ---@type string[]
      local row = {}
      for _, column in ipairs(used) do
        row[#row + 1] = cells[column][index] or ""
      end
      rows[#rows + 1] = row
    end
  end
  return rows
end

---Give the nodes their aliases and attributes, now that every statement is read.
---@param state mermaid_text.er.State
local function finish_entities(state)
  for _, node in ipairs(state.graph.nodes) do
    local entity = state.entities[node.id]
    local rows = attribute_rows(entity)
    state.graph:add_node(node.id, entity.alias, nil, #rows > 0 and { { rows = rows } } or nil)
  end
end

---Give the groups what is in them, now that every statement is read, and check that they can be drawn.
---@param state mermaid_text.er.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function finish_groups(state)
  local ok, err = state.subgraphs:assign_members()
  if not ok then
    return nil, err
  end
  for _, inner in ipairs(state.directions) do
    if inner.direction ~= state.graph.direction then
      return nil, errors.not_supported("a direction of its own in a subgraph is", inner.lnum)
    end
  end
  for _, group in ipairs(state.groups) do
    local entity = state.entities[group.name]
    local described = entity and entity.described
    if described then
      -- Mermaid leaves out the alias and the attributes.
      local what = ('"%s" names an entity and a subgraph'):format(Text.clip(group.name, state.measure))
      return nil, errors.at_line(errors.unsupported(what), math.max(described, group.lnum))
    end
  end
  return state.subgraphs:check(function(edge)
    return edge.lnum
  end)
end

---Parse an ER diagram.
---@param lines string[] the lines of the diagram, as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@param max_edges? integer the most relationships to read: the parse stops at one more, with the reason
---"too large to draw (more than … edges)"; nil for no limit
---@param max_subgraphs? integer the same for the groups
---@return mermaid_text.Graph|nil graph
---@return mermaid_text.Error|nil err a short reason, with the line it is about when there is one
function M.parse(lines, measure, max_edges, max_subgraphs)
  ---@type mermaid_text.er.State|nil
  local state
  for lnum, line in ipairs(lines) do
    -- A no-break space is white space to an editor, and to Mermaid at the start of a line.
    local text = util.trim((line:gsub(Text.NBSP, " ")))
    ---@type mermaid_text.er.Scanner
    local scanner = { text = text, pos = 1, lnum = lnum, measure = measure, lines = lines }
    if not state and text ~= "" then
      local word, after = text:match("^([^%s;]+)()")
      if not word or not Source.is_keyword(word, M.KEYWORDS) then
        return nil, errors.unknown_type(word or text, measure)
      end
      scanner.pos = after
      local graph = Graph.new()
      state = {
        graph = graph,
        subgraphs = Subgraphs.new(graph),
        entities = {},
        groups = {},
        directions = {},
        open_lnum = 0,
        measure = measure,
        max_edges = max_edges,
        max_subgraphs = max_subgraphs,
      }
    end
    if state then
      local ok, err = read_line(scanner, state)
      if not ok then
        return nil, err
      end
    end
  end
  if not state then
    return nil, errors.syntax("the diagram is empty")
  end
  if state.open then
    return nil, errors.at_line(errors.syntax("the attributes of an entity are not closed"), state.open_lnum)
  end
  local ok, err = finish_groups(state)
  if not ok then
    return nil, err
  end
  if #state.graph.nodes == 0 then
    return nil, errors.syntax("the diagram has no entities")
  end
  finish_entities(state)
  return state.graph
end

return M
