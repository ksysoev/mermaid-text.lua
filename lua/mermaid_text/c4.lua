---@brief The parser of Mermaid C4 diagrams: the lines of a `C4Context`, `C4Container`, `C4Component`, `C4Dynamic` or
--- `C4Deployment` diagram in, a mermaid_text.Graph out (lua/mermaid_text/c4_graph.lua). `c4-beta` diagrams have a parser
--- of their own (lua/mermaid_text/c4_beta.lua). A statement is a macro with its arguments in brackets, as in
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

local Blanks = require("mermaid_text.blanks")
local C4Graph = require("mermaid_text.c4_graph")
local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local M = {}

---The words a C4 diagram may start with.
---@type string[]
M.KEYWORDS = { "C4Context", "C4Container", "C4Component", "C4Dynamic", "C4Deployment" }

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

---The arguments that name an element or a boundary: the same one with any blank in the name.
---@type table<string, boolean>
local NAMES = { alias = true, from = true, to = true }

---The arguments that are shown in brackets, which a blank text has none of.
---@type table<string, boolean>
local BRACKETED = { techn = true, type = true }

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
---@class mermaid_text.c4.Record: mermaid_text.c4.Element
---@field techn string[]
---@field parent? mermaid_text.c4.Record the boundary it is in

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
  local rest = Blanks.strip(state.text:sub(state.pos))
  return nil, errors.cannot_parse(rest ~= "" and rest or state.text, state.measure, state.lnum)
end

---Move after white space.
---@param state mermaid_text.c4.State
local function skip_spaces(state)
  state.pos = Blanks.skip(state.text, state.pos)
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

---The error for a quote that nothing on its line closes. Mermaid lets a quoted text go on over the lines below, up to
---one that starts with a macro.
---@param state mermaid_text.c4.State
---@return nil
---@return mermaid_text.Error
local function not_closed(state)
  for index = state.lnum + 1, #state.lines do
    local line = state.lines[index]
    local word = Blanks.mask(line):match("^%s*([%a_]+)%(")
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
  local text = util.trim(state.text:sub(state.pos, quote - 1))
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
        local key, after = state.text:match("^([%w_]+)()", state.pos)
        after = key and state.text:match("^=()", (Blanks.skip(state.text, after)))
        after = after and state.text:match('^"()', (Blanks.skip(state.text, after)))
        if not after then
          state.pos = state.pos - 1
          return cannot_parse(state)
        end
        name, state.pos = key, after
        value, err = read_quoted(state)
      else
        local after
        value, after = state.text:match("^([^,%)]*)()", state.pos)
        value = Blanks.strip(value)
        state.pos, quoted = after, false
      end
      if not value then
        return nil, err --[[@as mermaid_text.Error]]
      elseif quoted and TEXTS[name] and value:find("^`[^`]*`$") then
        -- Without the quotes the backticks are text.
        return nil, errors.not_supported("markdown strings are", state.lnum)
      end
      value = BRACKETED[name] and Blanks.strip(value) == "" and "" or Text.without_blank_lines(value)
      if name then
        values[name] = NAMES[name] and Blanks.strip(Blanks.spaced(value)) or value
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
    record = { id = id, name = {}, techn = {}, descr = {} }
    state.by_id[id] = record
    state.records[#state.records + 1] = record
  end
  record.name = C4Graph.lines_of(values.label)
  record.techn = values.techn and C4Graph.lines_of(values.techn) or record.techn
  record.descr = values.descr and C4Graph.lines_of(values.descr) or record.descr
  record.mark, record.shape = macro.mark, macro.shape
  if macro.role == "boundary" then
    record.type = C4Graph.bracketed(C4Graph.lines_of(values.type or macro.type))
  else
    -- A person has a mark that says so.
    record.type = C4Graph.bracketed(record.techn, macro.type .. ": ")
      or (macro.type ~= "Person" and C4Graph.bracketed({ macro.type }) or nil)
  end
  local open = state.open[#state.open]
  local parent = open and open.record
  -- A boundary with the alias of one it is in stays where it is.
  if not (parent and C4Graph.within(parent, record)) then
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
      from = values.from or "",
      to = values.to or "",
      back = macro.back,
      head = "arrow",
      tail = macro.both and "arrow" or nil,
      number = state.numbered and tostring(#state.relations + 1) or nil,
      label = C4Graph.lines_of(values.label),
      techn = C4Graph.lines_of(values.techn),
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
    local raw = Blanks.strip(text:sub(state.pos))
    if raw:find('^"`[^`]*`"$') then
      return nil, errors.not_supported("markdown strings are", state.lnum)
    end
    state.title = table.concat(C4Graph.lines_of(raw), " ")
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
        return nil, C4Graph.too_many_frames(most)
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
  return C4Graph.build({
    direction = state.direction,
    elements = state.records,
    relations = state.relations,
    find = function(alias)
      return state.by_id["element:" .. alias] or state.by_id["boundary:" .. alias]
    end,
  }, state.measure, state.limits)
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
    local text = Blanks.strip(line)
    if state then
      state.text, state.pos, state.lnum = text, 1, lnum
      local ok, err = read_line(state)
      if not ok then
        return nil, err
      end
    elseif text ~= "" then
      local word = Blanks.mask(text):match("^[^%s;]+") or text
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
