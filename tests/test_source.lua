-- The reading of a diagram's source that all types share (lua/mermaid_text/source.lua), and what render() makes of
-- it. The modules touch no buffer: the cases run in the runner, without a child Neovim.

local MiniTest = require("mini.test")

local Canvas = require("mermaid_text.canvas")
local Source = require("mermaid_text.source")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local samples = require("tests.diagram_samples")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local function read(text)
  return Source.read(text, neovim)
end

-- The lines left of `body`, the lines below the header `x`.
local function lines_of(body)
  local lines = assert(read("x\n" .. body)).lines
  table.remove(lines, 1)
  return lines
end

-- The lines left of `body`, the lines below the header `header`.
local function lines_after(header, body)
  local lines = assert(read(header .. "\n" .. body)).lines
  table.remove(lines, 1)
  return lines
end

local function title_of(front_matter)
  return assert(read("---\n" .. front_matter .. "\n---\nx")).title
end

T["read()"] = MiniTest.new_set()

T["read()"]["knows the quotes of a packet diagram, and that a title has none"] = function()
  -- { line, what is left of it }
  for _, case in ipairs({
    { "0: 'a %% b' %% c", "0: 'a %% b'" },
    { [[+1: "a \" %% b"%% c]], [[+1: "a \" %% b"]] },
    { "title It's 50 %% it's", "title It's 50" },
    { "title a [50 %% b]", "title a [50" },
    { "accTitle: a", "" },
  }) do
    eq(assert(read("packet\n" .. case[1])).lines, { "packet", case[2] })
    eq(assert(read("packet " .. case[1])).lines, { case[2] == "" and "packet" or "packet " .. case[2] })
  end
  -- A label goes on over the lines below.
  local body = '0: "a %% b\n%% c\naccTitle: d" %% e'
  eq(assert(read("packet\n" .. body)).lines, { "packet", '0: "a %% b', "%% c", 'accTitle: d"' })
end

T["read()"]["knows the quotes of a tag over several lines in a packet diagram"] = function()
  local tag = '0: "<b\ntitle="it\'s">x</b>"'
  for _, skipped in ipairs({ "%% c", "accTitle: c" }) do
    local source = assert(read("packet\n" .. tag .. "\n" .. skipped .. '\n1: "50 %% off" %% d'))
    eq(source.lines, { "packet", '0: "<b', "title='it's'>x</b>\"", "", '1: "50 %% off"' })
    eq(source.raw[3], 'title="it\'s">x</b>"')
  end
end

T["read()"]["reads a tag that starts in a comment of a packet diagram, as Mermaid does"] = function()
  local source = assert(read('packet\n%% a <b\n0: "c="\n1: "d>"'))
  eq(source.lines, { "packet", "", "0: \"c='", "1: 'd>\"" })
end

T["read()"]["knows the quotes of an attribute that starts on the line of the keyword"] = function()
  for _, header in ipairs({ "packet 0: ", "%%{init: {}}%% packet 0: ", "pie ", "cynefin: clear ", "treemap " }) do
    local lines = assert(read(header .. '"<b title="it\'s\na">x</b>"\n%% c')).lines
    eq({ lines[1]:match('".*'), lines[2], lines[3] }, { "\"<b title='it's", "a'>x</b>\"", "" })
  end
end

T["read()"]["knows the quotes of a pie chart, and that a title has none"] = function()
  -- { line, what is left of it }
  for _, case in ipairs({
    { "'a %% b': 1 %% c", "'a %% b': 1" },
    { [["a \" %% b": 1%% c]], [["a \" %% b": 1]] },
    { "title It's 50 %% it's", "title It's 50" },
    { "accTitle: a", "" },
  }) do
    for _, header in ipairs({ "pie", "pie showData" }) do
      eq(assert(read(header .. "\n" .. case[1])).lines, { header, case[2] })
      eq(assert(read(header .. " " .. case[1])).lines, { case[2] == "" and header or header .. " " .. case[2] })
    end
  end
  -- A label goes on over the lines below.
  local body = '"a %% b\n%% c\naccTitle: d": 1 %% e'
  eq(assert(read("pie\n" .. body)).lines, { "pie", '"a %% b', "%% c", 'accTitle: d": 1' })
  eq(assert(read("pie%% a")).lines, { "pie" })
  eq(assert(read("%%{init: {}}%% pie %%{init: {}}%% showData '%% a': 1")).lines, { " pie  showData '%% a': 1" })
end

T["read()"]["knows the quotes of a treemap, which have no escapes, and that a title has none"] = function()
  -- { line, what is left of it }
  for _, case in ipairs({
    { "'a %% b': 1 %% c", "'a %% b': 1" },
    { [["a \" %% b]], [["a \"]] },
    { '"a": 1%% "b"', '"a": 1' },
    { "title It's 50 %% it's", "title It's 50" },
    { "accTitle: a", "" },
  }) do
    eq(assert(read("treemap\n" .. case[1])).lines, { "treemap", case[2] })
    eq(assert(read("treemap " .. case[1])).lines, { case[2] == "" and "treemap" or "treemap " .. case[2] })
  end
  -- A name goes on over the lines below.
  local body = '"a %% b\n%% c\naccTitle: d": 1 %% e'
  eq(assert(read("treemap\n" .. body)).lines, { "treemap", '"a %% b', "%% c", 'accTitle: d": 1' })
  eq(assert(read('treemap"a": 1')).word, "treemap")
  eq(assert(read("treemap%% a")).lines, { "treemap" })
end

T["read()"]["knows the quotes of a cynefin diagram, and that a title has none"] = function()
  -- { line, what is left of it }
  for _, case in ipairs({
    { "complex 'a %% b' %% c", "complex 'a %% b'" },
    { [[complex"a \" %% b"%% c]], [[complex"a \" %% b"]] },
    { "'a %% b'%% c", "'a %% b'" },
    { "complex%% it's", "complex" },
    { 'complex --> clear : "a %% b" %% c', 'complex --> clear : "a %% b"' },
    { "title It's 50%% it's", "title It's 50" },
    { "complex 'title a' 'b %% c' title It's %% d", "complex 'title a' 'b %% c' title It's" },
    { "style clear fill:'#f00 %% a'", "style clear fill:'#f00" },
    { "clear:::title 'a %% b' %% c", "clear:::title 'a %% b'" },
    { "clear:::my-title 'a %% b'", "clear:::my-title 'a %% b'" },
    { "clear ::icon(a title b) 'a %% b'", "clear ::icon(a title b) 'a %% b'" },
    { "clear:::a title It's %% b", "clear:::a title It's" },
    { "clear ::icon(it's) 'a %% b' %% c", "clear ::icon(it's) 'a %% b'" },
    { ":::x style clear fill:'red %% a", ":::x style clear fill:'red" },
    { "accTitle: a", "" },
    { "complex 'accTitle: a' accTitle: it's", "complex 'accTitle: a'" },
  }) do
    eq(assert(read("cynefin\n" .. case[1])).lines, { "cynefin", case[2] })
    eq(assert(read("cynefin: " .. case[1])).lines, { case[2] == "" and "cynefin:" or "cynefin: " .. case[2] })
  end
  -- A tag in an item may be on several lines too.
  local tag = 'clear "<b\ntitle="it\'s">x</b>"'
  eq(assert(read("cynefin\n" .. tag .. "\n%% c")).lines[4], "")
  eq(assert(read("cynefin\n" .. tag .. "\n%% c")).raw[3], 'title="it\'s">x</b>"')
  -- An item goes on over the lines below.
  local body = 'complex "a %% b\n%% c\ntitle d" %% e\naccDescr {\nf\n}'
  eq(assert(read("cynefin\n" .. body)).lines, { "cynefin", 'complex "a %% b', "%% c", 'title d"', "", "", "" })
end

T["read()"]["ends the keyword of a cynefin diagram with its colon, and before a comment"] = function()
  for text, word in pairs({
    ['cynefin:clear "a"'] = "cynefin:",
    ['cynefin-beta:"a"'] = "cynefin-beta:",
    ["cynefin%% a"] = "cynefin",
    ["cynefin-beta"] = "cynefin-beta",
    ["cynefins:"] = "cynefins:",
  }) do
    eq(assert(read(text)).word, word)
  end
end

T["read()"]["knows the quotes of an architecture diagram, and no apostrophe is one"] = function()
  -- { line, what is left of it }
  for _, case in ipairs({
    { "service a '50 %% off' %% b", "service a '50 %% off'" },
    { "service a['x] %% y'] %% b", "service a['x] %% y']" },
    { "service a['it\\'s] %% y'] %% b", "service a['it\\'s] %% y']" },
    { "service a[Bob's %% x] %% b's", "service a[Bob's %% x]" },
    { "title Bob's %% it's", "title Bob's" },
    { "service a '50 %% off", "service a '50" },
    { "service a:::big '50 %% off' %% b", "service a:::big '50 %% off'" },
    { "service a::: one,two  '50 %% off' %% b's", "service a::: one,two  '50 %% off'" },
    { "service\194\160a '50 %% off' %% b", "service\194\160a '50 %% off'" },
    { "\194\160service a\194\160:::x\194\160'50 %% off'", "\194\160service a\194\160:::x\194\160'50 %% off'" },
    { "a:R -- L:b %% x -- y", "a:R -- L:b" },
    { "a:R -- L:b %% x -- y; accDescr { z", "a:R -- L:b" },
    { "a:R -[50 %% off]- L:b %% x -- y", "a:R -[50 %% off]- L:b" },
  }) do
    for _, keyword in ipairs({ "architecture", "architecture-beta" }) do
      eq({ case[1], assert(read(keyword .. "\n" .. case[1])).lines[2] }, case)
    end
  end
  -- In any other diagram an apostrophe quotes nothing.
  eq(assert(read("graph TD\nA '50 %% off'")).lines[2], "A '50")
end

T["read()"]["gives the first word and its line"] = function()
  local lines = { "", "  graph TD", "A" }
  eq(read("\n  graph TD\nA"), { lines = lines, raw = lines, left_out = {}, word = "graph", lnum = 2 })
  eq(assert(read("graph;A")).word, "graph")
  eq(assert(read("%%{init: {\n}}%% graph TD")).lnum, 2)
end

T["read()"]["keeps the number of every line"] = function()
  local source = "%% a\n---\ntitle: T\n---\n%%{init: {\n}}%%\ngraph TD %% b\naccDescr {\na\n}\nA"
  eq(read(source), {
    lines = { "", "", "", "", "", "", "graph TD", "", "", "", "A" },
    raw = vim.split(source, "\n"),
    left_out = { [6] = true },
    title = "T",
    word = "graph",
    lnum = 7,
  })
end

T["read()"]["cuts comments off, but no text"] = function()
  local cases = {
    { "%% a", "" },
    { "%%", "" },
    { "  %% a", "" },
    { "\194\160%% a", "" },
    { "  A %% b %% c", "  A" },
    { "A\194\160%% b", "A" },
    { "A;%% b", "A;" },
    { "A[a] %% see [b]", "A[a]" },
    { "A -- a --> B %% C -- b --> D", "A -- a --> B" },
    { "A --- B %% C -- D", "A --- B" },
    { "A -- b %% c", "A -- b" },
    { "A: :( %% sad", "A: :(" },
    { 'A: 5" %% b', 'A: 5"' },
    -- Text.
    { "A: 100%%", "A: 100%%" },
    { "A: a%%b", "A: a%%b" },
    { "A: 1% %b", "A: 1% %b" },
    { "A[a %% b]", "A[a %% b]" },
    { 'A["] %% b"] %% c', 'A["] %% b"]' },
    { "A(a %% b) %% c", "A(a %% b)" },
    { "A{a %% b}", "A{a %% b}" },
    { "A -->|a %% b| B", "A -->|a %% b| B" },
    { "A -- a %% b --> B", "A -- a %% b --> B" },
    { "A --a %% b--> B", "A --a %% b--> B" },
    { "A ==a %% b==> B", "A ==a %% b==> B" },
    { "A -.a %% b.-> B", "A -.a %% b.-> B" },
    { "A -- a ---- B %% c -- d", "A -- a ---- B" },
    { "A --x B %% c -- d", "A --x B" },
    { "A--)B: a %% c -- d", "A--)B: a" },
    { 'A -->|"a|b %% c"| B %% d', 'A -->|"a|b %% c"| B' },
    { "A -. a %% b .-> B", "A -. a %% b .-> B" },
    { "A == a %% b ==> B", "A == a %% b ==> B" },
    { 'A -- "a -- %% b" --> B', 'A -- "a -- %% b" --> B' },
  }
  for _, case in ipairs(cases) do
    eq({ case[1], lines_of(case[1]) }, { case[1], { case[2] } })
  end
end

T["read()"]["cuts comments off after the relations of a class diagram"] = function()
  local cases = {
    { "A <|-- B %% C -- D", "A <|-- B" },
    { "A *-- B : a %% b -- c", "A *-- B : a" },
    { "bar ()-- foo %% (a -- b)", "bar ()-- foo" },
    { "class A { %% uses {b}", "class A {" },
    -- Text.
    { 'A "1 %% 2" -- B', 'A "1 %% 2" -- B' },
    { 'note "a -- %% b"', 'note "a -- %% b"' },
  }
  for _, word in ipairs({ "classDiagram", "classDiagram-v2", "classDiagram-beta" }) do
    for _, case in ipairs(cases) do
      eq({ case[1], assert(read(word .. "\n" .. case[1])).lines[2] }, case)
    end
  end
end

T["read()"]["keeps the lines in the braces of a class but comments"] = function()
  -- { lines, what is left of them }
  local cases = {
    {
      "class A {\naccTitle : x\naccDescr {\n50 %% off\n %% c }\nx; accTitle: y\n}\naccTitle: z",
      "class A {\naccTitle : x\naccDescr {\n50 %% off\n\nx; accTitle: y\n}\n",
    },
    { "class A {\na %% b } %% c\nB -- C %% d", "class A {\na %% b }\nB -- C" },
    { "class A {\n}%% c\naccTitle: x", "class A {\n}\n" },
    { "class A { %% uses {b}\na %% b", "class A {\na %% b" },
    { "class A {\na %%{init: {}}%% b\nc %% d\n}", "class A {\na  b\nc %% d\n}" },
    { "class A { %%{init: {\n}}%%\nc %% d\n}", "class A {\n\nc %% d\n}" },
    { 'class `a}{b`["{"]:::s <<x>> {\na %% b', 'class `a}{b`["{"]:::s <<x>> {\na %% b' },
    { "namespace N { class A { x } class B {\na %% b", "namespace N { class A { x } class B {\na %% b" },
    { "namespace N {\nclass\194\160A {\na %% b\n}}\naccTitle: x", "namespace N {\nclass\194\160A {\na %% b\n}}\n" },
    { "class A { +x %% note } %% c", "class A { +x %% note }" },
    { "namespace N { class A { x; accTitle: y %% z } } %% c", "namespace N { class A { x; accTitle: y %% z } }" },
    { "class\194\160A\194\160{ x %% y } %% c", "class\194\160A\194\160{ x %% y }" },
    { "class `a %% b` %% c", "class `a %% b`" },
    { "`a %% b` --> C : it`s %% c", "`a %% b` --> C : it`s" },
    -- No braces of a class are open after the first line.
    { "class A : x {\na %% b", "class A : x {\na" },
    { "class A { x }\na %% b", "class A { x }\na" },
    { "class A {}\naccTitle: x", "class A {}\n" },
    { 'class A["{"]\na %% b', 'class A["{"]\na' },
    { "class `{`\na %% b", "class `{`\na" },
    { "class : {\na %% b", "class : {\na" },
    { "namespace N {\naccTitle: x\na %% b", "namespace N {\n\na" },
    { "classy {\na %% b", "classy {\na" },
  }
  for _, case in ipairs(cases) do
    local lines = assert(read("classDiagram\n" .. case[1])).lines
    eq({ case[1], table.concat(lines, "\n", 2) }, case)
  end
  -- Not in an ER diagram.
  eq(assert(read("erDiagram\nclass A {\na %% b")).lines[3], "a")
  -- Those of a C4 diagram hold statements too, its brackets arguments.
  eq(assert(read("C4Context\nNode(a, 5 %% b) { %% c {d}\n} %% e")).lines, { "C4Context", "Node(a, 5 %% b) {", "}" })
  local source = assert(read("C4Context\ntitle 5%%\nNode(a, b)%% c\n{%% d\n}%% e"))
  eq(source.lines, { "C4Context", "title 5%%", "Node(a, b)", "{", "}" })
  -- Nothing is taken out of a `c4-beta` diagram, whose parser knows its quotes.
  local lines = { "c4-beta %% a", "accTitle: b", 'person p "%% c" %% d' }
  source = assert(read("%% e\n" .. table.concat(lines, "\n")))
  eq(source.lines, { "", unpack(lines) })
  eq({ source.word, assert(read("c4-beta%% a")).word }, { "c4-beta", "c4-beta" })
end

T["read()"]["leaves comments after a statement of a use case diagram to its parser"] = function()
  local kept = { "A <<5 %% x>> %% y", "A --|> B %% a -- b", "A('b) %% c') %% accTitle: d", "A(5 %%{ x)" }
  local source = assert(read("usecase %% a\n" .. table.concat(kept, "\n")))
  eq(source.lines, { "usecase", unpack(kept) })
  source =
    assert(read("usecase\n  %% a\nA %%{wrap}%% %% b\naccTitle: c\naccDescr {\nd }\n%%{ e\n%%{init: {\n}}%% %% f\nB"))
  eq(source.lines, { "usecase", "", "A  %% b", "", "", "", "", "", "", "B" })
  -- In a kanban board only the directives go, on the line of the keyword too.
  source = assert(read("kanban a[b %% c\n%% d\naccTitle: e]\n%%{wrap}%%f %%{ g"))
  eq(source.lines, { "kanban a[b %% c", "%% d", "accTitle: e]", "f %%{ g" })
  -- In other diagrams a single quote is an apostrophe.
  eq(assert(read("graph TD\nA --> B 'x %% y'")).lines[2], "A --> B 'x")
end

T["read()"]["keeps the lines of an Ishikawa diagram but comments on a line of their own"] = function()
  -- { source, what is left of it }
  local cases = {
    { "ishikawa Costs 50 %% up\na %% b\n  %% c\n%%\nd", "ishikawa Costs 50 %% up\na %% b\n\n\nd" },
    { " ishikawa-beta %% a\nb", "ishikawa-beta\nb" },
    { "ishikawa\naccTitle: a\naccDescr {\n}", "ishikawa\naccTitle: a\naccDescr {\n}" },
    { "%% a\n%%{wrap}%% ishikawa a %%{wrap}%% %% b", "\nishikawa a  %% b" },
    { "ishikawa\na %%{init: {\n}}%% %% b\nc %%{ d\n%%{ e", "ishikawa\n\na  %% b\nc %%{ d\n" },
    { "ishikawa %%{wrap}%% %% a\n  %%{wrap}%% b\n%%{wrap}%% %%{ c", "ishikawa\n   b\n" },
    { "ishikawa\n  %%{ a\n}%%  b %%{\n}%%c", "ishikawa\n\n\n    b c" },
    { "ishikawa\n \227\128\128%% a", "ishikawa\n" },
    { "ishikawa\n%%{wrap}%% %% a", "ishikawa\n" },
  }
  for _, case in ipairs(cases) do
    eq({ case[1], table.concat(assert(read(case[1])).lines, "\n") }, case)
  end
  -- Only the first word of a diagram counts.
  eq(assert(read("graph TD\nishikawa a %% b")).lines[2], "ishikawa a")
end

T["read()"]["keeps a space before the ideographic spaces that end a line after a directive"] = function()
  local wide = "\227\128\128"
  -- { header, rest of the line after the directive, what is left of the line }
  local cases = {
    -- The type does not know them: they are text.
    { "erDiagram", wide, "A " .. wide },
    { "erDiagram", " " .. wide .. wide .. " ", "A  " .. wide .. wide },
    { "pie", wide, "A " .. wide },
    -- The type does: they go, but not the space for the directive.
    { "flowchart TD", wide, "A " },
    { "flowchart TD", " " .. wide .. wide .. " ", "A " },
    { "sequenceDiagram", wide, "A " },
    { "kanban", wide, "A " },
    -- Every type has these.
    { "erDiagram", " \194\160\t", "A" },
    { "flowchart TD", " \194\160\t", "A" },
  }
  for _, case in ipairs(cases) do
    local header, rest, left = unpack(case)
    eq({ header, rest, lines_after(header, "A %%{a}%%" .. rest)[1] }, { header, rest, left })
    eq({ header, rest, lines_after(header, "A %%{a}%% %%{b}%%" .. rest)[1] }, { header, rest, left })
  end
end

T["read()"]["keeps the metadata of an agentflow whole, but directives"] = function()
  -- { lines, what is left of them }
  for _, case in ipairs({
    { 'a@{ x: "b\n %% c\naccTitle: d\naccDescr {" } %% e', 'a@{ x: "b\n %% c\naccTitle: d\naccDescr {" }' },
    { "a@{\n%% b\n} --> c@{\n x: 1 %% d\n}; accTitle: e", "a@{\n%% b\n} --> c@{\n x: 1 %% d\n};" },
    { "a@{ x: 1 %%{b}%% y: 2 }", "a@{ x: 1  y: 2 }" },
    { "a@{ x: 1 %%{b\n}}%%\n} %% c", "a@{ x: 1 \n\n}" },
    { "a@{ x: 5 %%{ b\n} %% c", "a@{ x: 5 %%{ b\n}" },
    -- Only double quotes hide a brace.
    { "a@{ x: '} %% b' }", "a@{ x: '}" },
    { 'a@{ x: "} %% b" } %% c', 'a@{ x: "} %% b" }' },
    -- Text that has an `@{`.
    { "a[@{] %% b\nc}", "a[@{]\nc}" },
    -- Not closed.
    { 'a@{ x: "b\n c %% }\naccTitle: d', 'a@{ x: "b\n c\n' },
  }) do
    eq(
      { case[1], table.concat(assert(read("agentflow\n" .. case[1])).lines, "\n") },
      { case[1], "agentflow\n" .. case[2] }
    )
    eq(table.concat(assert(read("agentflow; " .. case[1])).lines, "\n"), "agentflow; " .. case[2])
  end
  -- What is around a directive of several lines is one line.
  eq(assert(read('agentflow\na@{ x: "b %%{c\n}%% d" }')).lines, { "agentflow", "", 'a@{ x: "b  d" }' })
  eq(assert(read('agentflow; a@{ x: "b %%{c\n}%%\nd" }')).lines, { "", 'agentflow; a@{ x: "b ', 'd" }' })
  -- No blank line comes between the lines of a quoted text.
  eq(lines_after("agentflow", 'a@{ x: "b\nc" %%{d\n}%% }'), { "", 'a@{ x: "b', 'c"  }' })
  eq(lines_after("agentflow", 'a@{ x: "b\nc" } %%{d\n}%% --> e@{ x: "f\ng %%{h\n}%%i" }'), {
    "",
    "",
    'a@{ x: "b',
    'c" }  --> e@{ x: "f',
    'g i" }',
  })
  eq(lines_after("agentflow", 'a@{ x: 1,\n y: 2 } %%{c\n}%% --> b["%%{c "\n}%%d"]'), {
    "a@{ x: 1,",
    "",
    "",
    ' y: 2 }  --> b["d"]',
  })
  -- A line that is like the one before the directive is another one.
  eq(lines_after("agentflow", "a@{\nx: 1\n} %%{c\n}%% ; b@{\ny: 2\n}"), { "a@{", "x: 1", "", "}  ; b@{", "y: 2", "}" })
  -- Other types have no such text.
  eq(lines_of('a@{ x: "b\n c %% d" }'), { 'a@{ x: "b', " c" })
end

T["read()"]["keeps the texts of the nodes of a mindmap, but comments on a line of their own"] = function()
  -- { lines, what is left of them }
  for _, case in ipairs({
    { 'a["b\n 5 %% c\n%% d\naccDescr: e"] %% f\n%% g', 'a["b\n 5 %% c\n\naccDescr: e"]\n' },
    { "a[b\n%% ]\n5 %% c] %% d", "a[b\n\n5 %% c]" },
    -- A quote opens a text only right after the bracket.
    { 'a[\n"b] %% "', 'a[\n"b]' },
    { "a[b %%{c}%%\n d] ::icon(e) %% f", "a[b \n d] ::icon(e)" },
    -- What is around a directive of several lines is one line.
    { "a[b %%{c\n}%% %% d]", "\na[b  %% d]" },
    -- No blank line comes between the lines of a text.
    { 'a["b\nc %%{d\n}%%\ne"]', '\na["b\nc \ne"]' },
    { 'a["b\nc" %%{d\n}%%]', '\na["b\nc" ]' },
    { 'a["b\nc"] %%{d\n}%% e', '\na["b\nc"]  e' },
    { 'a["b\nc"] %%{d\n}%%\ne', 'a["b\nc"]\n\ne' },
    { "a[b\n %%{c\n}%% %% d\n]", "a[b\n\n\n]" },
    { "a %% [b\n c %% d]", "a\n c" },
    { "::icon(a\n b %% c)", "::icon(a\n b" },
    { "a[b\n c %% d\naccTitle: e", "a[b\n c\n" },
  }) do
    eq({ case[1], table.concat(assert(read("mindmap\n" .. case[1])).lines, "\n") }, { case[1], "mindmap\n" .. case[2] })
  end
  eq(assert(read("mindmap a[b\n5 %% c] %% d\n e %% f")).lines, { "mindmap a[b", "5 %% c]", " e" })
end

T["read()"]["lists the lines that are no part of a text over several lines"] = function()
  -- { source, the numbers of these lines }
  for _, case in ipairs({
    { "mindmap\na[b\n\n%% c\n\nd]", { 3, 4 } },
    { "mindmap\na[b\n%%{c}%%\nd]", {} },
    { 'mindmap\na["b\n%%{c\n}%%\nd"]', { 2 } },
    { "mindmap\na[b\n%%{c\n\n}%%\nd]", { 3, 4 } },
    { "mindmap\na[b\n%%{c\n}%% %% d\n]", { 3, 4 } },
    { "stateDiagram-v2\nnote left of A\nb\n\n%% c\nd %% e\nend note", { 4, 5 } },
    { "stateDiagram-v2\nnote left of A\nb\n%%{c\n}%%\nd\nend note", { 5 } },
    { "stateDiagram-v2\nnote left of A %%{c\n}%%\n%% d\nb\nend note", { 3, 4 } },
    -- In metadata nothing is a comment, and the parser of a kanban board reads them.
    { 'agentflow\na@{ x: "b\n\n%% c\nd" }', {} },
    { 'kanban\na["b\n\n%% c\nd"]', {} },
  }) do
    local left_out = vim.tbl_keys(assert(read(case[1])).left_out)
    table.sort(left_out)
    eq({ case[1], left_out }, case)
  end
end

T["read()"]["leaves out directives"] = function()
  eq(lines_of("%%{init: {}}%%\nA"), { "", "A" })
  eq(lines_of(" %%{wrap}%%\194\160"), { "" })
  eq(lines_of("%%{wrap}%% A %%{wrap}%% B"), { " A  B" })
  -- One that nothing closes is a comment, also with another one after it.
  eq(lines_of("%%{ a\nA"), { "", "A" })
  eq(lines_of("%%{ a\nA\n%%{init: {}}%%\nB"), { "", "A", "", "B" })
end

T["read()"]["joins the statement around a directive of several lines on the last of them"] = function()
  -- { lines, what is left of them }
  for _, case in ipairs({
    { "A %%{init: {\n'a': 1\n}}%% B\nC", { "", "", "A  B", "C" } },
    { "A %%{a\n}%% B %%{a\n}%% C\nD", { "", "", "A  B  C", "D" } },
    { "A %%{a}%% B %%{a\n}%% C %%{a}%% D", { "", "A  B  C  D" } },
    -- With nothing after it, the statement stays on its line.
    { "A %%{a\n}%%\nB", { "A", "", "B" } },
    { "A %%{a\n}%% %%{a\n}%% %% b\nB", { "A", "", "", "B" } },
    { "A %%{a\n}%% B %%{a\n}%%\nC", { "", "A  B", "", "C" } },
    { "A\n%%{a\n}%%\nB", { "A", "", "", "B" } },
    { "A\n%%{a\n}%% B", { "A", "", " B" } },
    -- In a quoted text, also when the directive has a quote that seems to close it.
    { 'A["a %%{a\n}%% b"] --> B["5 %% c"] %% "d"', { "", 'A["a  b"] --> B["5 %% c"]' } },
    { 'A["a %%{"a":\n"b"}%% b"] --> B["5 %% c"]', { "", 'A["a  b"] --> B["5 %% c"]' } },
    { 'A["a%%{"a":\n1}%%b %%{a\n}%% %% c"] %% d', { "", "", 'A["ab  %% c"]' } },
    -- It is no white space.
    { "A -%%{a\n}%%-> B", { "", "A --> B" } },
    { 'A["a"%%{a\n}%%] --> B', { "", 'A["a"] --> B' } },
    { "A -- 5 %%{a\n}%% %% off --> B %% c", { "", "A -- 5  %% off --> B" } },
    -- What follows a text for screen readers is a statement of its own.
    { "A; accDescr {\na } B", { "A;", " B" } },
    { "A %%{a\n}%% B; accDescr {\na } C", { "", "A  B;", " C" } },
    { "A; %%{a\n}%% accDescr {\na } C", { "", "A;", " C" } },
    -- What is read of the text after it is what is read without it.
    { 'A["50 %% off %%{a\n}%% b"] --> B', { "", 'A["50 %% off  b"] --> B' } },
    { "A: hi (x %%{a\n}%%%% c", { "A: hi (x", "" } },
    { "%% a %%{b\n}%% c\nA", { "", "", "A" } },
    { "accTitle: a %%{b\n}%% c\nA", { "", "", "A" } },
  }) do
    eq({ case[1], lines_of(case[1]) }, case)
  end
end

T["read()"]["joins what is around a directive of several lines in every kind of diagram"] = function()
  -- { source, its lines }
  for _, case in ipairs({
    { "flowchart %%{a\n}%% LR\nA", { "", "flowchart  LR", "A" } },
    { "flowchart%%{a\n}%% LR\nA", { "", "flowchart  LR", "A" } },
    -- No blank line comes between the lines of a quoted text.
    { 'gitGraph\ncommit id: "a\nb %%{a\n}%% c"', { "gitGraph", "", 'commit id: "a', 'b  c"' } },
    {
      'gitGraph\ncommit id: "a\nb %%{a\n}%%\nc" %%{a\n}%% tag: "d"',
      {
        "gitGraph",
        "",
        "",
        'commit id: "a',
        "b ",
        'c"  tag: "d"',
      },
    },
    { 'kanban\na["b\nc %%{a\n}%% d"]\ne', { "kanban", "", 'a["b', 'c  d"]', "e" } },
    { "kanban\na[b\nc %%{a\n}%%\nd]", { "kanban", "", "a[b", "c ", "d]" } },
    { "kanban\na[b]\nc[d %%{a\n}%% e]", { "kanban", "a[b]", "", "c[d  e]" } },
    { 'packet\n0-1: %%{a\n}%% "a %% b"', { "packet", "", '0-1:  "a %% b"' } },
    { 'packet\n0-1: "a %%{"a":\n1}%% %% b" %% c', { "packet", "", '0-1: "a  %% b"' } },
    { 'packet\n0-1: "a %%{a\n}%%\nb"', { "packet", "", '0-1: "a ', 'b"' } },
    { 'pie %%{a\n}%% showData\n"a": 1', { "", "pie  showData", '"a": 1' } },
    { "pie\n'a %%{'a':\n1}%% b': 1", { "pie", "", "'a  b': 1" } },
    { 'treemap\n"a %%{"a":\n1}%% b": 1', { "treemap", "", '"a  b": 1' } },
    { 'quadrantChart\n"a %%{"a":\n1}%% b": [0, 1]', { "quadrantChart", "", '"a  b": [0, 1]' } },
    { "cynefin\ncomplex 'a %%{'a':\n1}%% b'", { "cynefin", "", "complex 'a  b'" } },
    { 'gitGraph\ncommit id: "a %%{"a":\n1}%% b"', { "gitGraph", "", 'commit id: "a  b"' } },
    { "stateDiagram-v2\na --> %%{a\n}%% b", { "stateDiagram-v2", "", "a -->  b" } },
    { "stateDiagram-v2\na --> b : c %%{a\n}%% 100%% d", { "stateDiagram-v2", "", "a --> b : c  100%% d" } },
    { "architecture\nservice a 'x %%{a\n}%% 5 %% z'[T]", { "architecture", "", "service a 'x  5 %% z'[T]" } },
    -- Those whose parsers read comments and the directives of one line keep the white space as it is.
    { "xychart\ntitle a %%{b\n}%% c", { "xychart", "", "title a  c" } },
    { "railroad\na = b%%{b\n}%%  c %%{d}%% %% e", { "railroad", "", "a = b  c %%{d}%% %% e" } },
    { "c4-beta %%{b\n}%% dynamic", { "", "c4-beta  dynamic" } },
    { "zenuml\nA %%{b\n}%% \nB", { "zenuml", "A  ", "", "B" } },
    -- Those of JSON and YAML read all directives.
    { 'json\n{"a": %%{b\n}%% 1}', { "json", '{"a": %%{b', "}%% 1}" } },
    { "yaml\na: %%{b\n}%% 1", { "yaml", "a: %%{b", "}%% 1" } },
    { "%%{a\n}%% json\n{}", { "", " json", "{}" } },
    -- Front matter is looked for before.
    { "---%%{a\n}%%\ntitle: b\n---\nx", { "---", "", "title: b", "---", "x" } },
    { "---\ntitle: b\n---\nx %%{a\n}%% c", { "", "", "", "", "x  c" } },
    { "classDiagram\nclass A {\n+x %%{a\n}%% y }\nB %% c", { "classDiagram", "class A {", "", "+x  y }", "B" } },
    { "erDiagram\nA ||--o{ %%{a\n}%% B : c", { "erDiagram", "", "A ||--o{  B : c" } },
    { "sequenceDiagram\nA->>B: %%{a\n}%% c", { "sequenceDiagram", "", "A->>B:  c" } },
    { "kanban\na[b %%{a\n}%% c]", { "kanban", "", "a[b  c]" } },
    { "usecase\nA --> %%{a\n}%% B", { "usecase", "", "A -->  B" } },
  }) do
    eq({ case[1], assert(read(case[1])).lines }, case)
  end
end

T["read()"]["leaves out the texts for screen readers"] = function()
  eq(lines_of("accTitle: a; b\naccDescr : c\nA"), { "", "", "A" })
  eq(lines_of("  ACCTITLE: a\naccTitle\194\160: a"), { "", "" })
  eq(lines_of("A; accTitle: a"), { "A;" })
  eq(lines_of("style A fill:#bbf; accTitle: a"), { "style A fill:#bbf;" })
  eq(lines_of("style A fill:#bbf,color:#fff; accTitle: a"), { "style A fill:#bbf,color:#fff;" })
  eq(lines_of("accDescr { a } A"), { " A" })
  eq(lines_of("accDescr{\n  a %% b\n  } A\nB"), { "", "", " A", "B" })
  -- Text, or a name.
  for _, line in ipairs({
    "accTitle->>A: x",
    "accTitle --> B",
    "A: x#59; accTitle: a",
    "A: x # b; accDescr {",
    "A: x #abc d; accDescr {",
    "A:#9829;accTitle: a",
    'A["; accTitle: a"]',
  }) do
    eq(lines_of(line), { line })
  end
end

T["read()"]["reads the title of front matter"] = function()
  local cases = {
    { "title: A title", "A title" },
    { "title:   a \t b  ", "a b" },
    { "title: a:b # c", "a:b" },
    { "title: a#b", "a#b" },
    { 'title: "a # \\"b\\" \\\\" # c', 'a # "b" \\' },
    { "title: 'it''s'", "it's" },
    { 'title: "a" b', "a" },
    { 'title: "a', '"a' },
    { "  config:\n    title: no\n  title: yes", "yes" },
    { "# title: no\ntitle: yes\r", "yes" },
    { "title: a\ntitle: b", "a" },
    { "title: 日本", "日本" },
    { "text: |\n  ---\ntitle: a", "a" },
  }
  for _, case in ipairs(cases) do
    eq({ case[1], title_of(case[1]) }, { case[1], case[2] })
  end
end

T["read()"]["finds no title in front matter without one"] = function()
  for _, text in ipairs({
    "",
    "title:",
    "title: ",
    "title: ~",
    "title: null",
    'title: ""',
    "title: ''",
    "title: # a",
    "title: |\n  a",
    "title: >-\n  a",
    "config:\n  title: a",
    "subtitle: a",
  }) do
    eq({ text, title_of(text) }, { text, nil })
  end
end

T["read()"]["reads front matter that is indented, or has CRLF line ends"] = function()
  eq(assert(read("  ---\n  title: a\n  ---\n  x")).title, "a")
  eq(assert(read("---\r\ntitle: a\r\n---\r\nx\r")).title, "a")
end

T["read()"]["reads front matter once, at the top only"] = function()
  eq(assert(read("---\n---\n---\nx")).word, "---")
  eq(lines_of("---\ntitle: a\n---"), { "---", "title: a", "---" })
end

T["read()"]["takes a long hostile source at once"] = function()
  local started = vim.uv.hrtime()
  for _, piece in ipairs({
    "- ",
    "-- ",
    "-. ",
    "==",
    "#",
    "#a",
    "[",
    '["',
    '"',
    "|",
    "a%%",
    " %",
    "; ",
    "#59;accTitle:",
    "%%{",
    "{ (",
    "A %%{\n}%% ",
    '[" %%{ "\n}%% ',
    "%%{a}%% ",
    "a %%{a}%% ",
  }) do
    read("x\n" .. piece:rep(50000))
    read("x\nA " .. (piece .. "\n"):rep(20000))
  end
  read("x\n[" .. ('""'):rep(50000) .. "]")
  read("x\n" .. ("A %%{ a\n"):rep(20000))
  eq((vim.uv.hrtime() - started) / 1e9 < 5, true)
end

T["read()"]["takes many directives between the braces of classes or the quotes of icons at once"] = function()
  local started = vim.uv.hrtime()
  for _, source in ipairs({
    { "classDiagram", "{ %%{a}%% " },
    { "classDiagram", "class A { } %%{a}%% " },
    { "architecture", "' \194\160%%{a}%% " },
  }) do
    read(source[1] .. "\n" .. source[2]:rep(10000))
  end
  -- About 0.3 s on a normal machine, and more than 25 s when the whole line is read again after each directive.
  eq((vim.uv.hrtime() - started) / 1e9 < 5, true)
end

T["read()"]["takes a long text of many directives of several lines at once"] = function()
  local started = vim.uv.hrtime()
  for _, start in ipairs({
    'gitGraph\ncommit id: "',
    'kanban\na["',
    'treemap\n"',
    'mindmap\na["',
    'agentflow\na@{ x: "',
    "flowchart\n",
    "xychart\n",
  }) do
    for _, piece in ipairs({ "a %%{\n}%% b\n", "a %%{\n}%% ", "%%{\n}%%", "%%{\n" }) do
      read(start .. piece:rep(10000))
    end
  end
  eq((vim.uv.hrtime() - started) / 1e9 < 5, true)
end

T["read()"]["numbers the errors in joined lines"] = function()
  local function error_of(source)
    local _, err = read(source)
    return err and err.message
  end
  eq(error_of("graph TD\nA %%{a\n}%%\nB\naccDescr {"), "line 5: `accDescr` is not closed")
  eq(error_of("graph TD\nA; %%{a\n}%% accDescr {"), "line 3: `accDescr` is not closed")
end

T["read()"]["takes a long hostile agentflow or mindmap at once"] = function()
  local started = vim.uv.hrtime()
  for _, piece in ipairs({
    "a@{",
    'a@{ "',
    "a@{}",
    "a@{%%{",
    "a@{ %%{ } ",
    "a@{%%{}%%}",
    '["',
    '["`',
    "a[",
    "(b)",
    "%% ",
    "%%{a}%%",
    "a@{ %%{\n}%% ",
    '" %%{\n}%% \n',
  }) do
    for _, start in ipairs({ "agentflow\n", "agentflow\na@{", "mindmap\n", "mindmap\na[" }) do
      read(start .. piece:rep(5000))
      read(start .. (piece .. "\n"):rep(5000))
      read(start .. (piece .. "\n"):rep(5000) .. "}")
    end
  end
  -- About 1.9 s on a normal machine. A macOS runner in CI can take several times as long.
  local seconds = (vim.uv.hrtime() - started) / 1e9
  if seconds > 15 then
    error(("reading took %.1f s"):format(seconds), 0)
  end
end

T["is_keyword()"] = function()
  eq(Source.is_keyword("pie", { "pie" }), true)
  eq(Source.is_keyword("pie-beta", { "pie" }), true)
  eq(Source.is_keyword("c4-beta", { "c4-beta" }), true)
  eq(Source.is_keyword("c4", { "c4-beta" }), false)
  eq(Source.is_keyword("pie-beta-beta", { "pie" }), false)
  eq(Source.is_keyword("-beta", { "pie" }), false)
end

T["render()"] = MiniTest.new_set()

local PLAIN = {
  ["flowchart"] = "flowchart LR\n A[Start here] --> B",
  ["graph"] = "graph TD\n A --> B",
  ["sequenceDiagram"] = "sequenceDiagram\n A->>B: Hi",
}

for keyword, plain in pairs(PLAIN) do
  local extra = plain:gsub("^%w+", "%0-beta", 1):gsub("\n", " %%%% a\n accDescr {\n  A\n }\n accTitle: b\n", 1)
  extra = "%%{init: {'theme': 'dark'}}%%\n" .. extra .. " %% c"

  T["render()"]["draws a " .. keyword .. " the same with what draws nothing"] = function()
    eq(mermaid.render(extra), mermaid.render(plain))
    eq(mermaid.render("---\nconfig:\n  theme: dark\n---\n" .. extra), mermaid.render(plain))
  end

  T["render()"]["draws the title above a " .. keyword] = function()
    local expected = assert(mermaid.render(plain))
    local diagram = assert(mermaid.render("---\ntitle: T\n---\n" .. extra))
    eq(vim.trim(table.remove(diagram.lines, 1)), "T")
    eq(table.remove(diagram.chunks, 1)[2], { "T", "text" })
    eq(
      diagram,
      { lines = expected.lines, chunks = expected.chunks, width = expected.width, height = expected.height + 1 }
    )
  end
end

T["render()"]["draws a statement around a directive of several lines as without it"] = function()
  -- { source with a `@` for the directive }
  for _, source in ipairs({
    "flowchart LR\nA --> @ B",
    "flowchart @ LR\nA --> B",
    'flowchart LR\nA["a @ b"] @ --> @ B["50 %% c"]',
    "stateDiagram-v2\na --> @ b",
    'packet\n0-1: @ "a"',
    'pie @ showData\n"a": 1',
    "sequenceDiagram\nA->>B: @ hi",
    "classDiagram\nA --> @ B : x",
    "erDiagram\nA ||--o{ @ B : has",
    'agentflow\nA@{ label: "a @ b" } --> B',
    'mindmap\na["b @ c"]',
  }) do
    local plain = assert(mermaid.render((source:gsub("@ ", ""))))
    local directive = '%%{init: {"theme":\n"dark"}}%% '
    eq({ source, mermaid.render((source:gsub("@ ", (directive:gsub("%%", "%%%%"))))) }, { source, plain })
  end
end

-- For each type whose parser reads its own comments and directives: `source`, in which a `@` is where a directive may be
-- on one line or several, and `quoted`, where only one over several lines is none of the text.
local OWN_READERS = {
  {
    source = "wardley\ntitle My @ map\ncomponent Cup @ of @ Tea @ [0.79, @ 0.61]\ncomponent B [0.2, 0.3]\nCup of @ Tea @ -> @ B; a @ b",
  },
  { source = "wardley\ntitle @ T@op\ncomponent C@up [0.79, 0.61] @", quoted = 'component "a @ b" [0.1, 0.2]' },
  { source = "zenuml\ntitle My @ title\nA @ -> B: say @ this\nif (x) @ { B->A: b @ c }" },
  { source = "zenuml\ntitle @ My title @\nA->B: @ say\nB->A: th@is @", quoted = '"a @ b"->A: hi' },
  {
    source = 'railroad\ntitle My @ title\na = @ sequence(terminal(@ "b"), @ nonterminal("c")) @ ;',
    quoted = 'd = terminal("a @ b") ;',
  },
  { source = 'railroad\ntitle @ "My title" @\na = nonterminal("b") ;', quoted = 'd = terminal("a@b") ;' },
  { source = "railroad-ebnf\ntitle My @ title\na = @ b @ | @ c ;", quoted = "d = 'a @ b' ;" },
  { source = "railroad-ebnf\ntitle @ 'My title' @\na = b ; @", quoted = 'd = "a@b" ;' },
  { source = "railroad-abnf\ntitle My @ title\na = @ b @ / @ c ;", quoted = 'd = "a @ b" ;' },
  { source = 'railroad-abnf\ntitle @ "My title" @\na = b ;', quoted = 'd = "a@b" ;' },
  { source = "railroad-peg\ntitle My @ title\na <- @ b @ / @ c ;", quoted = 'd <- "a @ b" ;' },
  { source = 'railroad-peg\ntitle @ "My title" @\na <- b ;', quoted = 'd <- "a@b" ;' },
  { source = 'eventmodeling\ntf 1 @ ui A @ { a: @ "b@c" }\ntf @ 2 cmd B @ ->> @ 1' },
  { source = "eventmodeling\ntf 1 ui A [[D]]\ndata D @ {\na @ b\n  c @\nd\n}" },
  { source = 'c4-beta @ dynamic\ntitle a b @\nperson @ p @ "P" @\nperson q "Q"', quoted = 'person r "a @ b" "c@d"' },
  { source = "radar\ntitle a @ b\naxis @ a, @ b\ncurve @ x{1, @ 2} @\nmax @ 5", quoted = 'curve y["a @ b"]{2,1}' },
  { source = "xychart\ntitle a @ b\nx-axis c @ d [e @ f, @ g]\nbar @ [1, @ 2]", quoted = 'line "a @ b" [2, 1]' },
  {
    source = "venn\ntitle a @ b\nset @ A @ : @ 3\n  text @ x\nset B\nunion A, @ B",
    quoted = 'set C["a @ b"]\nset "d @ e"',
  },
}

T["render()"]["draws what types that read their own directives have around one as without it"] = function()
  ---The drawings of `source` with `directive` for each `@` in turn, and for all at once.
  local function compare(source, directive)
    local plain = assert(mermaid.render((source:gsub("@", ""))))
    local filler = directive:gsub("%%", "%%%%")
    eq({ source, mermaid.render((source:gsub("@", filler))) }, { source, plain })
    for pos in source:gmatch("()@") do
      local one = source:sub(1, pos - 1):gsub("@", "") .. directive .. source:sub(pos + 1):gsub("@", "")
      eq({ one, mermaid.render(one) }, { one, plain })
    end
  end
  for _, case in ipairs(OWN_READERS) do
    compare(case.source, "%%{init: {}}%%")
    compare(case.source, "%%{init: {\"theme\":\n\n'dark'}\n}%%")
    if case.quoted then
      compare(case.source:gsub("@", "") .. "\n" .. case.quoted, "%%{init: {\"theme\":\n\n'dark'}\n}%%")
    end
  end
end

T["render()"]["draws texts over several lines without the lines of a directive in them"] = function()
  -- { source, the same without its directives }
  for _, case in ipairs({
    { 'railroad\na = terminal("b\nc %%{x\n\n}%%d") ;', 'railroad\na = terminal("b\nc d") ;' },
    { "railroad-ebnf\na = 'b\\\nc%%{x\n}%%\nd' ;", "railroad-ebnf\na = 'b\\\nc\nd' ;" },
    { "railroad-ebnf\na = 'b\\\n%%{x\n}%%c' ;", "railroad-ebnf\na = 'b\\\nc' ;" },
    { 'railroad-ebnf\na = "b\n%%{x\n}%%\nd" ;', 'railroad-ebnf\na = "b\n\nd" ;' },
    { 'railroad-abnf\na = "b\nc%%{x\n}%% d" ;', 'railroad-abnf\na = "b\nc d" ;' },
    { 'railroad-peg\na <- "b\r\nc%%{x\n}%% d" ;', 'railroad-peg\na <- "b\nc d" ;' },
    {
      "eventmodeling\ntf 1 ui A [[D]]\ndata D {\na\nb%%{x\n\n}%%c\nd\n}",
      "eventmodeling\ntf 1 ui A [[D]]\ndata D {\na\nbc\nd\n}",
    },
    {
      "eventmodeling\ntf 1 ui A [[D]]\ndata D {\na\n%%{x\n}%%\nd\n}",
      "eventmodeling\ntf 1 ui A [[D]]\ndata D {\na\n\nd\n}",
    },
    -- A title may be on the line below its word.
    { "venn\ntitle\na %%{x\n\n}%%b\nset A", "venn\ntitle\na b\nset A" },
    { "venn\ntitle\n%%{x\n}%%b\nset A", "venn\ntitle\nb\nset A" },
    -- What a text names is still found.
    { 'venn\nset "a\nb %%{x\n}%%c"\nset B\nunion "a\nb c", B', 'venn\nset "a\nb c"\nset B\nunion "a\nb c", B' },
    {
      'wardley\ncomponent "a\nb %%{x\n}%%c" [0.1, 0.2]\ncomponent B [0.5, 0.6]\n"a\nb c" -> B',
      'wardley\ncomponent "a\nb c" [0.1, 0.2]\ncomponent B [0.5, 0.6]\n"a\nb c" -> B',
    },
    -- In a comment, which then ends where its last line does.
    { "zenuml\n// a %%{x\n}%% b\nA->B: c", "zenuml\n// a  b\nA->B: c" },
    { "railroad\n/* a %%{x\n}%% */ a = terminal('b') ;", "railroad\na = terminal('b') ;" },
  }) do
    eq({ case[1], mermaid.render(case[1]) }, { case[1], (assert(mermaid.render(case[2]))) })
  end
end

T["render()"]["reads percent signs after a directive in a text as without the directive"] = function()
  -- The source, with `#` for the text, and whether `%%` is a part of the text.
  for _, case in ipairs({
    { "stateDiagram-v2\nA\nnote right of A\n#\nend note", true },
    { 'kanban\nc\n  a["#"]', true },
    { "kanban\nc\n  a[#]", true },
    { 'kanban\nc\n  a@{ label: "#" }', true },
    { "classDiagram\nclass A {\n#\n}", true },
    { "classDiagram\nclass A {\n# }", true },
    { 'usecase\nU["#"]', true },
    { "usecase\nactor A <<#>>", true },
    { "sankey\n#,B,1", true },
    -- After a statement they still start a comment.
    { "stateDiagram-v2\nA\nnote right of A : #", false },
    { "classDiagram\nclass A {\ny\n}\nA : #", false },
    { "flowchart LR\nA --> #", false },
  }) do
    local source, is_text = case[1], case[2]
    local function draw(with)
      return mermaid.render((source:gsub("#", (with:gsub("%%", "%%%%")))))
    end
    local drawing = draw("x %%{b}%% %% d %%{c}%% e")
    eq({ source, drawing }, { source, draw("x %% d e") })
    eq({ source, vim.inspect(drawing):find("x %% d e", 1, true) ~= nil }, { source, is_text })
    -- One over several lines gives the same.
    eq({ source, draw("x %%{\nb}%% %% d %%{\nc}%% e") }, { source, drawing })
  end
end

T["render()"]["skips a line that starts with percent signs after a directive"] = function()
  for _, source in ipairs({
    "stateDiagram-v2\nA\nnote right of A\nx\n#y\nend note",
    'kanban\nc\n  a["x\n#y"]',
    'kanban\nc\n  a@{ label: "x\n#y" }',
    "classDiagram\nclass A {\nx\n#y\n}",
    "usecase\n#actor A",
    "sankey\n#A,B,1",
  }) do
    local plain = assert(mermaid.render((source:gsub("#", ""))))
    for _, comment in ipairs({ "%%{b}%% %% d", "  %%{b}%% %% d %%{c}%% e", "%%{b}%% %%{c}%% %% d" }) do
      local with = source:gsub("#", (comment:gsub("%%", "%%%%")) .. "\n")
      eq({ with, mermaid.render(with) }, { with, plain })
    end
  end
end

T["read()"]["reads statements after the brace of a class and a directive"] = function()
  for _, case in ipairs({
    { "} %%{b}%% %% c", "}" },
    { "} %%{b}%% %% c %%{d}%% e", "}" },
    { "x %%{b}%% } %%{c}%% %% d", "x  }" },
    { "x %%{b}%% %% c } %% d", "x  %% c }" },
  }) do
    eq(assert(read("classDiagram\nclass A {\n" .. case[1])).lines[3], case[2])
  end
end

T["render()"]["reads a brace right after a directive as a brace"] = function()
  -- With a `@` for the directive, and a comment right after the closing brace.
  for _, source in ipairs({
    'c4-beta\nsoftwareSystem q "Q" @{\n container c "C"\n}%% c',
    "radar\naxis a, b\ncurve x@{\n1, 2\n}%% c",
    "wardley\ncomponent P [0.5, 0.5]\npipeline P @{\n component a [0.3]\n}%% c",
  }) do
    local plain = assert(mermaid.render((source:gsub("@", ""))))
    eq({ source, mermaid.render((source:gsub("@", "%%%%{a}%%%%"))) }, { source, plain })
  end
end

T["render()"]["keeps names apart that differ in a blank line"] = function()
  for _, source in ipairs({
    'wardley\ncomponent "a\n\nx" [0.1, 0.2]\ncomponent "a\nx" [0.7, 0.6]',
    'venn\nset "a\n\nx"\nset "a\nx"',
  }) do
    local text = table.concat(assert(mermaid.render(source)).lines, "\n")
    eq({ source, select(2, text:gsub("a x", "")) }, { source, 2 })
  end
end

T["render()"]["takes a directive on one line out of a title in which quotes are signs like others"] = function()
  for _, source in ipairs({
    'wardley\ntitle "a @b"\ncomponent c [0.1, 0.2]',
    'wardley\ntitle 5" @ pipe 6"\ncomponent c [0.1, 0.2]',
    'wardley\ncomponent c [0.1, 0.2]\ncomponent d [0.7, 0.6]\nc->d; "a @b" e',
    'railroad\ntitle My "a @b" c\na = terminal("b") ;',
  }) do
    local plain = assert(mermaid.render((source:gsub("@", ""))))
    eq({ source, mermaid.render((source:gsub("@", "%%%%{x}%%%%"))) }, { source, plain })
  end
end

---A sample for each word that diagrams start with, but Ishikawa diagrams, where `accDescr` is text.
---@return table<string, string> sources by the word
local function samples_by_word()
  local sources = {}
  for _, sample in ipairs(samples) do
    local word = sample.source:match("^(%a[%w%-:]*)[^\n]*\n")
    if word and not Source.is_keyword(word, { "ishikawa" }) then
      sources[word] = sources[word] or sample.source
    end
  end
  return sources
end

---`source` with `block` below its first line.
local function with_block(source, block)
  local first, rest = source:match("^([^\n]*\n)(.*)$")
  return first .. block .. "\n" .. rest
end

T["render()"]["skips a directive in a block for screen readers in every type"] = function()
  local sources = samples_by_word()
  for _, kind in ipairs(mermaid.TYPES) do
    local found = kind.name == "ishikawa"
    for word in pairs(sources) do
      found = found or Source.is_keyword(word, kind.keywords)
    end
    eq({ kind.name, found }, { kind.name, true })
  end
  for word, source in pairs(sources) do
    local plain = assert(mermaid.render(with_block(source, "accDescr { a b }")))
    eq({ word, plain }, { word, (assert(mermaid.render(source))) })
    -- With a `@` for the directive.
    for _, block in ipairs({
      "accDescr { a @ b }",
      "accDescr {@}",
      "accDescr {@ a @@ b@}",
      "accDescr {\na @ b\n}",
      "accDescr {\na @\nb\n}",
      "accDescr {\na\n@\nb }",
      "accDescr {\n@ a @\n@\n@}",
    }) do
      local text = with_block(source, (block:gsub("@", "%%%%{init: {}}%%%%")))
      eq({ word, block, mermaid.render(text) }, { word, block, plain })
    end
    -- One over several lines, a comment, and one that nothing closes.
    for _, block in ipairs({
      "accDescr { a %%{init:\n{}}%% b }",
      "accDescr {\na\n%%{init: {\n}\n}%%\nb }",
      "accDescr { a %% b }",
      "accDescr {\n%% b }",
      "accDescr { a %%{ b }",
    }) do
      eq({ word, block, mermaid.render(with_block(source, block)) }, { word, block, plain })
    end
    -- A directive after one that nothing closes, which a kanban board does not find.
    if word ~= "kanban" then
      local text = with_block(source, "accDescr { a %%{ b %%{init: {}}%% }")
      eq({ word, mermaid.render(text) }, { word, plain })
    end
  end
end

T["render()"]["names a block for screen readers whose only brace is in a directive"] = function()
  for word, source in pairs(samples_by_word()) do
    -- An event modeling diagram does not name the block.
    if word ~= "eventmodeling" then
      local _, err = mermaid.render(source:match("^[^\n]*\n") .. "\naccDescr { a\n%%{init: {}}%% b")
      eq({ word, err }, { word, { kind = "syntax", message = "line 3: `accDescr` is not closed" } })
    end
  end
end

T["render()"]["reads a block for screen readers with many directives at once"] = function()
  local started = vim.uv.hrtime()
  for word in pairs(samples_by_word()) do
    for _, piece in ipairs({ "%%{", "%%{a}%%", "%", "%%{ a\n" }) do
      mermaid.render(word .. "\naccDescr { " .. piece:rep(20000))
    end
  end
  eq((vim.uv.hrtime() - started) / 1e9 < 10, true)
end

T["render()"]["reads many titles of a Venn diagram on lines of their own at once"] = function()
  local started = vim.uv.hrtime()
  mermaid.render("venn\nset A%%{\n}%%\n" .. ("title\na\n"):rep(20000))
  -- It took 11 seconds.
  eq((vim.uv.hrtime() - started) / 1e9 < 3, true)
end

T["render()"]["draws a directive on one line in quotes, in types that read their own"] = function()
  for _, source in ipairs({
    'zenuml\ntitle a "b %%{x}%% c" d\nA->B: x',
    'zenuml\nA->B: a "b %%{x}%% c" %%{y}%%d',
    'railroad\ntitle "b %%{x}%% c"\na = terminal("b") ;',
    'railroad-ebnf\na = "b %%{x}%% c" ;',
    'wardley\ncomponent "b %%{x}%% c" [0.1, 0.2]',
    'radar\naxis a["b %%{x}%% c"]\ncurve d{1}',
    'xychart\ntitle "b %%{x}%% c"\nbar [1]',
    'venn\nset a["b %%{x}%% c"]',
    'c4-beta\nperson p "b %%{x}%% c"',
  }) do
    local diagram = assert(mermaid.render(source))
    local text = table.concat(diagram.lines, "\n")
    eq({ source, text:find("b %%{x}%% c", 1, true) ~= nil, text:find("%%{y}", 1, true) }, { source, true, nil })
  end
end

T["render()"]["numbers errors around a directive in types that read their own"] = function()
  -- { source, the start of its error }
  for _, case in ipairs({
    { "wardley\ncomponent A %%{a\n}%% ?", "line 3: " },
    { "zenuml\nA->B: %%{a\n}%% b\n}", "line 4: " },
    { "railroad\na = %%{a\n}%% ? ;", "line 3: " },
    { "railroad-ebnf\na = 'b\nc %%{a\n}%%' ;\nd = ) ;", "line 5: " },
    { "railroad-abnf\na = %%{a\n}%% ) ;", "line 3: " },
    { "railroad-peg\na <- %%{a\n}%% ) ;", "line 3: " },
    { "eventmodeling\ntf 1 %%{a\n}%% ?", "line 3: " },
    { "eventmodeling\ntf 1 ui A { a %%{a\n}%% }\n?", "line 4: " },
    { 'c4-beta\nperson p "a %%{a\n}%%" ?', "line 3: " },
    { "radar\naxis a %%{a\n}%% ?", "line 3: " },
    { "xychart\nbar %%{a\n}%% ?", "line 3: " },
    { "venn\nset A %%{a\n}%% ?", "line 3: " },
    { 'venn\nset "a %%{a\n}%% b"\n\n?', "line 5: " },
  }) do
    local _, err = mermaid.render(case[1])
    eq({ case[1], err and err.message:sub(1, #case[2]) }, case)
  end
end

T["render()"]["numbers a joined statement by its last line"] = function()
  local function line_of_error(source)
    local _, err = mermaid.render("flowchart LR\n" .. source)
    return err and err.message:match("^line %d+")
  end
  eq(line_of_error("A --> %%{a\n}%% %%{a\n}%% ["), "line 4")
  eq(line_of_error("A --> %%{a\n}%% B\nC --> ["), "line 4")
  eq(line_of_error("A --> [ %%{a\n}%%\nC"), "line 2")
end

T["render()"]["counts the title in the limits of a sequence diagram"] = function()
  local source = "---\ntitle: A title of 25 columns ...\n---\nsequenceDiagram\n A->>B: Hi"
  local function render(limits)
    local _, err = mermaid.render(source, { limits = { sequence = limits } })
    return err
  end
  eq(render({ columns = 25 }), nil)
  eq(render({ columns = 24 }), { kind = "too_large", message = "too large to draw (25 columns)" })
  eq(render({ rows = 8 }), nil)
  eq(render({ rows = 7 }), { kind = "too_large", message = "too large to draw (8 rows)" })
end

T["render()"]["reads the node before a no-break space and a comment as the same node"] = function()
  local plain = mermaid.render("graph TD\nA --> B\nB --> C")
  eq(mermaid.render("graph TD\n\194\160%% a\nA --> B\194\160%% b\nB --> C"), plain)
end

T["render()"]["keeps a closed brace with percent signs in it in a message"] = function()
  local lines = assert(mermaid.render("sequenceDiagram\nA->>B: send { %% x }")).lines
  eq(table.concat(lines, "\n"):find("send { %% x }", 1, true) ~= nil, true)
end

T["render()"]["takes many directives on one line in linear time"] = function()
  local directives = ("%%{init: {}}%% "):rep(20000)
  for _, case in ipairs({
    { "packet", '0-3: "a"' },
    { "cynefin", 'clear "a"' },
    { "pie", '"a": 1' },
    { "quadrantChart", "A: [0.5, 0.5]" },
    { "treemap", '"a": 1' },
  }) do
    local keyword, statement = case[1], case[2]
    local plain = mermaid.render(keyword .. "\n" .. statement)
    eq({ keyword, plain ~= nil }, { keyword, true })
    for name, source in pairs({
      ["after the keyword"] = keyword .. " " .. directives .. "\n" .. statement,
      ["before a statement"] = keyword .. "\n" .. directives .. statement,
      ["after a statement"] = keyword .. "\n" .. statement .. " " .. directives,
    }) do
      -- At most 0.8 s on a normal machine, and at least 15 s in quadratic time. A runner in CI can be far slower.
      local start = os.clock()
      local diagram = mermaid.render(source)
      eq({ keyword, name, os.clock() - start < 10 }, { keyword, name, true })
      eq({ keyword, name, diagram }, { keyword, name, plain })
    end
  end
end

T["Canvas:title()"] = MiniTest.new_set()

-- { width of the box, title, rows }
local TITLES = {
  { 5, "abc", { " abc", "┌───┐", "└───┘" } },
  { 5, "ab", { " ab", "┌───┐", "└───┘" } },
  { 5, "abcde", { "abcde", "┌───┐", "└───┘" } },
  { 5, "abcdef", { "abcdef", "┌───┐", "└───┘" } },
  { 5, "日本語日", { "日本語日", " ┌───┐", " └───┘" } },
}

for _, case in ipairs(TITLES) do
  T["Canvas:title()"]["centers " .. case[2]] = function()
    local canvas = Canvas.new(neovim)
    canvas:box(0, 0, case[1], 2)
    canvas:title(case[2])
    eq(canvas:lines(), case[3])
    eq({ canvas:width(), canvas:height() }, { math.max(case[1], neovim.width(case[2])), 3 })
  end
end

-- { name, width of the box, title, rows }
local TITLES_OF_LINES = {
  {
    "narrower than the drawing",
    9,
    { "abc", "", "ab" },
    { "   abc", "", "   ab", "┌───────┐", "└───────┘" },
  },
  { "wider than the drawing", 3, { "abcdefg", "abcde" }, { "abcdefg", " abcde", "  ┌─┐", "  └─┘" } },
  -- Each line is centered over the lines below it: over the whole width, the "ab" would be a cell further right.
  { "narrower and wider", 3, { "a", "abcdef", "ab" }, { "  a", "abcdef", " ab", " ┌─┐", " └─┘" } },
  { "of wide characters", 3, { "日本語", "日本" }, { "日本語", " 日本", " ┌─┐", " └─┘" } },
  -- It has no cell before it to belong to when it is written.
  {
    "with a combining character at the start",
    3,
    { "abcdefg", "\204\129abc" },
    { "abcdefg", "  abc", "  ┌─┐", "  └─┘" },
  },
  { "without lines", 3, {}, { "┌─┐", "└─┘" } },
}

for _, case in ipairs(TITLES_OF_LINES) do
  T["Canvas:title()"]["centers lines " .. case[1]] = function()
    -- Neovim measures a combining character at the start of a text as a cell.
    local measure = require("mermaid_text.measure")
    local canvas, by_line = Canvas.new(measure), Canvas.new(measure)
    canvas:box(0, 0, case[2], 2)
    canvas:title(case[3])
    eq(canvas:lines(), case[4])
    -- The same as one call for each line, from the last.
    by_line:box(0, 0, case[2], 2)
    for index = #case[3], 1, -1 do
      by_line:title(case[3][index])
    end
    eq(canvas:chunks(), by_line:chunks())
    eq({ canvas:width(), canvas:height() }, { by_line:width(), #case[4] })
  end
end

return T
