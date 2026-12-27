-- The size limits of render(): the defaults the types declare (lua/mermaid_text/types/), the ones a host
-- passes as opts.limits, and the mistakes in them. How each limit is counted, and its message at the
-- default, are in tests/test_layout.lua, tests/test_sequence.lua, tests/test_state.lua, tests/test_block.lua,
-- tests/test_mindmap.lua, tests/test_gitgraph.lua, tests/test_ishikawa.lua, tests/test_packet.lua,
-- tests/test_cynefin.lua, tests/test_railroad.lua, tests/test_pie.lua, tests/test_gantt.lua, tests/test_quadrant.lua,
-- tests/test_xychart.lua, tests/test_radar.lua, tests/test_wardley.lua, tests/test_treemap.lua and tests/test_venn.lua.

local MiniTest = require("mini.test")

local mermaid = require("mermaid_text")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- The limits of every type with their defaults, by name.
local DEFAULTS = {
  flowchart = { nodes = 100, edges = 100, subgraphs = 50 },
  sequence = {
    participants = 30,
    items = 200,
    blocks = 50,
    block_depth = 8,
    rows = 1000,
    activations = 1000,
    columns = 700,
  },
  state = { nodes = 100, edges = 100, subgraphs = 50, notes = 50, node_rows = 100 },
  class = { nodes = 100, edges = 100, subgraphs = 50, notes = 50, node_rows = 100 },
  requirement = { nodes = 100, edges = 100, node_rows = 100 },
  swimlane = { nodes = 100, edges = 100, subgraphs = 50 },
  er = { nodes = 100, edges = 100, subgraphs = 50, node_rows = 100 },
  agentflow = { nodes = 100, edges = 100, subgraphs = 50 },
  c4 = { nodes = 100, edges = 100, subgraphs = 50, node_rows = 100 },
  architecture = { nodes = 100, edges = 100, groups = 50, aligned = 200, node_rows = 100 },
  usecase = { nodes = 100, edges = 100, subgraphs = 50, notes = 50, node_rows = 100 },
  block = { blocks = 100, edges = 100, block_depth = 8, rows = 1000, columns = 700 },
  treeview = { nodes = 500, columns = 700 },
  mindmap = { nodes = 1000, rows = 1000, columns = 700 },
  kanban = { tasks = 200, rows = 1000, columns = 700 },
  gitgraph = { commits = 500, rows = 1000, columns = 700 },
  ishikawa = { nodes = 1000, rows = 1000, columns = 700 },
  packet = { fields = 500, rows = 1000, columns = 700 },
  cynefin = { items = 200, transitions = 100, rows = 1000, columns = 700 },
  timeline = { periods = 200, events = 500, rows = 1000, columns = 700 },
  journey = { tasks = 500, rows = 1000, columns = 700 },
  json = { depth = 20, nodes = 500, text = 80, columns = 700 },
  yaml = { depth = 20, nodes = 500, text = 80, columns = 700 },
  eventmodeling = { frames = 200, links = 400, rows = 1000, columns = 700 },
  railroad = { items = 1000, depth = 30, rows = 1000, columns = 700 },
  zenuml = { participants = 30, items = 200, blocks = 50, block_depth = 20, rows = 1000, columns = 700 },
  pie = { slices = 500, rows = 1000, columns = 700 },
  gantt = { tasks = 500, days = 100000, rows = 1000, columns = 700 },
  quadrant = { points = 500, rows = 1000, columns = 700 },
  xychart = { series = 50, values = 2000, height = 16, rows = 1000, columns = 700 },
  radar = { axes = 200, curves = 50, rows = 1000, columns = 700 },
  wardley = { components = 200, links = 300, notes = 100, rows = 1000, columns = 700 },
  treemap = { nodes = 500, rows = 1000, columns = 700 },
  venn = { regions = 500, texts = 2000, rows = 1000, columns = 700 },
  sankey = { flows = 500, rows = 1000, columns = 700 },
}

T["the defaults"] = MiniTest.new_set()

T["the defaults"]["are declared by the types"] = function()
  local declared = {}
  for _, kind in ipairs(mermaid.TYPES) do
    declared[kind.name] = kind.limits
  end
  eq(declared, DEFAULTS)
end

T["the defaults"]["are the ones the README lists"] = function()
  local listed = {}
  for line in io.lines("README.md") do
    local kind, name, default = line:match("^| `([%w_]+)` | `([%w_]+)` | (%d+) |")
    if kind then
      listed[kind] = listed[kind] or {}
      listed[kind][name] = tonumber(default)
    end
  end
  eq(listed, DEFAULTS)
end

local function participants(count)
  local lines = { "sequenceDiagram" }
  for index = 1, count do
    lines[#lines + 1] = "participant P" .. index
  end
  return table.concat(lines, "\n")
end

local function nodes(count)
  local lines = { "graph TD" }
  for index = 1, count do
    lines[#lines + 1] = "N" .. index
  end
  return table.concat(lines, "\n")
end

-- Three elements in a line.
local ELEMENTS = "requirementDiagram\nelement a {\n}\nelement b {\n}\nelement c {\n}\n"

-- Three relationships of two entities.
local ER_PAIR = "erDiagram\na ||--|| b : x\na ||--|| b : y\na ||--|| b : z"

-- Three relations of two classes.
local CLASS_PAIR = "classDiagram\nA --> B : x\nA --> B : y\nA --> B : z"

-- Three relations of two elements.
local C4_PAIR = "C4Context\nSystem(a, A)\nSystem(b, B)\nRel(a, b, x)\nRel(a, b, y)\nRel(a, b, z)"

T["opts.limits"] = MiniTest.new_set()

-- { type, limit, a diagram that needs `needs` of it, the message when that is too much }
local CASES = {
  { "flowchart", "nodes", nodes(3), 3, "3 nodes, 0 edges" },
  { "flowchart", "nodes", "graph TD\nA -----> B", 3, "links 3 ranks longer than the shortest" },
  { "flowchart", "edges", "graph TD\nA --> B --> C --> D", 3, "more than 2 edges" },
  { "flowchart", "edges", "graph TD\nA --> B\nA -.-> B\nA -->|x| B\nB --> A", 4, "more than 3 edges" },
  { "flowchart", "edges", "graph TD\nA --> A\nA -.-> A", 2, "more than 1 edges" },
  {
    "flowchart",
    "subgraphs",
    "graph TD\nsubgraph S\nA\nend\nsubgraph T\nB\nend",
    2,
    "2 subgraphs",
  },
  { "sequence", "participants", participants(3), 3, "3 participants, 0 messages and notes" },
  { "sequence", "items", "sequenceDiagram\nA->>B: x\nNote over A: y", 2, "2 participants, 2 messages and notes" },
  { "sequence", "blocks", "sequenceDiagram\nopt\nA->>B: x\nend\nopt\nA->>B: x\nend", 2, "2 blocks" },
  { "sequence", "block_depth", "sequenceDiagram\nopt\nopt\nA->>B: x\nend\nend", 2, "blocks nested 2 deep" },
  { "sequence", "rows", "sequenceDiagram\nA->>B: x", 7, "7 rows" },
  { "sequence", "activations", "sequenceDiagram\nA->>B: x\nactivate B\ndeactivate B", 2, "2 activations" },
  { "sequence", "columns", "sequenceDiagram\nA->>B: " .. ("x"):rep(12), 20, "20 columns" },
  { "state", "nodes", "stateDiagram\n[*] --> A\nA --> [*]", 3, "3 nodes, 2 edges" },
  { "state", "edges", "stateDiagram\nA --> B\nB --> A", 2, "more than 1 transitions" },
  {
    "state",
    "subgraphs",
    "stateDiagram\nstate A {\na\n--\nb\n}",
    3,
    "more than 2 composite states and regions",
  },
  { "state", "notes", "stateDiagram\nnote left of A : x\nnote left of A : y", 2, "more than 1 notes" },
  { "state", "node_rows", "stateDiagram\nnote left of A : x<br>y", 2, "2 rows in a note" },
  -- The interface of a lollipop and a note beside no class are nodes too.
  { "class", "nodes", 'classDiagram\nA ()-- B\nnote "x"', 3, "3 nodes, 1 edges" },
  { "class", "nodes", CLASS_PAIR, 3, "links 3 ranks longer than the shortest" },
  { "class", "edges", CLASS_PAIR, 3, "more than 2 relations" },
  { "class", "subgraphs", "classDiagram\nnamespace A.B.C {\nclass X\n}", 3, "more than 2 namespaces" },
  { "class", "notes", 'classDiagram\nnote "x"\nnote for A "y"\nclass A', 2, "more than 1 notes" },
  { "class", "node_rows", "classDiagram\nA : x\nA : y()", 2, "2 rows in a node" },
  { "class", "node_rows", "classDiagram\nclass A <<x>>\n<<y>> A\nA : z", 3, "3 rows in a node" },
  { "class", "node_rows", 'classDiagram\nclass A\nnote for A "x<br>y"', 2, "2 rows in a note" },
  { "class", "node_rows", 'classDiagram\nnote "x\\ny"', 2, "2 rows in a note" },
  { "requirement", "nodes", ELEMENTS, 3, "3 nodes, 0 edges" },
  {
    "requirement",
    "nodes",
    ELEMENTS .. "a - traces -> b\na - copies -> b\nb - traces -> c\nb - copies -> c",
    4,
    "links 4 ranks longer than the shortest",
  },
  { "requirement", "edges", ELEMENTS .. "a - traces -> b\nb - traces -> c", 2, "3 nodes, 2 edges" },
  {
    "requirement",
    "node_rows",
    'requirementDiagram\nelement a {\ntype: "x<br>y"\ndocref: z\n}',
    3,
    "3 rows in a node",
  },
  { "swimlane", "nodes", "swimlane\nsubgraph L\nA\nB\nC\nend", 3, "3 nodes, 0 edges" },
  { "swimlane", "edges", "swimlane\nsubgraph L\nA --> B --> C --> D\nend", 3, "more than 2 edges" },
  -- The empty lane does not count.
  {
    "swimlane",
    "subgraphs",
    "swimlane\nsubgraph L\nsubgraph S\nA\nend\nend\nsubgraph M\nend\nsubgraph N\nB\nend",
    3,
    "3 subgraphs",
  },
  { "er", "nodes", "erDiagram\na\nb\nc", 3, "3 nodes, 0 edges" },
  { "er", "nodes", ER_PAIR, 3, "links 3 ranks longer than the shortest" },
  { "er", "edges", ER_PAIR, 3, "more than 2 edges" },
  { "er", "subgraphs", "erDiagram\nsubgraph s\na\nend\nsubgraph t\nb\nend", 2, "more than 1 subgraphs" },
  { "architecture", "nodes", "architecture\nservice a\nservice b\njunction c", 3, "3 nodes, 0 edges" },
  {
    "architecture",
    "edges",
    "architecture\nservice a\nservice b\na:R -- L:b\na:T -- T:b\na:B -- B:b",
    3,
    "2 nodes, 3 edges",
  },
  { "architecture", "groups", "architecture\ngroup a\ngroup b in a", 2, "2 groups" },
  {
    "architecture",
    "aligned",
    "architecture\nservice a\nservice b\nservice c\nalign row a b\nalign column b c",
    4,
    "4 aligned nodes",
  },
  { "architecture", "node_rows", "architecture\nservice a(server)[1<br>2]", 3, "3 rows in a node" },
  { "er", "node_rows", 'erDiagram\na {\nint x\nint y "1<br>2"\n}', 3, "3 rows in a node" },
  -- The nodes in a collapsed container do not count, its links and the containers in it do.
  { "agentflow", "nodes", "agentflow\nflow f@{ view: collapsed }\na\nb\nend\nc", 2, "2 nodes, 0 edges" },
  { "agentflow", "edges", "agentflow\nflow f@{ view: collapsed }\na --> b --> c\nend", 2, "more than 1 edges" },
  {
    "agentflow",
    "subgraphs",
    "agentflow\nflow f@{ view: collapsed }\nflow g\na\nend\nend",
    2,
    "more than 1 containers",
  },
  -- A boundary that holds nothing is a node, not a subgraph.
  { "c4", "nodes", "C4Context\nSystem(a, A)\nBoundary(b, B) {\n}", 2, "2 nodes, 0 edges" },
  { "c4", "nodes", C4_PAIR, 3, "links 3 ranks longer than the shortest" },
  { "c4", "edges", C4_PAIR, 3, "more than 2 relations" },
  {
    "c4",
    "subgraphs",
    "C4Context\nBoundary(a, A) {\nBoundary(b, B) {\nBoundary(c, C) {\n}\n}\n}",
    2,
    "more than 1 subgraphs",
  },
  { "c4", "node_rows", 'C4Context\nSystem(a, A, "x<br>y")', 4, "4 rows in a node" },
  { "c4", "nodes", 'c4-beta\nperson a "A"\ngroup b "B" {\n}', 2, "2 nodes, 0 edges" },
  { "c4", "edges", 'c4-beta\na --> b\na --- b\na <-- b\nperson a "A"\nperson b "B"', 3, "more than 2 relations" },
  { "c4", "subgraphs", 'c4-beta\ngroup a "A" {\ngroup b "B" {\ngroup c "C" {\n}\n}\n}', 2, "more than 1 subgraphs" },
  { "c4", "node_rows", 'c4-beta\nperson a "A" "x<br>y"', 4, "4 rows in a node" },
  { "usecase", "nodes", "usecase\nactor A\nA --> B", 2, "2 nodes, 1 edges" },
  { "usecase", "nodes", "usecase\nA -- x --> B\nB ----> A", 3, "links 3 ranks longer than the shortest" },
  { "usecase", "edges", "usecase\nA --> B\nA --o B\nA --x B", 3, "more than 2 relations" },
  { "usecase", "subgraphs", "usecase\nsystemBoundary a\nA\nend\nsystemBoundary b\nB\nend", 2, "2 subgraphs" },
  { "usecase", "notes", 'usecase\nA\nnote for A "x"\nnote for A "y"', 2, "2 notes" },
  { "usecase", "node_rows", 'usecase\nA\nnote for A "x<br>y"', 2, "2 rows in a note" },
  -- The space does not count, the block around the others does.
  { "block", "blocks", "block\nblock\na space b\nend", 3, "3 blocks, 0 edges" },
  { "block", "edges", "block\na --> b --> a", 2, "2 blocks, 2 edges" },
  { "block", "block_depth", "block\nblock\nblock\na\nend\nend", 2, "blocks nested 2 deep" },
  { "block", "rows", "block\ncolumns 1\na b", 7, "7 rows" },
  { "block", "columns", "block\na b", 12, "12 columns" },
  { "treeview", "nodes", "treeView\na\n b\n c", 3, "3 nodes" },
  { "treeview", "columns", "treeView\na\n b ## x", 8, "8 columns" },
  { "mindmap", "nodes", "mindmap\na\n b\n c", 3, "3 nodes" },
  { "mindmap", "rows", "mindmap\na\n b\n [c]", 4, "4 rows" },
  { "mindmap", "columns", "mindmap\na\n b", 7, "7 columns" },
  { "kanban", "tasks", "kanban\na\n b\n c\nd\n e", 3, "3 tasks" },
  { "kanban", "rows", "kanban\na\n b\n c", 8, "8 rows" },
  { "kanban", "rows", "---\ntitle: T\n---\nkanban\na\n b", 6, "6 rows" },
  { "kanban", "columns", "kanban\na\nb", 79, "79 columns" },
  { "gitgraph", "commits", "gitGraph\ncommit\ncommit", 2, "2 commits" },
  { "gitgraph", "rows", "gitGraph\ncommit\nbranch b\ncommit", 3, "3 rows" },
  { "gitgraph", "columns", "gitGraph\ncommit\ncommit", 11, "11 columns" },
  { "ishikawa", "nodes", "ishikawa\na\n b\n  c", 3, "3 nodes" },
  { "ishikawa", "rows", "ishikawa\na\n b\n c", 5, "5 rows" },
  { "ishikawa", "columns", "ishikawa\na\n b", 12, "12 columns" },
  { "packet", "fields", 'packet\n0: "a"\n1: "b"', 2, "2 fields" },
  { "packet", "rows", 'packet\n0-95: "a"\n96: "b"', 12, "12 rows" },
  { "packet", "rows", '---\ntitle: T\n---\npacket\n0: "a"', 5, "5 rows" },
  { "packet", "columns", 'packet\n0-31: "a"', 65, "65 columns" },
  { "cynefin", "items", 'cynefin\nclear "a" "b"\ncomplex "c"', 3, "3 items" },
  { "cynefin", "transitions", "cynefin\nclear --> complex\nclear --> complex", 2, "2 transitions" },
  { "cynefin", "rows", "cynefin\ntitle a\nclear --> complex", 12, "12 rows" },
  { "cynefin", "columns", "cynefin", 80, "80 columns" },
  { "pie", "slices", 'pie\n"a": 1\n"b": 2', 2, "2 slices" },
  { "pie", "rows", 'pie title a\n"b": 1\n"c": 1', 3, "3 rows" },
  { "pie", "columns", 'pie\n"a": 1', 80, "80 columns" },
  { "gantt", "tasks", "gantt\na :2024-01-01, 1d\nb :1d", 2, "2 tasks" },
  { "gantt", "days", "gantt\nexcludes sunday\na :2024-01-01, 3d\nb :3d", 7, "7 days" },
  { "gantt", "rows", "gantt\ntitle t\nsection s\na<br>b :done, 2024-01-01, 1d", 8, "8 rows" },
  { "gantt", "columns", "gantt\na :2024-01-01, 1d", 80, "80 columns" },
  { "quadrant", "points", "quadrantChart\na: [0, 0]\nb: [1, 1]", 2, "2 points" },
  { "quadrant", "rows", "quadrantChart\ntitle a\nx-axis b", 41, "41 rows" },
  { "quadrant", "columns", "quadrantChart", 80, "80 columns" },
  { "xychart", "series", "xychart\nbar [1]\nline [1]", 2, "2 series" },
  { "xychart", "values", "xychart\nbar [1, 2]\nline [1, 2]", 4, "4 values" },
  { "xychart", "rows", "xychart\ntitle a\nbar [1]", 19, "19 rows" },
  { "xychart", "columns", "xychart\nbar [1]", 80, "80 columns" },
  { "radar", "axes", "radar\naxis a, b\ncurve c{1, 2}", 2, "2 axes" },
  { "radar", "curves", "radar\naxis a\ncurve b{1}, c{2}", 2, "2 curves" },
  { "radar", "rows", "radar\naxis a, b\ncurve c{1, 2}\ncurve d{1, 2}", 5, "5 rows" },
  { "radar", "columns", "radar\naxis a\ncurve b{1}", 80, "80 columns" },
  { "wardley", "components", "wardley\nanchor a [0, 0]\npipeline a {\ncomponent b [1]\n}", 2, "2 components" },
  { "wardley", "links", "wardley\nanchor a [0, 0]\nanchor b [1, 1]\na -> b\nb -> a", 2, "2 links" },
  { "wardley", "notes", 'wardley\nnote "a" [0, 0]\nannotation 1,[1, 1] "b"', 2, "2 notes" },
  { "wardley", "rows", "wardley\ntitle a", 36, "36 rows" },
  { "wardley", "columns", "wardley", 80, "80 columns" },
  { "treemap", "nodes", 'treemap\n"A"\n  "a": 1\n  "b": 0', 3, "3 nodes" },
  { "treemap", "rows", 'treemap\ntitle a\n"a": 1', 41, "41 rows" },
  { "treemap", "columns", 'treemap\n"a": 1', 80, "80 columns" },
  { "venn", "regions", "venn\nset A\nset B\nunion A,B", 3, "3 regions" },
  { "venn", "texts", "venn\nset A\n text a\n text b", 2, "2 texts" },
  { "venn", "rows", "venn\ntitle a\nset A\n text a\nset B", 5, "5 rows" },
  { "venn", "columns", "venn\nset A", 7, "7 columns" },
  { "venn", "columns", "venn\ntitle abcdefghij\nset A", 11, "11 columns" },
  { "sankey", "flows", "sankey\na,b,1\na,b,2", 2, "2 flows" },
  { "sankey", "rows", "sankey\na,b,1\na,c,1", 7, "7 rows" },
  { "sankey", "columns", "sankey\na,b,1", 80, "80 columns" },
  { "timeline", "periods", "timeline\na\nsection b\nc", 2, "2 periods" },
  { "timeline", "events", "timeline\na : b : c\nd : e", 3, "3 events" },
  { "timeline", "rows", "timeline\ntitle a\nb : c : d\ne", 5, "5 rows" },
  { "timeline", "columns", "timeline\na : b", 9, "9 columns" },
  { "journey", "tasks", "journey\na: 1\nsection b\nc: 2", 2, "2 tasks" },
  { "journey", "rows", "journey\ntitle a\nsection b\nc<br>d: 1\ne: 2", 5, "5 rows" },
  { "journey", "columns", "journey\na: 1: b", 17, "17 columns" },
  { "journey", "columns", "journey\ntitle abcdefghijklmnopqrst\na: 1", 21, "21 columns" },
  { "json", "nodes", "json\n[1, [2]]", 3, "3 nodes" },
  { "json", "columns", 'json\n{"a": 12}', 7, "7 columns" },
  { "yaml", "nodes", "yaml\n- 1\n- [2]", 3, "3 nodes" },
  { "yaml", "columns", "yaml\na: 12", 7, "7 columns" },
  { "eventmodeling", "frames", "eventmodeling tf 1 ui A tf 2 ui B", 2, "2 frames" },
  { "eventmodeling", "links", "eventmodeling tf 1 ui A tf 2 cmd B tf 3 evt C ->> 1 ->> 2", 3, "3 links" },
  { "zenuml", "participants", "zenuml\nA B C", 3, "3 participants, 0 messages and notes" },
  { "zenuml", "items", "zenuml\n// c\nA->B\nx = A.m()", 4, "3 participants, 4 messages and notes" },
  { "zenuml", "blocks", "zenuml\nopt { A->B }\npar { A->B }", 2, "2 blocks" },
  { "zenuml", "block_depth", "zenuml\nA.m() { if(x) { B.n() } }", 2, "blocks nested 2 deep" },
  { "zenuml", "rows", "zenuml\ntitle T\nA->B: x", 8, "8 rows" },
  { "zenuml", "columns", "zenuml\nA->B: " .. ("x"):rep(12), 20, "20 columns" },
  { "zenuml", "columns", "zenuml\ntitle " .. ("x"):rep(20) .. "\nA->B", 20, "20 columns" },
  { "eventmodeling", "rows", "eventmodeling title T\ntf 1 ui A { b }", 7, "7 rows" },
  { "eventmodeling", "columns", "eventmodeling tf 1 evt A", 20, "20 columns" },
  { "railroad", "items", 'railroad-ebnf\na = b "c" ;\nd = ? e ? ;', 3, "3 items" },
  { "railroad", "depth", "railroad-ebnf\na = b?* ;", 2, "nested 2 deep" },
  { "railroad", "depth", "railroad-ebnf\na = ((b)) ;", 2, "nested 2 deep" },
  { "railroad", "items", 'railroad-abnf\na = 2b %x30-39 ;\na =/ "c" ;', 3, "3 items" },
  { "railroad", "items", "railroad-peg\na <- !b [c] . ;", 3, "3 items" },
  { "railroad", "depth", "railroad-abnf\na = [2b] ;", 2, "nested 2 deep" },
  { "railroad", "depth", "railroad-peg\na <- !b* ;", 2, "nested 2 deep" },
  { "railroad", "rows", "railroad-ebnf\ntitle T\na = b* ;\nc = d ;", 10, "10 rows" },
  { "railroad", "columns", 'railroad-ebnf\na = "b" ;', 13, "13 columns" },
  { "railroad", "columns", 'railroad-ebnf\ntitle abcdefghijklmn\na = "b" ;', 14, "14 columns" },
}

for _, case in ipairs(CASES) do
  local kind, name, source, needs, message = case[1], case[2], case[3], case[4], case[5]
  T["opts.limits"][("lowers %s.%s for its call only: %s"):format(kind, name, message)] = function()
    local function with(value)
      return mermaid.render(source, { limits = { [kind] = { [name] = value } } })
    end
    local refused = { nil, { kind = "too_large", message = ("too large to draw (%s)"):format(message) } }
    eq(mermaid.render(source) ~= nil, true)
    eq({ with(needs - 1) }, refused)
    eq(with(needs) ~= nil, true)
    eq({ with(needs - 1) }, refused)
    eq(mermaid.render(source) ~= nil, true)
  end
end

T["opts.limits"]["raises a limit for its call only"] = function()
  local cases = {
    { nodes(101), { flowchart = { nodes = 101 } }, "101 nodes, 0 edges" },
    { participants(31), { sequence = { participants = 31 } }, "31 participants, 0 messages and notes" },
  }
  for _, case in ipairs(cases) do
    local refused = { nil, { kind = "too_large", message = ("too large to draw (%s)"):format(case[3]) } }
    eq({ mermaid.render(case[1]) }, refused)
    eq(mermaid.render(case[1], { limits = case[2] }) ~= nil, true)
    eq({ mermaid.render(case[1]) }, refused)
  end
end

T["opts.limits"]["refuse thousands of nested subgraphs as too large"] = function()
  -- { keyword, statements after them, message }
  for _, case in ipairs({
    { "flowchart TB", "", "too large to draw (20000 subgraphs)" },
    { "flowchart TB", "\nsubgraph t\ns1\nend", "too large to draw (20001 subgraphs)" },
    { "swimlane TB", "", "too large to draw (20000 subgraphs)" },
    { "swimlane TB", "\nsubgraph t\ns1\nend", "too large to draw (20001 subgraphs)" },
    { "erDiagram", "", "too large to draw (more than 50 subgraphs)" },
    { "erDiagram", "\nsubgraph t\ns1\nend", "too large to draw (more than 50 subgraphs)" },
  }) do
    local lines = { case[1] }
    for index = 1, 20000 do
      lines[#lines + 1] = "subgraph s" .. index
    end
    lines[#lines + 1] = "A" .. ("\nend"):rep(20000) .. case[2]
    local _, err = mermaid.render(table.concat(lines, "\n"))
    eq({ case[1], err }, { case[1], { kind = "too_large", message = case[3] } })
  end
end

T["opts.limits"]["refuse thousands of subgraphs named in another one as too large"] = function()
  -- In a time that grows with their number: with its square, these would take most of a minute.
  local lines, names = {}, {}
  for index = 1, 20000 do
    vim.list_extend(lines, { "subgraph s" .. index, "A" .. index, "end" })
    names[index] = "s" .. index
  end
  local subgraphs = table.concat(lines, "\n")
  local outer = "subgraph t\n" .. table.concat(names, "\n") .. "\nend"
  -- The nodes are counted first: with a limit for them that they are under, the subgraphs are too many.
  for _, case in ipairs({
    { 100, "too large to draw (20000 nodes, 0 edges)" },
    { 20000, "too large to draw (20001 subgraphs)" },
  }) do
    for kind, keyword in pairs({ flowchart = "flowchart TB", swimlane = "swimlane TB" }) do
      local source = table.concat({ keyword, subgraphs, outer }, "\n")
      local _, err = mermaid.render(source, { limits = { [kind] = { nodes = case[1] } } })
      eq({ keyword, err }, { keyword, { kind = "too_large", message = case[2] } })
    end
  end
end

T["opts.limits"]["draws many subgraphs side by side when they are raised"] = function()
  -- Putting the frames in line takes about a round for each of them.
  local lines = { "graph TD" }
  for index = 1, 220 do
    vim.list_extend(lines, { "subgraph S" .. index, ("A%d --> B%d"):format(index, index), "end" })
  end
  for index = 1, 219 do
    lines[#lines + 1] = ("A%d --> A%d"):format(index, index + 1)
  end
  local limits = { flowchart = { nodes = 440, edges = 439, subgraphs = 220 } }
  local diagram, err = mermaid.render(table.concat(lines, "\n"), { limits = limits })
  assert(diagram, err and err.message)
end

T["opts.limits"]["leaves the limits it does not name at their defaults"] = function()
  eq({ mermaid.render(nodes(101), { limits = { flowchart = { edges = 500 }, sequence = {} } }) }, {
    nil,
    { kind = "too_large", message = "too large to draw (101 nodes, 0 edges)" },
  })
end

T["opts.limits"]["with an unknown name or a bad value is an error of the caller"] = function()
  local cases = {
    { { flowchart = { nodez = 1 } }, "opts.limits.flowchart.nodez: no such limit" },
    { { flowchart = { rows = 1 } }, "opts.limits.flowchart.rows: no such limit" },
    { { flowchart = { 1 } }, "opts.limits.flowchart.1: no such limit" },
    { { chart = {} }, "opts.limits.chart: no such diagram type" },
    -- A keyword is not the name of the type.
    { { graph = { nodes = 1 } }, "opts.limits.graph: no such diagram type" },
    { { { nodes = 1 } }, "opts.limits.1: no such diagram type" },
    { { flowchart = { nodes = 0 } }, "opts.limits.flowchart.nodes must be a positive integer, not 0" },
    { { flowchart = { nodes = -1 } }, "opts.limits.flowchart.nodes must be a positive integer, not -1" },
    { { sequence = { rows = 1.5 } }, "opts.limits.sequence.rows must be a positive integer, not 1.5" },
    { { sequence = { rows = "10" } }, 'opts.limits.sequence.rows must be a positive integer, not "10"' },
    { { sequence = { rows = false } }, "opts.limits.sequence.rows must be a positive integer, not false" },
    { { sequence = { rows = math.huge } }, "opts.limits.sequence.rows must be a positive integer, not inf" },
    { { flowchart = 100 }, "opts.limits.flowchart must be a table of limits by name" },
    { 100, "opts.limits must be a table of limits by diagram type" },
    { false, "opts.limits must be a table of limits by diagram type" },
  }
  for _, case in ipairs(cases) do
    -- For a bad diagram too, and where the call is: in this file.
    for _, source in ipairs({ "graph TD\nA", "nonsense" }) do
      local ok, err = pcall(function()
        local diagram = mermaid.render(source, { limits = case[1] })
        return diagram
      end)
      eq(ok, false)
      eq(tostring(err):match("^.*test_limits%.lua:%d+: mermaid_text: (.*)$"), case[2])
    end
  end
end

return T
