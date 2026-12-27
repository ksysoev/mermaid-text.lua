---@brief The parser of Mermaid C4 diagrams: the lines of a `C4Context`, `C4Container`, `C4Component`, `C4Dynamic` or
--- `C4Deployment` diagram in, a mermaid_text.Graph out. A statement is a macro with its arguments in brackets, as in
--- C4-PlantUML. An element (`Person`, `SystemDb`, …) is a node: its name and its type in the label, its description in
--- a compartment. A boundary or a deployment node is a subgraph, and a relation is an edge with its label and its
--- technology. The syntax is the one of Mermaid 13: keywords are case-sensitive, an argument is quoted, unquoted up to
--- a `,` or a `)`, or named (`$descr="text"`), and every macro is read in every one of the five diagrams.
---
--- As in Mermaid, an alias given again changes the element or the boundary that has it, a relation may come before what
--- it joins, and an alias that an element and a boundary share is the element in a relation. The relations of a
--- `C4Dynamic` diagram are numbered in the order they are written in, and the index of `RelIndex` is not looked at.
---
--- The direction in the name of a relation (`Rel_U`), styles, layout settings, sprites, tags and links are read and left
--- out. Errors are returned, not thrown.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Graph = require("mermaid_text.graph")
local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

---The words a C4 diagram may start with.
---@type string[]
M.KEYWORDS = { "C4Context", "C4Container", "C4Component", "C4Dynamic", "C4Deployment" }

---The cells a text wraps at: the widest a box is inside.
---@type integer
local TEXT_WIDTH = 40

---What a macro makes, and the names of its arguments in their order.
---@class mermaid_text.c4.Macro
---@field role "element"|"boundary"|"relation"
---@field slots string[]
---@field type string what the box or the border calls the type; empty for a relation
---@field mark? string an element's, above its name: `«person»`
---@field shape? mermaid_text.Shape
---@field back? boolean a relation drawn from its second end to its first
---@field both? boolean a relation with an arrow at both ends

---@type table<string, mermaid_text.c4.Macro>
local MACROS = {}

do
  local tail = { "sprite", "tags", "link" }
  ---@param ... string
  ---@return string[]
  local function slots(...)
    local names = { ... }
    for _, name in ipairs(tail) do
      names[#names + 1] = name
    end
    return names
  end

  local plain = slots("alias", "label", "descr")
  local technical = slots("alias", "label", "techn", "descr")
  for _, ext in ipairs({ "", "_Ext" }) do
    local outside = ext == "_Ext" and "«external»" or nil
    ---@param mark string
    ---@return string
    local function marked(mark)
      return outside and outside .. " " .. mark or mark
    end
    MACROS["Person" .. ext] = { role = "element", slots = plain, type = "Person", mark = marked("«person»") }
    for name, type_name in pairs({ System = "Software System", Container = "Container", Component = "Component" }) do
      local names = name == "System" and plain or technical
      MACROS[name .. ext] = { role = "element", slots = names, type = type_name, mark = outside }
      MACROS[name .. "Db" .. ext] =
        { role = "element", slots = names, type = type_name, mark = outside, shape = "cylinder" }
      MACROS[name .. "Queue" .. ext] = { role = "element", slots = names, type = type_name, mark = marked("«queue»") }
    end
  end

  MACROS.Boundary = { role = "boundary", slots = { "alias", "label", "type", "tags", "link" }, type = "system" }
  for name, type_name in pairs({ Enterprise = "ENTERPRISE", System = "SYSTEM", Container = "CONTAINER" }) do
    MACROS[name .. "_Boundary"] = { role = "boundary", slots = { "alias", "label", "tags", "link" }, type = type_name }
  end
  for _, name in ipairs({ "Deployment_Node", "Node", "Node_L", "Node_R" }) do
    MACROS[name] = { role = "boundary", slots = slots("alias", "label", "type", "descr"), type = "node" }
  end

  local ends = slots("from", "to", "label", "techn", "descr")
  for _, name in ipairs({ "", "_U", "_Up", "_D", "_Down", "_L", "_Left", "_R", "_Right" }) do
    MACROS["Rel" .. name] = { role = "relation", slots = ends, type = "" }
  end
  MACROS.Rel_Back = { role = "relation", slots = ends, type = "", back = true }
  MACROS.BiRel = { role = "relation", slots = ends, type = "", both = true }
  MACROS.RelIndex = { role = "relation", slots = slots("index", "from", "to", "label", "techn", "descr"), type = "" }
end

---Macros that only style the diagram, skipped to the end of the line. Mermaid does not know the last two, which are
---C4-PlantUML's.
---@type table<string, boolean>
local STYLE_MACROS = {
  UpdateElementStyle = true,
  UpdateRelStyle = true,
  UpdateLayoutConfig = true,
  AddElementTag = true,
  AddRelTag = true,
}

---The arguments whose text is drawn.
---@type table<string, boolean>
local TEXTS = { label = true, type = true, techn = true, descr = true }

---Statements of other types that only style the diagram or make it clickable, skipped too, and Mermaid's
---`accDescription`, which only C4 diagrams have.
---@type table<string, boolean>
local IGNORED = {
  accDescription = true,
  class = true,
  classDef = true,
  click = true,
  cssClass = true,
  link = true,
  links = true,
  linkStyle = true,
  style = true,
}

---@type table<string, mermaid_text.Direction>
local DIRECTIONS = { TB = "TB", BT = "BT", LR = "LR", RL = "RL" }

---An element or a boundary, as its macros say.
---@class mermaid_text.c4.Record
---@field id string its id in the graph
---@field macro mermaid_text.c4.Macro
---@field name string[]
---@field type string[] a boundary's; empty for none
---@field techn string[]
---@field descr string[]
---@field parent? mermaid_text.c4.Record the boundary it is in
---@field filled? boolean whether a boundary holds something

---@class mermaid_text.c4.Relation
---@field macro mermaid_text.c4.Macro
---@field from string the alias of what it leaves
---@field to string
---@field label string[]
---@field techn string[]
---@field lnum integer

---What the parser keeps while it reads.
---@class mermaid_text.c4.State
---@field text string the line being read, trimmed
---@field pos integer byte index of the next character to read
---@field lnum integer the line's number in the diagram, from 1
---@field lines string[] every line of the diagram
---@field measure mermaid_text.Measure
---@field limits table<string, integer> `edges`, `subgraphs` and `node_rows` stop the parse; none for no limit
---@field numbered boolean whether relations have numbers
---@field title? string empty for a `title` without a text
---@field direction mermaid_text.Direction
---@field directions { direction: mermaid_text.Direction, lnum: integer }[] those in boundaries
---@field records mermaid_text.c4.Record[] in the order they were first named
---@field by_id table<string, mermaid_text.c4.Record>
---@field relations mermaid_text.c4.Relation[]
---@field open { record: mermaid_text.c4.Record, lnum: integer }[] the boundaries being read
---@field pending? { record: mermaid_text.c4.Record, lnum: integer } a boundary whose `{` is not read yet

---@param state mermaid_text.c4.State
---@param message string
---@return nil
---@return mermaid_text.Error
local function fail(state, message)
  return nil, errors.at_line(errors.syntax(message), state.lnum)
end

---The error for text that is no syntax of C4 diagrams, from the position on.
---@param state mermaid_text.c4.State
---@return nil
---@return mermaid_text.Error
local function cannot_parse(state)
  local rest = Text.trim(state.text:sub(state.pos))
  return nil, errors.cannot_parse(rest ~= "" and rest or state.text, state.measure, state.lnum)
end

---Move after white space. A no-break space is one between arguments.
---@param state mermaid_text.c4.State
local function skip_spaces(state)
  local pos = state.pos
  repeat
    state.pos = pos
    pos = state.text:match("^%s+()", pos) or state.text:match("^" .. Text.NBSP .. "()", pos)
  until not pos
end

---Move after `pattern` when it is next, after white space.
---@param state mermaid_text.c4.State
---@param pattern string without captures
---@return boolean
local function accept(state, pattern)
  skip_spaces(state)
  local after = state.text:match("^" .. pattern .. "()", state.pos)
  state.pos = after or state.pos
  return after ~= nil
end

---Whether nothing but white space is left of the line.
---@param state mermaid_text.c4.State
---@return boolean
local function at_end(state)
  skip_spaces(state)
  return state.pos > #state.text
end

---The lines of a text. A written `\n` breaks a line too.
---@param raw? string
---@return string[] lines none for a blank text
local function lines_of(raw)
  return raw and Text.label_lines((Text.keep_nbsp(raw):gsub("\\n", "<br>"))) or {}
end

---The error for a quote that nothing on its line closes. Mermaid lets a quoted text go on over the lines below, up to
---one that starts with a macro.
---@param state mermaid_text.c4.State
---@return nil
---@return mermaid_text.Error
local function not_closed(state)
  for index = state.lnum + 1, #state.lines do
    local line = state.lines[index]
    local word = line:match("^%s*([%a_]+)%(")
    if word and (MACROS[word] or STYLE_MACROS[word]) then
      break
    elseif line:find('"', 1, true) then
      return nil, errors.not_supported("quoted texts of several lines are", state.lnum)
    end
  end
  return fail(state, "a quoted text is not closed")
end

---Read the quoted text whose first quote is before the position.
---@param state mermaid_text.c4.State
---@return string|nil text
---@return mermaid_text.Error|nil err
local function read_quoted(state)
  local quote = state.text:find('"', state.pos, true)
  if not quote then
    return not_closed(state)
  end
  local text = Text.trim(state.text:sub(state.pos, quote - 1))
  state.pos = quote + 1
  return text
end

---Read the arguments of a macro, from after its `(` to after its `)`. Empty ones count as in Mermaid: a blank before a
---comma or the `)` is one, and so are two commas next to each other, but a third comma only parts two arguments.
---@param state mermaid_text.c4.State
---@param slots string[] the names of the arguments that have none
---@return table<string, string>|nil values by the name of the argument
---@return mermaid_text.Error|integer count how many there are
local function read_arguments(state, slots)
  ---@type table<string, string>
  local values = {}
  local count = 0
  while true do
    local start = state.pos
    local after_comma = state.text:sub(start - 1, start - 1) == ","
    if accept(state, "%)") then
      if after_comma and state.pos > start + 1 then
        count = count + 1
        values[slots[count] or ""] = ""
      end
      return values, count
    end
    count = count + 1
    if state.pos > #state.text then
      return fail(state, "a macro has no `)`")
    elseif not accept(state, ",") then
      local name, value, err = slots[count], nil, nil
      local quoted = true
      if accept(state, '"') then
        value, err = read_quoted(state)
      elseif accept(state, "%$") then
        local key, after = state.text:match('^([%w_]+)%s*=%s*"()', state.pos)
        if not key then
          state.pos = state.pos - 1
          return cannot_parse(state)
        end
        name, state.pos = key, after
        value, err = read_quoted(state)
      else
        local after
        value, after = state.text:match("^([^,%)]*)()", state.pos)
        value, state.pos, quoted = Text.trim(value), after, false
      end
      if not value then
        return nil, err --[[@as mermaid_text.Error]]
      elseif quoted and TEXTS[name] and value:find("^`[^`]*`$") then
        -- Without the quotes the backticks are text.
        return nil, errors.not_supported("markdown strings are", state.lnum)
      end
      if name then
        values[name] = value
      end
      if not accept(state, ",") and not state.text:find("^%)", state.pos) then
        if state.pos > #state.text then
          return fail(state, "a macro has no `)`")
        end
        return cannot_parse(state)
      end
    else
      values[slots[count] or ""] = ""
      if state.pos == start + 1 and state.text:sub(state.pos, state.pos) == "," then
        state.pos = state.pos + 1
      end
    end
  end
end

---Whether `record` is `boundary` or in it.
---@param record? mermaid_text.c4.Record
---@param boundary mermaid_text.c4.Record
---@return boolean
local function within(record, boundary)
  while record do
    if record == boundary then
      return true
    end
    record = record.parent
  end
  return false
end

---Add an element or a boundary, or change the one that has its alias: its name and its place are the new ones, and so
---are the technology and the description, when the macro has them.
---@param state mermaid_text.c4.State
---@param macro mermaid_text.c4.Macro
---@param values table<string, string>
---@return mermaid_text.c4.Record
local function add_record(state, macro, values)
  local id = macro.role .. ":" .. (values.alias or "")
  local record = state.by_id[id]
  if not record then
    record = { id = id, macro = macro, name = {}, type = {}, techn = {}, descr = {} }
    state.by_id[id] = record
    state.records[#state.records + 1] = record
  end
  record.macro = macro
  record.name = lines_of(values.label)
  record.type = macro.role == "boundary" and lines_of(values.type or macro.type) or {}
  record.techn = values.techn and lines_of(values.techn) or record.techn
  record.descr = values.descr and lines_of(values.descr) or record.descr
  local open = state.open[#state.open]
  local parent = open and open.record
  -- A boundary with the alias of one it is in stays where it is.
  if not (parent and within(parent, record)) then
    record.parent = parent
  end
  return record
end

---Read a macro after its name.
---@param state mermaid_text.c4.State
---@param macro mermaid_text.c4.Macro
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_macro(state, macro)
  local start = state.pos
  state.pos = start + 1
  local values, count = read_arguments(state, macro.slots)
  if not values then
    return nil, count --[[@as mermaid_text.Error]]
  elseif count == 0 then
    state.pos = 1
    return cannot_parse(state)
  end
  accept(state, ":::[%w_%-]+")
  if macro.role ~= "relation" then
    local record = add_record(state, macro, values)
    if macro.role == "boundary" then
      state.pending = { record = record, lnum = state.lnum }
    end
    return true
  end
  -- As in Mermaid, a relation is left out when it has no argument for its label. An empty one will do.
  if count >= (macro.slots[1] == "index" and 4 or 3) then
    state.relations[#state.relations + 1] = {
      macro = macro,
      from = values.from or "",
      to = values.to or "",
      label = lines_of(values.label),
      techn = lines_of(values.techn),
      lnum = state.lnum,
    }
  end
  return true
end

---Skip a macro that only styles the diagram: to after its last `)`, or to the end of the line when it has none.
---@param state mermaid_text.c4.State
---@param pos integer of its `(`
local function skip_macro(state, pos)
  local depth = 0
  ---@type integer|nil
  local next_pos = pos
  while next_pos do
    local at = state.text:find('[%(%)"]', next_pos)
    local char = at and state.text:sub(at, at)
    if char == '"' then
      at = state.text:find('"', at + 1, true)
    elseif at then
      depth = depth + (char == "(" and 1 or -1)
      if depth == 0 then
        state.pos = at + 1
        return
      end
    end
    next_pos = at and at + 1
  end
  state.pos = #state.text + 1
end

---Read one statement that starts with a word.
---@param state mermaid_text.c4.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_statement(state)
  local text = state.text
  local word, after = text:match("^([%a_]+)()", state.pos)
  if not word then
    return cannot_parse(state)
  end
  if text:sub(after, after) == "(" then
    if STYLE_MACROS[word] then
      skip_macro(state, after)
      return true
    elseif MACROS[word] then
      state.pos = after
      return read_macro(state, MACROS[word])
    end
    return cannot_parse(state)
  end
  local start = state.pos
  state.pos = after
  skip_spaces(state)
  if state.pos == after and after <= #text then
    state.pos = start
    return cannot_parse(state)
  end
  if IGNORED[word] then
    state.pos = #text + 1
    return true
  elseif word == "title" then
    local raw = Text.trim(text:sub(state.pos))
    if raw:find('^"`[^`]*`"$') then
      return nil, errors.not_supported("markdown strings are", state.lnum)
    end
    state.title = table.concat(lines_of(raw), " ")
    state.pos = #text + 1
    return true
  elseif word == "direction" then
    local direction = DIRECTIONS[text:match("^(%u%u)%s*$", state.pos)]
    if direction then
      if #state.open > 0 then
        state.directions[#state.directions + 1] = { direction = direction, lnum = state.lnum }
      else
        state.direction = direction
      end
      state.pos = #text + 1
      return true
    end
  end
  state.pos = start
  return cannot_parse(state)
end

---Read a line after the one with the keyword. A `{` and a `}` may be on the line of another statement.
---@param state mermaid_text.c4.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_line(state)
  -- Whether a statement was read on the line: only a `}` may follow it.
  local ended = false
  while not at_end(state) do
    if state.pending then
      if not accept(state, "{") then
        return cannot_parse(state)
      end
      state.open[#state.open + 1] = state.pending
      state.pending = nil
      local most = state.limits.subgraphs
      if most and #state.open > most + 1 then
        -- All but the last hold another one.
        return nil, errors.too_large(("too large to draw (more than %d subgraphs)"):format(most))
      end
      ended = false
    elseif accept(state, "}") then
      if #state.open == 0 then
        return fail(state, "`}` without a boundary")
      end
      table.remove(state.open)
      ended = true
    elseif ended then
      return cannot_parse(state)
    else
      local ok, err = read_statement(state)
      if not ok then
        return nil, err
      end
      ended = true
    end
  end
  return true
end

---Add `more` to `lines`, wrapped.
---@param state mermaid_text.c4.State
---@param lines string[]
---@param more string[]
local function append(state, lines, more)
  for _, line in ipairs(Text.wrap(more, TEXT_WIDTH, state.measure)) do
    lines[#lines + 1] = line
  end
end

---The lines of `text` as one in square brackets.
---@param text string[]
---@param before? string what is before the text in the brackets
---@return string[] none when there is no text
local function bracketed(text, before)
  return #text > 0 and { "[" .. (before or "") .. table.concat(text, " ") .. "]" } or {}
end

---Add an element, or a boundary that holds nothing, to the graph as a box.
---@param state mermaid_text.c4.State
---@param graph mermaid_text.Graph
---@param record mermaid_text.c4.Record
---@return mermaid_text.Error|nil
local function add_box(state, graph, record)
  local macro = record.macro
  local label = { macro.mark }
  append(state, label, record.name)
  if macro.role == "boundary" then
    append(state, label, bracketed(record.type))
  elseif #record.techn > 0 then
    append(state, label, bracketed(record.techn, macro.type .. ": "))
  elseif macro.type ~= "Person" then
    -- A person has a mark that says so.
    append(state, label, bracketed({ macro.type }))
  end
  if #label == 0 then
    label[1] = " "
  end
  local rows = {}
  for _, line in ipairs(Text.wrap(record.descr, TEXT_WIDTH, state.measure)) do
    rows[#rows + 1] = { line }
  end
  -- Here, as the check of the graph counts the rows of the compartments only.
  if #label + #rows > (state.limits.node_rows or math.huge) then
    return errors.too_large(("too large to draw (%d rows in a node)"):format(#label + #rows))
  end
  graph:add_node(record.id, label, macro.shape, #rows > 0 and { { rows = rows } } or nil)
end

---Add the subgraph of a boundary, after those it is in.
---@param graph mermaid_text.Graph
---@param record mermaid_text.c4.Record
---@return mermaid_text.Subgraph
local function add_frame(graph, record)
  local frame = graph:subgraph(record.id)
  if not frame then
    local parent = record.parent and add_frame(graph, record.parent)
    -- One line on the border, which does not wrap.
    local title = table.concat(record.name, " ")
    local type_name = bracketed(record.type)[1]
    title = type_name and title ~= "" and title .. " " .. type_name or type_name or title
    frame = graph:add_subgraph(record.id, { title }, parent) --[[@as mermaid_text.Subgraph]]
  end
  return frame
end

---Add the relations to the graph, now that every alias is known.
---@param state mermaid_text.c4.State
---@param graph mermaid_text.Graph
---@return mermaid_text.Error|nil
local function add_relations(state, graph)
  for index, relation in ipairs(state.relations) do
    local ends = {}
    for at, alias in ipairs({ relation.from, relation.to }) do
      ends[at] = state.by_id["element:" .. alias] or state.by_id["boundary:" .. alias]
      if not ends[at] then
        local quoted = Text.clip(alias, state.measure)
        return errors.at_line(errors.syntax(('no element or boundary is named "%s"'):format(quoted)), relation.lnum)
      end
    end
    local from, to = ends[1], ends[2]
    if (graph:subgraph(from.id) and within(to, from)) or (graph:subgraph(to.id) and within(from, to)) then
      local what = from == to and "relations of a boundary with itself are"
        or "relations between a boundary and what is in it are"
      return errors.not_supported(what, relation.lnum)
    end
    if relation.macro.back then
      from, to = to, from
    end
    local texts = relation.label
    if state.numbered then
      texts[1] = texts[1] and ("%d: %s"):format(index, texts[1]) or ("%d:"):format(index)
    end
    local label = {}
    append(state, label, texts)
    append(state, label, bracketed(relation.techn))
    graph:add_edge(from.id, to.id, {
      head = "arrow",
      tail = relation.macro.both and "arrow" or nil,
      label = #label > 0 and label or nil,
      lnum = relation.lnum,
    })
    -- Looked at for each: the graph compares an edge with the others between its nodes.
    local most = state.limits.edges
    if most and #graph.edges > most then
      return errors.too_large(("too large to draw (more than %d relations)"):format(most))
    end
  end
end

---The graph of what was read.
---@param state mermaid_text.c4.State
---@return mermaid_text.Graph|nil
---@return mermaid_text.Error|nil err
local function build(state)
  for _, inner in ipairs(state.directions) do
    if inner.direction ~= state.direction then
      return nil, errors.not_supported("a direction of its own in a boundary is", inner.lnum)
    end
  end
  for _, record in ipairs(state.records) do
    if record.parent then
      record.parent.filled = true
    end
  end
  local frames = 0
  for _, record in ipairs(state.records) do
    frames = frames + (record.filled and 1 or 0)
  end
  local most = state.limits.subgraphs
  if most and frames > most then
    -- Before they are added, as each looks for the one it is in.
    return nil, errors.too_large(("too large to draw (more than %d subgraphs)"):format(most))
  end
  local graph = Graph.new(state.direction)
  for _, record in ipairs(state.records) do
    if record.filled then
      add_frame(graph, record)
    else
      local err = add_box(state, graph, record)
      if err then
        return nil, err
      end
      if record.parent then
        graph:add_member(add_frame(graph, record.parent), record.id)
      end
    end
  end
  local err = add_relations(state, graph)
  if err then
    return nil, err
  end
  return graph
end

---Parse a C4 diagram.
---@param lines string[] the lines of the diagram, as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@param limits? table<string, integer> `edges`, `subgraphs` and `node_rows`: the parse stops at one more; nil for no
---limits
---@return mermaid_text.Graph|nil graph
---@return mermaid_text.Error|string|nil title the text of the `title` statement, empty when it has none, or nil without
---the statement; without a graph the error, a short reason with the line it is about when there is one
function M.parse(lines, measure, limits)
  ---@type mermaid_text.c4.State|nil
  local state
  for lnum, line in ipairs(lines) do
    -- A no-break space is white space to Mermaid. In a text it stays, as the text does not wrap there.
    local text = Text.trim(line)
    if state then
      state.text, state.pos, state.lnum = text, 1, lnum
      local ok, err = read_line(state)
      if not ok then
        return nil, err
      end
    elseif text ~= "" then
      local word = text:match("^[^%s;]+") or text
      if not Source.is_keyword(word, M.KEYWORDS) then
        return nil, errors.unknown_type(word, measure)
      end
      state = {
        text = text,
        pos = #word + 1,
        lnum = lnum,
        lines = lines,
        measure = measure,
        limits = limits or {},
        numbered = Source.is_keyword(word, { "C4Dynamic" }),
        direction = "TB",
        directions = {},
        records = {},
        by_id = {},
        relations = {},
        open = {},
      }
      if not at_end(state) then
        return cannot_parse(state)
      end
    end
  end
  if not state then
    return nil, errors.syntax("the diagram is empty")
  end
  local open = state.pending or state.open[#state.open]
  if open then
    local message = state.pending and "a boundary has no `{`" or "a boundary is not closed"
    return nil, errors.at_line(errors.syntax(message), open.lnum)
  elseif #state.records == 0 then
    return nil, errors.syntax("the diagram has no elements")
  end
  local graph, err = build(state)
  if not graph then
    return nil, err
  end
  return graph, state.title
end

return M
