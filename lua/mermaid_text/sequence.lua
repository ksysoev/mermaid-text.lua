---@brief The parser of Mermaid sequence diagrams: the lines of a `sequenceDiagram` in, a
--- mermaid_text.Sequence out: the participants in the order of their columns, and the items
--- (messages, notes, activations and blocks) in the order of the source. It reads the part of
--- the syntax this package draws: `participant` and `actor` with `as` aliases, participants named by
--- a message, a note or an activation only, the arrows `->>`, `-->>`, `->`, `-->`, `-x`, `--x`,
--- `-)` and `--)`, messages of a participant to itself, `activate` and `deactivate` with the
--- `+` and `-` of a message, notes (`Note left of`, `right of`, `over` one or two
--- participants), the blocks `loop`, `alt` with `else`, `opt`, `par` with `and`, `critical`
--- with `option` and `break`, nested or not, `autonumber`, `;` between statements,
--- and `#` comments to the end of a line. Keywords are read in any case, as in
--- Mermaid. `link`, `links`, `properties` and `details` draw nothing but the participant they
--- name. What draws nothing in any type, such as `%%` comments, is taken out before
--- (lua/mermaid_text/source.lua). Anything else is an error
--- that names the line and the construct, never a guess: a diagram this package cannot draw right is
--- left as its source. Errors are returned, not thrown.
---
--- `autonumber` is applied here: the number of a message is the start of its text. As in
--- Mermaid, every message counts, also the ones before `autonumber` and after `autonumber off`.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Blanks = require("mermaid_text.blanks")
local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local clip, label_lines = Text.clip, Text.label_lines

local M = {}

---The word a sequence diagram starts with.
M.KEYWORD = "sequenceDiagram"

---How the line of a message is drawn.
---@alias mermaid_text.sequence.Style "normal"|"dotted"

---What the end of a message has: a filled arrowhead, nothing, a cross or an open arrowhead.
---@alias mermaid_text.sequence.Head "arrow"|"none"|"cross"|"open"

---@alias mermaid_text.sequence.BlockType "loop"|"alt"|"opt"|"par"|"critical"|"break"|"try"|"section"

---A participant: a column of the diagram.
---@class mermaid_text.sequence.Participant
---@field id string the name the statements use
---@field label string[] the lines of its text: its alias, or its id
---@field actor boolean declared with `actor`
---@field start? boolean the caller without a name of a ZenUML diagram: a mark, not a box

---A message from a participant to another one, or to itself.
---@class mermaid_text.sequence.Message
---@field kind "message"
---@field from string the id of the sender
---@field to string the id of the receiver
---@field text string[] the lines of its text, none for a message without text
---@field style mermaid_text.sequence.Style
---@field head mermaid_text.sequence.Head
---@field activate boolean the receiver is activated by it (`->>+`)
---@field deactivate boolean the sender is deactivated by it (`->>-`)

---A note beside a participant, or over one or two.
---@class mermaid_text.sequence.Note
---@field kind "note"
---@field place "left"|"right"|"over"
---@field actors string[] the id of its participant, or of the two it spans
---@field text string[] the lines of its text

---The start or the end of an activation of a participant.
---@class mermaid_text.sequence.Activation
---@field kind "activate"|"deactivate"
---@field actor string the id of the participant

---A part of a block: the block's own, or the one an `else`, `and` or `option` starts.
---@class mermaid_text.sequence.Section
---@field label string its text, "" when it has none
---@field word? string the word on the line that divides it from the part before it; default the one of its kind of block
---@field items mermaid_text.sequence.Item[]

---A block: a frame around its items.
---@class mermaid_text.sequence.Block
---@field kind "block"
---@field type mermaid_text.sequence.BlockType
---@field sections mermaid_text.sequence.Section[] one at least

---@alias mermaid_text.sequence.Item
---| mermaid_text.sequence.Message
---| mermaid_text.sequence.Note
---| mermaid_text.sequence.Activation
---| mermaid_text.sequence.Block

---The size of a diagram, for the limits of what is drawn.
---@class mermaid_text.sequence.Counts
---@field items integer its messages and notes
---@field activations integer its `activate` and `deactivate` statements
---@field blocks integer
---@field depth integer how deep its blocks are nested: 1 for a block in no other

---A sequence diagram. The parser of ZenUML diagrams (lua/mermaid_text/zenuml.lua) returns one too.
---@class mermaid_text.Sequence
---@field title? string only of a ZenUML diagram, "" for an empty one
---@field participants mermaid_text.sequence.Participant[] in the order of their columns
---@field items mermaid_text.sequence.Item[] in the order of the source
---@field counts mermaid_text.sequence.Counts

---A block whose `end` is not read yet.
---@class mermaid_text.sequence.Open
---@field block mermaid_text.sequence.Block
---@field lnum integer the line of its statement

---What the parser keeps while it reads.
---@class mermaid_text.sequence.State
---@field sequence mermaid_text.Sequence
---@field by_id table<string, mermaid_text.sequence.Participant>
---@field items mermaid_text.sequence.Item[] where the next item goes: the diagram's, or a section's
---@field open mermaid_text.sequence.Open[] the blocks being read, the innermost last
---@field active table<string, integer> how many activations of a participant are not ended
---@field number integer the number of the next message
---@field step integer what the number grows by
---@field numbering boolean whether messages show their number
---@field lnum integer the line being read
---@field statement string the statement being read
---@field measure mermaid_text.Measure what cuts the text an error quotes

---Reads the rest of a statement, after its keyword, into the state.
---@alias mermaid_text.sequence.Handler fun(state: mermaid_text.sequence.State, rest: string): boolean|nil, mermaid_text.Error|nil

---The arrows of a message, the longer of two that start alike first.
---@type { [1]: string, [2]: mermaid_text.sequence.Style, [3]: mermaid_text.sequence.Head }[]
local ARROWS = {
  { "-->>", "dotted", "arrow" },
  { "->>", "normal", "arrow" },
  { "--x", "dotted", "cross" },
  { "-x", "normal", "cross" },
  { "--)", "dotted", "open" },
  { "-)", "normal", "open" },
  { "-->", "dotted", "none" },
  { "->", "normal", "none" },
}

---The heads of the half arrows, which are not drawn: after one or two dashes (`-|\`, `--|\`).
---@type table<string, boolean>
local HALF_HEADS = { ["|\\"] = true, ["|/"] = true, ["\\\\"] = true, ["//"] = true }

---The heads of the half arrows in the other direction, before the dashes (`/|-`, `/|--`).
---@type table<string, boolean>
local HALF_TAILS = { ["/|"] = true, ["\\|"] = true, ["\\\\"] = true, ["//"] = true }

---The keywords that start another part of a block, and the block each belongs to.
---@type table<string, mermaid_text.sequence.BlockType>
local DIVIDERS = { ["else"] = "alt", ["and"] = "par", option = "critical" }

---Statements this package does not draw, and what to call them in an error.
---@type table<string, string>
local UNSUPPORTED = {
  box = "participant boxes are",
  rect = "background highlights (`rect`) are",
  create = "created participants are",
  destroy = "destroyed participants are",
  title = "titles are",
  par_over = "`par_over` blocks are",
}

---Statements that draw nothing but the participant they name: the links and the properties of
---its menu.
---@type table<string, boolean>
local MENUS = { link = true, links = true, properties = true, details = true }

---A syntax error on the line of the state's statement.
---@param state mermaid_text.sequence.State
---@param message string
---@return nil
---@return mermaid_text.Error
local function fail(state, message)
  return nil, errors.at_line(errors.syntax(message), state.lnum)
end

---@param state mermaid_text.sequence.State
---@param what string the construct, with its verb: "titles are"
---@return nil
---@return mermaid_text.Error
local function unsupported(state, what)
  return nil, errors.not_supported(what, state.lnum)
end

---The error for a statement that is no sequence diagram syntax this package knows.
---@param state mermaid_text.sequence.State
---@param known? boolean the statement is one Mermaid draws: `unsupported`, not `syntax`
---@return nil
---@return mermaid_text.Error
local function cannot_parse(state, known)
  return nil, errors.cannot_parse(state.statement, state.measure, state.lnum, known)
end

local strip = Blanks.strip

---`line` without its comment: a `#` that starts no entity code (`#59;`, `#quot;`) and what
---follows it, as in Mermaid, whatever the statement.
---@param line string
---@return string
local function without_comment(line)
  local pos = 1
  while true do
    local hash = line:find("#", pos, true)
    if not hash then
      return line
    end
    local _, last = line:find("^#%w+;", hash)
    if not last then
      return line:sub(1, hash - 1)
    end
    pos = last + 1
  end
end

---The id that `name`, a name of one or several words, writes: with plain spaces between the words, whatever stands there.
---@param name string
---@return string id
---@return string text the id as it is written
local function id_of(name)
  local text = strip(name)
  return Blanks.spaced(text), text
end

---Whether the `;` at `semicolon` ends an entity code (`#59;`) that starts at `from` or after it:
---only the letters and digits before the `;` are looked at, not the statement before them.
---@param line string
---@param from integer
---@param semicolon integer
---@return boolean
local function ends_code(line, from, semicolon)
  local start = semicolon - 1
  while start >= from and line:find("^%w", start) do
    start = start - 1
  end
  return start >= from and start < semicolon - 1 and line:sub(start, start) == "#"
end

---The statements of a line: its parts between `;`. The `;` that ends an entity code (`#59;`)
---is part of its statement.
---@param line string trimmed
---@return string[] statements trimmed, none of them empty
local function split_statements(line)
  local statements = {}
  local from, pos = 1, 1
  while from <= #line do
    local semicolon = line:find(";", pos, true)
    if semicolon and ends_code(line, from, semicolon) then
      pos = semicolon + 1
    else
      local statement = strip(line:sub(from, (semicolon or #line + 1) - 1))
      if statement ~= "" then
        statements[#statements + 1] = statement
      end
      from = (semicolon or #line) + 1
      pos = from
    end
  end
  return statements
end

---Whether `id` can name a participant: not empty, and without the characters of arrows, of
---the `+` and `-` of an activation, of lists and of participant types (`A@{ … }`).
---@param id string
---@return boolean
local function is_id(id)
  return id ~= "" and not id:find("[%+<>:,;{}]") and not id:find("^%-") and not id:find("%-$")
end

---The participant `id`, added as the last one when no statement named it before.
---@param state mermaid_text.sequence.State
---@param id string
---@param text string the id as it is written, shown when no statement named it before
---@return mermaid_text.sequence.Participant
local function participant(state, id, text)
  local found = state.by_id[id]
  if not found then
    found = { id = id, label = label_lines(text) or { id }, actor = false }
    state.by_id[id] = found
    table.insert(state.sequence.participants, found)
  end
  return found
end

---The text after the `:` of a message or a note, without the `wrap:` or `nowrap:` that tells
---Mermaid how to break it. Mermaid reads the two in lower case only: `Wrap: on` is text.
---@param raw string
---@return string[]|nil lines nil when there is no text
local function text_lines(raw)
  local text = strip(raw)
  return label_lines((strip(text:match("^nowrap:(.*)$") or text:match("^wrap:(.*)$") or text)))
end

---Read a `participant` or an `actor` statement: `participant A`, `participant A as Alice`. A
---participant named before keeps its column; an alias gives it its text and its kind.
---@param actor boolean
---@return mermaid_text.sequence.Handler
local function declaration(actor)
  return function(state, rest)
    local as, after = Blanks.mask(rest):match("%s()[aA][sS]%s+()")
    local alias = as and rest:sub(after)
    local id, text = id_of(as and rest:sub(1, as - 1) or rest)
    if not is_id(id) then
      -- With a type (`A@{ "type": "database" }`), which may go on over the next lines, Mermaid draws it.
      return cannot_parse(state, rest:find("^[^@{}]+@{") ~= nil)
    end
    local known = state.by_id[id] ~= nil
    local declared = participant(state, id, text)
    if alias then
      declared.label = label_lines(alias) or { id }
      declared.actor = actor
    elseif not known then
      declared.actor = actor
    end
    return true
  end
end

---Start an activation of the participant `id`.
---@param state mermaid_text.sequence.State
---@param id string
local function activate(state, id)
  state.active[id] = (state.active[id] or 0) + 1
end

---End an activation of the participant `id`, which must have one.
---@param state mermaid_text.sequence.State
---@param id string
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function deactivate(state, id)
  local active = state.active[id] or 0
  if active == 0 then
    return fail(state, ('"%s" is not active'):format(clip(id, state.measure)))
  end
  state.active[id] = active - 1
  return true
end

---Read an `activate` or a `deactivate` statement.
---@param kind "activate"|"deactivate"
---@return mermaid_text.sequence.Handler
local function activation(kind)
  return function(state, rest)
    local id, text = id_of(rest)
    if not is_id(id) then
      return cannot_parse(state)
    end
    participant(state, id, text)
    if kind == "activate" then
      activate(state, id)
    else
      local ok, err = deactivate(state, id)
      if not ok then
        return nil, err
      end
    end
    local counts = state.sequence.counts
    counts.activations = counts.activations + 1
    table.insert(state.items, { kind = kind, actor = id })
    return true
  end
end

---Where a note goes, by the words after `Note`, in any case; each pattern gives the position
---after them.
---@type { [1]: string, [2]: "left"|"right"|"over" }[]
local PLACES = {
  { "^[lL][eE][fF][tT]%s+[oO][fF]%s+()", "left" },
  { "^[rR][iI][gG][hH][tT]%s+[oO][fF]%s+()", "right" },
  { "^[oO][vV][eE][rR]%s+()", "over" },
}

---Read a note: `Note left of A: text`, `Note right of A: text`, `Note over A: text`,
---`Note over A,B: text`.
---@type mermaid_text.sequence.Handler
local function note(state, rest)
  local masked = Blanks.mask(rest)
  for _, place in ipairs(PLACES) do
    local after = masked:match(place[1])
    if after then
      local names, raw = rest:sub(after):match("^([^:]*):(.*)$")
      if not names then
        return cannot_parse(state)
      end
      local actors = util.split(names, ",")
      if #actors > (place[2] == "over" and 2 or 1) then
        return cannot_parse(state)
      end
      for index, id in ipairs(actors) do
        local text
        actors[index], text = id_of(id)
        if not is_id(actors[index]) then
          return cannot_parse(state)
        end
        participant(state, actors[index], text)
      end
      if actors[2] == actors[1] then
        actors[2] = nil
      end
      local counts = state.sequence.counts
      counts.items = counts.items + 1
      table.insert(state.items, { kind = "note", place = place[2], actors = actors, text = text_lines(raw) or { "" } })
      return true
    end
  end
  return cannot_parse(state)
end

---The text of a block or of a part of one, on one line.
---@param rest string
---@return string
local function block_label(rest)
  local lines = label_lines(rest)
  return lines and table.concat(lines, " ") or ""
end

---Read the statement that opens a block of `type`: `loop Every minute`.
---@param type mermaid_text.sequence.BlockType
---@return mermaid_text.sequence.Handler
local function open_block(type)
  return function(state, rest)
    ---@type mermaid_text.sequence.Block
    local block = { kind = "block", type = type, sections = { { label = block_label(rest), items = {} } } }
    table.insert(state.items, block)
    table.insert(state.open, { block = block, lnum = state.lnum })
    state.items = block.sections[1].items
    local counts = state.sequence.counts
    counts.blocks = counts.blocks + 1
    counts.depth = math.max(counts.depth, #state.open)
    return true
  end
end

---Read the statement that starts another part of a block: `else`, `and` or `option`, each in
---its own kind of block only.
---@param word string
---@return mermaid_text.sequence.Handler
local function divider(word)
  return function(state, rest)
    local open = state.open[#state.open]
    if not open or open.block.type ~= DIVIDERS[word] then
      return fail(state, ("`%s` without `%s`"):format(word, DIVIDERS[word]))
    end
    local section = { label = block_label(rest), items = {} }
    table.insert(open.block.sections, section)
    state.items = section.items
    return true
  end
end

---Read `end`: close the innermost block.
---@type mermaid_text.sequence.Handler
local function close_block(state, rest)
  if rest ~= "" then
    return cannot_parse(state)
  end
  if not table.remove(state.open) then
    return fail(state, "`end` without a block")
  end
  local outer = state.open[#state.open]
  if outer then
    local sections = outer.block.sections
    state.items = sections[#sections].items
  else
    state.items = state.sequence.items
  end
  return true
end

---Read `autonumber`, `autonumber <start>`, `autonumber <start> <step>` or `autonumber off`. As
---in Mermaid, a start without a step counts by 1 again, and a start or a step of 0 leaves the
---number or the step as it is.
---@type mermaid_text.sequence.Handler
local function autonumber(state, rest)
  if rest:lower() == "off" then
    state.numbering = false
    return true
  end
  local start, step = Blanks.mask(rest):match("^(%d+)%s+(%d+)$")
  start = start or rest:match("^%d+$")
  if rest ~= "" and not start then
    return cannot_parse(state)
  end
  local first, by = tonumber(start), tonumber(step or start and 1)
  state.number = first and first > 0 and first or state.number
  state.step = by and by > 0 and by or state.step
  state.numbering = true
  return true
end

---Read a `link`, `links`, `properties` or `details` statement: `link A: Docs @ https://…`.
---Nothing of it is drawn, but the participant it names is one of the diagram, as in Mermaid.
---@type mermaid_text.sequence.Handler
local function menu(state, rest)
  local id, text = id_of(rest:match("^([^:]*):") or "")
  if not is_id(id) then
    return cannot_parse(state)
  end
  participant(state, id, text)
  return true
end

---What reads the rest of a statement, by the keyword it starts with, in lower case.
---@type table<string, mermaid_text.sequence.Handler>
local HANDLERS = {
  participant = declaration(false),
  actor = declaration(true),
  activate = activation("activate"),
  deactivate = activation("deactivate"),
  note = note,
  loop = open_block("loop"),
  alt = open_block("alt"),
  opt = open_block("opt"),
  par = open_block("par"),
  critical = open_block("critical"),
  ["break"] = open_block("break"),
  ["else"] = divider("else"),
  ["and"] = divider("and"),
  option = divider("option"),
  ["end"] = close_block,
  autonumber = autonumber,
}

---An arrow, as in ARROWS. A half arrow has no style.
---@alias mermaid_text.sequence.Arrow { [1]: string, [2]?: mermaid_text.sequence.Style, [3]?: mermaid_text.sequence.Head }

---The arrow of a message in `head`, the part of a statement before its `:`: the first one from
---the left. A `-` that starts no arrow is part of a name (`web-app->>db`).
---@param head string
---@return integer|nil first the position of the arrow
---@return mermaid_text.sequence.Arrow|nil arrow
local function find_arrow(head)
  local pos = 1
  while true do
    local dash = head:find("-", pos, true)
    if not dash then
      return nil
    end
    local dashes = head:match("^%-%-?", dash)
    if dash > 2 and HALF_TAILS[head:sub(dash - 2, dash - 1)] then
      return dash - 2, { head:sub(dash - 2, dash - 1) .. dashes }
    end
    local half = head:sub(dash + #dashes, dash + #dashes + 1)
    if HALF_HEADS[half] then
      return dash, { dashes .. half }
    end
    for _, arrow in ipairs(ARROWS) do
      if head:sub(dash, dash + #arrow[1] - 1) == arrow[1] then
        return dash, arrow
      end
    end
    pos = dash + 1
  end
end

---Give a message its number, when messages are numbered, and count it.
---@param state mermaid_text.sequence.State
---@param text string[]
local function number_message(state, text)
  if state.numbering then
    text[1] = text[1] and ("%d. %s"):format(state.number, text[1]) or ("%d."):format(state.number)
  end
  state.number = state.number + state.step
end

---Read a message: `A->>B: text`, with `+` or `-` after the arrow to activate the receiver or
---deactivate the sender.
---@param state mermaid_text.sequence.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function message(state)
  local head, raw = state.statement:match("^([^:]*):(.*)$")
  if not head then
    return cannot_parse(state)
  end
  if head:find("<<%-%-?>>") then
    return unsupported(state, "bidirectional arrows are")
  end
  local first, arrow = find_arrow(head)
  if not first or not arrow then
    return cannot_parse(state)
  end
  local from, from_text = id_of(head:sub(1, first - 1))
  local sign, to = strip(head:sub(first + #arrow[1])):match("^([%+%-]?)(.*)$")
  local to_text
  to, to_text = id_of(to)
  if from:find("%(%)$") or to:find("^%(%)") then
    return unsupported(state, "central connections are")
  end
  -- Mermaid ends a name where an arrow starts: with a second arrow, this is no message.
  if not is_id(from) or not is_id(to) or find_arrow(to) then
    return cannot_parse(state)
  end
  if not arrow[2] then
    return unsupported(state, "half arrows are")
  end
  participant(state, from, from_text)
  participant(state, to, to_text)
  if sign == "+" then
    activate(state, to)
  elseif sign == "-" then
    local ok, err = deactivate(state, from)
    if not ok then
      return nil, err
    end
  end
  local text = text_lines(raw) or {}
  number_message(state, text)
  local counts = state.sequence.counts
  counts.items = counts.items + 1
  table.insert(state.items, {
    kind = "message",
    from = from,
    to = to,
    text = text,
    style = arrow[2],
    head = arrow[3],
    activate = sign == "+",
    deactivate = sign == "-",
  })
  return true
end

---Read the statement of the state: by its keyword, or as a message. A keyword is a word with a
---space, a `:` or the end of the statement after it: `loop->>A: x` is a message of `loop`.
---@param state mermaid_text.sequence.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_statement(state)
  local statement = state.statement
  local word, after = statement:match("^([A-Za-z_]+)()")
  local following = word and statement:sub(after, after)
  if word and (following == "" or following:match("[:{]") or Blanks.after(statement, after)) then
    local keyword = word:lower()
    -- With an arrow right after the word, the statement is a message of a participant of that name. A name
    -- further on may hold one (`linux-x86`).
    local rest = strip(statement:sub(after))
    if MENUS[keyword] and find_arrow(rest) ~= 1 then
      return menu(state, rest)
    end
    if UNSUPPORTED[keyword] then
      return unsupported(state, UNSUPPORTED[keyword])
    end
    if HANDLERS[keyword] and following ~= ":" and following ~= "{" then
      return HANDLERS[keyword](state, rest)
    end
  end
  return message(state)
end

---Read the header, the first statement of a diagram: its keyword.
---@param state mermaid_text.sequence.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_header(state)
  local word = Blanks.mask(state.statement):match("^%S+")
  if not Source.is_keyword(word, { M.KEYWORD }) then
    return nil, errors.unknown_type(word, state.measure)
  end
  if state.statement ~= word then
    return cannot_parse(state)
  end
  return true
end

---@param measure mermaid_text.Measure
---@return mermaid_text.sequence.State
local function new_state(measure)
  ---@type mermaid_text.Sequence
  local sequence = { participants = {}, items = {}, counts = { items = 0, activations = 0, blocks = 0, depth = 0 } }
  return {
    sequence = sequence,
    by_id = {},
    items = sequence.items,
    open = {},
    active = {},
    number = 1,
    step = 1,
    numbering = false,
    lnum = 0,
    statement = "",
    measure = measure,
  }
end

---Parse a sequence diagram.
---@param lines string[] the lines of the diagram, as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@return mermaid_text.Sequence|nil sequence
---@return mermaid_text.Error|nil err a short reason, with the line it is about when there is one
function M.parse(lines, measure)
  local state = new_state(measure)
  local header = false
  for lnum, line in ipairs(lines) do
    local text = strip(line)
    if text ~= "" then
      state.lnum = lnum
      for _, statement in ipairs(split_statements(without_comment(text))) do
        state.statement = statement
        local ok, err
        if header then
          ok, err = read_statement(state)
        else
          ok, err = read_header(state)
          header = true
        end
        if not ok then
          return nil, err
        end
      end
    end
  end
  if #state.open > 0 then
    return nil, errors.at_line(errors.syntax("a block is not closed"), state.open[#state.open].lnum)
  end
  if #state.sequence.participants == 0 then
    return nil, errors.syntax("the diagram is empty")
  end
  return state.sequence
end

return M
