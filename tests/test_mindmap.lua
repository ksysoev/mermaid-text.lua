-- The mindmaps: the parser (lua/mermaid_text/mindmap.lua) and the layout (lua/mermaid_text/mindmap_layout.lua). The
-- examples of Mermaid's documentation are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local mermaid = require("mermaid_text")
local mindmap = require("mermaid_text.mindmap")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local function render(source, limits)
  return mermaid.render(source, { measure = neovim, limits = { mindmap = limits } })
end

-- The drawing of a mindmap, `body` being its lines after the keyword.
local function draw(body)
  local diagram, err = render("mindmap\n" .. body)
  return table.concat(assert(diagram, err and err.message).lines, "\n")
end

-- `lines` without the last line break, to compare with `draw()`.
local function drawing(lines)
  return (lines:gsub("\n$", ""))
end

-- The nodes of a source as text: "shape line|line", with two spaces before it for each of its ancestors.
local function outline(source)
  local read_source = assert(read(source, neovim))
  local diagram, err = mindmap.parse(read_source.lines, neovim, read_source.left_out)
  return vim.tbl_map(function(node)
    return ("  "):rep(node.depth) .. node.shape .. " " .. table.concat(node.label, "|")
  end, assert(diagram, err and err.message).nodes)
end

T["the parser"] = MiniTest.new_set()

-- { name, source, outline }
local TREES = {
  {
    "a child between its sibling and its parent",
    "mindmap\nRoot\n    A\n        B\n      C",
    { "plain Root", "  plain A", "    plain B", "    plain C" },
  },
  {
    "a way back up",
    "mindmap\na\n b\n  c\n   d\n e",
    { "plain a", "  plain b", "    plain c", "      plain d", "  plain e" },
  },
  { "tabs, each as one space", "mindmap\na\n\t\tb\n   c\n\td", { "plain a", "  plain b", "    plain c", "  plain d" } },
  { "no-break spaces", "mindmap\na\n\194\160b\n\194\160\194\160c", { "plain a", "  plain b", "    plain c" } },
  { "the root on the line of the keyword", "mindmap Project\n  Design", { "plain Project", "  plain Design" } },
  { "blank lines and comments", "\n \nmindmap\n\n  a\n\n \n%% x\n    b %% y\n", { "plain a", "  plain b" } },
  { "ids that repeat", "mindmap\na\n a\n  a[b]", { "plain a", "  plain a", "    rect b" } },
  {
    "shapes",
    "mindmap\na\n b[1]\n b(2)\n b((3))\n b))4((\n b)5(\n b{{6}}\n b(-7-)\n -)8(-",
    {
      "plain a",
      "  rect 1",
      "  round 2",
      "  circle 3",
      "  round 4",
      "  round 5",
      "  hexagon 6",
      "  plain 7-",
      "  plain 8",
    },
  },
  { "shapes without an id", "mindmap\n((a))\n [b]\n  {{c}}", { "circle a", "  rect b", "    hexagon c" } },
  { "ids with spaces and marks", 'mindmap\nan id: 1 [a]\n b]c, "d"!', { "rect a", '  plain b]c, "d"!' } },
  { "a shape closed by the mark of another", "mindmap\na(b(\n c[d)", { "round b", "  rect d" } },
  { "quoted texts", 'mindmap\na["b (c) [d]"]\n ("e" )', { "rect b (c) [d]", "  round e" } },
  { "breaks and entity codes", "mindmap\na[b<br>c<br/>#quot;d#quot;]\n e<BR />f", { 'rect b|c|"d"', "  plain e|f" } },
  {
    "texts of several lines",
    'mindmap\na(\n  b\n  c\n)\n d["e\n\n f"]\n  g',
    { "round b|c", "  rect e||f", "    plain g" },
  },
  { "wide spaces", "mindmap\na\n\227\128\128b\n\227\128\128\227\128\128c", { "plain a", "  plain b", "    plain c" } },
  { "lines that end with CR LF", "mindmap\r\n a\r\n  [b\r\n c]\r\n   d\r", { "plain a", "  rect b|c", "    plain d" } },
  {
    "HTML tags with attributes",
    'mindmap\na["<i class="x y">b</i>"]\n ["`*<i class="x">c</i>*`"]',
    { "rect <i class='x y'>b</i>", "  rect <i class='x'>c</i>" },
  },
  { "an HTML tag of two lines", 'mindmap\n["<i\n class="x">b</i>"]', { "rect <i|class='x'>b</i>" } },
  { "wide spaces after a shape", "mindmap\n[a]\227\128\128\n b", { "rect a", "  plain b" } },
  { "a quoted `%%`", 'mindmap\n["50 %% more"]\n 50 %% more', { "rect 50 %% more", "  plain 50" } },
  { "a quoted `%%` over two lines", 'mindmap\na["Now\n 50 %% off"] %% b', { "rect Now|50 %% off" } },
  { "a `%%` in brackets over lines", "mindmap\na[Now\n 50 %% off\n end] %% b", { "rect Now|50 %% off|end" } },
  {
    "a `%%` in brackets of any shape",
    "mindmap\na\n b(5 %% 1)\n b((5 %% 2))\n b))5 %% 3((\n b)5 %% 4(\n b{{5 %% 5}}\n b(-5 %% 6-)\n -)5 %% 7(-",
    {
      "plain a",
      "  round 5 %% 1",
      "  circle 5 %% 2",
      "  round 5 %% 3",
      "  round 5 %% 4",
      "  hexagon 5 %% 5",
      "  plain 5 %% 6-",
      "  plain 5 %% 7",
    },
  },
  {
    "lines of a text like accessibility texts, but no comment",
    "mindmap\na[b\naccTitle: c\n%% d ]\n accDescr: e]",
    { "rect b|accTitle: c|accDescr: e" },
  },
  { "a `%%` in a markdown string", 'mindmap\n["`a\n5 %% **b**`"]', { "rect a|5 %% b" } },
  { "a `%%` after a tag", 'mindmap ["<b class="x">a\n5 %% b"]', { "rect <b class='x'>a|5 %% b" } },
  { "a comment after a link", 'mindmap\na\nclick a "/x(y"\n b %% c\n d[e]', { "plain a", "  plain b", "  rect e" } },
  {
    "a comment below a click that is no node",
    'mindmap\n root\n click a f "See (a"\n  b %% c\n  click d f "(e\n5 %% f)',
    { "plain root", "  plain b", "  round e|5 %% f" },
  },
  {
    "a comment below a click, with a root like the keyword",
    'mindmap\n    mindmap tools\n  click a f "See (a"\n     b %% c)',
    { "plain mindmap tools", "  plain b" },
  },
  { "a comment after a quoted text", 'mindmap\na["b" %% c\n]\n d["e\n5 %% f"]', { "rect b", "  rect e|5 %% f" } },
  { "a comment line in a text", "mindmap\na[x\n%% c\n y]", { "rect x|y" } },
  { "a comment line in a quoted text", 'mindmap\na["x\n%% c\n y"]', { "rect x|y" } },
  { "a comment line in a markdown string", 'mindmap\na["`x\n%% c\n **y**`"]', { "rect x|y" } },
  { "comment lines in a row", "mindmap\na[x\n%% c\n  %% d\n%%\ny]", { "rect x|y" } },
  { "blank lines above comment lines", "mindmap\na[x\n\n \194\160\n%% c\n\n%% d\ny]", { "rect x|y" } },
  { "a blank line below a comment line", "mindmap\na[x\n\n%% c\n\ny]", { "rect x||y" } },
  { "blank lines without a comment", "mindmap\na[x\n\n\ny]", { "rect x|||y" } },
  { "a directive of several lines in a line", "mindmap\na[x %%{init:\n{}\n}%% z]", { "rect x z" } },
  { "a directive of one line alone on it", "mindmap\na[x\n%%{init: {}}%%\ny]", { "rect x||y" } },
  { "a directive alone on its lines", "mindmap\na[x\n%%{init:\n{}\n}%%\ny]", { "rect x||y" } },
  { "a directive alone on its lines, quoted", 'mindmap\na["x\n%%{init:\n{}\n}%%\ny"]', { "rect x||y" } },
  { "a comment below a directive", "mindmap\na[x\n%%{init:\n{}}%%\n%% c\ny]", { "rect x|y" } },
  { "a comment after a directive", "mindmap\na[x\n%%{init:\n{}}%% %% c\ny]", { "rect x|y" } },
  { "comments in two texts", "mindmap\na[x\n%% c\ny]\n b[x\n\n%% c\ny]", { "rect x|y", "  rect x|y" } },
  { "a blank text", "mindmap\na\n b[ ]", { "plain a", "  rect " } },
  {
    "markdown strings",
    'mindmap\na["`**b** _c_ *d* __e__ ***f*** **g *h***`"]\n b["`2 * 3 snake_case_x \\*y\\* **z*`"]',
    { "rect b c d e f g h", "  rect 2 * 3 snake_case_x *y* *z" },
  },
  { "a markdown string of several lines", 'mindmap\n["`**a\n  b**<br>c`"]', { "rect a|b|c" } },
  { "marks in other texts", "mindmap\n**a**\n [*b*]", { "plain **a**", "  rect *b*" } },
  {
    "a markdown string, wrapped at 40 cells",
    'mindmap\n["`' .. ("word "):rep(9) .. '`"]',
    { "rect " .. ("word "):rep(7) .. "word|word" },
  },
  { "other texts, not wrapped", "mindmap\n[" .. ("word "):rep(9) .. "]", { "rect " .. ("word "):rep(8) .. "word" } },
}

for _, case in ipairs(TREES) do
  T["the parser"]["reads " .. case[1]] = function()
    eq(outline(case[2]), case[3])
  end
end

-- Styling that is ignored: lines between the root and its child.
local IGNORED = {
  "    ::icon(fa fa-book)",
  "::ICON(mdi:fire)",
  "    ::icon()",
  "    ::icon(a)\227\128\128\194\160 ",
  '    click a "#top" _self',
  "    ::icon(a) :::b c",
  "    :::urgent large",
  ":::a",
  "    :::",
  "    classDef a fill:#f96,stroke: #333",
  "  style a stroke-width:4px",
  "linkStyle 0 stroke:red",
  '    click a "https://example.com" "tip"',
  '  click a href "https://example.com" _blank',
  "  click a call open()",
  "  class a,b urgent; ",
  "    classDef big width:100px",
  "    classDef hidden display:none",
  '  click a open "tip"',
  '  click a "tip"',
  "  click a open",
}

for _, line in ipairs(IGNORED) do
  T["the parser"]["ignores `" .. line .. "`"] = function()
    eq(outline("mindmap\n  a\n" .. line .. "\n    b"), { "plain a", "  plain b" })
  end
end

T["the parser"]["ignores icons and classes after a shape"] = function()
  eq(outline("mindmap\n[a]:::b\n (c) ::icon(d)"), { "rect a", "  round c" })
end

T["the parser"]["takes text that only looks like styling for a node"] = function()
  local texts = {
    "style guide",
    "style guide rules: keep it short",
    "class A shares",
    "click the button",
    'click Save "twice"',
    'click the "yes/no" button',
    "classDef",
    "Status:::done",
    ":x",
  }
  local expected = vim.tbl_map(function(text)
    return "  plain " .. text
  end, texts)
  eq(outline("mindmap\nstyle\n " .. table.concat(texts, "\n ")), vim.list_extend({ "plain style" }, expected))
end

-- { body, message }: all of the kind `syntax`.
local ERRORS = {
  { "", "the diagram has no nodes" },
  { "\n%% a", "the diagram has no nodes" },
  { "  root\n    a\n  other", 'line 4: "other" is a second root' },
  { "    root\n  other[a<br>b]", 'line 3: "a b" is a second root' },
  { "::icon(a)\nroot", "line 2: an icon or a class without a node before it" },
  { ":::a\nroot", "line 2: an icon or a class without a node before it" },
  { "a\n ::icon(b", 'line 3: cannot parse "::icon(b"' },
  { "a\n b[c", "line 3: the shape of a node is not closed" },
  { 'a\n b["c]\n d', "line 3: a quoted text is not closed" },
  { 'a %% b\n c["d\n 5 %% e\n%% f', "line 3: a quoted text is not closed" },
  { "a[b\n5 %% c]\n%% d\n e} %% f", 'line 5: cannot parse "e}"' },
  -- What a text leaves out counts.
  { "a[b\n\n%% c\n%% d\ne]\n f[g", "line 7: the shape of a node is not closed" },
  { "a[b\n%%{c\nd\n}%%\ne]\n f[g", "line 7: the shape of a node is not closed" },
  { "a[b %%{c\nd\n}%% e]\n f[g", "line 5: the shape of a node is not closed" },
  { 'a\n b["`c"]', "line 3: a markdown string is not closed" },
  { "a\n b{c}", 'line 3: cannot parse "b{c}"' },
  { "a\n b{c}  \r", 'line 3: cannot parse "b{c}"' },
  { "a\n b}", 'line 3: cannot parse "b}"' },
  { "a\n b[]", 'line 3: cannot parse "b[]"' },
  { 'a\n b[""]', 'line 3: cannot parse "b[""]"' },
  { "a\n b[c (d)]", 'line 3: cannot parse "d)]"' },
  { "a\n b[c] d", 'line 3: cannot parse "d"' },
  { "a\n b[c\n d] e", 'line 4: cannot parse "e"' },
  { 'a\n b["c" d]', 'line 3: cannot parse "b["c" d]"' },
}

for _, case in ipairs(ERRORS) do
  T["the parser"]["refuses " .. vim.inspect(case[1])] = function()
    eq({ render("mindmap\n" .. case[1]) }, { nil, { kind = "syntax", message = case[2] } })
  end
end

T["the drawing"] = MiniTest.new_set()

T["the drawing"]["has a branch at the middle of a node of several lines"] = function()
  eq(
    draw("root\n [a<br>b]\n  [c<br>d<br>e]\n f"),
    drawing([[
                ┌───┐
        ┌───┐   │ c │
      ┌─┤ a ├───┤ d │
root ─┤ │ b │   │ e │
      │ └───┘   └───┘
      └─ f
]])
  )
end

T["the drawing"]["keeps texts of several lines apart"] = function()
  eq(
    draw("a\n b\n c<br>d<br>e\n f\n g"),
    drawing([[
   ┌─ b
   │
   │  c
a ─┼─ d
   │  e
   │
   ├─ f
   └─ g
]])
  )
end

T["the drawing"]["has its title above it"] = function()
  eq(render("---\ntitle: T\n---\nmindmap\na\n b").lines, { "   T", "a ─── b" })
end

T["the drawing"]["marks borders, texts and branches"] = function()
  local diagram = assert(render("mindmap\n[a]\n [b]\n c"))
  eq(diagram.lines[3], "│ a ├─┤ └───┘")
  local kinds = {}
  for _, chunk in ipairs(diagram.chunks[2]) do
    if chunk[2] then
      kinds[#kinds + 1] = chunk[1] .. " " .. chunk[2]
    end
  end
  eq(kinds, { "┌───┐ node", "┌─ edge", "┤ node", "b text", "│ node" })
end

-- The rows of a drawing as cells: { char, kind }, by x and y from 1.
local function cells(diagram)
  return vim.tbl_map(function(chunks)
    local row = {}
    for _, chunk in ipairs(chunks) do
      for _, char in ipairs(neovim.chars(chunk[1])) do
        row[#row + 1] = { char, chunk[2] }
      end
    end
    return row
  end, diagram.chunks)
end

-- Where the lines from the left end that go to a node: up and down the line past its siblings, and then to the left.
local function branch_start(grid, x, y)
  local function at(column, row)
    local cell = (grid[row] or {})[column]
    return cell and cell[2] == "edge" and cell[1] or ""
  end
  while ("─"):find(at(x, y), 1, true) and at(x, y) ~= "" do
    x = x - 1
  end
  local from = y
  for _, step in ipairs({ -1, 1 }) do
    local row = from
    while (step < 0 and "└├" or "┌├│"):find(at(x, row), 1, true) and at(x, row) ~= "" do
      row = row + step
    end
    while at(x, row) == "│" or at(x, row) == "├" do
      row = row + step
    end
    if at(x, row) ~= "" and ("┤┼┬┴"):find(at(x, row), 1, true) then
      y = row
    end
  end
  if at(x, y) ~= "" then
    x = x - 1
  end
  while at(x, y) == "─" do
    x = x - 1
  end
  return x, y
end

-- { source of a node, its lines }
local FORMS = {
  { "n%d", 1 },
  { "[n%d]", 1 },
  { "(n%d)", 1 },
  { "((n%d<br>x))", 2 },
  { "{{n%d<br>x<br>x}}", 3 },
  { "n%d<br>x", 2 },
  { "n%d<br>x<br>x", 3 },
}

T["the drawing"]["joins every node to its parent, in a tree of any form"] = function()
  local seed = 7
  local function random(count)
    seed = (seed * 16807) % 2147483647
    return seed % count + 1
  end
  for _ = 1, 300 do
    local lines, parents, heights, path = { "mindmap" }, {}, {}, {}
    local marks = 0
    for index = 1, 2 + random(20) do
      local depth = index == 1 and 1 or 1 + random(math.min(4, #path))
      path = vim.list_slice(path, 1, depth - 1)
      parents[index] = path[depth - 1] or 0
      path[depth] = index
      local form = FORMS[random(#FORMS)]
      heights[index], marks = form[2], marks + form[2] - 1
      lines[#lines + 1] = (" "):rep(depth) .. form[1]:format(index)
    end
    local source = table.concat(lines, "\n")
    local diagram, err = render(source)
    local grid = cells(assert(diagram, err and err.message))
    -- The nodes by the row of their middle: { index, x }.
    local rows, places, found = {}, {}, { 0, 0 }
    for y, row in ipairs(grid) do
      for x, cell in ipairs(row) do
        if cell[1] == "n" then
          local digits = row[x + 1][1] .. (row[x + 2] and row[x + 2][1]:match("%d") or "")
          local index = assert(tonumber(digits))
          local middle = y + math.floor((heights[index] - 1) / 2)
          rows[middle] = rows[middle] or {}
          table.insert(rows[middle], { index, x })
          places[index], found[1] = { x, middle }, found[1] + 1
        elseif cell[1] == "x" then
          found[2] = found[2] + 1
        end
      end
    end
    eq({ source, found }, { source, { #parents, marks } })
    for index, place in ipairs(places) do
      local parent = 0
      if parents[index] ~= 0 then
        -- From the text over the border and the blank before it to the branch.
        local x, y = place[1], place[2]
        while grid[y][x][2] ~= "edge" do
          x = x - 1
        end
        x, y = branch_start(grid, x, y)
        local nearest = 0
        for _, node in ipairs(rows[y] or {}) do
          if node[2] <= x and node[2] > nearest then
            parent, nearest = node[1], node[2]
          end
        end
      end
      eq({ source, index, parent }, { source, index, parents[index] })
    end
  end
end

T["limits"] = MiniTest.new_set()

T["limits"]["take a long line no longer to read than a short one, for its length"] = function()
  local long = ("a"):rep(200000)
  local blank = (" "):rep(200000)
  local lines = { "style a " .. long, "class a b" .. blank .. "x", "click a " .. long, "::icon(a)" .. blank .. ":::a" }
  for _, line in ipairs(lines) do
    local start = os.clock()
    render("mindmap\na\n" .. line)
    -- Milliseconds; minutes if the time grew with the square of the length.
    eq({ line:sub(1, 8), os.clock() - start < 5 }, { line:sub(1, 8), true })
  end
end

-- { name, source, message }
local LARGE = {
  { "nodes", "mindmap\na" .. ("\n b"):rep(1000), "1001 nodes" },
  { "rows, with the title", "---\ntitle: T\n---\nmindmap\na\n" .. (" [b]\n"):rep(333) .. " c", "1001 rows" },
  { "columns", "mindmap\n" .. ("x"):rep(701), "701 columns" },
  { "columns of the title", "---\ntitle: " .. ("x"):rep(701) .. "\n---\nmindmap\na", "701 columns" },
}

for _, case in ipairs(LARGE) do
  T["limits"]["refuses too many " .. case[1]] = function()
    eq({ render(case[2]) }, { nil, { kind = "too_large", message = ("too large to draw (%s)"):format(case[3]) } })
  end
end

T["limits"]["refuses a tree of any depth"] = function()
  local lines = { "mindmap" }
  for depth = 1, 1000 do
    lines[#lines + 1] = (" "):rep(depth) .. "a"
  end
  eq(
    { render(table.concat(lines, "\n")) },
    { nil, { kind = "too_large", message = "too large to draw (5995 columns)" } }
  )
end

return T
