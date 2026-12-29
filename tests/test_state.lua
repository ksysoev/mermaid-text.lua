-- State diagrams: the parser (lua/mermaid_text/state.lua), the drawing of what only they have (marks, bars, notes and
-- regions: lua/mermaid_text/layout.lua) and the limits (lua/mermaid_text/types/state.lua). More drawings are in
-- tests/diagram_samples.lua. The modules touch no buffer: the cases run in the runner, without a child Neovim.

local MiniTest = require("mini.test")

local Graph = require("mermaid_text.graph")
local check = require("tests.check")
local layout = require("mermaid_text.layout")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read
local state = require("mermaid_text.state")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local DIRECTIONS = { "TB", "BT", "LR", "RL" }

local function parse(...)
  local source = assert(read(table.concat({ "stateDiagram-v2", ... }, "\n"), neovim))
  return state.parse(source.lines, neovim, nil, source.left_out)
end

-- The graph of a diagram that parses.
local function graph_of(...)
  local graph, err = parse(...)
  return assert(graph, err and err.message)
end

-- The drawing of a diagram, whose graph passes tests/check.lua in every direction.
local function draw(...)
  local graph = graph_of(...)
  local own = graph.direction
  for _, direction in ipairs(DIRECTIONS) do
    graph.direction = direction
    eq({ direction, check.problem(graph) }, { direction, nil })
  end
  graph.direction = own
  local canvas = assert(layout.draw(graph, neovim))
  return canvas:lines()
end

-- The nodes of a graph as "id shape text", by the scope they are in: "Outer/id ..." for a member of Outer.
local function nodes_of(graph)
  local nodes = {}
  for index, node in ipairs(graph.nodes) do
    local subgraph = graph:subgraph_of(node.id)
    nodes[index] = ("%s%s %s %s"):format(
      subgraph and subgraph.id .. "/" or "",
      node.id,
      node.shape,
      table.concat(node.label, "|")
    )
  end
  return nodes
end

local function edges_of(graph)
  local edges = {}
  for index, edge in ipairs(graph.edges) do
    edges[index] = check.edge_key(edge.from, edge.to, edge.tail, edge.head, edge.line, edge.label)
  end
  return edges
end

T["parse()"] = MiniTest.new_set()

T["parse()"]["reads states with and without a text"] = function()
  local graph = graph_of("A", "B : Some text", 'state "Quoted text" as C', "state D : Text", 'state "x<br>y" as E')
  eq(nodes_of(graph), {
    "A round A",
    "B round Some text",
    "C round Quoted text",
    "D round Text",
    "E round x|y",
  })
end

T["parse()"]["reads the texts after the first as rows under it"] = function()
  local graph = graph_of("A : Title", "A : one", "A : two\\nthree")
  eq(graph.nodes[1].label, { "Title" })
  eq(graph.nodes[1].sections, { { rows = { { "one" }, { "two" }, { "three" } } } })
end

T["parse()"]["reads transitions"] = function()
  local graph = graph_of("A --> B", "A-->B:text", "B --> B : again #amp; again; C --> A", "A --> A")
  eq(edges_of(graph), { "A>B", 'A>B "text"', 'B>B "again & again"', "C>A", "A>A" })
end

T["parse()"]["reads `[*]` as the start and the end of its scope"] = function()
  local graph = graph_of("[*] --> A", "A --> [*]", "state A {", "[*] --> x", "x --> [*]", "--", "[*] --> y", "}")
  eq(edges_of(graph), {
    "[*]:start:>A",
    "A>[*]:end:",
    "[*]:start:A:1>x",
    "x>[*]:end:A:1",
    "[*]:start:A:2>y",
  })
  eq(nodes_of(graph), {
    "[*]:start: start ",
    "[*]:end: end ",
    "A:1/[*]:start:A:1 start ",
    "A:1/x round x",
    "A:1/[*]:end:A:1 end ",
    "A:2/[*]:start:A:2 start ",
    "A:2/y round y",
  })
end

-- The subgraphs of a graph as "parent/id title", regions as "parent/id *".
local function frames_of(graph)
  local frames = {}
  for index, subgraph in ipairs(graph.subgraphs) do
    local parent = subgraph.parent and subgraph.parent.id .. "/" or ""
    frames[index] = ("%s%s %s"):format(
      parent,
      subgraph.id,
      subgraph.region and "*" or table.concat(subgraph.title, "|")
    )
  end
  return frames
end

T["parse()"]["reads composite states, wherever they are named first"] = function()
  local graph =
    graph_of("In --> Z", "state Out {", 'state "The inner" as In { a }', "}", "Out : The outer", "state Z", "{ z", "}")
  eq(frames_of(graph), { "Out The outer", "Out/In The inner", "Z Z" })
  eq(nodes_of(graph), { "In/a round a", "Z/z round z" })
end

T["parse()"]["reads a composite state on one line"] = function()
  local graph = graph_of("state A { x --> y }", "A --> B")
  eq(nodes_of(graph), { "A/x round x", "A/y round y", "B round B" })
end

T["parse()"]["keeps a state in the last composite state that names it"] = function()
  local graph = graph_of("x", "state A {", "x --> a", "}", "state B {", "x --> b", "}", "x --> c")
  eq(nodes_of(graph), { "B/x round x", "A/a round a", "B/b round b", "c round c" })
end

T["parse()"]["never puts composite states in each other"] = function()
  local graph = graph_of("state A {", "a", "B", "}", "state B {", "b", "A", "}")
  eq(frames_of(graph), { "A A", "A/B B" })
end

T["parse()"]["reads a composite state without states as a plain one"] = function()
  eq(nodes_of(graph_of("state A {", "}", "A --> B")), { "A round A", "B round B" })
  -- Nor is a region without states drawn: one region is none.
  eq(frames_of(graph_of("state A {", "a", "--", "}")), { "A A" })
end

T["parse()"]["reads the parts of a composite state that is written twice"] = function()
  eq(nodes_of(graph_of("state A {", "a", "}", "state A {", "b", "}")), { "A/a round a", "A/b round b" })
end

T["parse()"]["reads choices, forks and joins"] = function()
  local graph = graph_of("a --> c", "state c <<choice>>", "state f <<fork>>", "state j<<JOIN>>", "state k [[join]]")
  eq(nodes_of(graph), { "a round a", "c rhombus  ", "f bar ", "j bar ", "k bar " })
end

T["parse()"]["reads notes"] = function()
  local graph = graph_of(
    "note left of A : one: line",
    "note right of A",
    "",
    "  two",
    "",
    "  lines<br>and more",
    "end note",
    "NOTE Right Of B:x"
  )
  eq(graph:node("A").notes, {
    { side = "left", text = { "one: line" } },
    { side = "right", text = { "two", "", "lines", "and more" } },
  })
  eq(graph:node("B").notes, { { side = "right", text = { "x" } } })
end

T["parse()"]["reads a note without a text as a blank one"] = function()
  local graph = graph_of("note left of A : <br>", "A --> B")
  eq(graph:node("A").notes, { { side = "left", text = { "" } } })
  eq(edges_of(graph), { "A>B" })
end

T["parse()"]["reads a note of several lines after a colon"] = function()
  local graph = graph_of("note right of A:", "  text", "end notes are short", "end note", "A --> B")
  eq(graph:node("A").notes, { { side = "right", text = { "text", "end notes are short" } } })
  eq(edges_of(graph), { "A>B" })
end

T["parse()"]["reads comments after the brace of a composite state"] = function()
  local graph = graph_of("state A { %% for {id}", "x", "}", "state B { %% closes with }", "y", "}")
  eq(nodes_of(graph), { "A/x round x", "B/y round y" })
  graph = graph_of("state A{ %% for {id}", "x", "}", "state B", "{ %% closes with }", "y", "}")
  eq(nodes_of(graph), { "A/x round x", "B/y round y" })
end

T["parse()"]["reads comments right after a name, a brace and a rule"] = function()
  local graph = graph_of(
    "state A {%% uses {id}",
    "x --> y%% comment",
    "-- %% x -- y",
    "z %% has }",
    "}%% the end",
    "state B { b %% has }",
    "} state C { %% c }",
    "c : 100%% sure {%% x}",
    "}"
  )
  eq(
    nodes_of(graph),
    { "A:1/x round x", "A:1/y round y", "A:2/z round z", "B/b round b", "C/c round 100%% sure {%% x}" }
  )
end

T["parse()"]["reads the same comments after `stateDiagram-v2-beta`"] = function()
  local source = assert(read("stateDiagram-v2-beta\nstate A { x %% has }\ny\n}", neovim))
  eq(nodes_of(assert(state.parse(source.lines, neovim))), { "A/x round x", "A/y round y" })
end

T["parse()"]["keeps all lines of a note but comments"] = function()
  local graph = graph_of(
    "state S { note right of A",
    "accTitle: hi",
    "accDescr {",
    "50 %% off",
    "end note",
    "accTitle: hidden",
    "note left of A : one",
    "accDescr: hidden",
    "}"
  )
  eq(graph:node("A").notes, {
    { side = "right", text = { "accTitle: hi", "accDescr {", "50 %% off" } },
    { side = "left", text = { "one" } },
  })
  eq(#graph.nodes, 1)
end

-- { name, lines of a note, its text }
local LEFT_OUT = {
  { "a comment line", { "x", "%% c", "y" }, { "x", "y" } },
  { "comment lines in a row", { "x", "%% c", "  %% d", "%%", "y" }, { "x", "y" } },
  { "blank lines above comment lines", { "x", "", " \194\160", "%% c", "", "%% d", "y" }, { "x", "y" } },
  { "a wide space above a comment line", { "x", "\227\128\128", "%% c", "y" }, { "x", "y" } },
  { "no blank line below a comment line", { "x", "", "%% c", "", "y" }, { "x", "", "y" } },
  { "no blank lines without a comment", { "x", "", "", "y" }, { "x", "", "", "y" } },
  { "a directive of several lines in a line", { "x %%{init:", "{}", "}%% z" }, { "x z" } },
  { "a directive of one line alone on it as a blank line", { "x", "%%{init: {}}%%", "y" }, { "x", "", "y" } },
  { "a directive alone on its lines as a blank line", { "x", "%%{init:", "{}", "}%%", "y" }, { "x", "", "y" } },
  { "a directive and the comment below it", { "x", "%%{init:", "{}}%%", "%% c", "y" }, { "x", "y" } },
}

for _, case in ipairs(LEFT_OUT) do
  T["parse()"]["leaves out of a note " .. case[1]] = function()
    local lines = vim.list_extend({ "note right of A" }, case[2])
    lines[#lines + 1] = "end note"
    local graph = graph_of(unpack(lines))
    eq(graph:node("A").notes, { { side = "right", text = case[3] } })
    eq(#graph.nodes, 1)
    -- The lines count in the number of an error below.
    lines[#lines + 1] = "}"
    local _, err = parse(unpack(lines))
    eq(err and err.message:match("^line %d+"), "line " .. #lines + 1)
  end
end

T["parse()"]["reads no-break spaces as spaces"] = function()
  local space = "\194\160"
  local graph = graph_of("A" .. space .. "--> B", "state" .. space .. "C" .. space .. "{", "A --> x", "}")
  eq(edges_of(graph), { "A>B", "A>x" })
  eq(frames_of(graph), { "C C" })
end

T["parse()"]["keeps backticks in a text without quotes"] = function()
  eq(edges_of(graph_of("A --> B : `x`")), { 'A>B "`x`"' })
end

T["parse()"]["reads the direction"] = function()
  eq(graph_of("A").direction, "TB")
  for _, direction in ipairs(DIRECTIONS) do
    eq(graph_of("direction " .. direction, "A").direction, direction)
  end
  -- Also after a composite state that has the same.
  eq(graph_of("state A {", "direction LR", "a", "}", "direction LR").direction, "LR")
end

-- { name, lines }: each is drawn as without the directions in composite states. Mermaid 13 ignores these.
local CROSSED = {
  { "a transition into it", { "state A {", "direction LR", "a --> b", "}", "c --> a" } },
  { "a transition out of it", { "state A {", "direction LR", "a --> b", "}", "b --> c" } },
  { "a transition before it", { "c --> a", "state A {", "direction LR", "a --> b", "}" } },
  {
    "a transition to another composite state",
    { "state A {", "direction LR", "a", "}", "state B {", "b", "}", "a --> B" },
  },
  {
    "a transition, with the composite state it is in",
    { "state A {", "direction LR", "state B {", "direction RL", "b", "}", "}", "b --> c" },
  },
  {
    "a transition, with the diagram's direction in a state in it",
    { "state A {", "direction LR", "state B {", "direction TB", "b", "}", "a", "}", "a --> c" },
  },
  {
    "a transition from region to region",
    { "state A {", "direction LR", "a", "--", "direction LR", "b", "}", "a --> b" },
  },
  {
    "a transition to a state that a note moves out of it",
    { "state B {", "direction LR", "c --> d", "}", "state A {", "x", "note right of c : n", "}" },
  },
  {
    "nothing, a later part of the state having it",
    { "state A {", "a --> b", "}", "state A {", "direction LR", "c --> d", "}" },
  },
  {
    "nothing, a part after an empty one having it",
    { "state A {", "}", "state A {", "direction LR", "c --> d", "}" },
  },
  { "nothing, there being no state in it", { "state A {", "direction LR", "}", "A --> b" } },
  { "nothing, there being no state in the region", { "state A {", "direction LR", "--", "a --> b", "}" } },
  { "nothing, a later one being the diagram's", { "state A {", "direction LR", "a", "direction TB", "}" } },
}

for _, case in ipairs(CROSSED) do
  T["parse()"]["ignores the direction of a composite state crossed by " .. case[1]] = function()
    local plain = vim.tbl_filter(function(line)
      return not vim.startswith(line, "direction")
    end, case[2])
    eq(draw(unpack(case[2])), draw(unpack(plain)))
  end
end

T["parse()"]["leaves out what draws nothing"] = function()
  local graph = graph_of(
    "classDef hot fill:#f96,color:red;",
    "classDef default fill:#fff",
    "A:::hot-->B:::very-hot",
    "B:::very-hot-->C",
    "[*]:::hot --> A:::hot : text",
    "class A,B hot",
    "style A fill:#f96,stroke:#333",
    'click A "https://example.com" "tip"',
    'click B href "https://example.com"',
    "hide empty description",
    "scale 350 width",
    'note "floating" as N',
    "state unused",
    "# a comment",
    "%% another"
  )
  eq(edges_of(graph), { "A>B", "B>C", '[*]:start:>A "text"' })
  eq(nodes_of(graph), { "A round A", "B round B", "C round C", "[*]:start: start " })
end

T["parse()"]["reads a keyword as a state before an arrow or a text"] = function()
  local graph = graph_of("State --> Note", "Note --> class", "class --> State", "style : text")
  eq(edges_of(graph), { "State>Note", "Note>class", "class>State" })
  eq(graph:node("style").label, { "text" })
end

-- { name, lines, message }
local UNSUPPORTED = {
  { "a history state", { "A --> [H]" }, "line 2: history states are not supported yet" },
  { "a deep history state", { "A --> B[H*]" }, "line 2: history states are not supported yet" },
  { "a declared history state", { "state [H] {", "a", "}" }, "line 2: history states are not supported yet" },
  {
    "another kind of state",
    { "A", "state B <<entryPoint>>" },
    "line 3: `<<entrypoint>>` states are not supported yet",
  },
  { "two kinds of a state", { "state A <<fork>>", "state A <<choice>>" }, 'line 3: "A" names two kinds of states' },
  { "a composite choice", { "state A <<choice>>", "state A {", "a", "}" }, 'line 3: "A" names two kinds of states' },
  {
    "a composite state to itself",
    { "state A {", "a", "}", "A --> A" },
    "line 5: transitions from a composite state to itself are not supported yet",
  },
  {
    "a composite state to a state in it",
    { "state A {", "state B {", "b", "}", "}", "A --> b" },
    "line 7: transitions between a composite state and a state in it are not supported yet",
  },
  {
    "a state to the composite state it is in",
    { "state A {", "a --> A", "}" },
    "line 3: transitions between a composite state and a state in it are not supported yet",
  },
  {
    "a fork to itself",
    { "f --> f", "state f <<fork>>" },
    "line 2: transitions from a fork or a join to itself are not supported yet",
  },
  {
    "a note on a composite state",
    { "note left of A : x", "state A {", "a", "}" },
    "line 2: notes beside a composite state are not supported yet",
  },
  { "a text of a start", { "[*] : text" }, "line 2: descriptions of `[*]` are not supported yet" },
  {
    "a text of a fork",
    { "f : text", "state f <<fork>>" },
    "line 2: descriptions of a fork or a join are not supported yet",
  },
  { "a markdown string", { 'A : "`**bold**`"' }, "line 2: markdown strings are not supported yet" },
  {
    "an embedded diagram",
    { 'mermaid m["Title"] {', "flowchart TD", "}" },
    "line 2: embedded diagrams are not supported yet",
  },
  { "a collapsed view", { "m@{ view: collapsed }" }, "line 2: collapsed views are not supported yet" },
  {
    "a frame the layout cannot end an edge at",
    { "state S {", "a", "b", "}", "a --> x", "x --> b", "x --> S" },
    "line 8: a link to a subgraph would not end at its frame",
  },
}

T["unsupported"] = MiniTest.new_set()

for _, case in ipairs(UNSUPPORTED) do
  T["unsupported"][case[1]] = function()
    local diagram, err = mermaid.render("stateDiagram-v2\n" .. table.concat(case[2], "\n"))
    eq({ diagram, err }, { nil, { kind = "unsupported", message = case[3] } })
  end
end

-- { name, lines, message }
local SYNTAX = {
  { "an arrow without a state after it", { "A -->" }, "line 2: a transition has no state after it" },
  { "an arrow without a state before it", { "--> A" }, 'line 2: cannot parse "--> A"' },
  { "another arrow", { "A", "A -> B" }, 'line 3: cannot parse "-> B"' },
  { "an id with a dash", { "a-b --> c" }, 'line 2: cannot parse "-b --> c"' },
  { "a quoted id", { '"A" --> B' }, 'line 2: cannot parse ""A" --> B"' },
  { "no text after a colon", { "A --> B :" }, 'line 2: cannot parse ":"' },
  { "a quoted state without an id", { 'state "Text"' }, 'line 2: cannot parse ""Text""' },
  { "a composite state of two words", { "state Big State {", "}" }, 'line 2: cannot parse "State {"' },
  { "a brace after a plain id", { "A {", "}" }, 'line 2: cannot parse "{"' },
  {
    "a composite state that is not closed",
    { "state A {", "a", "state B {", "}" },
    "line 2: a composite state is not closed",
  },
  { "a brace that closes nothing", { "A", "}" }, "line 3: `}` without a composite state" },
  { "a region outside of a composite state", { "A", "--", "B" }, "line 3: `--` is not in a composite state" },
  { "a note that is not closed", { "A", "note left of A", "text" }, "line 3: a note has no `end note`" },
  {
    "an end of a note of one line",
    { "note right of A : first", "end note" },
    "line 3: `end note` without a note of several lines",
  },
  { "a note without a side", { "note A" }, 'line 2: cannot parse "A"' },
  { "an unknown direction", { "direction XY" }, 'line 2: cannot parse "direction XY"' },
}

T["syntax"] = MiniTest.new_set()

for _, case in ipairs(SYNTAX) do
  T["syntax"][case[1]] = function()
    local diagram, err = mermaid.render("stateDiagram-v2\n" .. table.concat(case[2], "\n"))
    eq({ diagram, err }, { nil, { kind = "syntax", message = case[3] } })
  end
end

T["syntax"]["a diagram without states"] = function()
  for _, source in ipairs({ "stateDiagram-v2", "stateDiagram\nstate A" }) do
    local expected = { kind = "syntax", message = "the diagram has no states" }
    eq({ mermaid.render(source) }, { nil, expected })
  end
end

T["draw()"] = MiniTest.new_set()

T["draw()"]["marks, states, a self-transition and a labelled one"] = function()
  eq(draw("[*] --> A", "A --> A", "A --> B : go", "B --> C", "C --> [*]"), {
    "  ●",
    "  │",
    "  ▼",
    "╭───╮",
    "│   ├──┐",
    "│ A │  │",
    "│   │◄─┘",
    "╰─┬─╯",
    "  │",
    "  │",
    "  go",
    "  │",
    "  ▼",
    "╭───╮",
    "│ B │",
    "╰─┬─╯",
    "  │",
    "  ▼",
    "╭───╮",
    "│ C │",
    "╰─┬─╯",
    "  │",
    "  ▼",
    "  ◉",
  })
end

T["draw()"]["a line through a mark that several lines meet"] = function()
  local lines = draw("A --> B", "A --> [*]", "B --> [*]", "A --> [*] : text")
  eq(lines[#lines]:match("%S+"), "──◉──")
end

T["draw()"]["a choice, a fork and a join"] = function()
  draw("state c <<choice>>", "A --> c", "c --> B : yes", "c --> C : no", "c --> c")
  draw(
    "state f <<fork>>",
    "state j <<join>>",
    "A --> f",
    "f --> B",
    "f --> C",
    "f --> D : x",
    "B --> j",
    "C --> j",
    "D --> j : y",
    "j --> [*]"
  )
  eq(draw("direction LR", "state f <<fork>>", "A --> f", "f --> B"), {
    "╭───╮   ┃   ╭───╮",
    "│ A ├──►┃──►│ B │",
    "╰───╯   ┃   ╰───╯",
  })
end

T["draw()"]["notes beside their states"] = function()
  local lines = {
    "A --> B",
    "A --> C",
    "B --> D : text",
    "C --> D",
    "note left of B : the left one",
    "note right of B",
    "of three",
    "long lines,",
    "all beside it",
    "end note",
    "note right of B : another",
    "note left of C : in the middle",
    "note right of D : last",
  }
  draw(unpack(lines))
  eq(draw("A --> B", "note left of A : one", "note right of B : two"), {
    "┌─────┐  ╭───╮",
    "│ one │┄┄│ A │",
    "└─────┘  ╰─┬─╯",
    "           │",
    "           ▼",
    "         ╭───╮  ┌─────┐",
    "         │ B │┄┄│ two │",
    "         ╰───╯  └─────┘",
  })
  eq(draw("direction LR", "A --> B", "note left of A : one", "note right of B : two"), {
    "┌─────┐",
    "│ one │",
    "└─────┘",
    "   ┆",
    " ╭───╮     ╭───╮",
    " │ A ├────►│ B │",
    " ╰───╯     ╰───╯",
    "             ┆",
    "          ┌─────┐",
    "          │ two │",
    "          └─────┘",
  })
end

T["draw()"]["a note of one line joined at its text in a rank with a taller state"] = function()
  local lines = {
    "A",
    "B",
    "note left of A : n",
    "A : a1",
    "A : a2",
    "A : a3",
    "B : b1",
    "B : b2",
    "B : b3",
    "B : b4",
  }
  eq(draw(unpack(lines)), {
    "       ╭────╮   ╭────╮",
    "┌───┐  │ a1 │   │ b1 │",
    "│ n │┄┄├────┤   ├────┤",
    "└───┘  │ a2 │   │ b2 │",
    "       │ a3 │   │ b3 │",
    "       ╰────╯   │ b4 │",
    "                ╰────╯",
  })
  eq(draw("direction BT", unpack(lines)), {
    "                ╭────╮",
    "       ╭────╮   │ b1 │",
    "       │ a1 │   ├────┤",
    "┌───┐  ├────┤   │ b2 │",
    "│ n │┄┄│ a2 │   │ b3 │",
    "└───┘  │ a3 │   │ b4 │",
    "       ╰────╯   ╰────╯",
  })
end

T["draw()"]["a note of one line joined at its text beside a taller note"] = function()
  eq(draw("A : a1<br>a2", "note left of A : n", "note right of A : 1<br>2<br>3"), {
    "┌───┐  ╭────╮  ┌───┐",
    "│ n │┄┄│ a1 │┄┄│ 1 │",
    "└───┘  │ a2 │  │ 2 │",
    "       ╰────╯  │ 3 │",
    "               └───┘",
  })
end

T["draw()"]["two notes after a self-transition joined at their texts"] = function()
  local lines = { "A : a1<br>a2", "A --> A", "B : 1<br>2<br>3<br>4<br>5" }
  eq(draw("note right of A : n", "note right of A : o", unpack(lines)), {
    "╭────╮                    ╭───╮",
    "│    ├──┐                 │ 1 │",
    "│ a1 │  │                 │ 2 │",
    "│ a2 │◄─┘  ┌───┐  ┌───┐   │ 3 │",
    "│    │┄┄┄┄┄│ n │┄┄│ o │   │ 4 │",
    "╰────╯     └───┘  └───┘   │ 5 │",
    "                          ╰───╯",
  })
end

T["draw()"]["a note joined past a self-transition, in every direction"] = function()
  local lines = { "X --> X", "note right of X : n" }
  eq(draw("direction TB", unpack(lines)), {
    "╭───╮",
    "│   ├──┐",
    "│ X │  │",
    "│   │◄─┘  ┌───┐",
    "│   │┄┄┄┄┄│ n │",
    "╰───╯     └───┘",
  })
  eq(draw("direction BT", unpack(lines)), {
    "╭───╮     ┌───┐",
    "│   │┄┄┄┄┄│ n │",
    "│ X │◄─┐  └───┘",
    "│   │  │",
    "│   ├──┘",
    "╰───╯",
  })
  eq(draw("direction LR", unpack(lines)), {
    "╭────╮",
    "│ X  │",
    "╰┬───╯",
    " │ ▲┆",
    " └─┘┆",
    "    ┆",
    " ┌───┐",
    " │ n │",
    " └───┘",
  })
  eq(draw("direction RL", unpack(lines)), {
    "╭────╮",
    "│ X  │",
    "╰───┬╯",
    " ┆▲ │",
    " ┆└─┘",
    " ┆",
    "┌───┐",
    "│ n │",
    "└───┘",
  })
end

T["draw()"]["notes joined past several self-transitions, some with labels"] = function()
  local lines =
    { "X --> X : again", "X --> X", "X --> X : a<br>b", "note right of X : 1<br>2<br>3", "note right of X : m" }
  eq(draw(unpack(lines)), {
    "╭───╮",
    "│   ├───┐",
    "│   │ again",
    "│   │◄──┘",
    "│   │",
    "│   ├──┐",
    "│   │  │",
    "│ X │◄─┘",
    "│   │",
    "│   ├──┐",
    "│   │  a     ┌───┐",
    "│   │  b     │ 1 │",
    "│   │◄─┘     │ 2 │  ┌───┐",
    "│   │┄┄┄┄┄┄┄┄│ 3 │┄┄│ m │",
    "╰───╯        └───┘  └───┘",
  })
  eq(draw("direction LR", unpack(lines)), {
    "╭────────────────────╮",
    "│         X          │",
    "╰┬─────────┬───┬─────╯",
    " │       ▲ │ ▲ │   ▲┆",
    " └ again ┘ └─┘ └ a ┘┆",
    "                 b  ┆",
    "                    ┆",
    "                 ┌───┐",
    "                 │ 1 │",
    "                 │ 2 │",
    "                 │ 3 │",
    "                 └───┘",
    "                    ┆",
    "                 ┌───┐",
    "                 │ m │",
    "                 └───┘",
  })
end

T["draw()"]["a note joined in the room a state has past its self-transition"] = function()
  eq(draw("A : 1<br>2<br>3<br>4<br>5<br>6", "A --> A", "note right of A : n"), {
    "╭───╮",
    "│ 1 │",
    "│ 2 ├──┐",
    "│ 3 │  │",
    "│ 4 │◄─┘",
    "│ 5 │     ┌───┐",
    "│ 6 │┄┄┄┄┄│ n │",
    "╰───╯     └───┘",
  })
  eq(draw("direction LR", "LongerName --> LongerName", "note right of LongerName : n"), {
    "╭────────────╮",
    "│ LongerName │",
    "╰────┬───────╯",
    "     │ ▲ ┆",
    "     └─┘ ┆",
    "         ┆",
    "      ┌───┐",
    "      │ n │",
    "      └───┘",
  })
end

T["draw()"]["a long note, wrapped at 40 cells"] = function()
  local text = ("word "):rep(19) .. "words"
  eq(#text, 100)
  local expected = {
    "       ┌─────────────────────────────────────────┐",
    "╭───╮  │ word word word word word word word word │",
    "│ A │┄┄│ word word word word word word word word │",
    "╰───╯  │ word word word words                    │",
    "       └─────────────────────────────────────────┘",
  }
  eq(draw("A", "note right of A : " .. text), expected)
  eq(draw("A", "note right of A", text, "end note"), expected)
  -- As wide as fits, and one cell more.
  eq(graph_of("A", "note right of A : " .. ("x"):rep(40)):node("A").notes[1].text, { ("x"):rep(40) })
  eq(graph_of("A", "note right of A : " .. ("x"):rep(41)):node("A").notes[1].text, { ("x"):rep(40), "x" })
end

T["parse()"]["does not wrap a note at a no-break space"] = function()
  local graph = graph_of("A", "note right of A : " .. ("x"):rep(35) .. " 100#nbsp;km")
  eq(graph:node("A").notes[1].text, { ("x"):rep(35), "100\194\160km" })
end

T["draw()"]["notes beside a state with self-transitions, and beside marks and bars"] = function()
  draw("A --> A : x", "note right of A : one", "note right of A : two", "note left of A : three", "A --> B")
  draw("state f <<fork>>", "[*] --> f", "f --> A", "note right of f : x<br>y", "note left of [*] : z")
end

T["draw()"]["composite states nested two deep, with a line that crosses the frames"] = function()
  draw(
    "[*] --> Out",
    "state Out {",
    "[*] --> In",
    "state In {",
    "[*] --> a",
    "a --> [*]",
    "note right of a : in both frames",
    "}",
    "In --> [*]",
    "}",
    "Out --> B",
    "B --> a : back"
  )
end

T["draw()"]["a start in line with its state in a frame"] = function()
  eq(draw("state First {", "[*] --> second", "}"), {
    "┌─ First ────┐",
    "│            │",
    "│     ●      │",
    "│     │      │",
    "│     ▼      │",
    "│ ╭────────╮ │",
    "│ │ second │ │",
    "│ ╰────────╯ │",
    "│            │",
    "└────────────┘",
  })
end

T["draw()"]["regions beside each other"] = function()
  local lines = { "state A {", "[*] --> x", "--", "y --> z", "}" }
  local side_by_side = {
    "┌─ A ───────────┐",
    "│       ┆       │",
    "│       ┆ ╭───╮ │",
    "│   ●   ┆ │ y │ │",
    "│   │   ┆ ╰─┬─╯ │",
    "│   │   ┆   │   │",
    "│   ▼   ┆   ▼   │",
    "│ ╭───╮ ┆ ╭───╮ │",
    "│ │ x │ ┆ │ z │ │",
    "│ ╰───╯ ┆ ╰───╯ │",
    "│       ┆       │",
    "└───────────────┘",
  }
  eq(draw(unpack(lines)), side_by_side)
  -- The state runs from top to bottom, whatever the direction of the diagram.
  for _, direction in ipairs(DIRECTIONS) do
    eq(draw("direction " .. direction, unpack(lines)), side_by_side)
  end
end

T["draw()"]["regions one above the other in a composite state that a transition crosses"] = function()
  eq(draw("direction LR", "state A {", "[*] --> x", "--", "y --> z", "}", "z --> B"), {
    "┌─ A ───────────┐",
    "│               │",
    "│         ╭───╮ │",
    "│   ●────►│ x │ │",
    "│         ╰───╯ │",
    "│               │",
    "│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│",
    "│               │   ╭───╮",
    "│ ╭───╮   ╭───╮ │ ┌►│ B │",
    "│ │ y ├──►│ z ├───┘ ╰───╯",
    "│ ╰───╯   ╰───╯ │",
    "│               │",
    "└───────────────┘",
  })
end

T["draw()"]["the rules of regions up to the frame, where that is larger than they need"] = function()
  local lines = { "direction LR", "state A {", "a", "--", "b", "}" }
  for index = 1, 8 do
    lines[#lines + 1] = "A --> t" .. index
  end
  draw(unpack(lines))
  draw("direction LR", "state " .. ("LongName"):rep(5) .. " {", "a", "--", "b", "}")
end

-- As in Mermaid, a composite state without a `direction` runs from top to bottom.
T["draw()"]["a composite state without a direction from top to bottom"] = function()
  local below = {
    "┌─ A ───┐",
    "│       │",
    "│ ╭───╮ │",
    "│ │ a │ │",
    "│ ╰─┬─╯ │",
    "│   │   │",
    "│   ▼   │",
    "│ ╭───╮ │",
    "│ │ b │ │",
    "│ ╰───╯ │",
    "│       │",
    "└───────┘",
  }
  for _, direction in ipairs(DIRECTIONS) do
    eq(draw("direction " .. direction, "state A {", "a --> b", "}"), below)
  end
  -- Also where the direction of the diagram is after it, and where the states are named outside.
  eq(draw("state A {", "a --> b", "}", "direction LR"), below)
  eq(draw("direction LR", "state A {", "direction LR", "a --> b", "}"), {
    "┌─ A ───────────┐",
    "│               │",
    "│ ╭───╮   ╭───╮ │",
    "│ │ a ├──►│ b │ │",
    "│ ╰───╯   ╰───╯ │",
    "│               │",
    "└───────────────┘",
  })
end

-- { name, lines, order }: the direction in which each pair of boxes or frames follows in the drawing.
local FOLLOWS = {
  {
    "in one with a direction",
    { "state A {", "direction LR", "state B {", "a --> b", "}", "B --> c", "}" },
    { { "a", "b", "TB" }, { "B", "c", "LR" } },
  },
  {
    "at any depth",
    {
      "direction RL",
      "state A {",
      "state B {",
      "state C {",
      "a --> b",
      "}",
      "C --> c",
      "}",
      "B --> d",
      "}",
      "A --> e",
    },
    { { "a", "b", "TB" }, { "C", "c", "TB" }, { "B", "d", "TB" }, { "A", "e", "RL" } },
  },
  {
    "but for one that a transition crosses, in the direction of the diagram",
    { "direction LR", "state A {", "a --> b", "}", "b --> c" },
    { { "a", "b", "LR" }, { "b", "c", "LR" } },
  },
  {
    "but for one that a transition crosses, with a direction that is ignored",
    { "direction LR", "state A {", "direction BT", "a --> b", "}", "c --> a" },
    { { "a", "b", "LR" }, { "c", "a", "LR" } },
  },
  {
    "also around one that a transition crosses",
    { "direction LR", "state A {", "state B {", "direction RL", "a --> b", "}", "b --> c", "}", "A --> d" },
    { { "a", "b", "TB" }, { "b", "c", "TB" }, { "A", "d", "LR" } },
  },
  {
    "in its regions",
    { "direction LR", "state A {", "a --> b", "--", "c --> d", "}", "x --> A" },
    { { "a", "b", "TB" }, { "c", "d", "TB" }, { "b", "c", "LR" }, { "x", "A", "LR" } },
  },
  {
    "in regions that a transition between them crosses, one with a direction",
    { "direction LR", "state A {", "direction RL", "a --> b", "--", "c --> d", "}", "b --> c" },
    { { "a", "b", "TB" }, { "c", "d", "TB" }, { "b", "c", "TB" }, { "b", "c", "LR" } },
  },
  {
    "but for a region with a direction",
    { "direction LR", "state A {", "a --> b", "--", "direction LR", "c --> d", "--", "direction BT", "e --> f", "}" },
    { { "a", "b", "TB" }, { "c", "d", "LR" }, { "e", "f", "BT" }, { "b", "c", "LR" }, { "d", "e", "LR" } },
  },
  {
    "in a region",
    { "direction LR", "state A {", "direction LR", "state B {", "a --> b", "}", "B --> c", "--", "d", "}" },
    { { "a", "b", "TB" }, { "B", "c", "LR" }, { "c", "d", "LR" } },
  },
  {
    "whose only region with states has a direction",
    { "direction RL", "state A {", "--", "direction LR", "a --> b", "}" },
    { { "a", "b", "LR" } },
  },
  {
    "when only a later part of it has one",
    { "direction LR", "state A {", "a --> b", "}", "state A {", "direction LR", "c --> d", "}" },
    { { "a", "b", "TB" }, { "c", "d", "TB" } },
  },
}

for _, case in ipairs(FOLLOWS) do
  T["draw()"]["a composite state without a direction from top to bottom, " .. case[1]] = function()
    local graph = graph_of(unpack(case[2]))
    eq(check.problem(graph), nil)
    local by_id = check.places(graph)
    for _, pair in ipairs(case[3]) do
      eq({ pair, check.follows(by_id[pair[1]], by_id[pair[2]], pair[3]) }, { pair, true })
    end
  end
end

T["draw()"]["notes beside the states of a composite state in a left-to-right diagram"] = function()
  local graph = graph_of("direction LR", "state A {", "a --> b", "note left of a : one", "note right of a : two", "}")
  eq(check.problem(graph), nil)
  local _, boxes, _, notes = layout.draw(graph, neovim)
  local left, right = unpack(notes or {})
  eq(check.follows(left, boxes[1], "LR"), true)
  eq(check.follows(boxes[1], right, "LR"), true)
end

T["draw()"]["composite states in directions of their own"] = function()
  for _, outer in ipairs(DIRECTIONS) do
    for _, inner in ipairs(DIRECTIONS) do
      local graph = graph_of(
        "direction " .. outer,
        "state O {",
        "direction " .. outer,
        "state A {",
        "direction " .. inner,
        "[*] --> a",
        "a --> b : x",
        "b --> [*]",
        "note left of a : one",
        "note right of a : two",
        "}",
        "p --> A",
        "A --> q : y",
        "}",
        "note right of b : written outside"
      )
      eq({ outer, inner, check.problem(graph) }, { outer, inner, nil })
      local by_id = check.places(graph)
      eq({ outer, inner, check.follows(by_id.a, by_id.b, inner) }, { outer, inner, true })
      eq({ outer, inner, check.follows(by_id.p, by_id.A, outer) }, { outer, inner, true })
      eq({ outer, inner, check.follows(by_id.A, by_id.q, outer) }, { outer, inner, true })
    end
  end
end

T["draw()"]["nested composite states, each in its own direction or from top to bottom"] = function()
  local graph = graph_of(
    "state A {",
    "direction LR",
    "state B {",
    "a --> b",
    "}",
    "state C {",
    "direction BT",
    "c --> d",
    "}",
    "B --> C",
    "}",
    "x --> A"
  )
  eq(check.problem(graph), nil)
  local by_id = check.places(graph)
  eq(check.follows(by_id.a, by_id.b, "TB"), true)
  eq(check.follows(by_id.B, by_id.C, "LR"), true)
  eq(check.follows(by_id.c, by_id.d, "BT"), true)
  eq(check.follows(by_id.x, by_id.A, "TB"), true)
end

-- As in Mermaid, the first part of a region says its direction, and each region has its own.
T["draw()"]["a composite state in the direction of its first part"] = function()
  local first = { "state A {", "direction LR", "a --> b", "}", "state A {" }
  local graph = graph_of(unpack(vim.list_extend(vim.list_extend({}, first), { "direction TB", "c --> d", "}" })))
  eq(check.problem(graph), nil)
  local by_id = check.places(graph)
  eq(check.follows(by_id.a, by_id.b, "LR"), true)
  eq(check.follows(by_id.c, by_id.d, "LR"), true)
  -- A region that only the later part has takes the one there.
  graph = graph_of(unpack(vim.list_extend(first, { "--", "direction RL", "c --> d", "}" })))
  eq(check.problem(graph), nil)
  by_id = check.places(graph)
  eq(check.follows(by_id.a, by_id.b, "LR"), true)
  eq(check.follows(by_id.c, by_id.d, "RL"), true)
end

T["draw()"]["regions in directions of their own"] = function()
  local lines = {
    "state A {",
    "direction LR",
    "[*] --> a",
    "a --> [*]",
    "note right of a : n",
    "--",
    "b --> c",
    "--",
    "direction RL",
    "d --> e",
    "}",
    "x --> A",
  }
  eq(draw(unpack(lines)), {
    "╭───╮",
    "│ x │",
    "╰─┬─╯",
    "  └─────┐",
    "        ▼",
    "┌─ A ───────────────────────────────────┐",
    "│               ┆       ┆               │",
    "│     ╭───╮     ┆       ┆               │",
    "│ ●──►│ a ├──►◉ ┆       ┆               │",
    "│     ╰───╯     ┆ ╭───╮ ┆ ╭───╮   ╭───╮ │",
    "│       ┆       ┆ │ b │ ┆ │ e │◄──┤ d │ │",
    "│     ┌───┐     ┆ ╰─┬─╯ ┆ ╰───╯   ╰───╯ │",
    "│     │ n │     ┆   │   ┆               │",
    "│     └───┘     ┆   │   ┆               │",
    "│               ┆   │   ┆               │",
    "│               ┆   ▼   ┆               │",
    "│               ┆ ╭───╮ ┆               │",
    "│               ┆ │ c │ ┆               │",
    "│               ┆ ╰───╯ ┆               │",
    "│               ┆       ┆               │",
    "└───────────────────────────────────────┘",
  })
  for _, inner in ipairs(DIRECTIONS) do
    -- draw() checks them in every direction around them, with their rules.
    draw(
      "state A {",
      "direction " .. inner,
      "a --> b : x",
      "--",
      "state B {",
      "direction " .. inner,
      "c --> d",
      "--",
      "e",
      "}",
      "f --> B",
      "}",
      "x --> A",
      "A --> y"
    )
  end
end

T["draw()"]["regions with frames in them, of different lengths, and lines to and between them"] = function()
  draw(
    "Before --> A",
    "Before --> q",
    "state A {",
    "p",
    "--",
    "state B {",
    "q --> r",
    "--",
    "s --> s",
    "note right of s : beside the rule",
    "}",
    "--",
    "t --> p : from the last to the first",
    "}",
    "A --> After",
    "r --> After"
  )
end

T["draw()"]["is refused only where a mark is that takes two cells"] = function()
  local measure = {
    chars = neovim.chars,
    width = function(text)
      return neovim.width(text) + (text == "●" and 1 or 0)
    end,
  }
  local lines, err = mermaid.render("stateDiagram\n[*] --> A", { measure = measure })
  eq({ lines, err and err.kind }, { nil, "glyph_width" })
  eq(mermaid.render("stateDiagram\nA --> [*]", { measure = measure }) ~= nil, true)
  eq(mermaid.render("graph TD\nA --> B", { measure = measure }) ~= nil, true)
end

T["limits"] = MiniTest.new_set()

-- Count statements made from `line`, its `%d` their number.
local function many(count, line)
  local lines = { "stateDiagram-v2", "A" }
  for index = 1, count do
    lines[#lines + 1] = (line:gsub("%%d", index))
  end
  return table.concat(lines, "\n")
end

for _, case in ipairs({
  { "states", many(100, "S%d"), "101 nodes, 0 edges" },
  { "transitions", many(101, "A --> A : t%d"), "more than 100 transitions" },
  { "composite states", many(51, "state S%d {\nx%d\n}"), "more than 50 composite states and regions" },
  { "regions", "stateDiagram\nstate S {\nx" .. ("\n--"):rep(50) .. "\n}", "more than 50 composite states and regions" },
  { "notes", many(51, "note left of A : n%d"), "more than 50 notes" },
  { "lines of a note", many(1, "note left of A : x" .. ("<br>x"):rep(100)), "101 rows in a note" },
  { "lines of a note, wrapped", many(1, "note left of A : " .. ("x"):rep(4001)), "101 rows in a note" },
  { "texts of a state", many(102, "A : t%d"), "101 rows in a node" },
}) do
  T["limits"]["refuse too many " .. case[1]] = function()
    local expected = { kind = "too_large", message = ("too large to draw (%s)"):format(case[3]) }
    eq({ mermaid.render(case[2]) }, { nil, expected })
  end
end

T["draw()"]["a bar whole where lines without heads end on both sides"] = function()
  draw(
    "s1 --> s1",
    "s2 --> s3",
    "state s3 <<join>>",
    "s3 --> [*]",
    "note right of [*] : marknote",
    "s1 --> s3",
    "s3 --> s1"
  )
end

T["limits"]["stop the reading of a long diagram"] = function()
  local started = vim.uv.hrtime()
  for _, source in ipairs({
    many(20000, "state S%d {"),
    many(20000, "A --> A : t%d"),
    "stateDiagram\nA : " .. ("#amp;"):rep(20000),
    "stateDiagram\n" .. ("A "):rep(20000),
    "stateDiagram\n" .. ("mermaid "):rep(20000),
    "stateDiagram\nstate A <<" .. (" "):rep(20000) .. "x",
    "stateDiagram\nstate A [[" .. (" "):rep(20000) .. "x",
    "stateDiagram-v2\n" .. ("a-->b;"):rep(50000),
  }) do
    mermaid.render(source)
  end
  eq((vim.uv.hrtime() - started) / 1e9 < 5, true)
end

T["regions of a graph"] = MiniTest.new_set()

T["regions of a graph"]["do not take the name of a subgraph"] = function()
  local graph = Graph.new()
  local subgraph = assert(graph:add_subgraph("A"))
  local region, err = graph:add_region("A", subgraph)
  eq({ region, err and err.kind }, { nil, "unsupported" })
end

return T
