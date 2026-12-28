-- The agentflow diagrams: the parser (lua/mermaid_text/agentflow.lua) and what render() draws of it. The
-- examples of Mermaid's documentation are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local agentflow = require("mermaid_text.agentflow")
local check = require("tests.check")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local function source_of(body)
  return "agentflow\n" .. body
end

-- The graph of a diagram, `body` being its lines after the keyword.
local function parse(body)
  local source = assert(read(source_of(body), neovim))
  local graph, err = agentflow.parse(source.lines, neovim)
  assert(graph, err and err.message)
  eq(check.problem(graph), nil)
  return graph
end

local function render(body)
  return mermaid.render(source_of(body), { measure = neovim })
end

local function lines_of(body)
  local diagram, err = render(body)
  return assert(diagram, err and err.message).lines
end

-- The nodes of a graph as "id shape label", the lines of a label joined by "|".
local function nodes(graph)
  return vim.tbl_map(function(node)
    return ("%s %s %s"):format(node.id, node.shape, table.concat(node.label, "|"))
  end, graph.nodes)
end

-- The edges of a graph as tests/check.lua writes them: "a>b", "a-xb", "a-b dotted".
local function edges(graph)
  return vim.tbl_map(function(edge)
    local label = edge.label and table.concat(edge.label, "<br>")
    return check.edge_key(edge.from, edge.to, edge.tail, edge.head, edge.line, label)
  end, graph.edges)
end

-- The frames of a graph as "title: its nodes and frames".
local function frames(graph)
  return vim.tbl_map(function(subgraph)
    local inside = vim.list_extend({}, subgraph.nodes)
    for _, child in ipairs(subgraph.children) do
      inside[#inside + 1] = "[" .. child.id .. "]"
    end
    return table.concat(subgraph.title, " ") .. ": " .. table.concat(inside, " ")
  end, graph.subgraphs)
end

T["nodes"] = MiniTest.new_set()

T["nodes"]["have a shape for each of the six kinds"] = function()
  local kinds = { "task", "tool", "input", "decision", "refdoc", "action" }
  local rows = vim.tbl_map(function(kind)
    return ("%s@{ shape: %s }"):format(kind, kind)
  end, kinds)
  eq(nodes(parse(table.concat(rows, "\n"))), {
    "task round task",
    "tool subroutine tool",
    "input stadium input",
    "decision rhombus decision",
    "refdoc cylinder refdoc",
    "action hexagon action",
  })
  -- Each drawn alone, with the same text: no two look the same.
  local seen = {}
  for _, kind in ipairs(kinds) do
    local drawing = table.concat(lines_of(('a["Text"]@{ shape: %s }'):format(kind)), "\n")
    eq({ kind, seen[drawing] }, { kind, nil })
    seen[drawing] = kind
  end
end

T["nodes"]["are tasks without a kind, whatever the removed shape"] = function()
  eq(nodes(parse('a\nb["B"]\nc(C)\nd([D])\ne((E))\nf[(F)]\ng@{ shape: stadium }\nh@{ shape: rect }')), {
    "a round a",
    "b round B",
    "c round C",
    "d round D",
    "e round E",
    "f round F",
    "g round g",
    "h round h",
  })
end

T["nodes"]["take a kind from their brackets"] = function()
  eq(
    nodes(parse('a{"A"}\nb{{B}}\nc[[C]]\nd[/D/]\ne[/"a / b"/]')),
    { "a rhombus A", "b hexagon B", "c subroutine C", "d stadium D", "e stadium a / b" }
  )
end

T["nodes"]["take a kind from Mermaid's names of its shape"] = function()
  local body =
    "a@{ shape: diamond }\nb@{ shape: hex }\nc@{ shape: subproc }\nd@{ shape: lean-right }\ne@{ shape: lin-doc }"
  eq(nodes(parse(body)), { "a rhombus a", "b hexagon b", "c subroutine c", "d stadium d", "e cylinder e" })
end

T["nodes"]["may have dashes and dots in their id"] = function()
  local graph = parse("my-task --> a.b\na-.-b-c\na/b--xc")
  eq(edges(graph), { "my-task>a.b", "a-b-c dotted", "a/b-xc" })
end

-- The ids that Mermaid reads and that a link, a class or an `&` between nodes could be taken for.
local SIGN_IDS = { "a:b", "a::b", "A,B", "A#b", "A%b", "A%%b", "A\\b", "A`b", "A-", "-A", "A&B" }

T["nodes"]["may have the signs of links, classes and groups in their id"] = function()
  for _, id in ipairs(SIGN_IDS) do
    for _, body in ipairs({ id .. " --> C", id .. " -->C", id .. ":::cls --> C" }) do
      local graph = parse(body)
      eq(nodes(graph), { ("%s round %s"):format(id, id), "C round C" })
      eq({ #graph.edges, graph.edges[1].from, graph.edges[1].to }, { 1, id, "C" })
    end
  end
  eq(edges(parse("C --> A&B-->D")), { "C>A&B", "A&B>D" })
  -- No link starts with a head here.
  eq(edges(parse("a:x-->b")), { "a:x>b" })
  eq(edges(parse("A-->B\nB--xC\nC-.-D")), { "A>B", "B-xC", "C-D dotted" })
end

T["nodes"]["may have an id that starts with a keyword"] = function()
  eq(edges(parse("flows --> ending\nglobals --> connectors\ndirection --> styled")), {
    "flows>ending",
    "globals>connectors",
    "direction>styled",
  })
end

T["links"] = MiniTest.new_set()

T["links"]["are of three kinds, each drawn its own way"] = function()
  eq(edges(parse("a --> b\na --x b\na -.- b")), { "a>b", "a-xb", "a-b dotted" })
  eq(lines_of("a --> b"), {
    "╭───╮",
    "│ a │",
    "╰─┬─╯",
    "  │",
    "  ▼",
    "╭───╮",
    "│ b │",
    "╰───╯",
  })
  eq(lines_of("a --x b"), {
    "╭───╮",
    "│ a │",
    "╰─┬─╯",
    "  │",
    "  ×",
    "╭───╮",
    "│ b │",
    "╰───╯",
  })
  eq(lines_of("a -.- b"), {
    "╭───╮",
    "│ a │",
    "╰─┬─╯",
    "  ┆",
    "  ┆",
    "╭─┴─╮",
    "│ b │",
    "╰───╯",
  })
end

T["links"]["have a text in them or between bars"] = function()
  local body = 'a -- yes --> b\na -- "x --> y" --x b\na -->|no| b\na -.-|see| b\na --o k--> b'
  eq(edges(parse(body)), {
    'a>b "yes"',
    'a-xb "x --> y"',
    'a>b "no"',
    'a-b dotted "see"',
    'a>b "o k"',
  })
end

T["links"]["make chains and join groups"] = function()
  eq(edges(parse("a --> b & c --x d")), { "a>b", "a>c", "b-xd", "c-xd" })
  eq(edges(parse("a[x] & b --> c")), { "a>c", "b>c" })
  eq(edges(parse("a@{ shape: tool } & b:::hot & c@{\nshape: tool\n} & d --> e")), { "a>e", "b>e", "c>e", "d>e" })
end

T["links"]["may be longer"] = function()
  local graph = parse("a ---> b\nb -..- c\nc -- x ----> d")
  eq(
    vim.tbl_map(function(edge)
      return edge.length
    end, graph.edges),
    { 2, 2, 3 }
  )
end

T["links"]["may have an id, which takes metadata"] = function()
  local graph = parse("a e1@--> b\nb e2@-- x --x c\ne1@{ animate: true }\ne2@{ curve: linear }")
  eq(edges(graph), { "a>b", 'b-xc "x"' })
  eq(#graph.nodes, 3)
end

T["metadata"] = MiniTest.new_set()

-- The fragments of the documentation page.
T["metadata"]["is read on one line and on several"] = function()
  local body = [[
researcher@{ model: "claude-sonnet-4-20250514", instruction: "Research and cite sources." }
fetch@{
  shape: tool
  params: "city :: String"
  returns: "Report"
  retry: 2
}
research["Research the topic"]
]]
  eq(
    nodes(parse(body)),
    { "researcher round researcher", "fetch subroutine fetch", "research round Research the topic" }
  )
end

-- { what, the metadata, the shape and the label of the node }
local METADATA = {
  { "an empty block", "@{}", "round a" },
  { "JSON", '@{ "shape": "tool", "label": "A, B" }', "subroutine A, B" },
  { "single quotes", "@{ shape: 'tool', label: 'it''s' }", "subroutine it's" },
  { "a brace in quotes", '@{ note: "}", shape: tool }', "subroutine a" },
  { "a comma and a key in quotes", '@{ note: "x, shape: task", shape: tool }', "subroutine a" },
  { "a list", "@{ tags: [x, shape: task], shape: tool }", "subroutine a" },
  { "an apostrophe in a word", "@{ note: don't, shape: tool }", "subroutine a" },
  { "commas at the ends of lines", '@{\n  shape: tool,\n  label: "A",\n}', "subroutine A" },
  { "a comma in a text on several lines", "@{\n  label: A, B\n  shape: tool\n}", "subroutine A, B" },
  { "keys of a mapping", "@{\n  shape: tool\n  config:\n    shape: task\n    label: B\n}", "subroutine a" },
  { "a text on the lines below its key", "@{\n  note: |\n    shape: task\n  shape: tool\n}", "subroutine a" },
  { "a comment of YAML", "@{\n  shape: tool # a kind\n}", "subroutine a" },
  { "a quoted text over two lines", '@{ label: "A\n  B", shape: tool }', "subroutine A|B" },
  { "escaped quotes", [[@{ label: "say \"a, b\" \\", shape: tool }]], [[subroutine say "a, b" \]] },
  { "a tag", '@{ label: "x <b c="d">y</b>", shape: tool }', "subroutine x <b c='d'>y</b>" },
  { "a tag over two lines", '@{ label: "x <b\n c="d">y</b>", shape: tool }', "subroutine x <b|c='d'>y</b>" },
  { "a tag that ends on the next line", '@{ label: "x <b c="d"\n>y</b>" }', "round x <b c='d'|>y</b>" },
  { "a brace in a tag", '@{ label: "x <b c="}">y</b>", shape: tool }', "subroutine x <b c='}'>y</b>" },
  { "a brace in a tag over lines", '@{\n label: "<b\n c="a }">y"\n shape: tool\n}', "subroutine <b|c='a }'>y" },
  { "a `%%` after a brace in a tag", '@{ label: "<b c="}">5 %% d" }', "round <b c='}'>5 %% d" },
  { "a `%%` after a brace in a tag over lines", '@{ label: "<b\n c="}">5 %% d" }', "round <b|c='}'>5 %% d" },
  {
    "a wide space at the end of a line in a tag",
    '@{ label: "<b c="d\227\128\128\n e">f" }',
    "round <b c='d\227\128\128|e'>f",
  },
  { "a directive in a tag", '@{ label: "<b %%{init: {"a": "b"}}%% c="}">5 %% d" }', "round <b c='}'>5 %% d" },
  { "a tag with escaped quotes", [[@{ label: "<b c=\"d\" e="f">g", shape: tool }]], [[subroutine <b c="d" e='f'>g]] },
  { "a tag in single quotes", "@{ label: 'x <b c=\"d, e\">y', shape: tool }", 'subroutine x <b c="d, e">y' },
  { "a tag over lines in single quotes", "@{ label: 'x <b c=\"d,\n e\">y' }", 'round x <b c="d,|e">y' },
  { "a tag without quotes around it", '@{\n label: x <b c="d">y\n}', 'round x <b c="d">y' },
  { "a comma after a doubled quote", "@{ label: 'it''s, b', shape: tool }", "subroutine it's, b" },
  { "a quoted text that starts with a quote", "@{ label: '''a'' b' }", "round 'a' b" },
  { "empty quotes", "@{ label: '', shape: '' }", "round a" },
  { "a text that keeps its lines", "@{\n  label: |-\n    A\n    B\n  shape: tool\n}", "subroutine A|B" },
  { "a text that joins its lines", "@{\n  label: >\n    A\n    B\n}", "round A B" },
  { "a plain text over two lines", "@{\n  label: A\n    B\n}", "round A B" },
  { "a comment indented less", "@{\n# note\n  shape: tool\n  label: X\n}", "subroutine X" },
  { "a list closed below its key", "@{\n  tags: [\n    x\n]\n  shape: tool\n}", "subroutine a" },
  { "a text below the first key", "@{ label: |\n    A\n    B\n  shape: tool\n}", "subroutine A|B" },
  { "a mapping below the first key", "@{ config:\n    shape: decision\n}", "round a" },
  { "escapes", [[@{ label: "\u0041\x42 \ud83d\ude00 \u0007\/" }]], "round AB 😀 \\u0007/" },
  { "no value", "@{ label: null, shape: }", "round a" },
  { "two blocks", "@{ shape: tool }@{ label: A }", "subroutine A" },
  { "a quoted `%%` over two lines", '@{ label: "Now\n 50 %% off", shape: tool }', "subroutine Now|50 %% off" },
  { "a quoted `%%` over three lines", '@{ label: "Now\n 50 %% off\n end" }', "round Now|50 %% off|end" },
  { "a `%%` in single quotes", "@{\n label: '50 %% off'\n shape: tool\n}", "subroutine 50 %% off" },
  { "a `%%` without quotes", "@{\n label: 50 %% off\n shape: tool\n}", "subroutine 50 %% off" },
  { "quoted lines like comments", '@{ label: "a\n%% b\naccTitle: c" }', "round a|%% b|accTitle: c" },
  { "a `%%` after an apostrophe", "@{\n label: it's 5 %% b\n} %% it's", "round it's 5 %% b" },
  { "a directive of several lines in a text", '@{ label: "x %%{init:\n{}\n}%% z" }', "round x z" },
  { "a directive of one line alone on it", '@{ label: "x\n%%{init: {}}%%\ny" }', "round x||y" },
  { "a directive alone on its lines", '@{ label: "x\n%%{init:\n{}\n}%%\ny" }', "round x||y" },
  { "a line like a comment below blank lines", '@{ label: "x\n\n%% c\ny" }', "round x||%% c|y" },
  { "a directive in a text", '@{ label: "a%%{init: {}}%%b" }', "round a b" },
  { "a text in single quotes less indented", "@{\n  label: 'x\n y'\n  shape: tool\n}", "subroutine x y" },
  { "a text in single quotes indented like its key", "@{\n label: 'x\n y'\n shape: tool\n}", "subroutine x y" },
  { "a text in single quotes indented more", "@{\n label: 'x\n    y'\n shape: tool\n}", "subroutine x y" },
  { "a text in single quotes not indented", "@{\n label: 'x\ny'\n shape: tool\n}", "subroutine x y" },
  { "a text in single quotes over three lines", "@{\n label: 'x  \n y\n   z'\n shape: tool\n}", "subroutine x y z" },
  { "a text in single quotes on the line of the brace", "@{ label: 'x\n y' }", "round x y" },
  { "a text in single quotes on the line of the brace, not indented", "@{ label: 'x\ny' }", "round x y" },
  { "a text in single quotes on the line of the brace, indented more", "@{ label: 'x\n      y' }", "round x y" },
  {
    "a text in single quotes on the line of the brace, with a key below",
    "@{ label: 'x\n y'\n shape: tool }",
    "subroutine x y",
  },
  { "a text in single quotes with a line like a key", "@{ label: 'x\n k: y' }", "round x k: y" },
  {
    "a text in single quotes with a line like the key below",
    "@{\n label: 'x\n shape: tool'\n shape: tool\n}",
    "subroutine x shape: tool",
  },
  {
    "a text in single quotes with a line like a comment",
    "@{\n label: 'x\n # y'\n shape: tool\n}",
    "subroutine x # y",
  },
  { "a text in single quotes with a blank line", "@{\n label: 'x\n\n y'\n shape: tool\n}", "subroutine x|y" },
  { "a text in single quotes with several blank lines", "@{ label: 'x\n\n  \n\n y' }", "round x|y" },
  {
    "a text in single quotes with doubled quotes",
    "@{\n label: 'it''s\n ''y'''\n shape: tool\n}",
    "subroutine it's 'y'",
  },
  { "a text in single quotes below its key", "@{\n label:\n  'x\n  y'\n shape: tool\n}", "subroutine x y" },
  { "a text in single quotes of a quoted key", "@{\n \"label\":'x\n y'\n shape: tool\n}", "subroutine x y" },
  { "a text in single quotes with a comma after it", "@{\n label: 'x\n y',\n shape: tool\n}", "subroutine x y" },
  {
    "a text in single quotes with a comment after it",
    "@{\n label: 'x\n y' # a: b\n shape: tool\n}",
    "subroutine x y",
  },
  {
    "a text in single quotes with a tag on its second line",
    "@{\n label: 'x\n <b c=\"d\">y</b>'\n shape: tool\n}",
    'subroutine x <b c="d">y</b>',
  },
  { "a text in single quotes of another key", "@{\n note: 'x\n label: y'\n label: z\n shape: tool\n}", "subroutine z" },
  {
    "a text in single quotes in a mapping",
    "@{\n config:\n   a: 'x\n label: y'\n label: z\n shape: tool\n}",
    "subroutine z",
  },
  { "a text in single quotes in a list", "@{\n tags:\n  - 'x\n label: y'\n label: z\n shape: tool\n}", "subroutine z" },
  { "an apostrophe in a word", "@{\n label: don't\n shape: tool\n}", "subroutine don't" },
  { "a quote that nothing closes", "@{\n label: 'x\n shape: tool\n}", "subroutine 'x" },
  { "a quote below `|`", "@{\n label: |\n  k: 'x\n shape: tool\n note: 'y'\n}", "subroutine k: 'x" },
  {
    "a quote below `>` on the line of the brace",
    "@{ label: >\n   k: 'x\n   y\n shape: tool\n note: 'z'\n}",
    "subroutine k: 'x y",
  },
  { "a quote below a plain text", "@{\n label: x\n   k: 'y\n shape: tool\n note: 'z'\n}", "subroutine x k: 'y" },
  { "a key after a text on one line", "@{ label: 'x y', shape: tool }", "subroutine x y" },
  { "a key after a line break in double quotes", "@{ label: 'x \"a\n b\" y', shape: tool }", 'subroutine x "a|b" y' },
  {
    "a text in single quotes with a comment like a key after it",
    "@{ label: 'x\n   y' # note:\n   shape: tool\n}",
    "subroutine x y",
  },
  {
    "a text in single quotes with blank lines at its ends",
    "@{\n label: '\n\n x\n y\n\n '\n shape: tool\n}",
    "subroutine x y",
  },
  {
    "a quote in a plain text below its key",
    "@{\n label:\n   rock\n   - 'n roll\n shape: tool\n note: 'z'\n}",
    "subroutine rock - 'n roll",
  },
  {
    "a quote in a plain text that starts after the brace",
    "@{ note: rock\n   - 'n roll\n shape: tool\n label: 'z'\n}",
    "subroutine z",
  },
  { "a quote below a `|` with a comment", "@{ note: | # c\n   k: 'x\n shape: tool\n label: 'y'\n}", "subroutine y" },
  {
    "a quote below a `|` on a line of its own",
    "@{\n note:\n  |\n  k: 'x\n shape: tool\n label: 'y'\n}",
    "subroutine y",
  },
  { "a pictogram", '@{ icon: "fa:star", img: "https://example.com/a.png", w: 60, view: collapsed }', "round a" },
}

for _, case in ipairs(METADATA) do
  T["metadata"]["may have " .. case[1]] = function()
    eq(nodes(parse("a" .. case[2])), { "a " .. case[3] })
  end
end

T["metadata"]["refuses a key after a text in single quotes over several lines"] = function()
  local message = "a key after a text in single quotes over several lines must be on a line of its own"
  for _, metadata in ipairs({
    "@{ label: 'x\n y', shape: tool }",
    "@{\n label: 'x\n y', shape: tool\n}",
    "@{\n label:\n  'x\n  y', \"shape\": tool\n}",
    "@{\n note: 'x\n\n y' shape: tool\n label: z\n}",
  }) do
    eq({ render("b\na" .. metadata) }, { nil, { kind = "syntax", message = "line 3: " .. message } })
  end
end

T["metadata"]["may be followed by a link, a node or a statement"] = function()
  local body = "a@{\n  shape: tool\n} --> b@{ shape: input } & c; d"
  local graph = parse(body)
  eq(nodes(graph), { "a subroutine a", "b stadium b", "c round c", "d round d" })
  eq(edges(graph), { "a>b", "a>c" })
end

T["metadata"]["does not join signs like those of a tag in several nodes"] = function()
  local expected = { "a round x <n k=", "b round > y" }
  for _, between in ipairs({ " }\n", " } --> ", " }; ", "\n}\n\n%% c\n" }) do
    eq(nodes(parse('a@{ label: "x <n k="' .. between .. 'b@{ label: "> y" }')), expected)
    eq(nodes(parse('a@{ label: "x <n k="' .. between .. 'b["> y"]')), expected)
  end
  for _, below in ipairs({ "b@{ label: '\"> y\"' }", 'b[/"> y"/]', "b@{ label: 'c\"> y\"' }" }) do
    eq(#nodes(parse('a@{ label: "x <n k=" }\n' .. below)), 2)
  end
  -- Two texts of one node are joined, as in Mermaid, which reads the tags before the keys.
  eq(nodes(parse('a@{ label: "x <n k=", note: "> y" }')), { "a round x <n k=', note: '> y" })
  eq(nodes(parse('a@{ label: "x <n k=", shape: tool }\na --> b')), { "a subroutine x <n k=", "b round b" })
end

T["metadata"]["takes many open tags in linear time"] = function()
  local start = vim.uv.hrtime()
  for _, piece in ipairs({ "<i ", '<i c="d" ', '<i c="}{" ', "<i\n", '<i c="\n', '="}', "{", "%%{ " }) do
    for _, ending in ipairs({ "", '" }', '>" }' }) do
      render('a@{ label: "<b ' .. piece:rep(20000) .. ending)
    end
  end
  render(('a@{ label: "<n k=" }\n'):rep(20000))
  render(('a@{ label: "<n k=" }; '):rep(5000))
  eq((vim.uv.hrtime() - start) / 1e9 < 10, true)
end

T["metadata"]["keeps the line numbers of what follows a tag over lines"] = function()
  eq({ render('a@{ label: "<b\n c="}"\n>d" }\ne ==> f') }, {
    nil,
    { kind = "syntax", message = 'line 5: cannot parse "==> f"' },
  })
end

T["metadata"]["keeps the line numbers of what follows"] = function()
  eq({ render("a@{\n  shape: tool\n} ==> b") }, {
    nil,
    { kind = "syntax", message = 'line 4: cannot parse "==> b"' },
  })
end

T["containers"] = MiniTest.new_set()

T["containers"]["are frames, which nest"] = function()
  local graph = parse('flow team["The Team"]\nflow writer\na --> b\nend\nc\nend\nd')
  eq(frames(graph), { "The Team: c [writer]", "writer: a b" })
  eq(#graph.nodes, 4)
end

T["containers"]["may be linked"] = function()
  local body = "flow x\na\nend\nflow y\nb\nend\nx --> y\nx -.- c\nc --x b"
  eq(edges(parse(body)), { "x>y", "c-x dotted", "c-xb" })
end

T["containers"]["may be linked before they are declared"] = function()
  local graph = parse("c --> x\nflow x\na\nend")
  eq({ edges(graph), frames(graph), #graph.nodes }, { { "c>x" }, { "x: a" }, 2 })
end

T["containers"]["may have a name of several words, or in quotes"] = function()
  eq(frames(parse('flow Content Team\na\nend\nflow "My team"[X]\nb\nend')), { "Content Team: a", "X: b" })
end

T["containers"]["may have a quoted id before a title, or an id with other signs"] = function()
  for _, header in ipairs({ '"q r"[Title]', '"q r" [Title]' }) do
    local graph = parse("flow " .. header .. "\na\nend")
    eq({ frames(graph), graph.subgraphs[1].id }, { { "Title: a" }, "q r" })
  end
  for _, id in ipairs({ "a:b", "A&B", "-A" }) do
    local graph = parse(("flow %s[Title]\na\nend\nb --> %s"):format(id, id))
    eq({ frames(graph), graph.edges[1].to }, { { "Title: a" }, id })
  end
end

T["containers"]["may have entity codes and line breaks in a quoted name"] = function()
  eq(frames(parse('flow "A #amp; B<br>C"\na\nend')), { "A & B C: a" })
  eq(nodes(parse('connector "A #amp; B"')), { "A #amp; B round A & B" })
end

T["containers"]["have the nodes that they name first"] = function()
  eq(frames(parse("flow x\na --> b\nend\nflow y\nb --> c\nend")), { "x: a b", "y: c" })
end

T["containers"]["take in one that they name"] = function()
  eq(frames(parse("flow x\na\nend\nflow y\nx\nb\nend")), { "y: b [x]", "x: a" })
end

T["containers"]["that name each other are nested one way"] = function()
  eq(frames(parse("flow x\na\ny\nend\nflow y\nb\nx\nend")), { "y: b [x]", "x: a" })
end

T["containers"]["of one name are one"] = function()
  eq(frames(parse('flow x["One"]\na\nend\nflow x["Two"]\nb\nend')), { "Two: a b" })
end

T["containers"]["take the place of a node of their name"] = function()
  local graph = parse('x["Node"]@{ shape: tool }\nflow x["Flow"]\na\nend\nx["Node"] --> b')
  eq({ frames(graph), nodes(graph) }, { { "Flow: a" }, { "a round a", "b round b" } })
end

T["containers"]["with nothing in them are nodes"] = function()
  local graph = parse('flow x["X"]\nflow y["Y"]\nend\nend\nflow z\nend\ny --> z')
  eq({ frames(graph), nodes(graph), edges(graph) }, { { "X: y" }, { "y rect Y", "z rect z" }, { "y>z" } })
end

T["global"] = MiniTest.new_set()

T["global"]["keeps its nodes out of the containers, before and after it"] = function()
  local body = "flow x\na -.- g\nend\nflow y\nglobal\ng@{ shape: refdoc }\nend\nb -.- g\nend\nflow z\nc -.- g\nend"
  local graph = parse(body)
  eq(frames(graph), { "x: a", "y: b", "z: c" })
  eq(graph:subgraph_of("g"), nil)
end

T["global"]["keeps a container at the top"] = function()
  eq(frames(parse("flow x\na\nglobal\nflow y\nb\nend\nend\nend")), { "x: a", "y: b" })
end

T["collapsed containers"] = MiniTest.new_set()

local COLLAPSED = [[
start --> plan
flow worker["Worker"]
  plan --> act
  act --> act
end
act --x done
worker -.- done
]]

T["collapsed containers"]["are a node, where the links to what is in them end"] = function()
  local graph = parse(COLLAPSED .. "worker@{ view: collapsed }")
  eq(frames(graph), {})
  eq(nodes(graph), { "start round start", "worker rect Worker", "done round done" })
  -- `plan --> act` is inside; the loop is kept, as in Mermaid.
  eq(edges(graph), { "start>worker", "worker>worker", "worker-xdone", "done-worker dotted" })
end

T["collapsed containers"]["are drawn with their name only"] = function()
  local diagram = table.concat(lines_of('flow f["Research"]@{ view: "collapsed" }\na --> b\nend'), "\n")
  eq(diagram, "┌──────────┐\n│ Research │\n└──────────┘")
end

T["collapsed containers"]["hide the containers in them, collapsed or not"] = function()
  local body = "flow top\nflow outer\nflow inner\na\nend\ninner@{ view: collapsed }\nflow open\nb\nend\nend\nc\nend\n"
    .. "outer@{ view: collapsed }\nc --> a\nc --x b\ninner --> open"
  local graph = parse(body)
  eq(frames(graph), { "top: outer c" })
  eq(edges(graph), { "c>outer", "c-xouter" })
end

T["collapsed containers"]["may be opened again"] = function()
  eq(frames(parse("flow f@{ view: collapsed }\na\nend\nf@{ view: expanded }")), { "f: a" })
  eq(nodes(parse("flow f@{ view: collapsed }\na\nend\nf@{ model: x }")), { "f rect f" })
end

T["collapsed containers"]["are not collapsed before their end, as in Mermaid"] = function()
  eq(frames(parse("f@{ view: collapsed }\nflow f\na\nf@{ view: collapsed }\nend")), { "f: a" })
end

T["connectors"] = MiniTest.new_set()

T["connectors"]["are nodes, whose metadata is ignored"] = function()
  local body = 'connector github["GitHub API"]\ngithub@{ protocol: "http", shape: tool, label: X }\n'
    .. 'connector slack@{ protocol: "http" }\na@{ connectorRef: "github.create" } --> slack'
  eq(nodes(parse(body)), { "github round GitHub API", "slack round slack", "a round a" })
end

T["connectors"]["take the place of a node"] = function()
  eq(nodes(parse('a["A"]@{ shape: tool }\nconnector a')), { "a round a" })
  eq(nodes(parse('connector a["A"]\nconnector a')), { "a round A" })
end

T["styling"] = MiniTest.new_set()

T["styling"]["is read and ignored"] = function()
  local body = [[
a:::hot --> b:::my-class@{ shape: tool }
flow f["F"]
  c
end
classDef hot fill:#f96,stroke:#333,stroke-width:4px;
classDef default fill:#fff
class a,b hot
style f fill:#bbf
style a fill:#bbf
linkStyle 0 stroke:#f00,color:red
linkStyle default interpolate basis stroke:#f00
click a callback "Tip"
click b call open("a", 1)
click c "https://example.com" "Open; now" _blank
click c href "https://example.com"
]]
  local graph = parse(body)
  eq(nodes(graph), { "a round a", "b subroutine b", "c round c" })
  eq(edges(graph), { "a>b" })
  eq(frames(graph), { "F: c" })
end

T["styling"]["takes any character of an id in a class"] = function()
  for _, class in ipairs({ "b:c", "b::c", "c&B", "a,b", "b.c", "b#c", "b-", "-b", "é" }) do
    for _, body in ipairs({ "A:::%s --> D", "A[A]:::%s --> D", "A --> D:::%s", "A:::%s@{ shape: task } --> D" }) do
      local graph = parse(body:format(class))
      eq({ nodes(graph), edges(graph) }, { { "A round A", "D round D" }, { "A>D" } })
    end
  end
  eq(edges(parse("A:::x & B --> D")), { "A>D", "B>D" })
  eq(edges(parse("A:::foo-->B\nB:::my-class-.-C\nC:::foo-- text -->D\nD:::x-->E")), {
    "A>B",
    "B-C dotted",
    'C>D "text"',
    "D>E",
  })
  -- No link starts with a head here.
  eq(edges(parse("A:::c:x-->B")), { "A>B" })
end

T["styling"]["of a link by its id adds no node"] = function()
  eq(nodes(parse("a e1@--> b\nstyle e1 stroke:red\nstyle c fill:red")), { "a round a", "b round b", "c round c" })
end

T["styling"]["is for ids with other signs too"] = function()
  for _, id in ipairs(SIGN_IDS) do
    local body = ('%s\nstyle %s fill:#fff\nclass %s x\nclick %s "https://a.b"'):format(id, id, id, id)
    eq(nodes(parse(body)), { ("%s round %s"):format(id, id) })
  end
end

T["header"] = MiniTest.new_set()

T["header"]["has a direction, also after the beta keyword"] = function()
  for source, direction in pairs({
    ["agentflow"] = "TB",
    ["agentflow TD"] = "TB",
    ["agentflow-beta LR"] = "LR",
    ["agentflow BT;"] = "BT",
    ["agentflow RL"] = "RL",
  }) do
    local graph = assert(agentflow.parse({ source, "a" }, neovim), source)
    eq({ source, graph.direction }, { source, direction })
  end
end

T["header"]["may come after front matter, whose title is drawn"] = function()
  local diagram =
    assert(mermaid.render("---\ntitle: Team\nconfig:\n  layout: elk\n---\nagentflow\na", { measure = neovim }))
  eq(diagram.lines[1], "Team")
end

-- { name, the lines after the keyword }: each is drawn as if it had no `direction`, as in Mermaid 13.
local SAME_DIRECTION = {
  { "that is the diagram's", "flow f\ndirection TB\na --> b\nend" },
  { "by its other name", "flow f\ndirection TD\na --> b\nend" },
  { "that a link crosses", "flow f\ndirection LR\na --> b\nend\nc --> a" },
  { "that a link before it crosses", "b --> c\nflow f\ndirection LR\na --> b\nend" },
  { "of two containers that a link crosses", "flow f\ndirection LR\nflow g\ndirection RL\na --> b\nend\nend\nc --> a" },
  { "in a crossed container with another one", "flow f\ndirection LR\nflow g\ndirection TB\na\nend\nb\nend\nc --> b" },
  { "that a second part of the container replaces", "flow f\ndirection LR\na\nend\nflow f\ndirection TB\nb\nend" },
  { "of a collapsed container that a link crosses", "flow f@{ view: collapsed }\ndirection LR\na\nend\na --> b" },
  { "of a collapsed container", "flow f@{ view: collapsed }\ndirection LR\na --> c\nend\nf --> b" },
  { "in a collapsed container", "flow f@{ view: collapsed }\nflow g\ndirection LR\na --> c\nend\nend\nf --> b" },
  { "of an empty container", "flow f\ndirection LR\nend\nf --> b" },
}

T["direction in a container"] = MiniTest.new_set()

for _, case in ipairs(SAME_DIRECTION) do
  T["direction in a container"]["is accepted: one " .. case[1]] = function()
    eq(lines_of(case[2]), lines_of((case[2]:gsub("\ndirection [^\n]*", ""))))
  end
end

T["direction in a container"]["is the one it is drawn in, whatever the one around it"] = function()
  local directions = { "TB", "BT", "LR", "RL" }
  for _, outer in ipairs(directions) do
    for _, inner in ipairs(directions) do
      local body = "flow o\ndirection %s\nflow f\ndirection %s\na -->|x| b\nend\nc --> f --x d\nend"
      local by_id = check.places(parse(body:format(outer, inner)))
      eq({ outer, inner, check.follows(by_id.a, by_id.b, inner) }, { outer, inner, true })
      eq({ outer, inner, check.follows(by_id.c, by_id.f, outer) }, { outer, inner, true })
      eq({ outer, inner, check.follows(by_id.f, by_id.d, outer) }, { outer, inner, true })
    end
  end
end

-- { name, the lines after the keyword }: `a` is on the left of `b`, in a diagram from top to bottom.
local OWN_DIRECTION = {
  { "with a link to the container", "flow f\ndirection LR\na --> b\nend\nc --> f" },
  { "for a container in it without one", "flow f\ndirection LR\nflow g\na --> b\nend\nend" },
  { "with a link to a container in it that crosses that one", "flow f\ndirection LR\nflow g\na\nend\na --> b\nend" },
  { "from the first part of the container", "flow f\ndirection LR\na\nend\nflow f\nb\na --> b\nend" },
  { "with a collapsed container in it", "flow f\ndirection LR\nflow b@{ view: collapsed }\nx\nend\na --> x\nend" },
  { "with a global node named in it", "flow f\ndirection LR\na --> b\ng\nend\nglobal\ng\nend\ng --> c" },
}

for _, case in ipairs(OWN_DIRECTION) do
  T["direction in a container"]["is drawn: one " .. case[1]] = function()
    local by_id = check.places(parse(case[2]))
    eq(check.follows(by_id.a, by_id.b, "LR"), true)
  end
end

T["errors"] = MiniTest.new_set()

-- { the lines after the keyword, kind, message }
local SEVERAL_LINES = "line 2: quoted texts of several lines are not supported yet"
local UNQUOTED_LINES = "line 2: texts of several lines are not supported yet"

local ERRORS = {
  { "a\ndirection LR", "unsupported", "line 3: direction statements are not supported yet" },
  { "global\ndirection TB\na\nend", "unsupported", "line 3: direction statements are not supported yet" },
  { "flow f\ndirection TB; a\nend", "unsupported", "line 3: direction statements are not supported yet" },
  { "flow f\na; direction TB\nend", "unsupported", "line 3: direction statements are not supported yet" },
  { "a>flag]", "unsupported", "line 2: node shapes are not supported yet" },
  { "a[/x\\]", "unsupported", "line 2: node shapes are not supported yet" },
  { "a(((x)))", "unsupported", "line 2: node shapes are not supported yet" },
  { 'a["`**x**`"]', "unsupported", "line 2: markdown strings are not supported yet" },
  { 'a -- "`x`" --> b', "unsupported", "line 2: markdown strings are not supported yet" },
  { 'a -->|"`x`"| b', "unsupported", "line 2: markdown strings are not supported yet" },
  { 'flow f["`x`"]\na\nend', "unsupported", "line 2: markdown strings are not supported yet" },
  { 'a@{\nlabel: "`x`"\n}', "unsupported", "line 2: markdown strings are not supported yet" },
  { "a@{ label: x, labelType: markdown }", "unsupported", "line 2: markdown strings are not supported yet" },
  { "a@{ shape: cloud }", "unsupported", 'line 2: the node shape "cloud" is not supported yet' },
  { 'a[" "]', "unsupported", "line 2: a node has an empty label" },
  { "flow\na\nend", "unsupported", "line 2: a container has no name" },
  { "flow f\na\nend\nf --> f", "unsupported", "line 5: links from a container to itself are not supported yet" },
  {
    "flow f\na --> f\nend",
    "unsupported",
    "line 3: links between a container and what is in it are not supported yet",
  },
  { "a@{ shape: Tool }", "syntax", 'line 2: "Tool" is no node shape' },
  { "b\na@{\nshape: tool", "syntax", "line 3: `@{` is not closed" },
  { 'b %% c\na@{ label: "x\n5 %% d\n%% e', "syntax", "line 3: `@{` is not closed" },
  { 'a@{ label: "x\n%%{y\n\n}%%\nz" }\nb ==> c', "syntax", 'line 7: cannot parse "==> c"' },
  { "a@{\nshape: tool %% why\n}", "unsupported", 'line 2: the node shape "tool %% why" is not supported yet' },
  { "a@{ shape: tool %% why }", "unsupported", 'line 2: the node shape "tool %% why" is not supported yet' },
  { 'a@{ label: "x\n5 %% y" } %% c\n%% d\nb ==> c', "syntax", 'line 5: cannot parse "==> c"' },
  { 'a@{ x: "}\nb', "syntax", "line 2: `@{` is not closed" },
  { 'a["first\nsecond"]', "unsupported", SEVERAL_LINES },
  { 'a[/"first\nsecond"/]', "unsupported", SEVERAL_LINES },
  { 'a -->|"first\nsecond"| b', "unsupported", SEVERAL_LINES },
  { 'a -- "first\nsecond" --> b', "unsupported", SEVERAL_LINES },
  { 'flow f["first\nsecond"]\na\nend', "unsupported", SEVERAL_LINES },
  { 'flow "first\nsecond"[T]\na\nend', "unsupported", SEVERAL_LINES },
  { 'flow "first\na["x"]\nend', "syntax", 'line 2: cannot parse ""first"' },
  { 'a["first]\nb["x"]', "syntax", 'line 2: cannot parse "["first]"' },
  { 'a["first\nb', "syntax", 'line 2: cannot parse "["first"' },
  { 'a -- "first --> b', "syntax", 'line 2: cannot parse "-- "first --> b"' },
  { "a[/first\nsecond/]", "unsupported", UNQUOTED_LINES },
  { "a -->|first\nsecond| b", "unsupported", UNQUOTED_LINES },
  { "a -- first\nsecond --> b", "unsupported", UNQUOTED_LINES },
  { "a -- first\nsecond --x b", "unsupported", UNQUOTED_LINES },
  { "flow f[first\nsecond]\na\nend", "unsupported", UNQUOTED_LINES },
  { "a[first\nb", "syntax", 'line 2: cannot parse "[first"' },
  { "a[first\nb[second]", "syntax", 'line 2: cannot parse "[first"' },
  { "a -->|first\nb", "syntax", 'line 2: cannot parse "-->|first"' },
  { "a -- first\nb --- c", "syntax", 'line 2: cannot parse "-- first"' },
  { "flow f[first\na\nend", "syntax", 'line 2: cannot parse "[first"' },
  { "A::: --> B", "syntax", 'line 2: cannot parse "::: --> B"' },
  { "A:::b:::c --> D", "syntax", 'line 2: cannot parse ":::c --> D"' },
  { "a& b --> c", "syntax", 'line 2: cannot parse "b --> c"' },
  { "a &b --> c", "syntax", 'line 2: cannot parse "&b --> c"' },
  { "a[x]&b --> c", "syntax", 'line 2: cannot parse "&b --> c"' },
  { "flow f\na\nend:1", "syntax", 'line 4: cannot parse "end:1"' },
  { "a ==> b", "syntax", 'line 2: cannot parse "==> b"' },
  { "a -.-> b", "syntax", 'line 2: cannot parse "> b"' },
  { "a --- b", "syntax", 'line 2: cannot parse "--- b"' },
  { "a --o b", "syntax", 'line 2: cannot parse "--o b"' },
  { "a -->", "syntax", "line 2: a link has no node after it" },
  { "a b", "syntax", 'line 2: cannot parse "b"' },
  { "a --> end", "syntax", 'line 2: cannot parse "end"' },
  { "a --> flow", "syntax", 'line 2: cannot parse "flow"' },
  { "flow-1 --> a", "syntax", 'line 2: cannot parse "flow-1 --> a"' },
  { "global x\nend", "syntax", 'line 2: cannot parse "global x"' },
  { "connector", "syntax", 'line 2: cannot parse "connector"' },
  { "connector a b[", "syntax", 'line 2: cannot parse "["' },
  { "flow f[]\na\nend", "syntax", 'line 2: cannot parse "[]"' },
  { "a\nend", "syntax", "line 3: `end` without a container" },
  { "a\nflow f\nb", "syntax", "line 3: a container is not closed" },
  { "global\nb", "syntax", "line 2: a `global` block is not closed" },
}

-- Every shape that is drawn, but for the one of an input above.
for _, brackets in ipairs({ "[ ]", "( )", "{ }", "([ ])", "[[ ]]", "[( )]", "(( ))", "{{ }}" }) do
  local opener, closer = brackets:match("^(%S+) (%S+)$")
  ERRORS[#ERRORS + 1] = { ("a%sfirst\nsecond%s"):format(opener, closer), "unsupported", UNQUOTED_LINES }
end

for _, case in ipairs(ERRORS) do
  T["errors"]["for " .. vim.inspect(case[1])] = function()
    eq({ render(case[1]) }, { nil, { kind = case[2], message = case[3] } })
  end
end

T["errors"]["stop at the first link too many"] = function()
  local names = {}
  for index = 1, 1000 do
    names[index] = "n" .. index
  end
  local group = table.concat(names, " & ")
  local _, err = render(group .. " --> x" .. group)
  eq(err, { kind = "too_large", message = "too large to draw (more than 100 edges)" })
end

return T
