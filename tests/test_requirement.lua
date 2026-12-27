-- The requirement diagrams: the parser (lua/mermaid_text/requirement.lua) and what render() draws of it. The
-- examples of Mermaid's documentation are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local check = require("tests.check")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read
local requirement = require("mermaid_text.requirement")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- The graph of a diagram, `body` being its lines after the keyword.
local function parse(body)
  local source = assert(read("requirementDiagram\n" .. body, neovim))
  local graph, err = requirement.parse(source.lines, neovim)
  assert(graph, err and err.message)
  eq(check.problem(graph), nil)
  return graph
end

local function render(body)
  return mermaid.render("requirementDiagram\n" .. body, { measure = neovim })
end

local function lines_of(body)
  local diagram, err = render(body)
  return assert(diagram, err and err.message).lines
end

-- The nodes of a graph as { label lines, row texts }.
local function boxes(graph)
  return vim.tbl_map(function(node)
    local rows = vim.tbl_map(function(row)
      return table.concat(row, "|")
    end, node.sections[1].rows)
    return { node.label, rows }
  end, graph.nodes)
end

-- The edges of a graph as "from label to".
local function edges(graph)
  return vim.tbl_map(function(edge)
    return ("%s %s %s"):format(edge.from, edge.label[1], edge.to)
  end, graph.edges)
end

local AB = "requirement a {\n}\nelement b {\n}\n"

T["box"] = MiniTest.new_set()

T["box"]["has the type, the name and the fields in their order"] = function()
  local body = 'requirement r {\nverifymethod: Test\nrisk: HIGH\ntext: "a, b"\nid: 1.2\n}\n'
    .. "element e {\ndocRef: a/b.md\ntype: word doc\n}"
  eq(boxes(parse(body)), {
    { { "«requirement»", "r" }, { "ID: 1.2", "Text: a, b", "Risk: High", "Verification: Test" } },
    { { "«element»", "e" }, { "Type: word doc", "Doc Ref: a/b.md" } },
  })
end

for _, kind in ipairs({
  "requirement",
  "functionalRequirement",
  "interfaceRequirement",
  "performanceRequirement",
  "physicalRequirement",
  "designConstraint",
  "element",
}) do
  T["box"]["of the type " .. kind] = function()
    eq(boxes(parse(kind .. " x {\n}")), { { { "«" .. kind .. "»", "x" }, {} } })
    -- In any case.
    eq(boxes(parse(kind:upper() .. " x {\n}")), { { { "«" .. kind .. "»", "x" }, {} } })
  end
end

T["box"]["takes each risk and each way to verify"] = function()
  for _, value in ipairs({ "Low", "Medium", "High" }) do
    eq(boxes(parse("requirement x {\nrisk: " .. value:lower() .. "\n}"))[1][2], { "Risk: " .. value })
  end
  for _, value in ipairs({ "Analysis", "Demonstration", "Inspection", "Test" }) do
    local body = "requirement x {\nverifyMethod: " .. value:lower() .. "\n}"
    eq(boxes(parse(body))[1][2], { "Verification: " .. value })
  end
end

T["box"]["takes quoted names and texts with any character"] = function()
  local body = 'requirement "a: b, {c} <d> - e = f; #quot;g#quot;" {\nid: "R-1"\n'
    .. 'text: "x -> y, }: <br> second #amp; last"\n}\nelement "it\'s <- b" {\ntype: " "\n}\n'
    .. '"it\'s <- b" - satisfies -> "a: b, {c} <d> - e = f; #quot;g#quot;"'
  local graph = parse(body)
  eq(boxes(graph), {
    { { "«requirement»", 'a: b, {c} <d> - e = f; "g"' }, { "ID: R-1", "Text: x -> y, }:", "second & last" } },
    { { "«element»", "it's <- b" }, { "Type: " } },
  })
  eq(#graph.edges, 1)
end

T["box"]["takes unquoted names and texts of several words, also of keywords"] = function()
  local body = "requirement  my test req  {\ntext: high load; then a/b (c).\n}\nélément - traces -> my test req\n"
    .. "element élément {\n}"
  local graph = parse(body)
  eq(boxes(graph)[1], { { "«requirement»", "my test req" }, { "Text: high load; then a/b (c)." } })
  eq(edges(graph), { "element:élément traces requirement:my test req" })
end

T["box"]["is read the same with no-break spaces"] = function()
  local body = 'requirement "a" {\nrisk: high\ntext: "x"\n}\nelement b {\n}\ndirection LR\nb - traces -> a'
  eq(lines_of((body:gsub(" ", "\194\160"))), lines_of(body))
end

T["box"]["keeps the no-break spaces of its texts"] = function()
  local graph = parse('requirement a\194\160b {\ntext: "x\194\160y"\n}\nelement c {\n}\nc - traces -> a b')
  eq(boxes(graph)[1], { { "«requirement»", "a\194\160b" }, { "Text: x\194\160y" } })
  -- Its name is the same with a plain space.
  eq(edges(graph), { "element:c traces requirement:a b" })
end

T["box"]["is as wide as its text"] = function()
  eq(render("requirement a {\ntext: " .. ("word "):rep(40) .. "\n}").width, 4 + #"Text: " + 5 * 40 - 1)
end

T["box"]["keeps the first definition of a name and the first value of a field"] = function()
  local body = "requirement a {\nid: 1\nid: 2\n}\nfunctionalRequirement a {\nid: 3\n}"
  eq(boxes(parse(body)), { { { "«requirement»", "a" }, { "ID: 1" } } })
end

T["relation"] = MiniTest.new_set()

for _, kind in ipairs({ "contains", "copies", "derives", "satisfies", "verifies", "refines", "traces" }) do
  T["relation"][kind .. " is the same in both notations"] = function()
    local forward = lines_of(AB .. "a - " .. kind .. " -> b")
    eq(lines_of(AB .. "b <- " .. kind .. " - a"), forward)
    eq(lines_of(AB .. '"b"<-' .. kind:upper() .. '-"a"'), forward)
    eq(table.concat(forward, "\n"):find(kind, 1, true) ~= nil, true)
    eq(edges(parse(AB .. "a - " .. kind .. " -> b")), { "requirement:a " .. kind .. " element:b" })
  end

  T["relation"][kind .. " has the line it has in Mermaid, in every direction"] = function()
    for _, direction in ipairs({ "TB", "BT", "LR", "RL" }) do
      local lines = lines_of("direction " .. direction .. "\n" .. AB .. "a - " .. kind .. " -> b")
      local dashed =
        table.concat(lines, "\n"):find((direction == "TB" or direction == "BT") and "┆" or "┄", 1, true)
      eq({ direction, dashed ~= nil }, { direction, kind ~= "contains" })
    end
  end
end

T["relation"]["may come before what it joins, and several may join two boxes"] = function()
  eq(edges(parse("a - copies -> b\na - traces -> b\nb - traces -> a\na - refines -> a\n" .. AB)), {
    "requirement:a copies element:b",
    "requirement:a traces element:b",
    "element:b traces requirement:a",
    "requirement:a refines requirement:a",
  })
end

T["relation"]["is not drawn when an end is not defined"] = function()
  eq(edges(parse(AB .. "a - traces -> c\nc - traces -> b\na - copies -> b")), { "requirement:a copies element:b" })
end

T["relation"]["reaches the requirement of a name an element has too"] = function()
  local graph = parse("element a {\n}\nrequirement a {\n}\nelement b {\n}\nb - traces -> a")
  eq(#graph.nodes, 3)
  eq(edges(graph), { "element:b traces requirement:a" })
end

T["relation"]["may follow another on its line"] = function()
  eq(edges(parse(AB .. '"a" - traces -> "b" "b" - copies -> a')), {
    "requirement:a traces element:b",
    "element:b copies requirement:a",
  })
end

-- `a` contains `b` and has another relation to `c`: a solid and a dashed line from one box, by direction.
local MIXED = {
  TB = {
    "┌───────────────┐",
    "│ «requirement» │",
    "│       a       │",
    "└───────┬─┬─────┘",
    "        │ └┄┄┄┄┄┄┄┄┄┄┄┄┄┐",
    "        │               ┆",
    "     contains         traces",
    "        │               ┆",
    "        ▼               ▼",
    "  ┌───────────┐   ┌───────────┐",
    "  │ «element» │   │ «element» │",
    "  │     b     │   │     c     │",
    "  └───────────┘   └───────────┘",
  },
  BT = {
    "  ┌───────────┐   ┌───────────┐",
    "  │ «element» │   │ «element» │",
    "  │     b     │   │     c     │",
    "  └───────────┘   └───────────┘",
    "        ▲               ▲",
    "        │               ┆",
    "     contains         traces",
    "        │               ┆",
    "        │ ┌┄┄┄┄┄┄┄┄┄┄┄┄┄┘",
    "┌───────┴─┴─────┐",
    "│ «requirement» │",
    "│       a       │",
    "└───────────────┘",
  },
  LR = {
    "┌───────────────┐                ┌───────────┐",
    "│ «requirement» ├─── contains ──►│ «element» │",
    "│       a       ├┄┐              │     b     │",
    "└───────────────┘ ┆              └───────────┘",
    "                  ┆",
    "                  ┆              ┌───────────┐",
    "                  └┄┄ traces ┄┄┄►│ «element» │",
    "                                 │     c     │",
    "                                 └───────────┘",
  },
  RL = {
    "┌───────────┐                ┌───────────────┐",
    "│ «element» │◄── contains ───┤ «requirement» │",
    "│     b     │              ┌┄┤       a       │",
    "└───────────┘              ┆ └───────────────┘",
    "                           ┆",
    "┌───────────┐              ┆",
    "│ «element» │◄┄┄┄ traces ┄┄┘",
    "│     c     │",
    "└───────────┘",
  },
}

for direction, expected in pairs(MIXED) do
  T["relation"]["is solid for contains and dashed for another type, " .. direction] = function()
    local body = "direction " .. direction .. "\n" .. AB .. "element c {\n}\na - contains -> b\na - traces -> c"
    eq(lines_of(body), expected)
  end
end

T["direction"] = MiniTest.new_set()

T["direction"]["is top to bottom, or the last one written"] = function()
  eq(parse(AB).direction, "TB")
  for _, name in ipairs({ "TB", "BT", "LR", "RL" }) do
    eq(parse("direction " .. name .. "\n" .. AB).direction, name)
    eq(parse("direction LR\n" .. AB .. "Direction  " .. name:lower()).direction, name)
  end
end

T["direction"]["is also a name"] = function()
  eq(edges(parse(AB .. 'element direction LR {\n}\n"direction LR" - traces -> a')), {
    "element:direction LR traces requirement:a",
  })
end

T["ignored"] = MiniTest.new_set()

for _, line in ipairs({
  "style a fill:#ffa,stroke:#000, color: green",
  "style a,b fill:#f9f",
  "classDef important fill:#f96,stroke:#333,stroke-width:4px",
  "classDef default fill:#f9f,stroke:#333,stroke-width:4px;",
  "class a,b important",
  "a:::important",
  'a:::my-class, other , "third one"',
  'click a "https://example.com/a-b" "A tip" _blank',
  'click a href "https://example.com"',
  'click "my-req" "https://example.com/a - b"',
  "click my-req-1 call open()",
  "click a call f(1 - 2)",
  "style x-traces-y fill:#fff",
  "click a call open(x)",
  "link a: Docs @ https://example.com",
  "links a: {}",
  "linkStyle 0 stroke:#ff3",
  "# a comment",
  "% another",
  "%% a third",
}) do
  T["ignored"][line] = function()
    local expected = lines_of(AB .. "a - traces -> b")
    eq(lines_of(AB .. line .. "\na - traces -> b"), expected)
    eq(lines_of(AB .. "a - traces -> b\n" .. line), expected)
  end
end

T["ignored"]["are the classes of a definition"] = function()
  local expected = lines_of(AB)
  eq(lines_of("requirement a:::important {\n}\nelement b ::: my-class, other {\n}"), expected)
  eq(lines_of('requirement "a":::important {\n}\nelement b:::"x" { # comment\n} # comment'), expected)
end

T["ignored"]["is no word that starts a name in a relation"] = function()
  for _, name in ipairs({ "click me", "link budget", "class diagram", "style guide" }) do
    local boxes_of = "element " .. name .. " {\n}\n" .. AB
    local expected = { "element:" .. name .. " traces requirement:a" }
    for _, line in ipairs({ " - traces -> a", "-traces->a", " <- traces - a" }) do
      local graph = parse(boxes_of .. name .. line)
      eq(#graph.edges, 1)
      if not line:find("<") then
        eq(edges(graph), expected)
      end
    end
    -- A mistake in such a relation is an error too.
    eq({ render(boxes_of .. name .. " - tracs -> a") }, {
      nil,
      { kind = "syntax", message = 'line 8: cannot parse "tracs -> a"' },
    })
  end
end

T["error"] = MiniTest.new_set()

-- { name, the lines after the keyword, kind, message }
for _, case in ipairs({
  { "nothing", "", "syntax", "the diagram has no requirements or elements" },
  { "a relation alone", "a - traces -> b", "syntax", "the diagram has no requirements or elements" },
  { "a markdown name", 'element "`**a**`" {\n}', "unsupported", "line 2: markdown strings are not supported yet" },
  {
    "a markdown text",
    'requirement a {\ntext: "`*a*`"\n}',
    "unsupported",
    "line 3: markdown strings are not supported yet",
  },
  {
    "a text of several lines",
    'requirement a {\ntext: "one\ntwo"\n}',
    "unsupported",
    "line 3: quoted texts of several lines are not supported yet",
  },
  { "a blank name", 'requirement " " {\n}', "unsupported", "line 2: a name is blank" },
  { "an open quote", 'requirement a {\ntext: "one\n}', "syntax", "line 3: a quoted text is not closed" },
  { "an empty text", 'requirement a {\ntext: ""\n}', "syntax", 'line 3: cannot parse """"' },
  { "a field without a value", "requirement a {\nid:\n}", "syntax", 'line 3: cannot parse "id:"' },
  { "an unknown field", "requirement a {\nowner: me\n}", "syntax", 'line 3: cannot parse "owner: me"' },
  { "a field of an element", "requirement a {\ntype: x\n}", "syntax", 'line 3: cannot parse "type: x"' },
  { "a field of a requirement", "element a {\nid: x\n}", "syntax", 'line 3: cannot parse "id: x"' },
  { "an unknown risk", "requirement a {\nrisk: huge\n}", "syntax", 'line 3: cannot parse "risk: huge"' },
  { "text after a risk", "requirement a {\nrisk: high x\n}", "syntax", 'line 3: cannot parse "x"' },
  { "a dash in an unquoted text", "requirement a {\ntext: a-b\n}", "syntax", 'line 3: cannot parse "-b"' },
  { "a box without a name", "requirement {\n}", "syntax", 'line 2: cannot parse "{"' },
  { "a box without a brace", "requirement a\n}", "syntax", 'line 2: cannot parse "requirement a"' },
  { "a box on one line", "element a {}", "syntax", 'line 2: cannot parse "}"' },
  { "a brace alone", AB .. "}", "syntax", 'line 6: cannot parse "}"' },
  { "a requirement that is not closed", "requirement a {\nid: 1", "syntax", "line 2: a requirement is not closed" },
  { "an element that is not closed", "\nelement a {", "syntax", "line 3: an element is not closed" },
  { "an unknown relation", AB .. "a - likes -> b", "syntax", 'line 6: cannot parse "likes -> b"' },
  { "a relation without a head", AB .. "a - traces - b", "syntax", 'line 6: cannot parse "- b"' },
  { "a relation with two heads", AB .. "a <- traces -> b", "syntax", 'line 6: cannot parse "> b"' },
  { "a relation without an end", AB .. "a - traces ->", "syntax", 'line 6: cannot parse "a - traces ->"' },
  { "a word alone", AB .. "hello", "syntax", 'line 6: cannot parse "hello"' },
  { "a class without a name", AB .. "a:::", "syntax", 'line 6: cannot parse "a:::"' },
  { "an unknown direction", "direction TD\n" .. AB, "syntax", 'line 2: cannot parse "direction TD"' },
  { "text after a direction", "direction LR;\n" .. AB, "syntax", 'line 2: cannot parse ";"' },
}) do
  T["error"]["for " .. case[1]] = function()
    eq({ render(case[2]) }, { nil, { kind = case[3], message = case[4] } })
  end
end

T["error"]["for text after the keyword"] = function()
  local err = { kind = "syntax", message = 'line 1: cannot parse "LR"' }
  eq({ mermaid.render("requirementDiagram LR\n" .. AB) }, { nil, err })
end

return T
