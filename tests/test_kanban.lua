-- Kanban boards: what the parser (lua/mermaid_text/kanban.lua) reads, how a board is laid out
-- (lua/mermaid_text/kanban_layout.lua), and `opts.width`, which boards follow. More drawings are in
-- tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local kanban = require("mermaid_text.kanban")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- The columns of a board in short: { title, task, ... }, a task as its lines and details joined by "|".
local function columns(source)
  local read_source = assert(read(source, neovim))
  local board, err = kanban.parse(read_source.lines, neovim, read_source.left_out)
  assert(board, err and err.message)
  local found = {}
  for index, column in ipairs(board.columns) do
    found[index] = { table.concat(column.title, "|") }
    for _, task in ipairs(column.tasks) do
      local lines = vim.list_extend(vim.deepcopy(task.text), { task.details })
      table.insert(found[index], table.concat(lines, "|"))
    end
  end
  return found
end

T["reads"] = MiniTest.new_set()

-- { name, lines after the keyword, columns }
local READS = {
  { "ids, texts and both", "a\n b\n [c d]\n e[f]", { { "a", "b", "c d", "f" } } },
  {
    "every kind of brackets",
    "a\n b(c)\n b((c))\n b{{c}}\n b)c(\n b))c((\n (-c)",
    { { "a", "c", "c", "c", "c", "c", "c" } },
  },
  { "a bracket closed by another", "a[b)", { { "b" } } },
  { "quoted texts", 'a["b [c] (d)"]', { { "b [c] (d)" } } },
  { "quotes and apostrophes in a text", 'a[Can\'t say "hi"]', { { 'Can\'t say "hi"' } } },
  { "line breaks and entity codes", "a[b<br/>c #35;1]", { { "b|c #1" } } },
  { "tasks at any depth", "  a\n      b\n        c\n    d\n  e", { { "a", "b", "c", "d" }, { "e" } } },
  { "tabs and no-break spaces", "\ta\n\t\tb\n\194\160\194\160c\n d", { { "a", "b", "c" }, { "d" } } },
  { "blank lines and comments", "\n%% x\na\n\n  %% y\n b[c] %% z\n\n c[50 %% d]", { { "a", "c", "50 %% d" } } },
  { "a column whose id is used again", "a[b]\n c\nd\na[e]\n f\na\n g", { { "e", "c", "f", "g" }, { "d" } } },
  { "tasks whose id is used again", "a\n b[c]\n b[d]", { { "a", "c", "d" } } },
  { "metadata", "a\n b@{ ticket: 1, assigned: 'c', priority: \"High\" }", { { "a", "b|#1  @c  High" } } },
  { "some of the metadata", "a\n b@{ priority: Low }\n c@{ assigned: d }\n e@{ }", { { "a", "b|Low", "c|@d", "e" } } },
  { "metadata with its signs", "a\n b@{ ticket: '#1', assigned: '@c' }", { { "a", "b|#1  @c" } } },
  {
    "metadata over several lines",
    'a\n b[c]@{\n  ticket: T-1\n  assigned: "d } e"\n }\n f',
    { { "a", "c|#T-1  @d } e", "f" } },
  },
  { "a label in the metadata", "a@{ label: b }\n c[d]@{ label: 'e<br>f' }", { { "b", "e|f" } } },
  { "other metadata", "a@{ ticket: 1 }\n b@{ icon: c, shape: rect, due: 'd, e' }", { { "a", "b" } } },
  { "classes and icons", "a\n:::x y\n b\n ::icon(mdi:c)\n c[d]:::x\n e:::x", { { "a", "b", "d", "e" } } },
  {
    "classes before brackets and metadata",
    "a\n b:::x[c]\n d:::x@{ ticket: 1 }\n e[f]:::x y@{\n  ticket: 2\n }\n g[h]@{ ticket: 3 }:::x",
    { { "a", "c", "d|#1", "f|#2", "h|#3" } },
  },
  { "colons that give no class", "a\n fix a:::b scoping\n b:::", { { "a", "fix a:::b scoping", "b:::" } } },
  {
    "percent signs in quoted metadata",
    'a\n b@{\n  label: \'50 %% off\'\n  assigned: "c %% d" %% e\n }\n it\'s f %% g\n h@{ label: "50 %% i\n 60 %% j" }',
    { { "a", "50 %% off|@c %% d", "it's f", "50 %% i|60 %% j" } },
  },
  {
    "comments after an item",
    'a %% [x]\n b(c)%%d\n e@{ ticket: 1 }%% f\n g)h( %% (i)\n j[5" k] %% 6"\n l:::x %% [m]\n n[o]:::x %% [p]',
    { { "a", "c", "e|#1", "h", '5" k', "l", "o" } },
  },
  { "brackets that open nothing", "a\n b[c {d [e]\n f]g", { { "a", "c {d [e", "f]g" } } },
  { "a tag with an attribute in quotes", 'a["<b class="c">d</b>"]', { { "<b class='c'>d</b>" } } },
  { "a tag in a label", "a@{ label: '<b c=\"d\">e</b>', ticket: 1 }", { { "<b c='d'>e</b>" } } },
  { "wide spaces at the end", "a[b]\227\128\128\194\160\n c[d]\194\160%% e", { { "b", "d" } } },
  { "YAML that is not read", "a\n b@{\n  due date: 1\n  tags:\n  - x\n  # y\n  ticket: 2\n }", { { "a", "b|#2" } } },
  { "ideographic spaces", "a\n\227\128\128b\n \227\128\128\194\160c", { { "a", "b", "c" } } },
  { "entity codes in metadata", "a@{ label: b #amp; c }\n d@{ ticket: T#35;1 #x }", { { "b & c", "d|#T#1" } } },
  {
    "styling statements",
    'classDef x fill:#f00\na\n b\nstyle b fill:#f00\nclass b x\nclick b "https://x.y"\nclick b href "z"',
    { { "a", "b" } },
  },
  {
    "names that start like styling",
    "class notes\n style guide\n click here",
    { { "class notes", "style guide", "click here" } },
  },
  {
    "tasks that read like styling",
    'a\n click the "Save" button\n click a "now" and wait\n click a "Save\n style the header: bold\n style a bar: blue',
    {
      {
        "a",
        'click the "Save" button',
        'click a "now" and wait',
        'click a "Save',
        "style the header: bold",
        "style a bar: blue",
      },
    },
  },
  {
    "every form of a click",
    'a\nclick a "x" "tip" _blank\nclick a href "x" "tip"\nclick a call f(1)\nclick a "x";',
    { { "a" } },
  },
}

-- Texts over several lines and markdown strings. { name, lines after the keyword, columns }
local TEXTS = {
  { "a markdown string", 'a["`**b** c`"]\n d["`_e_ \\*f\\* 2 * 3`"]', { { "b c", "e *f* 2 * 3" } } },
  { "a markdown label", "a@{ label: \"`**b** c`\" }\n d@{ label: '`*e*`' }", { { "b c", "e" } } },
  { "a markdown string over lines", 'a\n b["`**c\n d** <br> e`"]', { { "a", "c|d|e" } } },
  { "a markdown label over lines", 'a\n b@{ label: "`**c\n d**`", ticket: 1 }', { { "a", "c|d|#1" } } },
  { "backticks and stars in other texts", "a[`b`]\n c[**d**]\n e@{ label: '`f` g' }", { { "`b`", "**d**", "`f` g" } } },
  { "a quoted text over lines", 'a["one\ntwo"]\n b["c\n\n  [d]\n"]', { { "one|two", "c||[d]" } } },
  { "a text over lines", "a[one\ntwo]\n b(\n  c\n  d\n )\n e", { { "one|two", "c|d", "e" } } },
  { "a text up to the next closing bracket", "s\n t[x\n b[y]\n c", { { "s", "x|b[y", "c" } } },
  { "a quote on a line below the bracket", 'a[\n"b"]', { { '"b"' } } },
  { "a title over lines for a column used again", "a\n b\na[c\nd]\n e", { { "c|d", "b", "e" } } },
  {
    "comments in texts",
    'a[b\n%% ] x\n 5 %% c\n  %% y\nd] %% z\n e["f\n%% "]\ng"]\n h@{ label: "i\n%% " }\n  j" }\n k[l %% m\n n]',
    { { "b|5 %% c|d", "f|g", "i|j", "l %% m|n" } },
  },
  {
    "comments and blank lines in a label",
    'a@{ label: "x\n%% c\n %% d\ny" }\n b@{ label: "x\n\n \n%% c\n\n%% d\ny" }\n c@{ label: "x\n\n%% c\n\ny" }\n'
      .. ' d@{\n label: "x\n\ny"\n }',
    { { "x|y", "x|y", "x||y", "x||y" } },
  },
  { "blank lines above a comment in brackets", 'a[x\n\n%% c\ny]\n b["x\n\n%% c\n\ny"]', { { "x|y", "x||y" } } },
  {
    "directives in a label",
    'a@{ label: "x %%{init:\n{}\n}%% z" }\n b@{ label: "x\n%%{init: {}}%%\ny" }\n'
      .. ' c@{ label: "x\n%%{init:\n{}\n}%%\ny" }\n d@{ label: "x\n%%{init:\n{}}%%\n%% c\ny" }',
    { { "x z", "x||y", "x||y", "x|y" } },
  },
  {
    "a directive below a bracket in a label",
    'a@{ label: "x } y\n%%{init:\n{}\n}%%\nz" }',
    { { "x } y||z" } },
  },
  { "comments in metadata", "a\n b@{\n %% x }\n  ticket: 1\n }", { { "a", "b|#1" } } },
  {
    "lines like those of a board in a text",
    'a["b\naccTitle: c\naccDescr {\n:::d\n::icon(e)\nstyle a fill:#f00\n@{ f }"]\n g',
    { { "b|accTitle: c|accDescr {|:::d|::icon(e)|style a fill:#f00|@{ f }", "g" } },
  },
  { "directives in a text", 'a["b %%{wrap}%% c\nd %%{ e"]', { { "b c|d %%{ e" } } },
  {
    "columns and tasks after texts over lines",
    '  a["b\nc"]\n    d[e\nf]:::x\n    g[h\ni]@{ ticket: 1 }\n  j',
    { { "b|c", "e|f", "h|i|#1" }, { "j" } },
  },
  {
    "names that only a text has as no ids",
    'a["x\nb\nclassDef c fill:#f00"]\n style b fill:#f00\n class a c\n click b "/c"',
    { { "x|b|classDef c fill:#f00", "style b fill:#f00", "class a c", 'click b "/c"' } },
  },
  { "styling after texts over lines", 'a["x\ny"]\n b[c\nd]\nstyle b fill:#f00\nclick a "/c"', { { "x|y", "c|d" } } },
  {
    "tags on continued lines",
    'a["b\n<span style="color:red">c</span>"]\n d["e: \'f\n g: \'h <i class="x">i</i>"]\n j[<b\n class="k">l]',
    { { "b|<span style='color:red'>c</span>", "e: 'f|g: 'h <i class='x'>i</i>", '<b|class="k">l' } },
  },
  {
    "tags in metadata after a text over lines",
    'a[<i b="c">\nd]@{ label: \'<b c="d">e</b>\', ticket: 1 }\n f@{\n label: \'<b c="d">g</b>\'\n }',
    { { "<b c='d'>e</b>", "<b c='d'>g</b>" } },
  },
  {
    "tags over lines in metadata",
    [[a
 b@{
  label: 'x <b
   class="k">y</b>'
 }
 c@{ label: 'x <b c="d
 e">y</b>' }]],
    { { "a", 'x <b class="k">y</b>', 'x <b c="d|e">y</b>' } },
  },
  {
    "tags over lines in double quotes in metadata",
    [[a
 b@{ label: "x <b
 c="d">y</b>" }
 e@{ label: "x <b c="d"
 >y</b>", ticket: 1 }
 f@{
  label: "x <b
   c="}" d="e
   }">y</b> <i
   f="g">z</i>"
  ticket: 2
 }
 h]],
    { { "a", "x <b|c='d'>y</b>", "x <b c='d'|>y</b>|#1", "x <b|c='}' d='e|}'>y</b> <i|f='g'>z</i>|#2", "h" } },
  },
  { "a comment in a tag in metadata", 'a@{ label: "<b\n %% "> }\n c="d">e</b>" }\n f', { { "<b|c='d'>e</b>", "f" } } },
  {
    "tags in single quotes in metadata",
    [[a@{ label: 'x <b c="d,
 e">y</b>', ticket: 1 }
 b@{ label: 'say "<b
 c="d">"' }]],
    { { 'x <b c="d,|e">y</b>', 'say "<b|c="d">"' } },
  },
  {
    "signs like those of a tag in the metadata of several items",
    [[a@{ label: "count <n k=" }
 b@{ label: "> c" }
 d@{ label: "e <n k=" }
 f["> g"]
 h@{
  label: "i <n k="
 }
 j@{ label: "d->e" }
 k@{ label: "l <n" }
 b@{ label: "q <n k=" }
 b[5"> r"]
 b@{ label: "s <n k=" }
 b 5" > t
 m@{ label: "o="p">" }]],
    {
      {
        "count <n k=",
        "> c",
        "e <n k=",
        "> g",
        "i <n k=",
        "d->e",
        "l <n",
        "q <n k=",
        '5"> r"',
        "s <n k=",
        'b 5" > t',
        "o=",
      },
    },
  },
  {
    "a directive over lines after a tag with a brace in metadata",
    'a@{ label: "<b\n c="}">d\n e %%{f\n}%% g" }\n h',
    { { "<b|c='}'>d|e g", "h" } },
  },
  {
    "a comment with a blank line above it in a tag in metadata",
    'a@{ label: "<b\n\n%% "> }\n c="}">d</b>" }\n e',
    { { "<b|c='}'>d</b>", "e" } },
  },
  {
    "a directive before the rest of a tag in metadata",
    'a@{ label: "<b\n %%{a}%% c="}">d\n e %%{f\n}%% g" }\n h',
    { { "<b|c='}'>d|e g", "h" } },
  },
  {
    "tags over lines in quoted texts",
    [[a["<b
 class="k" id=""
 title="l
 m">n</b>"]
 o["`<i
 class="p">*q*</i>`"]
 r["x <y
 z="]
 s]],
    { { "<b|class='k' id=''|title='l|m'>n</b>", "<i|class='p'>q</i>", "x <y|z=", "s" } },
  },
  {
    "signs like those of a tag in several items",
    [[a[count <n]
 %% if x <y
 b@{ label: "k=" }
 c@{ label: "d->e" }
 f["y > z"] ]],
    { { "count <n", "k=", "d->e", "y > z" } },
  },
  {
    "styling after items over lines that read like styling",
    'a\n click the "Save" button@{\n  ticket: 1\n }\n click the "Save" [b\n accDescr {\n x\n y]\n b\n'
      .. "classDef c fill:#f00\nclass b c\nstyle b fill:#f00",
    { { "a", 'click the "Save" button|#1', "b|accDescr {|x|y", "b" } },
  },
  {
    "texts for screen readers between items",
    "accTitle: x\na\naccDescr: y\n b\naccDescr {\n c\n %% d } %% e\n f",
    { { "a", "b", "f" } },
  },
}

-- { name, lines after the keyword, columns }
local SINGLE_QUOTES = {
  {
    "a quote in a plain text below its key in metadata",
    "a\n b@{\n label:\n   rock\n   - 'n roll\n ticket: T\n note: 'z'\n}",
    { { "a", "rock - 'n roll|#T" } },
  },
  {
    "a quote in a plain text that starts after the brace in metadata",
    "a\n b@{ note: rock\n   - 'n roll\n ticket: T\n label: 'z'\n}",
    { { "a", "z|#T" } },
  },
  {
    "a quote below a `|` with a comment in metadata",
    "a\n b@{ note: | # c\n   k: 'x\n ticket: T\n label: 'y'\n}",
    { { "a", "y|#T" } },
  },
  {
    "a quote below a `|` on a line of its own in metadata",
    "a\n b@{\n note:\n  |\n  k: 'x\n ticket: T\n label: 'y'\n}",
    { { "a", "y|#T" } },
  },
  {
    "a text in single quotes with a comment like a key after it in metadata",
    "a\n b@{ label: 'x\n   y' # note:\n   ticket: T\n}",
    { { "a", "x y|#T" } },
  },
  {
    "a text in single quotes with blank lines at its ends in metadata",
    "a\n b@{\n label: '\n\n x\n y\n\n '\n ticket: T\n}",
    { { "a", "x y|#T" } },
  },
  {
    "a text in single quotes less indented in metadata",
    "a\n b@{\n  label: 'x\n y'\n  ticket: T\n}",
    { { "a", "x y|#T" } },
  },
  {
    "a text in single quotes indented like its key in metadata",
    "a\n b@{\n label: 'x\n y'\n ticket: T\n}",
    { { "a", "x y|#T" } },
  },
  {
    "a text in single quotes indented more in metadata",
    "a\n b@{\n label: 'x\n    y'\n ticket: T\n}",
    { { "a", "x y|#T" } },
  },
  {
    "a text in single quotes not indented in metadata",
    "a\n b@{\n label: 'x\ny'\n ticket: T\n}",
    { { "a", "x y|#T" } },
  },
  {
    "a text in single quotes over three lines in metadata",
    "a\n b@{\n label: 'x  \n y\n   z'\n ticket: T\n}",
    { { "a", "x y z|#T" } },
  },
  { "a text in single quotes on the line of the brace in metadata", "a\n b@{ label: 'x\n y' }", { { "a", "x y" } } },
  {
    "a text in single quotes on the line of the brace, not indented in metadata",
    "a\n b@{ label: 'x\ny' }",
    { { "a", "x y" } },
  },
  {
    "a text in single quotes on the line of the brace, indented more in metadata",
    "a\n b@{ label: 'x\n      y' }",
    { { "a", "x y" } },
  },
  {
    "a text in single quotes on the line of the brace, with a key below in metadata",
    "a\n b@{ label: 'x\n y'\n ticket: T }",
    { { "a", "x y|#T" } },
  },
  {
    "a text in single quotes with a line like a key in metadata",
    "a\n b@{ label: 'x\n k: y' }",
    { { "a", "x k: y" } },
  },
  {
    "a text in single quotes with a line like the key below in metadata",
    "a\n b@{\n label: 'x\n ticket: T'\n ticket: T\n}",
    { { "a", "x ticket: T|#T" } },
  },
  {
    "a text in single quotes with a line like a comment in metadata",
    "a\n b@{\n label: 'x\n # y'\n ticket: T\n}",
    { { "a", "x # y|#T" } },
  },
  {
    "a text in single quotes with a blank line in metadata",
    "a\n b@{\n label: 'x\n\n y'\n ticket: T\n}",
    { { "a", "x|y|#T" } },
  },
  {
    "a text in single quotes with several blank lines in metadata",
    "a\n b@{ label: 'x\n\n  \n\n y' }",
    { { "a", "x|y" } },
  },
  {
    "a text in single quotes with doubled quotes in metadata",
    "a\n b@{\n label: 'it''s\n ''y'''\n ticket: T\n}",
    { { "a", "it's 'y'|#T" } },
  },
  {
    "a text in single quotes below its key in metadata",
    "a\n b@{\n label:\n  'x\n  y'\n ticket: T\n}",
    { { "a", "x y|#T" } },
  },
  {
    "a text in single quotes of a quoted key in metadata",
    "a\n b@{\n \"label\":'x\n y'\n ticket: T\n}",
    { { "a", "x y|#T" } },
  },
  {
    "a text in single quotes with a comma after it in metadata",
    "a\n b@{\n label: 'x\n y',\n ticket: T\n}",
    { { "a", "x y|#T" } },
  },
  {
    "a text in single quotes with a comment after it in metadata",
    "a\n b@{\n label: 'x\n y' # a: b\n ticket: T\n}",
    { { "a", "x y|#T" } },
  },
  {
    "a text in single quotes with a tag on its second line in metadata",
    "a\n b@{\n label: 'x\n <b c=\"d\">y</b>'\n ticket: T\n}",
    { { "a", "x <b c='d'>y</b>|#T" } },
  },
  {
    "a text in single quotes of another key in metadata",
    "a\n b@{\n note: 'x\n label: y'\n label: z\n ticket: T\n}",
    { { "a", "z|#T" } },
  },
  {
    "a text in single quotes in a mapping in metadata",
    "a\n b@{\n config:\n   a: 'x\n label: y'\n label: z\n ticket: T\n}",
    { { "a", "z|#T" } },
  },
  {
    "a text in single quotes in a list in metadata",
    "a\n b@{\n tags:\n  - 'x\n label: y'\n label: z\n ticket: T\n}",
    { { "a", "z|#T" } },
  },
  { "an apostrophe in a word in metadata", "a\n b@{\n label: don't\n ticket: T\n}", { { "a", "don't|#T" } } },
  { "a quote that nothing closes in metadata", "a\n b@{\n label: 'x\n ticket: T\n}", { { "a", "'x|#T" } } },
  {
    "a quote below `|` in metadata",
    "a\n b@{\n label: |\n  k: 'x\n ticket: T\n note: 'y'\n}",
    { { "a", "k: 'x|#T" } },
  },
  {
    "a quote below `>` on the line of the brace in metadata",
    "a\n b@{ label: >\n   k: 'x\n   y\n ticket: T\n note: 'z'\n}",
    { { "a", "k: 'x y|#T" } },
  },
  {
    "a quote below a plain text in metadata",
    "a\n b@{\n label: x\n   k: 'y\n ticket: T\n note: 'z'\n}",
    { { "a", "x k: 'y|#T" } },
  },
  { "a key after a text on one line in metadata", "a\n b@{ label: 'x y', ticket: T }", { { "a", "x y|#T" } } },
  {
    "a key after a line break in double quotes in metadata",
    "a\n b@{ label: 'x \"a\n b\" y', ticket: T }",
    { { "a", 'x "a|b" y|#T' } },
  },
  {
    "a tag after doubled quotes in metadata",
    "a@{ label: 'it''s <b c=\"d\">y</b>', ticket: 1 }",
    { { "it's <b c='d'>y</b>" } },
  },
}

for _, case in ipairs(SINGLE_QUOTES) do
  T["reads"][case[1]] = function()
    eq(columns("kanban\n" .. case[2]), case[3])
  end
end

for _, case in ipairs(TEXTS) do
  T["reads"][case[1]] = function()
    eq(columns("kanban\n" .. case[2]), case[3])
  end
end

T["reads"]["many lines in linear time"] = function()
  local lines = ("b[c <i>\n"):rep(20000)
  local start = vim.uv.hrtime()
  eq(kanban.parse(vim.split("kanban\n" .. lines, "\n"), neovim), nil)
  eq(#kanban.parse(vim.split("kanban\na[" .. lines .. "]", "\n"), neovim).columns, 1)
  local label = 'a@{ label: "' .. ('<i c="d"\n'):rep(20000) .. '>" }'
  eq(#kanban.parse(vim.split("kanban\n" .. label, "\n"), neovim).columns, 1)
  for _, line in ipairs({ ' click x "s" @{', ' click x "s" [y', ' b["<i c="d"', ' b@{ label: "<i c="d"' }) do
    eq(kanban.parse(vim.split("kanban\na\n" .. (line .. "\n"):rep(20000), "\n"), neovim), nil)
  end
  for _, line in ipairs({ " k: 'x\n", " k: ''\n", " k: ''''x\n", "\n" }) do
    for _, ending in ipairs({ " }", "' }" }) do
      kanban.parse(vim.split("kanban\na@{ label: 'x\n" .. line:rep(20000) .. ending, "\n"), neovim)
    end
  end
  assert(read('kanban\na@{ label: "' .. ("%%{a}%% <i\n"):rep(20000) .. '" }', neovim))
  eq((vim.uv.hrtime() - start) / 1e9 < 10, true)
end

T["reads"]["a long text without angle brackets in linear time"] = function()
  -- Looking for a tag from each character of the text would take far longer than the 2 seconds.
  local text = ("x"):rep(50000)
  local start = vim.uv.hrtime()
  eq(columns("kanban\na[" .. text .. "]"), { { text } })
  eq(kanban.parse({ "kanban", "a[" .. text }, neovim), nil)
  eq((vim.uv.hrtime() - start) / 1e9 < 2, true)
end

T["reads"]["a text over lines on the line of the keyword"] = function()
  eq(columns("kanban a[50 %% b\n%% c\n d]\n  e"), { { "50 %% b|d", "e" } })
  eq(columns("kanban %% a [\nb"), { { "b" } })
end

T["draws a text over lines, each wrapped to the column"] = function()
  local source = 'kanban\na["To\ndo"]\n b["`**one** and a half\ntwo`"]'
  eq(assert(mermaid.render(source, { width = 16 })).lines, {
    "┌─ To ─────────┐",
    "│  do          │",
    "│┌────────────┐│",
    "││ one and a  ││",
    "││ half       ││",
    "││ two        ││",
    "│└────────────┘│",
    "└──────────────┘",
  })
end

for _, case in ipairs(READS) do
  T["reads"][case[1]] = function()
    eq(columns("kanban\n" .. case[2]), case[3])
  end
end

T["reads"]["a column on the line of the keyword"] = function()
  eq(columns("kanban a[b]\n  c"), { { "b", "c" } })
end

T["reads"]["the ticketBaseUrl of the front matter as nothing"] = function()
  local board = "kanban\na\n b@{ ticket: T-1 }"
  local front = "---\nconfig:\n  kanban:\n    ticketBaseUrl: 'https://x.y/#TICKET#'\n---\n"
  eq(mermaid.render(front .. board), mermaid.render(board))
end

T["refuses"] = MiniTest.new_set()

-- { name, lines after the keyword, kind, message }
local REFUSES = {
  { "a markdown string that is not closed", 'a\n b["`c"]', "syntax", 'line 3: cannot parse ""`c"]"' },
  { "a quote in a markdown string", 'a["`b "c"`"]', "syntax", 'line 2: cannot parse ""`b "c"`"]"' },
  { "a markdown string without a text", 'a["``"]', "syntax", "line 2: an item has no text" },
  { "a blank text of several lines", 'a\n b["\n\n"]', "unsupported", "line 3: an item has no text" },
  { "a text of several lines with a bracket", "a[b\nc} d]", "syntax", 'line 2: cannot parse "b"' },
  { "a text after one of several lines", "a[b\nc] d\ne", "syntax", 'line 3: cannot parse " d"' },
  { "a bad item after one of several lines", 'a["b\n%% x\nc"]\n d[e]f', "syntax", 'line 5: cannot parse "f"' },
  { "a bad shape after a text of several lines", "a[b\nc]@{\nshape: D }", "syntax", 'line 2: "D" is no node shape' },
  { "a quoted text that is not closed on a line below", 'a\n b["c\nd]\ne', "syntax", 'line 3: cannot parse ""c"' },
  { "a description that is not closed", "a\naccDescr {\nb", "syntax", "line 3: `accDescr` is not closed" },
  {
    "a bad item after a comment in a label",
    'a@{ label: "b\n\n%% x\nc" }\n d[e]f',
    "syntax",
    'line 6: cannot parse "f"',
  },
  { "a bad item after a directive", 'a@{ label: "b\n%%{x\ny\n}%%\nc" }\n d[e]f', "syntax", 'line 7: cannot parse "f"' },
  { "a blank text", "a\n b[ ]", "unsupported", "line 3: an item has no text" },
  { "a blank label", "a@{\n label: ' '\n}", "unsupported", "line 2: an item has no text" },
  { "brackets without a text", "a[]", "syntax", "line 2: an item has no text" },
  { "a text that is not closed", "a\n b[c\n d[e\n%% f]", "syntax", 'line 3: cannot parse "c"' },
  { "a quote that is not closed", 'a["b]', "syntax", 'line 2: cannot parse ""b]"' },
  { "a text after a quoted one", 'a["b" c]', "syntax", 'line 2: cannot parse ""b" c]"' },
  { "brackets in a text", "a[b [c]]", "syntax", 'line 2: cannot parse "]"' },
  { "a text after the brackets", "a[b] c", "syntax", 'line 2: cannot parse " c"' },
  { "brackets after a class", "a[b]:::x[c]", "syntax", 'line 2: cannot parse "[c]"' },
  { "metadata without an item", "@{ ticket: 1 }", "syntax", 'line 2: cannot parse "@{ ticket: 1 }"' },
  { "metadata that is not closed", "a@{ ticket: 1\nb", "syntax", "line 2: `@{` is not closed" },
  {
    "metadata that goes on over other items",
    "a\n b@{ ticket: 1\n c[d]\n e@{ ticket: 2 }",
    "syntax",
    "line 3: `@{` is not closed, or has a line that is no `key: value`",
  },
  { "a bad item after a tag over lines", 'a@{ label: "<b\n c="}">d" }\n e[f]g', "syntax", 'line 4: cannot parse "g"' },
  {
    "a bad item before a directive over lines, after a comment with signs of metadata",
    "a\n b %% see @{ x\n c[d]%% @{\n e[f]g\n k %%{init: {\n }}%%\n h",
    "syntax",
    'line 5: cannot parse "g"',
  },
  {
    "a key after a text in single quotes over lines",
    "a\n b@{ label: 'x\n y', ticket: T }",
    "syntax",
    "line 3: a key after a text in single quotes over several lines must be on a line of its own",
  },
  {
    "a key after a text in single quotes over lines below the brace",
    "a\n b@{\n label: 'x\n y', ticket: T\n }",
    "syntax",
    "line 3: a key after a text in single quotes over several lines must be on a line of its own",
  },
  {
    "a text with an HTML tag after metadata",
    'a@{ ticket: 1 } <b c="d">',
    "syntax",
    "line 2: cannot parse \" <b c='d'>\"",
  },
  { "a text after a tag over lines", 'a@{ label: "<b\n c="}">d" } e', "syntax", 'line 3: cannot parse "e"' },
  { "a shape that is none", "a@{ shape: Rect }", "syntax", 'line 2: "Rect" is no node shape' },
  {
    "an item left of the first column",
    "  a\n b",
    "syntax",
    "line 3: the item is indented less than the first column",
  },
  { "a board without columns", ":::x", "syntax", "the board has no columns" },
}

for _, case in ipairs(REFUSES) do
  T["refuses"][case[1]] = function()
    eq({ mermaid.render("kanban\n" .. case[2]) }, { nil, { kind = case[3], message = case[4] } })
  end
end

T["opts.width"] = MiniTest.new_set()

local BOARD = table.concat({
  "kanban",
  "  todo[To do]",
  "    a[Write the documentation of the new option]",
  "    b[Update the site]@{ ticket: T-1, assigned: knsv, priority: Very High }",
  "  doing[In progress]",
  "    c[Draw kanban boards]",
  "  done[Done]",
  "    d[Wrap text to a width]",
  "    e[Read the metadata of a task]",
}, "\n")

T["opts.width"]["gives the columns an equal share, at most that wide"] = function()
  local rows = {}
  for _, width in ipairs({ 32, 40, 41, 80, 120, 700 }) do
    local diagram = assert(mermaid.render(BOARD, { width = width }))
    eq(diagram.width, width - (width + 1) % 3)
    -- The last row has the bottom of every frame.
    local bottoms = vim.split(diagram.lines[#diagram.lines], " ", { plain = true })
    eq({ #bottoms, bottoms[1]:sub(1, 3), bottoms[1]:sub(-3) }, { 3, "└", "┘" })
    eq({ bottoms[2], bottoms[3] }, { bottoms[1], bottoms[1] })
    rows[width] = diagram.height
  end
  eq(rows[40] > rows[80] and rows[80] > rows[120], true)
end

T["opts.width"]["is 80 by default"] = function()
  eq(mermaid.render(BOARD), mermaid.render(BOARD, { width = 80 }))
end

T["opts.width"]["has to fit the columns"] = function()
  local message = "too large to draw (3 columns need a width of 32)"
  eq({ mermaid.render(BOARD, { width = 31 }) }, { nil, { kind = "too_large", message = message } })
  eq({ mermaid.render(BOARD, { width = 1 }) }, { nil, { kind = "too_large", message = message } })
end

T["opts.width"]["does not put a comma after Japanese on the next line"] = function()
  local diagram = assert(mermaid.render("kanban\n  a[名前]\n    b[山田太郎, 佐藤花子]", { width = 14 }))
  local drawing = table.concat(diagram.lines, "\n")
  for _, line in ipairs({ "│ 山田太   │", "│ 郎, 佐藤 │", "│ 花子     │" }) do
    eq({ line, drawing:find(line, 1, true) ~= nil }, { line, true })
  end
end

T["opts.width"]["is a limit for wide characters and the title too"] = function()
  local source =
    "---\ntitle: 日本語のとても長いタイトルです\n---\nkanban\na[日本語 👩‍👩‍👧]\n b[日本語のテキスト]"
  for width = 10, 30 do
    for _, opts in ipairs({ { width = width }, { width = width, measure = neovim } }) do
      eq(assert(mermaid.render(source, opts)).width, width)
    end
  end
end

T["opts.width"]["a long title without a long pause"] = function()
  -- Moving the drawing once for each line would take far longer than the 3 seconds.
  local source = "---\ntitle: " .. ("word "):rep(80000) .. "\n---\nkanban\na"
  local start = vim.uv.hrtime()
  local diagram = assert(mermaid.render(source, { width = 80, limits = { kanban = { rows = 6000 } } }))
  local elapsed = (vim.uv.hrtime() - start) / 1e6
  eq(diagram.height, 5000 + 2)
  if elapsed > 3000 then
    error(("rendering took %.0f ms"):format(elapsed), 0)
  end
end

T["opts.width"]["a long line of a card's text without a long pause"] = function()
  -- Looking for a tag from each character of the line would take far longer than the 3 seconds.
  local line = ("word "):rep(13108)
  for _, text in ipairs({ line, line .. "<", line .. ">" }) do
    local start = vim.uv.hrtime()
    assert(mermaid.render("kanban\n  Todo\n    t1[" .. text .. "]\n"))
    local elapsed = (vim.uv.hrtime() - start) / 1e6
    if elapsed > 3000 then
      error(("rendering a line that ends in %q took %.0f ms"):format(text:sub(-1), elapsed), 0)
    end
  end
end

T["opts.width"]["over the limit of columns is refused at once"] = function()
  local message = "too large to draw (1000000000 columns)"
  eq({ mermaid.render("kanban\na", { width = 1e9 }) }, { nil, { kind = "too_large", message = message } })
end

T["opts.width"]["may be any number that Lua has"] = function()
  local source = "kanban\na\nb\nc"
  for _, width in ipairs({ 2 ^ 31, 2 ^ 53, 2 ^ 63, 1e300 }) do
    local _, err = mermaid.render(source, { width = width })
    eq(err and err.kind, "too_large")
  end
end

T["opts.width"]["changes no diagram of another type"] = function()
  for _, source in ipairs({
    "flowchart LR\nA[Some text] --> B[More text]",
    "sequenceDiagram\nA->>B: Some text",
    "treeView\nSome text ## that is long",
  }) do
    local diagram = mermaid.render(source)
    eq(diagram ~= nil, true)
    eq(mermaid.render(source, { width = 20 }), diagram)
    eq(mermaid.render(source, { width = 1 }), diagram)
  end
end

T["opts.width"]["with a bad value is an error of the caller"] = function()
  local cases = {
    { 0, "0" },
    { -1, "-1" },
    { 1.5, "1.5" },
    { "80", '"80"' },
    { false, "false" },
    { math.huge, "inf" },
  }
  for _, case in ipairs(cases) do
    -- For a bad diagram and a type that ignores it too, and where the call is: in this file.
    for _, source in ipairs({ BOARD, "graph TD\nA", "nonsense" }) do
      local ok, err = pcall(function()
        local diagram = mermaid.render(source, { width = case[1] })
        return diagram
      end)
      eq(ok, false)
      local message = tostring(err):match("^.*test_kanban%.lua:%d+: mermaid_text: (.*)$")
      eq(message, "opts.width must be a positive integer, not " .. case[2])
    end
  end
end

return T
