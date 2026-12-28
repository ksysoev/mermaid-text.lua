---@brief The parser of Mermaid class diagrams: the lines of a `classDiagram` in, a mermaid_text.Graph out. A class
--- is a node, with its attributes and its methods as compartments and its annotations above its name. A relation
--- is an edge with a UML head at either end, a namespace a subgraph, and the interface of a lollipop
--- (`bar ()-- foo`) a circle of its own for each relation. A note for a class is beside it; any other note is a
--- node without edges.
---
--- The syntax is the one of Mermaid 13: keywords are case sensitive, and a statement ends with its line. A name
--- alone on a line declares nothing. A class is in the last namespace that declares it, and shows its last label and
--- the first type parameter (`Name~T~`) given with its name.
---
--- From top to bottom, a relation with a triangle at its second end only is turned around, so that a parent is
--- above its children however it is written: `Duck --|> Animal` is `Animal <|-- Duck`. So is any other relation from a
--- class to one of its ancestors: `Duck o-- Animal` is `Animal --o Duck`. A cycle through other classes may still put a
--- parent lower. In the other directions a relation is laid out as it is written, as in Mermaid.
---
--- Styles, classes of styles and click actions are read and left out. Errors are returned, not thrown.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Blanks = require("mermaid_text.blanks")
local Graph = require("mermaid_text.graph")
local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local M = {}

---The words a class diagram may start with.
---@type string[]
M.KEYWORDS = { "classDiagram", "classDiagram-v2" }

---@type table<string, mermaid_text.Direction>
local DIRECTIONS = { TB = "TB", BT = "BT", LR = "LR", RL = "RL" }

---Statements that only style the diagram or make it clickable: skipped to the end of their line.
---@type table<string, boolean>
local IGNORED = { classDef = true, style = true, cssClass = true, click = true, link = true, callback = true }

---What an end of a relation is: a head, or the interface of a lollipop.
---@alias mermaid_text.class.End mermaid_text.Head|"lollipop"

---How the ends of a relation are written, on either side of its line: the first pattern that matches wins.
---@type { [1]: string, [2]: mermaid_text.class.End }[]
local ENDS = {
  { "^%s*<|()", "triangle" },
  { "^%s*|>()", "triangle" },
  { "^%s*<()", "open" },
  { "^%s*>()", "open" },
  { "^%s*%*()", "diamond" },
  -- A word of its own: `A --order` is a relation to `order`.
  { "^%s*o()%f[^%w_\128-\255]", "hollow_diamond" },
  { "^%s*%(%)()", "lollipop" },
}

-- What the ids of the nodes and subgraphs that are no classes start with: no name has a backtick.
local INTERFACE_ID = "`interface:"
local NOTE_ID = "`note:"
local NAMESPACE_ID = "`namespace:"

---A name as it is written at one place.
---@class mermaid_text.class.Name
---@field id string
---@field text string the id as it is written
---@field generic? string its type parameter, on one line

---What the statements say about a class.
---@class mermaid_text.class.Record
---@field id string
---@field text string the id as it is written the first time
---@field label? string[]
---@field generic? string
---@field annotations string[][] the lines of each
---@field attributes string[][] rows of one cell
---@field methods string[][] rows of one cell
---@field namespace? mermaid_text.class.Namespace

---@class mermaid_text.class.Namespace
---@field id string with the names of the ones it is in: `A.B`
---@field title string[]
---@field parent? mermaid_text.class.Namespace
---@field drawn? boolean whether there is a node in it, at any depth

---@class mermaid_text.class.Note
---@field target? string the class it is for
---@field text string[]
---@field namespace? mermaid_text.class.Namespace the one it is written in

---@class mermaid_text.class.Relation
---@field from mermaid_text.class.Name
---@field to mermaid_text.class.Name
---@field line mermaid_text.Line
---@field interface? "from"|"to" the end that is the interface of a lollipop
---@field tail? mermaid_text.Head
---@field head? mermaid_text.Head
---@field tail_label? string
---@field head_label? string
---@field label? string[]
---@field lnum integer

---What the parser keeps while it reads.
---@class mermaid_text.class.State
---@field text string the line being read, trimmed, with plain spaces for its other blanks: what the syntax is matched in
---@field raw string the same as it is written, as long as `text`: what the labels are cut out of
---@field pos integer byte index of the next character to read
---@field lnum integer the line's number in the diagram, from 1
---@field ended boolean whether a statement was read on the line: only a `}` may follow
---@field lines string[] every line of the diagram
---@field measure mermaid_text.Measure what cuts the text an error quotes
---@field limits table<string, integer> `edges`, `subgraphs`, `notes` and `node_rows` stop the parse; none for no limit
---@field direction mermaid_text.Direction
---@field records mermaid_text.class.Record[] in the order the classes were first named
---@field by_id table<string, mermaid_text.class.Record>
---@field relations mermaid_text.class.Relation[]
---@field notes mermaid_text.class.Note[]
---@field namespaces mermaid_text.class.Namespace[] each after the one it is in
---@field names string[] the ids that the classes and the namespaces have in the graph, in the order they were first named
---@field namespace_by_id table<string, mermaid_text.class.Namespace>
---@field open { namespace: mermaid_text.class.Namespace, lnum: integer, items: integer }[] the namespaces being read
---@field body? { record: mermaid_text.class.Record, lnum: integer } the class whose members are being read

---@param state mermaid_text.class.State
---@param message string
---@return nil
---@return mermaid_text.Error
local function fail(state, message)
  return nil, errors.at_line(errors.syntax(message), state.lnum)
end

---@param state mermaid_text.class.State
---@param what string the construct, with its verb: "markdown strings are"
---@return nil
---@return mermaid_text.Error
local function unsupported(state, what)
  return nil, errors.not_supported(what, state.lnum)
end

---The error for text that is no syntax of class diagrams, from the position on.
---@param state mermaid_text.class.State
---@return nil
---@return mermaid_text.Error
local function cannot_parse(state)
  local rest = Blanks.strip(state.raw:sub(state.pos))
  return nil, errors.cannot_parse(rest ~= "" and rest or state.raw, state.measure, state.lnum)
end

---@param state mermaid_text.class.State
---@param limit string a name of a limit
---@param count integer
---@param what string
---@return mermaid_text.Error|nil
local function over_limit(state, limit, count, what)
  local most = state.limits[limit]
  if most and count > most then
    return errors.too_large(("too large to draw (more than %d %s)"):format(most, what))
  end
end

---Move after `pattern` when it is next, after white space.
---@param state mermaid_text.class.State
---@param pattern string without captures
---@return boolean
local function accept(state, pattern)
  local after = state.text:match("^%s*" .. pattern .. "()", state.pos)
  state.pos = after or state.pos
  return after ~= nil
end

---The lines of a label, a multiplicity or a note, in which a written `\n` breaks a line too.
---@param state mermaid_text.class.State
---@param raw string
---@param quoted? boolean whether `raw` was in quotes, which are left out
---@return string[]|false|nil lines false for a text without any, nil for one that is not drawn
---@return mermaid_text.Error|nil err
local function read_lines(state, raw, quoted)
  if raw:find(quoted and "^`[^`]*`$" or '^"`[^`]*`"$') then
    return unsupported(state, "markdown strings are")
  end
  return Text.label_lines(Text.without_blank_lines((raw:gsub("\\n", "<br>")))) or false
end

---The error for a quote that nothing on its line closes. Mermaid lets a quoted text go on over the lines below.
---@param state mermaid_text.class.State
---@return nil
---@return mermaid_text.Error
local function not_closed(state)
  for index = state.lnum + 1, #state.lines do
    if state.lines[index]:find('"', 1, true) then
      return unsupported(state, "quoted texts of several lines are")
    end
  end
  return fail(state, "a quoted text is not closed")
end

---Read the quoted text at the position, if there is one.
---@param state mermaid_text.class.State
---@return string|false|nil raw without its quotes; false when there is none, nil on an error
---@return mermaid_text.Error|nil err
local function read_quoted(state)
  local first = state.text:match('^%s*"()', state.pos)
  if not first then
    return false
  end
  local quote = state.text:find('"', first, true)
  if not quote then
    return not_closed(state)
  end
  state.pos = quote + 1
  return state.raw:sub(first, quote - 1)
end

---Read a text after its `:`, if there is one: to the end of the line, or to a `:` or a `;` that ends no entity code,
---where Mermaid stops too.
---@param state mermaid_text.class.State
---@return string|nil raw
local function read_text(state)
  local text = state.text
  local from = text:match("^%s*:()", state.pos)
  if not from then
    return nil
  end
  local stop = text:find("[:;]", from)
  while stop and text:sub(stop, stop) == ";" do
    local start = stop - 1
    while start >= from and text:find("^%w", start) do
      start = start - 1
    end
    if start < from or start == stop - 1 or text:sub(start, start) ~= "#" then
      break
    end
    stop = text:find("[:;]", stop + 1)
  end
  state.pos = stop or #text + 1
  return (Blanks.strip(state.raw:sub(from, state.pos - 1)))
end

---The position after the unquoted name at `pos`, or nil when there is none: words with a dot or a dash between
---them. Two dots or dashes are the line of a relation.
---@param text string
---@param pos integer
---@return integer|nil
local function after_word(text, pos)
  local after
  local next_pos = text:match("^[%w_\128-\255]+()", pos)
  while next_pos do
    after = next_pos
    next_pos = text:match("^[%.%-][%w_\128-\255]+()", after)
  end
  return after
end

---Skip the class of styles after a name (`A:::name`).
---@param state mermaid_text.class.State
local function skip_style(state)
  local first = state.text:match("^%s*:::%s*()", state.pos)
  state.pos = first and after_word(state.text, first) or state.pos
end

---Read a name at the position, with the type parameter and the class of styles after it.
---@param state mermaid_text.class.State
---@return mermaid_text.class.Name|nil
---@return mermaid_text.Error|nil err
local function read_name(state)
  accept(state, "")
  local text = state.text
  local written, after = state.raw:match("^`([^`]+)`()", state.pos)
  local id = written and Blanks.spaced(written)
  written = written and Text.without_blank_lines(written)
  if written and not Text.label_lines(written) then
    -- Mermaid draws it.
    return nil, errors.at_line(errors.unsupported("a name is blank"), state.lnum)
  elseif not id then
    after = after_word(text, state.pos)
    if not after then
      return cannot_parse(state)
    end
    id = text:sub(state.pos, after - 1)
  end
  state.pos = after
  ---@type integer|nil, integer|nil
  local first, last
  first, last, after = text:match("^%s*~()[^~]*()~()", state.pos)
  local generic = first and state.raw:sub(first, last - 1)
  state.pos = after or state.pos
  skip_style(state)
  local lines = generic and Text.label_lines(Text.without_blank_lines(generic))
  return { id = id, text = written or id, generic = lines and table.concat(lines, " ") or nil }
end

---The record of the class `name`, made when it is new.
---@param state mermaid_text.class.State
---@param name mermaid_text.class.Name
---@return mermaid_text.class.Record
local function name_class(state, name)
  local record = state.by_id[name.id]
  if not record then
    record = { id = name.id, text = name.text, annotations = {}, attributes = {}, methods = {} }
    state.by_id[name.id] = record
    state.records[#state.records + 1] = record
    state.names[#state.names + 1] = record.id
  end
  record.generic = record.generic or name.generic
  return record
end

---Add an annotation, `raw` being the text between its brackets.
---@param record mermaid_text.class.Record
---@param raw string
local function annotate(record, raw)
  record.annotations[#record.annotations + 1] =
    Text.label_lines("«" .. Blanks.label(Text.without_blank_lines(raw)) .. "»")
end

---Add a member: an annotation (`<<name>>`), a method, which has a `)`, or an attribute.
---@param state mermaid_text.class.State
---@param record mermaid_text.class.Record
---@param raw string a blank one is none
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function add_member(state, record, raw)
  raw = Blanks.strip(raw)
  local annotation = raw:match("^<<(.*)>>$")
  if annotation then
    annotate(record, annotation)
    return true
  elseif raw:find('^[#+~%-]?"`[^`]*`"$') then
    return unsupported(state, "markdown strings are")
  end
  local rows = raw:find(")", 2, true) and record.methods or record.attributes
  -- Split into lines before its tildes are read: `List~BR~` has no line break.
  for index, line in ipairs(Text.label_lines(Text.without_blank_lines(raw)) or {}) do
    -- The sign of the visibility may be a tilde too.
    local sign = index == 1 and line:match("^[#+~%-]") or ""
    local member = line:sub(#sign + 1)
    rows[#rows + 1] = { sign .. Text.generics(member, Blanks.mask(member)) }
  end
  return true
end

---Read the label in brackets at the position (`["text"]`), if there is one.
---@param state mermaid_text.class.State
---@return string[]|false|nil lines none for a blank label; false when there is no label, nil on an error
---@return mermaid_text.Error|nil err
local function read_label(state)
  local start = state.pos
  if not accept(state, "%[") then
    return false
  end
  local raw, err = read_quoted(state)
  if raw == nil then
    return nil, err
  elseif not raw or not accept(state, "%]") then
    state.pos = start
    return cannot_parse(state)
  end
  local lines
  lines, err = read_lines(state, raw, true)
  if lines == nil then
    return nil, err
  end
  return lines or {}
end

---Read the annotation at the position (`<<text>>`), if there is one.
---@param state mermaid_text.class.State
---@return string|nil raw
local function read_annotation(state)
  local first, last, after = state.text:match("^%s*<<()[^<>]*()>>()", state.pos)
  local raw = first and state.raw:sub(first, last - 1)
  -- Not in the pattern, which would take quadratic time on a long text that is not closed.
  if not raw or Text.trim(raw) == "" then
    return nil
  end
  state.pos = after
  return raw
end

---Count a class, a note or a namespace in the namespace that is being read.
---@param state mermaid_text.class.State
local function count_item(state)
  local open = state.open[#state.open]
  if open then
    open.items = open.items + 1
  end
end

---The namespace that is being read; nil at the top.
---@param state mermaid_text.class.State
---@return mermaid_text.class.Namespace|nil
local function current_namespace(state)
  local open = state.open[#state.open]
  return open and open.namespace
end

---Read what is after `class`.
---@param state mermaid_text.class.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_class(state)
  local name, err = read_name(state)
  if not name then
    return nil, err
  end
  local label
  label, err = read_label(state)
  if label == nil then
    return nil, err
  elseif label and #label == 0 then
    -- Mermaid draws it.
    return nil, errors.at_line(errors.unsupported("a label is blank"), state.lnum)
  end
  skip_style(state)
  local record = name_class(state, name)
  record.label = label or record.label
  record.namespace = current_namespace(state) or record.namespace
  count_item(state)
  local annotation = read_annotation(state)
  if annotation then
    annotate(record, annotation)
  end
  if accept(state, "{") then
    state.body = { record = record, lnum = state.lnum }
  end
  return true
end

---Read the member at the position, or the `}` that ends them. A member ends with its line.
---@param state mermaid_text.class.State
---@param record mermaid_text.class.Record
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_member(state, record)
  local text = state.text
  local brace = text:find("[{}]", state.pos)
  if brace and text:sub(brace, brace) == "{" then
    return cannot_parse(state)
  end
  local ok, err = add_member(state, record, state.raw:sub(state.pos, (brace or 0) - 1))
  if not ok then
    return nil, err
  end
  state.pos = brace and brace + 1 or #text + 1
  if brace then
    state.body, state.ended = nil, true
  end
  return true
end

---The namespace `id`, made when it is new, with the ones its dotted name puts it in.
---@param state mermaid_text.class.State
---@param id string
---@param text string the id as it is written
---@return mermaid_text.class.Namespace|nil
---@return mermaid_text.Error|nil err
local function name_namespace(state, id, text)
  ---@type mermaid_text.class.Namespace|nil
  local namespace
  local path, written = "", util.split(text, ".")
  for index, part in ipairs(util.split(id, ".")) do
    path = index == 1 and part or path .. "." .. part
    local parent = namespace
    namespace = state.namespace_by_id[path]
    if not namespace then
      namespace = { id = path, title = Text.label_lines(written[index]) or { path }, parent = parent }
      state.namespace_by_id[path] = namespace
      state.namespaces[#state.namespaces + 1] = namespace
      state.names[#state.names + 1] = NAMESPACE_ID .. path
      local err = over_limit(state, "subgraphs", #state.namespaces, "namespaces")
      if err then
        return nil, err
      end
    end
  end
  return namespace
end

---Read what is after `namespace`, to its `{`.
---@param state mermaid_text.class.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_namespace(state)
  local name, err = read_name(state)
  if not name then
    return nil, err
  end
  local label
  label, err = read_label(state)
  if label == nil then
    return nil, err
  end
  if not accept(state, "{") then
    if state.pos > #state.text then
      return fail(state, "a namespace has no `{` on its line")
    end
    return cannot_parse(state)
  end
  count_item(state)
  local outer = current_namespace(state)
  local namespace
  local prefix = outer and outer.id .. "." or ""
  namespace, err = name_namespace(state, prefix .. name.id, prefix .. name.text)
  if not namespace then
    return nil, err
  end
  if label and #label > 0 then
    namespace.title = label
  end
  state.open[#state.open + 1] = { namespace = namespace, lnum = state.lnum, items = 0 }
  -- Its first statement may be on the same line.
  state.ended = false
  return true
end

---Read the `}` of a namespace, which is at the position.
---@param state mermaid_text.class.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function close_namespace(state)
  local open = table.remove(state.open)
  if not open then
    return fail(state, "`}` without a namespace")
  elseif open.items == 0 then
    return nil, errors.at_line(errors.syntax("a namespace has no classes"), open.lnum)
  end
  state.pos = state.pos + 1
  state.ended = true
  return true
end

---Read what is after `note`: `for Name "text"` or `"text"`.
---@param state mermaid_text.class.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_note(state)
  local target, raw, lines, err
  if accept(state, "for%f[^%w_\128-\255]") then
    target, err = read_name(state)
    if not target then
      return nil, err
    end
  end
  raw, err = read_quoted(state)
  if raw == nil then
    return nil, err
  elseif not raw then
    return cannot_parse(state)
  end
  lines, err = read_lines(state, Text.keep_nbsp(raw), true)
  if lines == nil then
    return nil, err
  end
  -- A note may be blank.
  lines = Text.wrap(lines or { " " }, Text.NOTE_WIDTH, state.measure)
  count_item(state)
  table.insert(state.notes, { target = target and target.id, text = lines, namespace = current_namespace(state) })
  err = over_limit(state, "notes", #state.notes, "notes")
  if not err and #lines > (state.limits.node_rows or math.huge) then
    -- Here, as a note that is a node has no rows to the check of the graph.
    err = errors.too_large(("too large to draw (%d rows in a note)"):format(#lines))
  end
  return not err or nil, err
end

---Read what is after `direction`. Mermaid reads no further on the line.
---@param state mermaid_text.class.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_direction(state)
  local direction = DIRECTIONS[state.text:match("^%s+(%u%u)", state.pos)]
  if not direction then
    return cannot_parse(state)
  end
  state.direction = direction
  state.pos = #state.text + 1
  return true
end

---Read `<<text>> Name`, an annotation of a class that has been named.
---@param state mermaid_text.class.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_annotated(state)
  local annotation = read_annotation(state)
  if not annotation then
    return cannot_parse(state)
  end
  local name, err = read_name(state)
  if not name then
    return nil, err
  end
  if not state.by_id[name.id] then
    local id = Text.clip(name.id, state.measure)
    return fail(state, ('the class "%s" is not named before its annotation'):format(id))
  end
  annotate(name_class(state, name), annotation)
  return true
end

---Read the end of a relation at the position, if there is one.
---@param state mermaid_text.class.State
---@return mermaid_text.class.End|nil
local function read_end(state)
  for _, each in ipairs(ENDS) do
    local after = state.text:match(each[1], state.pos)
    if after then
      state.pos = after --[[@as integer]]
      return each[2]
    end
  end
end

---Read the line of a relation with its ends at the position, if there is one.
---@param state mermaid_text.class.State
---@return mermaid_text.Line|nil line
---@return mermaid_text.class.End|nil tail
---@return mermaid_text.class.End|nil head
local function read_arrow(state)
  local start = state.pos
  local tail = read_end(state)
  local line = accept(state, "%-%-") and "normal" or accept(state, "%.%.") and "dotted" or nil
  if not line then
    state.pos = start
    return nil
  end
  return line, tail, read_end(state)
end

---Read a multiplicity at the position, if there is one.
---@param state mermaid_text.class.State
---@return string|false|nil text on one line; false when there is none, nil on an error
---@return mermaid_text.Error|nil err
local function read_multiplicity(state)
  local raw, err = read_quoted(state)
  if not raw then
    return raw, err
  end
  local lines
  lines, err = read_lines(state, raw, true)
  if lines == nil then
    return nil, err
  end
  return lines and table.concat(lines, " ")
end

---Read a relation from what is after its first class on.
---@param state mermaid_text.class.State
---@param from mermaid_text.class.Name
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_relation(state, from)
  local tail_label, head_label, to, err
  tail_label, err = read_multiplicity(state)
  if tail_label == nil then
    return nil, err
  end
  local line, tail, head = read_arrow(state)
  if not line then
    return cannot_parse(state)
  end
  head_label, err = read_multiplicity(state)
  if head_label == nil then
    return nil, err
  end
  if state.pos > #state.text then
    return fail(state, "a relation has no class after it")
  end
  to, err = read_name(state)
  if not to then
    return nil, err
  end
  ---@type string[]|false|nil
  local label
  label, err = read_lines(state, read_text(state) or "")
  if label == nil then
    return nil, err
  end
  if (tail == "lollipop" and head) or (head == "lollipop" and tail) then
    return unsupported(state, "lollipops with another end are")
  end
  ---@type "from"|"to"|nil
  local interface
  -- An interface is no class.
  if tail == "lollipop" then
    interface, tail = "from", nil
  else
    name_class(state, from)
  end
  if head == "lollipop" then
    interface, head = "to", nil
  else
    name_class(state, to)
  end
  state.relations[#state.relations + 1] = {
    from = from,
    to = to,
    line = line,
    interface = interface,
    tail = tail --[[@as mermaid_text.Head|nil]],
    head = head --[[@as mermaid_text.Head|nil]],
    tail_label = tail_label or nil,
    head_label = head_label or nil,
    label = label or nil,
    lnum = state.lnum,
  }
  return true
end

---Read a statement that starts with the name of a class: a relation, a member, or the name alone.
---@param state mermaid_text.class.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_named(state)
  local name, err = read_name(state)
  if not name then
    return nil, err
  end
  if state.pos > #state.text then
    return true
  end
  local member = read_text(state)
  if member then
    return add_member(state, name_class(state, name), member)
  end
  return read_relation(state, name)
end

---What reads the rest of a statement, by its keyword.
---@type table<string, fun(state: mermaid_text.class.State): boolean|nil, mermaid_text.Error|nil>
local READERS = { class = read_class, namespace = read_namespace, note = read_note, direction = read_direction }

---Whether the word before `after` is the name of a class, though it is a keyword: a relation or a `:` follows, maybe
---after a type parameter, a class of styles and, for a relation, a multiplicity.
---@param state mermaid_text.class.State its position stays
---@param after integer
---@return boolean
local function is_name(state, after)
  local start = state.pos
  state.pos = after
  accept(state, "~[^~]*~")
  skip_style(state)
  local named = accept(state, ":")
  if not named then
    accept(state, '"[^"]*"')
    named = read_arrow(state) ~= nil
  end
  state.pos = start
  return named
end

---Read the statement at the position, which is not the end of the line.
---@param state mermaid_text.class.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_statement(state)
  local text = state.text
  state.ended = true
  local after = after_word(text, state.pos)
  local word = after and text:sub(state.pos, after - 1)
  if after and is_name(state, after) then
    word = nil
  end
  if word and IGNORED[word] then
    state.pos = #text + 1
    return true
  end
  local is_annotation = text:find("^<<", state.pos) ~= nil
  if #state.open > 0 and (word == "direction" or not READERS[word]) then
    if after or is_annotation or text:find("^`", state.pos) then
      return fail(state, "only classes, notes and namespaces can be in a namespace")
    end
    return cannot_parse(state)
  end
  if word and READERS[word] then
    state.pos = after --[[@as integer]]
    return READERS[word](state)
  elseif is_annotation then
    return read_annotated(state)
  end
  return read_named(state)
end

---Read the line of the state from the position on.
---@param state mermaid_text.class.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_line(state)
  while true do
    accept(state, "")
    if state.pos > #state.text then
      return true
    end
    local ok, err
    if state.body then
      ok, err = read_member(state, state.body.record)
    elseif state.text:find("^}", state.pos) then
      ok, err = close_namespace(state)
    elseif state.ended then
      ok, err = cannot_parse(state)
    else
      ok, err = read_statement(state)
    end
    if not ok then
      return nil, err
    end
  end
end

---The lines of a name, with its type parameter after them.
---@param lines string[]
---@param generic string|nil
---@return string[]
local function with_generic(lines, generic)
  lines = util.copy(lines)
  if generic then
    lines[#lines] = ("%s<%s>"):format(lines[#lines], generic)
  end
  return lines
end

---The label and the compartments of a class. A compartment without rows is left out.
---@param record mermaid_text.class.Record
---@return string[] label
---@return mermaid_text.Section[]|nil sections
local function texts_of(record)
  ---@type string[]
  local label = {}
  for _, lines in ipairs(record.annotations) do
    util.extend(label, lines)
  end
  -- No name is blank.
  local name = record.label or Text.label_lines(record.text) --[[@as string[] ]]
  util.extend(label, with_generic(name, record.generic))
  ---@type mermaid_text.Section[]
  local sections = {}
  for _, rows in ipairs({ record.attributes, record.methods }) do
    if #rows > 0 then
      sections[#sections + 1] = { rows = rows }
    end
  end
  return label, #sections > 0 and sections or nil
end

---Add the namespaces with a node in them to `graph`.
---@param state mermaid_text.class.State
---@param graph mermaid_text.Graph
---@param floating mermaid_text.class.Note[] the notes that are nodes
---@return table<mermaid_text.class.Namespace, mermaid_text.Subgraph>
local function add_namespaces(state, graph, floating)
  for _, list in ipairs({ state.records, floating }) do
    for _, each in ipairs(list) do
      local namespace = each.namespace
      while namespace and not namespace.drawn do
        namespace.drawn = true
        namespace = namespace.parent
      end
    end
  end
  ---@type table<mermaid_text.class.Namespace, mermaid_text.Subgraph>
  local subgraphs = {}
  for _, namespace in ipairs(state.namespaces) do
    if namespace.drawn then
      local id, parent = NAMESPACE_ID .. namespace.id, namespace.parent and subgraphs[namespace.parent]
      subgraphs[namespace] = assert(graph:add_subgraph(id, namespace.title, parent))
    end
  end
  return subgraphs
end

---What turns the relations of a diagram around that would put a parent below its child: those with a triangle at their
---second end only, and any other that leads from a class to one of its ancestors.
---@param state mermaid_text.class.State
---@return fun(relation: mermaid_text.class.Relation) put_parent_first changes the relation in place
local function parent_sorter(state)
  ---@type table<string, string[]>
  local parents = {}
  for _, each in ipairs(state.relations) do
    if (each.head == "triangle") ~= (each.tail == "triangle") then
      local child, parent = each.from.id, each.to.id
      if each.tail == "triangle" then
        child, parent = parent, child
      end
      parents[child] = parents[child] or {}
      table.insert(parents[child], parent)
    end
  end
  -- Looked for once for each class, and only when a relation needs them. Inheritance may be a cycle.
  ---@type table<string, table<string, boolean>>
  local ancestors = {}
  ---@param id string
  ---@return table<string, boolean>
  local function ancestors_of(id)
    if ancestors[id] then
      return ancestors[id]
    end
    ---@type table<string, boolean>
    local found = {}
    local queue = { id }
    local index = 1
    while queue[index] do
      for _, parent in ipairs(parents[queue[index]] or {}) do
        if not found[parent] then
          found[parent] = true
          queue[#queue + 1] = parent
        end
      end
      index = index + 1
    end
    ancestors[id] = found
    return found
  end
  return function(relation)
    local turn = relation.head == "triangle"
    if (relation.head == "triangle") == (relation.tail == "triangle") then
      local from, to = relation.from.id, relation.to.id
      turn = not relation.interface and ancestors_of(from)[to] and not ancestors_of(to)[from]
    end
    if turn then
      relation.from, relation.to = relation.to, relation.from
      relation.tail, relation.head = relation.head, relation.tail
      relation.tail_label, relation.head_label = relation.head_label, relation.tail_label
    end
  end
end

---Why a class is too large to draw, if one is. Its annotations count as rows here, as they are lines of the node's
---label, which the check of the graph does not look at.
---@param state mermaid_text.class.State
---@return mermaid_text.Error|nil
local function too_many_rows(state)
  for _, record in ipairs(state.records) do
    local rows = #record.attributes + #record.methods
    for _, lines in ipairs(record.annotations) do
      rows = rows + #lines
    end
    if rows > (state.limits.node_rows or math.huge) then
      return errors.too_large(("too large to draw (%d rows in a node)"):format(rows))
    end
  end
end

---The graph of what was read.
---@param state mermaid_text.class.State
---@return mermaid_text.Graph|nil
---@return mermaid_text.Error|nil err
local function build(state)
  local rows_err = too_many_rows(state)
  if rows_err then
    return nil, rows_err
  end
  local graph = Graph.new(state.direction)
  for _, id in ipairs(state.names) do
    -- The namespaces are added before the classes.
    graph:name(id)
  end
  local put_parent_first = state.direction == "TB" and parent_sorter(state)
  -- A note for a name that is no class is one for none.
  local floating = util.filter(state.notes, function(note)
    return not state.by_id[note.target]
  end)
  local subgraphs = add_namespaces(state, graph, floating)
  ---@param id string
  ---@param namespace mermaid_text.class.Namespace|nil
  local function put(id, namespace)
    if namespace then
      graph:add_member(subgraphs[namespace], id)
    end
  end
  for _, record in ipairs(state.records) do
    local label, sections = texts_of(record)
    graph:add_node(record.id, label, "rect", sections)
    put(record.id, record.namespace)
  end
  for _, note in ipairs(state.notes) do
    if state.by_id[note.target] then
      -- On the left: the relations from a class to itself are on its right.
      graph:add_note(note.target --[[@as string]], "left", note.text)
    end
  end
  for index, note in ipairs(floating) do
    graph:add_node(NOTE_ID .. index, note.text, "rect")
    put(NOTE_ID .. index, note.namespace)
  end
  for index, relation in ipairs(state.relations) do
    if put_parent_first then
      put_parent_first(relation)
    end
    local from, to = relation.from.id, relation.to.id
    if relation.interface then
      local at_start = relation.interface == "from"
      local name, owner = at_start and relation.from or relation.to, at_start and to or from
      local id = INTERFACE_ID .. index
      local lines = Text.label_lines(name.text) --[[@as string[] ]]
      graph:add_node(id, with_generic(lines, name.generic), "circle")
      put(id, state.by_id[owner].namespace)
      from, to = at_start and id or from, at_start and to or id
    end
    graph:add_edge(from, to, {
      line = relation.line,
      head = relation.head,
      tail = relation.tail,
      label = relation.label,
      lnum = relation.lnum,
      head_label = relation.head_label,
      tail_label = relation.tail_label,
    })
    -- Looked at for each: the graph compares an edge with the others between its classes.
    local err = over_limit(state, "edges", #graph.edges, "relations")
    if err then
      return nil, err
    end
  end
  return graph
end

---Parse a class diagram.
---@param lines string[] the lines of the diagram, as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@param limits? table<string, integer> `edges`, `subgraphs` (namespaces), `notes` and `node_rows` (the lines
---of a note, the members and annotations of a class): the parse stops at one more; nil for no limits
---@return mermaid_text.Graph|nil graph
---@return mermaid_text.Error|nil err a short reason, with the line it is about when there is one
function M.parse(lines, measure, limits)
  ---@type mermaid_text.class.State|nil
  local state
  for lnum, line in ipairs(lines) do
    local raw = Blanks.strip(line)
    local text = Blanks.mask(raw)
    local pos = 1
    if not state and text ~= "" then
      local word = text:match("^[^%s;]+") or text
      if not Source.is_keyword(word, M.KEYWORDS) then
        return nil, errors.unknown_type(word, measure)
      end
      pos = #word + 1
      state = {
        text = "",
        raw = "",
        pos = 1,
        lnum = lnum,
        ended = false,
        lines = lines,
        measure = measure,
        limits = limits or {},
        direction = "TB",
        records = {},
        by_id = {},
        relations = {},
        notes = {},
        namespaces = {},
        names = {},
        namespace_by_id = {},
        open = {},
      }
    end
    if state then
      state.text, state.raw, state.pos, state.lnum = text, raw, pos, lnum
      -- Nothing may follow the keyword on its line.
      state.ended = pos > 1
      local ok, err = read_line(state)
      if not ok then
        return nil, err
      end
    end
  end
  if not state then
    return nil, errors.syntax("the diagram is empty")
  elseif state.body then
    return nil, errors.at_line(errors.syntax("the members of a class are not closed"), state.body.lnum)
  elseif #state.open > 0 then
    return nil, errors.at_line(errors.syntax("a namespace is not closed"), state.open[#state.open].lnum)
  elseif #state.records == 0 and #state.notes == 0 then
    return nil, errors.syntax("the diagram has no classes")
  end
  return build(state)
end

return M
