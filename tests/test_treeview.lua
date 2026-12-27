-- The treeView diagrams: the parser (lua/mermaid_text/treeview.lua), the layout of trees (lua/mermaid_text/tree.lua)
-- and what render() draws. The examples of Mermaid's documentation are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local tree = require("mermaid_text.tree")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- `body` being the lines after the keyword.
local function render(body)
  return mermaid.render("treeView\n" .. body, { measure = neovim })
end

local function lines_of(body)
  local diagram, err = render(body)
  return assert(diagram, err and err.message).lines
end

-- A case for each { name, body, lines }.
local function draws(set, cases)
  for _, case in ipairs(cases) do
    T[set][case[1]] = function()
      eq(lines_of(case[2]), case[3])
    end
  end
end

-- A case for each { name, body, message }.
local function refuses(set, kind, cases)
  for _, case in ipairs(cases) do
    T[set][case[1]] = function()
      eq({ render(case[2]) }, { nil, { kind = kind, message = case[3] } })
    end
  end
end

local EXAMPLE = {
  "├── src/",
  "│   ├── index.ts",
  "│   └── utils.ts",
  "└── README.md",
}

local DEEP = {
  "├── a",
  "│   ├── b",
  "│   │   └── c",
  "│   └── d",
  "└── e",
  "    └── f",
  "        ├── g",
  "        └── h",
}

T["tree"] = MiniTest.new_set()

draws("tree", {
  { "is drawn from indentation", "    src/\n        index.ts\n        utils.ts\n    README.md", EXAMPLE },
  { "is drawn from connectors", table.concat(EXAMPLE, "\n"), EXAMPLE },
  { "of three levels is drawn from indentation", "a\n b\n  c\n d\ne\n f\n  g\n  h", DEEP },
  { "of three levels is drawn from connectors", table.concat(DEEP, "\n"), DEEP },
  {
    "of one root has no connector before it",
    "a\n  b\nchild of nothing",
    { "├── a", "│   └── b", "└── child of nothing" },
  },
  { "of one entry is its name", "a", { "a" } },
})

T["tree"]["of one root is drawn from its left side"] = function()
  local expected = { "a", "├── b", "│   └── c", "└── d" }
  eq(lines_of("a\n  b\n    c\n  d"), expected)
  eq(lines_of(table.concat(expected, "\n")), expected)
end

T["tree"]["has the kinds edge, node and text"] = function()
  local diagram = assert(render("a\n  b ## x\nc"))
  eq(diagram.chunks, {
    { { "├──", "edge" }, { " " }, { "a", "node" } },
    { { "│", "edge" }, { "   " }, { "└──", "edge" }, { " " }, { "b", "node" }, { "  " }, { "x", "text" } },
    { { "└──", "edge" }, { " " }, { "c", "node" } },
  })
end

T["tree"]["can be drawn from entries of any other type"] = function()
  local entries = {
    { depth = 1, name = "root" },
    { depth = 2, name = "key", description = "value" },
    { depth = 2, name = "list" },
  }
  local canvas = assert(tree.draw(entries, neovim, 100))
  eq(canvas:lines(), { "root", "├── key   value", "└── list" })
end

T["indentation"] = MiniTest.new_set()

draws("indentation", {
  { "may be of tabs", "\ta\n\t\tb\n\tc", { "├── a", "│   └── b", "└── c" } },
  { "may be of no-break spaces", "\194\160a\n\194\160\194\160b", { "a", "└── b" } },
  { "may be less on deeper levels", "a\n    b\n      c", { "a", "└── b", "    └── c" } },
  { "is not looked at in blank lines", "  a\n\t\n    b", { "a", "└── b" } },
  { "is not looked at in comments", "  a\n\t%% x\n    b", { "a", "└── b" } },
})

refuses("indentation", "syntax", {
  { "with tabs and spaces on a line", "a\n \tb", "line 3: the indentation mixes tabs and spaces" },
  { "with a tab after lines with spaces", "a\n b\n\n\tc", "line 5: the indentation mixes tabs and spaces" },
  { "that skips a level", "a\n  b\n      c", "line 4: the indentation skips a level" },
  { "that skips a level in another branch", "a\n  b\nc\n    d", "line 5: the indentation skips a level" },
  { "between two levels", "a\n    b\n  c", "line 4: the indentation is that of no level above" },
  { "less than the first entry's", "  a\n b", "line 3: the indentation is that of no level above" },
})

T["connectors"] = MiniTest.new_set()

draws("connectors", {
  {
    "may be heavy",
    "┣━━ src/\n┃   ┣━━ index.ts\n┃   ┗━━ utils.ts\n┗━━ README.md",
    EXAMPLE,
  },
  {
    "may be the ones `tree` prints, with no-break spaces",
    "├── src/\n│\194\160\194\160 ├── index.ts\n│\194\160\194\160 └── utils.ts\n└── README.md",
    EXAMPLE,
  },
  {
    "may have tabs",
    "├── src/\n│\t├──\tindex.ts\n│\t└── utils.ts\n└── README.md",
    EXAMPLE,
  },
  { "may be short", "├ src/\n│ ├ index.ts\n│ └ utils.ts\n└ README.md", EXAMPLE },
  { "may be indented", "  ├─ src/\n  │  ├─ index.ts\n  │  └─ utils.ts\n  └─ README.md", EXAMPLE },
  {
    "may have rows of lines between",
    "│\n├── src/\n│   │\n│   ├── index.ts\n│   └── utils.ts\n│\n└── README.md",
    EXAMPLE,
  },
  {
    "may be below several roots",
    "a\n├── b\n│   └── c\nd\n└── e",
    { "├── a", "│   └── b", "│       └── c", "└── d", "    └── e" },
  },
  { "may be before a root", "├── a\nb\n└── c", { "├── a", "└── b", "    └── c" } },
})

T["connectors"]["on a line of their own without a branch draw nothing"] = function()
  eq(lines_of("├── a\n────\n│   ━━━\n└── b"), { "├── a", "└── b" })
end

T["connectors"]["are text in a name or a description"] = function()
  eq(
    lines_of("  a ── b\n    c ├── d ## └── e"),
    { "a ── b", "└── c ├── d  └── e" }
  )
end

refuses("connectors", "syntax", {
  { "without a name", "├── a\n└──", "line 3: a connector has no name after it" },
  {
    "that skip a level",
    "├── a\n│   ├── b\n└── c\n    │   └── d",
    "line 5: the indentation skips a level",
  },
  { "that skip a level below a root", "├── a\nb\n│   ├── c", "line 4: the indentation skips a level" },
  {
    "out of line",
    "├── a\n│   ├── b\n│  └── c",
    "line 4: the indentation is that of no level above",
  },
  { "beside an indented name", "├── a\n    b", "line 3: an indented name has no connector before it" },
})

T["name"] = MiniTest.new_set()

draws("name", {
  { "keeps its spaces and signs", "My  Docs (old) [1] it's #1/", { "My  Docs (old) [1] it's #1/" } },
  { "may be in quotes", '"a ## b"\n \'icon(c) "d"/\'', { "a ## b", '└── icon(c) "d"/' } },
  { "has the characters of its entity codes", "a#35;b #quot;c#quot;", { 'a#b "c"' } },
  {
    "may have %% in quotes",
    "a\n 'b %% c' %% d\n \"e %% f\"\n it's %% g's",
    { "a", "├── b %% c", "├── e %% f", "└── it's" },
  },
  {
    "may have %% in quotes after a connector",
    "├──'a %% b'\n└── 'b %% c'%% d",
    { "├── a %% b", "└── b %% c" },
  },
  { "is drawn as written with a <br>", "a<br>b", { "a<br>b" } },
  {
    "may have marks of annotations without a space",
    "a##b\n c:::d\n eicon(f)",
    { "a##b", "├── c:::d", "└── eicon(f)" },
  },
  {
    "may be the keyword, or title below the first",
    "treeView\n title.txt\n title page",
    { "treeView", "├── title.txt", "└── title page" },
  },
})

refuses("name", "unsupported", {
  { "of markdown", 'a\n "`**b**`"', "line 3: markdown strings are not supported yet" },
  { "of several lines", 'a\n "b\n c"', "line 3: quoted texts of several lines are not supported yet" },
  { "that is blank", 'a\n " "', "line 3: blank names are not supported yet" },
})

refuses("name", "syntax", {
  { "with a quote that is not closed", 'a\n "b', 'line 3: cannot parse ""b"' },
  { "with text after its quotes", 'a\n "b" c', 'line 3: cannot parse "c"' },
  { "after the keyword", "", "the diagram has no entries" },
})

T["name"]["on the line of the keyword is an error"] = function()
  local expected = { kind = "syntax", message = 'line 1: cannot parse "treeView a"' }
  eq({ mermaid.render("treeView a") }, { nil, expected })
end

T["description"] = MiniTest.new_set()

draws("description", {
  {
    "is in a column beside the longest name",
    "src/ ## all\n  日本.ts ## one\n  long name.ts\nb ##two  words",
    {
      "├── src/              all",
      "│   ├── 日本.ts       one",
      "│   └── long name.ts",
      "└── b                 two  words",
    },
  },
  { "may be empty", "a ##\nb ## ", { "├── a", "└── b" } },
  { "may be on the next line", "a\n  ## x\n  b", { "a      x", "└── b" } },
  { "has the last text of several", "a ## x\n ## y #35;", { "a  y #" } },
  { "is not lengthened by white space after a name", "a   \nb ## x\r", { "├── a", "└── b  x" } },
})

T["annotations"] = MiniTest.new_set()

draws("annotations", {
  {
    "of icons and classes draw nothing",
    "a icon(b) :::c ## d\ne ::: f icon(g:h)\ni icon() icon(none)",
    { "├── a  d", "├── e", "└── i" },
  },
  {
    "of styling statements draw nothing",
    'classDef hot fill:#f00,color:#fff\na\n  b :::hot\nstyle a fill:#f00\nclass a,b hot\nclick a "https://x.y"\nclick a href "z"\nclick a call b()',
    { "a", "└── b" },
  },
  {
    "of styling statements draw nothing among connectors",
    "├── a\n└── b\nclassDef hot fill:#f00\nclass a hot",
    { "├── a", "└── b" },
  },
  {
    "are not what names that start like a styling statement are",
    'class action notes\nclassDef a b :::c\nstyle guide a :::highlight\nstyle guide\nstyle guide old\nstyle of work: calm\nclick me\nclick to call support\nclick Save "twice"\nclassDef\nclass notes highlight',
    {
      "├── class action notes",
      "├── classDef a b",
      "├── style guide a",
      "├── style guide",
      "├── style guide old",
      "├── style of work: calm",
      "├── click me",
      "├── click to call support",
      '├── click Save "twice"',
      "├── classDef",
      "└── class notes highlight",
    },
  },
})

refuses("annotations", "syntax", {
  { "of an icon that is no name", "a icon(b c)", 'line 2: cannot parse "icon(b c)"' },
  { "with text after them", "a :::b c", 'line 2: cannot parse ":::b c"' },
  { "without an entry", ":::b", 'line 2: cannot parse ":::b"' },
})

T["title"] = MiniTest.new_set()

draws("title", {
  { "is drawn above", "title The files\n├── a\n└── b", { "The files", "  ├── a", "  └── b" } },
  { "may be empty", "title\na", { "a" } },
})

T["title"]["is drawn rather than the one of the front matter"] = function()
  local function lines(statement)
    return assert(mermaid.render("---\ntitle: front\n---\ntreeView\n" .. statement .. "\nabcde")).lines
  end
  eq(lines("title inner"), { "inner", "abcde" })
  eq(lines("title"), { "front", "abcde" })
end

T["size"] = MiniTest.new_set()

refuses("size", "too_large", {
  { "over the entries", ("a\n"):rep(501), "too large to draw (501 nodes)" },
  { "over the columns", "a ## " .. ("x"):rep(700), "too large to draw (703 columns)" },
  { "over the columns in a title", "title " .. ("x"):rep(701) .. "\na", "too large to draw (701 columns)" },
})

T["size"]["of a deep tree is bounded by its columns"] = function()
  local lines = {}
  for depth = 0, 499 do
    lines[#lines + 1] = (" "):rep(depth) .. "a"
  end
  eq({ render(table.concat(lines, "\n")) }, {
    nil,
    { kind = "too_large", message = "too large to draw (1997 columns)" },
  })
end

return T
