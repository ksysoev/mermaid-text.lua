-- XY charts: what the parser (lua/mermaid_text/xychart.lua) reads, and how a chart is laid out
-- (lua/mermaid_text/xychart_layout.lua) in a width. More drawings are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read
local xychart = require("mermaid_text.xychart")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local function axis(found)
  local parts = { found.title }
  parts[#parts + 1] = found.categories and "[" .. table.concat(found.categories, "|") .. "]"
  parts[#parts + 1] = found.from and ("%g>%g"):format(found.from, found.to)
  return table.concat(parts, " ")
end

-- The chart of `source` in short, but for what is not there: a line for each of its parts.
local function outline(source)
  local model, err = xychart.parse(assert(read(source, neovim)).lines, neovim)
  assert(model, err and err.message)
  local found = { model.horizontal and "horizontal" or nil }
  found[#found + 1] = model.title and "title " .. model.title
  for _, name in ipairs({ "x", "y" }) do
    local text = axis(model[name])
    found[#found + 1] = text ~= "" and name .. " " .. text or nil
  end
  for _, series in ipairs(model.series) do
    found[#found + 1] = ("%s %s(%s)"):format(series.kind, series.name, table.concat(series.values, " "))
  end
  return found
end

local function draw(source, width, limits)
  local diagram, err = mermaid.render(source, { measure = neovim, width = width, limits = { xychart = limits } })
  return diagram and diagram.lines, err
end

T["reads"] = MiniTest.new_set()

-- { name, lines after the keyword, the chart }
local READS = {
  { "numbers", "bar [2.5, +45, .5, -3.5, -.25, 007]", { "bar (2.5 45 0.5 -3.5 -0.25 7)" } },
  { "names in and without quotes", 'bar "a b" [1]\nline p95 x [2]', { "bar a b(1)", "line p95 x(2)" } },
  { "a title", 'title "Sales: 100%"\nline [1]', { "title Sales: 100%", "line (1)" } },
  {
    "words as a title, with one space between them",
    "title Sales   2024 &-\nline [1]",
    { "title Sales 2024 &-", "line (1)" },
  },
  { "the last title", "title a\ntitle b\nline [1]", { "title b", "line (1)" } },
  {
    "categories",
    'x-axis [a, "b c", 90d, "d, \ne" ]\nline [1]',
    { "x  [a|b c|90d|d, e]", "line (1)" },
  },
  { "a title and categories", 'x-axis "a b" [c]\nline [1]', { "x a b [c]", "line (1)" } },
  {
    "ranges",
    "x-axis Year 1990 --> 2020\ny-axis -1.5-->+3\nline [1]",
    { "x Year 1990>2020", "y  -1.5>3", "line (1)" },
  },
  { "a range after a word with a sign", "y-axis a - b -2 --> 3\nline [1]", { "y a - b -2>3", "line (1)" } },
  { "titles of axes alone", 'x-axis a\ny-axis "b"\nline [1]', { "x a", "y b", "line (1)" } },
  {
    "what an axis says in parts",
    "y-axis 0 --> 5\ny-axis Boxes\nx-axis 1 --> 2\nx-axis a [b]\nline [1]",
    { "x a [b]", "y Boxes 0>5", "line (1)" },
  },
  {
    "statements on one line",
    "title a; x-axis b y-axis c 1 --> 2 bar [1] line [2]",
    { "title a", "x b", "y c 1>2", "bar (1)", "line (2)" },
  },
  { "keywords in any case", "TITLE a\nX-Axis b\nBar [1]", { "title a", "x b", "bar (1)" } },
  {
    "words that start like keywords",
    "title Barbar linear titles\nbar [1]",
    { "title Barbar linear titles", "bar (1)" },
  },
  { "lists over several lines", "x-axis [\n a,\n b\n]\nbar [1, %% one\n 2\n]", { "x  [a|b]", "bar (1 2)" } },
  {
    "comments, directives and texts for screen readers",
    "%% a\naccTitle: b [\n"
      .. "bar [1] %% line [2]\n%%{init: {\n}}%% line [3]\naccDescr {\n bar\n}\naccDescr: line [4]\nline [5]%% c",
    { "bar (1)", "line (3)", "line (5)" },
  },
  {
    "directives that are not closed as comments",
    "%%{ a\nbar b [1]\n%%{init: {}}%%\nline [2]\n%%{",
    { "bar b(1)", "line (2)" },
  },
  { "no-break spaces after `accTitle`", "accTitle\194\160: a\naccDescr\194\160{ b\n}\nbar [1]", { "bar (1)" } },
  { "`%%` in quotes", 'title "a %% b"\nbar [1]', { "title a %% b", "bar (1)" } },
  { "labels of bars, which are ignored", 'bar [1 "a", 2]\nline [3 "", 4]', { "bar (1 2)", "line (3 4)" } },
  {
    "entity codes, breaks and markdown in quotes",
    'title "#quot;a#quot;<br>b"\nx-axis ["`**c**`", "**d**"]\nbar [1]',
    { 'title "a" b', "x  [c|**d**]", "bar (1)" },
  },
  {
    "styling, which is ignored",
    'style\nclassDef x fill:#f00,stroke:#000;\nclass a,b x\nstyle a fill:#f00\nlinkStyle 0 color:red\nclick a "https://x"\n'
      .. "link a\nlinks a\nx-axis [a] :::x\nbar [1]:::x ::icon(fa:fa-x)\ntitle b :::x",
    { "title b", "x  [a]", "bar (1)" },
  },
  {
    "Windows line breaks and no-break spaces",
    "\194\160title\194\160a\r\nbar\194\160[1,\194\1602]\r",
    { "title a", "bar (1 2)" },
  },
}

for _, case in ipairs(READS) do
  T["reads"][case[1]] = function()
    eq(outline("xychart\n" .. case[2]), case[3])
  end
end

T["reads"]["the keyword and the orientation"] = function()
  -- { the source, whether it is horizontal }
  for _, case in ipairs({
    { "xychart\nbar [1]", false },
    { "xychart-beta\nbar [1]", false },
    { "xychart horizontal\nbar [1]", true },
    { "xychart-beta HORIZONTAL %% x\nbar [1]", true },
    { "xychart vertical\nbar [1]", false },
    { "xychart;bar [1]", false },
    { "xychart%% a\nbar [1]", false },
    { "xychart-beta%% a\nbar [1]", false },
    { "xychart horizontal bar [1]", true },
    { "%%{init: {}}%% xychart horizontal\nbar [1]", true },
    { "---\ntitle: a\n---\n\nxychart %%{init: {}}%% horizontal\nbar [1]", true },
    { "xychart horizontal\nxychart\n\nxychart vertical\nbar [1]", false },
  }) do
    eq({ case[1], outline(case[1]) }, { case[1], case[2] and { "horizontal", "bar (1)" } or { "bar (1)" } })
  end
end

T["refuses"] = MiniTest.new_set()

-- { lines after the keyword, line, what is quoted }
for _, case in ipairs({
  { "\nfoo\nbar [1]", 3, "foo" },
  { "bar [1, a]", 2, "a]" },
  { "bar [1 2]", 2, "2]" },
  { "bar [1,]", 2, "]" },
  { "bar []", 2, "]" },
  { "bar 1", 2, "bar 1" },
  { "bar [1e5]", 2, "e5]" },
  { "bar [1\nline [2]", 3, "line [2]" },
  { "\nbar [1, 2", 3, "bar [1, 2" },
  { "y-axis [a]\nbar [1]", 2, "[a]" },
  { "x-axis\nbar [1]", 2, "x-axis" },
  { "x-axis Q1 [a]\nbar [1]", 2, "[a]" },
  { "x-axis 1 -- 2\nbar [1]", 2, "-- 2" },
  { "x-axis [bar]\nbar [1]", 2, "bar]" },
  { 'title "a\nbar [1]', 2, '"a' },
  { "title a: b\nbar [1]", 2, ": b" },
  { "title é\nbar [1]", 2, "é" },
  { "title a #quot; b\nbar [1]", 2, "#quot; b" },
  { "title\nbar [1]", 2, "title" },
  { "bar [1]\nxychart", 3, "xychart" },
  { "styles a\nbar [1]", 2, "styles a" },
}) do
  T["refuses"][case[1]] = function()
    local message = ('line %d: cannot parse "%s"'):format(case[2], case[3])
    eq({ draw("xychart\n" .. case[1]) }, { nil, { kind = "syntax", message = message } })
  end
end

T["refuses"]["a chart without bars or lines"] = function()
  local err = { kind = "syntax", message = "the diagram has no bars or lines" }
  eq({ draw("xychart") }, { nil, err })
  eq({ draw("xychart horizontal\ntitle a\nx-axis [b]") }, { nil, err })
end

T["refuses"]["a description that is not closed"] = function()
  local _, err = draw("xychart\nbar [1]\naccDescr { a\n b")
  eq(err, { kind = "syntax", message = "line 3: `accDescr` is not closed" })
end

T["refuses"]["labels of points"] = function()
  local _, err = draw('xychart\nbar [1 "a"]\nline [1,\n2 "b"]')
  eq(err, { kind = "unsupported", message = "line 4: labels of points are not supported yet" })
end

T["refuses"]["bars beside a series of another length only without categories"] = function()
  local message = "line 3: bars beside a series of another length, without categories, are not supported yet"
  local err = { kind = "unsupported", message = message }
  eq({ draw("xychart\nbar [1, 2]\nline [1]") }, { nil, err })
  eq({ draw("xychart\nline [1, 2]\nbar [1]\nx-axis 1 --> 3") }, { nil, err })
  eq(draw("xychart\nbar [1, 2]\nline [1]\nx-axis [a, b]") ~= nil, true)
  eq(draw("xychart\nline [1, 2, 3]\nline [1]") ~= nil, true)
end

T["refuses"]["a value too large for a number"] = function()
  local digits = ("9"):rep(400)
  local err = { kind = "too_large", message = "line 2: too large to draw (a value of " .. ("9"):rep(20) .. "…)" }
  eq({ draw("xychart\nbar [" .. digits .. "]") }, { nil, err })
  eq({ draw("xychart\nbar [-1.7" .. ("0"):rep(400) .. "]") ~= nil }, { true })
  eq(select(2, draw("xychart\nline [2" .. ("0"):rep(300) .. "]")).kind, "too_large")
  eq({ draw("xychart\ny-axis 0 --> " .. digits .. "\nbar [1]") }, { nil, err })
end

T["draws"] = MiniTest.new_set()

local MONTHS = "x-axis [jan, feb, mar, apr, may, jun, jul, aug, sep, oct, nov, dec]"
local SALES = { 5000, 6000, 7500, 8200, 9500, 10500, 11000, 10200, 9200, 8500, 7000, 6000 }

local EIGHTHS =
  { ["▁"] = 1, ["▂"] = 2, ["▃"] = 3, ["▄"] = 4, ["▅"] = 5, ["▆"] = 6, ["▇"] = 7, ["█"] = 8 }

-- The columns of the plot of a vertical chart, from its bottom to its top, without the axes.
local function columns(lines, height)
  local chars = {}
  for index, line in ipairs(lines) do
    chars[index] = neovim.chars(line)
  end
  local bottom
  for index, line in ipairs(lines) do
    bottom = line:find("[└┴]─") and index or bottom
  end
  local axis_x
  for x, char in ipairs(chars[bottom]) do
    axis_x = axis_x or ((char == "└" or char == "┴") and x or nil)
  end
  local found = {}
  for x = axis_x + 1, #chars[bottom] do
    local column = {}
    for row = 1, height do
      column[row] = chars[bottom - row][x] or " "
    end
    found[#found + 1] = column
  end
  return found
end

T["draws"]["bars whose heights are exact to an eighth of a row, with the points on their ends"] = function()
  local values = "[" .. table.concat(SALES, ", ") .. "]"
  local source = ("xychart\n%s\ny-axis 4000 --> 11000\nbar %s"):format(MONTHS, values)
  local bars = columns(assert(draw(source, 80)), 16)
  local both = columns(assert(draw(source .. "\nline " .. values, 80)), 16)
  local size = math.floor(#bars / 12)
  for index, value in ipairs(SALES) do
    local exact = (value - 4000) / 7000 * 16 * 8
    local bar, line = bars[(index - 1) * size + 2], both[(index - 1) * size + 2]
    local eighths, top = 0, 0
    for row, char in ipairs(bar) do
      eighths = eighths + (EIGHTHS[char] or 0)
      top = EIGHTHS[char] and row or top
    end
    eq({ value, math.abs(eighths - exact) <= 0.5 }, { value, true })
    -- The bar is as high under a line, and the point is in the row where it ends.
    eq(line, bar)
    eq(both[(index - 1) * size + 4][top], "●")
  end
end

T["draws"]["bars side by side with their fills and a legend"] = function()
  eq(draw("xychart\nx-axis [a, b]\nbar [1, 2]\nbar north [2, 1]", 22, { height = 4 }), {
    " 2 ┐     ▓▓▓   ███",
    "   │     ▓▓▓   ███",
    " 1 ┤  ███▓▓▓   ███▓▓▓",
    "   │  ███▓▓▓   ███▓▓▓",
    " 0 ┴────┬────────┬────",
    "        a        b",
    " █ bar 1   ▓ north",
  })
end

T["draws"]["a legend of the series with a name, and of all of several of a kind"] = function()
  local function legend(series)
    local lines = assert(draw("xychart\nx-axis [a]\n" .. series, 60))
    return lines[#lines]
  end
  eq(legend("bar [1]\nline [1]"):find("a", 1, true) ~= nil, true)
  eq(legend("bar x [1]\nline [1]"), " █ x")
  eq(legend("bar [1]\nline x [1]\nline [2]"), " ● x   ◆ line 2")
  eq(legend(("line [1]\n"):rep(5)), " ● line 1   ◆ line 2   ■ line 3   ▲ line 4   ● line 5")
end

T["draws"]["a line through its points, over the bars but for their ends"] = function()
  eq(draw("xychart\nx-axis [a, b, c]\ny-axis 0 --> 4\nbar [4, 1.5, 3]\nline [1, 3, 2]", 28, { height = 4 }), {
    " 4 ┐ ██████",
    "   │ ██████ ╭──●────╮██████",
    " 2 ┤ ██████ │▄▄▄▄▄▄ ╰──●███",
    "   │ ██●────╯██████  ██████",
    " 0 ┴───┬───────┬───────┬────",
    "       a       b       c",
  })
end

T["draws"]["a horizontal chart, its categories on the left"] = function()
  eq(draw("xychart horizontal\nx-axis Fruit [figs, pears]\ny-axis Boxes 0 --> 10\nbar [10, 2.55]\nline [2, 9]", 28), {
    " Fruit",
    "       │",
    "  figs ┤███●████████████████",
    "       │   ╰─────────────╮",
    " pears ┤█████▏           ●",
    "       ├───┬───┬───┬───┬───┐",
    "       0   2   4   6   8  10",
    "               Boxes",
  })
end

T["draws"]["the range of the source, with the values outside it at its edge"] = function()
  eq(draw("xychart\nx-axis [a, b, c]\ny-axis 10 --> 20\nbar [5, 15, 30]\nline [5, 15, 30]", 24, { height = 4 }), {
    " 20 ┐            ╭██●██",
    "    │            │█████",
    " 15 ┤      ╭██●██╯█████",
    "    │   ●──╯█████ █████",
    " 10 ┴───┬─────┬─────┬──",
    "        a     b     c",
  })
end

T["draws"]["a range from a larger number to a smaller one turned around"] = function()
  eq(draw("xychart\nx-axis [a, b]\ny-axis 4 --> 0\nbar [1, 3]", 18, { height = 4 }), {
    " 0 ┐",
    "   │ ██████",
    " 2 ┤ ██████",
    "   │ ██████ ██████",
    " 4 ┴───┬──────┬───",
    "       a      b",
  })
end

T["draws"]["bars on both sides of 0"] = function()
  local source = "\nx-axis [a, b, c, d]\nbar [2, -1, -0.5, -0.01]"
  eq(draw("xychart" .. source, 24, { height = 6 }), {
    "  2 ┐ ███",
    "    │ ███",
    "  1 ┤ ███",
    "    │ ███",
    "  0 ┤     ███ ███ ▔▔▔",
    "    │     ███",
    " -1 ┴──┬───┬───┬───┬─",
    "       a   b   c   d",
  })
  eq(draw("xychart horizontal" .. source, 18), {
    "   │",
    " a ┤     █████████",
    "   │",
    " b ┤▐████",
    "   │",
    " c ┤  ▕██",
    "   │",
    " d ┤    ▕",
    "   └┬───┬────┬───┐",
    "    -1  0    1   2",
  })
end

T["draws"]["the numbers of the values without categories, or their range"] = function()
  eq(select(-1, unpack(assert(draw("xychart\nbar [1, 2, 3]", 24)))), "         1     2     3")
  eq(select(-1, unpack(assert(draw("xychart\nx-axis 0 --> 1\nbar [1, 2, 3]", 24)))), "         0    0.5    1")
  local years = "xychart\nx-axis 1990 --> 2020\nline [" .. ("1, "):rep(30) .. "2]"
  local lines = assert(draw(years, 80))
  eq(lines[#lines]:match("^%s+1990%s+199%d%s.*%s2020$") ~= nil, true)
end

T["draws"]["the numbers of a range with their decimals, and never cut"] = function()
  local lines = assert(draw("xychart\nx-axis 1.25 --> 3.25\nbar [1, 2, 3]", 40))
  eq(lines[#lines]:match("^%s+1%.25%s+2%.25%s+3%.25$") ~= nil, true)
  local source = "xychart horizontal\nx-axis 1000000 --> 2000000\nbar [1, 2, 3]"
  eq({ draw(source, 17) }, { nil, { kind = "too_large", message = "too large to draw (needs a width of 18)" } })
  eq(assert(draw(source, 18))[2], " 1000000 ┤██▋")
end

T["draws"]["the ends of a range as they are written"] = function()
  -- { x axis, values, the numbers }
  for _, case in ipairs({
    { "0.125 --> 2.125", "1, 2, 3", "0.125 1.125 2.125" },
    { "0.001 --> 2.001", "1, 2, 3", "0.001 1.001 2.001" },
    { "0 --> 0.25", "1, 2, 3", "0 0.125 0.25" },
    { "0 --> 1", "1, 2, 3, 4", "0 0.33 0.67 1" },
    { "-0.3 --> 0.3", "1, 2, 3", "-0.3 0 0.3" },
    { "3 --> 1", "1, 2, 3", "3 2 1" },
    { "0.001 --> 0.005", "1", "0.001" },
    { "1000 --> 2000", "1", "1000" },
    { "1000000000000001 --> 1000000000000003", "1", "1000000000000001" },
    { "1000000000000001 --> 1000000000000003", "1, 2, 3", "1000000000000001 1000000000000002 1000000000000003" },
  }) do
    local lines = assert(draw(("xychart\nx-axis %s\nbar [%s]"):format(case[1], case[2]), 80))
    eq({ case[1], (vim.trim(lines[#lines]):gsub("%s+", " ")) }, { case[1], case[3] })
  end
end

T["draws"]["the numbers of the first series without a range"] = function()
  local lines = assert(draw("xychart\nline first [1, 2, 3]\nline second [5, 4, 3, 2, 1]", 60))
  eq((vim.trim(lines[#lines - 1]):gsub("%s+", " ")), "1 1.5 2 2.5 3")
end

T["draws"]["a horizontal chart only with room for two numbers of its scale"] = function()
  local source = "xychart horizontal\ny-axis 1000000 --> 2000000\nbar [1, 1200000]"
  local _, err = draw(source, 14)
  local least = tonumber((err and err.message or ""):match("needs a width of (%d+)")) or 0
  local lines = assert(draw(source, least))
  eq(lines[#lines]:match("%d+%s+%d+") ~= nil, true)
end

T["draws"]["the points of values below 0 where their bars end"] = function()
  eq(
    draw(
      "xychart\nx-axis [a, b, c, d]\ny-axis -2 --> 2\nbar [1, -1, -2, 0.01]\nline [1, -1, -2, 0.01]",
      28,
      { height = 4 }
    ),
    {
      "  2 ┐",
      "    │ █●██╮         ╭▁●▁▁",
      "  0 ┤     ╰█●██╮████│",
      "    │          ╰█●██╯",
      " -2 ┴──┬────┬────┬────┬──",
      "       a    b    c    d",
    }
  )
end

T["draws"]["lines that turn between two categories in cells of their own"] = function()
  eq(draw("xychart horizontal\nx-axis [a, b]\ny-axis 0 --> 3\nline [1, 2]\nline [3, 0]", 20), {
    "   │",
    " a ┤     ●         ◆",
    "   │     ╰────╮    │",
    "   │╭──────────────╯",
    " b ┤◆         ●",
    "   │",
    "   ├─────┬────┬────┐",
    "   0     1    2    3",
    " ● line 1   ◆ line 2",
  })
end

T["draws"]["a line of fewer values over the whole range"] = function()
  local lines = assert(draw("xychart\ny-axis 0 --> 2\nline [2, 2, 2, 2, 2]\nline [1, 1]", 30, { height = 2 }))
  eq({ lines[1], lines[2] }, {
    " 2 ┐  ●────●────●────●────●",
    "   │  ◆───────────────────◆",
  })
end

T["draws"]["no number that is none in a range as large as there is"] = function()
  local value = "9" .. ("0"):rep(299)
  for height = 2, 9 do
    for _, body in ipairs({ "line [-%s, %s]", "x-axis -%s --> %s\nline [1, 2]" }) do
      for _, orientation in ipairs({ "", " horizontal" }) do
        local source = "xychart" .. orientation .. "\n" .. body:format(value, value)
        local text = table.concat(assert(draw(source, 80, { height = height })))
        eq({ height, body, text:find("nan") or text:find("inf") }, { height, body, nil })
      end
    end
  end
end

T["draws"]["values of any size"] = function()
  for _, values in ipairs({
    "0",
    "0, 0",
    "5",
    "-5, -5",
    "0.00000001, 0.00000002",
    "1" .. ("0"):rep(300) .. ", -1" .. ("0"):rep(300),
    "1" .. ("0"):rep(300),
    "3, 3.0000000000000004",
    "12, 12.000000000000002",
    "7, 7.000000000001, 7.00000000001",
    "0." .. ("0"):rep(310) .. "1, 1",
    "0." .. ("0"):rep(310) .. "1",
    "100000000000000000, 100000000000000016",
    "9223372036854775807, -9223372036854775808",
  }) do
    for _, kind in ipairs({ "bar", "line" }) do
      for _, orientation in ipairs({ "", " horizontal" }) do
        local lines, err = draw(("xychart%s\n%s [%s]"):format(orientation, kind, values), 60)
        eq({ values, kind, err }, { values, kind, nil })
        eq(#lines > 0, true)
      end
    end
  end
end

T["draws"]["one value alone in the middle of a line chart"] = function()
  local lines = assert(draw("xychart\nline [5]", 20, { height = 4 }))
  eq(lines[3]:find("●", 1, true) ~= nil, true)
end

T["draws"]["a range whose ends differ by rounding only as one of one value"] = function()
  for _, range in ipairs({ "7 --> 7.000000000000001", "100000000000000000 --> 100000000000000016" }) do
    for height = 2, 20 do
      local lines = assert(draw("xychart\ny-axis " .. range .. "\nline [1, 2]", 60, { height = height }))
      eq({ height, table.concat(lines):find("nan") }, { height, nil })
    end
  end
end

T["draws"]["the titles, that of the diagram before the one of the front matter"] = function()
  local lines = assert(draw("---\ntitle: a\n---\nxychart\ntitle b\ny-axis c\nbar [1]", 20))
  eq({ lines[1], lines[2] }, { " b", " c" })
  eq(assert(draw("---\ntitle: a\n---\nxychart\nbar [1]", 20))[1], " a")
end

T["draws"]["the bars and points as nodes, the axes and lines as edges, and the rest as text"] = function()
  local diagram = assert(mermaid.render("xychart\nx-axis [a, b]\nbar [1]\nline [1, 0]", {
    width = 14,
    limits = { xychart = { height = 2 } },
  }))
  eq(diagram.chunks, {
    { { " " }, { "1", "text" }, { " " }, { "┐", "edge" }, { " " }, { "█●██", "node" }, { "╮", "edge" } },
    {
      { "   " },
      { "│", "edge" },
      { " " },
      { "████", "node" },
      { "╰─", "edge" },
      { "●", "node" },
    },
    { { " " }, { "0", "text" }, { " " }, { "┴──┬────┬──", "edge" } },
    { { "      " }, { "a", "text" }, { "    " }, { "b", "text" } },
  })
end

T["draws"]["nothing with glyphs that are not one cell wide"] = function()
  local err = { kind = "glyph_width", message = "needs single-width box characters" }
  for glyph, source in pairs({
    ["█"] = "bar [1]",
    ["▄"] = "y-axis 0 --> 4\nbar [2.125]",
    ["◆"] = "line [1]\nline [1]",
  }) do
    local measure = {
      chars = neovim.chars,
      width = function(text)
        return neovim.width(text) + select(2, text:gsub(glyph, ""))
      end,
    }
    local opts = { measure = measure, limits = { xychart = { height = 16 } } }
    eq({ glyph, mermaid.render("xychart\n" .. source, opts) }, { glyph, nil, err })
  end
end

T["width"] = MiniTest.new_set()

T["width"]["is never exceeded, and the message has the least one that is enough"] = function()
  local body = "\ntitle "
    .. ("word "):rep(30)
    .. '\nx-axis "A long title of the axis" [apples, "very long pears", c, d, e, f]\ny-axis Boxes -10 --> 2500\n'
    .. "bar north [100, 2000, 3]\nbar south [5, -10]\nline planned [9, 8, 7, 6, 5, 4]"
  for _, header in ipairs({ "xychart", "xychart horizontal" }) do
    local _, err = draw(header .. body, 1)
    local message = err and err.message or ""
    local least = tonumber(message:match("^too large to draw %(needs a width of (%d+)%)$")) or 0
    eq(least > 3, true)
    for width = least - 3, 120 do
      local diagram, width_err = mermaid.render(header .. body, { measure = neovim, width = width })
      if width < least then
        eq({ width, diagram, width_err }, { width, nil, err })
      else
        eq({ width, assert(diagram).width <= width }, { width, true })
      end
    end
  end
end

T["width"]["of 40 is enough for ten categories, and too small for twelve"] = function()
  local function chart(count)
    return "xychart\nx-axis [" .. ("a, "):rep(count - 1) .. "a]\ny-axis 4000 --> 11000\nbar [5000]"
  end
  eq(assert(mermaid.render(chart(10), { width = 40 })).width <= 40, true)
  eq({ draw(chart(12), 40) }, { nil, { kind = "too_large", message = "too large to draw (needs a width of 44)" } })
end

T["width"]["cuts the labels of categories to their columns"] = function()
  local lines = assert(draw('xychart\nx-axis [january, "名前の名", c]\nbar [1, 2, 3]', 26))
  eq(lines[#lines], "       janu… 名前…   c")
end

T["limits"] = MiniTest.new_set()

T["limits"]["are not needed for a source with many directives that are not closed"] = function()
  local started = os.clock()
  eq(draw("xychart\nbar [1]\n" .. ("%%{a\n"):rep(30000), 20) ~= nil, true)
  eq(os.clock() - started < 2, true)
end

T["limits"]["are checked before a large chart is drawn"] = function()
  -- { lines after the keyword, options, the message }
  for _, case in ipairs({
    { ("bar [1]\n"):rep(51), nil, nil, "51 series" },
    { "line [" .. ("1, "):rep(2000) .. "1]", nil, nil, "2001 values" },
    { "bar [1]", 1000000, nil, "1000000 columns" },
    { "bar [1]", 80, { height = 100000 }, "100002 rows" },
  }) do
    local err = { kind = "too_large", message = ("too large to draw (%s)"):format(case[4]) }
    eq({ draw("xychart\n" .. case[1], case[2], case[3]) }, { nil, err })
  end
  local _, err = draw("xychart horizontal\nbar [" .. ("1, "):rep(600) .. "1]")
  eq(err, { kind = "too_large", message = "too large to draw (1204 rows)" })
end

T["limits"]["have the height of a vertical chart, at least 2 rows"] = function()
  -- With the row of the axis and that of its numbers.
  for height, rows in pairs({ [1] = 4, [2] = 4, [5] = 7, [30] = 32 }) do
    eq(#assert(draw("xychart\nbar [1, -1]", 40, { height = height })), rows)
  end
end

return T
