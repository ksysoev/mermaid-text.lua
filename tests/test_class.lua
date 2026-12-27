-- Class diagrams: the parser (lua/mermaid_text/class.lua) and what render() draws of it. The examples of Mermaid's
-- documentation, and a drawing with every relation, are in tests/diagram_samples.lua. The modules touch no buffer: the
-- cases run in the runner, without a child Neovim.

local MiniTest = require("mini.test")

local Text = require("mermaid_text.text")
local check = require("tests.check")
local class = require("mermaid_text.class")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local DIRECTIONS = { "TB", "BT", "LR", "RL" }

-- The graph of a diagram, the arguments being its lines after the keyword. Its drawing passes tests/check.lua in every
-- direction.
local function graph_of(...)
  local source = assert(read(table.concat({ "classDiagram", ... }, "\n"), neovim))
  local graph, err = class.parse(source.lines, neovim)
  assert(graph, err and err.message)
  local own = graph.direction
  for _, direction in ipairs(DIRECTIONS) do
    graph.direction = direction
    eq({ direction, check.problem(graph) }, { direction, nil })
  end
  graph.direction = own
  return graph
end

-- The drawing of a diagram, checked as graph_of() does.
local function draw(...)
  graph_of(...)
  local diagram, err = mermaid.render(table.concat({ "classDiagram", ... }, "\n"), { measure = neovim })
  return assert(diagram, err and err.message).lines
end

local function error_of(...)
  local diagram, err = mermaid.render(table.concat({ "classDiagram", ... }, "\n"), { measure = neovim })
  eq(diagram, nil)
  return err
end

-- The nodes of a graph as "namespace/id shape label", the namespace by its title.
local function nodes_of(graph)
  return vim.tbl_map(function(node)
    local subgraph = graph:subgraph_of(node.id)
    local namespace = subgraph and table.concat(subgraph.title, "|") .. "/" or ""
    return ("%s%s %s %s"):format(namespace, node.id, node.shape, table.concat(node.label, "|"))
  end, graph.nodes)
end

local function edges_of(graph)
  return vim.tbl_map(function(edge)
    return check.edge_key(
      edge.from,
      edge.to,
      edge.tail,
      edge.head,
      edge.line,
      edge.label,
      edge.tail_label,
      edge.head_label
    )
  end, graph.edges)
end

-- The subgraphs of a graph as "parent > title".
local function frames_of(graph)
  return vim.tbl_map(function(subgraph)
    local parent = subgraph.parent and table.concat(subgraph.parent.title, "|") .. " > " or ""
    return parent .. table.concat(subgraph.title, "|")
  end, graph.subgraphs)
end

-- The rows of each compartment of the class `A`.
local function rows_of(...)
  return vim.tbl_map(function(section)
    return vim.tbl_map(function(row)
      return row[1]
    end, section.rows)
  end, graph_of(...):node("A").sections or {})
end

T["class"] = MiniTest.new_set()

T["class"]["without members is a box with its name"] = function()
  local expected = { "┌────────┐", "│ Animal │", "└────────┘" }
  eq(draw("class Animal"), expected)
  eq(draw("class Animal {}"), expected)
  eq(draw("class Animal{", "", "}"), expected)
end

T["class"]["with attributes and methods has three compartments"] = function()
  local expected = {
    "┌───────────────┐",
    "│    Animal     │",
    "├───────────────┤",
    "│ +int age      │",
    "│ -String name$ │",
    "├───────────────┤",
    "│ #eat(food)*   │",
    "│ ~run() bool   │",
    "└───────────────┘",
  }
  eq(draw("class Animal {", "+int age", "#eat(food)*", "-String name$", "~run() bool", "}"), expected)
  eq(draw("Animal : +int age", "Animal : #eat(food)*", "Animal: -String name$", "Animal:~run() bool"), expected)
end

T["class"]["with members of one kind has two compartments"] = function()
  eq(rows_of("class A { x }"), { { "x" } })
  eq(rows_of("class A { x() }"), { { "x()" } })
end

T["class"]["has the names of Mermaid's grammar"] = function()
  local graph = graph_of(
    "class A-b.c",
    "class 名前",
    "class 2FA",
    "class `any <text>, at all`",
    "class _x~T~",
    "class `B`",
    "B --> `A-b.c`"
  )
  eq(nodes_of(graph), {
    "A-b.c rect A-b.c",
    "名前 rect 名前",
    "2FA rect 2FA",
    "any <text>, at all rect any <text>, at all",
    "_x rect _x<T>",
    "B rect B",
  })
end

T["class"]["may have the name of a keyword before a relation or a member"] = function()
  local graph = graph_of("note --> link", "class <|-- style", "click : x", "direction : y", "namespace .. note")
  eq(edges_of(graph), {
    check.edge_key("note", "link", nil, "open", "normal"),
    check.edge_key("class", "style", "triangle", nil, "normal"),
    check.edge_key("namespace", "note", nil, nil, "dotted"),
  })
  eq(#graph.nodes, 7)
end

T["class"]["with the name of a keyword may have what any name has before a relation or a member"] = function()
  eq(edges_of(graph_of('link "1" --> "*" Item', "click~T~:::x <|-- style:::y", 'callback:::x "a b"..note')), {
    check.edge_key("link", "Item", nil, "open", "normal", nil, "1", "*"),
    check.edge_key("click", "style", "triangle", nil, "normal"),
    check.edge_key("callback", "note", nil, nil, "dotted", nil, "a b"),
  })
  eq(nodes_of(graph_of("link~T~ : x", "style:::y : z()")), { "link rect link<T>", "style rect style" })
  -- These style A, or make it clickable.
  local ignored = { 'link A "url"', 'callback A "fn"', "style A fill:#f9f", 'click A href "x"', 'cssClass "A" x' }
  eq(nodes_of(graph_of("class A", unpack(ignored))), { "A rect A" })
end

T["class"]["that is only a name on a line is not declared"] = function()
  eq(nodes_of(graph_of("A", "class B", "C")), { "B rect B" })
end

T["class"]["shows its last label, and the first type parameter with it"] = function()
  local graph = graph_of('class A["One"]', "A --> A", 'class A~T~["Two<br>lines"]', "class A~U~")
  eq(nodes_of(graph), { "A rect Two|lines<T>" })
end

T["class"]["takes every part of its declaration on one line"] = function()
  local graph = graph_of('class A~T~["Label"]:::style <<service>> { +x', "y() }")
  eq(nodes_of(graph), { "A rect «service»|Label<T>" })
  eq(#graph.nodes[1].sections, 2)
end

T["class"]["is read the same with no-break spaces"] = function()
  local lines = { "class A {", "  +x", "}", 'A "1" --> B : a' }
  local spaced = vim.tbl_map(function(line)
    return (line:gsub(" ", "\194\160"))
  end, lines)
  eq(draw(unpack(spaced)), draw(unpack(lines)))
end

T["class"]["keeps the no-break spaces of its texts"] = function()
  local graph = graph_of("class A {", "+int\194\160x", "}", "A --> B : a\194\160b")
  eq(graph.nodes[1].sections, { { rows = { { "+int\194\160x" } } } })
  eq(graph.edges[1].label, { "a\194\160b" })
end

T["member"] = MiniTest.new_set()

T["member"]["shows its generics"] = function()
  -- { as it is written, as it is drawn }
  for _, case in ipairs({
    { "List~int~ x", "List<int> x" },
    { "-List~List~int~~ x", "-List<List<int>> x" },
    { "~List~int~ x", "~List<int> x" },
    { "~x", "~x" },
    { "Map~string, List~T~~ x", "Map<string, List<T>> x" },
    { "List~? extends T~ x", "List<? extends T> x" },
    { "List~?~ x", "List<?> x" },
    { "List~List~? super T~~ x", "List<List<? super T>> x" },
    { "List~T~? x", "List<T>? x" },
    { "List~BR~ x", "List<BR> x" },
    { "Map~K, List~?~~ x", "Map<K, List<?>> x" },
    { "Vec~&str~ x", "Vec<&str> x" },
    { "~Box~[u8]~ x", "~Box<[u8]> x" },
    { "f(List~int~items)", "f(List<int>items)" },
    { "a~b~c~", "a~b~c~" },
    { "Map~K, Vec~&str~~ x", "Map<K, Vec<&str>> x" },
    { "Map~Vec~&str~, List~? extends T~~ x", "Map<Vec<&str>, List<? extends T>> x" },
    { "Map~K, Vec~[u8]~~ x", "Map<K, Vec<[u8]>> x" },
    { "f(List~T~[] a, Vec~&str~ b)", "f(List<T>[] a, Vec<&str> b)" },
    { "f(Map~K, V~? a, List~?~ b)", "f(Map<K, V>? a, List<?> b)" },
    -- Not clear, or no pairs.
    { "Map~K, Vec~&str~[x], T~ y", "Map~K, Vec~&str~[x], T~ y" },
    { "a~~ b", "a~~ b" },
    { "a~ b~", "a~ b~" },
    { "a~b", "a~b" },
    { "a~ b", "a~ b" },
  }) do
    eq({ case[1], rows_of("class A {", case[1], "}") }, { case[1], { { case[2] } } })
  end
end

T["member"]["is text to the end of its line in braces"] = function()
  eq(rows_of("class A {", "-id : int; %", 'x "y"', "a --> b", "}"), { { "-id : int; %", 'x "y"', "a --> b" } })
end

T["member"]["may be named as a text for screen readers, or have percent signs"] = function()
  eq(rows_of("namespace N { class A {", "accTitle : String", "accDescr: String", "+rate(int x) %% y", "%% z", "} }"), {
    { "accTitle : String", "accDescr: String" },
    { "+rate(int x) %% y" },
  })
end

-- lua/mermaid_text/source.lua finds the braces of a class before the parser does.
for _, opening in ipairs({
  "class A {",
  "class A{",
  "class A <<x: y>> {",
  "class A <<x`y>> {",
  "class A~T:U~ {",
  'class A~T"~{',
  'class A["a: {b}`"] {',
  'class A:::s ["x"]:::t-u <<y>> {',
  "class `A`{",
  "class`A` {",
  "namespace N.M { class A {",
  'namespace `N {` [ "x: {" ] { class A~{~ {',
}) do
  T["member"]["is text after `" .. opening .. "`"] = function()
    local closing = opening:find("^namespace") and "} }" or "}"
    local expected = { { "accTitle: x", "a %% b" } }
    eq(rows_of(opening, "accTitle: x", "a %% b", closing), expected)
    eq(rows_of(opening .. " accTitle: x", "a %% b " .. closing .. " %% c"), expected)
    eq(rows_of(opening .. " a %% b " .. closing .. " %% c"), { { "a %% b" } })
  end
end

T["class"]["may have percent signs in its name in backticks"] = function()
  eq(
    draw("class `a %% b` %% c"),
    { "┌────────┐", "│ a %% b │", "└────────┘" }
  )
end

T["member"]["after a name may have entity codes and line breaks"] = function()
  eq(rows_of("A : x #quot;y#quot;", "A : one<br>two"), { { 'x "y"', "one", "two" } })
end

T["member"]["that is blank is none"] = function()
  local graph = graph_of("A :", "A: ")
  eq({ nodes_of(graph), graph.nodes[1].sections }, { { "A rect A" }, nil })
end

T["annotation"] = MiniTest.new_set()

T["annotation"]["is drawn above the name, however it is written"] = function()
  local expected = {
    "┌─────────────┐",
    "│ «interface» │",
    "│    Shape    │",
    "└─────────────┘",
  }
  eq(draw("class Shape <<interface>>"), expected)
  eq(draw("class Shape", "<<interface>> Shape"), expected)
  eq(draw("class Shape {", "<<interface>>", "}"), expected)
  eq(draw("class Shape", "Shape : <<interface>>"), expected)
end

T["annotation"]["may be one of several"] = function()
  eq(nodes_of(graph_of("class A <<x>> {", "<<y>>", "}", "<<z>> A")), { "A rect «x»|«y»|«z»|A" })
end

T["relation"] = MiniTest.new_set()

-- { as it is written, with the head at the other end, head, line }
local RELATIONS = {
  { "<|--", "--|>", "triangle", "normal" },
  { "*--", "--*", "diamond", "normal" },
  { "o--", "--o", "hollow_diamond", "normal" },
  { "<--", "-->", "open", "normal" },
  { "<..", "..>", "open", "dotted" },
  { "<|..", "..|>", "triangle", "dotted" },
  { "--", "--", nil, "normal" },
  { "..", "..", nil, "dotted" },
}

for _, case in ipairs(RELATIONS) do
  T["relation"][("%s and %s"):format(case[1], case[2])] = function()
    local at_start = { check.edge_key("A", "B", case[3], nil, case[4]) }
    for _, space in ipairs({ " ", "  " }) do
      eq(edges_of(graph_of("A" .. space .. case[1] .. space .. "B")), at_start)
    end
    local at_end = { check.edge_key("A", "B", nil, case[3], case[4]) }
    for _, direction in ipairs({ "BT", "LR", "RL" }) do
      eq(edges_of(graph_of("direction " .. direction, "A " .. case[2] .. " B")), at_end)
    end
    -- Turned around, so that the parent is above.
    if case[3] == "triangle" then
      at_end = { check.edge_key("B", "A", "triangle", nil, case[4]) }
    end
    eq(edges_of(graph_of("A " .. case[2] .. " B")), at_end)
  end
end

T["relation"]["needs no spaces, but for an `o`, which may end or start a name"] = function()
  eq(edges_of(graph_of("A<|--B")), { check.edge_key("A", "B", "triangle", nil, "normal") })
  eq(edges_of(graph_of('A"1"*--"2"B:x')), {
    check.edge_key("A", "B", "diamond", nil, "normal", { "x" }, "1", "2"),
  })
  eq(edges_of(graph_of("Ao--order")), { check.edge_key("Ao", "order", nil, nil, "normal") })
end

T["relation"]["puts a parent above its child, with the texts of the ends"] = function()
  local expected = {
    "┌────────┐",
    "│ Animal │",
    "└────────┘",
    "    △ 1",
    "    │",
    "   is a",
    "    │",
    "    │",
    "    │ *",
    " ┌──┴───┐",
    " │ Duck │",
    " └──────┘",
  }
  eq(draw('Animal "1" <|-- "*" Duck : is a'), expected)
  eq(draw('Duck "*" --|> "1" Animal : is a'), expected)
end

T["relation"]["to a parent is laid out as written in the other directions"] = function()
  local expected = {
    "┌────────┐",
    "│ Animal │",
    "└────────┘",
    "    △ 1",
    "    │",
    "    │ *",
    " ┌──┴───┐",
    " │ Duck │",
    " └──────┘",
  }
  -- Also when the direction comes after the relation.
  eq(draw('Duck "*" --|> "1" Animal', "direction BT"), expected)
  eq(draw("direction LR", "Duck --|> Animal"), {
    "┌──────┐   ┌────────┐",
    "│ Duck ├──▷│ Animal │",
    "└──────┘   └────────┘",
  })
  eq(edges_of(graph_of("direction LR", "A <|-- B", "B --|> A")), {
    check.edge_key("A", "B", "triangle", nil, "normal"),
    check.edge_key("B", "A", nil, "triangle", "normal"),
  })
end

-- Where the box of a class is in a drawing: the row of its name.
local function row_of(lines, name)
  for row, line in ipairs(lines) do
    if line:find("│ +" .. name .. " +│") then
      return row
    end
  end
  error("no box of " .. name)
end

-- { what, the lines, classes from the top down }
local PARENTS = {
  { "a decorator", { "Decorator --|> Component", "Decorator o-- Component" }, { "Component", "Decorator" } },
  { "a composite", { "Composite o-- Component : has", "Component <|-- Composite" }, { "Component", "Composite" } },
  { "a grandparent", { "C ..|> B", "B --|> A", 'C "1" --> "2" A : x' }, { "A", "B", "C" } },
  { "two triangles", { "B --|> A", "B <|--|> A" }, { "A", "B" } },
  {
    "a class named first that leads to the child",
    { "Client --> Decorator", "Decorator --|> Component", "Decorator --> Component" },
    { "Component", "Decorator" },
  },
}

for _, case in ipairs(PARENTS) do
  T["relation"]["puts a parent above its child also with another relation: " .. case[1]] = function()
    local lines = draw(unpack(case[2]))
    for index = 2, #case[3] do
      eq(row_of(lines, case[3][index - 1]) < row_of(lines, case[3][index]), true)
    end
  end
end

T["relation"]["from a child to its parent keeps its ends and texts"] = function()
  eq(draw("Duck --|> Animal", 'Duck "1" o-- "*" Animal'), draw("Animal <|-- Duck", 'Animal "*" --o "1" Duck'))
end

T["relation"]["may be in a cycle of inheritance"] = function()
  eq(#graph_of("A <|-- B", "B <|-- A", "A --> B", "A <|-- A", "A --> A").edges, 5)
end

T["relation"]["may have a head at both ends"] = function()
  local graph = graph_of("A <|--|> B", "C o--* D", "E <..> F", "G *--|> H", "I <|--o J")
  eq(edges_of(graph), {
    check.edge_key("A", "B", "triangle", "triangle", "normal"),
    check.edge_key("C", "D", "hollow_diamond", "diamond", "normal"),
    check.edge_key("E", "F", "open", "open", "dotted"),
    check.edge_key("H", "G", "triangle", "diamond", "normal"),
    check.edge_key("I", "J", "triangle", "hollow_diamond", "normal"),
  })
end

T["relation"]["draws both multiplicities and the label"] = function()
  eq(draw("direction LR", 'Customer "1" --> "0..*" Order : places'), {
    "┌──────────┐                        ┌───────┐",
    "│ Customer ├─ 1 ─── places ── 0..* >│ Order │",
    "└──────────┘                        └───────┘",
  })
end

T["relation"]["may be one of two between the same classes, and lead to its own class"] = function()
  local graph = graph_of("A --> B : x", "A ..> B : y", "A --> A : z")
  eq(edges_of(graph), {
    check.edge_key("A", "B", nil, "open", "normal", { "x" }),
    check.edge_key("A", "B", nil, "open", "dotted", { "y" }),
    check.edge_key("A", "A", nil, "open", "normal", { "z" }),
  })
end

T["relation"]["that is written twice alike is drawn once"] = function()
  eq(#graph_of("A <|-- B", "A <|-- B", "B --|> A").edges, 1)
end

T["relation"]["has a label with line breaks and entity codes, and none when it is blank"] = function()
  local graph = graph_of("A --> B : one<br>two\\nthree", "A --> C : #quot;x#quot;", "A --> D :")
  eq(graph.edges[1].label, { "one", "two", "three" })
  eq(graph.edges[2].label, { '"x"' })
  eq(graph.edges[3].label, nil)
end

T["lollipop"] = MiniTest.new_set()

T["lollipop"]["is a circle, one for each relation"] = function()
  local graph = graph_of("bar ()-- foo", "foo --() bar", "bar ()-- bar", 'foo "1" ..() baz : x')
  eq(nodes_of(graph), {
    "foo rect foo",
    "bar rect bar",
    "`interface:1 circle bar",
    "`interface:2 circle bar",
    "`interface:3 circle bar",
    "`interface:4 circle baz",
  })
  eq(edges_of(graph), {
    check.edge_key("`interface:1", "foo", nil, nil, "normal"),
    check.edge_key("foo", "`interface:2", nil, nil, "normal"),
    check.edge_key("`interface:3", "bar", nil, nil, "normal"),
    check.edge_key("foo", "`interface:4", nil, nil, "dotted", { "x" }, "1"),
  })
end

T["lollipop"]["is in the namespace of its class"] = function()
  local graph = graph_of("namespace N {", "class foo", "}", "bar ()-- foo")
  eq(nodes_of(graph), { "N/foo rect foo", "N/`interface:1 circle bar" })
end

T["namespace"] = MiniTest.new_set()

T["namespace"]["is a frame around its classes"] = function()
  eq(draw("namespace Shapes {", "class Circle", "class Square", "}"), {
    "┌─ Shapes ────────────────┐",
    "│                         │",
    "│ ┌────────┐   ┌────────┐ │",
    "│ │ Circle │   │ Square │ │",
    "│ └────────┘   └────────┘ │",
    "│                         │",
    "└─────────────────────────┘",
  })
end

T["namespace"]["may be nested, by its name or its braces"] = function()
  local graph = graph_of(
    'namespace A.B["The B"] {',
    "class x",
    "}",
    "namespace A { namespace C.D { class y { +z } }",
    "class w }",
    "namespace A.B { class v }"
  )
  eq(frames_of(graph), { "A", "A > The B", "A > C", "C > D" })
  eq(nodes_of(graph), { "The B/x rect x", "D/y rect y", "A/w rect w", "The B/v rect v" })
end

T["namespace"]["holds a class that it is the last to declare"] = function()
  local graph = graph_of("x --> y", "namespace A { class x }", "namespace B { class x }", "class x")
  -- Nothing is left in A.
  eq(frames_of(graph), { "B" })
  eq(nodes_of(graph), { "B/x rect x", "y rect y" })
end

T["namespace"]["may have the name of a class"] = function()
  eq(nodes_of(graph_of("namespace A {", "class A", "}", "A --> B")), { "A/A rect A", "B rect B" })
end

T["namespace"]["holds the notes in it that are beside no class"] = function()
  local graph = graph_of('namespace N {\nnote "x"\n}', 'namespace M {\nnote for A "y"\n}', "class A")
  eq(frames_of(graph), { "N" })
  eq(nodes_of(graph), { "A rect A", "N/`note:1 rect x" })
end

T["note"] = MiniTest.new_set()

T["note"]["for a class is beside it, joined by a dashed line"] = function()
  local expected = {
    "┌─────────┐  ┌──────┐",
    "│ can fly │┄┄│ Duck │",
    "│ or swim │  └──────┘",
    "└─────────┘",
  }
  eq(draw("class Duck", 'note for Duck "can fly\\nor swim"'), expected)
  eq(draw('note for Duck "can fly<br>or swim"', "class Duck"), expected)
end

T["note"]["of one line is joined at its text in a rank with a taller class"] = function()
  eq(draw("class A {", "x", "y", "}", "class B {", "x", "y", "z", "}", 'note for A "n"'), {
    "       ┌───┐   ┌───┐",
    "┌───┐  │ A │   │ B │",
    "│ n │┄┄├───┤   ├───┤",
    "└───┘  │ x │   │ x │",
    "       │ y │   │ y │",
    "       └───┘   │ z │",
    "               └───┘",
  })
end

T["note"]["for a class with a relation to itself is joined to it"] = function()
  local lines = table.concat(draw("A --> A", 'note for A "x"'), "\n")
  eq(lines:find("│ x │┄┄│ A", 1, true) ~= nil, true)
end

T["note"]["for no class is a box of its own"] = function()
  local graph = graph_of('note "general"', 'note for Missing "lost"', "Missing", 'note ""', "class A")
  eq(nodes_of(graph), {
    "A rect A",
    "`note:1 rect general",
    "`note:2 rect lost",
    "`note:3 rect  ",
  })
  eq(graph.edges, {})
end

T["note"]["wraps at 40 cells, beside a class or not"] = function()
  local text = ("word "):rep(9) .. "<br>" .. ("x"):rep(41)
  local wrapped = { ("word "):rep(8):sub(1, -2), "word", ("x"):rep(40), "x" }
  local graph = graph_of("class A", ('note for A "%s"'):format(text), ('note "%s"'):format(text))
  eq(graph:node("A").notes, { { side = "left", text = wrapped } })
  eq(graph:node("`note:1").label, wrapped)
end

T["note"]["does not wrap at a no-break space"] = function()
  local graph = graph_of("class A", ('note for A "%s 100#nbsp;km"'):format(("x"):rep(35)))
  eq(graph:node("A").notes[1].text, { ("x"):rep(35), "100\194\160km" })
end

T["direction"] = MiniTest.new_set()

T["direction"]["is the last one given"] = function()
  eq(graph_of("class A").direction, "TB")
  for _, direction in ipairs(DIRECTIONS) do
    eq(graph_of("direction LR", "class A", "direction " .. direction).direction, direction)
  end
end

T["styling"] = MiniTest.new_set()

T["styling"]["is ignored"] = function()
  local plain = draw("namespace N {", "class A", "class B {", "+x", "}", "}", "A --> B : y")
  eq(
    draw(
      "classDef default fill:#f9f,stroke:#333,stroke-width:4px;",
      "classDef one,two font-size:12pt",
      "namespace N {",
      "class A:::one",
      "style A fill:#bbf",
      "class B:::two-three {",
      "+x",
      "}",
      "}",
      "A:::one --> B:::two : y",
      "style A fill:#f9f,stroke:#333,stroke-dasharray: 5 5",
      'cssClass "A,B" one;',
      'click A href "https://example.com" "Tooltip" _blank',
      'click B call callback("x") "Tooltip"',
      'link A "https://example.com" "Tooltip"',
      'callback B "callback" "Tooltip"'
    ),
    plain
  )
end

T["styling"]["leaves the text of an icon as it is written"] = function()
  eq(nodes_of(graph_of('class A["fa:fa-car Car"]')), { "A rect fa:fa-car Car" })
end

T["keyword"] = function()
  local expected = mermaid.render("classDiagram\nclass A")
  eq(mermaid.render("classDiagram-v2\nclass A"), expected)
  eq(mermaid.render("classDiagram-beta\nclass A"), expected)
  eq({ class.parse({ "pie" }, neovim) }, { nil, { kind = "unsupported", message = '"pie" is not supported' } })
end

T["error"] = MiniTest.new_set()

-- { the lines after the keyword, message }
local UNSUPPORTED = {
  { 'class A["`**a**`"]', "line 2: markdown strings are not supported yet" },
  { 'class A\nnote for A "`a`"', "line 3: markdown strings are not supported yet" },
  { 'A --> B : "`a`"', "line 2: markdown strings are not supported yet" },
  { 'A "`1`" --> B', "line 2: markdown strings are not supported yet" },
  { 'A : +"`a`"', "line 2: markdown strings are not supported yet" },
  { 'class A\nnote "one\ntwo"', "line 3: quoted texts of several lines are not supported yet" },
  { 'class A["one\ntwo"]', "line 2: quoted texts of several lines are not supported yet" },
  { "A ()--() B", "line 2: lollipops with another end are not supported yet" },
  { "A ()--> B", "line 2: lollipops with another end are not supported yet" },
  { "A *..() B", "line 2: lollipops with another end are not supported yet" },
  { "class ` `", "line 2: a name is blank" },
  { 'class A[" "]', "line 2: a label is blank" },
}

for _, case in ipairs(UNSUPPORTED) do
  T["error"]["unsupported: " .. vim.inspect(case[1])] = function()
    eq(error_of(case[1]), { kind = "unsupported", message = case[2] })
  end
end

local ONLY_ITEMS = "only classes, notes and namespaces can be in a namespace"

local SYNTAX = {
  { "", "the diagram has no classes" },
  { "A\nstyle A fill:#fff", "the diagram has no classes" },
  { "class", 'line 2: cannot parse "class"' },
  { "class A B", 'line 2: cannot parse "B"' },
  { "class A; class B", 'line 2: cannot parse "; class B"' },
  { "class A[text]", 'line 2: cannot parse "[text]"' },
  { "class A~T", 'line 2: cannot parse "~T"' },
  { "class `A", 'line 2: cannot parse "`A"' },
  { "class A\n{", 'line 3: cannot parse "{"' },
  { "Class A", 'line 2: cannot parse "A"' },
  { "class A {\nx\n", "line 2: the members of a class are not closed" },
  { "class A {\nx() { }\n}", 'line 3: cannot parse "x() { }"' },
  { "class A {\n} B", 'line 3: cannot parse "B"' },
  { "class A\n}", "line 3: `}` without a namespace" },
  { "[*] --> A", 'line 2: cannot parse "[*] --> A"' },
  { "A --> [*]", 'line 2: cannot parse "[*]"' },
  { "A -->", "line 2: a relation has no class after it" },
  { "A ---> B", 'line 2: cannot parse "-> B"' },
  { "A -> B", 'line 2: cannot parse "-> B"' },
  { 'A "1" B', 'line 2: cannot parse "B"' },
  { 'A "1 --> B', "line 2: a quoted text is not closed" },
  { "A --> B C", 'line 2: cannot parse "C"' },
  { "A --> B : x: y", 'line 2: cannot parse ": y"' },
  { "A : x: y", 'line 2: cannot parse ": y"' },
  { "A : x; y", 'line 2: cannot parse "; y"' },
  { "<<x>> A", 'line 2: the class "A" is not named before its annotation' },
  { "class A\n<<>> A", 'line 3: cannot parse "<<>> A"' },
  { "note A", 'line 2: cannot parse "A"' },
  { 'note "x" y', 'line 2: cannot parse "y"' },
  { "class A\nnote for A", 'line 3: cannot parse "note for A"' },
  { "direction XX", 'line 2: cannot parse "XX"' },
  { "namespace N", "line 2: a namespace has no `{` on its line" },
  { "namespace N\n{\nclass A\n}", "line 2: a namespace has no `{` on its line" },
  { "namespace {\nclass A\n}", 'line 2: cannot parse "{"' },
  { "namespace N M {\nclass A\n}", 'line 2: cannot parse "M {"' },
  { "namespace N {\n}", "line 2: a namespace has no classes" },
  { "namespace N {\nstyle A x\n}", "line 2: a namespace has no classes" },
  { "class A\nnamespace N {\nclass B", "line 3: a namespace is not closed" },
  { "namespace N {\nA --> B\n}", "line 3: " .. ONLY_ITEMS },
  { "namespace N {\nclass A\nA : x\n}", "line 4: " .. ONLY_ITEMS },
  { "namespace N {\nclass A\n<<x>> A\n}", "line 4: " .. ONLY_ITEMS },
  { "namespace N {\ndirection LR\n}", "line 3: " .. ONLY_ITEMS },
  { "namespace N {\n[*]\n}", 'line 3: cannot parse "[*]"' },
}

for _, case in ipairs(SYNTAX) do
  T["error"]["syntax: " .. vim.inspect(case[1])] = function()
    eq(error_of(case[1]), { kind = "syntax", message = case[2] })
  end
end

T["error"]["syntax: text after the keyword"] = function()
  local _, err = mermaid.render("classDiagram class A")
  eq(err, { kind = "syntax", message = 'line 1: cannot parse "class A"' })
end

T["error"]["comes soon for a source that is too long to draw"] = function()
  local started = vim.uv.hrtime()
  local sources = {
    "A : " .. ("#a;"):rep(50000),
    "class " .. ("a."):rep(50000),
    "namespace " .. ("a."):rep(50000) .. "a {",
    ("A --> B : x\n"):rep(20000),
    "class A {\n" .. ("x~a~\n"):rep(50000) .. "}",
    'note "' .. ("x<br>"):rep(50000) .. '"',
    "class A <<" .. ("x"):rep(100000),
    "<<" .. (" "):rep(100000) .. "x",
  }
  for _, source in ipairs(sources) do
    mermaid.render("classDiagram\n" .. source, { measure = neovim })
  end
  eq((vim.uv.hrtime() - started) / 1e9 < 5, true)
end

T["error"]["comes soon for a long line of one token, wherever a text may be"] = function()
  local tokens = {
    "x",
    "x ",
    "~",
    "~a",
    "~?",
    "~? ",
    "<",
    "<<",
    ">",
    '"',
    "`",
    ":",
    "::: ",
    "#",
    "#a",
    "-",
    ".",
  }
  local starts = { "", "class A", "class A <<", "class A {\n", "A : ", "A --> B : ", "A ", "note ", "link " }
  local started = vim.uv.hrtime()
  for _, token in ipairs(tokens) do
    local long = token:rep(50000)
    for _, start in ipairs(starts) do
      -- Only parsed: a drawing may be as wide as the line.
      class.parse(vim.split("classDiagram\n" .. start .. long, "\n"), neovim)
    end
  end
  eq((vim.uv.hrtime() - started) / 1e9 < 10, true)
end

T["Text.generics()"] = function()
  -- What ER diagrams rely on: a `?` after a parameter does not open one.
  eq(Text.generics("list~T~?"), "list<T>?")
  eq(Text.generics("map~string, list~T~?~"), "map<string, list<T>?>")
  eq(Text.generics("map~string, list~T~[10]~"), "map<string, list<T>[10]>")
  eq(Text.generics("a~b~c~"), "a~b~c~")
end

return T
