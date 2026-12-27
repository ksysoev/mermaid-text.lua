-- Venn diagrams: what the parser (lua/mermaid_text/venn.lua) reads, and how a diagram is laid out
-- (lua/mermaid_text/venn_layout.lua) in a width. More drawings are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read
local venn = require("mermaid_text.venn")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local LIMITS = { regions = 500, texts = 2000 }

-- The diagram of `source` in short: "title" or "title = text | text" for each region, and the title of the diagram.
local function outline(source)
  local model, err = venn.parse(assert(read(source, neovim)).lines, neovim, LIMITS)
  assert(model, err and err.message)
  local found = {}
  for index, region in ipairs(model.regions) do
    local texts = table.concat(region.texts, " | ")
    found[index] = region.title .. (texts ~= "" and " = " .. texts or "")
  end
  return found, model.title
end

local function draw(source, width, limits)
  local diagram, err = mermaid.render(source, { measure = neovim, width = width, limits = limits })
  return diagram and diagram.lines, err
end

T["reads"] = MiniTest.new_set()

-- { name, lines after the keyword, regions, title }
local READS = {
  { "sets without unions", "set A\nset B", { "A", "B" } },
  { "the sets first", "set B\nset A\nunion B,A\nset C\nunion C, A , B", { "B", "A", "C", "B ∩ A", "C ∩ A ∩ B" } },
  {
    "ids of any letters in quotes",
    'set "Foo, Bar"\nset B_1-\nunion "Foo, Bar",B_1-',
    { "Foo, Bar", "B_1-", "Foo, Bar ∩ B_1-" },
  },
  { "an id with and without quotes", 'set "A"["a"]\nset B\nunion A,"B"', { "a", "B", "a ∩ B" } },
  {
    "labels",
    'set A["Alpha [1]"]\nset B[ Be ta ]\nunion A,B["Both"]',
    { "Alpha [1]", "Be ta", "Alpha [1] ∩ Be ta: Both" },
  },
  { "blank labels", 'set A[""]\nset B[ ]\nunion A,B[""]', { "A", "B", "A ∩ B" } },
  { "a label over several lines", 'set A["a<br>b\n  %% c"]', { "a b %% c" } },
  { "entity codes and markdown", 'set A["`**a** #35;`"]\nset B["#quot;b#quot;"]', { "a #", '"b"' } },
  { "a tag with an attribute", 'set A["<b class="x">a</b>"]', { "<b class='x'>a</b>" } },
  {
    "sizes",
    'set A:20\nset B["b"]: 1.50\nset C:.5\nset D:+007\nset E:-1\nset F:0\nset G : 0.0\nunion A,B["ab"]:3',
    { "A (20)", "b (1.50)", "C (0.5)", "D (7)", "E (-1)", "F (0)", "G (0.0)", "A ∩ b: ab (3)" },
  },
  {
    "indented texts",
    'set A\n  text a1["React"]\n\n  %% note\n\ttext a2\nset B\nunion A,B\n text "b 1"\n text 12',
    { "A = React | a2", "B", "A ∩ B = b 1 | 12" },
  },
  {
    "texts that name their sets",
    'set A\nset B\nunion A,B\ntext A a1["x"]\ntext B,A ab\ntext B 5',
    { "A = x", "B = 5", "A ∩ B = ab" },
  },
  {
    "indented texts below something else name their sets",
    "set A\nset B\n  text b1\n  title T\n  text A a1\n  text A a2",
    { "A = a1 | a2", "B = b1" },
    "T",
  },
  {
    "indented texts below lines that are ignored",
    'set A\n  classDef r x\n  text a\naccTitle: x\n  text b\nclick A "x"\n  text c\nstyle A x:y\n  text A d',
    { "A = a | b | c | d" },
  },
  { "a text above its set", "text B b\nset A\nset B", { "A", "B = b" } },
  {
    "texts of an area that is not declared",
    'set A["Alpha"]\nset B\ntext A,B ab\ntext Q q\ntext B,A ba',
    { "Alpha", "B", "Alpha ∩ B = ab | ba", "Q = q" },
  },
  { "texts without a letter", 'set A\n text ""\n text b\n text c[""]', { "A = b | c" } },
  {
    "statements on one line",
    "set A set B:3 union A,B text A x title T",
    { "A = x", "B (3)", "A ∩ B" },
    "T",
  },
  { "texts below a line with two sets", "set A set B\n text b", { "A", "B = b" } },
  {
    "keywords in any case",
    "Set A\nSET B\nUnion A,B\n Text t\nTITLE T\nStyle A fill:red",
    { "A", "B", "A ∩ B = t" },
    "T",
  },
  {
    "ids that start like keywords",
    "set sets\nset venn\nset texture\nunion venn,sets",
    { "sets", "venn", "texture", "venn ∩ sets" },
  },
  { "ids in both cases", "set a\nset A\nunion a,A", { "a", "A", "a ∩ A" } },
  {
    "a set and a union that are there again",
    'set A["a"]:1\nset B\nunion A,B:2\n text x\nset A:5\n text z\nunion B,A["ab"]\n text y',
    { "a (5) = z", "B", "a ∩ B: ab (2) = x | y" },
  },
  { "the last title", "title a\ntitle  b<br>c \nset A", { "A" }, "b c" },
  { "a title in quotes", 'title "Team #amp; overlap"\nset A', { "A" }, "Team & overlap" },
  { "a title that starts with quotes", 'title "a" b\nset A', { "A" }, '"a" b' },
  { "a title on the line below", "title\n  A title\nset A", { "A" }, "A title" },
  { "a title with quotes at its ends", 'title "a" and "b"\nset A', { "A" }, 'a" and "b' },
  { "a title above a blank line", "title\n\nset A", { "A" } },
  { "a title above a comment", "title\n%% c\nset A", { "A" } },
  {
    "a title with a comment after a no-break space",
    "title a\194\160%% c\ntitle b\227\128\128%% c\nset A",
    { "A" },
    "b",
  },
  { "a title without a text", "title a\ntitle \nset A", { "A" } },
  { "a title with a comment", "title 100%%%% of a%b %% c\nset A", { "A" }, "100%%%% of a%b" },
  { "a title around a directive", "title a %%{x\n}%% b%%{y}%%c\nset A", { "A" }, "a bc" },
  {
    "comments and directives",
    '%% a\nset A%% b\n%%{init: {\n}}%%\nset B %% c\n  %% d\nunion A,%%{x}%%B["%% e"]%%{y}%%:3',
    { "A", "B", "A ∩ B: %% e (3)" },
  },
  { "no-break and wide spaces", "set\194\160A\nset\227\128\128B\n\194\160text\194\160b", { "A", "B = b" } },
  { "carriage returns", "title\r\nT\r\nset A\r\n  text a\r\nset B\r", { "A = a", "B" }, "T" },
  {
    "texts for screen readers",
    "accTitle: a\nset A\naccDescr {\nset B\n}\nset C\naccDescr: set D",
    { "A", "C" },
  },
  {
    "styles",
    "set A\nset B\nunion A,B\nstyle A fill:#ff6b6b, stroke: rgb(1, 2, 3) %% set X\nstyle A,B color:#333;\n"
      .. 'style "A" fill: "set C", font-size: 12px\nstyle B fill:red set D',
    { "A", "B", "D", "A ∩ B" },
  },
  {
    "statements after a style on its line",
    "set A\nstyle A fill:red %%{x}%% set D\nstyle A fill:red\194\160set\194\160E\nstyle A font:a%b set F style A x:y title É",
    { "A", "D", "E", "F" },
    "É",
  },
  { "words of a statement in a quoted value", 'set A\nstyle A font-family:"Open Text Sans"', { "A" } },
  {
    "indented texts beside a directive",
    "set A\n  %%{x}%% text a\n%%{x}%% text b\n  %%{x}%%text c\n %%{x\n}%% text d\n%%{x}%%text A e",
    { "A = a | b | c | d | e" },
  },
  {
    "other styling",
    'classDef r fill:#f00;\nset A:::r["a"]:::r:5:::r ::icon(fa:x)\nset B:::r\n  text b:::r["x"]:::r\n'
      .. 'class A r\nunion A:::r,B:::r["ab"]\nclick A "https://x.y" "set C"\nlinkStyle 0 stroke:red\n'
      .. "link A: c @ https://x.y\nlinks A: {}\n::icon(fa:x)\n:::r",
    { "a (5)", "B = x", "a ∩ B: ab" },
  },
}

for _, case in ipairs(READS) do
  T["reads"][case[1]] = function()
    eq({ outline("venn\n" .. case[2]) }, { case[3], case[4] })
  end
end

T["reads"]["a statement on the line of the keyword"] = function()
  for _, header in ipairs({
    "venn",
    "venn-beta",
    "\n  venn\t",
    "venn\194\160",
    "venn-beta\227\128\128",
    "%%{init: {}}%% venn",
    "venn %%{init: {}}%%",
    "venn%% a\n",
    "venn-beta%%{init: {}}%%",
  }) do
    eq({ header, (outline(header .. " set A\n text a")) }, { header, { "A = a" } })
  end
end

T["refuses"] = MiniTest.new_set()

-- { name, lines after the keyword, message }
local REFUSES = {
  { "a union with an unknown set", "set A\n\nunion A,Q", 'line 4: the union has an unknown set "Q"' },
  { "a union above its sets", "union A,B\nset A\nset B", 'line 2: the union has an unknown set "A"' },
  { "a set in another case", "set A\nset B\nunion a,B", 'line 4: the union has an unknown set "a"' },
  { "a union of one set", "set A\nunion A", "line 3: a union needs two sets or more" },
  { "nothing", "", "the diagram has no sets" },
  { "texts without sets", "text Q q", "the diagram has no sets" },
  { "a keyword and a dash as an id", "set text-a", 'line 2: cannot parse "text-a"' },
  { "only a title", "title T", "the diagram has no sets" },
  { "an unknown statement", "set A\nfoo b", 'line 3: cannot parse "foo b"' },
  { "a second keyword", "venn\nset A", 'line 2: cannot parse "venn"' },
  { "a set without an id", "set\nA", 'line 2: cannot parse "set"' },
  { "a set with two ids", "set A B", 'line 2: cannot parse "B"' },
  { "a set that is a keyword", "set text", 'line 2: cannot parse "text"' },
  { "a keyword and a dash", "set-a", 'line 2: cannot parse "-a"' },
  { "a set named like the diagram", "set venn-beta", 'line 2: cannot parse "venn-beta"' },
  { "an id that starts with a digit", "set 1a", 'line 2: cannot parse "1a"' },
  { "an id in another script", "set é", 'line 2: cannot parse "é"' },
  { "an id that is not closed", 'set "A', 'line 2: cannot parse ""A"' },
  { "a comma after the last id", "set A\nset B\nunion A,B,\nset C", 'line 4: cannot parse "union A,B,"' },
  { "an empty label without quotes", "set A[]", 'line 2: cannot parse "[]"' },
  { "a label that is not closed", 'set A["a"\nset B', 'line 2: cannot parse "["a""' },
  { "quotes inside a label", 'set A[a "b"]', 'line 2: cannot parse "[a "b"]"' },
  { "a size without a number", "set A:\nset B", 'line 2: cannot parse "set A:"' },
  { "a size that is a word", "set A: big", 'line 2: cannot parse "big"' },
  { "a size with a unit", "set A:5px", 'line 2: cannot parse "px"' },
  { "a size with an exponent", "set A:1e3", 'line 2: cannot parse "e3"' },
  { "a size before the label", 'set A:3["a"]', 'line 2: cannot parse "["a"]"' },
  { "a text that names no sets", 'set A\ntext a1["React"]', 'line 3: cannot parse "["React"]"' },
  { "an indented text that names its sets", "set A\n  text A a1", 'line 3: cannot parse "a1"' },
  { "a text without an id", "set A\n  text", 'line 3: cannot parse "text"' },
  { "a label after a number", 'set A\n  text 1["a"]', 'line 3: cannot parse "["a"]"' },
  { "more after a title that ends", "title a; b\nset A", 'line 2: cannot parse "; b"' },
  { "a title with a `#`", "title C# a\nset A", 'line 2: cannot parse "# a"' },
  { "a `;`", "set A;", 'line 2: cannot parse ";"' },
  { "a block between `---`", "set A\n---\na: b\n---", 'line 3: cannot parse "---"' },
  { "a description that is not closed", "set A\naccDescr {\nb", "line 3: `accDescr` is not closed" },
}

for _, case in ipairs(REFUSES) do
  T["refuses"][case[1]] = function()
    local lines, err = draw("venn\n" .. case[2])
    eq({ lines, err }, { nil, { kind = "syntax", message = case[3] } })
  end
end

T["refuses"]["a word that only starts like the keyword"] = function()
  eq(select(2, draw("vennx\nset A")), { kind = "unsupported", message = '"vennx" is not supported' })
end

T["draws"] = MiniTest.new_set()

T["draws"]["the regions as a list in one frame"] = function()
  local source = 'venn\ntitle "Team overlap"\nset Frontend\n  text React\n  text CSS\nset Backend\n  text Databases\n'
    .. "union Frontend,Backend\n  text APIs"
  eq(draw(source), {
    " Team overlap",
    " ┌ Frontend ───────────┐",
    " │ React, CSS          │",
    " ├ Backend ────────────┤",
    " │ Databases           │",
    " ├ Frontend ∩ Backend ─┤",
    " │ APIs                │",
    " └─────────────────────┘",
  })
end

T["draws"]["one set"] = function()
  eq(draw("venn\nset A"), { " ┌ A ─┐", " └────┘" })
end

T["draws"]["texts wider than the titles"] = function()
  eq(
    draw("venn\nset A\n text abcdefgh"),
    { " ┌ A ───────┐", " │ abcdefgh │", " └──────────┘" }
  )
end

T["draws"]["texts and titles that wrap"] = function()
  local source = 'venn\nset A["Desirable"]\n  text a["Design Systems"]\n  text b["名前の長い"]\nset B["Feasible"]\n'
    .. 'union A,B["Innovation"]:3'
  eq(draw(source, 24), {
    " ┌ Desirable ─────────┐",
    " │ Design Systems, 名 │",
    " │ 前の長い           │",
    " ├ Feasible ──────────┤",
    " ├ Desirable ∩ ───────┤",
    " │ Feasible:          │",
    " │ Innovation (3)     │",
    " └────────────────────┘",
  })
end

T["draws"]["the title of the diagram rather than that of the front matter"] = function()
  local source = "---\ntitle: b\n---\nvenn\nset A"
  eq(assert(draw(source))[1], " b")
  eq(assert(draw(source .. '\ntitle ""'))[1], " b")
  eq(assert(draw(source .. "\ntitle c"))[1], " c")
end

T["draws"]["the frame as nodes and the rest as text"] = function()
  local diagram = assert(mermaid.render("venn\nset A\n text b"))
  eq(diagram.chunks, {
    { { " " }, { "┌", "node" }, { " A ", "text" }, { "─┐", "node" } },
    { { " " }, { "│", "node" }, { " " }, { "b", "text" }, { "  " }, { "│", "node" } },
    { { " " }, { "└────┘", "node" } },
  })
end

T["width"] = MiniTest.new_set()

T["width"]["is never exceeded"] = function()
  local source = "venn\ntitle "
    .. ("word "):rep(12)
    .. '\nset A["A long label of a set"]:20\n  text a["Averyveryverylongword"]\n  text b["some more words"]'
    .. '\nset B["名前の長いスライス"]\n  text c["長い名前"]\nunion A,B["A long label of a union"]'
  for width = 10, 100 do
    local diagram = assert(mermaid.render(source, { measure = neovim, width = width }))
    eq({ width, diagram.width <= width }, { width, true })
  end
end

T["width"]["that leaves no room for the texts is too small"] = function()
  local source = 'venn\nset A["A long label"]'
  local err = { kind = "too_large", message = "too large to draw (needs a width of 10)" }
  eq({ draw(source, 9) }, { nil, err })
  eq({ draw(source, 1) }, { nil, err })
  eq(assert(draw(source, 10))[1], " ┌ A ────┐")
  -- Less for short ones.
  eq(assert(draw("venn\nset A", 7))[1], " ┌ A ─┐")
  eq(draw("venn\nset A", 6), nil)
end

T["reads a long source in a time that grows with its length"] = function()
  local lines = { "venn", "set A", "set B" }
  for index = 1, 20000 do
    lines[#lines + 1] = index % 2 == 0 and "union A,B" or 'style A fill:"red'
  end
  local start = os.clock()
  eq((outline(table.concat(lines, "\n"))), { "A", "B", "A ∩ B" })
  eq(os.clock() - start < 5, true)
end

return T
