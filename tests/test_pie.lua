-- Pie charts: what the parser (lua/mermaid_text/pie.lua) reads, and how a chart is laid out
-- (lua/mermaid_text/pie_layout.lua) in a width. More drawings are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local pie = require("mermaid_text.pie")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- The chart of `source` in short: "label=value" for each slice, the title, and whether the values are shown.
local function outline(source)
  local model, err = pie.parse(assert(read(source, neovim)).lines, neovim)
  assert(model, err and err.message)
  local found = {}
  for index, slice in ipairs(model.slices) do
    found[index] = ("%s=%g"):format(slice.label, slice.value)
  end
  return found, model.title, model.show_data
end

local function draw(source, width, limits)
  local diagram, err = mermaid.render(source, { measure = neovim, width = width, limits = limits })
  return diagram and diagram.lines, err
end

T["reads"] = MiniTest.new_set()

-- { name, lines after the keyword, slices, title }
local READS = {
  { "slices in their order", '"b": 1\n"a" : 20\n"c":3.5', { "b=1", "a=20", "c=3.5" } },
  { "white space between the tokens", '\t "a"\t:\t1\t\n "b" :2\r', { "a=1", "b=2" } },
  { "blank lines and comments", '\n%% x\n"a": 1 %% b\n\n"c %% d": 2%% e\n', { "a=1", "c %% d=2" } },
  { "zeros before a number with a fraction", '"a": 007.50', { "a=7.5" } },
  { "single quotes and escapes", [['a "b" \'c\'': 1
"d \"%% e\" \\": 2]], { [[a "b" 'c'=1]], [[d "%% e" \=2]] } },
  { "a label over several lines", '"a\n  b %% c": 1\n"d\\ne": 2', { "a b %% c=1", "d e=2" } },
  { "line breaks and entity codes", '"a<br><br/>b #35;1 #amp; 2": 1', { "a b #1 & 2=1" } },
  { "a markdown string", '"`**a** _b_`": 1\n"**a**": 2', { "a b=1", "**a**=2" } },
  { "a tag with an attribute in quotes", '"<b class="c">d</b>": 1', { "<b class='c'>d</b>=1" } },
  {
    "a tag over several lines with percent signs in its attribute",
    '"<b\nclass="c %% d">e</b>": 1 %% f\n"g": 2',
    { "<b class='c %% d'>e</b>=1", "g=2" },
  },
  {
    "no-break and wide spaces",
    '\227\128\128"a"\194\160:\194\1601\194\160%% b\ntitle\194\160d',
    { "a=1" },
    "d",
  },
  { "an empty label", '"": 1\n" ": 2', { "=1", "=2" } },
  { "the first value of a label that is there again", '"a": 1\n"b": 2\n"a": 3', { "a=1", "b=2" } },
  { "a title", 'title It\'s "a" %% x\n"b": 1', { "b=1" }, 'It\'s "a"' },
  { "the last title", 'title a\n"b": 1\n\ttitle\tc<br>d', { "b=1" }, "c d" },
  { "a markdown title", 'title "`**a**`"\n"b": 1', { "b=1" }, "a" },
  { "a title without a text", 'title a\ntitle\n"b": 1', { "b=1" } },
  { "texts for screen readers", 'accTitle: a\n"b": 1\naccDescr {\n"c": 2\n}\naccDescr: d', { "b=1" } },
  {
    "styling",
    'classDef a fill:#f00\n"b": 1:::a\nclass b a\nstyle b fill:#f00\n"c": 2 :::a ::icon(fa:x)\n'
      .. 'click b "https://x.y"\nlinkStyle 0 stroke:red\nlink b: c @ https://x.y\nlinks b: {}\n::icon(fa:x)\n:::a',
    { "b=1", "c=2" },
  },
}

for _, case in ipairs(READS) do
  T["reads"][case[1]] = function()
    local slices, title = outline("pie\n" .. case[2])
    eq({ slices, title }, { case[3], case[4] })
  end
end

T["reads"]["a statement on the line of the keyword"] = function()
  for _, header in ipairs({ "pie", "pie-beta", "\n  pie\t", "%%{init: {}}%% pie", "pie %%{init: {}}%%" }) do
    eq({ outline(header .. " 'a %% b': 1 %% c\n\"d\": 2") }, { { "a %% b=1", "d=2" }, nil, false })
    eq({ outline(header .. " showData 'a %% b': 1 %% c") }, { { "a %% b=1" }, nil, true })
  end
  eq({ outline('pie showData title a\n"b": 1') }, { { "b=1" }, "a", true })
  eq({ outline('pie title showData\n"b": 1') }, { { "b=1" }, "showData", false })
  eq({ outline('pie accDescr{x}\n"b": 1') }, { { "b=1" }, nil, false })
  eq({ outline('pie%% a\n"b": 1') }, { { "b=1" }, nil, false })
  eq({ outline('pie-beta%% a\n"b": 1') }, { { "b=1" }, nil, false })
  eq({ outline('pie-beta%%{init: {}}%%\n"b": 1') }, { { "b=1" }, nil, false })
  eq({ outline('pie showData%% a\n"b": 1') }, { { "b=1" }, nil, true })
end

T["refuses"] = MiniTest.new_set()

-- { name, lines after the keyword, message }
local REFUSES = {
  { "zero", '"a": 1\n"b": 0', "line 3: the value of a slice must be more than 0, not 0" },
  { "zero with a fraction", '"a": 0.00', "line 2: the value of a slice must be more than 0, not 0.00" },
  { "a negative value", '"a\nb": 1\n"c": -60.67', "line 4: the value of a slice must be more than 0, not -60.67" },
  {
    "a bad value of a label that is there again",
    '"a": 1\n"a": -1',
    "line 3: the value of a slice must be more than 0, not -1",
  },
  { "a label without quotes", "a: 1", 'line 2: cannot parse "a: 1"' },
  { "a label that is not closed", '"b": 2\n\'a: 1', 'line 3: cannot parse "\'a: 1"' },
  { "a slice without its colon", '"a" 1', 'line 2: cannot parse ""a" 1"' },
  { "a slice without its value", '"a":\n1', 'line 2: cannot parse ""a":"' },
  { "a value that is no number", '"a": x', 'line 2: cannot parse ""a": x"' },
  { "leading zeros", '"a": 01', 'line 2: cannot parse ""a": 01"' },
  { "a number that ends in a point", '"a": 12.', 'line 2: cannot parse ""a": 12."' },
  { "a number that starts with a point", '"a": .5', 'line 2: cannot parse ""a": .5"' },
  { "a number with two points", '"a": 1.2.3', 'line 2: cannot parse ""a": 1.2.3"' },
  { "an exponent", '"a": 1e3', 'line 2: cannot parse ""a": 1e3"' },
  { "a plus sign", '"a": +1', 'line 2: cannot parse ""a": +1"' },
  { "a percent sign", '"a": 5%', 'line 2: cannot parse ""a": 5%"' },
  { "two slices on a line", '"a": 1 "b": 2', 'line 2: cannot parse ""a": 1 "b": 2"' },
  { "a `;` after a slice", '"a": 1;', 'line 2: cannot parse ""a": 1;"' },
  { "`showData` on a line of its own", 'showData\n"a": 1', 'line 2: cannot parse "showData"' },
  { "a second keyword", '"a": 1\npie', 'line 3: cannot parse "pie"' },
  { "a word that starts like a title", 'titles\n"a": 1', 'line 2: cannot parse "titles"' },
  { "no slices", "title a", "the diagram has no slices" },
}

for _, case in ipairs(REFUSES) do
  T["refuses"][case[1]] = function()
    local lines, err = draw("pie\n" .. case[2])
    eq({ lines, err }, { nil, { kind = "syntax", message = case[3] } })
  end
end

T["refuses"]["a mistake on the line of the keyword"] = function()
  for source, text in pairs({
    ["pie;"] = "pie;",
    ["pie pie"] = "pie",
    ["pie showDataX"] = "showDataX",
    ["pie showData showData"] = "showData",
  }) do
    local _, err = draw(source .. '\n"a": 1')
    eq({ source, err }, { source, { kind = "syntax", message = ('line 1: cannot parse "%s"'):format(text) } })
  end
end

T["refuses"]["a block between `---`, which Mermaid skips"] = function()
  -- { lines after the keyword, line of the block }
  for _, case in ipairs({
    { '---\na: b\n---\n"a": 1', 2 },
    { '"a": 1\n---\n---', 3 },
    { '"a\nb": 1 ---\n---', 3 },
  }) do
    local _, err = draw("pie\n" .. case[1])
    local message = ("line %d: blocks between `---` in a diagram are not supported yet"):format(case[2])
    eq(err, { kind = "unsupported", message = message })
  end
  eq(select(2, draw("pie\n---\nx")), { kind = "syntax", message = 'line 2: cannot parse "---"' })
end

T["refuses"]["a value too large for a number"] = function()
  local _, err = draw('pie\n"a": ' .. ("9"):rep(400))
  local message = "line 2: too large to draw (a value of " .. ("9"):rep(20) .. "…)"
  eq(err, { kind = "too_large", message = message })
end

T["draws"] = MiniTest.new_set()

local PETS = 'pie title Pets\n"Dogs": 386\n"Cats": 85\n"Rats": 15'

T["draws"]["bars in proportion to the values, the longest in all the room"] = function()
  eq(draw(PETS, 40), {
    " Pets",
    " Dogs  ███████████████████████████ 79.4%",
    " Cats  ██████                      17.5%",
    " Rats  █                            3.1%",
  })
end

T["draws"]["the values with `showData`"] = function()
  eq(draw('pie showData\n"a": 42.956\n"b": 5\n"c": 0.001', 40), {
    " a  ███████████████████████ 89.6%  42.96",
    " b  ██▋                     10.4%      5",
    " c  ▏                       <0.1%  <0.01",
  })
end

T["draws"]["a value that is far smaller than the smallest number shown"] = function()
  eq(draw('pie showData\n"a": 5\n"b": 0.' .. ("0"):rep(152) .. "1", 40), {
    " a  ███████████████████████  100%      5",
    " b  ▏                       <0.1%  <0.01",
  })
end

T["draws"]["a bar for a slice of 0.4%"] = function()
  eq(draw('pie\n"a": 99.6\n"b": 0.4', 20), { " a  ██████████ 99.6%", " b  ▏           0.4%" })
end

T["draws"]["percentages that add up to 100 within rounding"] = function()
  for _, values in ipairs({ { 386, 85, 15 }, { 1, 1, 1 }, { 1, 2, 3, 4, 5, 6 }, { 0.1, 0.25, 7 } }) do
    local source = { "pie" }
    for index, value in ipairs(values) do
      source[index + 1] = ('"%d": %s'):format(index, value)
    end
    local sum = 0
    for _, line in ipairs(assert(draw(table.concat(source, "\n")))) do
      sum = sum + tonumber(line:match("([%d%.]+)%%$"))
    end
    eq(math.abs(sum - 100) <= 0.05 * #values + 1e-9, true)
  end
end

T["draws"]["values whose sum is too large for a number"] = function()
  local value = "1" .. ("0"):rep(308)
  eq(
    draw(('pie\n"a": %s\n"b": %s'):format(value, value), 20),
    { " a  ████████████ 50%", " b  ████████████ 50%" }
  )
end

T["draws"]["labels cut to a third of the width"] = function()
  local source = 'pie\n"abcdefghijklm": 1\n"abcdefghijklmn": 1\n"名前の長いスライス": 1'
  local lines = assert(draw(source, 40))
  eq(lines[1]:sub(1, 17), " abcdefghijklm  \226")
  eq(lines[2]:match("^ (%S+)  █"), "abcdefghijkl…")
  eq(lines[3]:match("^ (%S+)  █"), "名前の長いス…")
end

T["draws"]["the title above, wrapped to the width"] = function()
  local lines = assert(draw("---\ntitle: b\n---\npie title " .. ("cc "):rep(10) .. '\n"a": 1', 20))
  eq({ lines[1], lines[2], #lines }, { " cc cc cc cc cc cc", " cc cc cc cc", 3 })
  eq(assert(draw('---\ntitle: b\n---\npie\n"a": 1'))[1], " b")
  eq(assert(draw('---\ntitle: b\n---\npie\ntitle\n"a": 1'))[1], " b")
end

T["draws"]["the bars as nodes and the rest as text"] = function()
  local diagram = assert(mermaid.render('pie showData\n"a": 2', { width = 18 }))
  eq(diagram.chunks, {
    {
      { " " },
      { "a", "text" },
      { "  " },
      { "██████", "node" },
      { " " },
      { "100%", "text" },
      { "  " },
      { "2", "text" },
    },
  })
end

T["draws"]["no bar whose blocks are not one cell wide"] = function()
  local err = { kind = "glyph_width", message = "needs single-width box characters" }
  for _, glyph in ipairs({ "█", "▌" }) do
    local measure = {
      chars = neovim.chars,
      width = function(text)
        return neovim.width(text) + select(2, text:gsub(glyph, ""))
      end,
    }
    eq({ mermaid.render('pie\n"a": 10\n"b": 0.5', { measure = measure, width = 19 }) }, { nil, err })
  end
end

T["width"] = MiniTest.new_set()

T["width"]["is filled and never exceeded"] = function()
  local source = "pie showData title " .. ("word "):rep(40) .. '\n"A long label of a slice": 123.45\n"b": 1\n"c": 60'
  for width = 31, 140 do
    local diagram = assert(mermaid.render(source, { measure = neovim, width = width }))
    eq({ width, diagram.width }, { width, width })
  end
end

T["width"]["that leaves no room for the bars is too small"] = function()
  local source = 'pie\n"A long label": 99.5\n"b": 0.5'
  local err = { kind = "too_large", message = "too large to draw (needs a width of 19)" }
  eq({ draw(source, 18) }, { nil, err })
  eq({ draw(source, 1) }, { nil, err })
  eq(draw(source, 19), { " A lon…  ████ 99.5%", " b       ▏     0.5%" })
end

return T
