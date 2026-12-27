-- Radar charts: what the parser (lua/mermaid_text/radar.lua) reads, and how a chart is laid out
-- (lua/mermaid_text/radar_layout.lua) in a width. More drawings are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local radar = require("mermaid_text.radar")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local LIMITS = { axes = 200, curves = 50 }

-- The chart of `source` in short: the axes, "label=value,value" for each curve, the scale and the title.
local function outline(source)
  local model, err = radar.parse(assert(read(source, neovim)).lines, neovim, LIMITS)
  assert(model, err and err.message)
  local curves = {}
  for index, curve in ipairs(model.curves) do
    local values = {}
    for at, value in ipairs(curve.values) do
      values[at] = ("%g"):format(value)
    end
    curves[index] = curve.label .. "=" .. table.concat(values, ",")
  end
  return { axes = table.concat(model.axes, "|"), curves = curves, min = model.min, max = model.max, title = model.title }
end

local function draw(source, width, limits)
  local diagram, err = mermaid.render(source, { measure = neovim, width = width, limits = limits })
  return diagram and diagram.lines, err
end

T["reads"] = MiniTest.new_set()

-- { name, lines after the keyword, axes, curves, the rest }
local READS = {
  { "names as labels", "axis a, b-1, _c2\ncurve x{1,2.5,0}", "a|b-1|_c2", { "x=1,2.5,0" } },
  { "labels in quotes", 'axis a["A \\"1\\""], b[ \'B\' ]\ncurve x ["X, {1}"] {1, 2}', 'A "1"|B', { "X, {1}=1,2" } },
  { "an empty label", 'axis a[""]\ncurve x[""]{1}', "", { "=1" } },
  { "a label over several lines", 'axis a["A<br>b\n %% c"], b["#35;"]\ncurve x{1, 2}', "A b %% c|#", { "x=1,2" } },
  { "a markdown label", 'axis a["`**A** _b_`"]\ncurve x{1}', "A b", { "x=1" } },
  {
    "axes and curves on several lines",
    "axis a\naxis b\ncurve x{1,2}, y{3,4}\ncurve z{5,6}",
    "a|b",
    {
      "x=1,2",
      "y=3,4",
      "z=5,6",
    },
  },
  {
    "statements on one line",
    "axis a, b curve x{1,2} max 5 min 1 title T",
    "a|b",
    { "x=1,2" },
    {
      max = 5,
      min = 1,
      title = "T",
    },
  },
  { "axes below the curves", "curve x{b: 2, a: 1}\naxis a, b", "a|b", { "x=1,2" } },
  { "values by axis, with and without colons", "axis a, b, c\ncurve x{ c: 3, a 1, b:2 }", "a|b|c", { "x=1,2,3" } },
  { "the first value of an axis", "axis a\ncurve x{a: 1, a: 2}", "a", { "x=1" } },
  { "no value of an unknown axis", "axis a\ncurve x{b: 2, a: 1}", "a", { "x=1" } },
  { "an axis that is there twice", "axis a, a\ncurve x{a: 1}", "a|a", { "x=1,1" } },
  { "curves over several lines", "axis a, b\ncurve x{\n  1, %% one\n\n  2\n}", "a|b", { "x=1,2" } },
  {
    "the last of an option",
    "axis a\nmax 5, min 1, max 6\ncurve x{1}\nmin 2.5",
    "a",
    { "x=1" },
    { max = 6, min = 2.5 },
  },
  {
    "options that draw nothing",
    "showLegend false\ngraticule polygon, ticks 3\nshowLegend true\ngraticule circle\naxis a\ncurve x{1}",
    "a",
    { "x=1" },
  },
  {
    "names like keywords",
    "axis maxi, axisB, min-1, radar, style\ncurve curves{1,2,3,4,5}",
    "maxi|axisB|min-1|radar|style",
    {
      "curves=1,2,3,4,5",
    },
  },
  {
    "comments and directives",
    "%% a\naxis a%% b\n%%{init: {\n}}%%\ncurve x{1}%% c }\n  %% d",
    "a",
    { "x=1" },
  },
  { "a title", 'title It\'s "a" {1} %% x\naxis a\ncurve x{1}', "a", { "x=1" }, { title = 'It\'s "a" {1}' } },
  { "a title around a directive", "title a %%{x\n}%% b\naxis a\ncurve x{1}", "a", { "x=1" }, { title = "a b" } },
  {
    "a directive right after a word of a title",
    "title a%%{x}%% b%%{y}%%c\naxis a\ncurve x{1}",
    "a",
    { "x=1" },
    { title = "a bc" },
  },
  { "the last title", "title a\naxis a\n\ttitle\tb<br>c\ncurve x{1}", "a", { "x=1" }, { title = "b c" } },
  { "a title without a text", "title a\ntitle\naxis a\ncurve x{1}", "a", { "x=1" } },
  {
    "no-break and wide spaces",
    "\227\128\128axis\194\160a,\194\160b\ncurve\194\160x\227\128\128{1,\194\1602\194\160}",
    "a|b",
    { "x=1,2" },
  },
  { "carriage returns", "axis a\r\ncurve x{\r\n1\r\n}\r", "a", { "x=1" } },
  {
    "texts for screen readers",
    "accTitle: a\naxis a\naccDescr {\ncurve y 1\n}\ncurve x{1}\naccDescr: curve y{1}",
    "a",
    { "x=1" },
  },
  {
    "styling",
    'classDef r fill:#f00;\naxis a:::r, b["B"]:::r ::icon(fa:x), c\nclass a r\nstyle a fill:#f00\ncurve x{1,2,3}:::r\n'
      .. 'curve y:::r{4,5,6} ::icon(fa:y)\nclick a "https://x.y"\nlinkStyle 0 stroke:red\nlink a: c @ https://x.y\n'
      .. "links a: {}\n::icon(fa:x)\n:::r\nmax 9:::r",
    "a|B|c",
    { "x=1,2,3", "y=4,5,6" },
    { max = 9 },
  },
}

for _, case in ipairs(READS) do
  T["reads"][case[1]] = function()
    local more = case[5] or {}
    local expected = { axes = case[3], curves = case[4], min = more.min or 0, max = more.max, title = more.title }
    eq(outline("radar\n" .. case[2]), expected)
  end
end

T["reads"]["a statement on the line of the keyword"] = function()
  for _, header in ipairs({
    "radar",
    "radar-beta",
    "radar:",
    "radar :",
    "radar-beta:",
    "radar-beta :",
    "\n  radar\t",
    "radar\194\160",
    "radar-beta\227\128\128",
    "radar\227\128\128\n",
    "%%{init: {}}%% radar",
    "radar %%{init: {}}%%",
    "radar%% a\n",
    "radar-beta%%{init: {}}%%",
  }) do
    eq({ header, outline(header .. " axis a\ncurve x{1}") }, { header, { axes = "a", curves = { "x=1" }, min = 0 } })
  end
end

T["refuses"] = MiniTest.new_set()

-- { name, lines after the keyword, message }
local REFUSES = {
  { "too few values", "axis a, b, c\ncurve x{1,2,3}, y{1,2}", "line 3: a curve needs a value for each axis: 3, not 2" },
  { "too many values", "axis a\ncurve x\n{1}", 'line 3: cannot parse "curve x"' },
  { "more values than axes", "curve x{1,2}\naxis a", "line 2: a curve needs a value for each axis: 1, not 2" },
  { "an axis without a value", "axis a, b\n\ncurve x{a: 1}", "line 4: the curve has no value for the axis b" },
  { "no axes", "curve x{1}", "the diagram has no axes" },
  { "no curves", "axis a", "the diagram has no curves" },
  { "nothing", "", "the diagram has no axes" },
  { "an unknown statement", "axis a\nfoo b", 'line 3: cannot parse "foo b"' },
  { "a second keyword", "axis a\nradar", 'line 3: cannot parse "radar"' },
  { "an axis without a name", "axis a,\nb", 'line 2: cannot parse "axis a,"' },
  { "a comma for a name", "axis , a", 'line 2: cannot parse ", a"' },
  { "a keyword as a name", "axis max", 'line 2: cannot parse "max"' },
  { "a name that starts like a value", "axis a, trueNorth", 'line 2: cannot parse "trueNorth"' },
  { "a name that starts with a digit", "axis 1a", 'line 2: cannot parse "1a"' },
  { "a name in another script", "axis é", 'line 2: cannot parse "é"' },
  { "a label without quotes", "axis a[A]", 'line 2: cannot parse "A]"' },
  { "a label that is not closed", 'axis a["A', 'line 2: cannot parse ""A"' },
  { "a bracket that is not closed", 'axis a["A"\ncurve x{1}', 'line 2: cannot parse "axis a["A""' },
  { "a curve without values", "axis a\ncurve x", 'line 3: cannot parse "curve x"' },
  { "a curve with empty braces", "axis a\ncurve x{}", 'line 3: cannot parse "}"' },
  { "braces that are not closed", "axis a\ncurve x{1\ncurve y{1}", 'line 4: cannot parse "curve y{1}"' },
  { "a comma after the last value", "axis a\ncurve x{1,}", 'line 3: cannot parse "}"' },
  { "a comma on the line below a value", "axis a, b\ncurve x{1\n,2}", 'line 4: cannot parse ",2}"' },
  { "both forms of values", "axis a, b\ncurve x{1, b: 2}", 'line 3: cannot parse "b: 2}"' },
  { "both forms of values, the other way", "axis a, b\ncurve x{a: 1, 2}", 'line 3: cannot parse "2}"' },
  { "a negative value", "axis a\ncurve x{-1}", 'line 3: cannot parse "-1}"' },
  { "leading zeros", "axis a\ncurve x{01}", 'line 3: cannot parse "01}"' },
  { "a number that ends in a point", "max 12.", 'line 2: cannot parse "12."' },
  { "a number that starts with a point", "max .5", 'line 2: cannot parse ".5"' },
  { "a number with two points", "max 1.2.3", 'line 2: cannot parse "1.2.3"' },
  { "an exponent", "axis a\ncurve x{1e3}", 'line 3: cannot parse "e3}"' },
  { "an option without a value", "max\n5", 'line 2: cannot parse "max"' },
  { "an unknown graticule", "graticule square", 'line 2: cannot parse "square"' },
  { "a legend that is neither shown nor hidden", "showLegend yes", 'line 2: cannot parse "yes"' },
  { "an axis in a list of options", "max 5, axis a", 'line 2: cannot parse "axis a"' },
  { "a title with a colon", "title: a", 'line 2: cannot parse "title: a"' },
  { "a `;`", "axis a;", 'line 2: cannot parse ";"' },
  { "a description that is not closed", "axis a\naccDescr {\nb", "line 3: `accDescr` is not closed" },
}

for _, case in ipairs(REFUSES) do
  T["refuses"][case[1]] = function()
    local lines, err = draw("radar\n" .. case[2])
    eq({ lines, err }, { nil, { kind = "syntax", message = case[3] } })
  end
end

T["refuses"]["a block between `---`, which Mermaid skips"] = function()
  local message = "line 3: blocks between `---` in a diagram are not supported yet"
  eq(select(2, draw("radar\naxis a\n---\nb: c\n---\ncurve x{1}")), { kind = "unsupported", message = message })
  eq(select(2, draw("radar\n---\nx")), { kind = "syntax", message = 'line 2: cannot parse "---"' })
end

T["refuses"]["a value too large for a number"] = function()
  local digits = ("9"):rep(400)
  local message = "line 3: too large to draw (a value of " .. ("9"):rep(20) .. "…)"
  eq(select(2, draw("radar\naxis a\ncurve x{" .. digits .. "}")), { kind = "too_large", message = message })
  eq(select(2, draw("radar\naxis a\nmax " .. digits)), { kind = "too_large", message = message })
end

T["draws"] = MiniTest.new_set()

T["draws"]["a group for each axis, with a bar for each curve in proportion to its value"] = function()
  eq(draw('radar\ntitle Grades\naxis m["Math"], s["Science"]\ncurve a["Alice"]{50, 100}\ncurve b["Bob"]{25, 0}', 34), {
    " Grades            █ Alice   ▓ Bob",
    " Math     ██████████            50",
    "          ▓▓▓▓▓                 25",
    " Science  ████████████████████ 100",
    "                                 0",
  })
end

T["draws"]["one curve without a legend"] = function()
  local expected = { " a  ██████████   1", " b  █████      0.5" }
  eq(draw("radar\naxis a, b\ncurve x{1, 0.5}\nshowLegend true", 18), expected)
end

T["draws"]["the legend whatever `showLegend` says, and no graticule or ticks"] = function()
  local source = "radar\naxis a\ncurve x{1}\ncurve y{2}\n"
  local lines = draw(source, 30)
  eq(assert(lines)[1], " █ x   ▓ y")
  eq(draw(source .. "showLegend false\ngraticule polygon\nticks 9", 30), lines)
end

T["draws"]["the same for both forms of values"] = function()
  local source = "radar\naxis a, b, c\ncurve x"
  eq(draw(source .. "{1, 2, 3}"), draw(source .. "{c: 3, a: 1, b: 2}"))
end

-- The cells of the bars of `values` on a scale, 20 of them for all of it.
local function bars(values, options)
  local axes = {}
  for index in ipairs(values) do
    axes[index] = "a" .. index
  end
  local curve = "curve x{" .. table.concat(values, ", ") .. "}"
  local value_width = 0
  for _, value in ipairs(values) do
    value_width = math.max(value_width, #tostring(value))
  end
  local source = table.concat({ "radar", "axis " .. table.concat(axes, ", "), curve, options }, "\n")
  local found = {}
  for index, line in ipairs(assert(draw(source, 1 + 2 + 2 + 20 + 1 + value_width))) do
    found[index] = neovim.width((line:sub(6):gsub("%s*[%d.]+$", "")))
  end
  return found
end

T["draws"]["the bars on the scale of `min` and `max`"] = function()
  eq(bars({ 5, 10 }, ""), { 10, 20 })
  eq(bars({ 5, 10 }, "max 20"), { 5, 10 })
  eq(bars({ 5, 10, 15 }, "max 15\nmin 5"), { 0, 10, 20 })
  eq(bars({ 5, 10 }, "min 5"), { 0, 20 })
end

T["draws"]["a value outside the scale at its end"] = function()
  eq(bars({ 1, 6, 50 }, "min 2\nmax 10"), { 0, 10, 20 })
end

T["draws"]["no bars on a scale without a range"] = function()
  eq(bars({ 0, 0 }, ""), { 0, 0 })
  eq(bars({ 5, 5 }, "min 5\nmax 5"), { 0, 0 })
  eq(bars({ 5, 7 }, "min 9"), { 0, 0 })
  eq(bars({ 5, 7 }, "min 6\nmax 4"), { 0, 0 })
end

T["draws"]["the largest numbers there are"] = function()
  local half, all = "5" .. ("0"):rep(307), "1" .. ("0"):rep(308)
  eq(draw(("radar\naxis a, b\ncurve x{%s, %s}"):format(half, all), 30), {
    " a  █████████▌          5e+307",
    " b  ███████████████████ 1e+308",
  })
end

T["draws"]["five curves, the fifth with the first fill again"] = function()
  local curves = {}
  for index, name in ipairs({ "one", "two", "three", "four", "five" }) do
    curves[index] = ("curve %s{%d}"):format(name, 6 - index)
  end
  eq(draw("radar\naxis a\n" .. table.concat(curves, "\n"), 48), {
    " █ one   ▓ two   ▒ three   ░ four   █ five",
    " a  ██████████████████████████████████████████ 5",
    "    ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▋         4",
    "    ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▎                 3",
    "    ░░░░░░░░░░░░░░░░▊                          2",
    "    ████████▍                                  1",
  })
end

T["draws"]["labels that wrap to a third of the width"] = function()
  eq(draw('radar\naxis a["Quality of the food"], b\ncurve x{1, 2}\ncurve y{2, 1}', 30), {
    " █ x   ▓ y",
    " Quality of  ███████▌        1",
    " the food    ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓ 2",
    " b           ███████████████ 2",
    "             ▓▓▓▓▓▓▓▌        1",
  })
end

T["draws"]["a label of more lines than there are curves"] = function()
  local source = 'radar\naxis a["Quality of the food"], b\ncurve x{1, 2}'
  eq(draw(source, 24), {
    " Quality  ██████       1",
    " of the",
    " food",
    " b        ████████████ 2",
  })
end

T["draws"]["the legend below a title that leaves no room for it"] = function()
  local source = "\naxis a\ncurve x{1}\ncurve y{2}"
  eq({ unpack(assert(draw("radar\ntitle A title" .. source, 20)), 1, 1) }, { " A title   █ x   ▓ y" })
  eq({ unpack(assert(draw("radar\ntitle A longer title" .. source, 20)), 1, 3) }, {
    " A longer title",
    " █ x   ▓ y",
    " a  ███████        1",
  })
end

T["draws"]["the title of the diagram rather than that of the front matter"] = function()
  local source = "---\ntitle: b\n---\nradar\naxis a\ncurve x{1}"
  eq(assert(draw(source))[1], " b")
  eq(assert(draw(source .. "\ntitle"))[1], " b")
  eq(assert(draw(source .. "\ntitle c"))[1], " c")
end

T["draws"]["the bars as nodes and the rest as text"] = function()
  local diagram = assert(mermaid.render("radar\naxis a\ncurve x{2}", { width = 12 }))
  eq(
    diagram.chunks,
    { { { " " }, { "a", "text" }, { "  " }, { "██████", "node" }, { " " }, { "2", "text" } } }
  )
end

T["width"] = MiniTest.new_set()

T["width"]["is filled and never exceeded"] = function()
  local source = "radar\ntitle "
    .. ("word "):rep(12)
    .. '\naxis a["A long label of an axis"], b["名前の長いスライス"], c["Averyveryverylongword"]'
    .. '\ncurve x["A long name of a curve that is wide"]{1, 22.25, 3}\ncurve y["長い名前"]{b: 9, a: 1, c: 4}, z{1, 2, 3}'
  for width = 19, 140 do
    local diagram = assert(mermaid.render(source, { measure = neovim, width = width }))
    eq({ width, diagram.width }, { width, width })
  end
end

T["width"]["that leaves no room for the bars is too small"] = function()
  local source = 'radar\naxis a["A long label"], b\ncurve x{99.5, 1}'
  local err = { kind = "too_large", message = "too large to draw (needs a width of 17)" }
  eq({ draw(source, 16) }, { nil, err })
  eq({ draw(source, 1) }, { nil, err })
  eq(assert(draw(source, 17))[1], " A      ████ 99.5")
end

return T
