---@brief The parser of Mermaid flowcharts: the lines of a `flowchart` or `graph` diagram in, a
--- mermaid_text.Graph out. It reads the part of the syntax this package draws: the header with its
--- direction, nodes of the classic shapes (`A`, `A[Text]`, `A(Text)`, `A{Text}`, …) with quoted
--- text and entity codes, links of each kind (`-->`, `---`, `-.->`, `==>`, longer ones, with
--- arrowheads, circles or crosses on one end or both, alike or not, and labels), also several between two nodes and
--- one from a node to itself, chains of them, `&` between nodes,
--- subgraphs (`subgraph` … `end`, nested, with links to and from them) and `;`. What draws
--- nothing in any type, such as comments, is taken out before (lua/mermaid_text/source.lua).
--- Styles, classes and click actions are read and left out: this package does not apply them. Anything
--- else is an error that names the line and the construct, never a guess: a diagram this package cannot
--- draw right is left as its source. Errors are returned, not thrown.
---
--- A node is a member of the first subgraph to end that names it in its body, as in Mermaid: a
--- subgraph nested in another ends first, so a node both name is the inner one's. An id that names
--- a subgraph is that subgraph wherever it is used, also in a link written before the subgraph.
--- A subgraph at the top that another one's body names is nested in that one, the first to end
--- that names it, as in Mermaid: `subgraph two; one; end` puts the subgraph `one` in `two`.
---
--- A type written in this syntax with rules of its own passes them as a dialect: the lanes of a swimlane
--- diagram are the subgraphs at the top. A lane without nodes is left out.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Graph = require("mermaid_text.graph")
local Source = require("mermaid_text.source")
local errors = require("mermaid_text.errors")
local Text = require("mermaid_text.text")
local util = require("mermaid_text.util")

local clip, label_lines = Text.clip, Text.label_lines

local M = {}

---The words a flowchart may start with.
---@type string[]
M.KEYWORDS = { "flowchart", "graph" }

---What another diagram type written in this syntax changes.
---@class mermaid_text.flowchart.Dialect
---@field keywords string[] the words its diagrams start with
---@field lanes? boolean the subgraphs at the top are lanes; default false

---@type mermaid_text.flowchart.Dialect
local FLOWCHART = { keywords = M.KEYWORDS }

---The directions of the header, and what the graph calls them (`TD` is another name of `TB`).
---@type table<string, mermaid_text.Direction>
local DIRECTIONS = { TD = "TB", TB = "TB", BT = "BT", LR = "LR", RL = "RL" }

---Mermaid's other names of the directions, which this package does not read.
---@type table<string, boolean>
local OTHER_DIRECTIONS = { [">"] = true, ["<"] = true, ["^"] = true, v = true, BR = true }

---Statements that are not nodes and links and that this package does not read, and what to call them in
---an error.
---@type table<string, string>
local STATEMENTS = {
  direction = "direction statements are",
}

---Statements that only style the diagram or make it clickable: skipped to the `;` or the end of
---the line that ends them, as they may hold `:`, `,` and quoted text of their own.
---@type table<string, boolean>
local IGNORED = { style = true, classDef = true, class = true, linkStyle = true, click = true }

---The shapes of a node, by the brackets around its text. The longer opener of two that start
---alike comes first.
---@type { [1]: string, [2]: string, [3]: mermaid_text.Shape }[]
local SHAPES = {
  { "([", "])", "stadium" },
  { "[[", "]]", "subroutine" },
  { "[(", ")]", "cylinder" },
  { "((", "))", "circle" },
  { "{{", "}}", "hexagon" },
  { "[", "]", "rect" },
  { "(", ")", "round" },
  { "{", "}", "rhombus" },
}

---The openers of shapes this package does not draw: a double circle, an ellipse, a flag, the
---parallelograms and trapezoids, and a shape object. Looked for before SHAPES, as some start like
---one of those.
---@type string[]
local OTHER_SHAPES = { "(((", "(-", ">", "[/", "[\\", "@{" }

---What the end of a link has, by the character after its line, and by the one before it.
---@type table<string, mermaid_text.Head>
local HEADS = { [">"] = "arrow", o = "circle", x = "cross" }
---@type table<string, mermaid_text.Head>
local TAILS = { ["<"] = "arrow", o = "circle", x = "cross" }

-- The bytes of a node id: letters, digits, `_`, and the bytes of any non-ASCII character.
local ID = "^([%w_\128-\255]+)()"

-- The characters unquoted text in a node's brackets may not have: Mermaid reads them as brackets.
local NODE_TEXT = '^[^%[%]%(%){}"]*()'
-- The characters unquoted text between the bars of a link may not have.
local BAR_TEXT = '^[^|"]*()'

---The line being read, and how far it is read.
---@class mermaid_text.flowchart.Scanner
---@field text string the line, trimmed
---@field pos integer byte index of the next character to read
---@field lnum integer the line's number in the diagram, from 1
---@field measure mermaid_text.Measure what cuts the text an error quotes

---A subgraph whose `end` is not read yet.
---@class mermaid_text.flowchart.Open
---@field subgraph mermaid_text.Subgraph
---@field lnum integer the line of its `subgraph` statement
---@field mentioned string[] the ids its statements name, in order, once each
---@field seen table<string, boolean>

---What the parser keeps while it reads, besides the graph.
---@class mermaid_text.flowchart.State
---@field graph mermaid_text.Graph
---@field open mermaid_text.flowchart.Open[] the subgraphs being read, the innermost last
---@field closed mermaid_text.flowchart.Open[] the subgraphs read, in the order of their `end`
---@field outlined table<string, integer> the ids given a text or a shape, with the line of the first time
---@field links table<string, integer> the line of each link between a subgraph and another end, by "from\0to"
---@field max_edges? integer the most edges the graph may have; nil for no limit

---A link as it is read, before it joins its nodes.
---@class mermaid_text.flowchart.Link: mermaid_text.EdgeOptions
---@field line mermaid_text.Line
---@field length integer

---A syntax error on the scanner's line.
---@param scanner mermaid_text.flowchart.Scanner
---@param message string
---@return nil
---@return mermaid_text.Error
local function fail(scanner, message)
  return nil, errors.at_line(errors.syntax(message), scanner.lnum)
end

---@param scanner mermaid_text.flowchart.Scanner
---@param what string the construct, with its verb: "invisible links are"
---@return nil
---@return mermaid_text.Error
local function unsupported(scanner, what)
  return nil, errors.not_supported(what, scanner.lnum)
end

---The error for `raw`, the text of a node or a title, that has no line to draw. Mermaid draws a blank
---one (`A[ ]`), but does not parse one without any character (`A[]`).
---@param scanner mermaid_text.flowchart.Scanner
---@param raw string
---@param message string
---@return nil
---@return mermaid_text.Error
local function no_text(scanner, raw, message)
  local err = raw == "" and errors.syntax(message) or errors.unsupported(message)
  return nil, errors.at_line(err, scanner.lnum)
end

---The error for an id that names a node and a subgraph, which Mermaid draws.
---@param scanner mermaid_text.flowchart.Scanner
---@param id string
---@return nil
---@return mermaid_text.Error
local function names_both(scanner, id)
  local err = errors.unsupported(('"%s" names a node and a subgraph'):format(clip(id, scanner.measure)))
  return nil, errors.at_line(err, scanner.lnum)
end

---The error for text that is no flowchart syntax this package knows, from the scanner's position on.
---@param scanner mermaid_text.flowchart.Scanner
---@param known? boolean the text is a construct Mermaid draws: `unsupported`, not `syntax`
---@return nil
---@return mermaid_text.Error
local function cannot_parse(scanner, known)
  return nil, errors.cannot_parse(scanner.text:sub(scanner.pos), scanner.measure, scanner.lnum, known)
end

---@param scanner mermaid_text.flowchart.Scanner
local function skip_spaces(scanner)
  scanner.pos = scanner.text:match("^%s*()", scanner.pos)
end

---Read text and the `closer` after it, from the scanner's position: `"quoted"`, which may hold
---any character but `"`, or unquoted text of the characters `chars` allows.
---@param scanner mermaid_text.flowchart.Scanner
---@param closer string
---@param chars string a pattern that matches the allowed characters from its start and gives the position after them
---@return string|nil raw the text, without the quotes; nil when there is no such text or on an error
---@return mermaid_text.Error|nil err
local function read_text(scanner, closer, chars)
  local text, pos = scanner.text, scanner.pos
  if text:sub(pos, pos + 1) == '"`' then
    return unsupported(scanner, "markdown strings are")
  end
  local raw, stop
  if text:sub(pos, pos) == '"' then
    local quote = text:find('"', pos + 1, true)
    if quote then
      raw, stop = text:sub(pos + 1, quote - 1), quote + 1
    end
  else
    stop = text:match(chars, pos)
    raw = text:sub(pos, stop - 1)
  end
  if not raw or text:sub(stop, stop + #closer - 1) ~= closer then
    return nil
  end
  scanner.pos = stop + #closer
  return raw
end

---The shape and text of a node, as they are read.
---@class mermaid_text.flowchart.Outline
---@field shape mermaid_text.Shape
---@field label string[]

---Read the shape and text of a node at the scanner's position, if it has them.
---@param scanner mermaid_text.flowchart.Scanner
---@return mermaid_text.flowchart.Outline|false|nil outline false when the node has no brackets, nil on an error
---@return mermaid_text.Error|nil err
local function read_shape(scanner)
  local text, pos = scanner.text, scanner.pos
  for _, opener in ipairs(OTHER_SHAPES) do
    if text:sub(pos, pos + #opener - 1) == opener then
      return unsupported(scanner, "node shapes are")
    end
  end
  for _, shape in ipairs(SHAPES) do
    local opener, closer, name = shape[1], shape[2], shape[3]
    if text:sub(pos, pos + #opener - 1) == opener then
      scanner.pos = pos + #opener
      local raw, err = read_text(scanner, closer, NODE_TEXT)
      if err then
        return nil, err
      end
      if not raw then
        scanner.pos = pos
        return cannot_parse(scanner)
      end
      local label = label_lines(raw)
      if not label then
        return no_text(scanner, raw, "a node has an empty label")
      end
      return { shape = name, label = label }
    end
  end
  return false
end

---Read a node at the scanner's position and add it to the graph, and to what the innermost open
---subgraph names. A class after it (`A:::name`) is skipped. The id of a subgraph is no node: it
---is returned as it is.
---@param scanner mermaid_text.flowchart.Scanner
---@param state mermaid_text.flowchart.State
---@return string|nil id
---@return mermaid_text.Error|nil err
local function read_node(scanner, state)
  local graph = state.graph
  local text = scanner.text
  local id, stop = text:match(ID, scanner.pos)
  if not id then
    if scanner.pos > #text then
      return fail(scanner, "a link has no node after it")
    end
    return cannot_parse(scanner)
  end
  scanner.pos = stop
  local outline, err = read_shape(scanner)
  if outline == nil then
    return nil, err
  end
  local class_end = text:match("^:::[%w_]+()", scanner.pos)
  if class_end then
    -- A class name may have dashes between its words, but not the dashes of a link right after
    -- it: `A:::foo-->B`, `A:::my-class-.->B`.
    while text:match("^%-[%w_]", class_end) do
      class_end = text:match("^%-[%w_]+()", class_end)
    end
    scanner.pos = class_end
  end
  if outline then
    if graph:subgraph(id) then
      return names_both(scanner, id)
    end
    state.outlined[id] = state.outlined[id] or scanner.lnum
    graph:add_node(id, outline.label, outline.shape)
  elseif not graph:subgraph(id) then
    graph:add_node(id)
  end
  local open = state.open[#state.open]
  if open and not open.seen[id] then
    open.seen[id] = true
    open.mentioned[#open.mentioned + 1] = id
  end
  return id
end

---Read nodes joined by `&` (`A & B`), or a single node.
---@param scanner mermaid_text.flowchart.Scanner
---@param state mermaid_text.flowchart.State
---@return string[]|nil ids
---@return mermaid_text.Error|nil err
local function read_group(scanner, state)
  local ids = {}
  local seen = {}
  while true do
    local id, err = read_node(scanner, state)
    if not id then
      return nil, err
    end
    -- A node named twice in a group is linked once: the edges of a link are then as many as
    -- its pairs of ends, which bounds the work of a long group.
    if not seen[id] then
      seen[id] = true
      ids[#ids + 1] = id
    end
    local after = scanner.text:match("^%s*&%s*()", scanner.pos)
    if not after then
      return ids
    end
    scanner.pos = after
    if scanner.pos > #scanner.text then
      return fail(scanner, "`&` has no node after it")
    end
  end
end

---Read the line of a link from `pos`: `-->` and `---` (normal), `-.->` and `-.-` (dotted), `==>`
---and `===` (thick), the longer forms of each, and the character of the head after it.
---@param text string
---@param pos integer
---@return mermaid_text.Line|nil line nil when no line starts at `pos`
---@return integer count the dashes, dots or equals signs that make its length
---@return string head the character after the line, "" at the end of the text
---@return integer stop the position after the line
local function read_line(text, pos)
  local dots, stop = text:match("^%-(%.+)%-()", pos)
  ---@type mermaid_text.Line|nil
  local line
  local count = 0
  if dots then
    line, count = "dotted", #dots
  else
    local run
    run, stop = text:match("^(%-%-+)()", pos)
    if run then
      line, count = "normal", #run
    else
      run, stop = text:match("^(==+)()", pos)
      if run then
        line, count = "thick", #run
      end
    end
  end
  if not line then
    return nil, 0, "", pos
  end
  return line, count, text:sub(stop, stop), stop
end

---The length of a link, Mermaid's way: one rank for the shortest form (`-->`, `---`, `-.->`,
---`==>`), one more for each dash, dot or equals sign more.
---@param line mermaid_text.Line
---@param count integer the dashes, dots or equals signs
---@param head? mermaid_text.Head
---@return integer
local function link_length(line, count, head)
  if line == "dotted" then
    return count
  end
  -- An open link ends in one more `-` or `=` than one with a head: `---` is as long as `-->`.
  return head and count - 1 or count - 2
end

---Read the text of a link written inside it (`-- text -->`, `-. text .->`, `== text ==>`), from
---the scanner's position after its opening part, and the closing part.
---@param scanner mermaid_text.flowchart.Scanner
---@param line mermaid_text.Line
---@return mermaid_text.flowchart.Link|nil link without its tail; nil when it does not parse
---@return mermaid_text.Error|nil err
---@return boolean|nil blank whether it does not parse for its text, which is blank but not empty
local function read_inner_label(scanner, line)
  local text = scanner.text
  skip_spaces(scanner)
  -- Quoted text may hold what would close the link: look for the closing part after the quote.
  local from = text:match('^"[^"]*"()', scanner.pos) or scanner.pos
  local finish, closer
  if line == "dotted" then
    finish = text:find("%-?%.+%-", from)
    closer = "^%-?(%.+)%-()"
  elseif line == "thick" then
    finish = text:find("==", from, true)
    closer = "^(==+)()"
  else
    finish = text:find("--", from, true)
    closer = "^(%-%-+)()"
  end
  if not finish then
    return nil
  end
  local raw = util.trim(text:sub(scanner.pos, finish - 1))
  if raw:sub(1, 2) == '"`' then
    return unsupported(scanner, "markdown strings are")
  end
  local quoted = raw:match('^"(.*)"$')
  raw = quoted or raw
  if raw:find('"', 1, true) then
    return nil
  end
  local run, stop = text:match(closer, finish)
  local head = HEADS[text:sub(stop, stop)]
  -- `--` alone does not close a link: `---`, `-->`, `--o` or `--x` does.
  if line ~= "dotted" and not head and #run < 3 then
    return nil
  end
  local label = label_lines(raw)
  if not label then
    return nil, nil, raw ~= ""
  end
  scanner.pos = head and stop + 1 or stop
  return { line = line, head = head, length = link_length(line, #run, head), label = label }
end

---Read what follows a group of nodes: a link, or the end of the statement.
---@param scanner mermaid_text.flowchart.Scanner
---@return mermaid_text.flowchart.Link|false|nil link false at the end of the statement, nil on an error
---@return mermaid_text.Error|nil err
local function read_link(scanner)
  skip_spaces(scanner)
  local text, start = scanner.text, scanner.pos
  local rest = text:sub(start)
  if rest == "" or rest:sub(1, 1) == ";" then
    return false
  end
  if rest:match("^~~~") then
    return unsupported(scanner, "invisible links are")
  end
  if rest:match("^[%w_]+@") then
    return unsupported(scanner, "edge ids are")
  end
  local pos = start
  local first = text:sub(pos, pos)
  ---@type mermaid_text.Head|nil
  local tail
  -- `o` and `x` are heads only right before a line: else they are the id of a node.
  if TAILS[first] and (first == "<" or text:match("^[%-=]", pos + 1)) then
    tail = TAILS[first]
    pos = pos + 1
  end
  local line, count, head_char, stop = read_line(text, pos)
  local head = HEADS[head_char]
  -- The line of a link whose text is inside it: `--`, `-.` or `==` before the text.
  ---@type mermaid_text.Line|nil
  local opener
  if not line then
    local after = text:match("^%-%.()", pos)
    if not after then
      return cannot_parse(scanner)
    end
    opener, stop = "dotted", after
  elseif line ~= "dotted" and not head and count == 2 then
    -- `--` or `==` alone: text follows. A dotted line has its opener above; `-..-` is a link.
    opener = line
  end
  ---@type mermaid_text.flowchart.Link|nil
  local link
  -- Whether the link has a text without a line to draw, which Mermaid accepts: `A -->| | B`.
  ---@type boolean|nil
  local blank
  if opener then
    scanner.pos = stop
    local err
    link, err, blank = read_inner_label(scanner, opener)
    if err then
      return nil, err
    end
  elseif line then
    scanner.pos = head and stop + 1 or stop
    link = { line = line, head = head, length = link_length(line, count, head) }
    local bar = text:match("^%s*|()", scanner.pos)
    if bar then
      scanner.pos = bar
      local raw, err = read_text(scanner, "|", BAR_TEXT)
      if err then
        return nil, err
      end
      link.label = raw and label_lines(raw)
      if not link.label then
        link = nil
        blank = raw ~= nil and raw ~= ""
      end
    end
  end
  if not link or (tail and not link.head) then
    -- A head only at the start of a link: Mermaid accepts it and draws a line without a head. (It also
    -- leaves out a start that differs from the end, which this package draws as it is written.)
    scanner.pos = start
    return cannot_parse(scanner, link ~= nil or blank)
  end
  link.tail = tail
  skip_spaces(scanner)
  return link
end

---Whether a link follows the word of `text` that ends before `after`.
---@param text string
---@param after integer
---@return boolean
local function is_link(text, after)
  return text:match("^%s*[%-=~<&]", after) ~= nil or text:match("^%s*[ox][%-=]", after) ~= nil
end

---Whether the word of `text` that ends before `after` is the keyword of a statement, not the
---id of a node: the statement ends there, or a space and something other than a link follow.
---@param text string
---@param after integer
---@return boolean
local function is_keyword(text, after)
  local following = text:match("^%s*(.?)", after)
  if following == "" or following == ";" then
    return true
  end
  return text:match("^%s", after) ~= nil and not following:match("[%-=~<&]")
end

---The position of the `;` that ends the statement in which `pos` is, or after the end of `text`:
---a `;` in a quoted string is part of the statement.
---@param text string
---@param pos integer
---@return integer
local function statement_end(text, pos)
  while true do
    local found = text:find('[;"]', pos)
    if not found or text:sub(found, found) == ";" then
      return found or #text + 1
    end
    local close = text:find('"', found + 1, true)
    if not close then
      return #text + 1
    end
    pos = close + 1
  end
end

---Read the rest of a `subgraph` statement, from the scanner's position after the keyword: an id
---(`one`), an id and a title in brackets (`one [Title]`, `one["Title"]`), a quoted title
---(`"Title"`), or a title of words (`Title with spaces`), which is then the id too.
---@param scanner mermaid_text.flowchart.Scanner
---@return string|nil id
---@return string[]|mermaid_text.Error|nil title the lines of the title; the error when there is no id
local function read_subgraph_header(scanner)
  skip_spaces(scanner)
  local text = scanner.text
  if scanner.pos > #text then
    -- Mermaid draws one without a title.
    return nil, errors.at_line(errors.unsupported("a subgraph has no name"), scanner.lnum)
  end
  local id, stop = text:match(ID, scanner.pos)
  local bracket = id and text:match("^%s*%[()", stop)
  ---@type string|nil
  local raw
  if bracket then
    scanner.pos = bracket
    local err
    raw, err = read_text(scanner, "]", NODE_TEXT)
    if err then
      return nil, err
    end
    if not raw then
      scanner.pos = bracket - 1
      return cannot_parse(scanner)
    end
  elseif text:sub(scanner.pos, scanner.pos) == '"' then
    local err
    raw, err = read_text(scanner, "", NODE_TEXT)
    if err then
      return nil, err
    end
    if not raw then
      return cannot_parse(scanner)
    end
  else
    -- Words up to the end of the statement: the title, and the id.
    local words_end = text:match('^[^%[%]%(%){}"|;]*()', scanner.pos)
    if words_end <= #text and text:sub(words_end, words_end) ~= ";" then
      scanner.pos = words_end
      return cannot_parse(scanner)
    end
    raw = text:sub(scanner.pos, words_end - 1)
    scanner.pos = words_end
  end
  skip_spaces(scanner)
  -- The statement ends with the line or a `;`, and the next one may follow on the line.
  if scanner.pos <= #text and text:sub(scanner.pos, scanner.pos) ~= ";" then
    return cannot_parse(scanner)
  end
  local title = label_lines(raw)
  if not title then
    return no_text(scanner, raw, "a subgraph has an empty title")
  end
  return bracket and id or table.concat(title, " "), title
end

---Read a `subgraph` statement: open a subgraph, nested in the innermost open one.
---@param scanner mermaid_text.flowchart.Scanner
---@param state mermaid_text.flowchart.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function open_subgraph(scanner, state)
  local id, title = read_subgraph_header(scanner)
  if not id then
    return nil, title --[[@as mermaid_text.Error]]
  end
  ---@cast title string[]
  local graph = state.graph
  if state.outlined[id] then
    return names_both(scanner, id)
  end
  -- A link before the subgraph named it as a node.
  graph:remove_node(id)
  local parent = state.open[#state.open]
  local subgraph, err = graph:add_subgraph(id, title, parent and parent.subgraph)
  if not subgraph then
    return nil, errors.at_line(err --[[@as mermaid_text.Error]], scanner.lnum)
  end
  if parent and not parent.seen[id] then
    parent.seen[id] = true
    parent.mentioned[#parent.mentioned + 1] = id
  end
  state.open[#state.open + 1] = { subgraph = subgraph, lnum = scanner.lnum, mentioned = {}, seen = {} }
  return true
end

---Read one statement into the graph: a chain of nodes, or groups of nodes joined by `&`, joined by
---links, or the start or the end of a subgraph. A link joins every node of the group before it to
---every node of the group after it.
---@param scanner mermaid_text.flowchart.Scanner
---@param state mermaid_text.flowchart.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_statement(scanner, state)
  local graph = state.graph
  local word, after = scanner.text:match("^([%w_]+)()", scanner.pos)
  -- A keyword starts a statement, unless a link follows it: then it is the id of a node.
  if word and (STATEMENTS[word] or IGNORED[word]) and is_keyword(scanner.text, after) then
    if IGNORED[word] then
      if word == "style" then
        -- Mermaid adds the node a style is for, which may be named nowhere else.
        local id = scanner.text:match("^%s+([%w_\128-\255]+)", after)
        if id and not graph:subgraph(id) then
          graph:add_node(id)
        end
      end
      scanner.pos = statement_end(scanner.text, after)
      return true
    end
    return unsupported(scanner, STATEMENTS[word])
  end
  if
    word == "subgraph"
    and (after > #scanner.text or scanner.text:match("^%s", after))
    and not is_link(scanner.text, after)
  then
    scanner.pos = after
    return open_subgraph(scanner, state)
  end
  if word == "end" and is_keyword(scanner.text, after) then
    local open = table.remove(state.open)
    if not open then
      return fail(scanner, "`end` without a subgraph")
    end
    state.closed[#state.closed + 1] = open
    scanner.pos = after
    return true
  end
  local froms, err = read_group(scanner, state)
  while froms do
    local link
    link, err = read_link(scanner)
    if not link then
      -- The end of the statement, or an error.
      return link == false or nil, err
    end
    local tos
    tos, err = read_group(scanner, state)
    if not tos then
      return nil, err
    end
    for _, from in ipairs(froms) do
      for _, to in ipairs(tos) do
        graph:add_edge(from, to, link)
        local key = from .. "\0" .. to
        state.links[key] = state.links[key] or scanner.lnum
        -- Stop at once: groups joined by `&` multiply into edges, `A & … --> B & …` of a
        -- thousand nodes on each side into a million.
        if state.max_edges and #graph.edges > state.max_edges then
          return nil, errors.too_large(("too large to draw (more than %d edges)"):format(state.max_edges))
        end
      end
    end
    froms = tos
  end
  return nil, err
end

---Read the statements from the scanner's position to the end of its line.
---@param scanner mermaid_text.flowchart.Scanner
---@param state mermaid_text.flowchart.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_statements(scanner, state)
  while true do
    scanner.pos = scanner.text:match("^[%s;]*()", scanner.pos)
    if scanner.pos > #scanner.text then
      return true
    end
    local ok, err = read_statement(scanner, state)
    if not ok then
      return nil, err
    end
  end
end

---Read the header: the diagram's keyword and its direction.
---@param scanner mermaid_text.flowchart.Scanner
---@param keywords string[]
---@return mermaid_text.Direction|nil
---@return mermaid_text.Error|nil err
local function read_header(scanner, keywords)
  local word, stop = scanner.text:match("^([^%s;]+)()")
  if not Source.is_keyword(word, keywords) then
    return nil, errors.unknown_type(word, scanner.measure)
  end
  scanner.pos = stop
  skip_spaces(scanner)
  local direction, after = scanner.text:match("^([^%s;]+)()", scanner.pos)
  if not direction then
    -- Mermaid draws a diagram without a direction top-down.
    return "TB"
  end
  if not DIRECTIONS[direction] then
    local message = ('unknown direction "%s"'):format(clip(direction, scanner.measure))
    local err = OTHER_DIRECTIONS[direction] and errors.unsupported(message) or errors.syntax(message)
    return nil, errors.at_line(err, scanner.lnum)
  end
  scanner.pos = after
  skip_spaces(scanner)
  if scanner.pos <= #scanner.text and scanner.text:sub(scanner.pos, scanner.pos) ~= ";" then
    return cannot_parse(scanner)
  end
  return DIRECTIONS[direction]
end

---Whether a node is in `subgraph`, at any depth.
---@param subgraph mermaid_text.Subgraph
---@return boolean
local function has_nodes(subgraph)
  if #subgraph.nodes > 0 then
    return true
  end
  for _, child in ipairs(subgraph.children) do
    if has_nodes(child) then
      return true
    end
  end
  return false
end

---Take the lanes without nodes out of the graph. A link to or from a lane as a whole is an error: a lane
---is as long as the diagram, so no line can meet its start or its end.
---@param state mermaid_text.flowchart.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function resolve_lanes(state)
  local graph = state.graph
  for _, edge in ipairs(graph.edges) do
    for _, id in ipairs({ edge.from, edge.to }) do
      local subgraph = graph:subgraph(id)
      -- A subgraph in a lane without nodes stays, to be refused as an empty one.
      if subgraph and not subgraph.parent then
        return nil, errors.not_supported("links to or from a lane are", state.links[edge.from .. "\0" .. edge.to])
      end
    end
  end
  ---@type table<mermaid_text.Subgraph, boolean>
  local linked = {}
  for _, edge in ipairs(graph.edges) do
    for _, id in ipairs({ edge.from, edge.to }) do
      local subgraph = graph:subgraph(id)
      while subgraph do
        linked[subgraph] = true
        subgraph = subgraph.parent
      end
    end
  end
  local empty = util.filter(graph.subgraphs, function(subgraph)
    return not subgraph.parent and not linked[subgraph] and not has_nodes(subgraph)
  end)
  for _, lane in ipairs(empty) do
    graph:remove_subgraph(lane)
  end
  return true
end

---Give the subgraphs their members, now that every id is known to be a node or a subgraph: each
---subgraph, in the order of their `end`, takes the nodes its statements named that no subgraph
---took before, and the subgraphs they named that are at the top, unless that one is the subgraph
---or a subgraph it is in. Then check what a layout cannot draw: an empty subgraph, and a link between a
---subgraph and itself, or a node or a subgraph inside it.
---@param state mermaid_text.flowchart.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function resolve_subgraphs(state)
  local graph = state.graph
  local lnums = {}
  for _, closed in ipairs(state.closed) do
    lnums[closed.subgraph] = closed.lnum
    for _, id in ipairs(closed.mentioned) do
      local named = graph:subgraph(id)
      if graph:node(id) then
        graph:add_member(closed.subgraph, id)
      elseif named and not named.parent and not Graph.within(closed.subgraph, named) then
        graph:nest(named, closed.subgraph)
      end
    end
  end
  if graph.lanes then
    local ok, err = resolve_lanes(state)
    if not ok then
      return nil, err
    end
  end
  for _, subgraph in ipairs(graph.subgraphs) do
    if not has_nodes(subgraph) then
      -- Mermaid draws it as a node.
      return nil, errors.at_line(errors.unsupported("a subgraph is empty"), lnums[subgraph])
    end
  end
  for _, edge in ipairs(graph.edges) do
    local from, to = graph:subgraph(edge.from), graph:subgraph(edge.to)
    -- The subgraph of each end: its own for a subgraph, the one it is in for a node.
    local from_in = from or graph:subgraph_of(edge.from)
    local to_in = to or graph:subgraph_of(edge.to)
    if (from and Graph.within(to_in, from)) or (to and Graph.within(from_in, to)) then
      local lnum = state.links[edge.from .. "\0" .. edge.to]
      local what = from and from == to and "links from a subgraph to itself"
        or "links between a subgraph and its own nodes"
      local err = errors.unsupported(what .. " are not supported yet")
      return nil, errors.at_line(err, lnum)
    end
  end
  return true
end

---Parse a flowchart, or a diagram of another type in its syntax.
---@param lines string[] the lines of the diagram, as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@param max_edges? integer the most edges to read: the parse stops at one more, with the reason
---"too large to draw (more than … edges)"; nil for no limit
---@param dialect? mermaid_text.flowchart.Dialect the rules of another type; nil for a flowchart
---@return mermaid_text.Graph|nil graph
---@return mermaid_text.Error|nil err a short reason, with the line it is about when there is one
function M.parse(lines, measure, max_edges, dialect)
  dialect = dialect or FLOWCHART
  ---@type mermaid_text.flowchart.State|nil
  local state
  for lnum, line in ipairs(lines) do
    local text = util.trim(line)
    if text ~= "" then
      ---@type mermaid_text.flowchart.Scanner
      local scanner = { text = text, pos = 1, lnum = lnum, measure = measure }
      if not state then
        local direction, err = read_header(scanner, dialect.keywords)
        if not direction then
          return nil, err
        end
        state = {
          graph = Graph.new(direction),
          open = {},
          closed = {},
          outlined = {},
          links = {},
          max_edges = max_edges,
        }
        state.graph.lanes = dialect.lanes
      end
      local ok, err = read_statements(scanner, state)
      if not ok then
        return nil, err
      end
    end
  end
  if not state then
    return nil, errors.syntax("the diagram is empty")
  end
  if #state.open > 0 then
    return nil, errors.at_line(errors.syntax("a subgraph is not closed"), state.open[#state.open].lnum)
  end
  local ok, err = resolve_subgraphs(state)
  if not ok then
    return nil, err
  end
  if #state.graph.nodes == 0 then
    if dialect.lanes then
      -- Mermaid draws lanes without nodes, and a diagram without lanes.
      return nil, errors.unsupported("the diagram has no nodes")
    end
    return nil, errors.syntax("the diagram has no nodes")
  end
  return state.graph
end

return M
