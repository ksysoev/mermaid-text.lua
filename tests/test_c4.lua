-- The C4 diagrams: the parser (lua/mermaid_text/c4.lua) and what render() draws of it. The examples of Mermaid's
-- documentation are in tests/diagram_samples.lua. Diagrams in the syntax of `c4-beta` have specs of their own,
-- tests/test_c4_beta.lua.

local MiniTest = require("mini.test")

local c4 = require("mermaid_text.c4")
local check = require("tests.check")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- The graph of a diagram, `body` being its lines after the keyword, and its title.
local function parse(body, keyword)
  local source = assert(read((keyword or "C4Context") .. "\n" .. body, neovim))
  local graph, title = c4.parse(source.lines, neovim)
  assert(graph, type(title) == "table" and title.message)
  eq(check.problem(graph), nil)
  return graph, title
end

local function render(body)
  return mermaid.render("C4Context\n" .. body, { measure = neovim })
end

local function lines_of(body)
  local diagram, err = render(body)
  return assert(diagram, err and err.message).lines
end

-- The nodes of a graph as { label lines, description lines }.
local function boxes(graph)
  return vim.tbl_map(function(node)
    local rows = vim.tbl_map(function(row)
      return row[1]
    end, node.sections and node.sections[1].rows or {})
    return { node.label, rows }
  end, graph.nodes)
end

-- The only node of a diagram of one macro, as { label lines, description lines }.
local function box(macro)
  local graph = parse(macro)
  eq(#graph.nodes, 1)
  return boxes(graph)[1]
end

-- The edges of a graph as { from, label lines, to }, with "both" after them for an arrow at both ends.
local function edges(graph)
  return vim.tbl_map(function(edge)
    eq(edge.head, "arrow")
    return { edge.from:gsub("^%w+:", ""), edge.label or {}, edge.to:gsub("^%w+:", ""), edge.tail and "both" }
  end, graph.edges)
end

-- The frames of a graph as { title, title of the one it is in, ids of the nodes in it }.
local function frames(graph)
  return vim.tbl_map(function(frame)
    return { frame.title[1], frame.parent and frame.parent.title[1] or false, frame.nodes }
  end, graph.subgraphs)
end

local AB = "System(a, A)\nSystem(b, B)\n"

T["elements"] = MiniTest.new_set()

T["elements"]["have their name, type and description"] = function()
  local cases = {
    { "Person", { "«person»", "N" } },
    { "System", { "N", "[Software System]" } },
    { "SystemDb", { "N", "[Software System]" }, "cylinder" },
    { "SystemQueue", { "«queue»", "N", "[Software System]" } },
  }
  for _, case in ipairs(cases) do
    for _, ext in ipairs({ "", "_Ext" }) do
      local graph = parse(('%s%s(a, "N", "text", "sprite", "tags", "link")'):format(case[1], ext))
      local label = vim.deepcopy(case[2])
      if ext ~= "" and label[1]:find("«", 1, true) then
        label[1] = "«external» " .. label[1]
      elseif ext ~= "" then
        table.insert(label, 1, "«external»")
      end
      eq(boxes(graph), { { label, { "text" } } })
      eq(graph.nodes[1].shape, case[3] or "rect")
    end
  end
end

T["elements"]["have their technology before their description"] = function()
  for _, name in ipairs({ "Container", "Component" }) do
    for suffix, mark in pairs({ [""] = false, Db = false, Queue = "«queue»" }) do
      for _, ext in ipairs({ "", "_Ext" }) do
        local graph = parse(('%s%s%s(a, "N", "Lua", "text")'):format(name, suffix, ext))
        local marks = {}
        table.insert(marks, ext ~= "" and "«external»" or nil)
        table.insert(marks, mark or nil)
        local label = { "N", ("[%s: Lua]"):format(name) }
        if #marks > 0 then
          table.insert(label, 1, table.concat(marks, " "))
        end
        eq(boxes(graph), { { label, { "text" } } })
        eq(graph.nodes[1].shape, suffix == "Db" and "cylinder" or "rect")
      end
    end
  end
end

T["elements"]["have no line for what they lack"] = function()
  eq(box("Container(a, A)"), { { "A", "[Container]" }, {} })
  eq(box('Container(a, A, "", "text")'), { { "A", "[Container]" }, { "text" } })
  eq(box("Container(a, A, , text)"), { { "A", "[Container]" }, { "text" } })
  eq(box("Container(a)"), { { "[Container]" }, {} })
  eq(box('Person(a, "")'), { { "«person»" }, {} })
end

T["elements"]["wrap their texts at 40 cells"] = function()
  local text = ("lorem ipsum "):rep(10)
  eq(#text, 120)
  local label, rows = unpack(box(('Container(a, "%s", "%s", "%s")'):format(text, text, text)))
  local line = "lorem ipsum lorem ipsum lorem ipsum"
  eq(rows, { line, line, line, "lorem ipsum" })
  eq(label, {
    line,
    line,
    line,
    "lorem ipsum",
    "[Container: lorem ipsum lorem ipsum",
    "lorem ipsum lorem ipsum lorem ipsum",
    "lorem ipsum lorem ipsum lorem ipsum",
    "lorem ipsum lorem ipsum]",
  })
  -- Also a word that is too long. The border, a space and 40 cells on either side.
  local lines = lines_of(('System(a, A, "%s")'):format(("x"):rep(120)))
  eq(neovim.width(lines[1]), 44)
  eq(#vim.tbl_filter(function(row)
    return row == "│ " .. ("x"):rep(40) .. " │"
  end, lines), 3)
end

T["elements"]["are changed by a macro with the same alias"] = function()
  local graph = parse('Person(a, "One", "text")\nSystem(b, B)\nSystem_Boundary(s, S) {\nSystemDb(a, "Two")\n}')
  eq(boxes(graph), { { { "Two", "[Software System]" }, { "text" } }, { { "B", "[Software System]" }, {} } })
  eq(graph.nodes[1].shape, "cylinder")
  eq(frames(graph), { { "S [SYSTEM]", false, { "element:a" } } })
end

T["arguments"] = MiniTest.new_set()

T["arguments"]["are quoted, unquoted or named"] = function()
  local expected = { { "A b", "[Container: Lua]" }, { "text" } }
  for _, macro in ipairs({
    'Container(a, "A b", "Lua", "text")',
    "Container(a, A b, Lua, text)",
    "Container( a ,A b,Lua , text )",
    'Container(a, "A b", $descr="text", $techn="Lua")',
    'Container(a, $label="A b", $techn = "Lua", $descr="text", $tags="x", $link="https://x.y", $sprite="z")',
    'Container($alias="a", $label="A b", $techn="Lua", $descr="text")',
    'Container(a, "old", "Lua", "text", $label="A b")',
  }) do
    eq(box(macro), expected)
  end
end

T["arguments"]["may hold brackets, commas and entity codes"] = function()
  eq(box('System(a, "A (b), c", "d #quot;e#quot; $f=g")'), { { "A (b), c", "[Software System]" }, { 'd "e" $f=g' } })
end

T["arguments"]["break lines at <br> and at a written line break"] = function()
  eq(box('System(a, "A<br/>B", "c\\nd <br> e")'), { { "A", "B", "[Software System]" }, { "c", "d", "e" } })
end

T["arguments"]["may be empty, and count as in Mermaid"] = function()
  local text = { { "A", "[Container]" }, { "text" } }
  for _, macro in ipairs({ 'Container(a, A,, "text")', 'Container(a, A, , "text")', 'Container(a, A,,,"text")' }) do
    eq(box(macro), text)
  end
  eq(box('Container(a, A,,,,"text")'), { { "A", "[Container]" }, {} })
  eq(#parse('Person(, "A")').nodes, 1)
  eq(#parse(AB .. "Rel(a, b, )").edges, 1)
  eq(#parse(AB .. "Rel(a, b,)").edges, 0)
end

T["arguments"]["may have backticks without quotes"] = function()
  local graph, title = parse('title `T`\nSystem(a, `A`, `b *c*`, $tags="`x`")')
  eq({ boxes(graph), title }, { { { { "`A`", "[Software System]" }, { "`b *c*`" } } }, "`T`" })
end

T["arguments"]["may follow a no-break space"] = function()
  eq(box('System(a,\194\160"A, b"\194\160, "c")\194\160'), { { "A, b", "[Software System]" }, { "c" } })
end

T["arguments"]["keep a no-break space"] = function()
  local text = ("x"):rep(30) .. " " .. ("y"):rep(8) .. "\194\160zz"
  eq(box(('System(a, A, "%s")'):format(text))[2], { ("x"):rep(30), ("y"):rep(8) .. "\194\160zz" })
end

T["boundaries"] = MiniTest.new_set()

T["boundaries"]["are frames with their name and type"] = function()
  local cases = {
    { 'Boundary(b, "B")', "B [system]" },
    { 'Boundary(b, "B", "group")', "B [group]" },
    { 'Boundary(b, "B", "")', "B" },
    { 'Boundary(b, "")', "[system]" },
    { 'Enterprise_Boundary(b, "B", "tag")', "B [ENTERPRISE]" },
    { 'System_Boundary(b, "B")', "B [SYSTEM]" },
    { 'Container_Boundary(b, "B")', "B [CONTAINER]" },
    { 'Container_Boundary(b, "B", $type="pod")', "B [pod]" },
    { 'Deployment_Node(b, "B<br/>C", "Linux,<br/> x64", "text")', "B C [Linux, x64]" },
    { 'Node(b, "B")', "B [node]" },
    { 'Node_L(b, "B", "Linux")', "B [Linux]" },
    { 'Node_R(b, "B", "Linux")', "B [Linux]" },
  }
  for _, case in ipairs(cases) do
    eq(frames(parse(case[1] .. " {\nSystem(a, A)\n}")), { { case[2], false, { "element:a" } } })
  end
  -- Text of a script without spaces is not broken, so it gets none.
  local name = ("漢"):rep(30)
  eq(
    frames(parse(('Boundary(b, "%s", "%s") {\nSystem(a, A)\n}'):format(name, name)))[1][1],
    name .. " [" .. name .. "]"
  )
end

T["boundaries"]["are nested"] = function()
  local graph = parse([[
Enterprise_Boundary(b0, "B0") {
  Person(a, A)
  System_Boundary(b1, "B1"){
    System(b, B)
    Boundary(b2, "B2")
    {
      System(c, C)
    }
  }
  System(d, D)
}
System(e, E)]])
  eq(frames(graph), {
    { "B0 [ENTERPRISE]", false, { "element:a", "element:d" } },
    { "B1 [SYSTEM]", "B0 [ENTERPRISE]", { "element:b" } },
    { "B2 [system]", "B1 [SYSTEM]", { "element:c" } },
  })
end

T["boundaries"]["that hold nothing are boxes"] = function()
  local graph = parse([[
Node(a, "A", "Linux", "text") {
}
Node(b, "B") {
  Node(c, "C") {}
  UpdateLayoutConfig("1")
}
Rel(a, c, "x")]])
  eq(boxes(graph), { { { "A", "[Linux]" }, { "text" } }, { { "C", "[node]" }, {} } })
  eq(frames(graph), { { "B [node]", false, { "boundary:c" } } })
  eq(edges(graph), { { "a", { "x" }, "c" } })
end

T["boundaries"]["are changed by a macro with the same alias"] = function()
  local graph = parse("Boundary(b, B, x) {\nSystem(a, A)\n}\nBoundary(b, C) {\nBoundary(b, D) {\nSystem(c, C)\n}\n}")
  eq(frames(graph), { { "D [system]", false, { "element:a", "element:c" } } })
end

T["boundaries"]["may share an alias with an element, which relations mean"] = function()
  local graph = parse("Boundary(a, B) {\nSystem(b, B)\n}\nSystem(a, A)\nRel(a, b, x)")
  eq(graph.edges[1].from, "element:a")
end

T["relations"] = MiniTest.new_set()

T["relations"]["have a label and a technology"] = function()
  eq(edges(parse(AB .. 'Rel(a, b, "Uses", "HTTPS", "text", "s", "t", "l")')), { { "a", { "Uses", "[HTTPS]" }, "b" } })
  eq(edges(parse(AB .. 'Rel(a, b, "One<br/>two", $techn="x, y")')), { { "a", { "One", "two", "[x, y]" }, "b" } })
  eq(edges(parse(AB .. 'Rel(a, b, "")')), { { "a", {}, "b" } })
  eq(edges(parse(AB .. ('Rel(a, b, "%s")'):format(("word "):rep(10)))), {
    { "a", { "word word word word word word word word", "word word" }, "b" },
  })
end

T["relations"]["with a direction are plain ones"] = function()
  for _, name in ipairs({ "U", "Up", "D", "Down", "L", "Left", "R", "Right" }) do
    eq(edges(parse(AB .. "Rel_" .. name .. "(a, b, x)")), { { "a", { "x" }, "b" } })
  end
end

T["relations"]["run back or both ways"] = function()
  eq(edges(parse(AB .. "Rel_Back(a, b, x, y)")), { { "b", { "x", "[y]" }, "a" } })
  eq(edges(parse(AB .. "BiRel(a, b, x)")), { { "a", { "x" }, "b", "both" } })
end

T["relations"]["are numbered in a dynamic diagram, in their order"] = function()
  local body = AB .. 'RelIndex(7, a, b, "x", "y")\nRel(b, a, "")\nRelIndex(1, a, b, "x", "y")\nBiRel(a, a, "z")'
  eq(edges(parse(body, "C4Dynamic")), {
    { "a", { "1: x", "[y]" }, "b" },
    { "b", { "2:" }, "a" },
    { "a", { "3: x", "[y]" }, "b" },
    { "a", { "4: z" }, "a", "both" },
  })
  eq(edges(parse(AB .. 'RelIndex(7, a, b, "x")')), { { "a", { "x" }, "b" } })
end

T["relations"]["may come first, be in a boundary or join one"] = function()
  local graph = parse("Rel(b, c, x)\nBoundary(b, B) {\nSystem(a, A)\nRel(c, a, y)\n}\nSystem(c, C)")
  eq(edges(graph), { { "b", { "x" }, "c" }, { "c", { "y" }, "a" } })
end

T["relations"]["without an argument for the label are left out"] = function()
  eq(edges(parse(AB .. "Rel(a, b)\nRelIndex(1, a, b)")), {})
end

T["styling"] = MiniTest.new_set()

T["styling"]["is read and ignored"] = function()
  local plain = lines_of(AB .. "Rel(a, b, x)")
  local styled = [[
UpdateLayoutConfig($c4ShapeInRow="3", $c4BoundaryInRow="1")
UpdateLayoutConfig("3")
System(a, A, $sprite="users", $tags="v1.0", $link="https://example.com/?a=1,2"):::big
System(b, B)
Rel(a, b, x, $tags="async")
UpdateElementStyle(a, $fontColor="red", $bgColor="grey", $shape=RoundedBoxShape())
UpdateRelStyle(a, b, "red", "blue", "-40", "60")
UpdateRelStyle(a, b, $textColor="blue", $offsetX="5")
AddElementTag("v1.0", $borderColor="#d73027")
AddRelTag("async", $textColor="red")
classDef big fill:#f9f,stroke:#333;
class a big
style a fill:#f9f
linkStyle 0 stroke:red
click a href "https://example.com" _blank
link a "https://example.com"
accDescription A description of the diagram]]
  eq(lines_of(styled), plain)
end

T["styling"]["may have the end of a boundary after it"] = function()
  for _, macro in ipairs({ 'UpdateElementStyle(a, "red)", $shape=RoundedBoxShape())', "UpdateLayoutConfig(3)" }) do
    eq(#parse("Boundary(b, B) {\nSystem(a, A)\n" .. macro .. " }\nSystem(c, C)").nodes, 2)
  end
  eq(#parse("System(a, A)\nUpdateElementStyle(a").nodes, 1)
end

T["title"] = MiniTest.new_set()

T["title"]["is above the diagram"] = function()
  local graph, title = parse("title One\nSystem(a, A)\n  title  Two, (three) <br/> four")
  eq({ #graph.nodes, title }, { 1, "Two, (three) four" })
  eq(lines_of("title Top\nSystem(a, A)")[1]:match("^%s*(.*)$"), "Top")
end

T["title"]["counts more than the one of the front matter"] = function()
  local function first(body)
    local source = "---\ntitle: Front\n---\nC4Context\n" .. body .. "System(a, A)"
    return vim.trim(assert(mermaid.render(source, { measure = neovim })).lines[1])
  end
  eq(first(""), "Front")
  eq(first("title Inner\n"), "Inner")
  eq(first("title\n"), "┌───────────────────┐")
end

T["title"]["may follow a no-break space, as other words may"] = function()
  local graph, title = parse("title\194\160A B\ndirection\194\160LR\nclassDef\194\160x\nSystem(a, A)")
  eq({ graph.direction, title }, { "LR", "A B" })
end

T["direction"] = MiniTest.new_set()

T["direction"]["is the one of the diagram"] = function()
  for _, direction in ipairs({ "TB", "BT", "LR", "RL" }) do
    eq(parse("direction " .. direction .. "\n" .. AB .. "Rel(a, b, x)").direction, direction)
  end
  eq(parse(AB).direction, "TB")
  eq(parse("direction LR\nBoundary(b, B) {\ndirection LR\nSystem(a, A)\n}").direction, "LR")
end

T["keyword"] = MiniTest.new_set()

T["keyword"]["is one of five, and each draws every macro"] = function()
  local body = 'Person(p, P)\nNode(n, N) {\nComponent(c, "C", "Lua")\n}\nRel(p, n, "x")'
  for _, keyword in ipairs({ "C4Context", "C4Container", "C4Component", "C4Dynamic", "C4Deployment" }) do
    eq(#parse(body, keyword).nodes, 2)
    eq(mermaid.render(keyword .. "\n" .. body) ~= nil, true)
  end
  -- `c4-beta` has a syntax of its own (tests/test_c4_beta.lua), and no other name.
  eq(mermaid.render('c4-beta\nperson p "P"') ~= nil, true)
  for _, keyword in ipairs({ "c4", "c4-beta-beta", "C4-beta" }) do
    local _, err = mermaid.render(keyword .. "\n" .. body)
    eq(err, { kind = "unsupported", message = ('"%s" is not supported'):format(keyword) })
  end
end

T["errors"] = MiniTest.new_set()

-- { source after the keyword's line, message, kind }
local ERRORS = {
  { "", "the diagram has no elements" },
  { "title A", "the diagram has no elements" },
  { "Person a", 'line 2: cannot parse "Person a"' },
  { "Person (a, b)", 'line 2: cannot parse "Person (a, b)"' },
  { "person(a, b)", 'line 2: cannot parse "person(a, b)"' },
  { "Person()", 'line 2: cannot parse "Person()"' },
  { "Lay_D(a, b)", 'line 2: cannot parse "Lay_D(a, b)"' },
  { "a --> b", 'line 2: cannot parse "a --> b"' },
  { "Person(a, b) System(c, d)", 'line 2: cannot parse "System(c, d)"' },
  { "Person(a, b);", 'line 2: cannot parse ";"' },
  { "Person(a, b", "line 2: a macro has no `)`" },
  { 'Person(a, "b"', "line 2: a macro has no `)`" },
  { "Person(a,\nb)", "line 2: a macro has no `)`" },
  { 'Person(a, "b" c)', 'line 2: cannot parse "c)"' },
  { "Person(a, $label=b)", 'line 2: cannot parse "$label=b)"' },
  { 'Person(a, "b)', "line 2: a quoted text is not closed" },
  { 'Person(a, "b)\nPerson(c, "d")', "line 2: a quoted text is not closed" },
  { 'Person(a, "b\nc")', "line 2: quoted texts of several lines are not supported yet", "unsupported" },
  { 'Person(a, "`b`")', "line 2: markdown strings are not supported yet", "unsupported" },
  { 'title "`b`"\nPerson(a, b)', "line 2: markdown strings are not supported yet", "unsupported" },
  { 'Person(a, b)\nRel(a, a, $label="`b`")', "line 3: markdown strings are not supported yet", "unsupported" },
  { "Boundary(a, b)", "line 2: a boundary has no `{`" },
  { "Boundary(a, b)\nPerson(c, d)", 'line 3: cannot parse "Person(c, d)"' },
  { "\nBoundary(a, b) {\nPerson(c, d)", "line 3: a boundary is not closed" },
  { "Person(a, b)\n}", "line 3: `}` without a boundary" },
  { "{\nPerson(a, b)\n}", 'line 2: cannot parse "{"' },
  { "direction XX", 'line 2: cannot parse "direction XX"' },
  {
    "Boundary(a, b) {\ndirection LR\nPerson(c, d)\n}",
    "line 3: a direction of its own in a boundary is not supported yet",
    "unsupported",
  },
  { "Person(a, b)\nRel(a, c, x)", 'line 3: no element or boundary is named "c"' },
  { "Person(a, b)\nRel_Back(c, d, x)", 'line 3: no element or boundary is named "c"' },
  {
    "Boundary(a, b) {\nPerson(c, d)\n}\nRel(a, a, x)",
    "line 5: relations of a boundary with itself are not supported yet",
    "unsupported",
  },
  {
    "Boundary(a, b) {\nPerson(c, d)\n}\nRel(c, a, x)",
    "line 5: relations between a boundary and what is in it are not supported yet",
    "unsupported",
  },
}

for _, case in ipairs(ERRORS) do
  T["errors"][("are of the kind %s: %s"):format(case[3] or "syntax", vim.inspect(case[1]))] = function()
    eq({ render(case[1]) }, { nil, { kind = case[3] or "syntax", message = case[2] } })
  end
end

T["errors"]["are given for text after the keyword"] = function()
  local _, err = mermaid.render("C4Context title A\nPerson(a, b)")
  eq(err, { kind = "syntax", message = 'line 1: cannot parse "title A"' })
end

T["errors"]["are quick for many nested boundaries"] = function()
  local source = "C4Context\n" .. ("Boundary(a, b) {\n"):rep(20000)
  local _, err = mermaid.render(source)
  eq(err, { kind = "too_large", message = "too large to draw (more than 50 subgraphs)" })
end

return T
