-- Quadrant charts: what the parser (lua/mermaid_text/quadrant.lua) reads, and how a chart is laid out
-- (lua/mermaid_text/quadrant_layout.lua) in a width. More drawings are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local quadrant = require("mermaid_text.quadrant")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- The chart of `source` in short: a text for each point, axis, quadrant and the title.
local function outline(source)
  local model, err = quadrant.parse(assert(read(source, neovim)).lines, neovim)
  assert(model, err and err.message)
  local found = {}
  for _, name in ipairs({ "x", "y" }) do
    local axis = model[name]
    if axis.low or axis.high then
      found[#found + 1] = ("%s: %s > %s"):format(name, axis.low or "", axis.high or "")
    end
  end
  for index = 1, 4 do
    if model.titles[index] then
      found[#found + 1] = ("%d: %s"):format(index, table.concat(model.titles[index], "/"))
    end
  end
  for _, point in ipairs(model.points) do
    found[#found + 1] = ("%s @ %g %g"):format(point.name, point.x, point.y)
  end
  return found, model.title
end

local function draw(source, width, limits)
  local diagram, err = mermaid.render(source, { measure = neovim, width = width, limits = limits })
  return diagram and diagram.lines, err
end

-- Where each `●` of a drawing is: its row and its screen column, from the top and then from the left.
local function marks(lines)
  local found = {}
  for y, line in ipairs(lines) do
    local x = 0
    for _, char in ipairs(neovim.chars(line)) do
      if char == "●" then
        found[#found + 1] = { x = x, y = y - 1 }
      end
      x = x + neovim.width(char)
    end
  end
  return found
end

T["reads"] = MiniTest.new_set()

-- { name, lines after the keyword, outline, title }
local READS = {
  { "points in their order", "B: [0.1, 0.25]\nA a :[1,0]\n", { "B @ 0.1 0.25", "A a @ 1 0" } },
  { "every way to write a number", "A: [1.0, .5]\nB: [0., 0.000]", { "A @ 1 0.5", "B @ 0 0" } },
  { "a point over several lines", "A\n:\n[0.1,\n 0.2\n]\nB: [0, 0]", { "A @ 0.1 0.2", "B @ 0 0" } },
  { "both labels of an axis", "x-axis a b --> c\ny-axis d ---> e", { "x: a b > c", "y: d > e" } },
  { "one label of an axis", "x-axis a - b\ny-axis c -->", { "x: a - b > ", "y: c ⟶ > " } },
  { "an axis again", "x-axis a --> b\nx-axis c", { "x: c > b" } },
  { "the titles of the quadrants", "quadrant-4 d\nquadrant-1 a\nquadrant-1 b", { "1: b", "4: d" } },
  { "keywords in any case", "X-Axis a\nQUADRANT-2 b\nTitle c", { "x: a > ", "2: b" }, "c" },
  { "statements after a semicolon", "quadrant-1 a; A#35;: [0, 1]; ;B: [1, 1];", { "1: a", "A# @ 0 1", "B @ 1 1" } },
  { "quoted texts", 'quadrant-1 "a: (b)\n c" d\n"e; f": [0, 0]', { "1: a: (b) c d", "e; f @ 0 0" } },
  { "markdown strings", 'quadrant-1 "`**a** b`"\n"`_c_`": [0, 0]\n*d*: [1, 1]', { "1: a b", "c @ 0 0", "*d* @ 1 1" } },
  { "line breaks and entity codes", 'quadrant-1 "a<br>b #amp; c"\n"d<br/>e": [0, 0]', { "1: a/b & c", "d e @ 0 0" } },
  { "comments", "%% x\nA: [0, 1] %% y\nquadrant-1 a %% z", { "1: a", "A @ 0 1" } },
  {
    "percent signs in quotes over several lines",
    'quadrant-1 "20 %% off\nnow %% x" %% y\nA: [0, 1]',
    { "1: 20 %% off now %% x", "A @ 0 1" },
  },
  { "comments after a title with a quote", 'title 5" of; "it %% x\nA: [0, 1] %% y', { "A @ 0 1" }, '5" of; "it' },
  {
    "texts for screen readers after a semicolon",
    'quadrant-1 a#35;; accTitle: "x\nA: [0, 1]; accDescr { b\n} B: [1, 1]',
    { "1: a#", "A @ 0 1", "B @ 1 1" },
  },
  { "comments right after a point and a quoted text", 'A: [0, 1]%% x\nquadrant-1 "Go"%% y', { "1: Go", "A @ 0 1" } },
  {
    "colors before a semicolon",
    'A: [0, 1] color: #ff3300; accTitle: x\nclassDef a color: #ff0000; title 5" a\nB: [1, 1] %% x',
    { "A @ 0 1", "B @ 1 1" },
    '5" a',
  },
  { "a quote in styling", 'click A "x\nclassDef a b: "\nA: [0, 1] %% y', { "A @ 0 1" } },
  { "a directive before a statement", "A: [0, 1]; %%{init: {}}%% accTitle: x\nB: [1, 1]", { "A @ 0 1", "B @ 1 1" } },
  { "no-break and wide spaces", "\194\160A\194\160:\227\128\128[0,\194\1601]\194\160", { "A @ 0 1" } },
  { "a name without a text", '" ": [0, 1]', { " @ 0 1" } },
  { "a title to the end of its line", 'title a; "b": c --> d\nquadrant-1 e', { "1: e" }, 'a; "b": c --> d' },
  { "a title without a text", "title a\ntitle\n", {} },
  { "texts for screen readers", "accTitle: a\naccDescr {\nB: [0, 0]\n}\nA: [0, 1]", { "A @ 0 1" } },
  {
    "the styles of points",
    "A: [0.9, 0.0] radius: 12\nB:::c: [0.8, 0.1] color: #ff3300, radius: 10\n"
      .. "C:::c-d: [0.7, 0.2] stroke-width: 5px ,color: #ff33f0;D: [0, 0]:::e\nE: [0, 1] ::icon(fa:x)\n"
      .. "classDef c color: #908342, radius : 10; F: [1, 1]",
    { "A @ 0.9 0", "B @ 0.8 0.1", "C @ 0.7 0.2", "D @ 0 0", "E @ 0 1", "F @ 1 1" },
  },
  {
    "styling that Mermaid has in other types",
    'A: [0, 1]\nclass A b\nstyle A fill:#f00,stroke:#333\nclick A "https://x.y" "z"\nclick A call b()\n'
      .. "linkStyle 0 stroke:red\nlink A: c @ https://x.y\nlinks A: {}\n:::b\n::icon(fa:x)",
    { "A @ 0 1" },
  },
  { "names that start as styling does", "style guide: [0, 1]\nlink: [1, 0]", { "style guide @ 0 1", "link @ 1 0" } },
}

for _, case in ipairs(READS) do
  T["reads"][case[1]] = function()
    local found, title = outline("quadrantChart\n" .. case[2])
    eq({ found, title }, { case[3], case[4] })
  end
end

T["reads"]["a statement on the line of the keyword"] = function()
  for _, header in ipairs({
    "quadrantChart",
    "\n quadrantChart;",
    "%%{init: {}}%% quadrantChart",
    "quadrantChart%% x\n",
  }) do
    eq(outline(header .. " x-axis a\nA: [0, 1]"), { "x: a > ", "A @ 0 1" })
  end
end

T["reads"]["texts that draw nothing on the line of the keyword"] = function()
  for _, header in ipairs({ "quadrantChart ", "\194\160quadrantChart ", "quadrantChart %%{init: {}}%% " }) do
    eq(outline(header .. "accTitle: x\nA: [0, 1]"), { "A @ 0 1" })
    eq({ outline(header .. 'title 5" x\nA: [0, 1] %% y') }, { { "A @ 0 1" }, '5" x' })
  end
end

T["reads"]["the same with comments and directives between the statements"] = function()
  local statements = {
    'title 5" a',
    'quadrant-1 "b %% c"',
    'quadrant-2 "d\ne %% f"',
    "x-axis g#35; --> h",
    "A: [0, 1]",
    'click A "x',
    "B: [1, 1] color: #ff3300",
    "classDef i color: #ff0000",
    "style guide: [0, 0]",
  }
  local between =
    { "\n%% x\n", ' %% x; "\n', "\n%%{init: {}}%% ", '\naccTitle: x "\n', '\naccDescr {\n" }\n', " %%{a\nb}%%\n" }
  for shift = 0, #between - 1 do
    local plain, mixed = { "quadrantChart" }, "quadrantChart\n"
    for index, statement in ipairs(statements) do
      plain[index + 1] = statement
      mixed = mixed .. statement .. between[(index + shift) % #between + 1]
    end
    eq({ outline(mixed) }, { outline(table.concat(plain, "\n")) })
  end
end

T["reads"]["a long source in linear time"] = function()
  local started = os.clock()
  outline("quadrantChart\n" .. ("A#35;b: [0, 1];"):rep(20000))
  outline("quadrantChart\nquadrant-1 a" .. ("-"):rep(200000) .. "a" .. ("#a;"):rep(20000))
  eq(os.clock() - started < 10, true)
end

T["errors"] = MiniTest.new_set()

-- { name, lines after the keyword, message }
local ERRORS = {
  { "a text that is no statement", "\nfoo", 'line 3: cannot parse "foo"' },
  { "a point with one coordinate", "A: [0.5]", 'line 2: cannot parse "A: [0.5]"' },
  { "a point with a word for a coordinate", "A: [0.5, b]", 'line 2: cannot parse "A: [0.5, b]"' },
  { "a point without a name", ": [0.5, 1]", 'line 2: cannot parse ": [0.5, 1]"' },
  { "a text after a point", "A: [0, 1] b", 'line 2: cannot parse "A: [0, 1] b"' },
  { "x over 1", "A: [1.5, 2]", "line 2: the coordinates of a point must be from 0 to 1, not 1.5" },
  { "y under 0", "\nA: [1, -0.1]", "line 3: the coordinates of a point must be from 0 to 1, not -0.1" },
  {
    "a styling word before a bad point",
    "link a: [0, 7]",
    "line 2: the coordinates of a point must be from 0 to 1, not 7",
  },
  { "a styling word before a point with a bracket", "click (a): [0, 1]", 'line 2: cannot parse "click (a): [0, 1]"' },
  { "a styling word before a point without a colon", "link a [0, 1]", 'line 2: cannot parse "link a [0, 1]"' },
  { "an axis without a label", "x-axis\nA: [0, 1]", 'line 2: cannot parse "x-axis"' },
  { "an axis with only its second label", "y-axis --> a", 'line 2: cannot parse "y-axis --> a"' },
  { "an axis with three labels", "x-axis a --> b --> c", 'line 2: cannot parse "x-axis a --> b --> c"' },
  { "a quadrant without a title", "quadrant-1\nquadrant-2 a", 'line 2: cannot parse "quadrant-1"' },
  { "a quadrant there is not", "quadrant-5 a", 'line 2: cannot parse "quadrant-5 a"' },
  { "brackets outside quotes", "quadrant-1 a (b)", 'line 2: cannot parse "quadrant-1 a (b)"' },
  { "a quote that nothing closes", '\nquadrant-1 "a\nA: [0, 1]', 'line 3: cannot parse "quadrant-1 "a"' },
  { "the keyword again", "quadrantChart", 'line 2: cannot parse "quadrantChart"' },
}

for _, case in ipairs(ERRORS) do
  T["errors"][case[1]] = function()
    local lines, err = draw("quadrantChart\n" .. case[2])
    eq({ lines, err }, { nil, { kind = "syntax", message = case[3] } })
  end
end

T["draws"] = MiniTest.new_set()

T["draws"]["points at the ends and in the middle inside the frame"] = function()
  eq(draw("quadrantChart\nA: [0, 0]\nB: [1, 1]\nC: [0.5, 0.5]\nD: [0, 1]\nE: [1, 0]", 22), {
    "┌─────────┬─────────┐",
    "│● D      │      B ●│",
    "│         │         │",
    "│         │         │",
    "│         │         │",
    "├─────────● C ──────┤",
    "│         │         │",
    "│         │         │",
    "│         │         │",
    "│● A      │      E ●│",
    "└─────────┴─────────┘",
  })
end

T["draws"]["points on the side of the middle lines they are on, in their order"] = function()
  local values = { 0, 0.1, 0.49, 0.499999, 0.5, 0.500001, 0.51, 0.9, 1 }
  for _, width in ipairs({ 15, 16, 40, 41, 80, 333 }) do
    local last_x, last_y
    for _, value in ipairs(values) do
      local lines = assert(draw(('quadrantChart\n" ": [%f, %f]'):format(value, value), width))
      local mark = marks(lines)[1]
      local columns, rows = neovim.width(lines[1]), #lines
      local side_x, side_y = mark.x - (columns - 1) / 2, (rows - 1) / 2 - mark.y
      local side = value < 0.5 and -1 or value > 0.5 and 1 or 0
      eq({ side_x > 0, side_x < 0, side_y > 0, side_y < 0 }, { side > 0, side < 0, side > 0, side < 0 })
      eq(mark.x > 0 and mark.x < columns - 1 and mark.y > 0 and mark.y < rows - 1, true)
      eq(mark.x >= (last_x or 0) and mark.y <= (last_y or rows), true)
      last_x, last_y = mark.x, mark.y
    end
  end
end

T["draws"]["a number for the points on one cell and for a name without room"] = function()
  eq(draw("quadrantChart\nA: [0.2, 0.2]\nB b: [0.2, 0.201]\nA long name here: [0.75, 0.8]\nC: [0.9, 0.2]", 22), {
    "┌─────────┬─────────┐",
    "│         │         │",
    "│         │    ●2   │",
    "│         │         │",
    "│         │         │",
    "├─────────┼─────────┤",
    "│         │         │",
    "│         │         │",
    "│   ●1    │     C ● │",
    "│         │         │",
    "└─────────┴─────────┘",
    "",
    "1  A [0.2, 0.2]",
    "   B b [0.2, 0.2]",
    "2  A long name here",
    "   [0.75, 0.8]",
  })
end

T["draws"]["numbers for points whose names would overlap"] = function()
  eq(draw("quadrantChart\nFirst: [0.05, 0.8]\nSecond: [0.25, 0.8]\nThird: [0.35, 0.8]", 30), {
    "┌─────────────┬─────────────┐",
    "│             │             │",
    "│             │             │",
    "│ ●1  2●  ● Third           │",
    "│             │             │",
    "│             │             │",
    "│             │             │",
    "├─────────────┼─────────────┤",
    "│             │             │",
    "│             │             │",
    "│             │             │",
    "│             │             │",
    "│             │             │",
    "│             │             │",
    "└─────────────┴─────────────┘",
    "",
    "1  First [0.05, 0.8]",
    "2  Second [0.25, 0.8]",
  })
end

T["draws"]["no number next to another one or to another point"] = function()
  local source = "quadrantChart"
  for _, x in ipairs({ 0, 0.095, 0.12 }) do
    source = source .. ('\n"%s": [%f, 0.2]'):format(("long "):rep(10), x)
  end
  local text = table.concat(assert(draw(source, 40)), "\n")
  eq({ text:find("%d%d *●") or text:find("●%d[●%d]"), text:find("●●", 1, true) ~= nil }, { nil, true })
end

T["draws"]["a title below the points on the first rows of its quadrant"] = function()
  eq(draw("quadrantChart\nquadrant-1 Go on\nquadrant-3 No\nA: [0.75, 1]", 22), {
    "┌─────────┬─────────┐",
    "│         │    ● A  │",
    "│         │  Go on  │",
    "│         │         │",
    "│         │         │",
    "├─────────┼─────────┤",
    "│   No    │         │",
    "│         │         │",
    "│         │         │",
    "│         │         │",
    "└─────────┴─────────┘",
  })
end

T["draws"]["a title not beside a point on the line in the middle"] = function()
  local lines = assert(draw("quadrantChart\nquadrant-1 abcdefg\nquadrant-2 hijklmn\nA: [0.5, 1]", 22))
  eq({ lines[2], lines[3] }, { "│         ● A       │", "│ hijklmn │ abcdefg │" })
end

T["draws"]["a title without room in a list"] = function()
  local lines = assert(draw('quadrantChart\nquadrant-1 "a b c d e f g h i j k l m n o"\nA: [0, 0]', 15))
  eq({ lines[8], lines[9], lines[10] }, { "", "Top right: a b", "c d e f g h i j" })
end

T["draws"]["the labels of the axes at their ends"] = function()
  eq(draw("quadrantChart\ntitle T\nx-axis Few --> Many more words\ny-axis Bad --> Very good", 27), {
    "             T",
    "Very ┌─────────┬─────────┐",
    "good │         │         │",
    "     │         │         │",
    "     │         │         │",
    "     │         │         │",
    "     ├─────────┼─────────┤",
    "     │         │         │",
    "     │         │         │",
    "     │         │         │",
    "     │         │         │",
    " Bad └─────────┴─────────┘",
    "     Few         Many more",
    "                     words",
  })
end

T["draws"]["a label that is cut without a space where it wrapped"] = function()
  local source = "quadrantChart\ny-axis " .. ("日本語」。テ"):rep(20) .. "\nA: [0.9, 0.9]"
  local cut = 0
  for width = 21, 80 do
    for _, line in ipairs(assert(draw(source, width))) do
      if line:find("…", 1, true) then
        cut = cut + 1
        eq({ width, line, line:find("^ *[^ ]+…") ~= nil }, { width, line, true })
      end
    end
  end
  eq(cut > 0, true)
end

T["draws"]["within any width, or says which one it needs"] = function()
  local source = "quadrantChart\ntitle A title of some words\nx-axis Low reach --> High reach\n"
    .. "y-axis Low engagement --> High engagement\nquadrant-1 We should expand\nquadrant-2 推進する必要がある\n"
    .. "Campaign A: [0.3, 0.6]\nキャンペーン: [0.31, 0.6]\nCampaign C: [0.9, 0.9]\nCampaign D: [0.92, 0.91]"
  local needed
  for width = 1, 120 do
    local diagram, err = mermaid.render(source, { measure = neovim, width = width })
    if diagram then
      eq(diagram.width <= width, true)
      eq(width >= needed, true)
    else
      assert(err, "no drawing and no error")
      needed = tonumber(err.message:match("^too large to draw %(needs a width of (%d+)%)$"))
      eq({ err.kind, needed > width }, { "too_large", true })
    end
  end
end

T["draws"]["many points in a small frame"] = function()
  local source = { "quadrantChart", "quadrant-1 Title" }
  for index = 0, 499 do
    source[#source + 1] = ("P%d: [%f, %f]"):format(index, (index * 37 % 500) / 499, index / 499)
  end
  local lines = assert(draw(table.concat(source, "\n"), 20))
  local text = table.concat(lines, "\n")
  for index = 0, 499 do
    eq(text:find("P" .. index .. " [", 1, true) ~= nil, true)
  end
end

return T
