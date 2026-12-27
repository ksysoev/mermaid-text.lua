---@brief The parser of Mermaid use case diagrams: the lines of a `usecase` in, a mermaid_text.Graph out. An actor and
--- a use case are nodes of different shapes, a system boundary is a subgraph, and a relation is an edge, whose head
--- and line tell its kind. The syntax is the one of Mermaid 13: a statement a line, but for a `systemBoundary` and
--- metadata (`@{ … }`), and names of ASCII letters, digits and `_`, or in quotes.
---
--- As in Mermaid, a name may come in a relation before the statement that declares it, one that nothing declares is
--- a use case, and two declarations of a name must agree. The direction is left to right unless a `direction` says
--- otherwise.
---
--- `%%` starts a comment where a statement ends, and in metadata and a note without quotes after white space. In any
--- other label, in quotes and in a stereotype it is text. Those on a line of their own are not seen here: see
--- lua/mermaid_text/source.lua.
---
--- Styles, classes, metadata and the ids of relations are read and left out. Errors are returned, not thrown.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Graph = require("mermaid_text.graph")
local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

---The words a use case diagram may start with.
---@type string[]
M.KEYWORDS = { "usecase" }

---The words that are no names, but in quotes.
---@type table<string, boolean>
local RESERVED = {
  ["actor"] = true,
  ["systemBoundary"] = true,
  ["end"] = true,
  ["direction"] = true,
  ["TD"] = true,
  ["TB"] = true,
  ["BT"] = true,
  ["LR"] = true,
  ["RL"] = true,
  ["note"] = true,
  ["for"] = true,
  ["json"] = true,
  ["classDef"] = true,
  ["class"] = true,
  ["style"] = true,
  ["true"] = true,
  ["false"] = true,
}

---The words of PlantUML that Mermaid refuses at the start of a statement, in lower case.
---@type table<string, boolean>
local PLANTUML = { allowmixing = true, newpage = true, package = true, rectangle = true, skinparam = true }

---@type table<string, mermaid_text.Direction>
local DIRECTIONS = { TB = "TB", TD = "TB", BT = "BT", LR = "LR", RL = "RL" }

---@alias mermaid_text.usecase.Kind "actor"|"use case"|"boundary"

---@type table<mermaid_text.usecase.Kind, string>
local WITH_ARTICLE = { actor = "an actor", ["use case"] = "a use case", boundary = "a boundary" }

---An actor, a use case or a system boundary, by its name.
---@class mermaid_text.usecase.Record
---@field id string
---@field raw string its label as it is written
---@field kind? mermaid_text.usecase.Kind nil until something declares it
---@field shape? "stadium"|"rect" of a declared use case
---@field stereotype? string
---@field parent? mermaid_text.usecase.Record the boundary it is in
---@field filled? boolean of a boundary: whether something is in it

---A relation between two actors or use cases.
---@class mermaid_text.usecase.Relation
---@field from mermaid_text.usecase.Record
---@field to mermaid_text.usecase.Record
---@field arrow mermaid_text.usecase.Arrow
---@field lnum integer

---@class mermaid_text.usecase.Arrow
---@field kind "association"|"generalization"|"include"|"extend"
---@field head? mermaid_text.Head
---@field tail? mermaid_text.Head
---@field length integer
---@field label? string as it is written

---@class mermaid_text.usecase.Note
---@field id string
---@field raw string
---@field lnum integer

---A name as it is read, with what follows it.
---@class mermaid_text.usecase.Item
---@field id string
---@field raw string its label, or the name when it has none
---@field shape? "stadium"|"rect" of the brackets of its label
---@field stereotype? string
---@field explicit boolean whether it has a label, metadata or a stereotype, which declares it also in a relation

---@class mermaid_text.usecase.State
---@field lines string[]
---@field lnum integer the line that is read
---@field text string its text, without the white space around it
---@field pos integer where the next token starts, or the white space before it
---@field measure mermaid_text.Measure
---@field limits table<string, integer>
---@field err? mermaid_text.Error why a reader gave nil, when it is more than text that it does not know
---@field direction mermaid_text.Direction
---@field records mermaid_text.usecase.Record[] in the order they are first named
---@field by_id table<string, mermaid_text.usecase.Record>
---@field relations mermaid_text.usecase.Relation[]
---@field notes mermaid_text.usecase.Note[]
---@field open? mermaid_text.usecase.Record the boundary whose `end` is not read yet
---@field open_lnum integer the line of that boundary

---Go to the line `lnum`.
---@param state mermaid_text.usecase.State
---@param lnum integer
local function go_to(state, lnum)
  state.lnum, state.text, state.pos = lnum, Text.trim(state.lines[lnum]), 1
end

---Go past the white space, no-break spaces included.
---@param state mermaid_text.usecase.State
local function skip_spaces(state)
  while true do
    state.pos = state.text:match("^%s*()", state.pos) --[[@as integer]]
    if state.text:sub(state.pos, state.pos + #Text.NBSP - 1) ~= Text.NBSP then
      return
    end
    state.pos = state.pos + #Text.NBSP
  end
end

---Go past the text that matches `pattern`, after white space.
---@param state mermaid_text.usecase.State
---@param pattern string starts with `^`; its first capture must be a text
---@return string|nil found the first capture, or all of the text without one; nil when the text does not match
local function take(state, pattern)
  skip_spaces(state)
  local first, last, capture = state.text:find(pattern, state.pos)
  if not first or not last then
    return nil
  end
  state.pos = last + 1
  return capture or state.text:sub(first, last)
end

---Whether the line ends here, but for a comment.
---@param state mermaid_text.usecase.State
---@return boolean
local function at_end(state)
  skip_spaces(state)
  return state.pos > #state.text or state.text:sub(state.pos, state.pos + 1) == "%%"
end

---The position of the comment in `text` from `pos` on: of a `%%` at `pos` or after white space.
---@param text string
---@param pos integer
---@return integer|nil
local function find_comment(text, pos)
  local found = text:find("%%", pos, true)
  while found do
    if found == pos or text:find("^%s", found - 1) or text:sub(found - #Text.NBSP, found - 1) == Text.NBSP then
      return found
    end
    found = text:find("%%", found + 1, true)
  end
end

---Keep the error of a reader, which returns nil after it.
---@param state mermaid_text.usecase.State
---@param err mermaid_text.Error
local function fail(state, err)
  state.err = state.err or err
end

---@param state mermaid_text.usecase.State
---@param message string
---@param lnum? integer default the line that is read
local function fail_syntax(state, message, lnum)
  fail(state, errors.at_line(errors.syntax(message), lnum or state.lnum))
end

---@param state mermaid_text.usecase.State
---@param id string
---@return string
local function quoted(state, id)
  return ('"%s"'):format(Text.clip(id, state.measure))
end

---Read a text in quotes.
---@param state mermaid_text.usecase.State
---@return string|nil raw
local function read_quoted(state)
  skip_spaces(state)
  if state.text:find('^"`', state.pos) then
    fail(state, errors.not_supported("markdown strings are", state.lnum))
    return nil
  end
  return take(state, '^"([^"]*)"') or take(state, "^'([^']*)'")
end

---The position after the text without quotes that starts at `pos`: at one of the signs that a label must quote.
---@param text string
---@param pos integer
---@return integer
local function label_end(text, pos)
  while true do
    local found = text:find("[%(%)%[%]{}\"'%-%.:@<]", pos)
    if not found then
      return #text + 1
    end
    local char = text:sub(found, found)
    local plain = (char == "-" and not text:find("^%-%-", found))
      or (char == "." and not text:find("^%.%.>", found))
      or (char == ":" and not text:find("^:::", found))
      or (char == "@" and not text:find("^@{", found))
      or (char == "<" and not text:find("^<<", found) and not text:find("^<%-%-", found))
    if not plain then
      return found
    end
    pos = found + 1
  end
end

---Read a label, in quotes or without them.
---@param state mermaid_text.usecase.State
---@param to_end? boolean whether nothing closes the label but the end of the line, or a comment
---@return string|nil raw
local function read_label(state, to_end)
  local raw = read_quoted(state)
  if raw or state.err then
    return raw
  end
  local after = label_end(state.text, state.pos)
  local comment = to_end and find_comment(state.text, state.pos)
  if comment then
    after = math.min(after, comment)
  end
  raw = Text.trim(state.text:sub(state.pos, after - 1))
  if raw == "" then
    return nil
  end
  state.pos = after
  return raw
end

---Read a name without quotes.
---@param state mermaid_text.usecase.State
---@return string|nil id
local function read_id(state)
  local before = state.pos
  local id = take(state, "^[%w_]+")
  -- `include` and `extend` are read in any case.
  if id and (RESERVED[id] or id:lower() == "include" or id:lower() == "extend") then
    state.pos = before
    return nil
  end
  return id
end

---Read a name, with its label in brackets.
---@param state mermaid_text.usecase.State
---@param square boolean whether the brackets may be `[ ]`, too
---@return mermaid_text.usecase.Item|nil
local function read_name(state, square)
  local raw = read_quoted(state)
  if raw then
    -- Mermaid has replaced the entity codes by then: `#40;` by `ﬂ°°40¶ß`, `#quot;` by `ﬂ°quot¶ß`.
    local id = raw:gsub("#([%w_]+);", function(code)
      return (code:find("^%d+$") and "___" or "__") .. code .. "__"
    end)
    -- As in JavaScript: `_` for each UTF-16 unit that is no word character, so two for a character of four bytes.
    id = id:gsub("[\240-\247][\128-\191]*", "__"):gsub("[\194-\239][\128-\191]*", "_"):gsub("[^%w_]", "_")
    return { id = id, raw = raw, explicit = false }
  end
  local id = not state.err and read_id(state)
  if not id then
    return nil
  end
  local open = take(state, square and "^[%(%[]" or "^%(")
  if not open then
    return { id = id, raw = id, explicit = false }
  end
  raw = read_label(state)
  if not raw or not take(state, open == "(" and "^%)" or "^%]") then
    return nil
  end
  return { id = id, raw = raw, shape = open == "(" and "stadium" or "rect", explicit = true }
end

---Go past metadata, `@{ … }`, which may go on over several lines.
---@param state mermaid_text.usecase.State
---@return boolean|nil found nil when it is not closed
local function skip_metadata(state)
  if not take(state, "^@{") then
    return false
  end
  local start = state.lnum
  local comment = find_comment(state.text, state.pos)
  while true do
    -- What is in quotes, or in a comment, closes nothing.
    if state.text:find("^%%%%", state.pos) then
      comment = state.pos
    elseif comment and comment < state.pos then
      -- Only now: a line of many texts in quotes is searched once.
      comment = find_comment(state.text, state.pos)
    end
    local found = state.text:match("^[^\"'}]*()", state.pos) --[[@as integer]]
    local char = (not comment or found < comment) and state.text:sub(found, found) or ""
    if char == "}" then
      state.pos = found + 1
      return true
    elseif char ~= "" then
      local close = state.text:find(char, found + 1, true)
      if not close then
        fail_syntax(state, "a quote in metadata is not closed")
        return nil
      end
      state.pos = close + 1
    elseif state.lnum < #state.lines then
      go_to(state, state.lnum + 1)
      comment = find_comment(state.text, state.pos)
    else
      fail_syntax(state, "metadata is not closed", start)
      return nil
    end
  end
end

---Go past the names of classes, `:::a,b`.
---@param state mermaid_text.usecase.State
---@return boolean|nil ok nil for a `:::` without a name
local function skip_classes(state)
  if not take(state, "^:::") then
    return true
  end
  repeat
    if not read_id(state) then
      return nil
    end
  until not take(state, "^,")
  return true
end

---Read a name with its label, metadata, stereotype and classes.
---@param state mermaid_text.usecase.State
---@param square boolean whether the brackets of its label may be `[ ]`, too
---@return mermaid_text.usecase.Item|nil
local function read_item(state, square)
  local item = read_name(state, square)
  if not item then
    return nil
  end
  local metadata = skip_metadata(state)
  if metadata == nil then
    return nil
  end
  if take(state, "^<<") then
    item.stereotype = take(state, "^(.-)>>")
    item.stereotype = item.stereotype and Text.trim(item.stereotype)
    if not item.stereotype or item.stereotype == "" then
      return nil
    end
  end
  item.explicit = item.explicit or metadata or item.stereotype ~= nil
  return skip_classes(state) and item or nil
end

---The record of a name, a new one when nothing had that name.
---@param state mermaid_text.usecase.State
---@param item mermaid_text.usecase.Item
---@return mermaid_text.usecase.Record
local function mention(state, item)
  local record = state.by_id[item.id]
  if not record then
    record = { id = item.id, raw = item.raw }
    state.by_id[item.id] = record
    state.records[#state.records + 1] = record
  end
  return record
end

---Declare an actor, a use case or a boundary, in the boundary that is open.
---@param state mermaid_text.usecase.State
---@param item mermaid_text.usecase.Item
---@param kind mermaid_text.usecase.Kind
---@return mermaid_text.usecase.Record|nil record nil when it does not agree with an earlier declaration
local function declare(state, item, kind)
  local record = mention(state, item)
  local name = quoted(state, item.id)
  local shape = kind == "use case" and item.shape or nil
  if record.kind and record.kind ~= kind then
    fail_syntax(state, ("%s names %s and %s"):format(name, WITH_ARTICLE[record.kind], WITH_ARTICLE[kind]))
    return nil
  elseif record.kind and record.raw ~= item.raw then
    fail_syntax(state, ("%s has two labels"):format(name))
    return nil
  elseif record.shape and shape and record.shape ~= shape then
    fail_syntax(state, ("%s has two shapes"):format(name))
    return nil
  elseif record.stereotype and item.stereotype and record.stereotype ~= item.stereotype then
    fail_syntax(state, ("%s has two stereotypes"):format(name))
    return nil
  elseif record.parent and state.open and record.parent ~= state.open then
    fail_syntax(state, ("%s is in two boundaries"):format(name))
    return nil
  end
  record.kind, record.raw = kind, item.raw
  record.shape = record.shape or shape
  record.stereotype = record.stereotype or item.stereotype
  if state.open and kind ~= "boundary" then
    record.parent, state.open.filled = state.open, true
  end
  return record
end

---Read a label between the two parts of an arrow, when there is one.
---@param state mermaid_text.usecase.State after the first part
---@param closers string[] the patterns of the second part, which nothing else follows
---@return string|nil label
---@return string|nil closer the second part
local function read_arrow_label(state, closers)
  local before = state.pos
  local label = read_label(state)
  for _, closer in ipairs(label and closers or {}) do
    local found = take(state, closer)
    if found then
      return label, found
    end
  end
  -- The name at the other end of an arrow without a label.
  state.pos = before
  return nil
end

---@param dashes string
---@return integer
local function length_of(dashes)
  local _, count = dashes:gsub("%-", "")
  return math.max(count - 1, 1)
end

---What a sign at an end of an arrow stands for.
---@type table<string, mermaid_text.Head>
local HEADS = { [">"] = "arrow", ["<"] = "arrow", o = "circle", x = "cross" }

---Read an arrow, with its label.
---@param state mermaid_text.usecase.State
---@return mermaid_text.usecase.Arrow|nil
local function read_arrow(state)
  if take(state, "^%.%.>") then
    local word = take(state, "^:") and take(state, "^%a+%f[^%w_]")
    local kind = word and word:lower()
    if kind ~= "include" and kind ~= "extend" then
      return nil
    end
    return { kind = kind, head = "arrow", length = 1, label = ("«%s»"):format(kind) }
  elseif take(state, "^%-%-|>") then
    return { kind = "generalization", head = "triangle", length = 1 }
  end
  local tail = take(state, "^<%-%-+") or take(state, "^[ox]%-%-")
  if tail then
    local arrow = { kind = "association", tail = HEADS[tail:sub(1, 1)], length = length_of(tail) }
    if #tail == 3 then
      local label, closer = read_arrow_label(state, { "^%-%-+" })
      if label and closer then
        arrow.label = label
        arrow.length = tail == "<--" and length_of(closer) or 1
      end
    end
    return arrow
  end
  local sign = take(state, "^%-%-+>") or take(state, "^%-%-[ox]") or take(state, "^%-%-+")
  if not sign then
    return nil
  end
  local label
  if sign == "--" then
    local closer
    label, closer = read_arrow_label(state, { "^%-%-+>", "^%-%-[ox]", "^%-%-+" })
    sign = closer or sign
  end
  return { kind = "association", head = HEADS[sign:sub(-1)], length = length_of(sign), label = label }
end

---Read the rest of a relation: the id it may have, its arrow and its other end.
---@param state mermaid_text.usecase.State
---@param from mermaid_text.usecase.Record
---@return boolean|nil ok
local function read_relation(state, from)
  take(state, "^[%w_]+%s*@%f[^@{]")
  local arrow = read_arrow(state)
  local item = arrow and read_item(state, true)
  if not arrow or not item or not at_end(state) then
    return nil
  end
  local to = item.explicit and declare(state, item, "use case") or not item.explicit and mention(state, item)
  if not to then
    return nil
  end
  state.relations[#state.relations + 1] = { from = from, to = to, arrow = arrow, lnum = state.lnum }
  return true
end

---Read the statement of an actor, of several, or of one and a relation of it.
---@param state mermaid_text.usecase.State after its keyword
---@return boolean|nil ok
local function read_actors(state)
  ---@type mermaid_text.usecase.Record|nil
  local record
  local count = 0
  repeat
    local item = read_item(state, false)
    record = item and declare(state, item, "actor")
    if not record then
      return nil
    end
    count = count + 1
  until not take(state, "^,")
  if at_end(state) then
    return true
  end
  return count == 1 and not state.open and read_relation(state, record) or nil
end

---Read a statement that starts with a name: a use case, a relation or the metadata of something.
---@param state mermaid_text.usecase.State
---@return boolean|nil ok
local function read_use_case(state)
  local item = read_item(state, true)
  if not item then
    return nil
  end
  if at_end(state) then
    if not item.shape and item.explicit and not item.stereotype and not state.open then
      -- `Name@{ … }`.
      return true
    end
    item.shape = item.shape or "stadium"
    return declare(state, item, "use case") and true
  end
  if state.open then
    return nil
  end
  local from = item.explicit and declare(state, item, "use case") or not item.explicit and mention(state, item)
  return from and read_relation(state, from) or nil
end

---Read the first line of a system boundary.
---@param state mermaid_text.usecase.State after its keyword
---@return boolean|nil ok
local function read_boundary(state)
  local lnum = state.lnum
  local item = read_name(state, true)
  if not item or skip_metadata(state) == nil or not skip_classes(state) or not at_end(state) then
    return nil
  end
  state.open = declare(state, item, "boundary")
  state.open_lnum = lnum
  return state.open and true
end

---Read a note.
---@param state mermaid_text.usecase.State after its keyword
---@return boolean|nil ok
local function read_note(state)
  local id = take(state, "^for%f[^%w_]") and read_id(state)
  local raw = id and read_label(state, true)
  if not id or not raw or not at_end(state) then
    return nil
  end
  state.notes[#state.notes + 1] = { id = id, raw = raw, lnum = state.lnum }
  return true
end

---Whether the line is a statement of styling that Mermaid's flowcharts have and use case diagrams may be given.
---@param state mermaid_text.usecase.State
---@return boolean
local function is_foreign_styling(state)
  local name = state.text:match("^click%s+()[%w_]") or state.text:match("^linkStyle%s+()[%w_]")
  -- Not a relation of a use case of that name.
  return name ~= nil and not state.text:find("^[ox]%-%-", name) and not state.text:find("^[%w_]+%s*@", name)
end

---Read a statement.
---@param state mermaid_text.usecase.State at the start of a line that is not blank
---@return boolean|nil ok nil for one that is not understood, or with an error in `state.err`
local function read_statement(state)
  local word = state.text:match("^[%w_]+") or ""
  local after = #word + 1
  if word == "actor" then
    state.pos = after
    return read_actors(state)
  elseif state.open then
    -- Only actors and use cases may be in a boundary.
    if word ~= "end" then
      return read_use_case(state)
    end
    state.pos, state.open = after, nil
    return at_end(state) or nil
  elseif word == "systemBoundary" then
    state.pos = after
    return read_boundary(state)
  elseif word == "note" then
    state.pos = after
    return read_note(state)
  elseif word == "direction" then
    state.pos = after
    state.direction = DIRECTIONS[take(state, "^[%w_]+") or ""] or nil
    return state.direction and at_end(state) or nil
  elseif word == "json" and state.text:find("^%s+[%w_]+%s*@%s*{", after) then
    fail(state, errors.not_supported("json tables are", state.lnum))
    return nil
  elseif word == "classDef" or word == "class" or word == "style" then
    local comment = find_comment(state.text, after)
    return state.text:sub(1, (comment or 0) - 1):find("^%s+[%w_]+.*%S", after) ~= nil or nil
  elseif is_foreign_styling(state) then
    return true
  elseif PLANTUML[word:lower()] then
    return nil
  end
  return read_use_case(state)
end

---The lines of the label of an actor or a use case, its stereotype first.
---@param record mermaid_text.usecase.Record
---@return string[]
local function label_of(record)
  local lines = Text.label_lines(record.raw) or { "" }
  if record.stereotype then
    local stereotype = table.concat(Text.label_lines(record.stereotype) or {}, " ")
    table.insert(lines, 1, ("«%s»"):format(stereotype))
  end
  return lines
end

---Why Mermaid refuses `relation`, by what its ends turned out to be, or nil.
---@param relation mermaid_text.usecase.Relation
---@return string|nil
local function relation_problem(relation)
  local kind, from, to = relation.arrow.kind, relation.from.kind, relation.to.kind
  if from == "boundary" or to == "boundary" then
    return "a relation cannot end at a boundary"
  elseif kind == "generalization" and from ~= to then
    return "a generalization is between two actors or two use cases"
  elseif (kind == "include" or kind == "extend") and (from == "actor" or to == "actor") then
    return ("an %s relation is between two use cases"):format(kind)
  end
  return nil
end

---Add the relations to the graph, now that it is known what each name is.
---@param state mermaid_text.usecase.State
---@param graph mermaid_text.Graph
---@return mermaid_text.Error|nil
local function add_relations(state, graph)
  for _, relation in ipairs(state.relations) do
    local problem = relation_problem(relation)
    if problem then
      return errors.at_line(errors.syntax(problem), relation.lnum)
    end
    local arrow = relation.arrow
    graph:add_edge(relation.from.id, relation.to.id, {
      line = (arrow.kind == "include" or arrow.kind == "extend") and "dotted" or "normal",
      head = arrow.head,
      tail = arrow.tail,
      length = arrow.length,
      label = arrow.label and Text.label_lines(arrow.label) or nil,
      lnum = relation.lnum,
    })
    -- Looked at for each: the graph compares an edge with the others between its nodes.
    local most = state.limits.edges
    if most and #graph.edges > most then
      return errors.too_large(("too large to draw (more than %d relations)"):format(most))
    end
  end
end

---Add the notes to the nodes of the graph.
---@param state mermaid_text.usecase.State
---@param graph mermaid_text.Graph
---@return mermaid_text.Error|nil
local function add_notes(state, graph)
  for _, note in ipairs(state.notes) do
    local record = state.by_id[note.id]
    if not record or record.kind == "boundary" then
      local message = ("no actor or use case is named %s"):format(quoted(state, note.id))
      return errors.at_line(errors.syntax(message), note.lnum)
    end
    local lines = Text.label_lines(Text.keep_nbsp(note.raw)) or { "" }
    graph:add_note(note.id, "right", Text.wrap(lines, Text.NOTE_WIDTH, state.measure))
  end
end

---The graph of what was read.
---@param state mermaid_text.usecase.State
---@return mermaid_text.Graph|nil
---@return mermaid_text.Error|nil err
local function build(state)
  local most = state.limits.notes
  if most and #state.notes > most then
    return nil, errors.too_large(("too large to draw (%d notes)"):format(#state.notes))
  end
  local graph = Graph.new(state.direction)
  for _, record in ipairs(state.records) do
    record.kind = record.kind or "use case"
    if record.kind ~= "boundary" then
      graph:add_node(record.id, label_of(record), record.kind == "actor" and "actor" or record.shape or "stadium")
    elseif record.filled then
      graph:add_subgraph(record.id, { table.concat(label_of(record), " ") })
    else
      -- A boundary that holds nothing.
      graph:add_node(record.id, label_of(record), "rect")
    end
  end
  for _, record in ipairs(state.records) do
    local subgraph = record.parent and graph:subgraph(record.parent.id)
    if subgraph then
      graph:add_member(subgraph, record.id)
    end
  end
  local err = add_relations(state, graph) or add_notes(state, graph)
  if err then
    return nil, err
  end
  return graph
end

---Parse a use case diagram.
---@param lines string[] the lines of the diagram, as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@param limits? table<string, integer> `edges` and `notes`: no graph is made of more; nil for no limits
---@return mermaid_text.Graph|nil graph
---@return mermaid_text.Error|nil err why there is no graph, with the line it is about when there is one
function M.parse(lines, measure, limits)
  ---@type mermaid_text.usecase.State
  local state = {
    lines = lines,
    lnum = 0,
    text = "",
    pos = 1,
    measure = measure,
    limits = limits or {},
    direction = "LR",
    records = {},
    by_id = {},
    relations = {},
    notes = {},
    open_lnum = 0,
  }
  local started = false
  while state.lnum < #lines do
    go_to(state, state.lnum + 1)
    if state.text ~= "" and not started then
      local word = state.text:match("^[^%s;]+") or state.text
      if not Source.is_keyword(word, M.KEYWORDS) then
        return nil, errors.unknown_type(word, measure)
      elseif word ~= state.text then
        return nil, errors.cannot_parse(state.text, measure, state.lnum)
      end
      started = true
    elseif state.text ~= "" then
      -- Those of the start of the statement, which may go on over several lines.
      local text, lnum = state.text, state.lnum
      if not read_statement(state) then
        return nil, state.err or errors.cannot_parse(text, measure, lnum)
      end
    end
  end
  if not started then
    return nil, errors.syntax("the diagram is empty")
  elseif state.open then
    return nil, errors.at_line(errors.syntax("a boundary is not closed"), state.open_lnum)
  elseif #state.records == 0 then
    return nil, errors.syntax("the diagram has no actors or use cases")
  end
  return build(state)
end

return M
