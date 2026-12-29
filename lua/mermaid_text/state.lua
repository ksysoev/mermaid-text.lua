---@brief The parser of Mermaid state diagrams: the lines of a `stateDiagram-v2` or `stateDiagram` in, a
--- mermaid_text.Graph out. It reads the part of the syntax this package draws: states (`id`,
--- `id : text`, `state "text" as id`), transitions with or without text, `[*]` as the start or the end of
--- the scope it is in, composite states (`state id { … }`, nested) and their regions (`--`),
--- `<<choice>>`, `<<fork>>` and `<<join>>`, notes on one line or several, and `direction`. Keywords are read in
--- any case and statements need nothing between them, as in Mermaid. Styles, classes and click actions are read
--- and left out, and so is what draws nothing in Mermaid either: `state id` alone, floating notes, `scale` and
--- `hide empty description`. What draws nothing in any type, such as `%%` comments, is taken out before
--- (lua/mermaid_text/source.lua). Anything else is an error that names the line and the construct, never a
--- guess. Errors are returned, not thrown.
---
--- The statements are read into records first, and the graph is made of those at the end: a state may be
--- named before the line that makes it a composite state, or puts it in one. A state is in the last
--- composite state that names it; one that is named in a composite state stays there when it is
--- named outside of any, as in Mermaid. A composite state without states in it is a plain one, and so is a
--- region without states none.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Blanks = require("mermaid_text.blanks")
local Directions = require("mermaid_text.directions")
local Graph = require("mermaid_text.graph")
local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local M = {}

---The words a state diagram may start with.
---@type string[]
M.KEYWORDS = { "stateDiagram-v2", "stateDiagram" }

---@type table<string, mermaid_text.Direction>
local DIRECTIONS = { tb = "TB", bt = "BT", lr = "LR", rl = "RL" }

---What a state is: a plain or a composite one, a choice, a fork or a join (a bar), or the start or the end of
---its scope.
---@alias mermaid_text.state.Kind "state"|"composite"|"choice"|"bar"|"start"|"end"

---The kinds that `<<…>>` after a state's name gives it.
---@type table<string, mermaid_text.state.Kind>
local STEREOTYPES = { choice = "choice", fork = "bar", join = "bar" }

---@type table<mermaid_text.state.Kind, mermaid_text.Shape>
local SHAPES =
  { state = "round", composite = "round", choice = "rhombus", bar = "bar", start = "start", ["end"] = "end" }

---Statements that only style the diagram or make it clickable, in lower case: skipped to the end of
---their line.
---@type table<string, boolean>
local IGNORED = { classdef = true, class = true, style = true, click = true }

---The id of the start or the end of a scope.
local EDGE_STATE = "[*]"
-- The characters of a state's id. After `state` it may have dashes too.
local ID = '^([^%s:%-{};"]+)()'
local DECLARED_ID = '^([^%s:{};"<%[]+)()'

---What the statements say about a state.
---@class mermaid_text.state.Record
---@field id string
---@field kind mermaid_text.state.Kind
---@field descriptions string[][] the lines of each of its descriptions
---@field described? integer the line of the first of them
---@field notes { side: "left"|"right", text: string[], lnum: integer }[]
---@field scope mermaid_text.state.Scope the scope it is in
---@field regions mermaid_text.state.Scope[] of a composite state: its regions, one when it has no `--`

---Where statements are: the diagram, or a region of a composite state.
---@class mermaid_text.state.Scope
---@field name string unique
---@field owner? mermaid_text.state.Record the composite state it is a region of; nil for the diagram
---@field states integer how many states it has in the end

---@class mermaid_text.state.Transition
---@field from mermaid_text.state.Record
---@field to mermaid_text.state.Record
---@field label? string[]
---@field lnum integer

---What the parser keeps while it reads.
---@class mermaid_text.state.State
---@field text string the line being read, trimmed, with plain spaces for its other blanks: what the syntax is matched in
---@field raw string the same as it is written, as long as `text`: what the labels are cut out of
---@field lower string `text` in lower case
---@field pos integer byte index of the next character to read
---@field lnum integer the line's number in the diagram, from 1
---@field measure mermaid_text.Measure what cuts the text an error quotes
---@field limits table<string, integer> `edges`, `subgraphs` and `notes` stop the reading; none for no limit
---@field records mermaid_text.state.Record[] in the order the states were first named
---@field by_id table<string, mermaid_text.state.Record>
---@field transitions mermaid_text.state.Transition[]
---@field scope mermaid_text.state.Scope the one being read
---@field open { scope: mermaid_text.state.Scope, id: string, lnum: integer, continued?: mermaid_text.state.Scope }[] the composite states being read, each with the scope around it and the region that an earlier part of the state began
---@field pending? string the id of a `state id` that ended its line: a `{` may follow
---@field directions mermaid_text.directions.Statement[] those in composite states, by region
---@field direction mermaid_text.Direction the diagram's
---@field note? { record: mermaid_text.state.Record, side: "left"|"right", text: string[], lnum: integer } the note whose lines are being read
---@field frames integer the composite states and regions read
---@field notes integer the notes read
---@field left_out table<integer, boolean> the lines that are no part of a note, by their number

---@param state mermaid_text.state.State
---@param message string
---@return nil
---@return mermaid_text.Error
local function fail(state, message)
  return nil, errors.at_line(errors.syntax(message), state.lnum)
end

---@param state mermaid_text.state.State
---@param what string the construct, with its verb: "history states are"
---@return nil
---@return mermaid_text.Error
local function unsupported(state, what)
  return nil, errors.not_supported(what, state.lnum)
end

---The error for text that is no syntax of state diagrams, from the position on.
---@param state mermaid_text.state.State
---@return nil
---@return mermaid_text.Error
local function cannot_parse(state)
  return nil, errors.cannot_parse(state.raw:sub(state.pos), state.measure, state.lnum)
end

---@param state mermaid_text.state.State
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

---@param state mermaid_text.state.State
local function skip_spaces(state)
  state.pos = state.text:match("^%s*()", state.pos)
end

---Move after `pattern` when it is next, in any case and after white space.
---@param state mermaid_text.state.State
---@param pattern string in lower case, without captures
---@return boolean
local function accept(state, pattern)
  local after = state.lower:match("^%s*" .. pattern .. "()", state.pos)
  state.pos = after or state.pos
  return after ~= nil
end

---Read a text after its `:`: to the end of the line, or to a `;` that ends no entity code.
---@param state mermaid_text.state.State
---@return string
local function read_rest(state)
  local text, from = state.text, state.pos
  local stop = text:find(";", from, true)
  while stop do
    local start = stop - 1
    while start >= from and text:find("^%w", start) do
      start = start - 1
    end
    if start < from or start == stop - 1 or text:sub(start, start) ~= "#" then
      break
    end
    stop = text:find(";", stop + 1, true)
  end
  state.pos = stop or #text + 1
  return (Blanks.strip(state.raw:sub(from, state.pos - 1)))
end

---The lines of `raw`, in which a written `\n` breaks a line too.
---@param state mermaid_text.state.State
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

---Whether `scope` is in the composite state `record`, at any depth.
---@param scope mermaid_text.state.Scope
---@param record mermaid_text.state.Record
---@return boolean
local function inside(scope, record)
  while scope.owner do
    if scope.owner == record then
      return true
    end
    scope = scope.owner.scope
  end
  return false
end

---The record of the state `id`, made when it is new, now that a statement of the current scope names it: it
---is in that scope from now on, unless that is the diagram or a part of the state itself.
---@param state mermaid_text.state.State
---@param id string
---@param kind? mermaid_text.state.Kind of a new one; default "state"
---@return mermaid_text.state.Record
local function name_state(state, id, kind)
  local record = state.by_id[id]
  if not record then
    record = { id = id, kind = kind or "state", descriptions = {}, notes = {}, scope = state.scope, regions = {} }
    state.by_id[id] = record
    state.records[#state.records + 1] = record
  elseif state.scope.owner and not inside(state.scope, record) then
    record.scope = state.scope
  end
  return record
end

---Make `record`, a plain state so far, one of `kind`.
---@param state mermaid_text.state.State
---@param record mermaid_text.state.Record
---@param kind mermaid_text.state.Kind
---@return boolean|nil ok nil when it is of another kind already
---@return mermaid_text.Error|nil err
local function set_kind(state, record, kind)
  if record.kind ~= "state" and record.kind ~= kind then
    local message = ('"%s" names two kinds of states'):format(Text.clip(record.id, state.measure))
    return nil, errors.at_line(errors.unsupported(message), state.lnum)
  end
  record.kind = kind
  return true
end

---Skip a class after a state (`A:::name`). Its name may have dashes, but not those of an arrow after it.
---@param state mermaid_text.state.State
local function skip_class(state)
  local text = state.text
  local after = text:match("^%s*:::%s*[^%s:%-{};]+()", state.pos)
  while after do
    state.pos = after
    after = text:match("^%-+[^%s:%-{};>]+()", after)
  end
end

---Read a state's id, or `[*]`, with the class after it, at the position.
---@param state mermaid_text.state.State
---@param mark "start"|"end" what `[*]` is there
---@return mermaid_text.state.Record|nil
---@return mermaid_text.Error|nil err
local function read_state(state, mark)
  local text = state.text
  if text:sub(state.pos, state.pos + #EDGE_STATE - 1) == EDGE_STATE then
    state.pos = state.pos + #EDGE_STATE
    skip_class(state)
    -- No id has a `:`.
    return name_state(state, EDGE_STATE .. ":" .. mark .. ":" .. state.scope.name, mark)
  end
  local id, after = text:match(ID, state.pos)
  if not id or id:sub(1, 1) == "<" then
    return cannot_parse(state)
  end
  if id:find("%[[Hh]%*?%]$") then
    return unsupported(state, "history states are")
  elseif id:sub(-1) == "@" and text:sub(after, after) == "{" then
    return unsupported(state, "collapsed views are")
  end
  state.pos = after
  skip_class(state)
  return name_state(state, id)
end

---Read `: text` at the position, if it is there.
---@param state mermaid_text.state.State
---@param note? boolean whether it is the text of a note, which wraps
---@return string[]|false|nil lines false when there is none, nil on an error
---@return mermaid_text.Error|nil err
local function read_text(state, note)
  local after = state.text:match("^%s*:()", state.pos)
  if not after or state.text:sub(after, after) == ":" then
    return false
  end
  local start = state.pos
  state.pos = after
  local raw = read_rest(state)
  if raw == "" then
    state.pos = start
    skip_spaces(state)
    return cannot_parse(state)
  end
  return read_lines(state, note and Text.keep_nbsp(raw) or raw)
end

---@param state mermaid_text.state.State
---@param record mermaid_text.state.Record
---@param lines string[]
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function describe(state, record, lines)
  if record.kind == "start" or record.kind == "end" then
    return unsupported(state, "descriptions of `[*]` are")
  end
  record.descriptions[#record.descriptions + 1] = lines
  record.described = record.described or state.lnum
  return true
end

---Add a region to the composite state `record`, and read it from now on.
---@param state mermaid_text.state.State
---@param record mermaid_text.state.Record
local function open_region(state, record)
  local name = ("%s:%d"):format(record.id, #record.regions + 1)
  local region = { name = name, owner = record, states = 0 }
  record.regions[#record.regions + 1] = region
  state.scope = region
end

---Count `more` composite states or regions.
---@param state mermaid_text.state.State
---@param more integer
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function count_frames(state, more)
  state.frames = state.frames + more
  local err = over_limit(state, "subgraphs", state.frames, "composite states and regions")
  return not err or nil, err
end

---Read the statements after the `{` of the composite state `id`.
---@param state mermaid_text.state.State
---@param id string
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function open_composite(state, id)
  local record = name_state(state, id)
  local ok, err = set_kind(state, record, "composite")
  if ok then
    ok, err = count_frames(state, 1)
  end
  if not ok then
    return nil, err
  end
  local continued = record.regions[#record.regions]
  state.open[#state.open + 1] = { scope = state.scope, id = id, lnum = state.lnum, continued = continued }
  if continued then
    state.scope = continued
  else
    open_region(state, record)
  end
  return true
end

---Read what is after `state`.
---@param state mermaid_text.state.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_declaration(state)
  skip_spaces(state)
  local text = state.text
  ---@type string[]|false|nil
  local title = false
  local err
  local quoted, after = state.raw:match('^"([^"]*)"()', state.pos)
  if quoted then
    title, err = read_lines(state, quoted, true)
    if title == nil then
      return nil, err
    end
    local start = state.pos
    state.pos = after
    if not accept(state, "as%s+") then
      state.pos = start
      return cannot_parse(state)
    end
  end
  if text:find("^[^%s{]*%[[Hh]%*?%]", state.pos) then
    return unsupported(state, "history states are")
  end
  local id
  id, after = text:match(DECLARED_ID, state.pos)
  if not id then
    return cannot_parse(state)
  end
  state.pos = after
  skip_class(state)
  local stereotype
  stereotype, after = state.lower:match("^%s*<<([^<>]*)>>()", state.pos)
  if not stereotype then
    stereotype, after = state.lower:match("^%s*%[%[([^%[%]]*)%]%]()", state.pos)
  end
  local lines
  if stereotype then
    stereotype = util.trim(stereotype)
    local kind = STEREOTYPES[stereotype]
    if not kind then
      return unsupported(state, ("`<<%s>>` states are"):format(Text.clip(stereotype, state.measure)))
    end
    state.pos = after
    local ok
    ok, err = set_kind(state, name_state(state, id), kind)
    if not ok then
      return nil, err
    end
  else
    lines, err = read_text(state)
    if lines == nil then
      return nil, err
    end
  end
  for _, each in ipairs({ title or {}, lines or {} }) do
    if #each > 0 then
      local ok
      ok, err = describe(state, name_state(state, id), each)
      if not ok then
        return nil, err
      end
    end
  end
  if quoted then
    name_state(state, id)
  end
  if accept(state, "{") then
    return open_composite(state, id)
  end
  skip_spaces(state)
  if state.pos > #text then
    state.pending = id
  elseif not text:find("^[;}#]", state.pos) then
    return cannot_parse(state)
  end
  return true
end

---Put a note beside a state, its text wrapped.
---@param state mermaid_text.state.State
---@param record mermaid_text.state.Record
---@param side "left"|"right"
---@param lines string[]|false false for a blank note
---@param lnum integer
local function add_note(state, record, side, lines, lnum)
  local text = Text.wrap(lines or { "" }, Text.NOTE_WIDTH, state.measure)
  table.insert(record.notes, { side = side, text = text, lnum = lnum })
end

---Read what is after `note`: a note on one line, the first line of a longer one, or a floating note, which is
---not drawn in Mermaid either.
---@param state mermaid_text.state.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_note(state)
  local floating = state.lower:match('^%s*"[^"]*"%s*as%s+[^;]+()', state.pos)
  if floating then
    state.pos = floating
    return true
  end
  ---@type "left"|"right"|nil
  local side = accept(state, "left%s+of%s+") and "left" or accept(state, "right%s+of%s+") and "right" or nil
  if not side then
    skip_spaces(state)
    return cannot_parse(state)
  end
  local record, err = read_state(state, "start")
  if not record then
    return nil, err
  end
  state.notes = state.notes + 1
  local limit_err = over_limit(state, "notes", state.notes, "notes")
  if limit_err then
    return nil, limit_err
  end
  -- With nothing after its colon, a note goes on over the lines below, as one without a colon.
  if state.text:find("^%s*:%s*$", state.pos) then
    state.pos = #state.text + 1
  elseif state.text:find("^%s*:", state.pos) then
    local lines
    lines, err = read_text(state, true)
    if lines == nil then
      return nil, err
    end
    add_note(state, record, side, lines, state.lnum)
    return true
  end
  state.note = { record = record, side = side, text = {}, lnum = state.lnum }
  local first = Blanks.strip(state.raw:sub(state.pos))
  if first ~= "" then
    state.note.text[1] = first
  end
  state.pos = #state.text + 1
  return true
end

---Read a line of the note that is being read, or its `end note`.
---@param state mermaid_text.state.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_note_line(state)
  if state.left_out[state.lnum] then
    -- Nothing of it is left to read.
    state.pos = #state.text + 1
    return true
  end
  local note = state.note --[[@as { record: mermaid_text.state.Record, side: "left"|"right", text: string[], lnum: integer }]]
  if not accept(state, "end%s+note%f[^%w_]") then
    note.text[#note.text + 1] = state.raw
    state.pos = #state.text + 1
    return true
  end
  state.note = nil
  -- Without the blank lines around the text.
  while note.text[#note.text] == "" do
    note.text[#note.text] = nil
  end
  while note.text[1] == "" do
    table.remove(note.text, 1)
  end
  local lines, err = read_lines(state, Text.keep_nbsp(table.concat(note.text, "<br>")))
  if lines == nil then
    return nil, err
  end
  add_note(state, note.record, note.side, lines, note.lnum)
  return true
end

---Read a state or a transition at the position.
---@param state mermaid_text.state.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_transition(state)
  local from, err = read_state(state, "start")
  if not from then
    return nil, err
  end
  local lines
  if not accept(state, "%-%->") then
    lines, err = read_text(state)
    if lines then
      return describe(state, from, lines)
    end
    return lines == false or nil, err
  end
  skip_spaces(state)
  if state.pos > #state.text then
    return fail(state, "a transition has no state after it")
  end
  local to
  to, err = read_state(state, "end")
  if not to then
    return nil, err
  end
  lines, err = read_text(state)
  if lines == nil then
    return nil, err
  end
  state.transitions[#state.transitions + 1] = { from = from, to = to, label = lines or nil, lnum = state.lnum }
  return true
end

---Keep the `direction` of a region of a composite state. As in Mermaid, one in a later part of a state that is opened
---again does not count for a region that an earlier part began, also when that part has none.
---@param state mermaid_text.state.State
---@param direction mermaid_text.Direction
local function read_direction(state, direction)
  if state.open[#state.open].continued ~= state.scope then
    table.insert(state.directions, { scope = state.scope, direction = direction, lnum = state.lnum })
  end
end

---Read the statement of the keyword `word` before the position, if it is one.
---@param state mermaid_text.state.State
---@param word string in lower case
---@return boolean|nil read false for a state of that name; nil on an error
---@return mermaid_text.Error|nil err
local function read_keyword(state, word)
  local start = state.pos
  state.pos = start + #word
  if IGNORED[word] then
    state.pos = #state.text + 1
    return true
  elseif word == "state" then
    return read_declaration(state)
  elseif word == "note" then
    return read_note(state)
  elseif word == "direction" then
    local name, after = state.lower:match("^%s+(%a+)()", state.pos)
    if not DIRECTIONS[name] then
      state.pos = start
      return cannot_parse(state)
    end
    state.pos = after
    if state.scope.owner then
      read_direction(state, DIRECTIONS[name])
    else
      state.direction = DIRECTIONS[name]
    end
    return true
  elseif word == "mermaid" and state.text:sub(-1) == "{" then
    return unsupported(state, "embedded diagrams are")
  elseif word == "hide" and accept(state, "empty%s+description") then
    return true
  elseif word == "scale" and accept(state, "%d+%s+width") then
    return true
  end
  state.pos = start
  return false
end

---Read the statement at the position, which is not the end of the line.
---@param state mermaid_text.state.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_statement(state)
  local text, pos = state.text, state.pos
  local char = text:sub(pos, pos)
  local pending = state.pending
  state.pending = nil
  if char == "{" and pending then
    state.pos = pos + 1
    return open_composite(state, pending)
  elseif char == "}" then
    local open = table.remove(state.open)
    if not open then
      return fail(state, "`}` without a composite state")
    end
    state.scope = open.scope
    state.pos = pos + 1
    return true
  elseif char == "#" then
    -- A comment, as in Mermaid.
    state.pos = #text + 1
    return true
  elseif state.lower:find("^end%s+note%f[^%w_]", pos) then
    return fail(state, "`end note` without a note of several lines")
  elseif text:find("^%-%-[^%->]", pos) or text:find("^%-%-$", pos) then
    local owner = state.scope.owner
    if not owner then
      return fail(state, "`--` is not in a composite state")
    end
    -- The first one makes two regions.
    local ok, err = count_frames(state, #owner.regions == 1 and 2 or 1)
    if not ok then
      return nil, err
    end
    open_region(state, owner)
    state.pos = pos + 2
    return true
  end
  local word, after = state.lower:match("^(%a+)()", pos)
  -- A keyword has white space after it. Before a `:` or an arrow it is the name of a state.
  if word and text:find("^%s", after) and not text:find("^%s*:", after) and not text:find("^%s*%-%->", after) then
    local read, err = read_keyword(state, word)
    if read ~= false then
      return read, err
    end
  end
  return read_transition(state)
end

---Read the line of the state from the position on.
---@param state mermaid_text.state.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_line(state)
  if state.note then
    local ok, err = read_note_line(state)
    if not ok then
      return nil, err
    end
  end
  while true do
    state.pos = state.text:match("^[%s;]*()", state.pos)
    if state.pos > #state.text then
      return true
    end
    local ok, err = read_statement(state)
    if not ok then
      return nil, err
    end
  end
end

---The regions of `record` that have states: none for a state that is not drawn as a frame.
---@param record mermaid_text.state.Record
---@return mermaid_text.state.Scope[]
local function drawn_regions(record)
  return util.filter(record.regions, function(region)
    return region.states > 0
  end)
end

---The lines of all descriptions of `record`, its id when it has none.
---@param record mermaid_text.state.Record
---@return string[]
local function title_of(record)
  local title = {}
  for _, lines in ipairs(record.descriptions) do
    util.extend(title, lines)
  end
  return #title > 0 and title or { record.id }
end

---Add the composite states with states in them to `graph`, each after the one it is in, with their regions.
---@param state mermaid_text.state.State
---@param graph mermaid_text.Graph
---@return table<mermaid_text.state.Scope, mermaid_text.Subgraph> subgraphs of each region with states
local function add_frames(state, graph)
  ---@type table<mermaid_text.state.Scope, mermaid_text.Subgraph>
  local subgraphs = {}
  ---@param record mermaid_text.state.Record
  local function add(record)
    local regions = drawn_regions(record)
    if #regions == 0 or subgraphs[regions[1]] then
      return
    end
    if record.scope.owner then
      add(record.scope.owner)
    end
    -- No two records have one id, and the name of a region is no id.
    local subgraph = assert(graph:add_subgraph(record.id, title_of(record), subgraphs[record.scope]))
    for _, region in ipairs(regions) do
      subgraphs[region] = #regions == 1 and subgraph or assert(graph:add_region(region.name, subgraph))
    end
  end
  for _, record in ipairs(state.records) do
    add(record)
  end
  return subgraphs
end

---The label and the compartments of a state that is a node.
---@param record mermaid_text.state.Record
---@return string[] label
---@return mermaid_text.Section[]|nil sections
local function texts_of(record)
  if record.kind == "start" or record.kind == "end" or record.kind == "bar" then
    return {}, nil
  elseif record.kind == "choice" and #record.descriptions == 0 then
    -- Mermaid does not show its id. A blank one: its two points are then around a middle.
    return { " " }, nil
  end
  if #record.descriptions < 2 then
    return title_of(record), nil
  end
  ---@type string[][]
  local rows = {}
  for index = 2, #record.descriptions do
    for _, line in ipairs(record.descriptions[index]) do
      rows[#rows + 1] = { line }
    end
  end
  return record.descriptions[1], { { rows = rows } }
end

---Give the frames and regions in `subgraphs` the directions of their own. As in Mermaid, a composite state without a
---`direction` runs from top to bottom, whatever is around it. One with several regions is a scope around these: a
---`direction` in them is theirs. The line to a note is a link too, but it crosses no frame: a note is in the scope of
---its state, also when it is written elsewhere.
---@param state mermaid_text.state.State
---@param subgraphs table<mermaid_text.state.Scope, mermaid_text.Subgraph>
local function apply_directions(state, subgraphs)
  ---@type mermaid_text.directions.Link[]
  local links = {}
  for index, transition in ipairs(state.transitions) do
    links[index] = { from = transition.from.scope, to = transition.to.scope }
  end
  -- What each composite state is as a scope: its region, or the state itself when it has several.
  ---@type table<mermaid_text.state.Scope|mermaid_text.state.Record, mermaid_text.Subgraph>
  local drawn = {}
  ---@type mermaid_text.directions.Choice[]
  local choices = {}
  for _, record in ipairs(state.records) do
    local regions = drawn_regions(record)
    for _, region in ipairs(regions) do
      drawn[region] = subgraphs[region]
    end
    if #regions > 0 then
      local scope = #regions == 1 and regions[1] or record
      drawn[scope] = drawn[scope] or subgraphs[regions[1]].parent
      choices[#choices + 1] = { scope = scope, direction = "TB" }
    end
  end
  -- The statements last: they count instead of the default.
  util.extend(choices, state.directions)
  local changes = Directions.changes(choices, state.direction, links, function(scope)
    local owner = scope.owner
    if not owner then
      -- A composite state, or the diagram.
      return scope.scope
    end
    return drawn[owner] and owner or owner.scope
  end)
  for scope, direction in pairs(changes) do
    -- A region without states in it is not drawn.
    if drawn[scope] then
      drawn[scope].direction = direction
    end
  end
end

---The graph of what was read.
---@param state mermaid_text.state.State
---@return mermaid_text.Graph|nil
---@return mermaid_text.Error|nil err
local function build(state)
  for _, record in ipairs(state.records) do
    record.scope.states = record.scope.states + 1
  end
  local graph = Graph.new(state.direction)
  for _, record in ipairs(state.records) do
    -- The frames are added before the states.
    graph:name(record.id)
  end
  local subgraphs = add_frames(state, graph)
  apply_directions(state, subgraphs)
  for _, record in ipairs(state.records) do
    if graph:subgraph(record.id) then
      if record.notes[1] then
        return nil, errors.not_supported("notes beside a composite state are", record.notes[1].lnum)
      end
    elseif record.kind == "bar" and record.described then
      return nil, errors.not_supported("descriptions of a fork or a join are", record.described)
    else
      local label, sections = texts_of(record)
      graph:add_node(record.id, label, SHAPES[record.kind], sections)
      for _, note in ipairs(record.notes) do
        graph:add_note(record.id, note.side, note.text)
      end
      if subgraphs[record.scope] then
        graph:add_member(subgraphs[record.scope], record.id)
      end
    end
  end
  for _, transition in ipairs(state.transitions) do
    local from, to = transition.from, transition.to
    if graph:subgraph(from.id) or graph:subgraph(to.id) then
      if from == to then
        return nil, errors.not_supported("transitions from a composite state to itself are", transition.lnum)
      elseif inside(from.scope, to) or inside(to.scope, from) then
        local what = "transitions between a composite state and a state in it are"
        return nil, errors.not_supported(what, transition.lnum)
      end
    end
    if from == to and from.kind == "bar" then
      return nil, errors.not_supported("transitions from a fork or a join to itself are", transition.lnum)
    end
    graph:add_edge(from.id, to.id, { head = "arrow", label = transition.label, lnum = transition.lnum })
    -- Looked at for each: the graph compares an edge with the others between its states.
    local err = over_limit(state, "edges", #graph.edges, "transitions")
    if err then
      return nil, err
    end
  end
  return graph
end

---Parse a state diagram.
---@param lines string[] the lines of the diagram, as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@param limits? table<string, integer> `edges`, `subgraphs` (composite states and regions) and `notes`: the
---parse stops at one more; nil for no limits
---@param left_out? table<integer, boolean> the lines that are no part of a note, as lua/mermaid_text/source.lua gives them
---@return mermaid_text.Graph|nil graph
---@return mermaid_text.Error|nil err a short reason, with the line it is about when there is one
function M.parse(lines, measure, limits, left_out)
  ---@type mermaid_text.state.State|nil
  local state
  for lnum, line in ipairs(lines) do
    local raw = Blanks.strip(line)
    local text = Blanks.mask(raw)
    if not state and text ~= "" then
      local word = text:match("^[^%s;]+") or text
      if not Source.is_keyword(word, M.KEYWORDS) then
        return nil, errors.unknown_type(word, measure)
      end
      text, raw = text:sub(#word + 1), raw:sub(#word + 1)
      state = {
        text = "",
        raw = "",
        lower = "",
        pos = 1,
        lnum = lnum,
        measure = measure,
        limits = limits or {},
        records = {},
        by_id = {},
        transitions = {},
        scope = { name = "", states = 0 },
        open = {},
        directions = {},
        direction = "TB",
        frames = 0,
        notes = 0,
        left_out = left_out or {},
      }
    end
    if state then
      state.text, state.raw, state.lower, state.pos, state.lnum = text, raw, text:lower(), 1, lnum
      local ok, err = read_line(state)
      if not ok then
        return nil, err
      end
    end
  end
  if not state then
    return nil, errors.syntax("the diagram is empty")
  elseif state.note then
    return nil, errors.at_line(errors.syntax("a note has no `end note`"), state.note.lnum)
  elseif #state.open > 0 then
    return nil, errors.at_line(errors.syntax("a composite state is not closed"), state.open[#state.open].lnum)
  elseif #state.records == 0 then
    return nil, errors.syntax("the diagram has no states")
  end
  return build(state)
end

return M
