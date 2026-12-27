-- Treemaps: what the parser (lua/mermaid_text/treemap.lua) reads, and how a map is laid out
-- (lua/mermaid_text/treemap_layout.lua) in a width. More drawings are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read
local samples = require("tests.diagram_samples")
local treemap = require("mermaid_text.treemap")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- The map of `source` in short: a text for each section and leaf, with a `>` for each section it is in.
local function outline(source)
  local model, err = treemap.parse(assert(read(source, neovim)).lines, neovim)
  assert(model, err and err.message)
  local found = {}
  local function add(nodes, depth)
    for _, node in ipairs(nodes) do
      found[#found + 1] = (">"):rep(depth)
        .. node.name
        .. (node.value and (" = %s (%g)"):format(node.digits, node.value) or "")
      add(node.children, depth + 1)
    end
  end
  add(model.nodes, 0)
  return found, model.title
end

local function draw(source, width, limits)
  local diagram, err = mermaid.render(source, { measure = neovim, width = width, limits = limits })
  return diagram and diagram.lines, err
end

-- The cells of a drawing, by row and column from 1 on.
local function cells_of(lines)
  local cells = {}
  for y, line in ipairs(lines) do
    cells[y] = {}
    for _, char in ipairs(neovim.chars(line)) do
      cells[y][#cells[y] + 1] = char
      for _ = 2, neovim.width(char) do
        cells[y][#cells[y] + 1] = ""
      end
    end
  end
  return cells
end

-- The size of the box around the first `text` of a drawing.
local function box_around(lines, text)
  for y, line in ipairs(lines) do
    local first = line:find(text, 1, true)
    if first then
      local cells = cells_of(lines)
      local x = neovim.width(line:sub(1, first - 1)) + 1
      local left, right, top, bottom = x, x, y, y
      while assert(cells[y][left], text .. " is in no box") ~= "│" do
        left = left - 1
      end
      while assert(cells[y][right], text .. " is in no box") ~= "│" do
        right = right + 1
      end
      while cells[top][left] ~= "┌" do
        top = top - 1
      end
      while cells[bottom][left] ~= "└" do
        bottom = bottom + 1
      end
      return right - left + 1, bottom - top + 1
    end
  end
  error("no box with " .. text)
end

-- How many boxes and frames a drawing has. All corners are there only when none overlap.
local function count_boxes(lines)
  local text = table.concat(lines, "\n")
  local count = select(2, text:gsub("┌", ""))
  for _, corner in ipairs({ "┐", "└", "┘" }) do
    eq(select(2, text:gsub(corner, "")), count)
  end
  return count
end

T["reads"] = MiniTest.new_set()

-- { name, source, outline, title }
local READS = {
  {
    "sections and leaves by their indentation",
    'treemap\n"A"\n  "a": 1\n  "B"\n\t\t\t"b": 2\n    "c": 3\n "d": 4\n"e": 5',
    { "A", ">a = 1 (1)", ">B", ">>b = 2 (2)", ">>c = 3 (3)", ">d = 4 (4)", "e = 5 (5)" },
  },
  { "a row under a leaf as one beside it", 'treemap\n"A"\n  "a": 1\n    "b": 2', { "A", ">a = 1 (1)", ">b = 2 (2)" } },
  { "the other keyword", 'treemap-beta\n"a": 1', { "a = 1 (1)" } },
  { "a row on the line of the keyword", 'treemap "A"\n  "a": 1', { "A", ">a = 1 (1)" } },
  { "a row right after the keyword", 'treemap"a": 1', { "a = 1 (1)" } },
  { "wide spaces as indentation", 'treemap\n"A"\n\227\128\128"a": 1\n"b": 2', { "A", ">a = 1 (1)", "b = 2 (2)" } },
  {
    "a title and styling after a row on its line",
    'treemap\n"a": 1:::title title It\'s\n%% c\nclassDef d color:red; "50 %% off": 3 classDef e it\'s\n%% f\n"g": 1',
    { "a = 1 (1)", "50 %% off = 3 (3)", "g = 1 (1)" },
    "It's",
  },
  { "two rows on a line", 'treemap\n"A" "a": 1 "b": 2', { "A", ">a = 1 (1)", ">b = 2 (2)" } },
  { "a row on several lines", 'treemap\n"a"\n:\n1', { "a = 1 (1)" } },
  { "a name on several lines", 'treemap\n"a\n  %% b": 1 %% c', { "a %% b = 1 (1)" } },
  { "single quotes, without escapes", [[treemap
'a "b" \': 1
"Men's": 2]], { [[a "b" \ = 1 (1)]], "Men's = 2 (2)" } },
  { "a comma before the value", 'treemap\n"a", 1\n"b"   ,2', { "a = 1 (1)", "b = 2 (2)" } },
  {
    "values as they are written",
    'treemap\n"a": 1,000.50\n"b": .5\n"c": 007\n"d": 0\n"e": 5.\n"f": 1,',
    { "a = 1,000.50 (1000.5)", "b = .5 (0.5)", "c = 007 (7)", "d = 0 (0)", "e = 5. (5)", "f = 1 (1)" },
  },
  { "entity codes and tags", 'treemap\n"a #quot;b#quot;<br>c": 1', { 'a "b" c = 1 (1)' } },
  { "a markdown string", 'treemap\n"`**a** b`": 1\n"**c**": 2', { "a b = 1 (1)", "**c** = 2 (2)" } },
  { "the last title", 'treemap\ntitle A\ntitle It\'s %% b\n"a": 1\n"b": 2', { "a = 1 (1)", "b = 2 (2)" }, "It's" },
  { "no title", 'treemap\ntitle\n"a": 1', { "a = 1 (1)" } },
  {
    "comments and texts for screen readers",
    [[
%% a
treemap %% b
accTitle: c
accDescr { "d": 1
}
  %% "e": 1
"f": 1%% "g"
%%{init: {}}%%
"h": 2]],
    { "f = 1 (1)", "h = 2 (2)" },
  },
  {
    "no styling",
    [[
treemap
classDef one fill:#f96,stroke:#333;
classDef two fill:red
"A":::one
  "a": 1:::one
  "b": 2 :::two
  "c": 3 ::icon(fa:fa-car)
class A one
style A fill:#f96
linkStyle 0 stroke:red
click A "https://example.com" "It's"
click A callback
link A: Home @ https://example.com
links A: {}
classDef three color:red; "d": 4
classDef four color:red; class A four]],
    { "A", ">a = 1 (1)", ">b = 2 (2)", ">c = 3 (3)", ">d = 4 (4)" },
  },
}

for _, case in ipairs(READS) do
  T["reads"][case[1]] = function()
    local found, title = outline(case[2])
    eq(found, case[3])
    eq(title, case[4])
  end
end

T["reads"]["many rows and styles on one line in linear time"] = function()
  local source = "treemap\n" .. ('"a": 1 classDef a b;'):rep(20000)
  local start = os.clock()
  eq(#outline(source), 20000)
  eq(os.clock() - start < 2, true)
end

T["reads"]["a long source in linear time"] = function()
  local row = '"A"' .. (" "):rep(200) .. "\n\n"
  local source = "treemap\n" .. row:rep(5000) .. '  "a": 1'
  local start = os.clock()
  eq(#outline(source), 5001)
  eq(os.clock() - start < 5, true)
end

T["errors"] = MiniTest.new_set()

-- { name, lines after the keyword, kind, message }
local ERRORS = {
  { "a negative value", '"a": 1\n"b": -5', "syntax", "line 3: the value of a leaf must not be negative, as -5 is" },
  { "a value cut short by Mermaid", '"a": 1_000', "syntax", "line 2: the value of a leaf must be a number, not 1_000" },
  { "a value with two points", '"a":\n1.2.3', "syntax", "line 3: the value of a leaf must be a number, not 1.2.3" },
  { "a value without digits", '"a": .', "syntax", "line 2: the value of a leaf must be a number, not ." },
  { "a value that is a word", '"a": many', "syntax", 'line 2: cannot parse "many"' },
  { "a value that is missing", '"a":', "syntax", 'line 2: cannot parse "the end of the line"' },
  { "a value with a unit", '"a": 10 kg', "syntax", 'line 2: cannot parse "kg"' },
  { "a value with an exponent", '"a": 1e5', "syntax", 'line 2: cannot parse "e5"' },
  { "a name without quotes", '"a": 1\nb: 2', "syntax", 'line 3: cannot parse "b: 2"' },
  { "a name that is not closed", '"a": 1\n"b: 2', "syntax", 'line 3: cannot parse ""b: 2"' },
  { "styling after a row on its line", '"a": 1 style "b": 200', "syntax", 'line 2: cannot parse "style "b": 200"' },
  { "a word that starts as a title", '"a": 1\ntitles b', "syntax", 'line 3: cannot parse "titles b"' },
  { "no rows", "", "syntax", "the diagram has no leaf with a value of more than 0" },
  { "sections only", '"A"\n  "B"', "syntax", "the diagram has no leaf with a value of more than 0" },
  { "only leaves of 0", '"a": 0\n"b": 0.0', "syntax", "the diagram has no leaf with a value of more than 0" },
}

for _, case in ipairs(ERRORS) do
  T["errors"][case[1]] = function()
    local lines, err = draw("treemap\n" .. case[2])
    eq(lines, nil)
    assert(err, "no error")
    eq({ err.kind, err.message }, { case[3], case[4] })
  end
end

T["errors"]["a value over all numbers"] = function()
  local _, err = draw('treemap\n"a": 1' .. ("0"):rep(400))
  assert(err, "no error")
  eq({ err.kind, err.message }, { "too_large", "line 2: too large to draw (a value of 10000000000000000000…)" })
end

T["draws"] = MiniTest.new_set()

T["draws"]["the cells of a leaf in proportion to its value"] = function()
  local checked = 0
  for _, sample in ipairs(samples) do
    if sample.docs and sample.docs.type == "treemap" then
      for _, width in ipairs(sample.docs.example == 1 and { 40, 80, 120 } or { 80, 120 }) do
        local lines = assert(draw(sample.source, width))
        local areas, area, total = {}, 0, 0
        for name, digits in sample.source:gmatch('"([^"]*)": ([%d%.]+)') do
          local columns, rows = box_around(lines, name)
          areas[#areas + 1] = { name = name, area = columns * rows, value = tonumber(digits) }
          area, total = area + columns * rows, total + tonumber(digits)
        end
        for _, leaf in ipairs(areas) do
          local ratio = (leaf.area / area) / (leaf.value / total)
          MiniTest.expect.no_error(function()
            assert(math.abs(ratio - 1) <= 0.15, ("%s, %d: %s is %.2f"):format(sample.name, width, leaf.name, ratio))
          end)
          checked = checked + 1
        end
      end
    end
  end
  eq(checked, 2 * 39 + 4)
end

T["draws"]["about twice as wide as high, in the whole width"] = function()
  for _, width in ipairs({ 10, 41, 80, 200 }) do
    local lines = assert(draw('treemap\n"a": 3\n"b": 2\n"c": 1', width))
    eq(#lines, math.floor(width / 2 + 0.5))
    for _, line in ipairs(lines) do
      eq(neovim.width(line), width)
    end
  end
end

T["draws"]["three levels, and a leaf beside a section"] = function()
  eq(draw('treemap\n"One"\n  "Two"\n    "Three"\n      "a": 4\n  "b": 3', 30), {
    "┌─ One ──────────────────────┐",
    "│┌─ Two ────────────┐┌──────┐│",
    "││┌─ Three ────────┐││      ││",
    "│││┌──────────────┐│││      ││",
    "││││              ││││      ││",
    "││││              ││││      ││",
    "││││      a       ││││  b   ││",
    "││││      4       ││││  3   ││",
    "││││              ││││      ││",
    "││││              ││││      ││",
    "││││              ││││      ││",
    "│││└──────────────┘│││      ││",
    "││└────────────────┘││      ││",
    "│└──────────────────┘└──────┘│",
    "└────────────────────────────┘",
  })
end

T["draws"]["no leaf of 0, and no section without a value"] = function()
  local with = 'treemap\n"A"\n  "a": 2\n  "b": 0\n"B"\n  "C"\n  "c": 0.00\n"d": 1'
  local without = 'treemap\n"A"\n  "a": 2\n"d": 1'
  eq(draw(with, 40), draw(without, 40))
end

T["draws"]["names that wrap, are cut, or are in the list"] = function()
  eq(
    draw(
      'treemap\ntitle Costs of the whole year\n"Research and development": 40\n"Administration": 21\n"Travel": 6\n'
        .. '"Office supplies of all departments": 1',
      28
    ),
    {
      "  Costs of the whole year",
      "┌──────────────┐┌──────────┐",
      "│              ││          │",
      "│              ││          │",
      "│              ││          │",
      "│              ││Administr…│",
      "│ Research and ││    21    │",
      "│ development  ││          │",
      "│      40      ││          │",
      "│              ││          │",
      "│              ││          │",
      "│              │└──────────┘",
      "│              │┌───────┐┌─┐",
      "│              ││Trav… 6││1│",
      "└──────────────┘└───────┘└─┘",
      "",
      "1  Office supplies of all",
      "   departments: 1",
    }
  )
end

T["draws"]["a name that is cut without a space where it wrapped"] = function()
  local name = ("abcdefghijk "):rep(3) .. "ab 日本語」。"
  local lines = assert(draw('treemap\n"' .. name .. '": 7', 13))
  eq(lines[5], "│ab 日本語… │")
end

T["draws"]["a leaf and a section without a name"] = function()
  local lines = assert(draw('treemap\n""\n  "": 7', 12))
  eq(lines, {
    "┌──────────┐",
    "│┌────────┐│",
    "││        ││",
    "││   7    ││",
    "││        ││",
    "│└────────┘│",
    "└──────────┘",
  })
end

T["draws"]["the title of the diagram, or that of the front matter"] = function()
  local front_matter = "---\ntitle: Front\n---\n"
  eq(draw(front_matter .. 'treemap\n"a": 1', 11)[1], "   Front")
  eq(draw(front_matter .. 'treemap\ntitle Own\n"a": 1', 11)[1], "    Own")
end

T["draws"]["within any width, or says which one it needs"] = function()
  local source = 'treemap\ntitle A title of some words\n"Products"\n  "Electronics and more"\n    "Phones": 50\n'
    .. '    "Computers": 30\n    "Deep"\n      "a": 1\n      "b": 0.001\n  "衣料品とアクセサリー"\n    "紳士服": 40\n'
    .. '    "Women\'s": 4,000\n"Other": 1'
  local needed
  for width = 1, 120 do
    local diagram, err = mermaid.render(source, { measure = neovim, width = width })
    if diagram then
      eq(diagram.width <= width, true)
      eq(width >= needed, true)
      eq(count_boxes(diagram.lines), 11)
    else
      assert(err, "no drawing and no error")
      needed = tonumber(err.message:match("^too large to draw %(needs a width of (%d+)%)$"))
      eq({ err.kind, needed > width }, { "too_large", true })
    end
  end
end

T["draws"]["higher than half its width when the boxes need it"] = function()
  local source = { "treemap" }
  for index = 1, 300 do
    source[#source + 1] = ('"Leaf %d": %d'):format(index, index % 7 + 1)
  end
  local lines = assert(draw(table.concat(source, "\n"), 40))
  eq(count_boxes(lines), 300)
  -- 300 of the smallest boxes, 8 in a row, take 114 rows.
  eq(#lines > 114, true)
end

T["draws"]["maps of any shape without gaps or overlaps"] = function()
  -- Numbers without a pattern, the same ones on every Lua.
  local seed = 7
  local function random(most)
    seed = (seed * 16807) % 2147483647
    return seed % most
  end
  for _ = 1, 60 do
    local source, depth, count = { "treemap" }, 0, 0
    for index = 1, random(40) + 1 do
      if random(3) == 0 and depth < 6 then
        source[#source + 1] = ('%s"Section %d"'):format((" "):rep(depth), index)
        depth, count = depth + 1, count + 1
      end
      source[#source + 1] = ('%s"%d": %d'):format((" "):rep(depth), index, random(10) ^ 6 + 1)
      depth, count = random(depth + 1), count + 1
    end
    local width = random(100) + 24
    local lines = assert(draw(table.concat(source, "\n"), width))
    eq(count_boxes(lines), count)
    -- No row of the map, which is above the first blank one, has a gap.
    for _, line in ipairs(lines) do
      if line == "" then
        break
      end
      eq(neovim.width(line), width)
    end
  end
end

T["draws"]["no large leaf in a small box when the frames of sections take much room"] = function()
  local lines = assert(draw(
    [[
treemap
"n1": 11
"n2": 17
"S3"
  "n3": 1
  "n4": 14
"n5": 12
"S6"
  "n6": 7
"n7": 11
"S8"
  "n8": 2
  "S9"
    "n9": 4
  "S10"
    "n10": 14
"n11": 15]],
    40
  ))
  local wide, high = box_around(lines, "n10")
  local small_wide, small_high = box_around(lines, "n9")
  eq(wide * high >= 2 * small_wide * small_high, true)
end

-- The cells of the boxes around names.
local function areas_of(lines, names)
  local areas = {}
  for index, name in ipairs(names) do
    local wide, high = box_around(lines, name)
    areas[index] = wide * high
  end
  return areas
end

T["draws"]["the largest leaf in the largest box when most boxes are the smallest ones"] = function()
  local lines = assert(draw('treemap\n"huge": 1000' .. ('\n"x": 1'):rep(139), 40))
  local wide, high = box_around(lines, "1000")
  -- The smallest box takes 15 cells.
  eq(wide * high > 10 * 15, true)
  lines = assert(draw('treemap\n"A"\n "a": 100\n"B"\n "b": 1\n"C"\n "c": 1\n"D"\n "d": 1\n"E"\n "e": 1', 20))
  local areas = areas_of(lines, { "100", "b 1" })
  eq(areas[1] > 2 * areas[2], true)
end

T["draws"]["a small leaf in a smaller box than a larger one"] = function()
  local source = 'treemap\n"n1": 38\n"n2": 48\n"n3": 4\n"S"\n  "n4": 34\n  "n5": 1\n"n6": 34'
  -- `n5` is a number.
  local areas = areas_of(assert(draw(source, 80)), { "1││", "n3", "n4", "n6", "n1", "n2" })
  for index = 2, 6 do
    eq(areas[index - 1] < areas[index] * 1.1, true)
  end
end

T["draws"]["boxes near their parts beside a leaf that is much too small for one"] = function()
  local lines = assert(draw(
    [[
treemap
"n1": 33
"S2"
  "n2": 1
  "S3"
    "n3": 22
"n4": 35
"S5"
  "n5": 26
  "n6": 15
"n7": 25
"S8"
  "n8": 33
  "n9": 45
"S10"
  "n10": 44
  "n11": 44
"S12"
  "n12": 2
"n13": 1]],
    40
  ))
  local areas = areas_of(lines, { "n3 ", "n1 ", "n9 " })
  -- The smallest box takes 12 cells.
  eq(areas[1] > 2 * 12, true)
  eq(areas[2] > areas[1] and areas[3] > areas[1], true)
end

T["draws"]["a map without spare rows when the list needs them"] = function()
  local source = { "treemap" }
  for index = 1, 100 do
    source[#source + 1] = ('"Item %d": %d'):format(index, 1000000 + index)
  end
  local lines = assert(draw(table.concat(source, "\n"), 40, { treemap = { rows = 150 } }))
  eq(#lines <= 150, true)
  eq(count_boxes(lines), 100)
end

T["draws"]["values that are far apart"] = function()
  local lines = assert(draw('treemap\n"a": 1' .. ("0"):rep(300) .. '\n"b": 0.' .. ("0"):rep(300) .. "1", 60))
  eq(count_boxes(lines), 2)
end

return T
