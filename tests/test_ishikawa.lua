-- The Ishikawa diagrams: the parser (lua/mermaid_text/ishikawa.lua) and the layout
-- (lua/mermaid_text/ishikawa_layout.lua). The example of Mermaid's documentation is in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local ishikawa = require("mermaid_text.ishikawa")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local function render(source, limits)
  return mermaid.render(source, { measure = neovim, limits = { ishikawa = limits } })
end

local function draw(source)
  local diagram, err = render(source)
  return table.concat(assert(diagram, err and err.message).lines, "\n")
end

-- `lines` without the last line break, to compare with `draw()`.
local function drawing(lines)
  return (lines:gsub("\n$", ""))
end

-- The texts of a source, the effect first: "line|line", with two spaces before it for each of its ancestors.
local function outline(source)
  local lines = assert(read(source, neovim)).lines
  local parsed, err = ishikawa.parse(lines, neovim)
  local diagram = assert(parsed, err and err.message)
  local texts = { table.concat(diagram.effect, "|") }
  for _, cause in ipairs(diagram.causes) do
    local parent = diagram.causes[cause.parent]
    eq(cause.depth, parent and parent.depth + 1 or 1)
    texts[#texts + 1] = ("  "):rep(cause.depth) .. table.concat(cause.label, "|")
  end
  return texts
end

T["the parser"] = MiniTest.new_set()

-- { name, source, outline }
local TREES = {
  { "only an effect", "ishikawa\n  Problem", { "Problem" } },
  { "the effect on the line of the keyword", "ishikawa Big Problem\n  a\n   b", { "Big Problem", "  a", "    b" } },
  { "the keyword with -beta", "ishikawa-beta\nP\n a", { "P", "  a" } },
  { "a `;` after the keyword", "ishikawa;\nP\n a", { "P", "  a" } },
  { "a `;` and a comment after the keyword", "ishikawa; %% x\nP\n a", { "P", "  a" } },
  { "a `;` before the effect", "ishikawa-beta; P\n a", { "P", "  a" } },
  {
    "decorations with no-break and wide spaces between them",
    "ishikawa\nP\n a :::hot\194\160::icon(x)\n b :::x\227\128\128:::y",
    { "P", "  a", "  b" },
  },
  { "two markdown strings on a line", 'ishikawa\nP\n "`a`" x "`b`"', { "P", '  "`a`" x "`b`"' } },
  { "an effect indented more than its causes", "ishikawa\n      P\n  a\n    b", { "P", "  a", "    b" } },
  { "causes that are not indented", "ishikawa\nP\na\n b\nc", { "P", "  a", "    b", "  c" } },
  {
    "a cause between its sibling and its parent",
    "ishikawa\nP\n a\n     b\n   c\n    d\n e",
    { "P", "  a", "    b", "    c", "      d", "  e" },
  },
  {
    "causes to the left of the first one",
    "ishikawa\nP\n    a\n     b\n  c\n    d\n     e\n f",
    { "P", "  a", "    b", "  c", "  d", "    e", "  f" },
  },
  { "tabs, each as one space", "ishikawa\nP\n\ta\n\t\tb\n   c\n  d", { "P", "  a", "    b", "      c", "    d" } },
  {
    "no-break and wide spaces",
    "ishikawa\nP\n\194\160a\194\160\n\227\128\128\194\160b\227\128\128 \n  c",
    { "P", "  a", "    b", "    c" },
  },
  {
    "blank lines and comments",
    "\n%% x\nishikawa %% y\n\n\n P\n%% a\n  a\n%%\n\n\n  %% b\n   b\n",
    { "P", "  a", "    b" },
  },
  { "lines that end with CR LF", "ishikawa\r\nP\r\n a\r\n\r\n  b\r", { "P", "  a", "    b" } },
  {
    "a `%%` after a text",
    "ishikawa Costs 50 %% up\n a %% b\n  100%%",
    { "Costs 50 %% up", "  a %% b", "    100%%" },
  },
  {
    "texts for screen readers as causes",
    "ishikawa\nP\naccTitle: a\naccDescr: b\naccDescr { c",
    { "P", "  accTitle: a", "  accDescr: b", "  accDescr { c" },
  },
  {
    "a directive before a cause as nothing, with the blanks on both sides of it",
    "ishikawa\nP\n a\n  %%{wrap}%% b\n   c\n %%{init: {\n}}%%  d",
    { "P", "  a", "    b", "    c", "    d" },
  },
  { "a comment after a directive", "ishikawa %%{wrap}%% %% x\nP\n %%{wrap}%% %%{wrap}%% %% y\n a", { "P", "  a" } },
  { "comments after wide spaces", "ishikawa\n\227\128\128%% x\nP\n \227\128\128%%\n a", { "P", "  a" } },
  { "breaks and entity codes", "ishikawa\nP<br/>Q\n a<BR>b #quot;c#quot;", { "P|Q", '  a|b "c"' } },
  { "a text with only a break", "ishikawa\nP\n <br>\n  a", { "P", "  ", "    a" } },
  {
    "markdown strings",
    'ishikawa "`**P** _q_`"\n "`*a*<br>b`"\n  **c** `d`\n  "`e`" f',
    { "P q", "  a|b", "    **c** `d`", '    "`e`" f' },
  },
  {
    "long texts, wrapped at 40 cells",
    "ishikawa " .. ("word "):rep(9) .. "\n " .. ("word "):rep(9) .. "\n  " .. ("word "):rep(9),
    {
      ("word "):rep(7) .. "word|word",
      "  " .. ("word "):rep(7) .. "word|word",
      "    " .. ("word "):rep(7) .. "word|word",
    },
  },
  {
    "texts that only look like the keyword",
    "ishikawa\nIshikawas\n ishikawa_x\n the ishikawa",
    { "Ishikawas", "  ishikawa_x", "  the ishikawa" },
  },
}

for _, case in ipairs(TREES) do
  T["the parser"]["reads " .. case[1]] = function()
    eq(outline(case[2]), case[3])
  end
end

-- Styling that is ignored: lines before the effect, and between a cause and the one below it.
local IGNORED = {
  "classDef hot fill:#f96,stroke: #333",
  "  class a hot",
  "  class a,b hot;",
  "  style a fill:#f96",
  '  click a "https://example.com" "tip"',
  '  click a href "https://example.com" _blank',
  "  click a call open()",
  ":::hot",
  "    ::icon(fa:fa-book)",
  "  ::ICON(a) :::hot",
}

for _, line in ipairs(IGNORED) do
  T["the parser"]["ignores `" .. line .. "`"] = function()
    local source = ("ishikawa\n%s\n P\n  a\n%s\n   b\nclassDef hot color:red"):format(line, line)
    eq(outline(source), { "P", "  a", "    b" })
  end
end

T["the parser"]["finds a classDef indented with no-break or wide spaces"] = function()
  for _, blank in ipairs({ "\194\160", "\227\128\128", " \227\128\128\194\160" }) do
    eq(outline(("ishikawa\nP\n%sclassDef hot fill:#f96%s\n class a hot\n b"):format(blank, blank)), { "P", "  b" })
  end
end

T["the parser"]["ignores classes and icons at the end of a text"] = function()
  eq(
    outline("ishikawa P:::big\n a :::hot\n  b::icon(fa:x) :::hot :::big-one\n  c ::icon()"),
    { "P", "  a", "    b", "    c" }
  )
end

T["the parser"]["takes text that only looks like styling for a cause"] = function()
  local texts = {
    "style guide",
    "style of management: autocratic",
    "class A shares",
    "classDef of terms",
    "class A of",
    "click the button",
    "click to call support",
    'click Save "twice"',
    "click the href twice",
    "classDef",
    "a:::b c",
    "a ::icon(b) c",
    "std::vector",
    "a ::icon(b",
    ":::",
  }
  local expected = vim.tbl_map(function(text)
    return "  " .. text
  end, texts)
  eq(outline("ishikawa\nP\n" .. table.concat(texts, "\n")), vim.list_extend({ "P" }, expected))
end

-- { lines after the keyword, message }: all of the kind `syntax`.
local ERRORS = {
  { "", "the diagram has no effect" },
  { "\n%% a\n style a fill:red\n :::b", "the diagram has no effect" },
  { "\nP\n a\n  ishikawa", "line 4: a text starts with the keyword `ishikawa`" },
  { "\nP\nIshikawa-beta x", "line 3: a text starts with the keyword `ishikawa`" },
  { " ishikawa: P", "line 1: a text starts with the keyword `ishikawa`" },
}

for _, case in ipairs(ERRORS) do
  T["the parser"]["refuses " .. vim.inspect(case[1])] = function()
    eq({ render("ishikawa" .. case[1]) }, { nil, { kind = "syntax", message = case[2] } })
  end
end

T["the drawing"] = MiniTest.new_set()

T["the drawing"]["has only a bone above the spine for one cause"] = function()
  eq(
    draw("ishikawa P\n a"),
    drawing([[
   a
   │   ┌───┐
───┴──►│ P │
       └───┘
]])
  )
end

T["the drawing"]["has the first bone further right for a long label below the spine"] = function()
  eq(
    draw("ishikawa P\n a\n longer label\n b"),
    drawing([[
      a        b
      │        │   ┌───┐
──────┼────────┴──►│ P │
      │            └───┘
longer label
]])
  )
end

T["the drawing"]["joins causes of several lines, and an effect taller than the bones"] = function()
  eq(
    draw("ishikawa P<br>Q<br>R<br>S\n a<br>long\n  b<br>c\n   d<br>e\n   f\n  g<br>h\n i\n j"),
    drawing([[
   a
 long        j
   │         │
   ├─ b      │
   │  c      │
   │  ├─ d   │
   │  │  e   │
   │  └─ f   │
   ├─ g      │   ┌───┐
   │  h      │   │ P │
───┼─────────┴──►│ Q │
   │             │ R │
   i             │ S │
                 └───┘
]])
  )
end

T["the drawing"]["does not show the title of the front matter"] = function()
  eq(render("---\ntitle: T\n---\nishikawa P\n a"), render("ishikawa P\n a"))
end

T["the drawing"]["marks the box, texts and lines"] = function()
  local diagram = assert(render("ishikawa P\n a\n  b"))
  eq(diagram.lines[3], "   ├─ b   ┌───┐")
  local kinds = {}
  for _, row in ipairs({ 3, 4 }) do
    for _, chunk in ipairs(diagram.chunks[row]) do
      if chunk[2] and chunk[1]:find("%S") then
        kinds[#kinds + 1] = chunk[1] .. " " .. chunk[2]
      end
    end
  end
  eq(kinds, {
    "├─ edge",
    "b text",
    "┌───┐ node",
    "───┴─────► edge",
    "│ node",
    "P text",
    "│ node",
  })
end

-- The characters of a drawing by row and screen column, both from 1; "" is the second cell of a wide character.
local function cells(lines)
  return vim.tbl_map(function(line)
    local row = {}
    for _, char in ipairs(neovim.chars(line)) do
      row[#row + 1] = char
      for _ = 2, neovim.width(char) do
        row[#row + 1] = ""
      end
    end
    return row
  end, lines)
end

-- What each line of a label ends with, after its number.
local ENDS = { "", "x", "xxxxxx", "語", "日本語の長い名前", ("x"):rep(30) }

T["the drawing"]["joins every cause to its parent, in a tree of any form"] = function()
  local seed = 11
  local function random(count)
    seed = (seed * 16807) % 2147483647
    return seed % count + 1
  end
  for _ = 1, 300 do
    local source, labels, parents, path = { "ishikawa P" }, {}, {}, {}
    for index = 1, random(25) do
      local depth = index == 1 and 1 or random(math.min(4, #path + 1))
      path = vim.list_slice(path, 1, depth - 1)
      parents[index] = path[depth - 1] or 0
      path[depth] = index
      labels[index] = {}
      for line = 1, random(3) do
        labels[index][line] = ("%d%s."):format(index, ("abc"):sub(line, line)) .. ENDS[random(#ENDS)]
      end
      source[#source + 1] = (" "):rep(depth) .. table.concat(labels[index], "<br>")
    end
    local text = table.concat(source, "\n")
    local diagram = assert(render(text))
    local grid = cells(diagram.lines)
    -- The cause whose text a cell is part of, by row and column, and where the lines of each start.
    local owners, places = {}, {}
    for y, line in ipairs(diagram.lines) do
      owners[y] = {}
      -- The texts of a row are apart by two blanks or by lines, and have no blanks in them.
      for start, digits, letter in line:gmatch("()(%d+)([abc])%.") do
        local from = start --[[@as integer]]
        local index, row = assert(tonumber(digits)), (" abc"):find(letter, 1, true) - 1
        local label = labels[index][row]
        -- Whole, with a blank or nothing on either side.
        eq({ text, line:sub(from, from + #label) }, { text, label .. (from + #label > #line and "" or " ") })
        eq({ text, from == 1 or line:sub(from - 1, from - 1) == " " }, { text, true })
        local x = neovim.width(line:sub(1, from - 1)) + 1
        places[index] = places[index] or {}
        eq({ text, places[index][row] }, { text, nil })
        places[index][row] = { x = x, y = y }
        for column = x, x + neovim.width(label) - 1 do
          owners[y][column] = index
        end
      end
    end
    for index, label in ipairs(labels) do
      eq({ text, index, #(places[index] or {}) }, { text, index, #label })
      local first = places[index][1]
      for row, place in ipairs(places[index]) do
        eq({ text, place.y }, { text, first.y + row - 1 })
      end
    end
    local bones = 0
    for index, parent in ipairs(parents) do
      local first = places[index][1]
      local x, y = first.x - 3, first.y
      if parent == 0 then
        -- Up or down from the middle of the label to the spine: odd bones above it, even ones below it.
        bones = bones + 1
        local last = places[index][#labels[index]]
        local step = bones % 2 == 1 and 1 or -1
        local from = step == 1 and last or first
        x = from.x + math.floor(neovim.width(labels[index][step == 1 and #labels[index] or 1]) / 2)
        y = from.y + step
        while grid[y][x] == "│" or grid[y][x] == "├" do
          y = y + step
        end
        eq({ text, index, vim.tbl_contains({ "┴", "┬", "┼" }, grid[y][x]) }, { text, index, true })
        eq({ text, index, grid[y][1] }, { text, index, "─" })
      else
        eq({ text, index, grid[y][x + 1] .. grid[y][x + 2] }, { text, index, "─ " })
        eq({ text, index, grid[y][x] == "├" or grid[y][x] == "└" }, { text, index, true })
        -- Along the line to the text of the parent: up, but down to a label below the spine.
        local step = -1
        if parents[parent] == 0 and places[parent][1].y > y then
          step = 1
        end
        repeat
          y = y + step
        until grid[y][x] ~= "│" and grid[y][x] ~= "├"
        eq({ text, index, owners[y][x] }, { text, index, parent })
      end
    end
  end
end

T["limits"] = MiniTest.new_set()

T["limits"]["take a long line no longer to read than a short one, for its length"] = function()
  local blank = (" "):rep(200000)
  local lines = {
    "style a " .. ("a"):rep(200000),
    "class a b" .. blank .. "x",
    blank .. ":::a" .. blank .. "x",
    (":::a"):rep(50000),
    (":::a"):rep(50000) .. " b",
    ("::icon("):rep(30000),
    (":"):rep(200000),
    ("\227\128\128"):rep(60000) .. "a" .. ("\227\128\128"):rep(60000),
    ("a %%{ "):rep(30000),
    ("%%{a}%% "):rep(5000) .. "%% b",
  }
  for index, line in ipairs(lines) do
    local start = os.clock()
    render("ishikawa\nP\n" .. line)
    -- Milliseconds; minutes if the time grew with the square of the length.
    eq({ index, os.clock() - start < 5 }, { index, true })
  end
end

-- { name, source, message }
local LARGE = {
  { "nodes", "ishikawa\nP" .. ("\n b"):rep(1000), "1001 nodes" },
  { "rows", "ishikawa\nP\na" .. ("\n b"):rep(990) .. "\nc" .. ("\n d<br>e"):rep(6), "1007 rows" },
  { "rows of the effect", "ishikawa\nP" .. ("<br>P"):rep(998), "1001 rows" },
  { "columns", "ishikawa\nP" .. ("\n b"):rep(400), "808 columns" },
}

for _, case in ipairs(LARGE) do
  T["limits"]["refuses too many " .. case[1]] = function()
    eq({ render(case[2]) }, { nil, { kind = "too_large", message = ("too large to draw (%s)"):format(case[3]) } })
  end
end

T["limits"]["refuses a tree of any depth"] = function()
  local lines = { "ishikawa P" }
  for depth = 1, 999 do
    lines[#lines + 1] = (" "):rep(depth) .. "a"
  end
  local _, err = render(table.concat(lines, "\n"))
  eq(err, { kind = "too_large", message = "too large to draw (3006 columns)" })
end

return T
