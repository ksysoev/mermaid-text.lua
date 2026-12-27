-- The use case diagrams: the parser (lua/mermaid_text/usecase.lua), the actors of the layout and what render() draws of
-- them. The examples of Mermaid's documentation are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local check = require("tests.check")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read
local usecase = require("mermaid_text.usecase")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- The graph of a diagram, `body` being its lines after the keyword. Its drawing must be right.
local function parse(body)
  local graph, err = usecase.parse(assert(read("usecase\n" .. body, neovim)).lines, neovim)
  graph = assert(graph, err and err.message)
  eq(check.problem(graph), nil)
  return graph
end

local function render(body)
  return mermaid.render("usecase\n" .. body, { measure = neovim })
end

local function drawing(body)
  local diagram, err = render(body)
  return table.concat(assert(diagram, err and err.message).lines, "\n")
end

-- The nodes of a graph as { id, shape, label with its lines joined by "/" }.
local function nodes(graph)
  return vim.tbl_map(function(node)
    return { node.id, node.shape, table.concat(node.label, "/") }
  end, graph.nodes)
end

-- The only edge of a diagram of one relation, as { from, tail, line, head, to, length, label }, "" for what it lacks.
local function relation(line)
  local graph = parse(line)
  eq(#graph.edges, 1)
  local edge = graph.edges[1]
  local label = edge.label and table.concat(edge.label, "/") or ""
  return { edge.from, edge.tail or "", edge.line, edge.head or "", edge.to, edge.length, label }
end

T["parse()"] = MiniTest.new_set()

T["parse()"]["reads actors"] = function()
  eq(nodes(parse('actor A\nactor B("Main<br>actor"), C(any text: 5%)\nactor "Order staff"\nactor 1mg')), {
    { "A", "actor", "A" },
    { "B", "actor", "Main/actor" },
    { "C", "actor", "any text: 5%" },
    { "Order_staff", "actor", "Order staff" },
    { "1mg", "actor", "1mg" },
  })
end

T["parse()"]["reads use cases"] = function()
  local graph = parse("A\nB(Sign in)\nC['a (b)']\n\"Reset 'it'\"\nD(#quot;x#quot; - a.b < c @ d)")
  eq(nodes(graph), {
    { "A", "stadium", "A" },
    { "B", "stadium", "Sign in" },
    { "C", "rect", "a (b)" },
    { "Reset__it_", "stadium", "Reset 'it'" },
    { "D", "stadium", '"x" - a.b < c @ d' },
  })
end

T["parse()"]["makes the name of a text in quotes as Mermaid does"] = function()
  -- One `_` for each UTF-16 unit: two for the rocket, and one for each part of the flag's and the accent's.
  local graph = parse('actor User\n"🚀 Launch"\nUser --> ___Launch\n"e\204\129é-🇺🇦"\nUser --> e_______')
  eq(nodes(graph), {
    { "User", "actor", "User" },
    { "___Launch", "stadium", "🚀 Launch" },
    { "e_______", "stadium", "e\204\129é-🇺🇦" },
  })
end

T["parse()"]["keeps %% in single quotes"] = function()
  local graph = parse("A('b) 5 %% c') %% comment\nnote for A 'Save 50 %% today'\nA -- 'x -- 5 %% y' --> B")
  eq(nodes(graph), { { "A", "stadium", "b) 5 %% c" }, { "B", "stadium", "B" } })
  eq(graph:node("A").notes, { { side = "right", text = { "Save 50 %% today" } } })
  eq(graph.edges[1].label, { "x -- 5 %% y" })
end

T["parse()"]["reads the entity codes in a name as Mermaid does"] = function()
  local graph =
    parse('actor User\n"Refund #40;all#41;"\nUser --> Refund____40__all___41__\n"#quot;"\nUser --> __quot__')
  eq(nodes(graph), {
    { "User", "actor", "User" },
    { "Refund____40__all___41__", "stadium", "Refund (all)" },
    { "__quot__", "stadium", '"' },
  })
end

T["parse()"]["skips a comment after a statement"] = function()
  -- What would open or close a text is none in a comment.
  for _, comment in ipairs({ "%% c", "%% a -- b", "%% x | y", "%% it's", '%% "(', "%% x } %% y", "\194\160%% c", "%%" }) do
    local plain = {
      "usecase",
      "direction TB",
      "actor A, B",
      "systemBoundary S[Shop]",
      "C(See) <<Role>>",
      "end",
      "A --> C",
      "A --|> B",
      "C -- go --> D",
      "C ..> : include D",
      "note for A Save now",
      "note for C 'x'",
      "class A hot",
      "style A fill:#f96",
      "classDef hot fill:#f96",
      'click A "x"',
      "D@{ business: true }",
      "actor E@{",
      "icon: 'x',",
      "}",
    }
    local commented = {}
    for index, line in ipairs(plain) do
      commented[index] = line .. " " .. comment
    end
    local graph, err = usecase.parse(assert(read(table.concat(commented, "\n"), neovim)).lines, neovim)
    eq(err, nil)
    eq(graph, usecase.parse(plain, neovim))
  end
end

T["parse()"]["keeps %% in labels, quotes and stereotypes"] = function()
  local graph = parse(
    "A(50 %% off) <<5 %% x>> %% c\nB <<Bob's>> %% it's\nactor C@{ icon: 'x } %% y' }\nA -- 5 %% y --> B\nnote for A 100%% now %% c"
  )
  eq(nodes(graph), {
    { "A", "stadium", "«5 %% x»/50 %% off" },
    { "B", "stadium", "«Bob's»/B" },
    { "C", "actor", "C" },
  })
  eq(graph.edges[1].label, { "5 %% y" })
  eq(graph:node("A").notes, { { side = "right", text = { "100%% now" } } })
end

T["parse()"]["compares stereotypes without the white space around them"] = function()
  eq(nodes(parse("A <<Core>>\nA << Core >>")), { { "A", "stadium", "«Core»/A" } })
end

T["parse()"]["reads a name before its declaration"] = function()
  local graph = parse('Customer --> Login\nactor Customer\nLogin["Sign in"]\nLogin --> Home')
  eq(nodes(graph), {
    { "Customer", "actor", "Customer" },
    { "Login", "rect", "Sign in" },
    { "Home", "stadium", "Home" },
  })
end

T["parse()"]["reads declarations in a relation"] = function()
  local graph = parse('actor A("An actor") --> B[Box]\n"One two" --> C(Round) <<Core>>')
  eq(nodes(graph), {
    { "A", "actor", "An actor" },
    { "B", "rect", "Box" },
    { "One_two", "stadium", "One two" },
    { "C", "stadium", "«Core»/Round" },
  })
  eq(#graph.edges, 2)
end

T["parse()"]["reads stereotypes and ignores metadata and classes"] = function()
  local graph = parse(table.concat({
    'actor A("Agent")@{ type: hollow, icon: "fa:}user", business: true } << Employee >>:::a,b',
    "actor B@{",
    "  type: awesome,",
    "",
    "  business: false",
    "}:::c",
    "C(Quote)@{ business: true } <<Core>>",
    "C@{ business: false }",
    '"Some name"@{ business: true }',
    "D:::critical",
  }, "\n"))
  eq(nodes(graph), {
    { "A", "actor", "«Employee»/Agent" },
    { "B", "actor", "B" },
    { "C", "stadium", "«Core»/Quote" },
    { "D", "stadium", "D" },
  })
end

T["parse()"]["reads system boundaries"] = function()
  local graph = parse(table.concat({
    'systemBoundary one["First one"]@{ type: package }:::x',
    "  actor A, B",
    "  C[Box]",
    "",
    "end",
    'systemBoundary "Second one"',
    "  D",
    "end",
    "systemBoundary three(Third)",
    "end",
    "Second_one@{ type: package }",
    "A --> D",
  }, "\n"))
  local frames = vim.tbl_map(function(subgraph)
    return { subgraph.id, subgraph.title, subgraph.nodes }
  end, graph.subgraphs)
  eq(frames, { { "one", { "First one" }, { "A", "B", "C" } }, { "Second_one", { "Second one" }, { "D" } } })
  -- One that holds nothing is a box.
  eq(graph:node("three"), { id = "three", shape = "rect", label = { "Third" } })
end

-- { source, tail, line, head, length, label }, of a relation from A to B.
local RELATIONS = {
  { "A --> B", "", "normal", "arrow", 1, "" },
  { "A-->B", "", "normal", "arrow", 1, "" },
  { "A <-- B", "arrow", "normal", "", 1, "" },
  { "A -- B", "", "normal", "", 1, "" },
  { "A --o B", "", "normal", "circle", 1, "" },
  { "A o-- B", "circle", "normal", "", 1, "" },
  { "A --x B", "", "normal", "cross", 1, "" },
  { "A x-- B", "cross", "normal", "", 1, "" },
  { "A --|> B", "", "normal", "triangle", 1, "" },
  { "A ..> : include B", "", "dotted", "arrow", 1, "«include»" },
  { "A ..>:EXTEND B", "", "dotted", "arrow", 1, "«extend»" },
  { "A ----> B", "", "normal", "arrow", 3, "" },
  { "A <--- B", "arrow", "normal", "", 2, "" },
  { "A --- B", "", "normal", "", 2, "" },
  { 'A -- "a --> b" --> B', "", "normal", "arrow", 1, "a --> b" },
  { "A -- include it ---> B", "", "normal", "arrow", 2, "include it" },
  { "A -- x-y ---- B", "", "normal", "", 3, "x-y" },
  { "A -- text --o B", "", "normal", "circle", 1, "text" },
  { "A -- text --x B", "", "normal", "cross", 1, "text" },
  { "A <-- text --- B", "arrow", "normal", "", 2, "text" },
  { "A o-- text -- B", "circle", "normal", "", 1, "text" },
  { "A x-- 'text' -- B", "cross", "normal", "", 1, "text" },
  { "A opens@--> B", "", "normal", "arrow", 1, "" },
  { 'A opens@-- "text" --> B', "", "normal", "arrow", 1, "text" },
  { "A pays@..> : include B", "", "dotted", "arrow", 1, "«include»" },
  { "A --> B:::hot", "", "normal", "arrow", 1, "" },
}

for _, case in ipairs(RELATIONS) do
  T["parse()"]["reads " .. case[1]] = function()
    -- As declared elsewhere, for the classes.
    eq(relation(case[1] .. "\nB"), { "A", case[2], case[3], case[4], "B", case[5], case[6] })
  end
end

T["parse()"]["reads a quoted name after an arrow"] = function()
  eq(relation('A -- "Reset it"'), { "A", "", "normal", "", "Reset_it", 1, "" })
end

T["parse()"]["reads notes"] = function()
  local text = ("word "):rep(12)
  local graph = parse(('note for A "%s"\nactor A\nA --> B\nnote for B free text'):format(text))
  eq(graph:node("A").notes, {
    { side = "right", text = { "word word word word word word word word", "word word word word" } },
  })
  eq(graph:node("B").notes, { { side = "right", text = { "free text" } } })
end

T["parse()"]["reads the direction"] = function()
  eq(parse("A").direction, "LR")
  for word, direction in pairs({ TD = "TB", TB = "TB", BT = "BT", LR = "LR", RL = "RL" }) do
    eq(parse("direction " .. word .. "\nA").direction, direction)
  end
  eq(parse("direction TB\nA\ndirection RL").direction, "RL")
end

T["parse()"]["ignores styling"] = function()
  local graph = parse(table.concat({
    "actor A:::x",
    "A e1@--> B",
    "classDef x,y fill:#f96,stroke-width:2px",
    "classDef default stroke:#7f8ea3",
    "class A,B x,y",
    "class e1 x",
    "style A fill:#f96",
    "linkStyle 0 stroke:red",
    'click A href "https://example.com"',
    "e1@{ animate: true }",
  }, "\n"))
  eq(nodes(graph), { { "A", "actor", "A" }, { "B", "stadium", "B" } })
  -- Mermaid knows no such statement, so a use case may have its name.
  eq(#parse("click --> A\nclick o-- B\nclick e@-- C\nclick").nodes, 4)
end

T["parse()"]["reads the keyword with -beta, comments and no-break spaces"] = function()
  local source = "usecase-beta\n%% a comment\n\194\160actor\194\160A\naccTitle: x\nA\194\160-->\194\160B"
  local graph = assert(usecase.parse(assert(read(source, neovim)).lines, neovim))
  eq(nodes(graph), { { "A", "actor", "A" }, { "B", "stadium", "B" } })
end

-- { the lines after the keyword, the message }. Mermaid rejects them too.
local SYNTAX = {
  { "", "the diagram has no actors or use cases" },
  { "actor", 'line 2: cannot parse "actor"' },
  { "actor A B", 'line 2: cannot parse "actor A B"' },
  { "actor A[b]", 'line 2: cannot parse "actor A[b]"' },
  { "actor A, B --> C", 'line 2: cannot parse "actor A, B --> C"' },
  { "A()", 'line 2: cannot parse "A()"' },
  { "A(b", 'line 2: cannot parse "A(b"' },
  { "A(b (c))", 'line 2: cannot parse "A(b (c))"' },
  { "my-node", 'line 2: cannot parse "my-node"' },
  { "A -> B", 'line 2: cannot parse "A -> B"' },
  { "A -->", 'line 2: cannot parse "A -->"' },
  { "A <--> B", 'line 2: cannot parse "A <--> B"' },
  { "A --> B --> C", 'line 2: cannot parse "A --> B --> C"' },
  { "A --> end", 'line 2: cannot parse "A --> end"' },
  { "A ..> B", 'line 2: cannot parse "A ..> B"' },
  { "A ..> : uses B", 'line 2: cannot parse "A ..> : uses B"' },
  { "A ..> : includes B", 'line 2: cannot parse "A ..> : includes B"' },
  { "A <<>>", 'line 2: cannot parse "A <<>>"' },
  { "A:::", 'line 2: cannot parse "A:::"' },
  { "A(b)@{\ntype: x", "line 2: metadata is not closed" },
  { "A(b)@{ type: x %% }", "line 2: metadata is not closed" },
  { "A@{ icon: it's }\nB --> C@{ business: true }", "line 2: a quote in metadata is not closed" },
  { 'A(b)@{\nicon: "x\n}"', "line 3: a quote in metadata is not closed" },
  { "end", 'line 2: cannot parse "end"' },
  { "json A", 'line 2: cannot parse "json A"' },
  { "classDef", 'line 2: cannot parse "classDef"' },
  { "direction UP\nA", 'line 2: cannot parse "direction UP"' },
  { "note A x", 'line 2: cannot parse "note A x"' },
  { "note for A x", 'line 2: no actor or use case is named "A"', "A2" },
  { "skinparam x", 'line 2: cannot parse "skinparam x"' },
  { "A\nsystemBoundary B\nC", "line 3: a boundary is not closed" },
  { "systemBoundary B\nA --> C\nend", 'line 3: cannot parse "A --> C"' },
  { "systemBoundary B\nactor A --> C\nend", 'line 3: cannot parse "actor A --> C"' },
  { "systemBoundary B\nsystemBoundary C\nend\nend", 'line 3: cannot parse "systemBoundary C"' },
  { "systemBoundary B\ndirection LR\nend", 'line 3: cannot parse "direction LR"' },
  { "actor A\nA(x)", 'line 3: "A" names an actor and a use case' },
  { "A\nactor A", 'line 3: "A" names a use case and an actor' },
  { "A\nsystemBoundary A\nB\nend", 'line 3: "A" names a use case and a boundary' },
  { "A(x)\nA(y)", 'line 3: "A" has two labels' },
  { "A(x)\nA[x]", 'line 3: "A" has two shapes' },
  { "A <<x>>\nA <<y>>", 'line 3: "A" has two stereotypes' },
  { "systemBoundary B\nA\nend\nsystemBoundary C\nA\nend", 'line 6: "A" is in two boundaries' },
  { "actor A\nA --> B\nsystemBoundary B\nC\nend", "line 3: a relation cannot end at a boundary" },
  { "actor A\nA --|> B", "line 3: a generalization is between two actors or two use cases" },
  { "A ..> : include B\nactor B", "line 2: an include relation is between two use cases" },
  { "systemBoundary B\nC\nend\nnote for B x", 'line 5: no actor or use case is named "B"' },
}

T["parse()"]["rejects"] = MiniTest.new_set()

for _, case in ipairs(SYNTAX) do
  T["parse()"]["rejects"][case[1]] = function()
    local body = case[3] and case[1] .. "\n" .. case[3] or case[1]
    eq({ render(body) }, { nil, { kind = "syntax", message = case[2] } })
  end
end

-- { the lines after the keyword, the message }. Mermaid draws them.
local UNSUPPORTED = {
  { "A\njson B@{\n}", "line 3: json tables are not supported yet" },
  { 'A("`b`")', "line 2: markdown strings are not supported yet" },
  { 'actor "`b\nc`"', "line 2: markdown strings are not supported yet" },
  { 'A -- "`b`" --> C', "line 2: markdown strings are not supported yet" },
  { 'systemBoundary "`b`"\nA\nend', "line 2: markdown strings are not supported yet" },
  { 'A\nnote for A "`b`"', "line 3: markdown strings are not supported yet" },
}

T["parse()"]["reads a long line of metadata in no time"] = function()
  local started = vim.uv.hrtime()
  local graph = parse("actor A@{" .. ("'a%%' "):rep(20000) .. "}\nA --> B")
  eq(#graph.nodes, 2)
  eq((vim.uv.hrtime() - started) / 1e9 < 5, true)
end

T["parse()"]["reads a comment right after a text in quotes in metadata"] = function()
  eq(nodes(parse("actor A@{ icon: 'x'%% }\n}")), { { "A", "actor", "A" } })
end

T["parse()"]["does not draw"] = MiniTest.new_set()

for _, case in ipairs(UNSUPPORTED) do
  T["parse()"]["does not draw"][case[1]] = function()
    eq({ render(case[1]) }, { nil, { kind = "unsupported", message = case[2] } })
  end
end

T["render()"] = MiniTest.new_set()

-- { name, the lines after the keyword, the drawing }
local DRAWINGS = {
  {
    "draws two actors at one use case",
    [[
actor Customer
actor Staff
Customer --> Order
Staff --> Order]],
    [[
     ○
    ─┼─ ─────┐
    ╱ ╲      │ ╭───────╮
  Customer   ├►( Order )
             │ ╰───────╯
     ○       │
    ─┼─ ─────┘
    ╱ ╲
   Staff
]],
  },
  {
    "draws an actor that is a kind of another",
    [[
direction TB
actor Admin
actor Person
Admin --|> Person
Person --> Login]],
    [[
    ○
   ─┼─
   ╱ ╲
  Admin
    │
    ▽
    ○
   ─┼─
   ╱ ╲
  Person
    │
    ▼
╭───────╮
( Login )
╰───────╯
]],
  },
  {
    "draws an actor outside a boundary, right to left",
    [[
direction RL
actor Guest
systemBoundary Shop
Browse
end
Guest --> Browse]],
    [[
┌─ Shop ─────┐
│            │
│ ╭────────╮ │       ○
│ ( Browse )◄────── ─┼─
│ ╰────────╯ │      ╱ ╲
│            │     Guest
└────────────┘
]],
  },
  {
    "draws a side below an actor for more lines than fit under its label",
    [[
direction TB
actor A
A -- one --> X
B -- two --> A
A --o Y
A --x Z]],
    [[
        ╭───╮
        ( B )
        ╰─┬─╯
          │
          │
         two
          │
          ▼
          ○
         ─┼─
         ╱ ╲
          A
      ──┬─┬─┬──
  ┌─────┘ │ └────┐
  ○       ×      │
╭───╮   ╭───╮    │
( Y )   ( Z )   one
╰───╯   ╰───╯    │
                 │
                 ▼
               ╭───╮
               ( X )
               ╰───╯
]],
  },
  {
    "keeps the lines of an actor apart from its self-loop, left to right",
    [[
actor Bob
Bob --> Bob
Bob --> A
Bob --o A
Bob --x A
Bob -- hi --> A
Bob -- yo --> A]],
    [[
        ┌────────┐
      │ │        │ ╭───╮
      ├─┘┌──────┐└►(   )
   ○  ├──┘      └─○(   )
  ─┼─ ├───────────×( A )
  ╱ ╲ ├──┐      ┌─►(   )
  Bob ├─┐└─ hi ─┘┌►(   )
──┬───┘ │        │ ╰───╯
  │ ▲   └── yo ──┘
  └─┘
]],
  },
  {
    "keeps the lines of an actor apart from its self-loops, top to bottom",
    [[
direction TB
actor Bob
Bob --> Bob
Bob -- x --> Bob
Bob --> A]],
    [[
      │
      ├──┐
      │  │
   ○  │◄─┘
  ─┼─ │
  ╱ ╲ ├──┐
  Bob │  x
   │  │◄─┘
   │  │
   │  │
   │
   ▼
 ╭───╮
 ( A )
 ╰───╯
]],
  },
  {
    "joins the first of two notes to an actor past its self-loop",
    [[
direction TB
actor Customer
Customer --> Customer
note for Customer one
note for Customer two]],
    [[
           │
     ○     ├──┐
    ─┼─    │  │
    ╱ ╲    │◄─┘  ┌─────┐  ┌─────┐
  Customer │┄┄┄┄┄│ one │┄┄│ two │
           │     └─────┘  └─────┘
]],
  },
  {
    "joins notes to an actor and a use case past their self-loops, top to bottom",
    [[
direction TB
actor Bob
Bob --> Bob
Bob --> A
A -- again --> A
note for Bob hi
note for A a note]],
    [[
      │
   ○  ├──┐
  ─┼─ │  │
  ╱ ╲ │◄─┘  ┌────┐
  Bob │┄┄┄┄┄│ hi │
   │  │     └────┘
   │
   ▼
 ╭───╮
 (   )───┐
 ( A ) again
 (   )◄──┘    ┌────────┐
 (   )┄┄┄┄┄┄┄┄│ a note │
 ╰───╯        └────────┘
]],
  },
  {
    "joins notes to an actor and a use case past their self-loops, bottom to top",
    [[
direction BT
actor Bob
Bob --> Bob
Bob --> A
A -- again --> A
note for Bob hi
note for A a note]],
    [[
 ╭───╮        ┌────────┐
 (   )┄┄┄┄┄┄┄┄│ a note │
 ( A )◄──┐    └────────┘
 (   ) again
 (   )───┘
 ╰───╯
   ▲
   │
   │  │     ┌────┐
   ○  │┄┄┄┄┄│ hi │
  ─┼─ │◄─┐  └────┘
  ╱ ╲ │  │
  Bob ├──┘
      │
]],
  },
  {
    "joins notes to an actor and a use case past their self-loops, left to right",
    [[
direction LR
actor Bob
Bob --> Bob
Bob --> A
A -- again --> A
note for Bob hi
note for A a note]],
    [[
   ○
  ─┼─      ╭──────────╮
  ╱ ╲ ────►(    A     )
  Bob      ╰┬─────────╯
──┬─────    │       ▲┆
  │ ▲┆      └ again ┘┆
  └─┘┆               ┆
     ┆       ┌────────┐
 ┌────┐      │ a note │
 │ hi │      └────────┘
 └────┘
]],
  },
  {
    "joins notes to an actor and a use case past their self-loops, right to left",
    [[
direction RL
actor Bob
Bob --> Bob
Bob --> A
A -- again --> A
note for Bob hi
note for A a note]],
    [[
                  ○
╭──────────╮     ─┼─
(    A     )◄─── ╱ ╲
╰─────────┬╯     Bob
 ┆▲       │    ─────┬──
 ┆└ again ┘      ┆▲ │
 ┆               ┆└─┘
┌────────┐       ┆
│ a note │      ┌────┐
└────────┘      │ hi │
                └────┘
]],
  },
  {
    "ends no line at a blank line of a label",
    [[
actor A("Customer<br>")
X --> A
X --o A
X --x A
X -- A
X -- hi --> A]],
    [[
      ┌────────┐
╭───╮ │        │
(   )─┘┌──────┐└►│    ○
(   )──┘      └─○│   ─┼─
( X )───────────×│   ╱ ╲
(   )──┐      ┌──┤ Customer
(   )─┐└──────┘┌►│
╰───╯ │        │
      └── hi ──┘
]],
  },
  {
    "joins a note to a label with a blank line",
    [[
actor A("Customer<br>")
note for A hi]],
    [[
     ○
    ─┼─
    ╱ ╲
  Customer
     ┆
     ┆
   ┌────┐
   │ hi │
   └────┘
]],
  },
  {
    "keeps the lines of an actor apart from its note, right to left",
    [[
direction RL
actor U("Customer")
X --> U
X --o U
X --x U
X -- a -- U
X -- b -- U
note for U hi]],
    [[
             ┌───────┐
             │       │ ╭───╮
           │◄┘┌─────┐└─(   )
     ○     │○─┘     └──(   )
    ─┼─    │×──────────( X )
    ╱ ╲    ├──┐     ┌──(   )
  Customer └─┐└─ a ─┘┌─(   )
     ┆       │       │ ╰───╯
   ┌────┐    └── b ──┘
   │ hi │
   └────┘
]],
  },
  {
    "draws more lines than an actor has rows",
    [[
actor A
U -- one --> A
V -- two --o A
W --x A
X --> A
Y -- A
Z -- three -- A]],
    [[
         ╭───╮
         ( W )───┐
         ╰───╯   │
                 │
         ╭───╮   └──× ○
         ( X )──┬──► ─┼─
         ╰───╯  │┌── ╱ ╲
                ││┌─○ A
         ╭───╮  │││
         ( Y )───┤│
╭───╮    ╰───╯  │││
( U )─┐         │││
╰───╯ └── one ──┘││
                 ││
╭───╮ ┌── two ────┘
( V )─┘          │
╰───╯            │
                 │
                 │
╭───╮            │
( Z )─── three ──┘
╰───╯
]],
  },
  {
    "draws a relation of an actor with itself",
    [[
actor Bob
Bob -- calls --> Bob]],
    [[
      ○
     ─┼─
     ╱ ╲
     Bob
──┬──────────
  │       ▲
  └ calls ┘
]],
  },
  {
    "draws the note of an actor beside it, top to bottom",
    [[
direction TB
actor Customer
note for Customer A note]],
    [[
     ○        ┌────────┐
    ─┼─ ┄┄┄┄┄┄│ A note │
    ╱ ╲       └────────┘
  Customer
]],
  },
  {
    "joins a note at its text beside an actor in a rank with a taller use case, top to bottom",
    [[
direction TB
actor A
B("1<br>2<br>3")
note for A n]],
    [[
  ○    ┌───┐   ╭───╮
 ─┼─┄┄┄│ n │   ( 1 )
 ╱ ╲   └───┘   ( 2 )
  A            ( 3 )
               ╰───╯
]],
  },
  {
    "joins a note at its text beside an actor in a rank with a taller use case, bottom to top",
    [[
direction BT
actor A
B("1<br>2<br>3")
note for A n]],
    [[
               ╭───╮
  ○            ( 1 )
 ─┼─   ┌───┐   ( 2 )
 ╱ ╲┄┄┄│ n │   ( 3 )
  A    └───┘   ╰───╯
]],
  },
  {
    "draws the note of an actor below it, left to right",
    [[
actor Customer
note for Customer A note]],
    [[
     ○
    ─┼─
    ╱ ╲
  Customer
     ┆
 ┌────────┐
 │ A note │
 └────────┘
]],
  },
  {
    "draws stereotypes",
    [[
actor A(Sales agent) <<Employee>>
A --> B[Quote] <<Record>>]],
    [[
       ○
      ─┼─         ┌──────────┐
      ╱ ╲ ───────►│ «Record» │
  «Employee»      │  Quote   │
  Sales agent     └──────────┘
]],
  },
}

for _, case in ipairs(DRAWINGS) do
  T["render()"][case[1]] = function()
    parse(case[2])
    eq(drawing(case[2]), (case[3]:gsub("\n$", "")))
  end
end

T["render()"]["marks the figure of an actor as a node and its label as text"] = function()
  local diagram = assert(render("actor A"))
  eq(diagram.chunks[2], { { " " }, { "─┼─", "node" } })
  eq(diagram.chunks[4], { { "  " }, { "A", "text" } })
end

T["render()"]["shows the title of the front matter"] = function()
  local diagram = assert(mermaid.render("---\ntitle: Orders\n---\nusecase\nactor Customer", { measure = neovim }))
  eq(vim.trim(diagram.lines[1]), "Orders")
end

T["render()"]["draws every kind of line at an actor, in every direction"] = function()
  local body = table.concat({
    'actor A("%s")',
    "actor B",
    "A --> U",
    "A -- text --> V",
    "A --o V",
    "W --x A",
    "X -- to it --> A",
    "Y <-- A",
    "B --|> A",
    'note for A "A note"',
  }, "\n")
  for _, label in ipairs({ "", "A", "Ann", "Anna", "A long name of an actor", "用户", "Two<br>lines" }) do
    for _, direction in ipairs({ "TB", "BT", "LR", "RL" }) do
      local source = ("direction %s\n%s"):format(direction, body:format(label))
      parse(source)
      parse(source .. "\nA --> A\nA -- again --x A")
    end
  end
end

T["render()"]["draws the lines of an actor without a label up to its figure"] = function()
  local diagram = assert(render('actor A("")\nX --> A\nY --> A'))
  eq(diagram.lines, {
    "╭───╮",
    "( X )─┐",
    "╰───╯ │   ○",
    "      ├► ─┼─",
    "╭───╮ │  ╱ ╲",
    "( Y )─┘",
    "╰───╯",
  })
end

return T
