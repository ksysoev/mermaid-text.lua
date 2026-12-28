-- The block diagrams: the parser (lua/mermaid_text/block.lua), the grid (lua/mermaid_text/block_layout.lua) and the
-- paths of the links (lua/mermaid_text/block_router.lua). The examples of Mermaid's documentation are in
-- tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local block = require("mermaid_text.block")
local block_layout = require("mermaid_text.block_layout")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local function source_of(body)
  return "block\n" .. body
end

local function render(body, limits)
  return mermaid.render(source_of(body), { measure = neovim, limits = { block = limits } })
end

-- The drawing of a diagram, `body` being its lines after the keyword.
local function draw(body)
  local diagram, err = render(body)
  return table.concat(assert(diagram, err and err.message).lines, "\n")
end

-- `lines` without the line breaks around them, to compare with `draw()`.
local function drawing(lines)
  return (lines:gsub("\n$", ""))
end

local function parse(body)
  local source = assert(read(source_of(body), neovim))
  local diagram, err = block.parse(source.lines, neovim)
  return assert(diagram, err and err.message)
end

-- The blocks of a composite as text: "id kind shape label :span", those of one in brackets after it.
local function blocks(parent)
  return vim.tbl_map(function(child)
    if child.kind == "space" then
      return "space " .. child.cells
    end
    local label = child.label and table.concat(child.label, "|") or "-"
    local shape = child.kind == "leaf" and child.shape or child.kind
    local text = ("%s %s %s"):format(child.id or "-", shape, label) .. (child.span > 1 and " :" .. child.span or "")
    if child.kind == "arrow" then
      local sides = vim.tbl_keys(child.directions)
      table.sort(sides)
      text = text .. " " .. table.concat(sides, ",")
    elseif child.kind == "composite" then
      text = text .. " [" .. table.concat(blocks(child), "; ") .. "]"
    end
    return text
  end, parent.children)
end

-- The links of a diagram as text: "a arrow>arrow b normal label".
local function edges(diagram)
  return vim.tbl_map(function(edge)
    local label = edge.label and table.concat(edge.label, "|") or "-"
    local ends = (edge.tail or "") .. ">" .. (edge.head or "")
    return ("%s %s %s %s %s"):format(edge.from.id, ends, edge.to.id, edge.line, label)
  end, diagram.edges)
end

T["parser"] = MiniTest.new_set()

-- { name, body, blocks }
local BLOCKS = {
  { "reads blocks one after another", "a b\nc", { "a rect a", "b rect b", "c rect c" } },
  { "ends a statement at a semicolon", "a;b; c;", { "a rect a", "b rect b", "c rect c" } },
  {
    "reads the shapes",
    'a["1"] b("2") c(["3"]) d[["4"]] e[("5")] f(("6")) g{"7"} h{{"8"}}',
    {
      "a rect 1",
      "b round 2",
      "c stadium 3",
      "d subroutine 4",
      "e cylinder 5",
      "f circle 6",
      "g rhombus 7",
      "h hexagon 8",
    },
  },
  { "reads a shape and a span on the lines below", 'a\n["x"]\n:2', { "a rect x :2" } },
  { "reads the lines and entity codes of a label", 'a["x<br>#35;1 &lt;b&gt;"]', { "a rect x|#1 <b>" } },
  { "shows the id for an empty text, nothing for a blank one", 'a("") b[" "]', { "a round a", "b rect " } },
  { "reads spans, 0 as 1", "a:3 b:0", { "a rect a :3", "b rect b" } },
  { "drops the span of a block with a link", "a:2 --> b", { "a rect a", "b rect b" } },
  { "reads spaces", "space a space:3", { "space 1", "a rect a", "space 3" } },
  {
    "takes words that start like a keyword as ids",
    "ending space1 blockArrowId columnsA styles click",
    {
      "ending rect ending",
      "space1 rect space1",
      "blockArrowId rect blockArrowId",
      "columnsA rect columnsA",
      "styles rect styles",
      "click rect click",
    },
  },
  { "takes `columns` without a number as an id", "columns a", { "columns rect columns", "a rect a" } },
  { "takes x and o before a link as blocks", "a x--o b", { "a rect a", "x rect x", "b rect b" } },
  {
    "reads block arrows",
    'a<["x"]>(right) b<["y"]>(x, down) c<["z"]> ( up,left )',
    { "a arrow x right", "b arrow y down,left,right", "c arrow z left,up" },
  },
  {
    "reads blocks in blocks, with and without a name",
    'block\na\nend\nblock:g["G"]:2\nblock:h b end\nend',
    { "- composite - [a rect a]", "g composite G :2 [h composite - [b rect b]]" },
  },
  {
    "keeps a block where it is named first, with the last shape and text",
    'a b a("x") b --> a',
    { "a round x", "b rect b" },
  },
  {
    "makes a block that was named before a composite in its place",
    "a b block:a c end",
    {
      "a composite - [c rect c]",
      "b rect b",
    },
  },
}

for _, case in ipairs(BLOCKS) do
  T["parser"][case[1]] = function()
    eq(blocks(parse(case[2]).root), case[3])
  end
end

T["parser"]["takes the last number of columns, 0 and auto as none"] = function()
  eq(parse("columns 2 a columns 3").root.columns, 3)
  eq(parse("columns\n2 a").root.columns, 2)
  eq(parse("columns 2 a columns auto").root.columns, nil)
  eq(parse("columns 2 a columns 0").root.columns, nil)
end

T["parser"]["ignores a click with a callback, and takes other words after `click` as blocks"] = function()
  for _, click in ipairs({ "click a callback", 'click a callback "tip"', "click a callback;", "click a my_app.show" }) do
    eq(blocks(parse("a\n" .. click .. "\nb").root), { "a rect a", "b rect b" })
  end
  local ids = { "click rect click", "a rect a", "b rect b", "c rect c" }
  eq(blocks(parse("click a b c").root), ids)
  eq(blocks(parse("a;b;c; click a b").root), { "a rect a", "b rect b", "c rect c", "click rect click" })
  eq(blocks(parse("block\nclick a end").root), { "- composite - [click rect click; a rect a]" })
end

T["parser"]["reads statements on the line of the keyword"] = function()
  local source = assert(read("block-beta columns 2 a --> b", neovim))
  local diagram = assert(block.parse(source.lines, neovim))
  eq({ diagram.root.columns, blocks(diagram.root) }, { 2, { "a rect a", "b rect b" } })
end

-- { link, how it reads }
local LINKS = {
  { "-->", ">arrow", "normal", "-" },
  { "---->", ">arrow", "normal", "-" },
  { "---", ">", "normal", "-" },
  { "--x", ">cross", "normal", "-" },
  { "--o", ">circle", "normal", "-" },
  { "<-->", "arrow>arrow", "normal", "-" },
  { "==>", ">arrow", "thick", "-" },
  { "===", ">", "thick", "-" },
  { "-.->", ">arrow", "dotted", "-" },
  { "-..-", ">", "dotted", "-" },
  { '-- "x" -->', ">arrow", "normal", "x" },
  { '--"x<br>y"---', ">", "normal", "x|y" },
  { '== "x" ==>', ">arrow", "thick", "x" },
  { '-. "x" .->', ">arrow", "dotted", "x" },
  { '<-- "x" -->', "arrow>arrow", "normal", "x" },
  { '-- "x" o--x', "circle>cross", "normal", "x" },
  { '-- " " -->', ">arrow", "normal", "-" },
  { '--\n"x"\n-->\n', ">arrow", "normal", "x" },
}

for _, case in ipairs(LINKS) do
  T["parser"]["reads the link " .. case[1]] = function()
    eq(edges(parse("a " .. case[1] .. " b")), { ("a %s b %s %s"):format(case[2], case[3], case[4]) })
  end
end

T["parser"]["reads a chain of links"] = function()
  eq(edges(parse("a --> b --- c\nc --> a")), {
    "a >arrow b normal -",
    "b > c normal -",
    "c >arrow a normal -",
  })
end

T["parser"]["reads the directions of a block arrow over several lines"] = function()
  for _, directions in ipairs({ "(right,\nleft)", "\n(right, left)", "(\nright\n,\nleft\n)", "(right\nleft)" }) do
    eq(blocks(parse('a<["x"]>' .. directions .. " b").root), { "a arrow x left,right", "b rect b" })
  end
end

T["parser"]["ignores styling"] = function()
  local plain = "a --> b"
  local styled = table.concat({
    'a:::one --> b("b"):::two-three',
    "classDef one fill:#fff,stroke:#333;",
    "class a,b one",
    "style a fill:#969,stroke-dasharray: 5 5",
    "linkStyle 0 stroke:red",
    'click a "https://example.com" "tip"',
    'click a href "https://example.com" _blank',
    "click a call go()",
  }, "\n")
  eq(edges(parse(styled)), edges(parse(plain)))
  eq(blocks(parse(styled).root), { "a rect a", "b round b" })
  -- An icon is text, as in the other types.
  eq(blocks(parse('a["fa:fa-car Car"]').root), { "a rect fa:fa-car Car" })
end

T["parser"]["ignores a class with any character of an id of a flowchart"] = function()
  for _, class in ipairs({ "b:c", "b::c", "c&B", "a,b", "b.c", "b#c", "b-", "-b", "é", "b:2c" }) do
    for _, body in ipairs({ "A:::%s --> D", "A --> D:::%s", 'A:::%s["A"] --> D', 'A["A"]:::%s --> D' }) do
      local diagram = parse(body:format(class))
      eq(blocks(diagram.root), { "A rect A", "D rect D" })
      eq(edges(diagram), { "A >arrow D normal -" })
    end
  end
  eq(edges(parse("a:::foo-->b:::my-class---c:::d:e-.->a")), {
    "a >arrow b normal -",
    "b > c normal -",
    "c >arrow a dotted -",
  })
end

T["parser"]["reads the span after a class, also one with a colon"] = function()
  for _, body in ipairs({ "a:::b:2", "a:::b:c:2", 'a:::b["a"]:2', 'a["a"]:::b:2', "a:::b:2:::c", "a:2:::b:c" }) do
    eq(blocks(parse(body).root), { "a rect a :2" })
  end
  -- As without a class, a block with a link loses it.
  eq(blocks(parse("a:::b:2-->c").root), { "a rect a", "c rect c" })
end

T["errors"] = MiniTest.new_set()

-- { body, kind, message }
local ERRORS = {
  { "", "syntax", "the diagram has no blocks" },
  { "space:3", "syntax", "the diagram has no blocks" },
  { "a - b", "syntax", 'line 2: cannot parse "- b"' },
  { "a\nb -> c", "syntax", 'line 3: cannot parse "-> c"' },
  { "a -->", "syntax", "line 2: a link has no block after it" },
  { "a -->\n\nend", "syntax", "line 2: a link has no block after it" },
  { "a class --> b", "syntax", 'line 2: cannot parse "class --> b"' },
  { "a style <--> b", "syntax", 'line 2: cannot parse "style <--> b"' },
  { 'a classDef == "x" ==> b', "syntax", 'line 2: cannot parse "classDef == "x" ==> …"' },
  { "linkStyle -.-> b", "syntax", 'line 2: cannot parse "linkStyle -.-> b"' },
  { "a --> space", "syntax", "line 2: a link has no block after it" },
  { "a::: --> b", "syntax", 'line 2: cannot parse "::: --> b"' },
  { "a::::2", "syntax", 'line 2: cannot parse "::::2"' },
  { "a --> b:2", "syntax", 'line 2: cannot parse ":2"' },
  { "a -- x --> b", "syntax", "line 2: the text of a link needs double quotes" },
  { 'a -- "x" b', "syntax", "line 2: a link with a text is not closed" },
  { "a[x]", "syntax", "line 2: the text of a block needs double quotes" },
  { 'a["x"', "syntax", 'line 2: cannot parse ""x""' },
  { 'a["x")', "syntax", 'line 2: cannot parse ""x")"' },
  { 'a["x', "syntax", "line 2: a quoted text is not closed" },
  { 'a<["x"]>', "syntax", "line 2: a block arrow has no direction" },
  { 'a<["x"]>()', "syntax", "line 2: a block arrow has no direction" },
  { 'a<["x"]>(north)', "syntax", 'line 2: cannot parse "north)"' },
  { "a\nend", "syntax", "line 3: `end` without a block" },
  { "block\nend", "syntax", "line 3: a block with an `end` has nothing in it" },
  { "a\nblock:b\nc", "syntax", "line 3: a block is not closed" },
  { "block: end", "syntax", "line 2: `block:` has no name after it" },
  { 'a>"x"]', "unsupported", "line 2: block shapes of this kind are not supported yet" },
  { 'a[/"x"/]', "unsupported", "line 2: block shapes of this kind are not supported yet" },
  { 'a((("x")))', "unsupported", "line 2: block shapes of this kind are not supported yet" },
  { 'a["`x`"]', "unsupported", "line 2: markdown strings are not supported yet" },
  { 'a -- "`x`" --> b', "unsupported", "line 2: markdown strings are not supported yet" },
  { 'a\nb["x\ny"]', "unsupported", "line 3: quoted texts of several lines are not supported yet" },
  { "a ~~~ b", "unsupported", "line 2: invisible links are not supported yet" },
  { "a -->|x| b", "unsupported", "line 2: texts of links between bars are not supported yet" },
  {
    'block:a\nb\nend\na("x")',
    "unsupported",
    "line 5: shapes of blocks with blocks in them are not supported yet",
  },
  {
    "block:a\nblock\nb\nend\nend\nb --> a",
    "unsupported",
    "line 7: links between a block and one in it are not supported yet",
  },
}

for _, case in ipairs(ERRORS) do
  T["errors"][("%s: %s"):format(case[2], vim.inspect(case[1]))] = function()
    eq({ render(case[1]) }, { nil, { kind = case[2], message = case[3] } })
  end
end

T["grid"] = MiniTest.new_set()

T["grid"]["wraps after the last column"] = function()
  eq(
    draw("columns 3\na b c d"),
    drawing([[
┌───┐  ┌───┐  ┌───┐
│ a │  │ b │  │ c │
└───┘  └───┘  └───┘

┌───┐
│ d │
└───┘
]])
  )
end

T["grid"]["has columns of one width, that of the widest block"] = function()
  eq(
    draw('columns 2\na["wide one"] b\nc d'),
    drawing([[
┌──────────┐  ┌──────────┐
│ wide one │  │    b     │
└──────────┘  └──────────┘

┌──────────┐  ┌──────────┐
│    c     │  │    d     │
└──────────┘  └──────────┘
]])
  )
end

T["grid"]["places spans, spaces and a block with columns of its own"] = function()
  eq(
    draw('columns 3\na:2 b\nspace block:g["G"]:2\ncolumns 2\nc d e:2\nend\nf'),
    drawing([[
┌──────────────┐  ┌─────┐
│      a       │  │  b  │
└──────────────┘  └─────┘

         ┌─ G ──────────┐
         │ ┌───┐  ┌───┐ │
         │ │ c │  │ d │ │
         │ └───┘  └───┘ │
         │              │
         │ ┌──────────┐ │
         │ │    e     │ │
         │ └──────────┘ │
         └──────────────┘

┌─────┐
│  f  │
└─────┘
]])
  )
end

T["grid"]["cuts a span to the columns left in its row"] = function()
  eq(
    draw("columns 2\na b:5 c:9"),
    drawing([[
┌───┐  ┌───┐
│ a │  │ b │
└───┘  └───┘

┌──────────┐
│    c     │
└──────────┘
]])
  )
end

T["grid"]["draws the shapes and texts of several lines in rows of one height"] = function()
  eq(
    draw('columns 4\na("1<br>2") b(["3"]) c[["4"]] d[("5")]\ne(("6")) f{"日本"} g{{"8"}} h[" "]'),
    drawing([[
╭──────╮  ╭──────╮  ┌┬────┬┐  ╭──────╮
│  1   │  (  3   )  ││ 4  ││  ├──────┤
│  2   │  (      )  ││    ││  │  5   │
╰──────╯  ╰──────╯  └┴────┴┘  ╰──────╯

 ╭────╮   ╱──────╲   ╱────╲   ┌──────┐
(  6   )  < 日本 >  <  8   >  │      │
 ╰────╯   ╲──────╱   ╲────╱   └──────┘
]])
  )
end

T["grid"]["draws block arrows with their directions"] = function()
  eq(
    draw('a<["a"]>(right) b<["b"]>(left) c<["c"]>(up) d<["d"]>(down) e<["e"]>(x) f<["f"]>(y) g<["g"]>(x, down)'),
    drawing([[
┌───┐  ┌───┐  ┌─▲─┐  ┌───┐  ┌───┐  ┌─▲─┐  ┌───┐
│ a ►  ◄ b │  │ c │  │ d │  ◄ e ►  │ f │  ◄ g ►
└───┘  └───┘  └───┘  └─▼─┘  └───┘  └─▼─┘  └─▼─┘
]])
  )
end

T["grid"]["shows the title of the front matter"] = function()
  local diagram = assert(mermaid.render("---\ntitle: T\n---\nblock\na"))
  eq(diagram.lines, { "  T", "┌───┐", "│ a │", "└───┘" })
end

T["links"] = MiniTest.new_set()

T["links"]["joins blocks side by side and above one another"] = function()
  eq(
    draw('columns 2\na b c space\na -- "x" --> b\na <-.-> c'),
    drawing([[
┌───┐       ┌───┐
│ a ├── x ─►│ b │
└───┘       └───┘
  ▲
  ▼
┌───┐
│ c │
└───┘
]])
  )
end

T["links"]["goes around the blocks between, with its label"] = function()
  eq(
    draw('a b c\na -- "skips b" --> c'),
    drawing([[
  ┌──── skips b ────┐
  │                 ▼
┌─┴─┐    ┌───┐    ┌───┐
│ a │    │ b │    │ c │
└───┘    └───┘    └───┘
]])
  )
end

T["links"]["crosses a frame and ends at one"] = function()
  eq(
    draw('block:g["G"]\na b\nend\nc\nb --> c\ng ==> c'),
    drawing([[
┌─ G ──────────────┐    ┌──────────────────┐
│                  │    │                  │
│  ┌───┐    ┌───┐  │    │                  │
│  │ a │    │ b ├─┐├━━━►│        c         │
│  └───┘    └───┘ └────►│                  │
│                  │    │                  │
└──────────────────┘    └──────────────────┘
]])
  )
end

T["links"]["goes from a block to itself"] = function()
  eq(
    draw('a\na -- "again" --> a\na --> a'),
    drawing([[
┌──┐
│  ▼
│┌───┐
└┤ a ├──────┐
 └───┘      │
  ▲         │
  └─ again ─┘
]])
  )
end

T["links"]["from a block to itself cross the frame around it for the label"] = function()
  eq(
    draw('block:g\na\nend\na -- "retry again" --> a'),
    drawing([[
┌─────────┐
│         │
│  ┌───┐  │
│  │ a ├────────────┐
│  └───┘  │         │
│   ▲     │         │
└───│─────┘         │
    └─ retry again ─┘
]])
  )
end

T["links"]["from a block to itself have a side of a corner each"] = function()
  eq(
    draw('a\na -- "one" --> a\na -- "two" --> a\na -- "three" --> a\na -- "four" --> a'),
    drawing([[
 ┌────────┐
 │       ┌│ one ─┐
four     ▼▼      │
 │      ┌─────┐  │
 │   ┌──┤  a  ├──┘
 └──────┤     ├───────┐
     │  └─────┘       │
     │      ▲▲      three
     └─ two │┘        │
            └─────────┘
]])
  )
end

T["links"]["from a wide block to itself are drawn in time"] = function()
  local started = vim.uv.hrtime()
  local diagram, err = render('a["' .. ("x"):rep(560) .. '"]' .. ('\na -- "label" --> a'):rep(10))
  assert(diagram, err and err.message)
  local elapsed = (vim.uv.hrtime() - started) / 1e6
  if elapsed > 3000 then
    error(("drawing ten links from a block to itself took %.0f ms"):format(elapsed), 0)
  end
end

T["links"]["draws two links there and back apart"] = function()
  eq(
    draw("a b\na --> b\nb --> a"),
    drawing([[
  ┌────────┐
  ▼        │
┌───┐    ┌─┴─┐
│ a ├───►│ b │
└───┘    └───┘
]])
  )
end

T["links"]["has a label of several lines"] = function()
  eq(
    draw('columns 1\na b\na -- "one<br>two lines" --> b'),
    drawing([[
  ┌───┐
  │ a │
  └─┬─┘
    │
   one
two lines
    ▼
  ┌───┐
  │ b │
  └───┘
]])
  )
end

T["links"]["keeps the labels of two links apart"] = function()
  eq(
    draw('columns 1\na b\na -- "one" --> b\nb -- "two" --> a'),
    drawing([[
   ┌───┐
 ┌►│ a │
 │ └─┬─┘
 │   │
 │  one
two  ▼
 │ ┌───┐
 └─┤ b │
   └───┘
]])
  )
end

T["links"]["meets the shapes at their sides"] = function()
  eq(
    draw('a{"q"} b[["s"]] c(("c")) d{{"h"}} e[("db")] f(["st"])\na --- b --- c --x d --o e --> f'),
    drawing([[
╱─────╲    ┌┬───┬┐     ╭───╮      ╱───╲     ╭─────╮    ╭─────╮
<  q  >────┤│ s │├────(  c  )───×<  h  >    ├─────┤    ( st  )
<     >    ││   ││    (     )    <     >───○│ db  ├───►(     )
╲─────╱    └┴───┴┘     ╰───╯      ╲───╱     ╰─────╯    ╰─────╯
]])
  )
end

T["links"]["leaves the arrowheads of a block arrow alone"] = function()
  eq(
    draw('a<["go"]>(right) b\na --> b'),
    drawing([[
  ┌─────────┐
  │         ▼
┌─┴──┐    ┌────┐
│ go ►    │ b  │
└────┘    └────┘
]])
  )
end

T["links"]["gives a block arrow to both sides a row for a link to itself"] = function()
  eq(
    draw('a<["x"]>(x)\na --> a'),
    drawing([[
  ┌──┐
  ▼  │
┌───┐│
│   ├┘
◄ x ►
│   │
└───┘
]])
  )
  eq(
    draw('a<["x"]>(x, y)\na -- "lab" --> a'),
    drawing([[
 ┌─ lab ─┐
 ▼       │
┌─▲─┐    │
│   ├────┘
◄ x ►
│   │
└─▼─┘
]])
  )
end

T["links"]["leaves the title of a frame alone, with or without heads"] = function()
  local head = 'block:g["A long title of the frame"]\na\nend'
  for _, link in ipairs({ '<-- "%s" ---', '-- "%s" -->', '-- "%s" ---', '<-- "%s" -->' }) do
    for _, label in ipairs({ "longer label", " " }) do
      local line = "\ng " .. link:format(label) .. " g"
      local diagram = assert(parse(head .. line:rep(3)))
      local canvas, err = block_layout.draw(diagram, neovim, { rows = 1000, columns = 700 }, 0)
      assert(canvas, link .. label .. (err and err.message or ""))
      local text = table.concat(canvas:lines(), "\n")
      eq({ link, text:find("┌─ A long title of the frame ", 1, true) ~= nil }, { link, true })
      -- Each end is at the border: a head beside it, or a joint in it.
      local ends = 0
      for _, glyph in ipairs({ "▲", "▼", "◄", "►", "├", "┤", "┬", "┴" }) do
        ends = ends + select(2, text:gsub(glyph, ""))
      end
      eq({ link, ends }, { link, 6 })
    end
  end
end

T["links"]["from a block to itself leave the short way to its neighbours"] = function()
  eq(
    draw("a b\na --> b\nb --> a\na --> a"),
    drawing([[
   ┌────────┐
   ▼        │
 ┌───┐    ┌─┴─┐
┌┤ a ├───►│ b │
│└───┘    └───┘
│  ▲
└──┘
]])
  )
end

T["links"]["there and back have room for their labels in a frame"] = function()
  eq(
    draw('block:g\ncolumns 1\na\nb\nend\na -- "request data" --> b\nb -- "second thing" --> a'),
    drawing([[
┌─────────────────────────────────┐
│                                 │
│              ┌───┐              │
│              │ a │◄────┐        │
│              └─┬─┘     │        │
│                │       │        │
│           request data │        │
│                ▼  second thing  │
│              ┌───┐     │        │
│              │ b ├─────┘        │
│              └───┘              │
│                                 │
└─────────────────────────────────┘
]])
  )
end

-- Two labels between two blocks, one line there and one back.
local function there_and_back(blocks_of, first, second)
  return ('%s\na -- "%s" --> b\nb -- "%s" --> a'):format(blocks_of, first, second)
end

T["links"]["there and back are drawn with labels of any length"] = function()
  -- The blocks, and the largest drawing for the labels: its columns without them, and its rows.
  local cases = {
    { "columns 1\na\nb", 14, 9 },
    { "a\nb", 16, 5 },
    { "block:g\ncolumns 1\na\nb\nend", 16, 15 },
    { "block:g\na\nb\nend", 22, 7 },
  }
  for _, case in ipairs(cases) do
    for first = 1, 24 do
      for second = 1, 24 do
        local body = there_and_back(case[1], ("x"):rep(first), ("y"):rep(second))
        local canvas, err = render(body)
        assert(canvas, body .. "\n" .. (err and err.message or ""))
        local columns = case[2] + 2 * math.max(first, second)
        assert(canvas.width <= columns and canvas.height <= case[3], body .. "\n" .. table.concat(canvas.lines, "\n"))
      end
    end
  end
end

T["links"]["is unsupported when there is no free path"] = function()
  -- A round side has one place for a line.
  local body = 'a(("x"))' .. ("\na --> a"):rep(5)
  local message = 'line %d: no free path for the link from "a" to "a"'
  local _, err = render(body)
  assert(err, "no error")
  eq({ err.kind, (err.message:gsub("^line %d+", "line %%d")) }, { "unsupported", message })
end

T["links"]["are too large to draw when the search for their paths gives up"] = function()
  local body = "columns 3\na b c d e f g h i" .. ("\na --> e"):rep(99) .. "\ne --> i"
  local message = "too large to draw (gave up on the paths of 100 links)"
  eq({ render(body) }, { nil, { kind = "too_large", message = message } })
end

-- What a reader sees in a drawing: a walk along each line, from both of its ends, with no knowledge of the layout.
local STEP = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }
local BACK = { up = "down", down = "up", left = "right", right = "left" }
local HEADS = { up = "▲", down = "▼", left = "◄", right = "►" }
-- The sides each glyph of a line goes to.
local SIDES = {
  ["│"] = { up = true, down = true },
  ["─"] = { left = true, right = true },
  ["┌"] = { down = true, right = true },
  ["┐"] = { down = true, left = true },
  ["└"] = { up = true, right = true },
  ["┘"] = { up = true, left = true },
  ["├"] = { up = true, down = true, right = true },
  ["┤"] = { up = true, down = true, left = true },
  ["┬"] = { left = true, right = true, down = true },
  ["┴"] = { left = true, right = true, up = true },
}

-- The boxes of a drawing by their text, `ids` being those texts: the cells between the borders around it.
local function find_boxes(canvas, ids)
  local boxes = {}
  for y, row in ipairs(canvas:chunks()) do
    local x = 0
    for _, chunk in ipairs(row) do
      local id = vim.trim(chunk[1])
      if chunk[2] == "text" and ids[id] then
        eq({ id, boxes[id] }, { id, nil })
        local box = {}
        for side, step in pairs(STEP) do
          local at = { x, y - 1 }
          while select(2, canvas:get(at[1], at[2])) ~= "node" do
            at = { at[1] + step[1], at[2] + step[2] }
          end
          box[side] = step[1] ~= 0 and at[1] or at[2]
        end
        boxes[id] = box
      end
      x = x + neovim.width(chunk[1])
    end
  end
  return boxes
end

-- Follow the line from the cell at `x`, `y`, that it entered to `side`, to a box. Returns the box, whether the line has
-- a head there, and the label it went through; nil for a line that ends anywhere else.
local function follow(canvas, box_at, x, y, side)
  local label, headed
  for _ = 1, 5000 do
    local glyph, kind = canvas:get(x, y)
    if box_at(x, y) then
      return box_at(x, y), headed, label
    elseif kind == "text" then
      local first, last = x, x
      while select(2, canvas:get(first - 1, y)) == "text" do
        first = first - 1
      end
      while select(2, canvas:get(last + 1, y)) == "text" do
        last = last + 1
      end
      local glyphs = {}
      for at = first, last do
        glyphs[#glyphs + 1] = canvas:get(at, y)
      end
      if label then
        return nil
      end
      label = vim.trim(table.concat(glyphs))
      x = side == "right" and last or side == "left" and first or x
    elseif glyph == HEADS[side] then
      headed = true
    elseif glyph == HEADS[BACK[side]] or not SIDES[glyph] or kind ~= "edge" then
      return nil
    elseif SIDES[glyph][BACK[side]] then
      local entered = BACK[side]
      for next_side in pairs(SIDES[glyph]) do
        side = next_side ~= entered and next_side or side
      end
    end
    x, y = x + STEP[side][1], y + STEP[side][2]
  end
  return nil
end

-- The links a reader finds, sorted: each of them twice, from either end.
local function read_links(canvas, ids)
  local boxes = find_boxes(canvas, ids)
  local function box_at(x, y)
    for id, box in pairs(boxes) do
      if x >= box.left and x <= box.right and y >= box.up and y <= box.down then
        return id
      end
    end
  end
  local links = {}
  local function start(id, x, y, side)
    local border = canvas:get(x, y)
    local next_x, next_y = x + STEP[side][1], y + STEP[side][2]
    local glyph, kind = canvas:get(next_x, next_y)
    local headed = kind == "edge" and glyph == HEADS[BACK[side]]
    if headed or (SIDES[border] or {})[side] then
      if headed then
        next_x, next_y = next_x + STEP[side][1], next_y + STEP[side][2]
      end
      local to, to_head, label = follow(canvas, box_at, next_x, next_y, side)
      local from_mark, to_mark = headed and "<" or "", to_head and ">" or ""
      links[#links + 1] = ("%s %s-%s %s %s"):format(id, from_mark, to_mark, to or "?", label or "")
    end
  end
  for id, box in pairs(boxes) do
    for x = box.left + 1, box.right - 1 do
      start(id, x, box.up, "up")
      start(id, x, box.down, "down")
    end
    for y = box.up + 1, box.down - 1 do
      start(id, box.left, y, "left")
      start(id, box.right, y, "right")
    end
  end
  table.sort(links)
  return links
end

-- A random diagram: its source, the ids of its boxes, and the links a reader should find.
local function random_diagram(random)
  local ids, names, lines, links = {}, {}, { "columns " .. random(2, 4) }, {}
  local open = 0
  for index = 1, random(4, 12) do
    local kind = random(1, 8)
    if kind == 1 then
      lines[#lines + 1] = "space"
    elseif kind == 2 and open < 2 then
      lines[#lines + 1] = ("block:f%d\ncolumns %d"):format(index, random(1, 3))
      open = open + 1
    end
    names[index] = "n" .. index
    ids[names[index]] = true
    lines[#lines + 1] = names[index] .. (random(1, 5) == 1 and ":2" or "")
    if open > 0 and random(1, 3) == 1 then
      lines[#lines + 1] = "end"
      open = open - 1
    end
  end
  for _ = 1, open do
    lines[#lines + 1] = "end"
  end
  for index = 1, random(1, 9) do
    local from, to = names[random(1, #names)], names[random(1, #names)]
    local label = random(1, 3) == 1 and "e" .. index or ""
    local head, tail = random(1, 4) > 1 and ">" or "-", random(1, 6) == 1
    if tail then
      head = ">"
    end
    local open_part = (tail and "<" or "") .. "--"
    lines[#lines + 1] = ("%s %s%s --%s %s"):format(
      from,
      open_part,
      label ~= "" and ' "' .. label .. '"' or "",
      head,
      to
    )
    if label == "" then
      lines[#lines] = ("%s %s%s %s"):format(from, open_part, head, to)
    end
    local there, back = tail and "<" or "", head == ">" and ">" or ""
    links[#links + 1] = ("%s %s-%s %s %s"):format(from, there, back, to, label)
    links[#links + 1] = ("%s %s-%s %s %s"):format(to, back ~= "" and "<" or "", there ~= "" and ">" or "", from, label)
  end
  table.sort(links)
  return table.concat(lines, "\n"), ids, links
end

-- Numbers from `first` to `last`, always the same ones: math.random() differs between the Luas and the platforms.
local function generator(seed)
  seed = seed or 1
  return function(first, last)
    seed = (seed * 16807) % 2147483647
    return first + seed % (last - first + 1)
  end
end

-- Draw a diagram and compare the links a reader finds with `links`.
local function check_links(source, ids, links)
  local canvas, err = block_layout.draw(parse(source), neovim, { rows = 1000, columns = 700 }, 0)
  assert(canvas, source .. "\n" .. (err and err.message or ""))
  local found = read_links(canvas, ids)
  if not vim.deep_equal(found, links) then
    eq({ source, table.concat(canvas:lines(), "\n"), found }, { source, "", links })
  end
end

T["links"]["can be followed from box to box in many drawings"] = function()
  local random = generator()
  for _ = 1, 150 do
    check_links(random_diagram(random))
  end
end

-- A grid with links between random blocks: its source, the ids of its blocks, and the links a reader should find.
local function random_links(count, edge_count, columns, seed)
  local random = generator(seed)
  local ids, lines, links = {}, { "columns " .. columns }, {}
  for index = 1, count do
    lines[#lines + 1] = "n" .. index
    ids["n" .. index] = true
  end
  for _ = 1, edge_count do
    local from = random(1, count)
    local to = (from + random(1, count - 1) - 1) % count + 1
    lines[#lines + 1] = ("n%d --> n%d"):format(from, to)
    links[#links + 1] = ("n%d -> n%d "):format(from, to)
    links[#links + 1] = ("n%d <- n%d "):format(to, from)
  end
  table.sort(links)
  return table.concat(lines, "\n"), ids, links
end

T["links"]["have paths in a diagram as large as the limits allow"] = function()
  check_links(random_links(100, 100, 10))
  check_links(random_links(30, 100, 10))
end

T["links"]["take no more room than they need"] = function()
  local close = assert(render((random_links(20, 35, 5))))
  eq({ close.width <= 70, close.width }, { true, close.width })
  -- A diagram with so many links gets more room at once, unless that is too large.
  local source = random_links(80, 64, 8, 15838)
  local wide = assert(render(source))
  local limited = assert(render(source, { columns = wide.width - 1 }))
  eq({ limited.width < wide.width, limited.width }, { true, limited.width })
end

T["links"]["never run through their own end"] = function()
  -- The shortest way to the last free place below n3 went through the cell of the arrowhead, and back around to it.
  local body = [[
columns 3
n1:2
block:f2
columns 1
n2
n3
n4
end
n1 -- "e1" --- n4
n2 --> n3
n1 <--> n3
n2 --> n4
n4 -- "e5" --> n2
n4 --> n1
n2 --> n3
n3 --- n2
n3 --- n1
n4 --> n4
n2 -- "e11" --> n3]]
  local canvas = assert(block_layout.draw(parse(body), neovim, { rows = 1000, columns = 700 }, 0))
  local links = read_links(canvas, { n1 = true, n2 = true, n3 = true, n4 = true })
  eq(#links, 2 * 11)
  eq(
    vim.tbl_filter(function(link)
      return link:find("?", 1, true) ~= nil
    end, links),
    {}
  )
end

T["limits"] = MiniTest.new_set()

T["limits"]["are checked before anything is laid out"] = function()
  local names, chain = {}, { "a" }
  for index = 1, 101 do
    names[index], chain[index + 1] = "n" .. index, "a"
  end
  local huge = ("9"):rep(30)
  local cases = {
    { table.concat(names, " "), "101 blocks, 0 edges" },
    { table.concat(chain, " --> "), "1 blocks, 101 edges" },
    { ("block "):rep(9) .. "a" .. (" end"):rep(9), "blocks nested 9 deep" },
    { ("block "):rep(20000) .. "a" .. (" end"):rep(20000), "blocks nested 9 deep" },
    { "columns 1 space:" .. huge .. " a", "4000000003 rows" },
    { "space:" .. huge .. " a", "7000000005 columns" },
    { 'a["' .. ("x"):rep(697) .. '"]', "701 columns" },
    { 'a["x' .. ("<br>x"):rep(998) .. '"]', "1001 rows" },
  }
  for _, case in ipairs(cases) do
    eq({ render(case[1]) }, { nil, { kind = "too_large", message = ("too large to draw (%s)"):format(case[2]) } })
  end
end

T["limits"]["count the title and the links around the grid"] = function()
  local function titled(limits)
    return mermaid.render("---\ntitle: T\n---\nblock\na", { limits = { block = limits } })
  end
  eq(select(2, titled({ rows = 3 })), { kind = "too_large", message = "too large to draw (4 rows)" })
  eq(titled({ rows = 4 }) ~= nil, true)
  local body = "a b c\na --> c"
  eq(assert(render(body)).height, 5)
  eq(select(2, render(body, { rows = 4 })), { kind = "too_large", message = "too large to draw (5 rows)" })
end

T["limits"]["do not count the spaces after the last block"] = function()
  local huge = ("9"):rep(30)
  local alone = draw("a")
  eq(draw("a space:100"), alone)
  eq(draw("a space:" .. huge), alone)
  eq(draw("columns 1\na space:" .. huge), alone)
  eq(draw("columns 3\na space:5"), alone)
  eq(assert(render("a space:3", { columns = 5, rows = 3 })).width, 5)
  -- The frame of a block shows them.
  eq(select(2, render("block\na space:100\nend")).kind, "too_large")
end

T["limits"]["are kept with other room for the labels when the first drawing is too large"] = function()
  local body = 'columns 1\nn1(["x"])\nn2[("x")]\nn1 --> n2\nn1 -- "no" --> n2\nn2 --> n1'
  eq(assert(render(body)).width, 9)
  eq(assert(render(body, { columns = 8 })).width, 8)
end

return T
