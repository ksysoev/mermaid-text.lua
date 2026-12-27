-- Wardley maps: what the parser (lua/mermaid_text/wardley.lua) reads, and how a map is laid out
-- (lua/mermaid_text/wardley_layout.lua) in a width. More drawings are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read
local wardley = require("mermaid_text.wardley")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local function parse(source)
  return wardley.parse(assert(read(source, neovim)).lines, neovim)
end

-- The map of `source` in short: a text for each component, link, pipeline, note and annotation, and the title.
local function outline(source)
  local map, err = parse(source)
  assert(map, err and err.message)
  local found = {}
  for _, node in ipairs(map.nodes) do
    local marks = #node.marks > 0 and " (" .. table.concat(node.marks, ",") .. ")" or ""
    local target = node.target and (" > %g"):format(node.target) or ""
    local sign = node.anchor and "#" or ""
    found[#found + 1] = ("%s%s @ %g %g%s%s"):format(sign, node.name, node.visibility, node.evolution, marks, target)
  end
  for _, pipeline in ipairs(map.pipelines) do
    local names = {}
    for index, node in ipairs(pipeline.nodes) do
      names[index] = node.name
    end
    found[#found + 1] = ("%s{%s}"):format(pipeline.parent.name, table.concat(names, ","))
  end
  for _, link in ipairs(map.links) do
    local line = (link.tail and "<" or "") .. (link.dotted and ".." or "--") .. (link.head and ">" or "")
    found[#found + 1] = ("%s %s %s%s"):format(
      link.from.name,
      line,
      link.to.name,
      link.label and "; " .. link.label or ""
    )
  end
  for _, note in ipairs(map.notes) do
    found[#found + 1] = ('"%s" @ %g %g'):format(note.text, note.visibility, note.evolution)
  end
  for _, note in ipairs(map.annotations) do
    found[#found + 1] = ("%s: %s @ %g %g"):format(note.number, note.text, note.visibility, note.evolution)
  end
  return found, map.title
end

local function draw(source, width, limits)
  local diagram, err = mermaid.render(source, { measure = neovim, width = width, limits = limits })
  return diagram and diagram.lines, err
end

-- The cells of a drawing by row and column, both from 1.
local function cells_of(lines)
  local rows = {}
  for y, line in ipairs(lines) do
    rows[y] = {}
    for _, char in ipairs(neovim.chars(line)) do
      for _ = 1, neovim.width(char) do
        table.insert(rows[y], char)
      end
    end
  end
  return rows
end

-- The sides that a line glyph goes to: up, down, left and right.
local ARMS = {
  ["│"] = "ud",
  ["─"] = "lr",
  ["┆"] = "ud",
  ["┄"] = "lr",
  ["┌"] = "dr",
  ["┐"] = "dl",
  ["└"] = "ur",
  ["┘"] = "ul",
}
local STEPS = { u = { 0, -1, "d" }, d = { 0, 1, "u" }, l = { -1, 0, "r" }, r = { 1, 0, "l" } }
local HEADS = { ["▲"] = "u", ["▼"] = "d", ["◄"] = "l", ["►"] = "r" }

-- The pairs that the lines of a drawing join, as a reader follows them: a line goes straight on where it is
-- interrupted by another one. Each component is one letter with its mark, `● A` or `A ●`, or a number of the list.
local function joined(lines)
  local rows = cells_of(lines)
  local owners, numbers = {}, {}
  for _, line in ipairs(lines) do
    local number, name = line:match("^(%d+)%s+(%a+) %[")
    if number then
      numbers[number] = name
    end
  end
  local function own(x, y, name)
    owners[y * 1000 + x] = name
  end
  local bottom = 1
  for y, row in ipairs(rows) do
    if row[1] == "└" then
      bottom = y
    end
  end
  for y = 1, bottom do
    local row = rows[y]
    for x, char in ipairs(row) do
      if char == "●" then
        local right, left = row[x + 1], row[x - 1]
        local digits, from, to = "", x, x
        if right:match("%d") then
          while row[to + 1]:match("%d") do
            to = to + 1
            digits = digits .. row[to]
          end
        elseif left:match("%d") then
          while row[from - 1]:match("%d") do
            from = from - 1
            digits = row[from] .. digits
          end
        end
        local name = numbers[digits]
        if digits == "" then
          if right == " " and row[x + 2]:match("%a") then
            name, to = row[x + 2], x + 2
          elseif left == " " and row[x - 2]:match("%a") then
            name, from = row[x - 2], x - 2
          end
        end
        assert(name, "a component without a name: " .. table.concat(row))
        for column = from, to do
          own(column, y, name)
        end
      end
    end
  end
  local pairs_found = {}
  for key, name in pairs(owners) do
    local start_x, start_y = key % 1000, math.floor(key / 1000)
    for way, step in pairs(STEPS) do
      local x, y, going = start_x + step[1], start_y + step[2], way
      local first = rows[y][x]
      if not owners[y * 1000 + x] and ((ARMS[first] or ""):find(step[3]) or HEADS[first] == step[3]) then
        for _ = 1, 10000 do
          local glyph = rows[y][x]
          local arms = ARMS[glyph]
          local back = STEPS[going][3]
          if arms and arms:find(back) then
            going = arms:gsub(back, "")
          end
          x, y = x + STEPS[going][1], y + STEPS[going][2]
          local other = owners[y * 1000 + x]
          if other then
            table.insert(pairs_found, name < other and name .. other or other .. name)
            break
          end
          -- A line does not leave the frame.
          if x <= 1 or y >= bottom then
            break
          end
        end
      end
    end
  end
  table.sort(pairs_found)
  -- Each line was followed from both ends.
  local once = {}
  for index = 1, #pairs_found, 2 do
    eq(pairs_found[index], pairs_found[index + 1])
    once[#once + 1] = pairs_found[index]
  end
  return once
end

T["reads"] = MiniTest.new_set()

-- { name, lines after the keyword, outline, title }
local READS = {
  { "a map without anything", {}, {} },
  {
    "components and anchors, the anchors first",
    { "component Cup of Tea [0.79, 0.61]", "anchor User [0.9, 0.5]", 'component "Tea & <br>Milk" [0.1, 1.0]' },
    { "#User @ 0.9 0.5", "Cup of Tea @ 0.79 0.61", "Tea & Milk @ 0.1 1" },
  },
  {
    "coordinates over 1 as percentages, and whole numbers",
    { "component A [50.0, 1]", "component B [0, 1.5]" },
    { "A @ 0.5 1", "B @ 0 0.015" },
  },
  {
    "names with signs, and those that start as a keyword does",
    { "component real-time (R&D) [0.1, 0.2]", "component notebook [0.1, 0.2]", "real-time (R&D)-->notebook" },
    { "real-time (R&D) @ 0.1 0.2", "notebook @ 0.1 0.2", "real-time (R&D) -- notebook" },
  },
  {
    "decorators and the offset of a label, in any order",
    {
      "component A [0.1, 0.2] label [-50, 10] (build)",
      "component B [0.1, 0.2] (buy) (inertia)",
      "component C [0.1, 0.2] inertia label [1, 2]",
      "component D [0.1, 0.2] ( market )",
      "component E [0.1, 0.2] (outsource)",
    },
    {
      "A @ 0.1 0.2 (build)",
      "B @ 0.1 0.2 (buy,inertia)",
      "C @ 0.1 0.2 (inertia)",
      "D @ 0.1 0.2 (market)",
      "E @ 0.1 0.2 (outsource)",
    },
  },
  {
    "a component that is there again: the last one says all of it",
    { "component A [0.1, 0.2] (buy)", "component A [0.3, 0.4]" },
    { "A @ 0.3 0.4" },
  },
  {
    "links of every kind",
    {
      "component A [0.1, 0.2]",
      "component B [0.3, 0.4]",
      "A -> B; 1",
      "A-->B; 2",
      "A > B; 3",
      "A -.-> B",
      "A +> B",
      "A +< B",
      "A +<> B",
      "A +'x'> B",
      "A +'x'< B; y",
      "A +'x'<> B",
      "A -> B +<; 4",
      "A +> -> B; 5",
      '"A" "B"; 6',
      "A -> B ;  a label %% comment",
      "A -> B;",
      "A +'z'> B +<",
    },
    {
      "A @ 0.1 0.2",
      "B @ 0.3 0.4",
      "A -- B; 1",
      "A -- B; 2",
      "A -- B; 3",
      "A .. B",
      "A --> B",
      "A <-- B",
      "A <--> B",
      "A --> B; x",
      "A <-- B; x",
      "A <--> B; x",
      "A <-- B; 4",
      "A --> B; 5",
      "A -- B; 6",
      "A -- B; a label",
      "A -- B",
      "A <-- B; z",
    },
  },
  {
    "a link written twice alike once",
    { "component A [0.1, 0.2]", "component B [0.3, 0.4]", "A -> B", "A --> B", "B -> A" },
    { "A @ 0.1 0.2", "B @ 0.3 0.4", "A -- B", "B -- A" },
  },
  {
    "links and movements of what is not there, and of a component to itself: left out, as in Mermaid",
    { "component A [0.1, 0.2]", "A -> B", "B -> C", "A -> A", "evolve B 0.3" },
    { "A @ 0.1 0.2" },
  },
  {
    "movements: the last one counts",
    { "evolve A 0.3", "component A [0.1, 0.2]", "evolve A 0.4" },
    { "A @ 0.1 0.2 > 0.4" },
  },
  {
    "a pipeline, whose components are named alone or with it",
    {
      "component A [0.1, 0.2]",
      "pipeline A { %% comment",
      "  component B [0.3] label [1, 2]",
      "",
      '  component "C d" [0.4]',
      "}",
      "B -> A",
      "A_C d -> B",
      "evolve A_B 0.5",
      "evolve B 0.6",
    },
    { "A @ 0.1 0.2", "B @ 0.1 0.3 > 0.5", "C d @ 0.1 0.4", "A{B,C d}", "B -- A", "C d -- B" },
  },
  {
    "a second pipeline of a component, which replaces the first",
    { "component A [0.1, 0.2]", "pipeline A {", "component B [0.3]", "}", "pipeline A {", "component C [0.4]", "}" },
    { "A @ 0.1 0.2", "B @ 0.1 0.3", "C @ 0.1 0.4", "A{C}" },
  },
  {
    "a label of a flow over two lines",
    { "component A [0.1, 0.2]", "component B [0.3, 0.4]", "A +'a", "b'> B" },
    { "A @ 0.1 0.2", "B @ 0.3 0.4", "A --> B; a b" },
  },
  {
    "notes and annotations",
    { 'note "a %% b" [0.1, 0.2]', "note 'c\nd' [0.3, 0.4]", "annotations [0.1, 1]", 'annotation 12,[1, 0.5] "e"' },
    { '"a %% b" @ 0.1 0.2', '"c d" @ 0.3 0.4', "12: e @ 1 0.5" },
  },
  { "the last title", { "title A", "title B: #quot;c#quot; %% d" }, {}, 'B: "c"' },
  { "no title after an empty one", { "title A", "title" }, {} },
  {
    "nothing in comments, directives and texts for screen readers",
    { "%% a", "%%{init: {}}%%", "accTitle: a", "accDescr {", "component B [0.1, 0.2]", "}", "accDescr: b" },
    {},
  },
  {
    "nothing in styling",
    {
      "component A:::hot [0.1, 0.2]:::hot ::icon(fa:fa-x)",
      "component B [0.3, 0.4]",
      "A:::hot --> B:::hot",
      "classDef hot fill:#f00,stroke:#000;",
      "class A hot",
      "style A fill:#fff",
      "linkStyle 0 stroke:red",
      'click A href "https://example.com/a -> b" "tip"',
      "link A: x @ https://example.com",
      "links A: {}",
    },
    { "A @ 0.1 0.2", "B @ 0.3 0.4", "A -- B" },
  },
  {
    "components that are named as styling is",
    { "component style guide [0.1, 0.2]", "component link [0.3, 0.4]", "style guide -> link", "link +> style guide" },
    { "style guide @ 0.1 0.2", "link @ 0.3 0.4", "style guide -- link", "link --> style guide" },
  },
}

for _, case in ipairs(READS) do
  T["reads"][case[1]] = function()
    local found, title = outline("wardley\n" .. table.concat(case[2], "\n"))
    eq(found, case[3])
    eq(title, case[4])
  end
end

T["reads"]["its keyword"] = function()
  for _, source in ipairs({ "wardley", "wardley-beta", "%% a\nwardley %% b", "---\ntitle: a\n---\nwardley%% b" }) do
    eq(outline(source), {})
  end
  eq(outline("wardley-beta component A [0.1, 0.2]\r\nwardley -> A\r\n"), { "A @ 0.1 0.2" })
end

T["reads"]["the stages"] = function()
  -- { statement, { name, from, to }[] }
  local cases = {
    {
      "",
      { { "Genesis", 0, 0.25 }, { "Custom Built", 0.25, 0.5 }, { "Product", 0.5, 0.75 }, { "Commodity", 0.75, 1 } },
    },
    { 'evolution A -> "B #amp; b"', { { "A", 0, 0.5 }, { "B & b", 0.5, 1 } } },
    { "evolution A / a -> B@0.2 / b", { { "A / a", 0, 0.5 }, { "B / b", 0.5, 1 } } },
    { "evolution A@0.2->B@0.7->C@3.0", { { "A", 0, 0.2 }, { "B", 0.2, 0.7 }, { "C", 0.7, 1 } } },
    { "evolution A@0.7 -> B@0.2", { { "A", 0, 0.7 }, { "B", 0.7, 0.7 } } },
    { "evolution A -> B\nevolution C -> D", { { "C", 0, 0.5 }, { "D", 0.5, 1 } } },
  }
  for _, case in ipairs(cases) do
    local stages = {}
    for index, stage in ipairs(assert(parse("wardley\n" .. case[1])).stages) do
      stages[index] = { stage.name, stage.from, stage.to }
    end
    eq(stages, case[2])
  end
end

T["errors"] = MiniTest.new_set()

-- { lines after the keyword, kind, message }
local ERRORS = {
  { { "", "Tea" }, "syntax", 'line 3: cannot parse "Tea"' },
  { { "component Tea" }, "syntax", 'line 2: cannot parse "component Tea"' },
  { { "component Tea [0.1]" }, "syntax", 'line 2: cannot parse "component Tea [0.1]"' },
  { { "component Tea [0.1, 0.2" }, "syntax", 'line 2: cannot parse "component Tea [0.1, …"' },
  { { "component Tea [0.1, 0.2] (x)" }, "syntax", 'line 2: cannot parse "component Tea [0.1, …"' },
  { { "component Tea [0.1, 0.2] x" }, "syntax", 'line 2: cannot parse "component Tea [0.1, …"' },
  { { "component Té [0.1, 0.2]" }, "syntax", 'line 2: cannot parse "component Té [0.1, 0…"' },
  { { "component [0.1, 0.2]" }, "syntax", 'line 2: cannot parse "component [0.1, 0.2]"' },
  { { "anchor A [0.1, 0.2] (buy)" }, "syntax", 'line 2: cannot parse "anchor A [0.1, 0.2] …"' },
  {
    { "component Tea [0.1, 101]" },
    "syntax",
    "line 2: a coordinate must be from 0 to 1, or a percentage up to 100, not 101",
  },
  {
    { "component Tea [-0.1, 0.2]" },
    "syntax",
    "line 2: a coordinate must be from 0 to 1, or a percentage up to 100, not -0.1",
  },
  { { "A -> " }, "syntax", 'line 2: cannot parse "A ->"' },
  { { "A -> B -> C" }, "syntax", 'line 2: cannot parse "A -> B -> C"' },
  { { "A -.- (0.1, 0.2)" }, "syntax", 'line 2: cannot parse "A -.- (0.1, 0.2)"' },
  { { "evolve A" }, "syntax", 'line 2: cannot parse "evolve A"' },
  { { "evolution A" }, "syntax", 'line 2: cannot parse "evolution A"' },
  { { "evolution A -> " }, "syntax", 'line 2: cannot parse "evolution A ->"' },
  { { "size [1.0]" }, "syntax", 'line 2: cannot parse "size [1.0]"' },
  { { "note a [0.1, 0.2]" }, "syntax", 'line 2: cannot parse "note a [0.1, 0.2]"' },
  { { 'annotation [0.1, 0.2] "a"' }, "syntax", 'line 2: cannot parse "annotation [0.1, 0.2…"' },
  { { "component A [0.1, 0.2]", "pipeline A {", "}" }, "syntax", 'line 4: cannot parse "}"' },
  { { "component A [0.1, 0.2]", "pipeline A {", "component B [0.1]" }, "syntax", "line 3: the pipeline is not closed" },
  {
    { "component A [0.1, 0.2]", "pipeline A {", "component B [0.1, 0.2]", "}" },
    "syntax",
    'line 4: cannot parse "component B [0.1, 0.…"',
  },
  {
    { "component A [0.1, 0.2]", "pipeline A {", "component B [0.1] (buy)", "}" },
    "syntax",
    'line 4: cannot parse "component B [0.1] (b…"',
  },
  { { "pipeline A {", "component B [0.1]", "}" }, "syntax", "line 2: the pipeline is of no component" },
  { { "accDescr {", "a" }, "syntax", "line 2: `accDescr` is not closed" },
  { { "accelerator A [0.1, 0.2]" }, "unsupported", "line 2: accelerators are not supported yet" },
  { { "", 'deaccelerator "A" [0.1, 0.2]' }, "unsupported", "line 3: deaccelerators are not supported yet" },
  { { "---", "a: b", "---" }, "unsupported", "line 2: blocks of YAML in a diagram are not supported yet" },
}

for _, case in ipairs(ERRORS) do
  T["errors"][table.concat(case[1], "/")] = function()
    local lines, err = draw("wardley\n" .. table.concat(case[1], "\n"))
    eq(lines, nil)
    eq(err, { kind = case[2], message = case[3] })
  end
end

T["draws"] = MiniTest.new_set()

-- The tea shop of Mermaid's documentation, with a letter for each name.
local TEA_SHOP = {
  "wardley",
  "anchor B [0.95, 0.63]",
  "component C [0.79, 0.61]",
  "component T [0.63, 0.81]",
  "component H [0.52, 0.80]",
  "component K [0.43, 0.35]",
  "component P [0.10, 0.70]",
}

-- Where each component of one letter is.
local function places(lines)
  local found = {}
  for y, row in ipairs(cells_of(lines)) do
    for x, char in ipairs(row) do
      if char == "●" or char == "■" then
        local name = (row[x + 2] or ""):match("^%a$") or (row[x - 2] or ""):match("^%a$")
        found[name] = { x = x, y = y }
      end
    end
  end
  return found
end

T["draws"]["the components in their order along both axes, in every width"] = function()
  for width = 40, 140, 5 do
    local found = places(assert(draw(table.concat(TEA_SHOP, "\n"), width)))
    local by_x, by_y = {}, {}
    for name in pairs(found) do
      by_x[#by_x + 1], by_y[#by_y + 1] = name, name
    end
    table.sort(by_y, function(a, b)
      return found[a].y < found[b].y
    end)
    eq(table.concat(by_y), "BCTHKP")
    for index, name in ipairs({ "K", "C", "B", "P", "H", "T" }) do
      local after = ({ "K", "C", "B", "P", "H", "T" })[index + 1]
      if after then
        eq(found[name].x <= found[after].x, true)
      end
    end
    eq(found.K.x < found.C.x and found.B.x < found.P.x and found.P.x < found.H.x, true)
  end
end

T["draws"]["lines between the right components"] = function()
  local source = table.concat(TEA_SHOP, "\n"):gsub("anchor", "component")
  source = source .. "\nB -> C\nC -> T\nC -> H\nH -> K\nK -> P"
  for width = 40, 140, 5 do
    eq(joined(assert(draw(source, width))), { "BC", "CH", "CT", "HK", "KP" })
  end
end

T["draws"]["every link of a crowded map, as a line that leads to the right component or in the list"] = function()
  -- A generator of its own: the numbers of math.random differ between the interpreters.
  local seed = 7
  local function random(most)
    seed = (seed * 16807) % 2147483647
    return seed % most
  end
  local lined = 0
  for _ = 1, 60 do
    local lines, expected, used = { "wardley" }, {}, {}
    local count = 4 + random(12)
    for index = 1, count do
      -- Not on the cell of another one: the list would have the links there twice.
      local x, y
      repeat
        x, y = random(20), random(20)
      until not used[x * 20 + y]
      used[x * 20 + y] = true
      lines[#lines + 1] = ("component %s [%.3f, %.3f]"):format(string.char(64 + index), y / 20, x / 20)
    end
    for _ = 1, count + random(count) do
      local from, to = 65 + random(count), 65 + random(count)
      -- One that is there again is drawn once.
      if from ~= to and not used[from .. " " .. to] then
        used[from .. " " .. to] = true
        lines[#lines + 1] = ("%c -> %c"):format(from, to)
        expected[#expected + 1] = string.char(math.min(from, to), math.max(from, to))
      end
    end
    local drawing = assert(draw(table.concat(lines, "\n"), 60 + random(40)))
    local found = joined(drawing)
    lined = lined + #found
    for _, line in ipairs(drawing) do
      local from, to = line:match("^(%u) %-> (%u)$")
      if from then
        found[#found + 1] = from < to and from .. to or to .. from
      end
    end
    table.sort(found)
    table.sort(expected)
    eq(found, expected)
  end
  -- Most of them are lines.
  eq(lined > 600, true)
end

T["draws"]["a map no wider than the width, whatever is on it"] = function()
  local source = table.concat({
    "wardley",
    "title " .. ("long "):rep(40),
    "anchor " .. ("Name "):rep(30) .. "[1.0, 1.0]",
    "component A [0.0, 0.0] (build) (inertia)",
    "component 'かな' [0.5, 0.97]",
    "component B [0.5, 0.98]",
    "pipeline B {",
    "component a [0.0]",
    "component b with a long name [1.0]",
    "}",
    "evolution " .. ("Word"):rep(20) .. " -> B",
    'note "' .. ("wide "):rep(60) .. '" [0.0, 1.0]',
    'annotation 1234567,[0.0, 1.0] "' .. ("x"):rep(200) .. '"',
    "A -> B; " .. ("label "):rep(30),
  }, "\n")
  for width = 40, 120 do
    for _, line in ipairs(assert(draw(source, width))) do
      eq(neovim.width(line) <= width, true)
    end
  end
end

T["draws"]["nothing in a width that is too small"] = function()
  local lines, err = draw("wardley", 39)
  eq(lines, nil)
  eq(err, { kind = "too_large", message = "too large to draw (needs a width of 40)" })
  eq(draw("wardley", 40) ~= nil, true)
end

-- The rows of a drawing with `text` in them.
local function rows_with(lines, text)
  return vim.tbl_filter(function(line)
    return line:find(text, 1, true) ~= nil
  end, lines)
end

T["draws"]["numbers for the names that would overlap"] = function()
  local lines = assert(draw("wardley\ncomponent First one [0.5, 0.5]\ncomponent Second one [0.5, 0.55] (buy)", 60))
  eq(#rows_with(lines, "First one ●"), 1)
  eq(#rows_with(lines, "● Second one (buy)"), 1)
  lines = assert(
    draw("wardley\ncomponent One [0.5, 0.5]\ncomponent Two [0.5, 0.55]\ncomponent Three [0.5, 0.6]\nOne -> Three", 60)
  )
  eq(#rows_with(lines, "One ●"), 1)
  eq(lines[#lines], "1  Two [0.5, 0.55]")
end

T["draws"]["components on one cell under one number, and their links in the list too"] = function()
  local source = "wardley\ncomponent A [0.5, 0.5]\ncomponent B [0.5, 0.5]\ncomponent C [0.1, 0.1]\nA -> C\nB -> A"
  local lines = assert(draw(source, 60))
  eq({ unpack(lines, #lines - 3) }, { "1  A [0.5, 0.5]", "   B [0.5, 0.5]", "A -> C", "B -> A" })
end

T["draws"]["an arrow to where a component goes, both ways"] = function()
  local lines = assert(draw("wardley\ncomponent A [0.5, 0.5]\nevolve A 0.6\ncomponent B [0.2, 0.5]\nevolve B 0.4", 60))
  eq(#rows_with(lines, "A ●┄┄┄┄►"), 1)
  eq(#rows_with(lines, "◄┄┄┄┄┄● B"), 1)
  -- One that is too short is told.
  lines = assert(draw("wardley\ncomponent A [0.5, 0.5]\nevolve A 0.501", 60))
  eq(lines[#lines], "A evolves to 0.5")
end

T["draws"]["an arrow that does not point to another component"] = function()
  local source = "wardley\ncomponent Web [0.5, 0.30]\ncomponent App [0.5, 0.62]\nevolve Web %s"
  for _, target in ipairs({ "0.60", "0.61", "0.62" }) do
    eq(#rows_with(assert(draw(source:format(target), 80)), "► ● App"), 1)
  end
  local lines = assert(draw(source:format("0.63"), 80))
  eq(lines[#lines], "Web evolves to 0.63")
end

T["draws"]["a number only when it is on the map"] = function()
  local source = "wardley\ncomponent Web [0.5, 0.50]\ncomponent App [0.5, 0.515]\ncomponent Api [0.5, 0.53]"
  local lines = assert(draw(source, 80))
  eq(#rows_with(lines, "Web ●●● Api"), 1)
  eq(lines[#lines], "1  App [0.5, 0.52]")
  eq(#rows_with(lines, "1 "), 2)
  -- With components above and below it too, there is no room for one.
  source = source .. "\ncomponent X [0.53, 0.515]\ncomponent Y [0.46, 0.515]"
  lines = assert(draw(source, 80))
  eq(lines[#lines], "●  App [0.5, 0.52]")
end

T["draws"]["no arrow between two components that are too close"] = function()
  local source = "wardley\ncomponent Web [0.5, 0.2]\ncomponent App [0.5, 0.60]\ncomponent Api [0.5, 0.625]"
  local lines = assert(draw(source .. "\nevolve Web 0.615", 80))
  eq(#rows_with(lines, "┄"), 0)
  eq(lines[#lines], "Web evolves to 0.61")
end

T["draws"]["a number apart from the names and the other marks"] = function()
  local source = "wardley\ncomponent Server [0.53, 0.40]\ncomponent Web [0.5, 0.50]\ncomponent App [0.5, 0.515]"
  local lines = assert(draw(source .. "\ncomponent Api [0.5, 0.53]", 80))
  eq(#rows_with(lines, "● Server 1"), 0)
  source = "wardley\ncomponent Server [0.5, 0.40]\ncomponent Web [0.5, 0.53]\ncomponent App [0.5, 0.544]"
  lines = assert(draw(source .. "\ncomponent Api [0.5, 0.557]", 80))
  eq(#rows_with(lines, "● Server ●●● Api") + #rows_with(lines, "● Server  ●●● Api"), 1)
  -- One of two digits has no room over two marks.
  local many = { "wardley" }
  for index = 1, 9 do
    many[#many + 1] = ("component a%d [0.%d, 0.%d]\ncomponent b%d [0.%d, 0.%d]"):format(
      index,
      index,
      index,
      index,
      index,
      index
    )
  end
  for index, evolution in ipairs({ "0.70", "0.713", "0.726", "0.739" }) do
    many[#many + 1] = ("component c%d [0.33, %s]"):format(index, evolution)
  end
  lines = assert(draw(table.concat(many, "\n"), 80))
  eq({ lines[#lines - 1], lines[#lines] }, { "●  c2 [0.33, 0.71]", "●  c3 [0.33, 0.73]" })
end

T["draws"]["the title of the box of a component that goes to the right"] = function()
  for _, evolution in ipairs({ "0.0", "0.05" }) do
    local source = "wardley\ncomponent Kettle [0.6, 0.4]\npipeline Kettle {\ncomponent Campfire [%s]\n}"
    local lines = assert(draw(source:format(evolution) .. "\nevolve Kettle_Campfire 0.5", 80))
    eq(#rows_with(lines, "┌─ Kettle ─"), 1)
  end
end

T["draws"]["the links in the list with their kinds and pipelines"] = function()
  local lines = assert(draw(
    table.concat({
      "wardley",
      "component A [0.5, 0.5]",
      "component B [0.5, 0.5]",
      "component P [0.2, 0.5]",
      "pipeline P {",
      "component A [0.5]",
      "}",
      "A +> B",
      "A -.-> B",
      "A +<> B",
      "P_A -> B",
    }, "\n"),
    80
  ))
  eq({ unpack(lines, #lines - 3) }, { "A +> B", "A -.-> B", "A +<> B", "P_A -> B" })
end

T["draws"]["the components of a pipeline that another one replaced, without a box"] = function()
  local pipeline = "\npipeline K {\ncomponent %s\n}"
  local source = "wardley\ncomponent K [0.6, 0.5]" .. pipeline:format("G [0.3]") .. pipeline:format("E [0.7]")
  local found = places(assert(draw(source, 80)))
  eq({ found.G.y, found.E.y }, { found.K.y, found.K.y + 3 })
end

T["draws"]["pipelines at any place, each with its components in its box"] = function()
  for _, visibility in ipairs({ "0.0", "0.02", "0.5", "0.98", "1.0" }) do
    local source = table.concat({
      "wardley",
      ("component P [%s, 0.5]"):format(visibility),
      "component Q [0.5, 0.1]",
      "component R [0.51, 0.3]",
      "component S [0.49, 0.4]",
      "pipeline P {",
      "component A [0.0]",
      "component B [0.5]",
      "component C [1.0]",
      "}",
      "pipeline Q {",
      "component D [0.2]",
      "}",
      "evolve Q_D 0.6",
    }, "\n")
    local lines = assert(draw(source, 80))
    -- Between the sides of the box and of the frame.
    local inner = rows_with(lines, "● A")
    eq(#inner, 1)
    eq(inner[1]:find("^││ ● A .*● B .*C ● ││$") ~= nil, true)
    eq(#rows_with(lines, "┌─ P ─"), 1)
    eq(#rows_with(lines, "┌─ Q ─"), 1)
    local found = places(lines)
    eq(found.R.y < found.Q.y and found.Q.y < found.D.y and found.D.y < found.S.y, true)
    eq(found.P.y < found.A.y and found.A.y == found.B.y and found.B.y == found.C.y, true)
  end
end

T["draws"]["the names of the stages under their parts of the axis"] = function()
  local lines = assert(draw("wardley\nevolution One@0.5 -> Two@0.51 -> Three@1.0", 60))
  local names = rows_with(lines, "Three")[1]
  eq(names:find("^%s+One%s+Three%s*$") ~= nil, true)
  eq(lines[#lines], "Stage 2: Two")
end

T["draws"]["the labels of links on their lines, or in the list"] = function()
  local source = "wardley\ncomponent A [0.8, 0.1]\ncomponent B [0.2, 0.8]\nA +'%s'> B"
  local lines = assert(draw(source:format("a label"), 60))
  eq(#rows_with(lines, "a label"), 1)
  eq(#rows_with(lines, "▼") + #rows_with(lines, "►"), 2)
  local long = "a label that is much too long for a line"
  lines = assert(draw(source:format(long), 60))
  eq(lines[#lines], "A +> B: " .. long)
end

T["draws"]["the title of the diagram rather than that of the front matter"] = function()
  local lines = assert(draw("---\ntitle: Front\n---\nwardley\ntitle Own", 60))
  eq(vim.trim(lines[1]), "Own")
  eq(vim.trim(assert(draw("---\ntitle: Front\n---\nwardley", 60))[1]), "Front")
end

return T
