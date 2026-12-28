-- The C4 diagrams in the syntax of `c4-beta`: the parser (lua/mermaid_text/c4_beta.lua) and what render() draws of it.
-- Those marked "Mermaid" are the test diagrams of its repository (packages/conformance/src/c4beta/cases and
-- e2e/diagrams/c4beta, MIT) that show syntax. More of them are in tests/diagram_samples.lua, with their drawings.

local MiniTest = require("mini.test")

local c4_beta = require("mermaid_text.c4_beta")
local check = require("tests.check")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- The graph of a diagram, `body` being its lines after the one of the keyword and `kind`, and its title.
local function parse(body, kind)
  local source = assert(read("c4-beta " .. (kind or "") .. "\n" .. body, neovim))
  local graph, title = c4_beta.parse(source.lines, neovim)
  assert(graph, type(title) == "table" and title.message)
  eq(check.problem(graph), nil)
  return graph, title
end

local function render(body)
  return mermaid.render("c4-beta\n" .. body, { measure = neovim })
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

-- The only node of a diagram of one statement, as { label lines, description lines }.
local function box(statement)
  local graph = parse(statement)
  eq(#graph.nodes, 1)
  return boxes(graph)[1]
end

-- The edges of a graph as { from, label lines, to, tail and head }.
local function edges(graph)
  return vim.tbl_map(function(edge)
    return { edge.from, edge.label or {}, edge.to, (edge.tail and "<" or "") .. "-" .. (edge.head and ">" or "") }
  end, graph.edges)
end

-- The frames of a graph as { title, title of the one it is in, ids of the nodes in it }.
local function frames(graph)
  return vim.tbl_map(function(frame)
    return { frame.title[1], frame.parent and frame.parent.title[1] or false, frame.nodes }
  end, graph.subgraphs)
end

local AB = 'softwareSystem a "Alpha"\nsoftwareSystem b "Beta"\n'

T["header"] = MiniTest.new_set()

T["header"]["has a kind of diagram, and each draws every kind of element"] = function()
  local body = 'person p "P"\ndeploymentNode n "N" {\ncomponent c "C" "" "Lua"\n}\np --> n : "x"'
  local plain = lines_of(body)
  for _, kind in ipairs({ "context", "container", "component", "dynamic", "deployment" }) do
    eq(assert(mermaid.render("c4-beta " .. kind .. "\n" .. body, { measure = neovim })).lines, plain)
  end
end

T["header"]["may have comments, directives and blank lines around it"] = function()
  -- Mermaid, b12.
  local graph = parse([[

%% own line
person p "Payer" %% trailing comment
softwareSystem g "Gateway"

p --> g : "Pays with" %% trailing]])
  eq(edges(graph), { { "p", { "Pays with" }, "g", "->" } })
  for _, header in ipairs({
    "%% leading comment\n\nc4-beta dynamic",
    '%%{init: {"theme": "dark"}}%%\nc4-beta dynamic',
    '%%{init: {"theme": "dark"}}%% c4-beta dynamic %% it\'s',
    "---\ntitle: Front\n---\n  c4-beta%%{init: {\n}}%% dynamic",
  }) do
    local lines = assert(read(header .. "\n" .. AB .. '2: a --> b : "x"', neovim)).lines
    eq(edges(assert(c4_beta.parse(lines, neovim))), { { "a", { "2: x" }, "b", "->" } })
  end
  eq(assert(mermaid.render('c4-beta%% comment\nperson p "P"')).lines[2]:match("«person»"), "«person»")
end

T["elements"] = MiniTest.new_set()

T["elements"]["have their name, type, technology and description"] = function()
  local cases = {
    { "person", { "«person»", "N" }, { "«person»", "N" } },
    { "softwareSystem", { "N", "[Software System]" }, { "N", "[Software System]" } },
    { "container", { "N", "[Container]" }, { "N", "[Container: Lua]" } },
    { "component", { "N", "[Component]" }, { "N", "[Component: Lua]" } },
    { "group", { "N", "[Group]" }, { "N", "[Group: Lua]" } },
    { "deploymentNode", { "N", "[Deployment Node]" }, { "N", "[Deployment Node: Lua]" } },
    { "infrastructureNode", { "N", "[Infrastructure Node]" }, { "N", "[Infrastructure Node: Lua]" } },
  }
  for _, case in ipairs(cases) do
    eq(box(case[1] .. ' a "N"'), { case[2], {} })
    eq(box(case[1] .. ' a "N" "text" {}'), { case[2], { "text" } })
    -- Without the technology of a person and a software system.
    eq(box(case[1] .. ' a "N" "text" "Lua"'), { case[3], { "text" } })
    eq(box(case[1] .. ' a "N" "" "Lua"'), { case[3], {} })
    eq(parse(case[1] .. ' a "N"').nodes[1].shape, "rect")
  end
end

T["elements"]["have no line for a blank name"] = function()
  eq(box('person a ""'), { { "«person»" }, {} })
  eq(box('container a " " " " " "'), { { "[Container]" }, {} })
end

T["elements"]["have instances when they are deployment nodes"] = function()
  eq(box('deploymentNode a "N" instances "3"')[1], { "N", "[Deployment Node] x3" })
  eq(box('deploymentNode a "N" "text" "Linux" instances "2..4" :::x'), {
    { "N", "[Deployment Node: Linux] x2..4" },
    { "text" },
  })
  eq(box('deploymentNode a "N" instances ""')[1], { "N", "[Deployment Node]" })
  -- Mermaid, b21.
  eq(box('container c "Web" "" "JS" instances "3"')[1], { "Web", "[Container: JS]" })
  eq(box('person c "Web" instances "`3`"')[1], { "«person»", "Web" })
end

T["elements"]["are marked when they are external"] = function()
  eq(box('person a "N" :::external')[1], { "«external» «person»", "N" })
  eq(box('container a "N":::legacy:::external')[1], { "«external»", "N", "[Container]" })
  eq(box('container a "N" :::External :::external-api')[1], { "N", "[Container]" })
  -- Mermaid, b09.
  local graph = parse('softwareSystem bank "Bank" :::external :::legacy {\ncontainer core "Core" :::legacy\n}')
  eq(frames(graph), { { "«external» Bank [Software System]", false, { "core" } } })
end

T["elements"]["wrap their texts at 40 cells"] = function()
  local text = ("lorem ipsum "):rep(4)
  local line = "lorem ipsum lorem ipsum lorem ipsum"
  eq(box(('container a "%s" "%s"'):format(text, text)), {
    { line, "lorem ipsum", "[Container]" },
    { line, "lorem ipsum" },
  })
end

T["ids"] = MiniTest.new_set()

T["ids"]["may be keywords, start with a digit and have hyphens"] = function()
  -- Mermaid, b03 and b17.
  local graph = parse([[
softwareSystem softwareSystem "System"
person container "A person whose id is a keyword"
container 3ds "3-D Secure"
container 12 "Twelve"
component c4-beta "Beta"
component my-id_1 "Mine"
container title-x "Title"
container --> softwareSystem : "Uses"
person --> 3ds
12 --> my-id_1
c4-beta-->instances
person person "P"
group instances "I"
title-x --> 12]])
  eq(edges(graph), {
    { "container", { "Uses" }, "softwareSystem", "->" },
    { "person", {}, "3ds", "->" },
    { "12", {}, "my-id_1", "->" },
    { "c4-beta", {}, "instances", "->" },
    { "title-x", {}, "12", "->" },
  })
end

T["ids"]["may be any word but the reserved ones"] = function()
  for _, id in ipairs({ "context", "dynamic", "on", "off", "TB", "Title", "acctitle", "click", "classDef", "end" }) do
    eq(#parse(('person %s "P"\n%s --> %s'):format(id, id, id)).edges, 1)
  end
  for _, id in ipairs({ "title", "accTitle", "accDescr", "direction", "legend", "style" }) do
    local _, err = render(('person %s "P"'):format(id))
    eq(err, { kind = "syntax", message = ('line 2: cannot parse "%s "P""'):format(id) })
  end
end

T["texts"] = MiniTest.new_set()

T["texts"]["are in quotes of both kinds, with escapes"] = function()
  -- Mermaid, b11.
  local graph = parse([[
softwareSystem a 'Single quoted' "Has \"escaped\" quotes"
softwareSystem b "Back\\slash"
softwareSystem c 'It\'s "c"' "\a \\n"
a --> b : 'Calls']])
  eq(boxes(graph), {
    { { "Single quoted", "[Software System]" }, { 'Has "escaped" quotes' } },
    { { "Back\\slash", "[Software System]" }, {} },
    { { 'It\'s "c"', "[Software System]" }, { "a \\n" } },
  })
  eq(edges(graph), { { "a", { "Calls" }, "b", "->" } })
end

T["texts"]["break lines at <br> and at a written line break"] = function()
  -- Mermaid, label-syntax.
  local graph = parse([[
deploymentNode n5 "node one\ntwo" "ndescr one\ntwo" "ntech one\ntwo" instances "5 one\ntwo" {
  container c5 "name one\ntwo" "descr one<br>two" "tech one\ntwo"
  softwareSystem s5 "System 5"
}
c5 --> s5 : "rel one<br/>two" "rtech one\ntwo"]])
  eq(frames(graph), {
    { "node one two [Deployment Node: ntech one two] x5 one two", false, { "c5", "s5" } },
  })
  eq(boxes(graph)[1], { { "name one", "two", "[Container: tech one two]" }, { "descr one", "two" } })
  eq(edges(graph), { { "c5", { "rel one", "two", "[rtech one two]" }, "s5", "->" } })
end

T["texts"]["keep markup, and read entity codes"] = function()
  eq(box([[container a "a `code` **b**" "#quot;x#quot; <b>y</b>"]]), {
    { "a `code` **b**", "[Container]" },
    { '"x" <b>y</b>' },
  })
end

T["comments"] = MiniTest.new_set()

T["comments"]["start anywhere outside a quoted text"] = function()
  local graph, title = parse([[
title Some {text -- 'it%% comment "
accTitle: a "b%% comment
accDescr { %% it's
  50 %% off "
}%% comment
container a "100 %% {a -- b's" "it's %%{x}%%"%% it's {
container b 'a "%%" b'{%% it's
  %% container x "X" {
  component c "C" %%{init: {}}%% :::external
}%% comment "
a-->c%% comment
a %%{ x
}%% --> b : "50 %% off" :::t%% c]])
  eq(title, "Some {text -- 'it")
  eq(boxes(graph), {
    { { "100 %% {a -- b's", "[Container]" }, { "it's %%{x}%%" } },
    { { "«external»", "C", "[Component]" }, {} },
  })
  eq(frames(graph), { { 'a "%%" b [Container]', false, { "c" } } })
  eq(edges(graph), { { "a", {}, "c", "->" }, { "a", { "50 %% off" }, "b", "->" } })
end

T["comments"]["may be directives of several lines after a text"] = function()
  for _, statement in ipairs({ "title x", "accTitle: x", "accDescr: x", "accTitle:::x" }) do
    eq(#parse(statement .. ' %%{\n}%%\nperson p "P"').nodes, 1)
  end
end

T["comments"]["keep the numbers of the lines"] = function()
  local _, err = render('%%{init: {\n}}%%\naccDescr {\n\n}\nperson p "P" %%{\n\n}%%\n?')
  eq(err, { kind = "syntax", message = 'line 10: cannot parse "?"' })
end

T["frames"] = MiniTest.new_set()

T["frames"]["are the elements that hold others, nested"] = function()
  local graph = parse([[
person a "A" {
  softwareSystem b "B" "text" "Java" {

    container c "C" "" "Lua" {
      component d "D"
    }
  }
  group g "G" {
    deploymentNode e "" "" "Linux" instances "3" {
      infrastructureNode f "F"
    }
  }
}
person z "Z"]])
  eq(frames(graph), {
    { "«person» A", false, {} },
    { "B [Software System]", "«person» A", {} },
    { "C [Container: Lua]", "B [Software System]", { "d" } },
    { "G [Group]", "«person» A", {} },
    { "[Deployment Node: Linux] x3", "G [Group]", { "f" } },
  })
end

T["frames"]["are boxes when they hold nothing"] = function()
  -- Mermaid, b05.
  local graph = parse([[
softwareSystem s "Orders" {}
group g "Team Kestrel" {

}
deploymentNode n "Node"
container c "Worker"
c --> s : "Reads"
g --> n]])
  eq(frames(graph), {})
  eq(boxes(graph)[2], { { "Team Kestrel", "[Group]" }, {} })
  eq(edges(graph), { { "c", { "Reads" }, "s", "->" }, { "g", {}, "n", "->" } })
end

T["frames"]["may be the ends of relations"] = function()
  -- Mermaid, b27.
  local graph = parse([[
softwareSystem s1 "Shop" {
    container a "A"
}
softwareSystem s2 "Bank" {
    container b "B"
}
s1 --> s2 : "Settles with"
a <-- s2]])
  eq(edges(graph), { { "s1", { "Settles with" }, "s2", "->" }, { "s2", {}, "a", "->" } })
end

T["relations"] = MiniTest.new_set()

T["relations"]["have four arrows"] = function()
  -- Mermaid, b06 and b16.
  local graph = parse(AB .. 'a --> b : "1"\na <-- b : "2"\na <--> b : "3"\na --- b : "4"\na-->b\na---b\na<--b\na<-->b')
  eq(edges(graph), {
    { "a", { "1" }, "b", "->" },
    { "b", { "2" }, "a", "->" },
    { "a", { "3" }, "b", "<->" },
    { "a", { "4" }, "b", "-" },
    { "a", {}, "b", "->" },
    { "a", {}, "b", "-" },
    { "b", {}, "a", "->" },
    { "a", {}, "b", "<->" },
  })
  eq(edges(parse("a --- a\n" .. AB .. "a---b")), { { "a", {}, "a", "-" }, { "a", {}, "b", "-" } })
end

T["relations"]["have a label, a technology and tags"] = function()
  -- Mermaid, b37.
  eq(edges(parse(AB .. 'a --> b :::async\na --> b : "" "gRPC"\na --> b : "Calls" "x, y" :::t:::u')), {
    { "a", {}, "b", "->" },
    { "a", { "[gRPC]" }, "b", "->" },
    { "a", { "Calls", "[x, y]" }, "b", "->" },
  })
end

T["relations"]["may come before the elements they name"] = function()
  -- Mermaid, b32.
  eq(edges(parse('a --> b : "Calls"\n' .. AB)), { { "a", { "Calls" }, "b", "->" } })
end

T["relations"]["have their steps in a dynamic diagram"] = function()
  -- Mermaid, b07 and b25.
  local body = AB .. '2: a --> b : "x" "y"\na --> b : "z"\n2 : b --> a\n007: a <-- b : "x"\n0: a --> b'
  eq(edges(parse(body, "dynamic")), {
    { "a", { "2: x", "[y]" }, "b", "->" },
    { "a", { "z" }, "b", "->" },
    { "b", { "2:" }, "a", "->" },
    { "b", { "7: x" }, "a", "->" },
    { "a", { "0:" }, "b", "->" },
  })
  eq(edges(parse(AB .. '7: a --> b : "Calls"')), { { "a", { "Calls" }, "b", "->" } })
end

T["style"] = MiniTest.new_set()

-- The shapes of the nodes and the lines of the edges of a diagram with `styles` before, or after, it.
local function looks(styles)
  local body = [[
container a "A" :::store
container b "B" :::other :::store
component c "C"
a --> b : "1" :::async
b --> c : "2" :::other :::async
c --> a : "3" :::async :::other]]
  local result
  for _, source in ipairs({ styles .. "\n" .. body, body .. "\n" .. styles }) do
    local graph = parse(source)
    local found = { {}, {} }
    for _, node in ipairs(graph.nodes) do
      table.insert(found[1], node.shape)
    end
    for _, edge in ipairs(graph.edges) do
      table.insert(found[2], edge.line)
    end
    eq(found, result or found)
    result = found
  end
  return result
end

T["style"]["draws a tag or a kind as cylinders"] = function()
  local solid = { "normal", "normal", "normal" }
  eq(looks("style store shape:cylinder"), { { "cylinder", "cylinder", "rect" }, solid })
  eq(looks("style other fill:#1f2937, shape:cylinder,stroke:red"), { { "rect", "cylinder", "rect" }, solid })
  eq(looks("style component shape : cylinder"), { { "rect", "rect", "cylinder" }, solid })
  eq(looks("style store shape:cylinder\nstyle store fill:red"), { { "cylinder", "cylinder", "rect" }, solid })
end

T["style"]["draws dashed relations, the last tag first"] = function()
  local rects = { "rect", "rect", "rect" }
  local dotted = { "dotted", "dotted", "dotted" }
  eq(looks("style async line:dashed"), { rects, dotted })
  eq(looks("style async line:dotted, color:#333"), { rects, dotted })
  eq(looks("style async line:dashed\nstyle other line:solid"), { rects, { "dotted", "dotted", "normal" } })
  eq(looks("style async line:dashed\nstyle async line:solid"), { rects, { "normal", "normal", "normal" } })
end

T["style"]["is ignored for colors and what is unknown"] = function()
  local plain = looks("")
  for _, style in ipairs({
    "style odd foo:bar",
    "style store fill:#fff, stroke:#1f2937, color:#1f29, stroke:#1f2937aa",
    "style store fill:rgb(1, 2, 3), stroke:hsla(1 2% 3% / 50%), stroke-width:2px",
    "style store shape:box, line:dashed",
    -- Mermaid, style-line-value-ignored.
    "style async line:#7c3aed",
    "style async line:wavy",
    "style nobody shape:cylinder, line:dashed",
    -- A value that cannot be read takes its line with it.
    "style store shape:cylinder, fill:#12",
    'style async line:dashed, fill:rgb(1, 2 "x',
    "style async line:dashed, stroke-width:1.5px, color:red %% comment",
    "style store fill:?, shape:cylinder",
  }) do
    eq(looks(style), plain)
  end
end

T["directives"] = MiniTest.new_set()

-- `body` with a directive for each `@`.
local function with_directives(body)
  return (body:gsub("@", "%%%%{init: {\"a\": 'b'}}%%%%"))
end

T["directives"]["on one line join what is around them"] = function()
  for _, body in ipairs({
    'person x@y "B"',
    'per@son x "B"',
    'person x@y@z "B"',
    'person @x@@y@ "B"',
    "dire@ction L@R\n" .. AB,
    'leg@end o@n\nperson x "B"',
    'tit@le T\nperson x "B"',
    'acc@Title: T\nperson x "B"',
    'style per@son shape:cylinder\nperson x "B"',
    'style person sha@pe:cyl@inder\nperson x "B"',
    'style person fill:#12@3, shape:cylinder\nperson x "B"',
    'style person fill:#@123, shape:cylinder\nperson x "B"',
    'style person fill:rgb(1,@2,3), shape:cylinder\nperson x "B"',
    'style person fill:rg@b@(1,2,3@), shape:cylinder\nperson x "B"',
    'person x "B" :::ex@ternal',
    'person x "B" :@::external',
    'deploymentNode x "B" inst@ances "2"',
    AB .. "\na -@-> b",
    AB .. "\na <@-@-@> b",
    AB .. "\na -@-- b",
    AB .. "\na --@> b@",
    AB .. "\n1@2: a --> b",
  }) do
    eq({ body, lines_of(with_directives(body)) }, { body, lines_of((body:gsub("@", ""))) })
  end
  local cylinder = lines_of('style person shape:cylinder\nperson x "B"')
  eq(lines_of(with_directives('style person fill:#12@3, shape:cylinder\nperson x "B"')), cylinder)
  eq(cylinder ~= lines_of('person x "B"'), true)
end

T["directives"]["between two words leave them two"] = function()
  eq(lines_of(with_directives('person x @ "B"')), lines_of('person x "B"'))
  local _, err = render(with_directives('person x @ y "B"'))
  eq(assert(err).kind, "syntax")
end

T["directives"]["on one line in quotes are text"] = function()
  local directive = "%%{init: {}}%%"
  for _, text in ipairs({ '"a @ b"', "'a @ b'", '"it\'s @"', '"\\"@"', '"a" "b@"' }) do
    local statement = ("person x@y %s"):format(text):gsub("@", (directive:gsub("%%", "%%%%")))
    local source = table.concat(lines_of(statement), "\n")
    eq({ statement, source:find(directive, 1, true) ~= nil }, { statement, true })
  end
end

T["directives"]["in a comment, and those that nothing closes, are no directives"] = function()
  eq(lines_of(with_directives('person x "B" %% c @ d')), lines_of('person x "B"'))
  eq(lines_of(with_directives('person x "B" %% it\'s c @')), lines_of('person x "B"'))
  for _, statement in ipairs({ 'person x%%{init: "B"', 'person x@y%%{init: "B"' }) do
    local _, err = render(with_directives(statement))
    eq({ statement, assert(err).kind }, { statement, "syntax" })
  end
end

T["directives"]["below one that nothing closes do not let it go on"] = function()
  for _, body in ipairs({
    'softwareSystem s "S" { %%{ c\n  container a "A" @\n}%% d\nperson p "P"',
    'person a "A" %%{ c\nperson b "B" @\nperson c "C" %% d }%%',
  }) do
    local plain = body:gsub("%%%%{ c", ""):gsub("@", "")
    eq({ body, lines_of(with_directives(body)) }, { body, lines_of(plain) })
  end
end

T["directives"]["keep the numbers of the lines"] = function()
  local _, err = render(with_directives('person x@y "B"\n@\n?'))
  eq(assert(err).message, 'line 4: cannot parse "?"')
end

T["title"] = MiniTest.new_set()

T["title"]["is above the diagram, the last one of several"] = function()
  local _, title = parse("title One\n" .. AB .. '  title \t Two: "x" (three) <br/> four %% five')
  eq(title, 'Two: "x" (three) four')
  eq(vim.trim(lines_of("title Top\n" .. AB)[1]), "Top")
end

T["title"]["goes on after a directive on its line"] = function()
  -- With a `@` for the directive.
  local titles = {
    ["title a @ b"] = "a b",
    ["title a@b"] = "ab",
    ["title @ a"] = "a",
    ['title "a @ b"'] = '"a b"',
    ["title a @ b @ c"] = "a b c",
    ["title a @ b %% c"] = "a b",
    ["title a %% @ b"] = "a",
    ["title a @"] = "a",
    ["title a %%{init: b"] = "a",
    ["title a @ b %%{init: c"] = "a b",
  }
  for statement, expected in pairs(titles) do
    local source = statement:gsub("@", "%%%%{init: {}}%%%%")
    local _, title = parse(source .. "\n" .. AB)
    eq({ statement, title }, { statement, expected })
  end
  local _, title = parse("title a %%{init: {\n}}%% b\n" .. AB)
  eq(title, "a b")
  local _, err = render('title "`a %%{init: {}}%% b`"\n' .. AB)
  eq(assert(err).kind, "unsupported")
  -- The lines below keep their numbers.
  _, err = render("title a %%{init: {}}%% b\n?")
  eq(assert(err).message, 'line 3: cannot parse "?"')
end

T["title"]["counts more than the one of the front matter"] = function()
  local function first(body)
    local source = "---\ntitle: Front\n---\nc4-beta\n" .. body .. 'softwareSystem a "A"'
    return vim.trim(assert(mermaid.render(source, { measure = neovim })).lines[1])
  end
  eq(first(""), "Front")
  eq(first("title Inner\n"), "Inner")
  eq(first("title\n"), "┌───────────────────┐")
end

T["other statements"] = MiniTest.new_set()

T["other statements"]["are read or skipped"] = function()
  -- Mermaid, b10 and b34.
  local graph, title = parse([[
title Payments
accTitle: Payments view
accDescr: Who calls the { payment gateway
direction LR
legend off
legend on
accDescr
{
  Two systems
  title that talk
}
person p "Payer"]])
  eq({ graph.direction, title, #graph.nodes }, { "LR", "Payments", 1 })
  for _, direction in ipairs({ "TB", "BT", "LR", "RL" }) do
    eq(parse("direction LR\ndirection " .. direction .. "\n" .. AB).direction, direction)
  end
  eq(parse(AB).direction, "TB")
  eq(lines_of("legend on\n" .. AB), lines_of(AB))
end

T["other statements"]["that draw nothing go on after a directive on their line"] = function()
  local plain = lines_of(AB)
  for _, statement in ipairs({
    "accTitle: a %%{init: {}}%% b",
    "accDescr: a %%{init: {}}%% b",
    "style a fill:#12 %%{init: {}}%% b",
  }) do
    eq({ statement, lines_of(statement .. "\n" .. AB) }, { statement, plain })
  end
end

T["white space"] = function()
  local graph = parse('\tperson\tp"P""text":::external\r\n\194\160person q "Q"\194\160\r\np-->q:"x""y"\r')
  eq(boxes(graph), { { { "«external» «person»", "P" }, { "text" } }, { { "«person»", "Q" }, {} } })
  eq(edges(graph), { { "p", { "x", "[y]" }, "q", "->" } })
end

T["errors"] = MiniTest.new_set()

-- { source after the keyword's line, message, kind }
local ERRORS = {
  -- Mermaid, b01.
  { "", "the diagram has no elements" },
  { "title A\nstyle a line:dashed", "the diagram has no elements" },
  -- Mermaid, b14, b15, b18 to b20, b22 to b24, b26, b28, b29, b31, b33, b35 and b36.
  {
    'softwareSystem s "Shop" {\ncontainer a "A"\ncontainer b "B"\na --> b : "Calls"\n}',
    'line 5: cannot parse "a --> b : "Calls""',
  },
  { 'softwareSystem s "Shop" { container a "A" }', 'line 2: cannot parse "container a "A" }"' },
  { 'container on "On"\ncontainer legend "L"', 'line 3: cannot parse "legend "L""' },
  { 'softwareSystem a "Alpha"\na --> ghost : "Calls"', 'line 3: no element or boundary is named "ghost"' },
  { AB .. 'softwareSystem a "Again"', 'line 4: the id "a" is declared twice' },
  { AB .. 'a --> b "Calls"', 'line 4: cannot parse ""Calls""' },
  { "person p", 'line 2: cannot parse "person p"' },
  { 'deploymentNode n "Node" instances 3', 'line 2: cannot parse "3"' },
  { 'softwareSystem s "Shop" {\ncontainer s "Again"\n}', 'line 3: the id "s" is declared twice' },
  { 'softwareSystem s "Shop" {\ndirection LR\n}', 'line 3: cannot parse "direction LR"' },
  { 'container title "T"', 'line 2: cannot parse "title "T""' },
  { 'system s "Shop"', 'line 2: cannot parse "system s "Shop""' },
  { 'softwareSystem s "Shop"\n{\ncontainer a "A"\n}', 'line 3: cannot parse "{"' },
  { 'deploymentNode n "N" :::infra instances "3"', 'line 2: cannot parse "instances "3""' },
  { 'softwareSystem a :::external "Alpha"', 'line 2: cannot parse ":::external "Alpha""' },
  -- Relations.
  { "a --> b", 'line 2: no element or boundary is named "a"' },
  { AB .. "a ----> b", 'line 4: cannot parse "a ----> b"' },
  { AB .. "a ---> b", 'line 4: cannot parse "a ---> b"' },
  { AB .. "a -> b", 'line 4: cannot parse "a -> b"' },
  { AB .. "a --> title", 'line 4: cannot parse "title"' },
  { AB .. "a -->", 'line 4: cannot parse "a -->"' },
  { AB .. "a --> b :", 'line 4: cannot parse "a --> b :"' },
  { AB .. "a --> b : Calls", 'line 4: cannot parse "Calls"' },
  { AB .. "a --> b --> a", 'line 4: cannot parse "--> a"' },
  { AB .. "a --> b; b --> a", 'line 4: cannot parse "; b --> a"' },
  { AB .. "x: a --> b", 'line 4: cannot parse "x: a --> b"' },
  { AB .. "2: 3: a --> b", 'line 4: cannot parse ": a --> b"' },
  { AB .. "2: person", 'line 4: cannot parse "2: person"' },
  -- Elements.
  { 'person p "P" "a" "b" "c"', 'line 2: cannot parse ""c""' },
  { 'person p "P', "line 2: a quoted text is not closed" },
  { 'person p "P\n"', "line 2: a quoted text is not closed" },
  { 'person p "P\\"', "line 2: a quoted text is not closed" },
  { "person p 'it's\"", 'line 2: cannot parse "s""' },
  { 'person p "P" ::: x', 'line 2: cannot parse "::: x"' },
  { 'Person(p, "P")', 'line 2: cannot parse "Person(p, "P")"' },
  { 'person p "P" }', 'line 2: cannot parse "}"' },
  { 'person p "P"\n}', "line 3: `}` without a `{`" },
  { 'group a "A" {\nperson p "P"\n} person q "Q"', 'line 4: cannot parse "person q "Q""' },
  { 'group a "A" {\ngroup b "B" {\n}', "line 2: the body of an element is not closed" },
  { 'group a "A" {', "line 2: the body of an element is not closed" },
  { 'group a "A" {}}', 'line 2: cannot parse "}"' },
  -- The other statements.
  { "direction", 'line 2: cannot parse "direction"' },
  { "direction TD", 'line 2: cannot parse "TD"' },
  { "legend maybe", 'line 2: cannot parse "maybe"' },
  { "accTitle x", 'line 2: cannot parse "accTitle x"' },
  { "accDescr {\nx", "line 2: `accDescr` is not closed" },
  { "style a", 'line 2: cannot parse "style a"' },
  { "style a fill", 'line 2: cannot parse "style a fill"' },
  { "style a fill:", 'line 2: cannot parse "style a fill:"' },
  { "style a fill:red blue", 'line 2: cannot parse "blue"' },
  { "style a fill:red,", 'line 2: cannot parse "style a fill:red,"' },
  { 'style a fill:"red', "line 2: a quoted text is not closed" },
  { "classDef a fill:red", 'line 2: cannot parse "classDef a fill:red"' },
  -- What is not drawn.
  { 'person p "`P`"', "line 2: markdown strings are not supported yet", "unsupported" },
  { "person p 'P' '`P`'", "line 2: markdown strings are not supported yet", "unsupported" },
  { 'deploymentNode n "N" instances "`2`"', "line 2: markdown strings are not supported yet", "unsupported" },
  { AB .. 'a --> b : "" "`x`"', "line 4: markdown strings are not supported yet", "unsupported" },
  { 'title "`title **bold** _ital_`"', "line 2: markdown strings are not supported yet", "unsupported" },
  {
    'group a "A" {\nperson p "P"\n}\na --> a',
    "line 5: relations of a boundary with itself are not supported yet",
    "unsupported",
  },
  {
    'group a "A" {\ngroup b "B" {\nperson p "P"\n}\n}\np --> a',
    "line 7: relations between a boundary and what is in it are not supported yet",
    "unsupported",
  },
}

for _, case in ipairs(ERRORS) do
  T["errors"][("are of the kind %s: %s"):format(case[3] or "syntax", vim.inspect(case[1]))] = function()
    eq({ render(case[1]) }, { nil, { kind = case[3] or "syntax", message = case[2] } })
  end
end

T["errors"]["are given for text after the keyword"] = function()
  -- Mermaid, b13.
  for header, rest in pairs({
    ["c4-beta landscape"] = "landscape",
    ["c4-beta context title A"] = "title A",
    ["c4-beta;"] = ";",
    ["c4-beta container:"] = ":",
  }) do
    local _, err = mermaid.render(header .. '\nperson p "Payer"')
    eq(err, { kind = "syntax", message = ('line 1: cannot parse "%s"'):format(rest) })
  end
end

T["errors"]["and drawings are quick for a long source"] = function()
  local limits = { c4 = { nodes = 10 } }
  local count = 20000
  local cases = {
    { ('group a "A" {\n'):rep(count), "syntax" },
    { "style a fill:#12" .. (' "x" {'):rep(count) .. '\nperson p "P"' },
    { ("%%{ x\n"):rep(count) .. 'person p "P"' },
    { 'person p "P" ' .. (":::a "):rep(count) },
    { ("style a line:dashed\n"):rep(count) .. "?", "syntax" },
    { AB .. ("a --> b\n"):rep(count) },
  }
  local people = {}
  for index = 1, count do
    people[index] = ('person p%d "P"'):format(index)
  end
  cases[#cases + 1] = { table.concat(people, "\n"), "too_large" }
  local started = vim.uv.hrtime()
  for _, case in ipairs(cases) do
    local _, err = mermaid.render("c4-beta\n" .. case[1], { limits = limits })
    eq(err and err.kind, case[2])
  end
  local seconds = (vim.uv.hrtime() - started) / 1e9
  eq({ seconds, seconds < 20 }, { seconds, true })
end

return T
