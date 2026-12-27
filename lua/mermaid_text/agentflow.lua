---@brief The parser of Mermaid agentflow diagrams: the lines of an `agentflow` in, a mermaid_text.Graph out.
--- The syntax is close to the flowchart's, whose scanner it shares (lua/mermaid_text/flow_scanner.lua). Its
--- own are the metadata (`@{ … }`, on one line or several), three links (`-->`, `--x` and `-.-`), and the
--- statements `flow … end`, `global … end` and `connector`. Of the metadata, `shape` and `label` of a node and
--- `view` of a container are applied, and the rest is left out. As in Mermaid, `view` before the `end` of its
--- container has no effect, unless it is on the line of the `flow`.
---
--- It works in two steps, as the last line may change what the first one means. The statements are read into
--- a graph in which every id is a node, and into a list of the containers. Then the graph to draw is built,
--- by Mermaid's rules:
---
--- - a node is a member of the first container to end that names it, but one named in a `global` block is a
---   member of none;
--- - an id that names a node and a container is the container;
--- - a container that is opened twice is one, with the members of both;
--- - a collapsed container is a node, and so is one with nothing in it. What is in a collapsed one is not
---   drawn: a link to it ends at the outermost collapsed container around it, and a link between two nodes
---   that become the same one is left out.
---
--- Styles, classes and click actions are read and left out. Errors are returned, not thrown.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Graph = require("mermaid_text.graph")
local Scan = require("mermaid_text.flow_scanner")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local clip, label_lines = Text.clip, Text.label_lines
local fail, unsupported, cannot_parse = Scan.fail, Scan.unsupported, Scan.cannot_parse
local skip_spaces, read_text = Scan.skip_spaces, Scan.read_text

local M = {}

---The words an agentflow may start with.
---@type string[]
M.KEYWORDS = { "agentflow" }

---The shape of a node that names no other: a task's.
---@type mermaid_text.Shape
local TASK = "round"

---The shape of a container that is drawn as a node: square, as a frame is.
---@type mermaid_text.Shape
local CARD = "rect"

---The values of `shape` that are drawn: the six kinds of a node, then Mermaid's names of the shapes of these
---kinds, then the shapes Mermaid draws as a task here.
---@type table<string, mermaid_text.Shape>
local SHAPES = {
  task = TASK,
  tool = "subroutine",
  input = "stadium",
  decision = "rhombus",
  refdoc = "cylinder",
  action = "hexagon",

  subroutine = "subroutine",
  subprocess = "subroutine",
  subproc = "subroutine",
  ["framed-rectangle"] = "subroutine",
  ["lean-right"] = "stadium",
  diamond = "rhombus",
  ["lin-doc"] = "cylinder",
  ["lined-document"] = "cylinder",
  hexagon = "hexagon",
  hex = "hexagon",

  rect = TASK,
  round = TASK,
  rounded = TASK,
  stadium = TASK,
  circle = TASK,
  cylinder = TASK,
}

---The shapes of a node by the brackets around its text. Mermaid draws the last five as a task.
---@type mermaid_text.flowchart.Brackets[]
local BRACKETS = {
  { "[[", "]]", "subroutine" },
  { "{{", "}}", "hexagon" },
  { "{", "}", "rhombus" },
  { "([", "])", TASK },
  { "[(", ")]", TASK },
  { "((", "))", TASK },
  { "[", "]", TASK },
  { "(", ")", TASK },
}

---The openers of shapes that are not drawn: a double circle, an ellipse, a flag, a parallelogram and
---trapezoids, and a rectangle with properties.
---@type string[]
local OTHER_BRACKETS = { "(((", "(-", ">", "[/", "[\\", "[|" }

-- The characters unquoted text in the brackets of an input (`[/Text/]`) may not have.
local INPUT_TEXT = '^[^%[%]%(%){}"/\\]*()'

---The words that cannot start the id of a node, as Mermaid reads them as keywords.
---@type table<string, boolean>
local RESERVED = {
  flow = true,
  global = true,
  connector = true,
  ["end"] = true,
  style = true,
  classDef = true,
  class = true,
  linkStyle = true,
}

---What the end of a link has, by the last character of the link.
---@type table<string, mermaid_text.Head>
local HEADS = { [">"] = "arrow", x = "cross" }

---YAML's ways to write no value.
---@type table<string, boolean>
local NO_VALUE = { [""] = true, ["~"] = true, null = true }

---The line being read. Metadata may go on over several: the scanner is then on the last of them.
---@class mermaid_text.agentflow.Scanner: mermaid_text.flowchart.Scanner
---@field lines string[] every line of the diagram

---The keys of metadata by name, each with its text; false for one without a value.
---@alias mermaid_text.agentflow.Data table<string, string|false>

---A `flow … end`.
---@class mermaid_text.agentflow.Container
---@field id string
---@field title string[]
---@field lnum integer the line it is opened on
---@field collapsed boolean
---@field members string[] the ids of the nodes and the containers in it, not those of the containers in it
---@field parent? mermaid_text.agentflow.Container
---@field filled? boolean whether something is drawn in it

---A `flow` or a `global` whose `end` is not read yet.
---@class mermaid_text.agentflow.Open
---@field lnum integer
---@field mentioned string[] the ids its statements name, in order, once each
---@field seen table<string, boolean>
---@field declared? mermaid_text.agentflow.Declaration of a container; nil for `global`

---What follows `flow` or `connector`.
---@class mermaid_text.agentflow.Declaration
---@field id string
---@field title? string[] nil when it has none
---@field view? string|false the `view` of its metadata

---What the parser keeps while it reads.
---@class mermaid_text.agentflow.State: mermaid_text.flowchart.Chains
---@field graph mermaid_text.Graph every id that is used as a node, containers included, and the links as they are written
---@field max_containers? integer nil for no limit
---@field open mermaid_text.agentflow.Open[] the blocks being read, the innermost last
---@field containers mermaid_text.agentflow.Container[] in the order of their `end`
---@field by_id table<string, mermaid_text.agentflow.Container>
---@field member_of table<string, mermaid_text.agentflow.Container> the first container to end that names an id
---@field globals table<string, boolean> the ids named in a `global`
---@field connectors table<string, boolean>
---@field link_ids table<string, boolean>

---The entries of `row`, metadata on one line: they end at the commas that are not in
---quotes or brackets.
---@param row string
---@return string[]
local function split_row(row)
  local entries = {}
  local start, depth, pos = 1, 0, 1
  while true do
    local found = row:find("[\"',%[%]{}]", pos)
    if not found then
      break
    end
    local char = row:sub(found, found)
    pos = found + 1
    if char == "," then
      if depth == 0 then
        entries[#entries + 1] = row:sub(start, found - 1)
        start = pos
      end
    elseif char == "[" or char == "{" then
      depth = depth + 1
    elseif char == "]" or char == "}" then
      depth = math.max(depth - 1, 0)
    elseif found == 1 or row:find("^[%s:,%[{]", found - 1) then
      -- A quote in a word (`don't`) opens nothing.
      local close = row:find(char, pos, true)
      -- A `''` in single quotes is a quote.
      while close and char == "'" and row:sub(close + 1, close + 1) == "'" do
        close = row:find(char, close + 2, true)
      end
      pos = close and close + 1 or pos
    end
  end
  entries[#entries + 1] = row:sub(start)
  return entries
end

---The entries of metadata on several lines: those that are indented the least, each with the deeper lines
---below it after line breaks.
---@param rows string[]
---@return string[]
local function top_rows(rows)
  -- The lines of each entry.
  ---@type string[][]
  local entries = { { rows[1] } }
  local from = 2
  -- The first row starts after the `@{`: its indentation says nothing, unless its value is below it.
  if rows[1]:find(":%s*$") or rows[1]:find(":%s+[|>][%d%+%-]*%s*$") then
    local above = #rows[1]:match("^%s*")
    local base = math.huge
    while rows[from] do
      local indent = #rows[from]:match("^%s*")
      if rows[from]:find("%S") then
        if indent <= above or (base < math.huge and indent < base) then
          break
        end
        base = math.min(base, indent)
        table.insert(entries[1], util.trim(rows[from]))
      end
      from = from + 1
    end
  end
  -- A comment, or the end of a list or a mapping, may be indented less than the keys.
  local no_key = "^%s*[#%]}]"
  local least = math.huge
  for index = from, #rows do
    if rows[index]:find("%S") and not rows[index]:find(no_key) then
      least = math.min(least, #rows[index]:match("^%s*"))
    end
  end
  for index = from, #rows do
    local row = rows[index]
    local indent = #row:match("^%s*")
    if row:find("%S") and indent > least then
      local entry = entries[#entries]
      entry[#entry + 1] = util.trim(row)
    elseif indent == least and not row:find(no_key) then
      entries[#entries + 1] = { row }
    end
  end
  local texts = {}
  for index, entry in ipairs(entries) do
    texts[index] = table.concat(entry, "\n")
  end
  return texts
end

---The character of an escape, by the hex digits of its code; nil for a control character.
---@param digits string
---@return string|nil
local function escaped(digits)
  return Text.entity(tostring(tonumber(digits, 16)))
end

---A text in double quotes with the characters its escapes stand for. An unknown escape stays.
---@param text string with "\1" for `\\` and "\2" for `\"`
---@return string
local function unescape(text)
  -- A character over U+FFFF may be written as two halves, as in JSON.
  text = text:gsub("\\u([dD][89abAB]%x%x)\\u([dD][c-fC-F]%x%x)", function(high, low)
    return util.utf8_char(0x10000 + (tonumber(high, 16) - 0xD800) * 0x400 + tonumber(low, 16) - 0xDC00)
  end)
  text = text:gsub("\\u(%x%x%x%x)", escaped):gsub("\\x(%x%x)", escaped)
  text = text:gsub("\\n", "<br>"):gsub("\\t", " "):gsub("\\/", "/"):gsub("\1", "\\"):gsub("\2", '"')
  return text
end

---The text of the YAML scalar `value`, or false for none.
---@param value string what follows the key, with "\1" for `\\` and "\2" for `\"`
---@return string|false
local function read_scalar(value)
  value = util.trim(value)
  local quoted = value:match('^"([^"]*)"')
  if quoted then
    quoted = unescape(quoted)
    return quoted ~= "" and quoted
  end
  value = value:gsub("\1", "\\\\"):gsub("\2", '\\"')
  if value:sub(1, 1) == "'" then
    quoted = value:sub(2):gsub("''", "\1"):match("^([^']*)'")
    if quoted then
      quoted = quoted:gsub("\1", "'")
      return quoted ~= "" and quoted
    end
  end
  -- A text on the lines below the key: `|` keeps its lines, `>` joins them.
  local style, block = value:match("^([|>])[%d%+%-]*[^\n]*\n(.*)$")
  if style then
    return (block:gsub("\n", style == "|" and "<br>" or " "))
  end
  -- Without the comment after it, and the comma that Mermaid forgives at the end of a line.
  value = value:gsub("\n", " ")
  value = util.trim((" " .. value):match("^(.-)%s#") or value):gsub(",$", "")
  return not NO_VALUE[value] and value
end

---Read a block of metadata from after its `@{` at the scanner's position to its `}`. Quoted text may hold a
---`}`, and may go on over lines.
---@param scanner mermaid_text.agentflow.Scanner
---@return string[]|nil rows its text, by line; a quoted text of several lines is on one, with `<br>` in it
---@return mermaid_text.Error|nil err
local function read_rows(scanner)
  local text, pos, lnum = scanner.text, scanner.pos + 2, scanner.lnum
  ---@type string[]
  local rows = {}
  -- The row being read, in pieces.
  ---@type string[]
  local pieces = {}
  local quoted = false
  while true do
    local found = text:find(quoted and '"' or '["}]', pos)
    if found and text:sub(found, found) == "}" then
      pieces[#pieces + 1] = text:sub(pos, found - 1)
      rows[#rows + 1] = table.concat(pieces)
      if lnum > scanner.lnum then
        scanner.text, scanner.pos, scanner.lnum = util.trim(text:sub(found + 1)), 1, lnum
      else
        scanner.pos = found + 1
      end
      return rows
    end
    pieces[#pieces + 1] = text:sub(pos, found)
    if found then
      pos = found + 1
      quoted = not quoted
    else
      lnum = lnum + 1
      if not scanner.lines[lnum] then
        return fail(scanner, "`@{` is not closed")
      end
      text, pos = scanner.lines[lnum], 1
      if quoted then
        pieces[#pieces + 1] = "<br>"
      else
        rows[#rows + 1] = table.concat(pieces)
        pieces = {}
      end
    end
  end
end

---Read the metadata at the scanner's position, `@{ … }`, also several blocks one after the other.
---@param scanner mermaid_text.agentflow.Scanner
---@return mermaid_text.agentflow.Data|nil data empty when there is none; nil on an error
---@return mermaid_text.Error|nil err
local function read_data(scanner)
  ---@type mermaid_text.agentflow.Data
  local data = {}
  while scanner.text:sub(scanner.pos, scanner.pos + 1) == "@{" do
    local rows, err = read_rows(scanner)
    if not rows then
      return nil, err
    end
    for index, row in ipairs(rows) do
      rows[index] = row:gsub("\\\\", "\1"):gsub('\\"', "\2")
    end
    for _, entry in ipairs(#rows == 1 and split_row(rows[1]) or top_rows(rows)) do
      local key, value = entry:match("^%s*[\"']([%w_%-]+)[\"']%s*:(.*)$")
      if not key then
        key, value = entry:match("^%s*([%w_%-]+)%s*:%s(.*)$")
      end
      if key then
        data[key] = read_scalar(value)
      end
    end
  end
  return data
end

---Give the node `id` the shape and the label of its metadata.
---@param scanner mermaid_text.agentflow.Scanner
---@param lnum integer the line of the node, where its metadata starts
---@param graph mermaid_text.Graph
---@param id string
---@param data mermaid_text.agentflow.Data
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function apply_data(scanner, lnum, graph, id, data)
  local name, label = data.shape, data.label
  if name then
    if name ~= name:lower() or name:find("_", 1, true) then
      return nil, errors.at_line(errors.syntax(('"%s" is no node shape'):format(clip(name, scanner.measure))), lnum)
    elseif not SHAPES[name] then
      return nil, errors.not_supported(('the node shape "%s" is'):format(clip(name, scanner.measure)), lnum)
    end
    graph:add_node(id, nil, SHAPES[name])
  end
  if label then
    local kind = data.labelType
    if label:sub(1, 1) == "`" or (kind and kind ~= "text" and kind ~= "string") then
      return nil, errors.not_supported("markdown strings are", lnum)
    end
    local lines = label_lines(label)
    if not lines then
      return nil, errors.at_line(errors.unsupported("a node has an empty label"), lnum)
    end
    graph:add_node(id, lines)
  end
  return true
end

---The position after the id at `pos`, or nil when there is none. A `-` is part of an id, but not the
---dashes of a link after it.
---@param text string
---@param pos integer
---@return integer|nil
local function id_end(text, pos)
  local stop = text:match("^[%w_\128-\255.+*/!?'$]+()", pos)
  while stop do
    local longer = text:match("^%-?[%w_\128-\255.+*/!?'$]+()", stop)
    -- The dots of a link: `A-.-B`.
    if not longer or text:find("^%-%.", stop) then
      return stop
    end
    stop = longer
  end
end

---Add `id` to what the innermost open block names.
---@param state mermaid_text.agentflow.State
---@param id string
local function mention(state, id)
  local open = state.open[#state.open]
  if open and not open.seen[id] then
    open.seen[id] = true
    open.mentioned[#open.mentioned + 1] = id
  end
end

---Read the shape and the text of a node in brackets, if it has them.
---@param scanner mermaid_text.agentflow.Scanner
---@return mermaid_text.flowchart.Outline|false|nil outline false when the node has no brackets, nil on an error
---@return mermaid_text.Error|nil err
local function read_brackets(scanner)
  local start = scanner.pos
  if scanner.text:sub(start, start + 1) == "[/" then
    scanner.pos = start + 2
    local raw, err = read_text(scanner, "/]", INPUT_TEXT)
    if err then
      return nil, err
    end
    local label = raw and label_lines(raw)
    if label then
      return { shape = SHAPES.input, label = label }
    end
    scanner.pos = start
  end
  return Scan.read_shape(scanner, BRACKETS, OTHER_BRACKETS)
end

---Read a node at the scanner's position, with its text, class and metadata. The id of a container, a
---connector or a link takes metadata of its own.
---@param scanner mermaid_text.agentflow.Scanner
---@param state mermaid_text.agentflow.State
---@return string|nil id
---@return mermaid_text.Error|nil err
local function read_node(scanner, state)
  local text, graph = scanner.text, state.graph
  local stop = id_end(text, scanner.pos)
  if not stop then
    if scanner.pos > #text then
      return fail(scanner, "a link has no node after it")
    end
    return cannot_parse(scanner)
  end
  local id, lnum = text:sub(scanner.pos, stop - 1), scanner.lnum
  if RESERVED[id:match("^[%w_]*")] then
    return cannot_parse(scanner)
  end
  scanner.pos = stop
  local outline, err = read_brackets(scanner)
  if outline == nil then
    return nil, err
  end
  Scan.skip_class(scanner)
  skip_spaces(scanner)
  local data
  data, err = read_data(scanner)
  if not data then
    return nil, err
  end
  mention(state, id)
  local container = state.by_id[id]
  if container then
    if data.view ~= nil then
      container.collapsed = data.view == "collapsed"
    end
    return id
  end
  if state.link_ids[id] then
    return id
  end
  if not graph:node(id) then
    graph:add_node(id, nil, TASK)
  end
  if outline then
    graph:add_node(id, outline.label, outline.shape)
  end
  if not state.connectors[id] then
    local ok
    ok, err = apply_data(scanner, lnum, graph, id, data)
    if not ok then
      return nil, err
    end
  end
  return id
end

---Read what follows a group of nodes: a link, or the end of the statement.
---@param scanner mermaid_text.agentflow.Scanner
---@param state mermaid_text.agentflow.State
---@return mermaid_text.flowchart.Link|false|nil link false at the end of the statement, nil on an error
---@return mermaid_text.Error|nil err
local function read_link(scanner, state)
  skip_spaces(scanner)
  local text, start = scanner.text, scanner.pos
  if start > #text or text:sub(start, start) == ";" then
    return false
  end
  local link_id, pos = text:match('^([^%s"@%-][^%s"@]*)@%s*()%-', start)
  pos = pos or start
  -- `-->` and `--x`, longer ones too.
  local run, mark, stop = text:match("^%-(%-+)([>x])()", pos)
  ---@type mermaid_text.flowchart.Link|nil
  local link
  if run then
    link = { line = "normal", head = HEADS[mark], length = #run }
  else
    local dots
    dots, stop = text:match("^%-(%.+)%-()", pos)
    link = dots and { line = "dotted", length = #dots }
  end
  ---@type string|nil
  local raw
  if link then
    scanner.pos = stop
    local bar = text:match("^%s*|()", stop)
    if bar then
      scanner.pos = bar
      local err
      raw, err = read_text(scanner, "|", Scan.BAR_TEXT)
      if err then
        return nil, err
      end
      link = raw and link
    end
  else
    -- `-- text -->`. What is in quotes does not close the link.
    local opened = text:match("^%-%-%s*()", pos)
    local from = opened and (text:match('^"[^"]*"()', opened) or opened)
    local finish = from and text:find("--", from, true)
    if finish then
      run, mark, stop = text:match("^%-(%-+)([>x])()", finish)
      raw = util.trim(text:sub(opened, finish - 1))
      if raw:sub(1, 2) == '"`' then
        return unsupported(scanner, "markdown strings are")
      end
      raw = raw:match('^"(.*)"$') or raw
      if run and not raw:find('"', 1, true) then
        link = { line = "normal", head = HEADS[mark], length = #run }
        scanner.pos = stop
      end
    end
  end
  if link and raw then
    link.label = label_lines(raw)
  end
  if not link or (raw and not link.label) then
    scanner.pos = start
    -- Mermaid draws a link with a blank text, but does not parse one without any character.
    return cannot_parse(scanner, link and raw ~= "")
  end
  if link_id then
    state.link_ids[link_id] = true
  end
  skip_spaces(scanner)
  return link
end

---Whether the statement ends at the scanner's position.
---@param scanner mermaid_text.agentflow.Scanner
---@return boolean
local function at_end(scanner)
  skip_spaces(scanner)
  return scanner.pos > #scanner.text or scanner.text:sub(scanner.pos, scanner.pos) == ";"
end

---Read what follows `flow` or `connector`, to the end of the statement: an id, which may have spaces or be
---in quotes, a title in brackets, and metadata.
---@param scanner mermaid_text.agentflow.Scanner
---@return mermaid_text.agentflow.Declaration|nil
---@return mermaid_text.Error|nil err
local function read_declaration(scanner)
  local text, start = scanner.text, scanner.pos
  local raw, err
  if text:sub(start, start) == '"' then
    raw, err = read_text(scanner, "", Scan.NODE_TEXT)
    if err then
      return nil, err
    end
  else
    scanner.pos = text:match('^[^%[%]%(%){}"|;@<>]*()', start)
    raw = text:sub(start, scanner.pos - 1)
  end
  local id = util.trim(raw or "")
  if id == "" then
    scanner.pos = start
    return cannot_parse(scanner)
  end
  ---@type mermaid_text.agentflow.Declaration
  local declared = { id = id }
  skip_spaces(scanner)
  if scanner.text:sub(scanner.pos, scanner.pos) == "[" then
    local bracket = scanner.pos
    scanner.pos = bracket + 1
    raw, err = read_text(scanner, "]", Scan.NODE_TEXT)
    if err then
      return nil, err
    end
    if not raw or raw == "" then
      scanner.pos = bracket
      return cannot_parse(scanner)
    end
    declared.title = label_lines(raw)
    skip_spaces(scanner)
  end
  local data
  data, err = read_data(scanner)
  if not data then
    return nil, err
  end
  declared.view = data.view
  if not at_end(scanner) then
    return cannot_parse(scanner)
  end
  return declared
end

---Read a `connector` statement: a node. It takes the place of a node of the same id, but keeps its own
---title when it is declared again without one.
---@param scanner mermaid_text.agentflow.Scanner
---@param state mermaid_text.agentflow.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_connector(scanner, state)
  local declared, err = read_declaration(scanner)
  if not declared then
    return nil, err
  end
  local id = declared.id
  if not state.connectors[id] then
    state.connectors[id] = true
    state.graph:add_node(id, label_lines(id), TASK)
  end
  state.graph:add_node(id, declared.title)
  mention(state, id)
  return true
end

---Close the innermost open block: a container takes the ids it names that no container took before.
---@param scanner mermaid_text.agentflow.Scanner
---@param state mermaid_text.agentflow.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function close_block(scanner, state)
  local open = table.remove(state.open)
  if not open then
    return fail(scanner, "`end` without a container")
  end
  local declared = open.declared
  if not declared then
    for _, id in ipairs(open.mentioned) do
      state.globals[id] = true
    end
    return true
  end
  local id = declared.id
  local container = state.by_id[id]
  if not container then
    container = { id = id, title = label_lines(id) or { id }, lnum = open.lnum, collapsed = false, members = {} }
    state.by_id[id] = container
    state.containers[#state.containers + 1] = container
    if state.max_containers and #state.containers > state.max_containers then
      return nil, errors.too_large(("too large to draw (more than %d containers)"):format(state.max_containers))
    end
  end
  container.title = declared.title or container.title
  if declared.view ~= nil then
    container.collapsed = declared.view == "collapsed"
  end
  for _, member in ipairs(open.mentioned) do
    if member ~= id and not state.member_of[member] then
      state.member_of[member] = container
      container.members[#container.members + 1] = member
    end
  end
  mention(state, id)
  return true
end

---Read one statement.
---@param scanner mermaid_text.agentflow.Scanner
---@param state mermaid_text.agentflow.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_statement(scanner, state)
  local text, start = scanner.text, scanner.pos
  local word, after = text:match("^([%w_]+)()", start)
  if Scan.IGNORED[word] and Scan.is_keyword(text, after) then
    if word == "style" then
      -- Mermaid adds the node a style is for, which may be named nowhere else.
      local first = text:match("^%s+()", after)
      local stop = first and id_end(text, first)
      local id = stop and text:sub(first, stop - 1)
      if id and not state.link_ids[id] and not state.graph:node(id) then
        state.graph:add_node(id, nil, TASK)
      end
    end
    scanner.pos = Scan.statement_end(text, after)
    return true
  end
  local sided = word == "direction" and text:match("^%s+(%u%u)%f[^%w_]", after)
  if sided and (sided:find("^[TB][BTD]$") or sided == "LR" or sided == "RL") then
    return unsupported(scanner, "direction statements are")
  end
  if word == "end" and not text:find("^%-", after) then
    scanner.pos = after
    return close_block(scanner, state)
  end
  if word == "global" or word == "flow" or word == "connector" then
    scanner.pos = after
    local ends = at_end(scanner)
    if word == "global" and ends then
      state.open[#state.open + 1] = { lnum = scanner.lnum, mentioned = {}, seen = {} }
      return true
    elseif word == "flow" and ends then
      -- Mermaid draws one without a title.
      return nil, errors.at_line(errors.unsupported("a container has no name"), scanner.lnum)
    elseif word == "global" or ends or scanner.pos == after then
      scanner.pos = start
      return cannot_parse(scanner)
    elseif word == "connector" then
      return read_connector(scanner, state)
    end
    local lnum = scanner.lnum
    local declared, err = read_declaration(scanner)
    if not declared then
      return nil, err
    end
    state.open[#state.open + 1] = { lnum = lnum, mentioned = {}, seen = {}, declared = declared }
    return true
  end
  return Scan.read_chain(scanner, state, read_node, read_link)
end

---Nest the containers: each in the container that names it, the last to end first, unless that one is in
---it already. Then mark those with something in them.
---@param state mermaid_text.agentflow.State
local function nest_containers(state)
  for index = #state.containers, 1, -1 do
    local outer = state.containers[index]
    for _, id in ipairs(outer.members) do
      local inner = state.by_id[id]
      if not state.globals[id] and (inner or state.graph:node(id)) then
        ---@type mermaid_text.agentflow.Container|nil
        local above = inner and outer
        while above and above ~= inner do
          above = above.parent
        end
        if not above then
          outer.filled = true
          if inner then
            inner.parent = outer
          end
        end
      end
    end
  end
end

---The outermost collapsed container of `container` and those it is in.
---@param container mermaid_text.agentflow.Container|nil
---@return mermaid_text.agentflow.Container|nil
local function collapsed_around(container)
  local found
  while container do
    if container.collapsed then
      found = container
    end
    container = container.parent
  end
  return found
end

---Build the graph to draw of what is read.
---@param state mermaid_text.agentflow.State
---@return mermaid_text.Graph|nil
---@return mermaid_text.Error|nil err
local function build(state)
  nest_containers(state)
  local graph = Graph.new(state.graph.direction)

  ---Add the frame of `container`, after the ones it is in.
  ---@param container mermaid_text.agentflow.Container
  ---@return mermaid_text.Subgraph
  local function frame(container)
    local parent = container.parent and frame(container.parent)
    -- The ids of containers are unique, and no node of the graph has the one of a frame.
    return graph:subgraph(container.id) or graph:add_subgraph(container.id, container.title, parent) --[[@as mermaid_text.Subgraph]]
  end

  ---Add what is drawn for the node or the container `id`, a node or a frame.
  ---@param id string
  ---@return string id of what is drawn
  local function place(id)
    local container = state.by_id[id]
    local parent = container and container.parent
    if not container and not state.globals[id] then
      parent = state.member_of[id]
    end
    local collapsed = collapsed_around(container or parent)
    if collapsed then
      container, parent = collapsed, collapsed.parent
    end
    if container and container.filled and not collapsed then
      return frame(container).id
    elseif container then
      graph:add_node(container.id, container.title, CARD)
    else
      local node = state.graph:node(id) --[[@as mermaid_text.Node]]
      graph:add_node(id, node.label, node.shape)
    end
    local placed = container and container.id or id
    if parent then
      graph:add_member(frame(parent), placed)
    end
    return placed
  end

  -- The frames in the order they are opened in.
  local opened = util.copy(state.containers)
  table.sort(opened, function(a, b)
    return a.lnum < b.lnum
  end)
  ---@type table<string, string>
  local placed = {}
  for _, node in ipairs(state.graph.nodes) do
    placed[node.id] = place(node.id)
  end
  for _, container in ipairs(opened) do
    placed[container.id] = place(container.id)
  end
  for _, edge in ipairs(state.graph.edges) do
    local from, to = placed[edge.from], placed[edge.to]
    if from ~= to or edge.from == edge.to then
      local from_frame, to_frame = graph:subgraph(from), graph:subgraph(to)
      local from_in = from_frame or graph:subgraph_of(from)
      local to_in = to_frame or graph:subgraph_of(to)
      if (from_frame and Graph.within(to_in, from_frame)) or (to_frame and Graph.within(from_in, to_frame)) then
        local what = from == to and "links from a container to itself are"
          or "links between a container and what is in it are"
        return nil, errors.not_supported(what, state.links[edge.from .. "\0" .. edge.to])
      end
      graph:add_edge(from, to, edge --[[@as mermaid_text.EdgeOptions]])
    end
  end
  return graph
end

---Parse an agentflow.
---@param lines string[] the lines of the diagram, as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@param max_edges? integer the most links to read, those in collapsed containers included; nil for no limit
---@param max_containers? integer the most containers to read, the collapsed ones included; nil for no limit
---@return mermaid_text.Graph|nil graph
---@return mermaid_text.Error|nil err a short reason, with the line it is about when there is one
function M.parse(lines, measure, max_edges, max_containers)
  ---@type mermaid_text.agentflow.State|nil
  local state
  ---@type mermaid_text.agentflow.Scanner
  local scanner = { text = "", pos = 1, lnum = 0, measure = measure, lines = lines }
  while scanner.lnum < #lines do
    scanner.lnum = scanner.lnum + 1
    scanner.text, scanner.pos = util.trim(lines[scanner.lnum]), 1
    if scanner.text ~= "" then
      if not state then
        local direction, err = Scan.read_header(scanner, M.KEYWORDS)
        if not direction then
          return nil, err
        end
        state = {
          graph = Graph.new(direction),
          links = {},
          max_edges = max_edges,
          max_containers = max_containers,
          open = {},
          containers = {},
          by_id = {},
          member_of = {},
          globals = {},
          connectors = {},
          link_ids = {},
        }
      end
      local ok, err = Scan.read_statements(scanner, state, read_statement)
      if not ok then
        return nil, err
      end
    end
  end
  if not state then
    return nil, errors.syntax("the diagram is empty")
  end
  local open = state.open[#state.open]
  if open then
    local message = open.declared and "a container is not closed" or "a `global` block is not closed"
    return nil, errors.at_line(errors.syntax(message), open.lnum)
  end
  local graph, err = build(state)
  if graph and #graph.nodes == 0 then
    return nil, errors.syntax("the diagram has no nodes")
  end
  return graph, err
end

return M
