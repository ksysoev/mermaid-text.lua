-- The errors render() returns (lua/mermaid_text/errors.lua): the kind of each failure, for every diagram
-- type. The wording is in the specs of the parsers and layouts.

local MiniTest = require("mini.test")

local agentflow = require("mermaid_text.agentflow")
local architecture = require("mermaid_text.architecture")
local architecture_layout = require("mermaid_text.architecture_layout")
local block = require("mermaid_text.block")
local block_layout = require("mermaid_text.block_layout")
local c4 = require("mermaid_text.c4")
local c4_beta = require("mermaid_text.c4_beta")
local class = require("mermaid_text.class")
local cynefin = require("mermaid_text.cynefin")
local cynefin_layout = require("mermaid_text.cynefin_layout")
local er = require("mermaid_text.er")
local flowchart = require("mermaid_text.flowchart")
local ishikawa = require("mermaid_text.ishikawa")
local ishikawa_layout = require("mermaid_text.ishikawa_layout")
local json = require("mermaid_text.json")
local json_tree = require("mermaid_text.json_tree")
local kanban = require("mermaid_text.kanban")
local kanban_layout = require("mermaid_text.kanban_layout")
local gantt = require("mermaid_text.gantt")
local gantt_layout = require("mermaid_text.gantt_layout")
local gantt_schedule = require("mermaid_text.gantt_schedule")
local gitgraph = require("mermaid_text.gitgraph")
local gitgraph_layout = require("mermaid_text.gitgraph_layout")
local journey = require("mermaid_text.journey")
local journey_layout = require("mermaid_text.journey_layout")
local eventmodeling = require("mermaid_text.eventmodeling")
local eventmodeling_layout = require("mermaid_text.eventmodeling_layout")
local layout = require("mermaid_text.layout")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local mindmap = require("mermaid_text.mindmap")
local mindmap_layout = require("mermaid_text.mindmap_layout")
local packet = require("mermaid_text.packet")
local packet_layout = require("mermaid_text.packet_layout")
local pie = require("mermaid_text.pie")
local pie_layout = require("mermaid_text.pie_layout")
local quadrant = require("mermaid_text.quadrant")
local quadrant_layout = require("mermaid_text.quadrant_layout")
local xychart = require("mermaid_text.xychart")
local xychart_layout = require("mermaid_text.xychart_layout")
local radar = require("mermaid_text.radar")
local radar_layout = require("mermaid_text.radar_layout")
local wardley = require("mermaid_text.wardley")
local wardley_layout = require("mermaid_text.wardley_layout")
local treemap = require("mermaid_text.treemap")
local treemap_layout = require("mermaid_text.treemap_layout")
local venn = require("mermaid_text.venn")
local venn_layout = require("mermaid_text.venn_layout")
local sankey = require("mermaid_text.sankey")
local sankey_layout = require("mermaid_text.sankey_layout")
local railroad = require("mermaid_text.railroad")
local railroad_abnf = require("mermaid_text.railroad_abnf")
local railroad_ebnf = require("mermaid_text.railroad_ebnf")
local railroad_layout = require("mermaid_text.railroad_layout")
local railroad_peg = require("mermaid_text.railroad_peg")
local requirement = require("mermaid_text.requirement")
local sequence = require("mermaid_text.sequence")
local sequence_layout = require("mermaid_text.sequence_layout")
local treeview = require("mermaid_text.treeview")
local timeline = require("mermaid_text.timeline")
local timeline_layout = require("mermaid_text.timeline_layout")
local usecase = require("mermaid_text.usecase")
local yaml = require("mermaid_text.yaml")
local yaml_reader = require("mermaid_text.yaml_reader")
local zenuml = require("mermaid_text.zenuml")
local zenuml_scanner = require("mermaid_text.zenuml_scanner")

local eq = MiniTest.expect.equality

-- render() with Neovim's measure.
local function render(source)
  return mermaid.render(source, { measure = neovim })
end

-- What a case replaced, put back after it: { table, key, value }.
local replaced = {}

local function replace(module, key, value)
  replaced[#replaced + 1] = { module, key, module[key] }
  module[key] = value
end

local T = MiniTest.new_set({
  hooks = {
    post_case = function()
      for _, each in ipairs(replaced) do
        each[1][each[2]] = each[3]
      end
      replaced = {}
      vim.o.ambiwidth = "single"
    end,
  },
})

-- { name, source, kind }. Mermaid's own parser accepts the `unsupported` ones and rejects the `syntax` ones, but for
-- the diagrams with nothing to draw.
local KINDS = {
  { "a flowchart with an invisible link", "graph TD\nA ~~~ B", "unsupported" },
  { "a subgraph linked to itself", "graph TD\nsubgraph one\na\nend\none --> one", "unsupported" },
  { "a blank label", "graph TD\nA[ ]", "unsupported" },
  { "a quoted label of several lines", 'graph TD\nA["first\nsecond"]', "unsupported" },
  { "an unquoted label of several lines", "graph TD\nA[first\nsecond]", "unsupported" },
  { "an unquoted label that is not closed", "graph TD\nA[first\nsecond", "syntax" },
  { "a quoted label that is not closed", 'graph TD\nA["first\nsecond', "syntax" },
  { "no label", "graph TD\nA[]", "syntax" },
  { "an empty quoted label", 'graph TD\nA[""]', "syntax" },
  { "a blank title", "graph TD\nsubgraph one[ ]\na\nend", "unsupported" },
  { "no title", "graph TD\nsubgraph one[]\na\nend", "syntax" },
  { "a subgraph without a name", "graph TD\nsubgraph\na\nend", "unsupported" },
  { "an empty subgraph", "graph TD\na\nsubgraph one\nend", "unsupported" },
  { "two subgraphs of one name", "graph TD\nsubgraph one\na\nend\nsubgraph one\nb\nend", "unsupported" },
  { "a node, then a subgraph of its name", "graph TD\none[Text]\nsubgraph one\na\nend", "unsupported" },
  { "a subgraph, then a node of its name", "graph TD\nsubgraph one\na\nend\none(Text)", "unsupported" },
  { "a link inside a subgraph to it", "graph TD\nsubgraph one\na\nend\na --> one", "unsupported" },
  { "a link the layout cannot end", "graph TD\nsubgraph S\na\nb\nend\na --> x --> b\nx --> S", "unsupported" },
  { "a flowchart that does not parse", "graph TD\nA -->", "syntax" },
  { "an unknown direction", "graph XX\nA", "syntax" },
  { "a direction by its sign", "graph >\nA --> B", "unsupported" },
  { "a direction by its letter", "graph v\nA --> B", "unsupported" },
  { "the direction BR", "graph BR\nA --> B", "unsupported" },
  { "a link with a head only at its start", "graph TD\nA <--- B", "unsupported" },
  { "a blank text between bars", "graph TD\nA -->| | B", "unsupported" },
  { "no text between bars", "graph TD\nA -->|| B", "syntax" },
  { "a blank quoted text in a link", 'graph TD\nA -- " " --> B', "unsupported" },
  { "no text in a link", "graph TD\nA --  --> B", "syntax" },
  { "a subgraph that is not closed", "graph TD\nsubgraph one\na", "syntax" },
  { "an end without a subgraph", "graph TD\na\nend", "syntax" },
  { "a flowchart without nodes", "graph TD", "syntax" },
  {
    "a flowchart of too many edges",
    "graph TD\nA & B & C & D & E & F & G & H & I & J & K --> a & b & c & d & e & f & g & h & i & j",
    "too_large",
  },
  { "a flowchart of too long links", "graph TD\nA " .. ("-"):rep(200) .. "> B", "too_large" },
  { "a swimlane diagram with a link to a lane", "swimlane\nsubgraph L\na\nend\nb --> L", "unsupported" },
  { "a swimlane diagram without nodes", "swimlane", "unsupported" },
  { "a swimlane diagram that does not parse", "swimlane\nsubgraph L\nA -->\nend", "syntax" },
  { "a swimlane diagram of too long links", "swimlane\nA " .. ("-"):rep(200) .. "> B", "too_large" },
  { "an agentflow with a direction in a container", "agentflow\nflow f\ndirection LR\na\nend", "unsupported" },
  { "an agentflow that does not parse", "agentflow\na ==> b", "syntax" },
  { "an agentflow with a container that is not closed", "agentflow\nflow f\na", "syntax" },
  { "an agentflow without nodes", "agentflow", "syntax" },
  { "an agentflow of too long links", "agentflow\na " .. ("-"):rep(200) .. "> b", "too_large" },
  { "a sequence diagram with a participant box", "sequenceDiagram\nbox Aqua\nA->>B: x\nend", "unsupported" },
  { "a sequence diagram with a half arrow", "sequenceDiagram\nA-|\\B: x", "unsupported" },
  { "a sequence diagram that does not parse", "sequenceDiagram\nA ? B", "syntax" },
  { "a participant with a type", 'sequenceDiagram\nparticipant A@{ "type": "database" }', "unsupported" },
  { "a participant with an alias in its type", 'sequenceDiagram\nparticipant A@{ "alias": "x as y" }', "unsupported" },
  { "a participant with a type of several lines", 'sequenceDiagram\nactor A@{\n"type": "queue"\n}', "unsupported" },
  { "a participant without a name", "sequenceDiagram\nparticipant", "syntax" },
  { "a participant that is not active", "sequenceDiagram\ndeactivate A", "syntax" },
  { "a block that is not closed", "sequenceDiagram\nloop\nA->>B: x", "syntax" },
  { "a sequence diagram without participants", "sequenceDiagram", "syntax" },
  { "a sequence diagram of too many columns", "sequenceDiagram\nA->>B: " .. ("x"):rep(2000), "too_large" },
  { "a sequence diagram of too many rows", "sequenceDiagram\nA->>B: x" .. ("<br>x"):rep(2000), "too_large" },
  { "a state diagram with a history state", "stateDiagram-v2\nA --> [H]", "unsupported" },
  { "a state diagram that does not parse", "stateDiagram-v2\nA -> B", "syntax" },
  { "a composite state that is not closed", "stateDiagram-v2\nstate A {", "syntax" },
  { "a state diagram without states", "stateDiagram", "syntax" },
  { "a state diagram of too many notes", "stateDiagram" .. ("\nnote left of A : x"):rep(51), "too_large" },
  { "a class diagram with a markdown label", 'classDiagram\nclass A["`a`"]', "unsupported" },
  { "a class diagram that does not parse", "classDiagram\nA -> B", "syntax" },
  { "a class that is not closed", "classDiagram\nclass A {", "syntax" },
  { "a namespace that is not closed", "classDiagram\nnamespace N {", "syntax" },
  { "a class diagram without classes", "classDiagram", "syntax" },
  { "a class of too many members", "classDiagram" .. ("\nA : x"):rep(101), "too_large" },
  { "a requirement with a markdown name", 'requirementDiagram\nrequirement "`a`" {\n}', "unsupported" },
  { "a requirement diagram that does not parse", "requirementDiagram\na - b", "syntax" },
  { "a requirement that is not closed", "requirementDiagram\nrequirement a {", "syntax" },
  { "a requirement diagram without boxes", "requirementDiagram", "syntax" },
  {
    "a requirement of too many rows",
    'requirementDiagram\nrequirement a {\ntext: "' .. ("x<br>"):rep(100) .. 'x"\n}',
    "too_large",
  },
  { "a C4 diagram with a markdown name", 'C4Context\nPerson(a, "`a`")', "unsupported" },
  { "a C4 diagram that does not parse", "C4Context\nPerson a", "syntax" },
  { "a boundary that is not closed", "C4Context\nBoundary(a, b) {\nPerson(c, d)", "syntax" },
  { "a C4 diagram without elements", "C4Context", "syntax" },
  { "an element of too many rows", 'C4Context\nPerson(a, b, "' .. ("x<br>"):rep(100) .. 'x")', "too_large" },
  { "a c4-beta diagram with a markdown name", 'c4-beta\nperson a "`a`"', "unsupported" },
  { "a c4-beta diagram that does not parse", "c4-beta\nperson a", "syntax" },
  { "a c4-beta relation to nothing", 'c4-beta\nperson a "A"\na --> b', "syntax" },
  { "a c4-beta id declared twice", 'c4-beta\nperson a "A"\nperson a "A"', "syntax" },
  { "a body that is not closed", 'c4-beta\ngroup a "A" {\nperson b "B"', "syntax" },
  { "a c4-beta diagram without elements", "c4-beta", "syntax" },
  { "a c4-beta element of too many rows", 'c4-beta\nperson a "' .. ("x<br>"):rep(100) .. 'x"', "too_large" },
  { "a use case diagram with a JSON table", "usecase\njson a@{}", "unsupported" },
  { "a use case diagram that does not parse", "usecase\nactor A -> B", "syntax" },
  { "a system boundary that is not closed", "usecase\nsystemBoundary a\nb", "syntax" },
  { "a use case diagram without use cases", "usecase", "syntax" },
  { "a use case diagram of too many notes", "usecase\nA" .. ("\nnote for A x"):rep(51), "too_large" },
  { "a treeView with a markdown name", 'treeView\n"`a`"', "unsupported" },
  { "a treeView that does not parse", 'treeView\n"a" b', "syntax" },
  { "a treeView that skips a level", "treeView\na\n b\n   c", "syntax" },
  { "a treeView without entries", "treeView", "syntax" },
  { "a treeView of too many entries", "treeView" .. ("\na"):rep(501), "too_large" },
  { "a kanban board with a blank text", "kanban\na[ ]", "unsupported" },
  { "a kanban board that does not parse", "kanban\na[b", "syntax" },
  { "a kanban board without columns", "kanban", "syntax" },
  { "a kanban board of too many tasks", "kanban\na" .. ("\n b"):rep(201), "too_large" },
  { "a kanban board of too many columns", "kanban\na\nb\nc\nd\ne\nf\ng\nh", "too_large" },
  { "a timeline with a markdown text", 'timeline\na : "`b`"', "unsupported" },
  { "a timeline that does not parse", "timeline\na :b", "syntax" },
  { "a timeline without periods", "timeline", "syntax" },
  { "a timeline of too many periods", "timeline" .. ("\na"):rep(201), "too_large" },
  { "a JSON diagram that does not parse", "json\n[1,]", "syntax" },
  { "a JSON diagram with a bad statement", "json\na@{ b: c }\n1", "syntax" },
  { "a JSON diagram without a value", "json", "syntax" },
  { "a JSON diagram of too many nodes", "json\n[1" .. (",1"):rep(500) .. "]", "too_large" },
  { "a JSON diagram that is nested too deep", "json\n" .. ("["):rep(257), "too_large" },
  { "a ZenUML diagram that does not parse", "zenuml\nA ) B", "syntax" },
  { "a ZenUML diagram with a block that is not closed", "zenuml\nA.m() {", "syntax" },
  { "a ZenUML diagram without participants", "zenuml", "syntax" },
  { "a ZenUML diagram with a group", "zenuml\ngroup G { A }", "unsupported" },
  { "a ZenUML diagram with a reference", 'zenuml\nref("x", A)', "unsupported" },
  { "a ZenUML diagram with a divider", "zenuml\nA->B\n== x ==", "unsupported" },
  { "a ZenUML diagram of too many messages", "zenuml" .. ("\nA->B"):rep(201), "too_large" },
  { "a ZenUML diagram that is nested too deep", "zenuml\n" .. ("A.m() {"):rep(21), "too_large" },
  { "a YAML diagram that does not parse", "yaml\na: 'b", "syntax" },
  { "a YAML diagram with a bad statement", "yaml\na@{ b: c }\n1", "syntax" },
  { "a YAML diagram without a value", "yaml", "syntax" },
  { "a YAML diagram with a tag", "yaml\na: !b c", "unsupported" },
  { "a YAML diagram with a complex key", "yaml\n? a\n: b", "unsupported" },
  { "a YAML diagram of two documents", "yaml\na\n---\nb", "unsupported" },
  { "a YAML diagram of too many nodes", "yaml" .. ("\n- a"):rep(501), "too_large" },
  { "a YAML diagram that is nested too deep", "yaml\n" .. ("- "):rep(65), "too_large" },
  { "an ER diagram with an empty subgraph", "erDiagram\nsubgraph a\nend", "unsupported" },
  { "a subgraph of an ER diagram that is not closed", "erDiagram\nsubgraph a\nb", "syntax" },
  { "an ER diagram that does not parse", "erDiagram\na ||-- b", "syntax" },
  { "an entity that is not closed", "erDiagram\na {", "syntax" },
  { "an ER diagram without entities", "erDiagram", "syntax" },
  { "a block diagram with a shape that is not drawn", 'block\na>"x"]', "unsupported" },
  {
    "a block diagram without a path for a link",
    'block\na(("x"))' .. ("\na --> a"):rep(5),
    "unsupported",
  },
  {
    "a block diagram with too many links between two blocks",
    "block\ncolumns 3\na b c d e f g h i" .. ("\na --> e"):rep(100),
    "too_large",
  },
  { "a block diagram that does not parse", "block\na - b", "syntax" },
  { "a block that is not closed", "block\nblock:a\nb", "syntax" },
  { "a block diagram without blocks", "block", "syntax" },
  { "a block diagram of too many columns", "block\nspace:1000 a", "too_large" },
  { "a mindmap that does not parse", "mindmap\na{b}", "syntax" },
  { "a mindmap with two roots", "mindmap\na\nb", "syntax" },
  { "a mindmap without nodes", "mindmap", "syntax" },
  { "a mindmap of too many rows", "mindmap\na" .. ("\n b"):rep(999) .. "\n c<br>d", "too_large" },
  { "a git graph that does not parse", "gitGraph\ncommit x", "syntax" },
  { "a git graph with an unknown branch", "gitGraph\ncheckout b", "syntax" },
  {
    "a git graph with another main branch",
    "%%{init: {'mainBranchName': 'b'}}%%\ngitGraph\ncheckout b",
    "unsupported",
  },
  { "a git graph of too many commits", "gitGraph" .. ("\ncommit"):rep(501), "too_large" },
  { "an Ishikawa diagram that does not parse", "ishikawa\na\nishikawa b", "syntax" },
  { "an Ishikawa diagram without an effect", "ishikawa", "syntax" },
  { "an Ishikawa diagram of too many columns", "ishikawa\na" .. ("\n b"):rep(999), "too_large" },
  { "a packet that does not parse", "packet\n0-15 a", "syntax" },
  { "a packet with a gap", 'packet\n0: "a"\n2: "b"', "syntax" },
  { "a packet without fields", "packet", "syntax" },
  { "a packet of too many fields", "packet" .. ('\n+1: "a"'):rep(501), "too_large" },
  { "a packet of too many rows", 'packet\n+99999: "a"', "too_large" },
  { "a cynefin diagram that does not parse", "cynefin\ncomplex a", "syntax" },
  { "a cynefin diagram with a block of YAML in it", "cynefin\n---\na: b\n---\nclear", "unsupported" },
  { "a cynefin diagram with an item of no domain", 'cynefin\n"a"', "syntax" },
  { "a cynefin diagram of too many items", "cynefin\nclear" .. (' "a"'):rep(201), "too_large" },
  { "a cynefin diagram of too many transitions", "cynefin" .. ("\nclear --> complex"):rep(101), "too_large" },
  { "a cynefin diagram of too many rows", 'cynefin\nclear "' .. ("a "):rep(20000) .. '"', "too_large" },
  { "a pie chart that does not parse", "pie\na: 1", "syntax" },
  { "a pie chart with a value of zero", 'pie\n"a": 0', "syntax" },
  { "a pie chart with a negative value", 'pie\n"a": -1', "syntax" },
  { "a pie chart without slices", "pie", "syntax" },
  { "a pie chart with a block of YAML in it", 'pie\n---\na: b\n---\n"a": 1', "unsupported" },
  { "a pie chart with a value too large for a number", 'pie\n"a": ' .. ("9"):rep(400), "too_large" },
  { "a pie chart of too many rows", "pie\ntitle " .. ("a "):rep(40000) .. '\n"a": 1', "too_large" },
  { "a gantt chart that does not parse", "gantt\na", "syntax" },
  { "a gantt chart with a date that does not match its format", "gantt\na :1.1.2024, 1d", "syntax" },
  { "a gantt chart with an unknown id", "gantt\na :after b, 1d", "syntax" },
  { "a gantt chart without tasks", "gantt", "syntax" },
  { "a gantt chart with a vertical marker", "gantt\na :vert, 2024-01-01, 1d", "unsupported" },
  { "a gantt chart with timestamps", "gantt\ndateFormat X\na :0, 1d", "unsupported" },
  { "a gantt chart of too many tasks", "gantt\na :2024-01-01, 1d" .. ("\nb :1d"):rep(500), "too_large" },
  { "a gantt chart of too many days", "gantt\nexcludes sunday\na :2024-01-01, 150y\nb :150y", "too_large" },
  { "a gantt chart of too many rows", "gantt\na :2024-01-01, 1d\ntitle " .. ("a "):rep(80000), "too_large" },
  { "a quadrant chart that does not parse", "quadrantChart\na", "syntax" },
  { "a quadrant chart with a point outside", "quadrantChart\na: [0, 2]", "syntax" },
  { "a quadrant chart of too many points", "quadrantChart" .. ("\na: [0, 0]"):rep(501), "too_large" },
  { "a quadrant chart of too many rows", "quadrantChart\ntitle " .. ("a "):rep(40000), "too_large" },
  { "an XY chart that does not parse", "xychart\nbar [a]", "syntax" },
  { "an XY chart without bars or lines", "xychart", "syntax" },
  { "an XY chart with a label of a point", 'xychart\nline [1 "a"]', "unsupported" },
  { "an XY chart with bars and a line of another length", "xychart\nbar [1]\nline [1, 2]", "unsupported" },
  { "an XY chart with a value too large for a number", "xychart\nbar [" .. ("9"):rep(400) .. "]", "too_large" },
  { "an XY chart of too many series", "xychart" .. ("\nbar [1]"):rep(51), "too_large" },
  { "a radar chart that does not parse", "radar\naxis 1", "syntax" },
  { "a radar chart with a curve of too few values", "radar\naxis a, b\ncurve c{1}", "syntax" },
  { "a radar chart without curves", "radar\naxis a", "syntax" },
  { "a radar chart with a block of YAML in it", "radar\n---\na: b\n---\naxis a\ncurve c{1}", "unsupported" },
  {
    "a radar chart with a value too large for a number",
    "radar\naxis a\ncurve b{" .. ("9"):rep(400) .. "}",
    "too_large",
  },
  { "a radar chart of too many axes", "radar" .. ("\naxis a"):rep(201) .. "\ncurve b{a: 1}", "too_large" },
  { "a Venn diagram that does not parse", "venn\nset 1", "syntax" },
  { "a Venn diagram with a union of an unknown set", "venn\nset A\nunion A,B", "syntax" },
  { "a Venn diagram without sets", "venn\ntitle a", "syntax" },
  { "a Venn diagram of too many texts", "venn\nset A" .. ("\n text a"):rep(2001), "too_large" },
  { "an XY chart with more categories than fit", "xychart\nx-axis [" .. ("a, "):rep(40) .. "a]\nbar [1]", "too_large" },
  { "a wardley map that does not parse", "wardley\na", "syntax" },
  { "a wardley map with a component outside", "wardley\ncomponent a [0.1, 200]", "syntax" },
  { "a wardley map with a pipeline of no component", "wardley\npipeline a {\ncomponent b [0.1]\n}", "syntax" },
  { "a wardley map with an accelerator", "wardley\naccelerator a [0.1, 0.1]", "unsupported" },
  {
    "a wardley map of too many links",
    "wardley\ncomponent a [0, 0]\ncomponent b [1, 1]\na -> b; " .. table.concat(vim.fn.range(301), "\na -> b; "),
    "too_large",
  },
  { "a wardley map of too many rows", "wardley\ntitle " .. ("a "):rep(40000), "too_large" },
  { "a treemap that does not parse", "treemap\na", "syntax" },
  { "a treemap with a negative value", 'treemap\n"a": -1', "syntax" },
  { "a treemap of too many nodes", "treemap" .. ('\n"a": 1'):rep(501), "too_large" },
  { "a treemap of too many rows", 'treemap\n"a": 1\ntitle ' .. ("a "):rep(40000), "too_large" },
  { "a sankey diagram that does not parse", "sankey\na,b", "syntax" },
  { "a sankey diagram with a value that is no number", "sankey\na,b,c", "syntax" },
  { "a sankey diagram without flows", "sankey", "syntax" },
  { "a sankey diagram with a block of YAML in it", "sankey\n---\na: b\n---\na,b,1", "unsupported" },
  { "a sankey diagram with a value too large for a number", "sankey\na,b,1e999", "too_large" },
  { "a sankey diagram of too many flows", "sankey" .. ("\na,b,1"):rep(501), "too_large" },
  { "a journey with a markdown title", 'journey\ntitle "`a`"\nb: 1', "unsupported" },
  { "a journey with a score over 5", "journey\na: 6: b", "syntax" },
  { "a journey without tasks", "journey", "syntax" },
  { "a journey of too many tasks", "journey" .. ("\na: 1"):rep(501), "too_large" },
  { "an event model with a frame from itself", "eventmodeling\ntf 1 ui A ->> 1", "unsupported" },
  { "an event model that does not parse", "eventmodeling\ntf 1 A", "syntax" },
  { "an event model without frames", "eventmodeling", "syntax" },
  {
    "an event model of too many rows",
    "eventmodeling" .. ("\ndata A {\n%s}\ntf 1 ui A [[A]]"):format(("a\n"):rep(999)),
    "too_large",
  },
  { "a prose value in a railroad diagram", "railroad-abnf\na = <b> ;", "unsupported" },
  { "an ABNF rule without its `;`", "railroad-abnf\na = b ; c", "syntax" },
  { "a PEG class that is not closed", "railroad-peg\na <- [b ;", "syntax" },
  { "a rule without its `;`", "railroad-ebnf\na = b", "syntax" },
  { "a railroad diagram without rules", "railroad", "syntax" },
  { "a railroad diagram of too many columns", "railroad-ebnf\na = " .. ("b "):rep(200) .. ";", "too_large" },
  { "an entity of too many attributes", "erDiagram\na {\n" .. ("int x\n"):rep(101) .. "}", "too_large" },
  { "an architecture diagram with a markdown title", 'architecture\nservice a["`b`"]', "unsupported" },
  { "an architecture diagram that does not parse", "architecture\nservice a b", "syntax" },
  { "an edge to a service that is not declared", "architecture\nservice a\na:R -- L:b", "syntax" },
  { "an architecture diagram without services", "architecture", "syntax" },
  { "a service of too many rows", "architecture\nservice a[" .. ("x<br>"):rep(100) .. "x]", "too_large" },
}

T["kind"] = MiniTest.new_set()

for _, case in ipairs(KINDS) do
  T["kind"]["of " .. case[1]] = function()
    local diagram, err = render(case[2])
    assert(err, "no error")
    eq({ diagram, err.kind, err.detail }, { nil, case[3], nil })
    eq({ type(err.message), err.message ~= "" }, { "string", true })
  end
end

T["kind"]["is glyph_width while box characters take two cells"] = function()
  local expected = { nil, { kind = "glyph_width", message = "needs single-width box characters" } }
  for _, source in ipairs({ "graph TD\nA --> B", "sequenceDiagram\nA->>B: x" }) do
    eq(render(source) ~= nil, true)
    vim.o.ambiwidth = "double"
    eq({ render(source) }, expected)
    vim.o.ambiwidth = "single"
  end
end

T["internal"] = MiniTest.new_set()

-- What throws: { name, module, function, source }.
local THROWS = {
  { "the flowchart parser", flowchart, "parse", "graph TD\nA --> B" },
  { "the flowchart layout", layout, "draw", "graph TD\nA --> B" },
  { "the sequence parser", sequence, "parse", "sequenceDiagram\nA->>B: x" },
  { "the agentflow parser", agentflow, "parse", "agentflow\na --> b" },
  { "the requirement parser", requirement, "parse", "requirementDiagram\nelement a {\n}" },
  { "the class parser", class, "parse", "classDiagram\nclass A" },
  { "the C4 parser", c4, "parse", "C4Context\nPerson(a, b)" },
  { "the c4-beta parser", c4_beta, "parse", 'c4-beta\nperson a "A"' },
  { "the use case parser", usecase, "parse", "usecase\nactor A" },
  { "the treeView parser", treeview, "parse", "treeView\na" },
  { "the kanban parser", kanban, "parse", "kanban\na" },
  { "the kanban layout", kanban_layout, "draw", "kanban\na" },
  { "the timeline parser", timeline, "parse", "timeline\na" },
  { "the timeline layout", timeline_layout, "draw", "timeline\na" },
  { "the JSON parser", json, "parse", "json\n1" },
  { "the entries of a JSON diagram", json_tree, "entries", "json\n1" },
  { "the ZenUML parser", zenuml, "parse", "zenuml\nA->B" },
  { "the ZenUML scanner", zenuml_scanner, "scan", "zenuml\nA->B" },
  { "the YAML parser", yaml, "parse", "yaml\n1" },
  { "the YAML reader", yaml_reader, "read", "yaml\n1" },
  { "the ER parser", er, "parse", "erDiagram\na" },
  { "the architecture parser", architecture, "parse", "architecture\nservice a" },
  { "the architecture layout", architecture_layout, "draw", "architecture\nservice a" },
  { "the block parser", block, "parse", "block\na" },
  { "the block layout", block_layout, "draw", "block\na" },
  { "the mindmap parser", mindmap, "parse", "mindmap\na" },
  { "the mindmap layout", mindmap_layout, "draw", "mindmap\na" },
  { "the git graph parser", gitgraph, "parse", "gitGraph\ncommit" },
  { "the git graph layout", gitgraph_layout, "draw", "gitGraph\ncommit" },
  { "the Ishikawa parser", ishikawa, "parse", "ishikawa\na" },
  { "the Ishikawa layout", ishikawa_layout, "draw", "ishikawa\na" },
  { "the packet parser", packet, "parse", 'packet\n0: "a"' },
  { "the packet layout", packet_layout, "draw", 'packet\n0: "a"' },
  { "the cynefin parser", cynefin, "parse", "cynefin" },
  { "the cynefin layout", cynefin_layout, "draw", "cynefin" },
  { "the pie parser", pie, "parse", 'pie\n"a": 1' },
  { "the pie layout", pie_layout, "draw", 'pie\n"a": 1' },
  { "the gantt parser", gantt, "parse", "gantt\na :2024-01-01, 1d" },
  { "the gantt schedule", gantt_schedule, "spans", "gantt\na :2024-01-01, 1d" },
  { "the gantt layout", gantt_layout, "draw", "gantt\na :2024-01-01, 1d" },
  { "the quadrant parser", quadrant, "parse", "quadrantChart" },
  { "the quadrant layout", quadrant_layout, "draw", "quadrantChart" },
  { "the XY chart parser", xychart, "parse", "xychart\nbar [1]" },
  { "the XY chart layout", xychart_layout, "draw", "xychart\nbar [1]" },
  { "the radar parser", radar, "parse", "radar\naxis a\ncurve b{1}" },
  { "the radar layout", radar_layout, "draw", "radar\naxis a\ncurve b{1}" },
  { "the wardley parser", wardley, "parse", "wardley" },
  { "the wardley layout", wardley_layout, "draw", "wardley" },
  { "the treemap parser", treemap, "parse", "treemap" },
  { "the treemap layout", treemap_layout, "draw", 'treemap\n"a": 1' },
  { "the Venn parser", venn, "parse", "venn\nset A" },
  { "the Venn layout", venn_layout, "draw", "venn\nset A" },
  { "the sankey parser", sankey, "parse", "sankey\na,b,1" },
  { "the sankey layout", sankey_layout, "draw", "sankey\na,b,1" },
  { "the journey parser", journey, "parse", "journey\na: 1" },
  { "the journey layout", journey_layout, "draw", "journey\na: 1" },
  { "the event modeling parser", eventmodeling, "parse", "eventmodeling\ntf 1 ui A" },
  { "the event modeling layout", eventmodeling_layout, "draw", "eventmodeling\ntf 1 ui A" },
  { "the railroad parser", railroad, "parse", 'railroad\na = terminal("b") ;' },
  { "the EBNF parser", railroad_ebnf, "parse", "railroad-ebnf\na = b ;" },
  { "the ABNF parser", railroad_abnf, "parse", "railroad-abnf\na = b ;" },
  { "the PEG parser", railroad_peg, "parse", "railroad-peg\na <- b ;" },
  { "the railroad layout", railroad_layout, "draw", "railroad-ebnf\na = b ;" },
  { "the sequence layout", sequence_layout, "draw", "sequenceDiagram\nA->>B: x" },
}

for _, case in ipairs(THROWS) do
  T["internal"]["has the error thrown by " .. case[1]] = function()
    replace(case[2], case[3], function()
      error("made to fail")
    end)
    local diagram, err = render(case[4])
    assert(err, "no error")
    eq({ diagram, err.kind, err.message }, { nil, "internal", "cannot draw the diagram" })
    -- With the place it was thrown at, and the traceback from there.
    eq(err.detail:match("test_errors%.lua:%d+: made to fail\n") ~= nil, true)
    eq(err.detail:match("stack traceback:.*test_errors%.lua:%d+.*init%.lua:%d+") ~= nil, true)
  end
end

T["internal"]["has the function that failed in its traceback"] = function()
  -- Not through error(), which is a function of its own in the traceback.
  replace(layout, "draw", assert(loadstring("local graph\nreturn graph.nodes", "@broken.lua")))
  local _, err = render("graph TD\nA --> B")
  assert(err, "no error")
  eq(err.detail:match("^broken%.lua:2: attempt to index") ~= nil, true)
  eq(err.detail:match("stack traceback:.*broken%.lua:2") ~= nil, true)
end

T["internal"]["has an error thrown after the layout, or one that is no string"] = function()
  replace(layout, "draw", function()
    return {
      chunks = function()
        -- selene: allow(incorrect_standard_library_use)
        error({ code = 1 })
      end,
    }
  end)
  local diagram, err = render("graph TD\nA --> B")
  assert(err, "no error")
  eq({ diagram, err.kind, err.message }, { nil, "internal", "cannot draw the diagram" })
  eq(err.detail:match("^table: .*stack traceback:") ~= nil, true)
end

T["internal"]["is a layout that gives neither a drawing nor an error"] = function()
  replace(layout, "draw", function() end)
  local expected =
    { kind = "internal", message = "cannot draw the diagram", detail = "flowchart: no drawing and no error" }
  eq({ render("graph TD\nA --> B") }, { nil, expected })
end

T["dispatcher"] = MiniTest.new_set()

-- { name, source, kind, message }
local UNTYPED = {
  { "an empty source", "", "syntax", "the diagram is empty" },
  { "a blank source", " \n\t\n\194\160", "syntax", "the diagram is empty" },
  { "a source of only comments", "%% one\n\n  %% two", "syntax", "the diagram is empty" },
  { "an unknown first word", "\nfoo bar", "unsupported", '"foo" is not supported' },
  { "a word of no type after a comment", "%% x\nchart\na,b,1", "unsupported", '"chart" is not supported' },
  { "a long first word", ("x"):rep(30), "unsupported", '"' .. ("x"):rep(20) .. '…" is not supported' },
  { "a word with an alias's end", "foo-beta TD", "unsupported", '"foo-beta" is not supported' },
  {
    "front matter that is not closed",
    "\n---\ntitle: T\ngraph TD",
    "syntax",
    "line 2: the front matter is not closed",
  },
  { "front matter alone", "---\ntitle: T\n---", "syntax", "the diagram is empty" },
  { "a description that is not closed", "graph TD\nA\naccDescr {\nB", "syntax", "line 3: `accDescr` is not closed" },
  { "a source that starts with `;`", "\n; graph TD", "syntax", 'line 2: cannot parse "; graph TD"' },
}

for _, case in ipairs(UNTYPED) do
  T["dispatcher"]["refuses " .. case[1] .. " without a parser"] = function()
    for _, parser in ipairs({
      flowchart,
      sequence,
      class,
      requirement,
      er,
      agentflow,
      architecture,
      block,
      mindmap,
      gitgraph,
      ishikawa,
      packet,
      cynefin,
      pie,
      gantt,
      quadrant,
      xychart,
      radar,
      wardley,
      treemap,
      venn,
      sankey,
      journey,
      eventmodeling,
      railroad,
      railroad_abnf,
      railroad_ebnf,
      railroad_peg,
    }) do
      replace(parser, "parse", function()
        error("called")
      end)
    end
    eq({ render(case[2]) }, { nil, { kind = case[3], message = case[4] } })
  end
end

return T
