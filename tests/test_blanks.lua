-- White space as JavaScript's `\s` has it (lua/mermaid_text/blanks.lua), in every diagram type: the types whose grammar
-- in Mermaid has all of it between words, and the others, which take only what they know.

local MiniTest = require("mini.test")

local Blanks = require("mermaid_text.blanks")
local Source = require("mermaid_text.source")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local util = require("mermaid_text.util")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- The characters, by their names.
local CODES = { 0x00A0, 0x1680, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF }
for code = 0x2000, 0x200A do
  CODES[#CODES + 1] = code
end
table.sort(CODES)

-- { name, character }
local WIDE = vim.tbl_map(function(code)
  return { ("U+%04X"):format(code), util.utf8_char(code) }
end, CODES)

-- With those of ASCII but the line feed, which ends a line.
local ALL = vim.list_extend({ { "tab", "\t" }, { "VT", "\v" }, { "FF", "\f" }, { "CR", "\r" } }, WIDE)

local NBSP, EM_SPACE, IDEOGRAPHIC, BOM = "\194\160", "\226\128\131", "\227\128\128", "\239\187\191"

local function render(source)
  return mermaid.render(source, { measure = neovim })
end

-- The lines of the drawing, or the message of the error.
local function drawn(source)
  local diagram, err = render(source)
  return diagram and diagram.lines or assert(err).message
end

-- The message of the error.
local function refusal(source)
  local diagram, err = render(source)
  eq({ source, diagram }, { source })
  return assert(err).message
end

local function draw(source)
  local diagram, err = render(source)
  return assert(diagram, err and err.message .. "\n" .. source).lines
end

-- What `drawn()` gives, an error without what it quotes.
local function without_source(lines)
  return type(lines) == "string" and lines:gsub('cannot parse ".*', "cannot parse") or lines
end

-- `source` with `blank` for each `·`.
local function fill(source, blank)
  return (source:gsub("·", (blank:gsub("%%", "%%%%"))))
end

T["blanks"] = MiniTest.new_set()

T["blanks"]["knows every character of the definition, and no other"] = function()
  for _, char in ipairs(ALL) do
    eq({ char[1], Blanks.after("a" .. char[2] .. "b", 2) }, { char[1], 2 + #char[2] })
  end
  -- Around the ranges, U+0085, U+180E and U+200B, and a character that has the bytes of a blank in it.
  for _, code in ipairs({ 0x85, 0x9F, 0xA1, 0x167F, 0x1681, 0x180E, 0x1FFF, 0x200B, 0x2027, 0x202A, 0x202E, 0x2030 }) do
    eq({ code, Blanks.after(util.utf8_char(code), 1) }, { code })
  end
  for _, code in ipairs({ 0x205E, 0x2060, 0x201C, 0x2013, 0x20AC, 0x2FFF, 0x3001, 0xFEFE, 0xFF00, 0x1F916, 0xE0 }) do
    eq({ code, Blanks.after(util.utf8_char(code), 1) }, { code })
  end
  eq(Blanks.after("a", 2), nil)
end

T["blanks"]["masks them without moving a character, and spaces them one for one"] = function()
  for _, char in ipairs(WIDE) do
    local text = "ä" .. char[2] .. "“b”" .. char[2] .. char[2] .. "あ"
    local blank = (" "):rep(#char[2])
    eq(Blanks.mask(text), "ä" .. blank .. "“b”" .. blank .. blank .. "あ")
    eq(Blanks.spaced(text), "ä “b”  あ")
  end
  eq(Blanks.spaced("a\tb\r c"), "a b  c")
  eq(Blanks.mask("a \t\n“–€"), "a \t\n“–€")
  -- Bytes that are no UTF-8 stay.
  eq(Blanks.mask("\226\194\160\226\128"), "\226  \226\128")
end

-- { text, pos, in_line, position after, count }
local SKIPS = {
  { "", 1, false, 1, 0 },
  { "a", 1, false, 1, 0 },
  { "a", 5, false, 5, 0 },
  { " \t" .. NBSP .. IDEOGRAPHIC .. " \na", 1, false, 10, 6 },
  { " \t" .. NBSP .. IDEOGRAPHIC .. " \na", 1, true, 9, 5 },
  { "a" .. BOM .. EM_SPACE, 2, false, 8, 2 },
  { NBSP .. "“", 1, false, 3, 1 },
}

T["blanks"]["skips them and counts them in characters"] = function()
  for _, case in ipairs(SKIPS) do
    eq({ case, Blanks.skip(case[1], case[2], case[3]) }, { case, case[4], case[5] })
  end
end

-- { text, stripped, indent }
local STRIPS = {
  { "", "", 0 },
  { "a", "a", 0 },
  { "“a”", "“a”", 0 },
  { NBSP, "", 1 },
  { EM_SPACE .. " " .. NBSP, "", 3 },
  { "\t" .. IDEOGRAPHIC .. "a" .. EM_SPACE .. "b" .. NBSP .. "\n" .. BOM, "a" .. EM_SPACE .. "b", 2 },
}

T["blanks"]["strips them and counts those before a text"] = function()
  for _, case in ipairs(STRIPS) do
    eq({ case[1], Blanks.strip(case[1]) }, { case[1], case[2], case[3] })
  end
end

-- The types with all the white space, by their names: sources in which a `·` stands for a blank of the syntax, and one in
-- which it is a character of labels.
---@type table<string, { sources: string[], label: string }>
local LISTED = {
  flowchart = {
    sources = {
      "·flowchart·LR·;·A·-->·B·;·A·-->·C·\n·A·-.->·D[d]·",
      "graph·TD\n·A[a]·&·B(b)·-->·|yes|·C{c}·--·no·-->·D·==·on·==>·E·-.·off·.->·F\n·A:::x·--o·G·x--x·H·<-->·I",
      'flowchart\n·subgraph·one·["One"]·\n·A·\n·end·\n·subgraph·two·;·B·;·end·;·one·-->·two\n·subgraph·"three"·\nC\nend',
      "flowchart\nA·-->·B\n·classDef·x·fill:#f00\n·class·A·x\n·style·B·fill:#f00,·stroke:#333\n·style·C·fill:#f00\n"
        .. '·linkStyle·0·stroke:red\n·click·A·"https://a.b"·\n·%%·a comment·\n·accTitle·:·x\n·accDescr·{\nx\n·}·\nA·-->·A',
      "%%{init: {}}%%·flowchart·BT·%%·x\nA·-->·B·%%·y·\n·%%{init: {}}%%·C·-->·B",
      "flowchart·LR\n·subgraph·a·\n·direction·LR·;·\nA·-->·B\n·subgraph·b\n·direction·LR·\nC\n·end\n·end·\n·C·-->·D",
      'flowchart\n·subgraph·"one two"·[T]·\n·a:b·--o·c#d·&·x-y·\n·end·',
      "flowchart·LR\n·subgraph·a·\n·direction·TB·;·\nA·-->·B\n·end·\n·C·-->·a·",
      "flowchart·LR·%%{init:\n·{}}%%·\nA·-->·%%{x\n·}%%·B·%%{y\n}%%·\n·B·%%{z\n}%%·%%·a comment\n·C·-->·A",
    },
    label = 'flowchart\nA["a·b"] -->|c·d| B(e·f)\nB -- g·h --> C\nsubgraph s [i·j]\nD\nend\nsubgraph k·l\nE\nend',
  },
  swimlane = {
    sources = {
      "·swimlane·LR·\n·subgraph·one·[One]·\n·A[a]·-->·B·\n·end·\n·subgraph·two·;·C·;·end·\n·B·-->|x|·C·",
      "swimlane-beta·TD\nsubgraph·a\nA·--·yes·-->·B\nend\n·style·A·fill:#f00\n",
      "swimlane·LR\n·subgraph·a\n·direction·LR·\n·A·-->·%%{x\n·}%%·B·\n·end·",
    },
    label = "swimlane\nsubgraph a·b\nA[c·d] -->|e·f| B\nend",
  },
  agentflow = {
    sources = {
      "·agentflow·LR·;·A·-->·B·;·A·--x·C·\n·A·-.-·D[/d/]·&·E{{e}}·",
      "agentflow\n·flow·one·[One]·\n·A·-->|x|·B·--·no·-->·C\n·end·\n·flow·two\nD\nend\n·one·-->·two\n·global·\n·G·\n·end\n"
        .. "·connector·c·[C]·\n·style·A·fill:#f00\n·A·e@·-->·B·%%·x",
      -- In metadata only the blanks of ASCII count.
      'agentflow\n·A·@{ shape : tool, label : "The a" }·-->·B·@{ "shape": decision }·\n'
        .. "·C@{\n  shape: action \n  label: 'c' # x\n }·-->·A\n·flow·f·@{ view: collapsed }·\n·D·\n·end·",
      "agentflow·BT\n·C@{\n  label: | \n   one \n   two \n  shape: tool\n}",
      -- Directions that change nothing.
      "agentflow·LR\n·flow·f·\n·direction·LR·;·\n·A·-->·B\n·end·\n·flow·g·\n·direction·TB·\n·C\n·end\n·C·-->·A",
      -- Directives of several lines in a statement.
      "agentflow·LR\n·A·%%{init:\n·{}}%%·-->·%%{x\n}%%·B·\n·C",
    },
    label = 'agentflow\nA[a·b] -->|c·d| B[/e·f/]\nB -- g·h --> C@{ label: "i·j" }\nflow k [m·n]\nD\nend\nconnector o·p',
  },
  sequence = {
    sources = {
      "·sequenceDiagram·\n·participant·A·as·Alice·\n·actor·B·\n·A·->>·+·B·:·hi·\n·B·-->>·-·A·:·yo·;·A·-x·B·:·x",
      "sequenceDiagram\n·Alice Smith·->>·B:·x\n·participant·Alice·Smith·\n·Note·over·Alice·Smith·,·B·:·n\n"
        .. "·Note·left·of·B·:·m·\n·note·right·of·B·:·o·\n·activate·Alice·Smith·\n·deactivate·Alice·Smith·",
      "sequenceDiagram\n·autonumber·10·5·\n·loop·often·\n·alt·one·\n·A->>B:x\n·else·two·\n·A->>B:·wrap:·y\n·end·\n·end·\n"
        .. "·autonumber·off·\n·par·a·\n·A->>B:x\n·and·b·\n·A->>B:x\n·end·\n·critical·c\n·option·d\n·end·\n·opt·e\n·end\n·break·f\n·end",
      "sequenceDiagram\n·link·A·:·Docs @ https://a.b\n·A->>B:·x·#·a comment\n·%%·x",
    },
    label = "sequenceDiagram\nparticipant A as a·b\nA->>B: c·d\nNote over A: e·f\nloop g·h\nA->>B: i\nend",
  },
  state = {
    sources = {
      "stateDiagram-v2\n·note·right·of·A·\n·one·\n·\n·%% x\n·two·\n·end·note·",
      '·stateDiagram-v2·\n·direction·LR·\n·[*]·-->·A·\n·A·-->·B·:·go·\n·B·-->·[*]·\n·state·"The c"·as·C·\n·C·:·more·',
      "stateDiagram\n·state·A·{·\n·[*]·-->·B·\n·--·\n·[*]·-->·C·\n·}·\n·state·D·<<choice>>·\n·A·-->·D·\n·state·E·<<·fork·>>\n"
        .. "·D·-->·E·\n·state·F\n·{·\nG\n·}",
      "stateDiagram-v2\n·A·-->·B·;·A·-->·C·\n·note·left·of·A·:·one·\n·note·right·of·B·\n·two·\n·end·note·\n"
        .. "·classDef·x·fill:#f00\n·class·A·x\n·A:::x·-->·D\n·hide·empty·description·\n·scale·350·width·\n·B·%%·a comment",
      "stateDiagram\n·direction·LR·\n·state·A·{·\n·direction·LR·\n·B·-->·%%{x\n·}%%·C·\n·}·\n·state·D·{·\n·direction·TB·\n·E·\n·}·\n"
        .. "·E·-->·A·:·%%{y\n}%%·x·",
    },
    label = 'stateDiagram\nA --> B : a·b\nstate "c·d" as C\nA : e·f\nnote left of A : g·h\nnote right of B\ni·j\nend note',
  },
  class = {
    sources = {
      '·classDiagram·\n·direction·LR·\n·class·A·{·\n·+x·\n·+y()·\n·}·\n·class·B·["b"]·\n·class·C·~T~·:::x·<<service>>·{·}·',
      'classDiagram\n·A·<|--·B·:·is·\n·A·"1"·*--·"n"·C·\n·A·..>·D·\n·A·o--·E\n·I·()--·A\n·A·:·+z·\n·<<interface>>·A·\n'
        .. '·note·for·A·"n"·\n·note·"m"·',
      "classDiagram-v2\n·namespace·N·{·\n·class·A·\n·class·`b`·{·\n·<<·enum·>>·\n·x·\n·}·\n·}·\n·`b`·-->·A·\n"
        .. '·classDef·x·fill:#f00\n·style·A·fill:#f00\n·click·A·href·"https://a.b"\n·%%·a comment',
    },
    label = 'classDiagram\nclass A["a·b"] {\n+int c·d\n<<e·f>>\n}\nA "g·h" --> B : i·j\nA : k·l()\nnote for A "m·n"',
  },
  requirement = {
    sources = {
      '·requirementDiagram·\n·direction·LR·\n·requirement·req·{·\n·id·:·1·\n·text·:·"t"·\n·risk·:·high·\n'
        .. '·verifymethod·:·test·\n·}·\n·element·b·:::·x·{·\n·type·:·"y"·#·x\n·}·\n·b·-·traces·->·req·',
      'requirementDiagram\nrequirement·"a b"·{\nid:·1\n}\nelement·c·{\n}\n·"a b"·<-·copies·-·c·\n·c:::x·,·y\n'
        .. '·classDef·x·fill:#f00\n·style·c·fill:#f00\n·%%·a comment\n·c·-·derives·->·"a b"',
    },
    label = 'requirementDiagram\nrequirement "a·b" {\nid: c·d\ntext: "e·f"\n}\nelement g·h {\ndocref: i·j\n}',
  },
  block = {
    sources = {
      '·block·\n·columns·3·\n·a·b["b"]:2·\n·space·c·\n·a·-->·b·\n·b·--·"x"·-->·c·\n·space:2·d·;·e·',
      'block-beta·columns·2\n·block:g:2·\n·columns·1·\n·x·y·\n·end·\n·z·<["i"]>·(·right·,·down·)·\n·classDef·k·fill:#f00\n'
        .. '·class·z·k\n·style·z·fill:#f00\n·click·z·"https://a.b"\n·%%·a comment',
    },
    label = 'block\ncolumns 1\na["a·b"]\nb["c"]\na -- "d·e" --> b',
  },
  c4 = {
    sources = {
      '·C4Context·\n·title·Hello·\n·Person(·a·,·"A"·,·"d"·)·\n·System(b·c,·B,·$descr·=·"e"·)·\n·Rel(a,·b·c,·"Uses",·"H")·\n'
        .. '·UpdateElementStyle(a,·$bgColor="red")·',
      'C4Container\n·Container_Boundary(·x·,·"X"·)·{·\n·Container(y,·"Y",·"Go")·:::z\n·}·\n·System_Ext(s,·S)·\n'
        .. '·direction·LR·\n·BiRel(·y,·s,·"r"·)·\n·%%·a comment·\n·accTitle:·x\n·classDef·x·fill:#f00',
      'C4Dynamic\nPerson(a,·A)\nPerson(b,·B)\n·RelIndex(1,·a,·b,·"x")·\nBoundary(c,·C)\n·{·\nPerson(d,·D)·\n·}',
    },
    label = 'C4Context\ntitle a·b\nPerson(a, "c·d", "e·f")\nSystem(b, g·h)\nRel(a, b, "i·j")',
  },
  mindmap = {
    sources = {
      "mindmap\n·r[one\n·\n·%% note\ntwo]·\n··a",
      "·mindmap·\n··root((r))·\n···a·\n····b[x]·\n···c(y)·::icon(z)·\n···d·\n···:::k·\n·%%·a comment",
      'mindmap·root\n··[a]·\n···{{b}}·\n···id["c"·]·:::x\n··)d(·\n··classDef·x·fill:#f00\n··e',
    },
    label = 'mindmap\nroot\n a·b\n  c["d·e"]\n  f(g·h)\n  i["`j·k`"]',
  },
  kanban = {
    sources = {
      'kanban\n·c["one\n·\n·%% x\ntwo"]·\n··d[y]·',
      "·kanban·\n·todo[To do]·\n··a[A]·\n··b·\n··c[C]@{ assigned : 'x' , priority: 'High' , ticket: T-1 }·\n·done·\n··d·:::x·",
      "kanban·one·\n··a[A]·:::x·\n··b[B]@{\n    priority: 'Low' \n    ticket: \"T\" # x\n  }·:::x·\n·two·\n··c·%%·a comment\n"
        .. "·two·\n··d·::icon(x)·\n·classDef·x·fill:#f00\n·style·a·fill:#f00\n·%%·a comment",
      -- Texts of several lines and markdown strings, and what is between items.
      'kanban\n·a[one·\n··two·\n·%%·a comment\n·three]·:::x·\n··b["`**c**·\n·d`"]·%%·a comment\n·accTitle·:·x\n·accDescr·{·\n·x\n·}·\n'
        .. '··e·%%{init:\n·{}}%%·\n·:::x·\n·::icon(y)·\n·a@{\n label: "`f`"\n }·\n··g',
    },
    label = "kanban\na·b\n c[d·e]\n f·g\n h[i]@{ label: 'j·k', assigned: l·m }",
  },
  timeline = {
    sources = {
      "·timeline·\n·title·T·\n·section·S·\n·2002·:·a·:·b·\n·2004·:·c·\n·:·d·\n·2005·:::x·:·e·",
      "timeline·LR\n·2002·:·a·\n·2003·#·a comment\n·section·S·:::x·\n·p·::icon(x)·:·b\n·classDef·x·fill:#f00\n·style·p·fill:#f00\n"
        .. '·click·p·"https://a.b"\n·%%·a comment',
      "timeline·2002·:·a\n·TITLE·t",
    },
    label = "timeline\ntitle a·b\nsection c·d\ne·f : g·h",
  },
  journey = {
    sources = {
      "·journey·\n·title·T·\n·section·S·\n·a·:·5·:·Me·,·You·\n·b·:·3·\n·c:::x·:·1:·Me·::icon(x)·",
      "journey·a:·5\n·classDef·x·fill:#f00\n·style·a·fill:#f00\n·class·a·x\n·click·a·call·b()\n·%%·a comment\n·b:·4·#·x",
    },
    label = "journey\ntitle a·b\nsection c·d\ne·f: 5: g·h",
  },
  ishikawa = {
    sources = {
      "·ishikawa·\n·Problem·\n··a·\n···b·\n···c·:::x·::icon(y)·\n··d·\n·%%·a comment",
      "ishikawa-beta·Problem\n·a·\n··b·\n·classDef·x·fill:#f00\n·class·a·x\n·style·a·fill:#f00\n·click·a·call·b()\n·c",
    },
    label = "ishikawa\na·b\n c·d\n  e·f",
  },
  eventmodeling = {
    sources = {
      "eventmodeling·\n·tf·01·ui·N.Cart·\n·timeframe·02·command·Add·->>·01·\n·tf·03·event·Added·`json`·{x: 1}·\n"
        .. "·rf·04·readmodel·V·[[·D·]]·:::x·\ndata·D·{·\nx: 1\n}·",
      "eventmodeling·title·T·\n·tf·01·ui·A·//·x\n·/*·x·*/·tf·02·cmd·B\n·---·\n·config: 1\n·---·\n·entity·E·\n·note·01·{·\nx\n}·\n"
        .. "·gwt·01·given·evt·A·when·cmd·B·then·evt·C·\n·accTitle·:·x\n·accDescr·{·x·}·\n·style·A·fill:#f00\n·%%·x",
    },
    label = "eventmodeling title a·b\ntf 01 ui A {c·d}\ntf 02 cmd B [[D]]\ndata D {\ne·f\n}",
  },
  xychart = {
    sources = {
      '·xychart·horizontal·\n·title·"T"·\n·x-axis·X·[·a·,·"b"·,·c·d·]·\n·y-axis·"Y"·0·-->·10·\n·bar·b·[·1·,·2·,·3·]·\n·line·[3,·4,·5]·',
      'xychart-beta\n·x-axis·1·-->·3·;·line·"a"·[1,\n·2,·3·]·:::x·::icon(y)·\n·style·a·fill:#f00\n·%%·x\n·accTitle·:·x\n'
        .. '·accDescr·{·x·}·\n·bar·[1·"x"·,·2,·3]',
    },
    label = 'xychart\ntitle "a·b"\nx-axis "c·d" ["e·f", g]\nline [1, 2]',
  },
  gantt = {
    sources = {
      "·gantt·\n·title·T·\n·dateFormat·YYYY-MM-DD·\n·axisFormat·%d.%m·\n·section·S·\n·a·:·crit·,·a1·,·2024-01-01·,·3d·\n"
        .. "·b·:·after·a1·,·2d·\n·c·:·milestone,·2024-01-04,·0d·#·x",
      "gantt·dateFormat·YYYY-MM-DD\n·weekday·monday·weekend·friday·a·:·a1,·2024-01-01,·until·b1·\n·excludes·weekends,·2024-01-02·\n"
        .. "·includes·2024-01-02\n·tickInterval·1week·\n·todayMarker·off·\n·inclusiveEndDates·\n·topAxis·;·\n·b·:::x·:·b1,·2024-01-08,·1d\n"
        .. '·classDef·x·fill:#f00\n·style·a·fill:#f00\n·click·a·href·"https://a.b"\n·%%·a comment',
    },
    label = "gantt\ntitle a·b\nsection c·d\nweekday monday e·f :2024-01-01, 3d",
  },
  quadrant = {
    sources = {
      '·quadrantChart·\n·title·T·\n·x-axis·Low·-->·High·\n·y-axis·"l"·\n·quadrant-1·One·\n·quadrant-3·"Three"·;·\n'
        .. "·a·:·[·0.1·,·0.2·]·\n·b:::x·:·[0.3,·0.4]·radius·:·12,·color:·#f00·",
      "quadrantChart·x-axis·a\n·classDef·x·color:·#f00\n·style·a·fill:#f00\n·style guide·:·[0.5,·0.5]·:::x·::icon(y)·\n"
        .. "·%%·a comment\n·accTitle·:·x\n·accDescr·{·\nx\n·}·\n·a·\n·:·\n·[0.1,·0.9]",
    },
    label = 'quadrantChart\ntitle a·b\nx-axis c·d --> "e·f"\nquadrant-1 g·h\ni·j: [0.1, 0.2]',
  },
}

T["a type with all blanks"] = MiniTest.new_set()

for name, type in pairs(LISTED) do
  for index, source in ipairs(type.sources) do
    T["a type with all blanks"][("%s %d: draws the same with each"):format(name, index)] = function()
      local plain = draw(fill(source, " "))
      for _, char in ipairs(ALL) do
        eq({ char[1], drawn(fill(source, char[2])) }, { char[1], plain })
      end
    end
  end

  T["a type with all blanks"][name .. ": keeps each in a label"] = function()
    local _, count = type.label:gsub("·", "")
    for _, char in ipairs(WIDE) do
      local found = 0
      for _, line in ipairs(draw(fill(type.label, char[2]))) do
        for _ in line:gmatch(char[2]) do
          found = found + 1
        end
      end
      eq({ char[1], found >= count }, { char[1], true })
    end
  end

  T["a type with all blanks"][name .. ": takes a long run of them without a long pause"] = function()
    for _, source in ipairs(type.sources) do
      local runs = { source:gsub("·", "", 1), (source:gsub("\n.*$", "")) }
      for _, long in ipairs({ fill(runs[1], EM_SPACE:rep(2000)), fill(runs[2], NBSP:rep(60000)) }) do
        local start = os.clock()
        render(long)
        eq(os.clock() - start < 5, true)
      end
    end
    for _, line in ipairs({ EM_SPACE:rep(60000) .. "x", "x" .. EM_SPACE:rep(60000) .. "y" .. EM_SPACE:rep(60000) }) do
      local keyword = type.sources[1]:match("[%w%-]+")
      local start = os.clock()
      render(keyword .. "\n" .. line)
      render(keyword .. EM_SPACE:rep(60000) .. "\n" .. line .. ":" .. line .. "\n" .. type.label)
      eq(os.clock() - start < 5, true)
    end
  end
end

-- Those that fit a type whose names are shown, in which a `·` is a blank of a name of several words: the names are the
-- same with any blank, and show the one of the first place.
local NAMES = {
  "sequenceDiagram\nAlice Smith->>B: x\nAlice·Smith->>B: y\nNote over Alice·Smith: n",
  "requirementDiagram\nrequirement my·req {\n}\nelement e {\n}\ne - traces -> my req",
  "classDiagram\nclass `a b`\n`a·b` --> C\nnamespace `n·m` {\nclass D\n}",
  "flowchart\nsubgraph a·b\nX\nend\nX --> Y",
  "agentflow\nflow a·b\nX\nend\nconnector c·d\nX --> Y",
  "kanban\ntwo words\n a\ntwo·words\n b",
  "C4Context\nPerson(a b, A)\nPerson(c, C)\nRel(a·b, c, x)",
  "quadrantChart\nstyle·guide: [0.5, 0.5]",
}

T["a type with all blanks"]["reads a name of several words as the same one with each"] = function()
  for _, source in ipairs(NAMES) do
    local plain = draw(fill(source, " "))
    -- A no-break space and an em space are as wide as a plain one.
    for _, blank in ipairs({ NBSP, EM_SPACE }) do
      eq(vim.tbl_map(Blanks.spaced, draw(fill(source, blank))), plain)
    end
  end
end

T["a type with all blanks"]["has them after a directive that ends on a line below the keyword"] = function()
  local directive = " %%{init: {\n}}%%\n"
  for _, char in ipairs(WIDE) do
    for keyword, body in pairs({
      ["flowchart LR"] = "A[x] --> B·%% note\n·accTitle: hello\n·%% x",
      ["stateDiagram"] = "A --> B·%% note\n·accTitle: hello",
      ["sequenceDiagram"] = "A->>B: x·%% note\n·accDescr {\nx\n}",
      ["classDiagram"] = "A --> B·%% note\n·accTitle: hello",
    }) do
      local plain = draw(keyword .. "\n" .. fill(body, " "))
      eq({ char[1], drawn(keyword .. directive .. fill(body, char[2])) }, { char[1], plain })
      -- On the line where the directive ends too, which is still the line of the word.
      local joined = keyword .. " %%{init: {\n}}%%·%%{x}%%;" .. body
      eq(
        { char[1], without_source(drawn(fill(joined, char[2]))) },
        { char[1], without_source(drawn(fill(joined, " "))) }
      )
    end
  end
end

-- Sources with a text of a wide blank only, that a sign or a quote closes: it is drawn.
local BLANK_TEXTS = {
  "flowchart LR\nA --·--> B",
  "flowchart LR\nA -- · --> B",
  "flowchart LR\nA == · ==> B",
  "flowchart LR\nA -. · .-> B",
  "flowchart LR\nA -->|·| B",
  "flowchart LR\nA[·]",
  'flowchart LR\nsubgraph "·"\nA\nend',
  "swimlane LR\nA -- · --> B",
  "agentflow LR\nA -- · --> B",
  'agentflow LR\nflow "·"\nA\nend',
}

-- The same in types where such a text of no-break spaces is an empty one.
local BLANK_TEXTS_BUT_NBSP = {
  "classDiagram\nclass A <<·>>",
  "classDiagram\nclass A {\n<<·>>\n}",
  "classDiagram\nclass `·`",
  'classDiagram\nclass A["·"]',
  "classDiagram\nclass A~·~",
  'classDiagram\nA --> B : x\nnote for A "a<br>·<br>b"',
  'stateDiagram\nstate "·" as A',
  "stateDiagram\nA --> B : a<br>·<br>b",
  'requirementDiagram\nelement a {\ndocref: "·"\n}',
  'block\na["·"]\nb["c"]\na --> b',
  'C4Context\nPerson(a, "·")',
  'requirementDiagram\nrequirement "·" {\n}',
  'block\na\nb\na -- "·" --> b',
  'C4Context\nPerson(a, "A", "·")',
}

T["a type with all blanks"]["breaks a line at a tag with each in it"] = function()
  for keyword, body in pairs({
    flowchart = "A[a<br·/>b] -->|c<br··>d| B",
    swimlane = "A[a<br·/>b] --> B",
    agentflow = 'A[a<br·/>b] --> B@{ label: "c<BR·/>d" }',
    sequenceDiagram = "participant A as a<br·/>b\nA->>B: c<br·>d\nNote over A: e<Br·/>f",
    stateDiagram = "A --> B : a<br·/>b\nnote left of A : c<br·>d\nnote right of B\ne<br·/>f\nend note",
    classDiagram = 'class A["a<br·/>b"]\nA --> B : c<br·>d\nnote for A "e<br·/>f"',
    requirementDiagram = 'requirement "a<br·/>b" {\ntext: "c<br·>d"\n}',
    block = 'a["a<br·/>b"]\nb\na -- "c<br·>d" --> b',
    C4Context = 'Person(a, "a<br·/>b", "c<br·>d")',
    mindmap = 'a<br·/>b\n c["d<br·\n·/>e"]',
    kanban = "a<br·/>b\n c[d<br·>e]",
    timeline = "a<br·/>b : c<br·>d",
    journey = "section a<br·/>b\nc<br·>d: 5: e",
    ishikawa = "a<br·/>b\n c<br·>d",
    eventmodeling = "title a<br·/>b\ntf 01 ui A",
    xychart = 'title "a<br·/>b"\nbar [1, 2]',
    gantt = "section a<br·/>b\nc<br·>d :2024-01-01, 3d",
    quadrantChart = 'title a<br·/>b\nquadrant-1 "c<br·>d"\ne: [0.1, 0.2]',
  }) do
    local joint = keyword == "eventmodeling" and " " or "\n"
    local plain = draw(keyword .. joint .. fill(body, " "))
    for _, char in ipairs(WIDE) do
      eq({ keyword, char[1], drawn(keyword .. joint .. fill(body, char[2])) }, { keyword, char[1], plain })
    end
  end
  -- A tag that a directive parts, the data of an event modeling diagram, and a type with fewer blanks.
  eq(draw("sequenceDiagram\nA->>B: a<br" .. NBSP .. "%%{x}%%/>b"), draw("sequenceDiagram\nA->>B: a<br/>b"))
  local data = table.concat(draw("eventmodeling\ntf 01 ui A {a<br" .. NBSP .. "/>b}"), "\n")
  eq(data:find("<br" .. NBSP .. "/>", 1, true) ~= nil, true)
  eq(table.concat(draw('erDiagram\nA ||--|| B : "a<br' .. EM_SPACE .. '/>b"'), ""):find("<br", 1, true) ~= nil, true)
end

T["a type with all blanks"]["leaves out a blank line of a quadrant chart"] = function()
  for _, body in ipairs({
    'quadrant-1 "a<br>·<br>b"',
    'quadrant-1 "·<br>b"',
    'quadrant-1 "·"',
    'x-axis "·" --> High',
    'y-axis "·"',
    '"·": [0.5, 0.5]',
  }) do
    local plain = draw("quadrantChart\n" .. fill(body, " ") .. "\na: [0.1, 0.1]")
    for _, char in ipairs(WIDE) do
      eq(
        { body, char[1], drawn("quadrantChart\n" .. fill(body, char[2]) .. "\na: [0.1, 0.1]") },
        { body, char[1], plain }
      )
    end
  end
end

T["a type with all blanks"]["has no brackets around a blank text of a C4 diagram"] = function()
  for _, body in ipairs({
    'Container(a, "A", "·", "d")',
    'Container(a, "A", $techn="·")',
    'Person(a, "A")\nPerson(b, "B")\nRel(a, b, "x", "·")',
    'Boundary(a, "A", "·") {\nPerson(b, "B")\n}',
  }) do
    local plain = draw("C4Container\n" .. fill(body, " "))
    for _, char in ipairs(WIDE) do
      eq({ body, char[1], drawn("C4Container\n" .. fill(body, char[2])) }, { body, char[1], plain })
    end
  end
  eq(draw('C4Context\nPerson(a, "A", "' .. NBSP .. '")'), draw('C4Context\nPerson(a, "A", " ")'))
  local lines = table.concat(draw('C4Context\nPerson(a, "' .. IDEOGRAPHIC .. "A" .. NBSP .. '")'), "\n")
  eq(lines:find(IDEOGRAPHIC .. "A" .. NBSP, 1, true) ~= nil, true)
end

-- Metadata with a `·` for a blank that is not of ASCII, which is a part of what it is beside, and what is drawn the same:
-- a source without it, or an error.
---@type { [1]: string, [2]: string, [3]?: string }[]
local METADATA = {
  -- No value follows the colon: such a key says nothing.
  { "kanban\na[x]@{ shape:·Rect }", "kanban\na[x]" },
  { "kanban\na[x]@{ label:·y }", "kanban\na[x]" },
  {
    "kanban\na\n b[x]@{\n  ticket: T-1\n  label:·y }",
    "",
    "line 3: `@{` is not closed, or has a line that is no `key: value`",
  },
  { "agentflow\na@{ shape:·nosuch }", "agentflow\na" },
  { "agentflow\na@{ shape:·tool }", "agentflow\na" },
  { "agentflow\na@{\n·shape: tool\n}", "agentflow\na" },
  { "agentflow\na@{ label: b, ·shape: tool }", "agentflow\na@{ label: b }" },
  { "agentflow\nconnector c [d]@{ label:·e }", "agentflow\nconnector c [d]" },
  { "agentflow\na@{ shape: tool·}", "", 'line 2: the node shape "tool·" is not supported yet' },
  { "agentflow\na@{ shape: tool·\n}", "", 'line 2: the node shape "tool·" is not supported yet' },
  -- Around it they are blanks.
  { "kanban\na[x]·@{ label: y }", "", 'line 2: cannot parse "·@{ label: y }"' },
  { "kanban\na[x]@{ label: y }·:::z·", "kanban\na[y]" },
  { "kanban\na[x]@{\n label: y\n }·:::z·", "kanban\na[y]" },
  { "agentflow\na·@{ shape: tool }·-->·b", "agentflow\na@{ shape: tool } --> b" },
  { "agentflow\na·@{\nshape: tool\n}·-->·b", "agentflow\na@{ shape: tool } --> b" },
}

T["a type with all blanks"]["has only those of ASCII in metadata"] = function()
  for _, case in ipairs(METADATA) do
    local expected = case[3] or draw(case[2])
    for _, char in ipairs(WIDE) do
      local lines = type(expected) == "string" and fill(expected, char[2]) or expected
      eq({ case[1], char[1], drawn(fill(case[1], char[2])) }, { case[1], char[1], lines })
    end
  end
  -- A kanban board has read U+00A0 and U+3000 as indentation there before.
  for _, blank in ipairs({ NBSP, IDEOGRAPHIC }) do
    eq(draw("kanban\na[x]@{\n" .. blank .. "label: y" .. blank .. "\n}"), draw("kanban\na[y]"))
  end
end

T["a type with all blanks"]["draws a text of nothing else that is closed"] = function()
  for _, source in ipairs(BLANK_TEXTS) do
    for _, blank in ipairs({ NBSP, EM_SPACE, IDEOGRAPHIC }) do
      local lines = table.concat(draw(fill(source, blank)), "\n")
      eq({ source, lines:find(blank, 1, true) ~= nil }, { source, true })
    end
  end
  for _, source in ipairs(BLANK_TEXTS_BUT_NBSP) do
    for _, blank in ipairs({ EM_SPACE, IDEOGRAPHIC }) do
      local lines = table.concat(draw(fill(source, blank)), "\n")
      eq({ source, lines:find(blank, 1, true) ~= nil }, { source, true })
    end
    eq({ source, without_source(drawn(fill(source, NBSP))) }, { source, without_source(drawn(fill(source, " "))) })
  end
  for _, source in ipairs({ "flowchart LR\nA --   --> B", "agentflow LR\nA --   --> B" }) do
    eq(refusal(source), 'line 2: cannot parse "--   --> B"')
  end
end

-- A name with a `·` where it first stands, and with a plain space after that.
local WRITTEN = {
  "sequenceDiagram\nparticipant 山田·太郎\n山田 太郎->>B: x",
  "sequenceDiagram\nactor 山田·太郎\nactivate 山田 太郎",
  "sequenceDiagram\n山田·太郎->>B: x\nB->>山田 太郎: y",
  "sequenceDiagram\nB->>山田·太郎: x\n山田 太郎->>B: y",
  "sequenceDiagram\nNote over 山田·太郎: x\nB->>山田 太郎: y",
  "sequenceDiagram\nactivate 山田·太郎\nB->>山田 太郎: y",
  "sequenceDiagram\nlink 山田·太郎: x @ y\nB->>山田 太郎: y",
  "requirementDiagram\nrequirement 山田·太郎 {\n}\nelement e {\n}\ne - traces -> 山田 太郎",
  "classDiagram\nclass `山田·太郎`\n`山田 太郎` --> C",
  "flowchart\nsubgraph 山田·太郎\nA\nend",
  "agentflow\nflow 山田·太郎\nA\nend",
  "agentflow\nconnector 山田·太郎",
  "kanban\n山田·太郎\n a",
}

T["a type with all blanks"]["shows a name as it is written where it first stands"] = function()
  for _, source in ipairs(WRITTEN) do
    for _, blank in ipairs({ NBSP, EM_SPACE, IDEOGRAPHIC }) do
      local lines = table.concat(draw(fill(source, blank)), "\n")
      eq({ source, lines:find("山田" .. blank .. "太郎", 1, true) ~= nil }, { source, true })
      eq({ source, lines:find("山田 太郎", 1, true) }, { source })
    end
  end
end

T["a type with all blanks"]["reads the type parameters of a member beside each"] = function()
  local source = "classDiagram\nclass A {\n+get(List~int~·x, List~int~·y) int\n+m(Map~K,·V~)\n+Vec~&str~·z\n}"
  for _, char in ipairs(WIDE) do
    local lines = table.concat(draw(fill(source, char[2])), "\n")
    for _, member in ipairs({ "+get(List<int>·x, List<int>·y) int", "+m(Map<K,·V>)", "+Vec<&str>·z" }) do
      eq({ char[1], member, lines:find(fill(member, char[2]), 1, true) ~= nil }, { char[1], member, true })
    end
  end
end

T["a type with all blanks"]["reads the examples of the issue"] = function()
  eq(draw("timeline\n2002 :" .. EM_SPACE .. "LinkedIn"), draw("timeline\n2002 : LinkedIn"))
  eq(draw("flowchart\n" .. NBSP .. "A --> B\nA --> C"), draw("flowchart\nA --> B\nA --> C"))
  eq(draw("flowchart" .. NBSP .. "LR\nA --> B"), draw("flowchart LR\nA --> B"))
  eq(draw("xychart" .. IDEOGRAPHIC .. "horizontal\nbar [1, 2]"), draw("xychart horizontal\nbar [1, 2]"))
end

T["a type with all blanks"]["ends no statement or line at U+2028 and U+2029"] = function()
  for _, char in ipairs({ "\226\128\168", "\226\128\169" }) do
    eq(drawn("flowchart\nA" .. char .. "B"), 'line 2: cannot parse "B"')
    eq(draw("timeline\na : b" .. char .. "c"), { "●─ a ── b" .. char .. "c" })
  end
end

T["a type with all blanks"]["does not take a character with a byte of a blank for one"] = function()
  -- “ and – start with the byte of an em space, € and あ with those of others.
  for _, text in ipairs({ "“b”", "–b", "€b", "あ", "\226\128\139b" }) do
    eq(vim.startswith(refusal("xychart\nstyle" .. text), "line 2: cannot parse"), true)
    eq(vim.startswith(refusal("quadrantChart\nstyle" .. text), "line 2: cannot parse"), true)
    eq(table.concat(draw("journey\nsection" .. text .. ": 5"), "\n"):find("section" .. text, 1, true) ~= nil, true)
  end
end

T["a type with all blanks"]["quotes the source as it is written in an error"] = function()
  local rest = "]" .. EM_SPACE .. "x"
  for _, keyword in ipairs({
    "flowchart",
    "agentflow",
    "sequenceDiagram",
    "classDiagram",
    "requirementDiagram",
    "C4Context",
    "journey",
    "quadrantChart",
    "xychart",
    "eventmodeling",
  }) do
    local message = drawn(keyword .. "\n" .. EM_SPACE .. rest .. EM_SPACE)
    eq({ keyword, message }, { keyword, ('line 2: cannot parse "%s"'):format(rest) })
  end
  eq(drawn("stateDiagram\n<" .. EM_SPACE .. "x"), ('line 2: cannot parse "<%sx"'):format(EM_SPACE))
  eq(drawn("block\n=" .. EM_SPACE .. "x"), ('line 2: cannot parse "=%sx"'):format(EM_SPACE))
end

T["a type with all blanks"]["does not wrap a text at a no-break space"] = function()
  local word = ("a"):rep(18) .. NBSP
  local lines = draw("stateDiagram\nA --> B\nnote left of A : x " .. word:rep(2) .. "b " .. ("c"):rep(30))
  local found = false
  for _, line in ipairs(lines) do
    found = found or line:find(word:rep(2) .. "b", 1, true) ~= nil
  end
  eq(found, true)
end

-- The other types, by name, and the second syntax of C4 diagrams: { source, what a U+00A0, a U+3000 and any other of the
-- characters give in the place of the `·` }. "same" is the drawing with a plain space, "other" another one.
---@type table<string, { [1]: string, [2]: string, [3]: string, [4]: string }[]>
local STRICT = {
  pie = {
    { 'pie·showData\n"a" : 1', "refused", "refused", "refused" },
    { 'pie\n·"a" : 1', "same", "same", "refused" },
    { 'pie\n"a"·: 1', "same", "same", "refused" },
    { 'pie\n"a" : 1·', "same", "same", "refused" },
    { 'pie\ntitle·T\n"a" : 1', "same", "same", "refused" },
    { 'pie·\n"a" : 1', "same", "refused", "refused" },
  },
  packet = {
    { 'packet\n·0-7: "a"', "same", "same", "refused" },
    { 'packet\n0-7·: "a"', "same", "same", "refused" },
    { 'packet\n0-7: "a"·', "same", "same", "refused" },
    { 'packet·\n0-7: "a"', "same", "refused", "refused" },
    { 'packet·0-7: "a"', "refused", "refused", "refused" },
    { 'packet\ntitle·T\n0-7: "a"', "same", "same", "refused" },
  },
  gitgraph = {
    { "gitGraph\n·commit", "same", "refused", "refused" },
    { 'gitGraph\ncommit·id: "a"', "same", "refused", "refused" },
    { "gitGraph\ncommit·", "same", "refused", "refused" },
    { "gitGraph·\ncommit", "refused", "refused", "refused" },
    { "gitGraph·LR:\ncommit", "refused", "refused", "refused" },
  },
  cynefin = {
    { 'cynefin-beta\n·clear\n"a"', "same", "same", "refused" },
    { 'cynefin-beta\nclear·\n"a"', "same", "same", "refused" },
    { 'cynefin-beta\ntitle·T\nclear\n"a"', "same", "same", "refused" },
    { 'cynefin-beta·\nclear\n"a"', "same", "refused", "refused" },
    { 'cynefin-beta·title T\nclear\n"a"', "refused", "refused", "refused" },
  },
  architecture = {
    { "architecture-beta\n·service a[A]", "same", "refused", "refused" },
    { "architecture-beta\nservice·a[A]", "same", "refused", "refused" },
    { "architecture-beta\nservice a[A]·", "same", "refused", "refused" },
    { "architecture-beta·\nservice a[A]", "same", "refused", "refused" },
    { "architecture-beta·service a[A]", "refused", "refused", "refused" },
  },
  er = {
    { "erDiagram\n·A", "same", "other", "other" },
    { "erDiagram\nA·||--|| B : x", "same", "other", "other" },
    { "erDiagram\nA ||--|| B :·x", "same", "other", "other" },
    { "erDiagram\nA·", "same", "other", "other" },
    { "erDiagram·\nA", "same", "refused", "refused" },
    { "erDiagram\nA {\nint·x\n}", "same", "refused", "refused" },
  },
  treeview = {
    { "treeView-beta\na\n·b", "same", "other", "other" },
    { "treeView-beta\na·\n  b", "same", "other", "other" },
    { "treeView-beta·\na\n  b", "same", "refused", "refused" },
  },
  usecase = {
    { "usecase\n·actor A", "same", "refused", "refused" },
    { "usecase\nactor·A", "same", "refused", "refused" },
    { "usecase\nactor A·", "same", "refused", "refused" },
    { "usecase·\nactor A", "same", "refused", "refused" },
    { "usecase\nactor A\nA·--> B", "same", "refused", "refused" },
  },
  railroad = {
    { 'railroad-ebnf\n·a = "b" ;', "same", "same", "refused" },
    { 'railroad-ebnf\na·= "b" ;', "same", "same", "refused" },
    { 'railroad-ebnf\na = "b" ;·', "same", "same", "refused" },
    { 'railroad-ebnf·\na = "b" ;', "same", "refused", "refused" },
    { 'railroad-ebnf·a = "b" ;', "refused", "refused", "refused" },
  },
  json = {
    { 'json\n·{"a": 1}', "same", "same", "refused" },
    { 'json\n{"a":·1}', "refused", "refused", "refused" },
    { 'json\n{"a": 1}·', "same", "refused", "refused" },
    { 'json·\n{"a": 1}', "same", "refused", "refused" },
  },
  yaml = {
    { "yaml\n·a: 1", "other", "same", "other" },
    { "yaml\na:·1", "other", "other", "other" },
    { "yaml\na: 1·", "same", "other", "other" },
    { "yaml·\na: 1", "same", "refused", "refused" },
  },
  zenuml = {
    { "zenuml\n·A.b()", "same", "same", "other" },
    { "zenuml\nA.b()·", "same", "same", "other" },
    { "zenuml\n@Actor·A\nA.b()", "same", "same", "other" },
    { "zenuml·\nA.b()", "same", "refused", "refused" },
    { "zenuml\ntitle·T\nA.b()", "same", "other", "other" },
  },
  radar = {
    { "radar-beta\n·axis a, b, c\ncurve x{1, 2, 3}", "same", "same", "refused" },
    { "radar-beta\naxis·a, b, c\ncurve x{1, 2, 3}", "same", "same", "refused" },
    { "radar-beta\naxis a, b, c\ncurve x{1,·2, 3}·", "same", "same", "refused" },
    { "radar-beta·axis a, b, c\ncurve x{1, 2, 3}", "same", "same", "refused" },
    { "radar-beta·\naxis a, b, c\ncurve x{1, 2, 3}", "same", "same", "refused" },
  },
  treemap = {
    { 'treemap-beta\n·"a": 1', "same", "same", "refused" },
    { 'treemap-beta\n"a"·: 1', "same", "same", "refused" },
    { 'treemap-beta\n"a": 1·', "same", "same", "refused" },
    { 'treemap-beta·\n"a": 1', "same", "refused", "refused" },
    { 'treemap-beta\n"a"\n  "b": 1\n·"c": 2', "same", "same", "refused" },
  },
  wardley = {
    { "wardley-beta\n·component A [0.5, 0.5]", "same", "same", "refused" },
    { "wardley-beta\ncomponent·A [0.5, 0.5]", "same", "same", "refused" },
    { "wardley-beta\ncomponent A·[0.5, 0.5]", "same", "same", "refused" },
    { "wardley-beta\ncomponent A [0.5, 0.5]·", "same", "same", "refused" },
    { "wardley-beta·\ncomponent A [0.5, 0.5]", "same", "refused", "refused" },
  },
  venn = {
    { "venn-beta\n·set A", "same", "same", "refused" },
    { "venn-beta\nset·A", "same", "same", "refused" },
    { "venn-beta\nset A·", "same", "same", "refused" },
    { "venn-beta·set A", "same", "same", "refused" },
    { "venn-beta·\nset A", "same", "same", "refused" },
  },
  sankey = {
    { "sankey\n·a,b,1", "same", "same", "other" },
    { "sankey\na,·b,1", "same", "same", "other" },
    { "sankey\na,b,1·", "same", "same", "refused" },
    { "sankey·\na,b,1", "same", "refused", "refused" },
  },
  ["c4-beta"] = {
    { 'c4-beta\n·person a "A"', "same", "same", "refused" },
    { 'c4-beta\nperson·a "A"', "same", "same", "refused" },
    { 'c4-beta\nperson a "A"·', "same", "same", "refused" },
    { 'c4-beta·\nperson a "A"', "same", "refused", "refused" },
    { 'c4-beta·context\nperson a "A"', "refused", "refused", "refused" },
  },
}

T["another type"] = MiniTest.new_set()

for name, cases in pairs(STRICT) do
  T["another type"][name .. ": takes only the blanks it knows"] = function()
    for _, case in ipairs(cases) do
      local plain = draw(fill(case[1], " "))
      for _, char in ipairs(WIDE) do
        local lines = drawn(fill(case[1], char[2]))
        local found = type(lines) == "string" and "refused" or vim.deep_equal(lines, plain) and "same" or "other"
        local expected = char[2] == NBSP and case[2] or char[2] == IDEOGRAPHIC and case[3] or case[4]
        eq({ case[1], char[1], found }, { case[1], char[1], expected })
      end
    end
  end
end

T["every type"] = MiniTest.new_set()

T["every type"]["has all blanks between words or not"] = function()
  local names, expected = { "c4-beta" }, {}
  for _, kind in ipairs(mermaid.TYPES) do
    names[#names + 1] = kind.name
  end
  vim.list_extend(expected, vim.tbl_keys(LISTED))
  vim.list_extend(expected, vim.tbl_keys(STRICT))
  table.sort(names)
  table.sort(expected)
  eq(names, expected)
end

T["every type"]["skips all blanks before its keyword"] = function()
  ---@type table<string, string>
  local sources = {}
  for name, cases in pairs(STRICT) do
    sources[name] = fill(cases[1][1], " ")
  end
  for name, type in pairs(LISTED) do
    sources[name] = fill(type.sources[1], " ")
  end
  for name, source in pairs(sources) do
    for _, before in ipairs({
      "·",
      "··\n·",
      "·\n·%% a comment\n·",
      "·%%{init: {}}%%·",
      "%%{init:\n{}}%%··",
      "·---\nconfig: 1\n---\n·",
      "---·\nconfig: 1\n---·\n",
    }) do
      local plain = fill(before, " ") .. source
      for _, char in ipairs(WIDE) do
        local lines = drawn(fill(before, char[2]) .. source)
        -- A byte order mark that starts the source is no blank.
        local same = char[2] == BOM and plain:gsub("^ ", "") or plain
        eq({ name, before, char[1], lines }, { name, before, char[1], draw(same) })
      end
    end
  end
end

T["every type"]["drops a byte order mark that starts the source"] = function()
  for _, source in ipairs({
    -- The indentation of the first line counts, or that of the front matter.
    "eventmodeling\ntf 01 cmd A [[X]]\ndata X {\nq: {\n a: 1\n }\n}",
    "---\ntitle: T\n---\neventmodeling\ntf 01 cmd A [[X]]\ndata X {\nq: {\n a: 1\n }\n}",
    '---\ntitle: T\n---\npie\n"a" : 1',
    "%%{init: {\n}}%%\ntreeView-beta\na\n  b",
    'gitGraph\ncommit id: "a"',
  }) do
    eq(draw(BOM .. source), draw(source))
    local read = assert(Source.read(BOM .. source, neovim))
    eq(read, Source.read(source, neovim))
    eq(table.concat(read.raw, "\n"), source)
  end
  -- Only the first one, and nowhere else.
  eq(assert(Source.read(BOM .. BOM .. "pie\n" .. BOM, neovim)).raw, { BOM .. "pie", BOM })
end

T["every type"]["has only its own blanks after a directive below the keyword"] = function()
  -- The line goes on after the keyword: a blank that the type does not know is no white space there.
  for keyword, body in pairs({ erDiagram = "·A", pie = '·"a" : 1', gitGraph = "·commit", ["venn-beta"] = "·set A" }) do
    local plain = draw(keyword .. " %%{init: {\n}}%%" .. fill(body, " "))
    eq(
      { keyword, vim.deep_equal(drawn(keyword .. " %%{init: {\n}}%%" .. fill(body, EM_SPACE)), plain) },
      { keyword, false }
    )
  end
end

T["every type"]["takes many directives with blanks between them without a long pause"] = function()
  for _, keyword in ipairs({ "flowchart\nA", "erDiagram\nA", "ishikawa\nA", 'pie\n"a" : 1' }) do
    for _, blank in ipairs({ NBSP, EM_SPACE, IDEOGRAPHIC }) do
      local start = os.clock()
      draw(("%%{a}%%" .. blank):rep(8000) .. keyword)
      eq({ keyword, os.clock() - start < 5 }, { keyword, true })
    end
  end
end

T["every type"]["takes a long run of blanks before its keyword without a long pause"] = function()
  local start = os.clock()
  for _, blank in ipairs({ NBSP, EM_SPACE, BOM }) do
    draw(blank:rep(60000) .. "\n%%{init: {}}%%" .. blank:rep(60000) .. "flowchart\nA")
  end
  eq(os.clock() - start < 5, true)
end

return T
