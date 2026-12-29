-- The parser of Mermaid flowcharts and the diagram model it fills
-- (lua/mermaid_text/flowchart.lua, lua/mermaid_text/graph.lua). The modules touch no buffer:
-- the cases run in the runner, without a child Neovim.

local MiniTest = require("mini.test")

local flowchart = require("mermaid_text.flowchart")
local neovim = require("tests.neovim_measure")
local Graph = require("mermaid_text.graph")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- What an edge looks like where it is not a `-->` link: "line=thick head=none tail=circle
-- length=2 label=yes", only the fields that differ, a label with its lines joined by "|"; "" for
-- a `-->` link.
local function look(edge)
  local parts = {}
  if edge.line ~= "normal" then
    parts[#parts + 1] = "line=" .. edge.line
  end
  if edge.head ~= "arrow" then
    parts[#parts + 1] = "head=" .. (edge.head or "none")
  end
  if edge.tail then
    parts[#parts + 1] = "tail=" .. edge.tail
  end
  if edge.length ~= 1 then
    parts[#parts + 1] = "length=" .. edge.length
  end
  if edge.label then
    parts[#parts + 1] = "label=" .. table.concat(edge.label, "|")
  end
  return table.concat(parts, " ")
end

-- Parse `source` (its lines joined by "\n") and return the graph as plain data: a node as
-- "id=label" with its lines joined by "|" and its shape after it when it is not a rectangle
-- ("id=label (round)"), an edge as "from>to" and how it looks (see look()) after it when it is no
-- `-->` link, and, when there are subgraphs, a subgraph as "id=title: members", with "<parent"
-- after the id of a nested one ("inner<outer=Inner: b c").
local function parse(source)
  local read_source, graph, err
  read_source, err = read(source, neovim)
  if read_source then
    graph, err = flowchart.parse(read_source.lines, neovim)
  end
  if not graph then
    return { err = err and err.message }
  end
  local nodes, edges = {}, {}
  for index, node in ipairs(graph.nodes) do
    nodes[index] = node.id .. "=" .. table.concat(node.label, "|")
    if node.shape ~= "rect" then
      nodes[index] = nodes[index] .. " (" .. node.shape .. ")"
    end
  end
  for index, edge in ipairs(graph.edges) do
    local kind = look(edge)
    edges[index] = edge.from .. ">" .. edge.to .. (kind ~= "" and " " .. kind or "")
  end
  if #graph.subgraphs == 0 then
    return { direction = graph.direction, nodes = nodes, edges = edges }
  end
  local subgraphs = {}
  for index, subgraph in ipairs(graph.subgraphs) do
    subgraphs[index] = ("%s%s=%s: %s"):format(
      subgraph.id,
      subgraph.parent and "<" .. subgraph.parent.id or "",
      table.concat(subgraph.title, "|"),
      table.concat(subgraph.nodes, " ")
    )
  end
  return { direction = graph.direction, nodes = nodes, edges = edges, subgraphs = subgraphs }
end

local function err_of(source)
  return parse(source).err
end

T["header"] = MiniTest.new_set()

T["header"]["reads flowchart and graph with each direction"] = function()
  local directions = { TD = "TB", TB = "TB", BT = "BT", LR = "LR", RL = "RL" }
  for _, keyword in ipairs({ "flowchart", "graph" }) do
    for written, direction in pairs(directions) do
      eq(parse(keyword .. " " .. written .. "\nA"), { direction = direction, nodes = { "A=A" }, edges = {} })
    end
  end
end

T["header"]["draws top-down without a direction"] = function()
  eq(parse("graph\nA --> B").direction, "TB")
  eq(parse("flowchart;A --> B").direction, "TB")
end

T["header"]["may end with a semicolon and be followed by statements"] = function()
  eq(parse("graph LR;"), { err = "the diagram has no nodes" })
  eq(parse("graph LR; A --> B"), { direction = "LR", nodes = { "A=A", "B=B" }, edges = { "A>B" } })
end

T["header"]["comes after blank lines and comments"] = function()
  eq(parse("\n%% a comment\n  graph RL\nA").direction, "RL")
end

T["header"]["rejects an unknown direction"] = function()
  eq(err_of("graph XX\nA"), 'line 1: unknown direction "XX"')
  eq(err_of("graph td\nA"), 'line 1: unknown direction "td"')
  eq(err_of("graph TD A --> B"), 'line 1: cannot parse "A --> B"')
end

T["nodes"] = MiniTest.new_set()

T["nodes"]["show their id until they get a label"] = function()
  eq(parse("graph TD\nA\nB[Second]").nodes, { "A=A", "B=Second" })
end

T["nodes"]["keep the order they were first named in"] = function()
  eq(parse("graph TD\nC --> A\nB --> C\nA").nodes, { "C=C", "A=A", "B=B" })
end

T["nodes"]["take the last label given"] = function()
  eq(parse("graph TD\nA[One] --> B\nA[Two]\nB").nodes, { "A=Two", "B=B" })
end

T["nodes"]["have labels with spaces, punctuation and other scripts"] = function()
  eq(parse("graph TD\nA[  Read the  file, then: stop!  ]").nodes, { "A=Read the file, then: stop!" })
  eq(parse("graph TD\nя --> ж[Привет мир]"), {
    direction = "TB",
    nodes = { "я=я", "ж=Привет мир" },
    edges = { "я>ж" },
  })
  eq(parse("graph TD\nnode_1[日本語]").nodes, { "node_1=日本語" })
end

T["nodes"]["have quoted labels, which may hold a bracket"] = function()
  eq(parse('graph TD\nA["a [b] c"] --> B["x"]').nodes, { "A=a [b] c", "B=x" })
end

T["nodes"]["split their label at <br>"] = function()
  eq(parse("graph TD\nA[one<br>two<br/>three<br />four<BR>five]").nodes, { "A=one|two|three|four|five" })
  eq(parse("graph TD\nA[ one <br> two ]").nodes, { "A=one|two" })
end

T["nodes"]["need text in their label"] = function()
  eq(err_of("graph TD\nA[]"), "line 2: a node has an empty label")
  eq(err_of("graph TD\nA[ <br> ]"), "line 2: a node has an empty label")
  eq(err_of("graph TD\nA[open"), 'line 2: cannot parse "[open"')
end

T["nodes"]["have ids with dashes, dots and other signs"] = function()
  for _, id in ipairs({ "my-node", "a.b", "A/b", "a-b-c", "1.5", "a+b", "a*b", "a!", "b?", "it's", "$x", "я-ж" }) do
    eq(parse("graph TD\n" .. id .. " --> B"), {
      direction = "TB",
      nodes = { id .. "=" .. id, "B=B" },
      edges = { id .. ">B" },
    })
    eq(parse("graph TD\nB --> " .. id .. "[Text]:::hot & c").nodes, { "B=B", id .. "=Text", "c=c" })
  end
end

-- The ids that Mermaid reads and that a link, a class or an `&` between nodes could be taken for.
local SIGN_IDS =
  { "a:b", "a::b", "A,B", "A#b", "A%b", "A%%b", "A\\b", "A`b", "A-", "-A", "A&B", "&B", "B&", ":a", "-", "a:b-c&d" }

T["nodes"]["have ids with the signs of links, classes and groups in them"] = function()
  for _, id in ipairs(SIGN_IDS) do
    local nodes = { id .. "=" .. id, "C=C" }
    eq(parse("graph TD\n" .. id .. " --> C"), { direction = "TB", nodes = nodes, edges = { id .. ">C" } })
    eq(parse("graph TD\nC --> " .. id).nodes, { "C=C", id .. "=" .. id })
    eq(parse("graph TD\n" .. id .. "[Text]:::hot & C").nodes, { id .. "=Text", "C=C" })
    eq(parse("graph TD\n" .. id .. ":::cls --> C").nodes, nodes)
    for _, link in ipairs({ "-->", "---", "-.->", "==>", "--o", "--x", "<-->", "-- yes -->" }) do
      eq(parse("graph TD\n" .. id .. " " .. link .. "C").nodes, nodes)
      if not id:find("%-$") then
        eq(parse("graph TD\n" .. id .. link .. "C").nodes, nodes)
      end
    end
  end
end

T["nodes"]["end their id at a semicolon or a comment after a blank"] = function()
  eq(parse("graph TD\nA#b;C").nodes, { "A#b=A#b", "C=C" })
  eq(parse("graph TD\nA%b %% c").nodes, { "A%b=A%b" })
end

T["nodes"]["may have an id that starts like a keyword or a head"] = function()
  eq(parse("graph TD\nendpoint-1 --> my-end --> click.b").edges, { "endpoint-1>my-end", "my-end>click.b" })
  -- Mermaid ends the subgraph at `end-1`.
  eq(err_of("graph TD\nsubgraph s\na\nend-1 --> b\nend"), 'line 4: cannot parse "end-1 --> b"')
  eq(err_of("graph TD\nsubgraph s\na\nend:1\nend"), 'line 4: cannot parse "end:1"')
  eq(err_of("graph TD\nA --> style.a"), 'line 2: cannot parse "style.a"')
  eq(err_of("graph TD\nclass&a --> b"), 'line 2: cannot parse "class&a --> b"')
  eq(parse("graph TD\nx-a --- o-b --> x.c").edges, { "x-a>o-b head=none", "o-b>x.c" })
end

T["nodes"]["have a shape by their brackets"] = function()
  eq(
    parse(
      "graph TD\na[rect]\nb(round)\nc([stadium])\nd[[subroutine]]\ne[(cylinder)]\nf((circle))\ng{rhombus}\nh{{hexagon}}"
    ).nodes,
    {
      "a=rect",
      "b=round (round)",
      "c=stadium (stadium)",
      "d=subroutine (subroutine)",
      "e=cylinder (cylinder)",
      "f=circle (circle)",
      "g=rhombus (rhombus)",
      "h=hexagon (hexagon)",
    }
  )
end

T["nodes"]["take the last shape given"] = function()
  eq(parse("graph TD\nA(One) --> B\nA{Two}\nA").nodes, { "A=Two (rhombus)", "B=B" })
end

T["nodes"]["have quoted text with brackets, bars and quotes of another kind in any shape"] = function()
  eq(parse('graph TD\nA["a (b) | c"] --> B("x [y] {z}")\nC{"it\'s"}\nD(("(1)"))').nodes, {
    "A=a (b) | c",
    "B=x [y] {z} (round)",
    "C=it's (rhombus)",
    "D=(1) (circle)",
  })
end

T["nodes"]["have no brackets in unquoted text"] = function()
  eq(err_of("graph TD\nA[a (b) c]"), 'line 2: cannot parse "[a (b) c]"')
  eq(err_of("graph TD\nA(a [b] c)"), 'line 2: cannot parse "(a [b] c)"')
  eq(err_of("graph TD\nA(open"), 'line 2: cannot parse "(open"')
  eq(err_of("graph TD\nA[(open]"), 'line 2: cannot parse "[(open]"')
  eq(err_of('graph TD\nA["open]'), 'line 2: cannot parse "["open]"')
  eq(err_of('graph TD\nA["a"b]'), 'line 2: cannot parse "["a"b]"')
  eq(err_of("graph TD\nA(())"), "line 2: a node has an empty label")
end

T["nodes"]["turn entity codes into characters"] = function()
  eq(parse('graph TD\nA["A double quote:#quot;"] --> B["A dec char:#9829;"]').nodes, {
    'A=A double quote:"',
    "B=A dec char:♥",
  })
  eq(parse("graph TD\nA[#amp; #lt;b#gt; #35;1 #apos;x#apos; a#nbsp;b]").nodes, { "A=& <b> #1 'x' a b" })
  eq(parse("graph TD\nA[#233; #128512; #1114111;]").nodes, { "A=é 😀 \244\143\191\191" })
  -- Read after the lines are split: `#lt;br>` is text.
  eq(parse("graph TD\nA[a #lt;br> b]").nodes, { "A=a <br> b" })
end

T["nodes"]["keep codes that stand for no character as written"] = function()
  eq(parse("graph TD\nA[#unknown; #0; #10; #55296; #1114112; # ; #;]").nodes, {
    "A=#unknown; #0; #10; #55296; #1114112; # ; #;",
  })
end

T["nodes"]["skip a class after them"] = function()
  eq(parse("graph TD\nA:::warn --> B(b):::ok-2 & C:::x_y"), {
    direction = "TB",
    nodes = { "A=A", "B=b (round)", "C=C" },
    edges = { "A>B", "A>C" },
  })
  eq(err_of("graph TD\nA::: --> B"), 'line 2: cannot parse "::: --> B"')
end

T["nodes"]["skip a class with any character of an id"] = function()
  for _, class in ipairs({ "b:c", "b::c", "c&B", "a,b", "b.c", "b#c", "b-", "-b", "é" }) do
    local plain = { direction = "TB", nodes = { "A=A", "D=D" }, edges = { "A>D" } }
    eq(parse("graph TD\nA:::" .. class .. " --> D"), plain)
    eq(parse("graph TD\nA --> D:::" .. class), plain)
    eq(
      parse("graph TD\nA[x]:::" .. class .. " --> D"),
      { direction = "TB", nodes = { "A=x", "D=D" }, edges = { "A>D" } }
    )
  end
  eq(parse("graph TD\nA:::x & B --> D").edges, { "A>D", "B>D" })
  eq(err_of("graph TD\nA:::b:::c --> D"), 'line 2: cannot parse ":::c --> D"')
end

T["nodes"]["skip a class right before a link, leaving the link its dashes"] = function()
  eq(parse("graph TD\nA:::foo-->B").edges, { "A>B" })
  eq(parse("graph TD\nA[x]:::foo-.->B").edges, { "A>B line=dotted" })
  eq(parse("graph TD\nA:::my-class---B").edges, { "A>B head=none" })
  eq(parse("graph TD\nA:::foo==>B:::bar-2--xC").edges, { "A>B line=thick", "B>C head=cross" })
  eq(parse("graph TD\nA:::foo-- text -->B").edges, { "A>B label=text" })
  eq(parse("graph TD\nA:::x-->B").edges, { "A>B" })
  eq(parse("graph TD\nA:::b:c-->B").edges, { "A>B" })
end

T["nodes"]["end a class before the head of a link where an id ends"] = function()
  for _, name in ipairs({ "c:x-->B", "c,o==oB", "#x-.->B", "a:&x-->B", "a:bx-->B", "a#x-->B", "c:x --> B" }) do
    local edge = parse("graph TD\n" .. name).edges[1]
    local ends = edge:match(">B.*$")
    eq(parse("graph TD\nA:::" .. name).edges, { "A" .. ends })
    eq(parse("graph TD\nA[y]:::" .. name).edges, { "A" .. ends })
  end
  eq(parse("graph TD\nA:::c:x-->B").edges, { "A>B tail=cross" })
end

T["nodes"]["may be named like a keyword when a link follows"] = function()
  eq(parse("graph TD\nstyle --> B").edges, { "style>B" })
  eq(parse("graph TD\nending --> classy").nodes, { "ending=ending", "classy=classy" })
end

T["edges"] = MiniTest.new_set()

T["edges"]["join two nodes, with or without spaces"] = function()
  eq(parse("graph TD\nA --> B\nC-->D\nE[e]-->F[f]").edges, { "A>B", "C>D", "E>F" })
end

T["edges"]["chain"] = function()
  eq(parse("graph TD\nA --> B --> C[Last] --> A"), {
    direction = "TB",
    nodes = { "A=A", "B=B", "C=Last" },
    edges = { "A>B", "B>C", "C>A" },
  })
end

T["edges"]["are separated by lines or semicolons"] = function()
  eq(parse("graph TD\nA --> B; B --> C;\n;C --> D").edges, { "A>B", "B>C", "C>D" })
end

T["edges"]["end the id right before them, also one with a dash or a dot"] = function()
  local links = {
    { "-->", "" },
    { "---", " head=none" },
    { "-.->", " line=dotted" },
    { "-.-", " line=dotted head=none" },
    { "==>", " line=thick" },
    { "===", " line=thick head=none" },
    { "--o", " head=circle" },
    { "--x", " head=cross" },
    { "<-->", " tail=arrow" },
    { "---->", " length=3" },
    { "-- yes -->", " label=yes" },
    { "-. yes .->", " line=dotted label=yes" },
  }
  for _, id in ipairs({ "A", "my-node", "a.b", "a." }) do
    for _, link in ipairs(links) do
      eq(parse("graph TD\n" .. id .. link[1] .. "B"), {
        direction = "TB",
        nodes = { id .. "=" .. id, "B=B" },
        edges = { id .. ">B" .. link[2] },
      })
    end
  end
end

T["edges"]["are kept once"] = function()
  eq(parse("graph TD\nA --> B\nA --> B\nB --> A\nA --> B").edges, { "A>B", "B>A" })
end

T["edges"]["have a line, heads and a length by the way they are written"] = function()
  local links = {
    { "-->", "A>B" },
    { "---", "A>B head=none" },
    { "-.->", "A>B line=dotted" },
    { "-.-", "A>B line=dotted head=none" },
    { "==>", "A>B line=thick" },
    { "===", "A>B line=thick head=none" },
    { "--o", "A>B head=circle" },
    { "--x", "A>B head=cross" },
    { "-.-o", "A>B line=dotted head=circle" },
    { "==x", "A>B line=thick head=cross" },
    { "<-->", "A>B tail=arrow" },
    { "o--o", "A>B head=circle tail=circle" },
    { "x--x", "A>B head=cross tail=cross" },
    { "<-.->", "A>B line=dotted tail=arrow" },
    { "<==>", "A>B line=thick tail=arrow" },
    { "--->", "A>B length=2" },
    { "---->", "A>B length=3" },
    { "----", "A>B head=none length=2" },
    { "-..->", "A>B line=dotted length=2" },
    { "-..-", "A>B line=dotted head=none length=2" },
    { "-...-", "A>B line=dotted head=none length=3" },
    { "===>", "A>B line=thick length=2" },
    { "====", "A>B line=thick head=none length=2" },
    { "<---->", "A>B tail=arrow length=3" },
  }
  for _, case in ipairs(links) do
    eq({ case[1], parse("graph TD\nA " .. case[1] .. " B").edges }, { case[1], { case[2] } })
    -- Without spaces too, but for a head of `o` or `x` at the start: that would be part of the id.
    if not case[1]:match("^[ox]") then
      eq({ case[1], parse("graph TD\nA" .. case[1] .. "B").edges }, { case[1], { case[2] } })
    end
  end
end

T["edges"]["have no text after a dotted line of two dots"] = function()
  eq(parse("graph TD\nA -..- B -.-> C").edges, { "A>B line=dotted head=none length=2", "B>C line=dotted" })
end

T["edges"]["take o and x before a line as a node when a space follows"] = function()
  eq(parse("graph TD\no --> x\nx --o o").edges, { "o>x", "x>o head=circle" })
end

T["edges"]["take o and x before a line as a head right after some signs"] = function()
  eq(parse("graph TD\na:x-->b\nc,o==ob\n:x-.->b").edges, {
    "a:>b tail=cross",
    "c,>b line=thick head=circle tail=circle",
    ":>b line=dotted tail=cross",
  })
  for _, id in ipairs({ "&", "#", "*", "a:&", "a,#", "&*" }) do
    eq(parse("graph TD\n" .. id .. "x-->b").edges, { id .. ">b tail=cross" })
  end
  for _, id in ipairs({ "a:bx", "a&x", "a#x", "a*x", "a:b&x", "-x", "%x" }) do
    eq(parse("graph TD\n" .. id .. "-->b").edges, { id .. ">b" })
  end
  eq(parse("graph TD\na:x --> b").edges, { "a:x>b" })
end

T["edges"]["may have different heads at their ends, but none at the start only"] = function()
  eq(parse("graph TD\nA <--o B o==x C x-.-> D").edges, {
    "A>B head=circle tail=arrow",
    "B>C line=thick head=cross tail=circle",
    "C>D line=dotted tail=cross",
  })
  eq(parse("graph TD\nA o-- text --> B").edges, { "A>B tail=circle label=text" })
  for _, link in ipairs({ "<---", "o---", "x-.-", "<---|text|", "o-- text ---" }) do
    eq(err_of("graph TD\nA " .. link .. " B"), ('line 2: cannot parse "%s B"'):format(link))
  end
end

T["edges"]["need a whole line after the head at their start"] = function()
  eq(err_of("graph TD\nA <-- B"), 'line 2: cannot parse "<-- B"')
  eq(err_of("graph TD\nA o-- B"), 'line 2: cannot parse "o-- B"')
end

T["edges"]["are no other dashes or signs"] = function()
  eq(err_of("graph TD\nA - B"), 'line 2: cannot parse "- B"')
  eq(err_of("graph TD\nA -> B"), 'line 2: cannot parse "-> B"')
  eq(err_of("graph TD\nA->B"), 'line 2: cannot parse "->B"')
  eq(err_of("graph TD\nA => B"), 'line 2: cannot parse "=> B"')
  eq(err_of("graph TD\nA -.. B"), 'line 2: cannot parse "-.. B"')
end

T["edges"]["join every node of a group with & to every node of the next"] = function()
  eq(parse("graph TB\nA & B--> C & D"), {
    direction = "TB",
    nodes = { "A=A", "B=B", "C=C", "D=D" },
    edges = { "A>C", "A>D", "B>C", "B>D" },
  })
  eq(parse("graph LR\na --> b & c--> d").edges, { "a>b", "a>c", "b>d", "c>d" })
  eq(parse("graph LR\nA[a] & B(b) ==> C").edges, { "A>C line=thick", "B>C line=thick" })
  eq(parse("graph LR\nA & B").nodes, { "A=A", "B=B" })
  eq(err_of("graph LR\nA & --> B"), 'line 2: cannot parse "--> B"')
  eq(err_of("graph LR\nA --> B &"), "line 2: `&` has no node after it")
  eq(parse("graph LR\nA & B --> B").edges, { "A>B", "B>B" })
end

T["edges"]["join groups only with a blank on both sides of the &"] = function()
  eq(parse("graph LR\nA[x] & B --> C"), {
    direction = "LR",
    nodes = { "A=x", "B=B", "C=C" },
    edges = { "A>C", "B>C" },
  })
  eq(parse("graph LR\nA&B & C&D --> E").edges, { "A&B>E", "C&D>E" })
  eq(err_of("graph LR\nA& B --> C"), 'line 2: cannot parse "B --> C"')
  eq(err_of("graph LR\nA &B --> C"), 'line 2: cannot parse "&B --> C"')
  eq(err_of("graph LR\nA[x]&B --> C"), 'line 2: cannot parse "&B --> C"')
  eq(err_of("graph LR\nA[x]& B --> C"), 'line 2: cannot parse "& B --> C"')
end

T["edges"]["are kept once between two nodes when they look the same, else each"] = function()
  eq(parse("graph TD\nA --- B\nA --- B\nB ==> A").edges, { "A>B head=none", "B>A line=thick" })
  eq(parse("graph TD\nA --> B\nA --- B").edges, { "A>B", "A>B head=none" })
  eq(parse("graph TD\nA --> B\nA ---> B").edges, { "A>B", "A>B length=2" })
  eq(parse("graph TD\nA & B --> C\nB -.-> C\nB --> C").edges, { "A>C", "B>C", "B>C line=dotted" })
end

T["edges"]["lead from a node to itself"] = function()
  eq(parse("graph TD\nA --> A"), { direction = "TB", nodes = { "A=A" }, edges = { "A>A" } })
  eq(parse("graph TD\nA -->|again| A\nA o--o A\nA o--o A").edges, { "A>A label=again", "A>A head=circle tail=circle" })
end

T["edges"]["have a label in bars after the link, or inside it"] = function()
  local links = {
    { "-->|yes|", "A>B label=yes" },
    { "--> |yes|", "A>B label=yes" },
    { '-->|"a | b"|', "A>B label=a | b" },
    { "-->|One<br>Two  lines|", "A>B label=One|Two lines" },
    { "---|yes|", "A>B head=none label=yes" },
    { "-.->|yes|", "A>B line=dotted label=yes" },
    { "==>|yes|", "A>B line=thick label=yes" },
    { "<-->|yes|", "A>B tail=arrow label=yes" },
    { "---->|No|", "A>B length=3 label=No" },
    { "-- yes -->", "A>B label=yes" },
    { '-- "a -- b" -->', "A>B label=a -- b" },
    { "-- This is the text! ---", "A>B head=none label=This is the text!" },
    { "-- No ---->", "A>B length=3 label=No" },
    { "-- yes --o", "A>B head=circle label=yes" },
    { "-. yes .->", "A>B line=dotted label=yes" },
    { "-. yes .-", "A>B line=dotted head=none label=yes" },
    { "== yes ==>", "A>B line=thick label=yes" },
    { "== yes ===", "A>B line=thick head=none label=yes" },
    { "-- #quot;yes#quot; -->", 'A>B label="yes"' },
  }
  for _, case in ipairs(links) do
    eq({ case[1], parse("graph TD\nA " .. case[1] .. " B").edges }, { case[1], { case[2] } })
  end
  eq(parse("graph LR\nA-- text -->B").edges, { "A>B label=text" })
  eq(parse("graph LR\nA---|This is the text|B").edges, { "A>B head=none label=This is the text" })
end

T["edges"]["have labels in a chain and from a group"] = function()
  eq(parse("graph LR\nA -- text --> B -- text2 --> C").edges, { "A>B label=text", "B>C label=text2" })
  eq(parse("graph TD\nA --> B -- yes --> C").edges, { "A>B", "B>C label=yes" })
  eq(parse("graph TD\nA & B -->|go| C").edges, { "A>C label=go", "B>C label=go" })
  eq(parse("graph TD\nA -->|yes| B\nA -->|no| B").edges, { "A>B label=yes", "A>B label=no" })
  eq(err_of("graph TD\nA -->|| B"), 'line 2: cannot parse "-->|| B"')
end

T["edges"]["need a node on both ends"] = function()
  eq(err_of("graph TD\nA -->"), "line 2: a link has no node after it")
  eq(err_of("graph TD\n--> B"), 'line 2: cannot parse "--> B"')
end

T["edges"]["take many statements on one line in linear time"] = function()
  local start = vim.uv.hrtime()
  eq(parse("flowchart TD\n" .. ("a-->b;"):rep(50000)).nodes, { "a=a", "b=b" })
  eq((vim.uv.hrtime() - start) / 1e9 < 5, true)
end

T["edges"]["stop the parse at an edge past the limit"] = function()
  local froms, tos = {}, {}
  for index = 1, 1000 do
    froms[index] = "A" .. index
    tos[index] = "B" .. index
  end
  local lines = { "graph TD", table.concat(froms, " & ") .. " --> " .. table.concat(tos, " & ") }
  local start = vim.uv.hrtime()
  eq(
    { flowchart.parse(lines, neovim, 100) },
    { nil, { kind = "too_large", message = "too large to draw (more than 100 edges)" } }
  )
  -- A million pairs would take a second.
  eq((vim.uv.hrtime() - start) / 1e6 < 100, true)
  local chain = { "graph TD", "a --> b & c & d" }
  eq(#assert(flowchart.parse(chain, neovim, 3)).edges, 3)
  eq(
    { flowchart.parse(chain, neovim, 2) },
    { nil, { kind = "too_large", message = "too large to draw (more than 2 edges)" } }
  )
  -- A node named twice in a group is linked once.
  eq(#assert(flowchart.parse({ "graph TD", "a & a & a --> b & b" }, neovim, 1)).edges, 1)
end

T["styles"] = MiniTest.new_set()

T["styles"]["are read and left out, up to the end of their statement"] = function()
  local source = table.concat({
    "graph LR",
    "id1(Start)-->id2(Stop)",
    "style id1 fill:#f9f,stroke:#333,stroke-width:4px",
    "style id2 fill:#bbf,stroke:#f66,stroke-width:2px,color:#fff,stroke-dasharray: 5 5",
    "classDef someclass fill:#f96;",
    "classDef foo,bar stroke:#f00",
    "class id1,id2 someclass",
    "linkStyle 0 stroke:#ff3,stroke-width:4px,color:red;",
    "linkStyle default interpolate cardinal",
    'click id1 callback "Tooltip for a callback"',
    'click id2 href "https://www.github.com" "Open this in a new tab" _blank',
    "A --> B; style A fill:#f00; B --> C",
    'click C href "https://example.com/?a=1;b=2" "A; tooltip"; C --> D',
    "classDef",
  }, "\n")
  eq(parse(source), {
    direction = "LR",
    nodes = { "id1=Start (round)", "id2=Stop (round)", "A=A", "B=B", "C=C", "D=D" },
    edges = { "id1>id2", "A>B", "B>C", "C>D" },
  })
end

T["styles"]["add the node a style is for"] = function()
  eq(parse("graph TD\nA --> B\nstyle C fill:#f00").nodes, { "A=A", "B=B", "C=C" })
  eq(parse("graph TD\nstyle C fill:#f00\nA --> C").nodes, { "C=C", "A=A" })
  -- Not in the subgraph it is written in, and not for the id of a subgraph.
  eq(parse("graph TD\nsubgraph one\n  a\n  style c fill:#f00\nend").subgraphs, { "one=one: a" })
  eq(parse("graph TD\nsubgraph one\n  a\nend\nstyle one fill:#f00").nodes, { "a=a" })
  eq(parse("graph TD\nstyle one fill:#f00\nsubgraph one\n  a\nend").nodes, { "a=a" })
end

T["styles"]["are for ids with a dash or a dot too"] = function()
  local source = "graph TD\nmy-node --> a.b\nstyle my-node fill:#fff\nclass my-node,a.b hot\n"
  eq(parse(source .. 'click my-node "https://example.com"').nodes, { "my-node=my-node", "a.b=a.b" })
  eq(parse("graph TD\nA\nstyle my-node fill:#fff").nodes, { "A=A", "my-node=my-node" })
  eq(parse("graph TD\nsubgraph my-sub\n  a\nend\nstyle my-sub fill:#f00").nodes, { "a=a" })
end

T["styles"]["are for ids with other signs too"] = function()
  for _, id in ipairs(SIGN_IDS) do
    local source = ('graph TD\n%s\nstyle %s fill:#fff\nclass %s x\nclick %s "https://a.b"'):format(id, id, id, id)
    eq(parse(source).nodes, { id .. "=" .. id })
  end
end

T["subgraphs"] = MiniTest.new_set()

T["subgraphs"]["are named by an id, an id and a title, a quoted title or words"] = function()
  local source = table.concat({
    "graph TD",
    "subgraph one",
    "  a",
    "end",
    "subgraph two [Second one]",
    "  b",
    "end",
    "subgraph three[Third]",
    "  c",
    "end",
    'subgraph four["A (quoted) [title]"]',
    "  d",
    "end",
    'subgraph "Quoted only"',
    "  e",
    "end",
    "subgraph Title with  spaces",
    "  f",
    "end",
    "subgraph six [one<br>two #amp; more]",
    "  g",
    "end",
  }, "\n")
  eq(parse(source).subgraphs, {
    "one=one: a",
    "two=Second one: b",
    "three=Third: c",
    "four=A (quoted) [title]: d",
    "Quoted only=Quoted only: e",
    "Title with spaces=Title with spaces: f",
    "six=one|two & more: g",
  })
end

T["subgraphs"]["may have an id with dashes or of several words before the title"] = function()
  local cases = {
    { "my-sub[Title]", "my-sub" },
    { "my.sub [Title]", "my.sub" },
    { "x-axis[Title]", "x-axis" },
    { "one two[Title]", "one two" },
    { 'one two three ["Title"]', "one two three" },
  }
  for _, case in ipairs(cases) do
    eq(parse("graph TB\nsubgraph " .. case[1] .. "\na\nend").subgraphs, { case[2] .. "=Title: a" })
  end
  eq(parse("graph TB\nsubgraph my-sub[Title]\na\nend\nb --> my-sub").edges, { "b>my-sub" })
  eq(parse("graph TB\nsubgraph o-one\na\nend\nb --> o-one").edges, { "b>o-one" })
end

T["subgraphs"]["may have an id with other signs, before a title or alone"] = function()
  for _, id in ipairs({ "a:b", "a::b", "A,B", "A#b", "A%b", "A&B", "A-", "-A", "&A" }) do
    eq(parse(("graph TB\nsubgraph %s[Title]\na\nend\nb --> %s"):format(id, id)), {
      direction = "TB",
      nodes = { "a=a", "b=b" },
      edges = { "b>" .. id },
      subgraphs = { id .. "=Title: a" },
    })
    eq(parse("graph TB\nsubgraph " .. id .. "\na\nend").subgraphs, { ("%s=%s: a"):format(id, id) })
  end
end

T["subgraphs"]["may have a quoted id before the title"] = function()
  for _, header in ipairs({ '"q r"[Title]', '"q r" [Title]', '"q r"["Title"]', '" q r "[Title];' }) do
    eq(parse("graph TB\nsubgraph " .. header .. "\na\nend").subgraphs, { "q r=Title: a" })
  end
  eq(parse('graph TB\nsubgraph "q"[Title]\na\nend\nb --> q').edges, { "b>q" })
  eq(err_of('graph TB\nsubgraph "q r"[Title] b\na\nend'), 'line 2: cannot parse "b"')
  eq(err_of('graph TB\nsubgraph "q r"[]\na\nend'), "line 2: a subgraph has an empty title")
  eq(err_of('graph TB\nsubgraph ""[Title]\na\nend'), "line 2: a subgraph has no name")
end

T["subgraphs"]["end their header at a semicolon, and statements may follow it"] = function()
  eq(parse("graph TB; subgraph one; a1-->a2; end").subgraphs, { "one=one: a1 a2" })
  eq(parse("graph TB\nsubgraph one [Title] ; a1\nend").subgraphs, { "one=Title: a1" })
  eq(parse('graph TB\nsubgraph "Quoted";a1;end').subgraphs, { "Quoted=Quoted: a1" })
  eq(parse("graph TB\nsubgraph Title with spaces ;a1\nend").subgraphs, { "Title with spaces=Title with spaces: a1" })
end

T["subgraphs"]["nest, and a node is a member of the first one to end that names it"] = function()
  local source = table.concat({
    "graph TD",
    "x --> b",
    "subgraph outer [Outer]",
    "  a --> b",
    "  subgraph inner [Inner]",
    "    b --> c",
    "  end",
    "  c --> d",
    "end",
    "subgraph other",
    "  d & x",
    "end",
  }, "\n")
  eq(parse(source), {
    direction = "TB",
    nodes = { "x=x", "b=b", "a=a", "c=c", "d=d" },
    edges = { "x>b", "a>b", "b>c", "c>d" },
    subgraphs = { "outer=Outer: a d", "inner<outer=Inner: b c", "other=other: x" },
  })
end

T["subgraphs"]["take the nodes named on either end of a link and in a group"] = function()
  local source = "graph LR\nsubgraph s\n  a & b --> c:::k\n  d[Text] ; e\nend\nf --> a"
  eq(parse(source).subgraphs, { "s=s: a b c d e" })
end

T["subgraphs"]["are ends of links, also written before them"] = function()
  local source = table.concat({
    "flowchart TB",
    "  c1-->a2",
    "  one --> two",
    "  subgraph one",
    "  a1-->a2",
    "  end",
    "  subgraph two",
    "  b1-->b2",
    "  end",
    "  two -.-> c1",
    "  one & c1 --- z",
  }, "\n")
  eq(parse(source), {
    direction = "TB",
    nodes = { "c1=c1", "a2=a2", "a1=a1", "b1=b1", "b2=b2", "z=z" },
    edges = {
      "c1>a2",
      "one>two",
      "a1>a2",
      "b1>b2",
      "two>c1 line=dotted",
      "one>z head=none",
      "c1>z head=none",
    },
    subgraphs = { "one=one: a1 a2", "two=two: b1 b2" },
  })
  -- Another link between the same ends.
  local edges = parse(source .. "\n  two --> c1").edges
  eq(edges[#edges], "two>c1")
end

T["subgraphs"]["nest a subgraph at the top in the first later one to end that names it"] = function()
  eq(parse("graph TD\nsubgraph one\n  a\nend\nsubgraph two\n  one\nend").subgraphs, { "two=two: ", "one<two=one: a" })
  -- A subgraph comes after the one it is in, also when it was written before it, and is in the
  -- first to end that names it.
  eq(
    parse("graph TD\nsubgraph one\n  a\nend\nsubgraph two\n  one --> b\nend\nsubgraph three\n  one\n  c\nend").subgraphs,
    {
      "two=two: b",
      "one<two=one: a",
      "three=three: c",
    }
  )
  -- Named before it is written, too; and not in a subgraph it is in itself.
  eq(parse("graph TD\nsubgraph two\n  one\n  b\nend\nsubgraph one\n  a\nend").subgraphs, {
    "two=two: b",
    "one<two=one: a",
  })
  eq(parse("graph TD\nsubgraph one\n  two\n  a\nend\nsubgraph two\n  one\n  b\nend").subgraphs, {
    "one=one: a",
    "two<one=two: b",
  })
  eq(parse("graph TD\nsubgraph x\n  subgraph y\n    x\n    a\n  end\nend").subgraphs, { "x=x: ", "y<x=y: a" })
  -- With several nested, those at the top keep their order, each followed by the ones in it, with theirs.
  local source = { "graph TD" }
  for _, id in ipairs({ "one", "two", "three", "four" }) do
    vim.list_extend(source, { "subgraph " .. id, "subgraph in_" .. id, id .. "1", "end", "end" })
  end
  vim.list_extend(source, { "subgraph five", "three", "one", "end", "subgraph six", "five", "end" })
  eq(parse(table.concat(source, "\n")).subgraphs, {
    "two=two: ",
    "in_two<two=in_two: two1",
    "four=four: ",
    "in_four<four=in_four: four1",
    "six=six: ",
    "five<six=five: ",
    "three<five=three: ",
    "in_three<three=in_three: three1",
    "one<five=one: ",
    "in_one<one=in_one: one1",
  })
  -- One nested this way is in the subgraph for the links to it.
  eq(
    err_of("graph TD\nsubgraph one\n  a\nend\nsubgraph two\n  one\nend\ntwo --> a"),
    "line 8: links between a subgraph and its own nodes are not supported yet"
  )
end

T["subgraphs"]["may be named like a node that a link names as a word"] = function()
  eq(parse("graph TD\nsubgraph x\nend --> b\nend").nodes, { "end=end", "b=b" })
  eq(parse("graph TD\nsubgraph --> b").nodes, { "subgraph=subgraph", "b=b" })
end

-- { what, source after the header, error }
local SUBGRAPH_ERRORS = {
  { "a subgraph without end", "subgraph one\na", "line 2: a subgraph is not closed" },
  { "an inner subgraph without end", "subgraph one\nsubgraph two\na\nend", "line 2: a subgraph is not closed" },
  { "an end without subgraph", "a\nend", "line 3: `end` without a subgraph" },
  { "an empty subgraph", "a\nsubgraph one\nend", "line 3: a subgraph is empty" },
  { "an empty subgraph in an empty one", "subgraph one\nsubgraph two\nend\nend", "line 2: a subgraph is empty" },
  { "a subgraph without a name", "subgraph\na\nend", "line 2: a subgraph has no name" },
  { "a subgraph with an empty title", "subgraph one[ ]\na\nend", "line 2: a subgraph has an empty title" },
  { "text after the title", "subgraph one[T] x\na\nend", 'line 2: cannot parse "x"' },
  { "brackets in a title of words", "subgraph one two(x)\na\nend", 'line 2: cannot parse "(x)"' },
  { "a link in the id before a title", "subgraph a --> b[T]\nc\nend", 'line 2: cannot parse "[T]"' },
  { "an open link in the id before a title", "subgraph a --- b[T]\nc\nend", 'line 2: cannot parse "[T]"' },
  { "a dotted link in the id before a title", "subgraph a-.-b[T]\nc\nend", 'line 2: cannot parse "[T]"' },
  { "a thick link in the id before a title", "subgraph a === b[T]\nc\nend", 'line 2: cannot parse "[T]"' },
  { "a markdown title", 'subgraph one["`**b**`"]\na\nend', "line 2: markdown strings are not supported yet" },
  {
    "two subgraphs of one name",
    "subgraph one\na\nend\nsubgraph one\nb\nend",
    'line 5: two subgraphs are named "one"',
  },
  {
    "a node with text named like a subgraph",
    "one[Text]\nsubgraph one\na\nend",
    'line 3: "one" names a node and a subgraph',
  },
  {
    "a subgraph named like a node with text",
    "subgraph one\na\nend\none(Text)",
    'line 5: "one" names a node and a subgraph',
  },
  {
    "a direction with a statement after it on its line",
    "subgraph one\ndirection TD; a --> b\nend",
    "line 3: direction statements are not supported yet",
  },
  {
    "a direction with a statement before it on its line",
    "subgraph one\na --> b; direction TD\nend",
    "line 3: direction statements are not supported yet",
  },
  {
    "an unknown direction in a subgraph",
    "subgraph one\ndirection XY\na\nend",
    "line 3: direction statements are not supported yet",
  },
  {
    "a link to its own node",
    "subgraph one\na\nend\na --> one",
    "line 5: links between a subgraph and its own nodes are not supported yet",
  },
  {
    "a link from its own node",
    "subgraph one\na --> one\nend",
    "line 3: links between a subgraph and its own nodes are not supported yet",
  },
  {
    "a link to a nested subgraph",
    "subgraph one\nsubgraph two\na\nend\nend\none --> two",
    "line 7: links between a subgraph and its own nodes are not supported yet",
  },
  {
    "a link to a node of a nested subgraph",
    "subgraph one\nsubgraph two\na\nend\nend\na -.- one",
    "line 7: links between a subgraph and its own nodes are not supported yet",
  },
  {
    "a self-loop of a subgraph",
    "subgraph one\na\nend\none --> one",
    "line 5: links from a subgraph to itself are not supported yet",
  },
}

for _, case in ipairs(SUBGRAPH_ERRORS) do
  T["subgraphs"]["reject " .. case[1]] = function()
    eq(err_of("graph TD\n" .. case[2]), case[3])
  end
end

T["comments"] = MiniTest.new_set()

T["comments"]["are left out"] = function()
  eq(parse("%% first\ngraph TD\n  %% indented\nA --> B\n%%{init: {}}%%").edges, { "A>B" })
end

T["comments"]["end a line"] = function()
  eq(parse("graph TD %% one\nA --> B %% two\nB --> C; %% three").edges, { "A>B", "B>C" })
end

T["comments"]["do not start in the text of a node or a link"] = function()
  local source = 'graph TD\nA[50 %% off] -->|a %% b| B("a %% b") -- "a %% b" --> C{100%%}'
  eq(parse(source).nodes, { "A=50 %% off", "B=a %% b (round)", "C=100%% (rhombus)" })
  eq(parse(source).edges, { "A>B label=a %% b", "B>C label=a %% b" })
end

T["direction in a subgraph"] = MiniTest.new_set()

-- { name, source }: each is read as if it had no `direction`. Mermaid 13 draws each one in the direction of the header.
local SAME_DIRECTION = {
  { "that is the diagram's", "graph LR\nsubgraph one\ndirection LR\na --> b\nend" },
  { "by its other name", "graph TB\nsubgraph one\ndirection TD\na --> b\nend" },
  { "that a later one replaces", "graph LR\nsubgraph one\ndirection TB\na --> b\ndirection LR\nend" },
  { "with a semicolon", "graph LR\nsubgraph one\ndirection LR;\na --> b\nend" },
  { "of nested subgraphs", "graph LR\nsubgraph one\ndirection LR\nsubgraph two\ndirection LR\na\nend\nend" },
  { "that a link into it crosses", "graph LR\nsubgraph one\ndirection TB\na --> b\nend\nc --> a" },
  { "that a link out of it crosses", "graph LR\nsubgraph one\ndirection TB\na --> b\nend\nb --> c" },
  { "that a link before it crosses", "graph LR\nc --> a\nsubgraph one\ndirection TB\na --> b\nend" },
  { "that a link in it crosses", "graph LR\nx\nsubgraph two\nc\nend\nsubgraph one\ndirection TB\na --> c\nend" },
  {
    "that a link to another subgraph crosses",
    "graph LR\nsubgraph one\ndirection TB\na --> b\nend\nsubgraph two\nc\nend\na --> two",
  },
  {
    "of two subgraphs that a link crosses",
    "graph LR\nsubgraph one\ndirection TB\nsubgraph two\ndirection BT\na --> b\nend\nend\nc --> a",
  },
  {
    "that is the diagram's, in a crossed subgraph with another one",
    "graph LR\nsubgraph one\ndirection TB\nsubgraph two\ndirection LR\na --> b\nend\nc\nend\nd --> c",
  },
  {
    "of a subgraph that another one names later",
    "graph LR\nsubgraph one\ndirection TB\na\nend\nsubgraph two\none\nb\nend\na --> b",
  },
}

for _, case in ipairs(SAME_DIRECTION) do
  T["direction in a subgraph"]["is accepted: one " .. case[1]] = function()
    local graph = parse(case[2])
    eq(graph.err, nil)
    eq(graph, parse((case[2]:gsub("\ndirection [^\n]*", ""))))
    for _, subgraph in ipairs(assert(flowchart.parse(vim.split(case[2], "\n", { plain = true }), neovim)).subgraphs) do
      eq(subgraph.direction, nil)
    end
  end
end

-- { name, source, the direction of each subgraph that has its own }
local OWN_DIRECTION = {
  { "without links", "graph TB\nsubgraph one\ndirection LR\na\nend", { one = "LR" } },
  { "that replaces the diagram's", "graph LR\nsubgraph one\ndirection LR\na\ndirection TB\nend", { one = "TB" } },
  { "by its other name", "graph LR\nsubgraph one\ndirection TD\na\nend", { one = "TB" } },
  {
    "with links in the subgraph only",
    "graph LR\nsubgraph one\ndirection TB\na --> b\nend\nc --> d",
    { one = "TB" },
  },
  {
    "with a link to the subgraph itself",
    "graph LR\nsubgraph one\ndirection TB\na --> b\nend\nc --> one",
    { one = "TB" },
  },
  {
    "when a link crosses only the subgraph in it",
    "graph LR\nsubgraph one\ndirection TB\nsubgraph two\ndirection LR\na --> b\nend\nc --> a\nend",
    { one = "TB" },
  },
  {
    "in a crossed subgraph",
    "graph LR\nsubgraph one\ndirection TB\nsubgraph two\ndirection TB\na --> b\nend\nc\nend\nd --> c",
    { two = "TB" },
  },
  {
    "of the outer one of two alike",
    "graph TB\nsubgraph one\nsubgraph two\ndirection LR\na\nend\ndirection LR\nend",
    { one = "LR" },
  },
  {
    "of the second subgraph, the first being crossed",
    "graph LR\nsubgraph one\ndirection TB\na\nend\nsubgraph two\ndirection TB\nb\nend\nc --> a",
    { two = "TB" },
  },
  {
    "that is the diagram's, in a subgraph with another one",
    "graph LR\nsubgraph one\ndirection TB\nsubgraph two\ndirection LR\na\nend\nend",
    { one = "TB", two = "LR" },
  },
}

for _, case in ipairs(OWN_DIRECTION) do
  T["direction in a subgraph"]["is kept: one " .. case[1]] = function()
    local graph = assert(flowchart.parse(vim.split(case[2], "\n", { plain = true }), neovim))
    local own = {}
    for _, subgraph in ipairs(graph.subgraphs) do
      own[subgraph.id] = subgraph.direction
    end
    eq(own, case[3])
  end
end

T["unsupported syntax"] = MiniTest.new_set()

local SEVERAL_LINES = "line 2: quoted texts of several lines are not supported yet"
local UNQUOTED_LINES = "line 2: texts of several lines are not supported yet"

-- Every construct this package does not draw yet is an error that names its line, never a guess.
local UNSUPPORTED = {
  { "a double circle", "A(((text)))", "line 2: node shapes are not supported yet" },
  { "an ellipse", "A(-text-)", "line 2: node shapes are not supported yet" },
  { "a parallelogram", "A[/text/]", "line 2: node shapes are not supported yet" },
  { "a trapezoid", "A[\\text/]", "line 2: node shapes are not supported yet" },
  { "a flag", "A>text]", "line 2: node shapes are not supported yet" },
  { "a shape object", "A@{ shape: rect }", "line 2: node shapes are not supported yet" },
  { "a shape after a link", "A --> B[/text/]", "line 2: node shapes are not supported yet" },
  { "a markdown string", 'A["`**bold**`"]', "line 2: markdown strings are not supported yet" },
  { "a label without the end of its link", "A -- yes B", 'line 2: cannot parse "-- yes B"' },
  { "a label in bars without the closing bar", "A -->|yes B", 'line 2: cannot parse "-->|yes B"' },
  { "an invisible link", "A ~~~ B", "line 2: invisible links are not supported yet" },
  { "an edge id", "A e1@--> B", "line 2: edge ids are not supported yet" },
  { "an edge id with a dash", "A e-1@--> B", "line 2: edge ids are not supported yet" },
  { "a direction statement", "direction LR", "line 2: direction statements are not supported yet" },
  { "text after a node", "A B", 'line 2: cannot parse "B"' },
  { "text after a label", "A[a]b", 'line 2: cannot parse "b"' },
  { "a dash without a link", "A - B", 'line 2: cannot parse "- B"' },
  { "other text", "=", 'line 2: cannot parse "="' },
  { "a label of several lines", 'A["first\nsecond"]', SEVERAL_LINES },
  { "a round label of several lines", 'A("first\nsecond\nthird") --> B', SEVERAL_LINES },
  { "a label of several lines in bars", 'A -->|"first\nsecond"| B', SEVERAL_LINES },
  { "a label of several lines in a link", 'A -- "first\nsecond" --> B', SEVERAL_LINES },
  { "a label of several lines in a dotted link", 'A -. "first\nsecond" .-> B', SEVERAL_LINES },
  { "a title of several lines", 'subgraph a["first\nsecond"]\nb\nend', SEVERAL_LINES },
  { "a quoted name of several lines", 'subgraph "first\nsecond"\nb\nend', SEVERAL_LINES },
  { "a label of several lines in a thick link", 'A == "first\nsecond" ==> B', SEVERAL_LINES },
  { "a quote before another text", 'A["Start]\nB["Done"]', 'line 2: cannot parse "["Start]"' },
  { "a quote before a name", 'subgraph "one\nA["x"]\nend', 'line 2: cannot parse ""one"' },
  { "a quoted name of several lines before a semicolon", 'subgraph "a\nb" ; c\nend', SEVERAL_LINES },
  { "a quote in a link before a text", 'A -- "yes --> B\nB["Done"]', 'line 2: cannot parse "-- "yes --> B"' },
  { "a quoted label that nothing closes", 'A["first\nB', 'line 2: cannot parse "["first"' },
  { "a quoted label in bars that nothing closes", 'A -->|"first| B\nC', 'line 2: cannot parse "-->|"first| B"' },
  { "a quoted label in a link that nothing closes", 'A -- "first --> B\nC', 'line 2: cannot parse "-- "first --> B"' },
  { "an unquoted title of several lines", "subgraph a[first\nsecond]\nb\nend", UNQUOTED_LINES },
  { "an unquoted title of several lines after a quoted id", 'subgraph "a"[first\nsecond]\nb\nend', UNQUOTED_LINES },
  { "an unquoted label of three lines", "A[first\n\nthird] --> B", UNQUOTED_LINES },
  { "an unquoted label that starts on the line below", "A[\nfirst]", UNQUOTED_LINES },
  { "an unquoted label of several lines in bars", "A -->|first\nsecond| B", UNQUOTED_LINES },
  { "an unquoted label of several lines in a link", "A -- first\nsecond --> B", UNQUOTED_LINES },
  { "one with a bracket", "A -- first\nB[x] --- C", UNQUOTED_LINES },
  { "an unquoted label of several lines in a dotted link", "A -. first\nsecond .-> B", UNQUOTED_LINES },
  { "an unquoted label of several lines in a thick link", "A == first\nsecond ==> B", UNQUOTED_LINES },
  { "an unquoted label that nothing closes", "A[first\nB", 'line 2: cannot parse "[first"' },
  { "an unquoted label before another bracket", "A[first\nB[second]", 'line 2: cannot parse "[first"' },
  { "an unquoted label with another closer", "A[first\nsecond)", 'line 2: cannot parse "[first"' },
  { "an unquoted label before a quote", 'A[first\n"second"]', 'line 2: cannot parse "[first"' },
  { "an unquoted title that nothing closes", "subgraph a[first\nb\nend", 'line 2: cannot parse "[first"' },
  { "an unquoted label in bars that nothing closes", "A -->|first\nB", 'line 2: cannot parse "-->|first"' },
  { "one before a bracket", "A -->|first\nB[x] -->|y| C", 'line 2: cannot parse "-->|first"' },
  { "an unquoted label in a link that nothing closes", "A -- first\nB", 'line 2: cannot parse "-- first"' },
  { "one before another link with a label", "A -- first\nB -- y --> C", 'line 2: cannot parse "-- first"' },
  { "one before a quoted label", 'A -- first\nB -- "y" --> C', 'line 2: cannot parse "-- first"' },
}

-- Every shape that is drawn.
for _, brackets in ipairs({ "[ ]", "( )", "{ }", "([ ])", "[[ ]]", "[( )]", "(( ))", "{{ }}" }) do
  local opener, closer = brackets:match("^(%S+) (%S+)$")
  local source = ("A%sfirst\nsecond%s"):format(opener, closer)
  UNSUPPORTED[#UNSUPPORTED + 1] = { "an unquoted label of several lines in " .. brackets, source, UNQUOTED_LINES }
end

for _, case in ipairs(UNSUPPORTED) do
  T["unsupported syntax"]["rejects " .. case[1]] = function()
    eq(err_of("graph TD\n" .. case[2]), case[3])
  end
end

T["unsupported syntax"]["names the line of the construct"] = function()
  eq(err_of("graph TD\nA --> B\n\n%% comment\nB ~~~ C"), "line 5: invisible links are not supported yet")
end

T["unsupported syntax"]["quotes only the start of a long piece of text"] = function()
  eq(err_of("graph TD\nA ? and then a lot more text follows"), 'line 2: cannot parse "? and then a lot mor…"')
end

T["other diagrams"] = MiniTest.new_set()

T["other diagrams"]["are not flowcharts"] = function()
  eq(err_of("sequenceDiagram\n  Alice->>Bob: Hi"), '"sequenceDiagram" is not supported')
  eq(err_of("stateDiagram-v2\n  [*] --> A"), '"stateDiagram-v2" is not supported')
  eq(err_of("pie title Pets"), '"pie" is not supported')
  eq(err_of("GRAPH TD\nA"), '"GRAPH" is not supported')
end

T["other diagrams"]["have no nodes when they are empty"] = function()
  eq(err_of(""), "the diagram is empty")
  eq(err_of("\n%% only a comment\n"), "the diagram is empty")
  eq(err_of("flowchart TD"), "the diagram has no nodes")
  eq(err_of("graph LR\n%% nothing\n;"), "the diagram has no nodes")
end

T["graph"] = MiniTest.new_set()

T["graph"]["adds the nodes of an edge and keeps an edge once"] = function()
  local graph = Graph.new("LR")
  eq(graph:add_edge("a", "b"), true)
  eq(graph:add_edge("a", "b"), false)
  graph:add_node("a", { "First", "node" })
  eq(graph.direction, "LR")
  eq(graph.nodes, {
    { id = "a", label = { "First", "node" }, shape = "rect" },
    { id = "b", label = { "b" }, shape = "rect" },
  })
  eq(graph.edges, { { from = "a", to = "b", line = "normal", head = "arrow", length = 1 } })
  eq(graph:node("b"), { id = "b", label = { "b" }, shape = "rect" })
  eq(graph:node("c"), nil)
end

T["graph"]["gives a node a new label or shape and keeps the other"] = function()
  local graph = Graph.new()
  graph:add_node("a", nil, "circle")
  graph:add_node("a", { "A" })
  eq(graph:node("a"), { id = "a", label = { "A" }, shape = "circle" })
  graph:add_node("a", nil, "hexagon")
  eq(graph:node("a"), { id = "a", label = { "A" }, shape = "hexagon" })
end

T["graph"]["adds an edge as it looks, and others between the same nodes that look different"] = function()
  local graph = Graph.new()
  eq(graph:add_edge("a", "b", { line = "thick", tail = "circle", head = "circle", length = 2 }), true)
  -- Options without a head: an end without one.
  eq(graph:add_edge("b", "c", {}), true)
  eq(graph.edges, {
    { from = "a", to = "b", line = "thick", head = "circle", tail = "circle", length = 2 },
    { from = "b", to = "c", line = "normal", length = 1 },
  })
  eq(graph:add_edge("a", "b", { line = "thick", tail = "circle", head = "circle", length = 2 }), false)
  eq(graph:add_edge("a", "b"), true)
  eq(graph:add_edge("b", "c", { label = { "x" } }), true)
  eq(graph:add_edge("b", "c", { label = { "x" } }), false)
  -- The other way round is another edge, and so is one from a node to itself.
  eq(graph:add_edge("b", "a"), true)
  eq(graph:add_edge("a", "a"), true)
  eq(graph:add_edge("a", "a"), false)
  eq(#graph.edges, 6)
end

T["graph"]["is top-down by default"] = function()
  eq(Graph.new().direction, "TB")
end

T["graph"]["nests subgraphs and keeps a node in one of them"] = function()
  local graph = Graph.new()
  local outer = assert(graph:add_subgraph("outer", { "Outer" }))
  local inner = assert(graph:add_subgraph("inner", nil, outer))
  eq({ graph:add_subgraph("outer") }, { nil, { kind = "unsupported", message = 'two subgraphs are named "outer"' } })
  graph:add_node("a")
  graph:add_node("b")
  eq({ graph:add_subgraph("a") }, { nil, { kind = "unsupported", message = '"a" names a node and a subgraph' } })
  eq(graph:add_member(inner, "a"), true)
  eq(graph:add_member(outer, "a"), false)
  eq(graph:add_member(outer, "missing"), false)
  eq(graph:add_member(outer, "b"), true)
  eq(graph:subgraph_of("a"), inner)
  eq(graph:subgraph_of("c"), nil)
  eq(graph:subgraph("inner"), inner)
  eq({ inner.id, inner.title, inner.parent, inner.nodes }, { "inner", { "inner" }, outer, { "a" } })
  eq({ outer.title, outer.children[1] == inner, outer.nodes }, { { "Outer" }, true, { "b" } })
  eq({ Graph.within(inner, outer), Graph.within(outer, inner), Graph.within(nil, outer) }, { true, false, false })
  eq(#graph.subgraphs, 2)
end

T["graph"]["takes an id of a subgraph in an edge as the subgraph, and removes a node"] = function()
  local graph = Graph.new()
  local one = assert(graph:add_subgraph("one"))
  graph:add_node("a")
  graph:add_member(one, "a")
  eq(graph:add_edge("x", "one"), true)
  eq(#graph.nodes, 2)
  eq(graph:node("one"), nil)
  graph:remove_node("a")
  eq({ #graph.nodes, one.nodes, graph:subgraph_of("a") }, { 1, {}, nil })
  -- Its edges stay.
  eq(#graph.edges, 1)
end

return T
