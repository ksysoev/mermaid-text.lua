-- Swimlane diagrams: the lanes of the flowchart parser (lua/mermaid_text/flowchart.lua), the slots of the layout
-- (lua/mermaid_text/layout.lua) and render() of them (lua/mermaid_text/types/swimlane.lua). The rest of the
-- syntax and of the layout is the one of flowcharts, in tests/test_parser.lua and tests/test_layout.lua.

local MiniTest = require("mini.test")

local Graph = require("mermaid_text.graph")
local check = require("tests.check")
local flowchart = require("mermaid_text.flowchart")
local layout = require("mermaid_text.layout")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")

local eq = MiniTest.expect.equality

local DIRECTIONS = { "TB", "BT", "LR", "RL" }

local T = MiniTest.new_set()

-- render() with Neovim's measure.
local function render(source)
  return mermaid.render(source, { measure = neovim })
end

local function parse(source)
  local lines = vim.split(source, "\n", { plain = true })
  return assert(flowchart.parse(lines, neovim, nil, { keywords = { "swimlane" }, lanes = true }))
end

-- What is wrong with the drawing of `graph`, or nil: what check.problem() finds, or lanes that are not bands
-- across the whole diagram, side by side in their order.
local function problem(graph)
  local found = check.problem(graph)
  if found then
    return found
  end
  local canvas, _, frames = layout.draw(graph, neovim)
  assert(canvas and frames, "no drawing")
  local down = graph.direction == "TB" or graph.direction == "BT"
  local start, size, across, breadth = "y", "height", "x", "width"
  if not down then
    start, size, across, breadth = "x", "width", "y", "height"
  end
  local before
  for index, subgraph in ipairs(graph.subgraphs) do
    if not subgraph.parent then
      local frame = frames[index]
      if frame[start] ~= 0 or frame[size] ~= (down and canvas:height() or canvas:width()) then
        return ("the lane %s does not cross the diagram"):format(subgraph.id)
      elseif before and frame[across] < before[across] + before[breadth] then
        return ("the lane %s is not after the one before it"):format(subgraph.id)
      end
      before = frame
    end
  end
  return nil
end

local function expect_good(graph)
  local found = problem(graph)
  if found then
    local canvas = layout.draw(graph, neovim)
    error(found .. "\n" .. (canvas and table.concat(canvas:lines(), "\n") or ""), 0)
  end
end

local function titles(graph)
  return vim.tbl_map(function(subgraph)
    return table.concat(subgraph.title, " ")
  end, graph.subgraphs)
end

T["lanes"] = MiniTest.new_set()

local HANDOFFS = [[
subgraph one [First]
a --> b
end
subgraph two [Second]
c --> d --> e
end
subgraph three [Third]
f --> g
end
a --> f
b -->|over| g
a --> c
g --> c]]

for _, direction in ipairs(DIRECTIONS) do
  T["lanes"]["are bands in source order, drawn " .. direction] = function()
    -- With edges from the first lane to the third, and back over the second.
    local graph = parse("swimlane " .. direction .. "\n" .. HANDOFFS)
    eq(titles(graph), { "First", "Second", "Third" })
    expect_good(graph)
  end

  T["lanes"]["hold frames, self-loops and links to frames, drawn " .. direction] = function()
    expect_good(parse("swimlane " .. direction .. [[

subgraph L1
subgraph inner [A nested box]
a --> b
end
a -->|again| a
c
end
subgraph L2 [A lane with quite a long title]
d
end
d --> inner
inner --> e
subgraph L3
e
end]]))
  end

  T["lanes"]["come before the nodes in none of them, drawn " .. direction] = function()
    local graph =
      parse("swimlane " .. direction .. "\nx --> a --> y -->|z| b\nsubgraph L1\na\nend\nsubgraph L2\nb\nend")
    expect_good(graph)
    local _, boxes, frames = layout.draw(graph, neovim)
    assert(frames, "no frames")
    local down = direction == "TB" or direction == "BT"
    for _, box in ipairs(boxes) do
      if box.id == "x" or box.id == "y" then
        local last = frames[2]
        local place, lanes_end = box.y, last.y + last.height
        if down then
          place, lanes_end = box.x, last.x + last.width
        end
        eq({ box.id, place >= lanes_end }, { box.id, true })
      end
    end
  end
end

T["lanes"]["are top-down without a direction"] = function()
  eq(parse("swimlane\nsubgraph L\na\nend").direction, "TB")
end

T["lanes"]["take a node named in two of them once, in the first"] = function()
  local graph = parse("swimlane\nsubgraph L1\na\nend\nsubgraph L2\na\nb\nend")
  eq(#graph.nodes, 2)
  eq({ graph:subgraph_of("a").id, graph:subgraph_of("b").id }, { "L1", "L2" })
  expect_good(graph)
end

T["lanes"]["are left out without nodes"] = function()
  local cases = {
    -- Its node is the first lane's.
    "swimlane\nsubgraph L1\na\nend\nsubgraph L2\na\nend\nsubgraph L3\nb\nend",
    "swimlane\nsubgraph L1\na\nend\nsubgraph L2\nend\nsubgraph L3\nb\nend",
    "swimlane\nsubgraph L1\na\nend\nsubgraph L2\nsubgraph inner\nend\nend\nsubgraph L3\nb\nend",
  }
  for _, source in ipairs(cases) do
    local graph = parse(source)
    eq(titles(graph), { "L1", "L3" })
    eq(graph:subgraph("L2"), nil)
    expect_good(graph)
  end
end

T["lanes"]["and their nodes may have ids with dashes, dots or several words"] = function()
  for _, id in ipairs({ "my-node", "a.b", "A/b" }) do
    local graph = parse(
      "swimlane\nsubgraph my-lane[First]\n"
        .. id
        .. "-->B\nend\nsubgraph one two[Second]\nc-1\nend\nstyle c-1 fill:#fff"
    )
    eq(titles(graph), { "First", "Second" })
    eq({ graph:subgraph_of(id).id, graph:subgraph_of("c-1").id }, { "my-lane", "one two" })
    eq({ #graph.nodes, #graph.edges, graph.edges[1].from, graph.edges[1].to }, { 3, 1, id, "B" })
    expect_good(graph)
  end
end

T["lanes"]["and their nodes may have ids with other signs or in quotes"] = function()
  for _, id in ipairs({ "a:b", "a::b", "A,B", "A#b", "A%b", "A%%b", "A\\b", "A`b", "A-", "-A", "A&B" }) do
    local graph = parse(
      ('swimlane\nsubgraph "q r"[First]\n%s --> C\nend\nsubgraph x:y [Second]\nD & E --> %s\nend\n'):format(id, id)
        .. ('style %s fill:#fff\nclass %s x\nclick %s "https://a.b"'):format(id, id, id)
    )
    eq(titles(graph), { "First", "Second" })
    eq({ graph:subgraph_of(id).id, graph:subgraph_of("D").id }, { "q r", "x:y" })
    eq({ #graph.nodes, #graph.edges, graph.edges[1].from, graph.edges[1].to }, { 4, 3, id, "C" })
    expect_good(graph)
  end
end

T["lanes"]["are not in the drawing of a flowchart"] = function()
  local lines = vim.split("flowchart LR\n" .. HANDOFFS, "\n", { plain = true })
  eq(assert(flowchart.parse(lines, neovim)).lanes, nil)
end

local LABELS = { { "A longer label" }, { "日本語", "two" }, { "x", "y", "z" } }
local SHAPES = { "rect", "round", "stadium", "subroutine", "cylinder", "circle", "rhombus", "hexagon" }

-- A graph of up to four lanes, some with a frame in them, whose nodes are in a random one or in none.
local function lane_graph(random, direction)
  local graph = Graph.new(direction)
  graph.lanes = true
  local groups = {}
  for index = 1, random(1, 4) do
    local lane = assert(graph:add_subgraph("L" .. index, random(1, 4) == 1 and { "A longer title" } or nil))
    graph:add_node("M" .. index)
    if random(1, 3) == 1 then
      groups[#groups + 1] = assert(graph:add_subgraph("I" .. index, { "inner" }, lane))
      graph:add_member(groups[#groups], "M" .. index)
    else
      graph:add_member(lane, "M" .. index)
    end
    groups[#groups + 1] = lane
  end
  for index = 1, random(0, 8) do
    graph:add_node("N" .. index, LABELS[random(1, 8)], SHAPES[random(1, #SHAPES)])
    local group = random(0, 3 * #groups)
    if group > 0 then
      graph:add_member(groups[(group - 1) % #groups + 1], "N" .. index)
    end
  end
  for _ = 1, random(1, 2 * #graph.nodes) do
    local from, to = graph.nodes[random(1, #graph.nodes)].id, graph.nodes[random(1, #graph.nodes)].id
    graph:add_edge(from, to, {
      line = ({ "normal", "dotted", "thick" })[random(1, 3)],
      head = "arrow",
      tail = random(1, 6) == 1 and "arrow" or nil,
      length = random(1, 4) == 1 and 2 or 1,
      label = random(1, 3) == 1 and { "yes" } or nil,
    })
  end
  return graph
end

for _, direction in ipairs(DIRECTIONS) do
  T["lanes"]["hold the invariants for generated graphs drawn " .. direction] = function()
    local seed = 20261228
    local function random(low, high)
      seed = (seed * 1103515245 + 12345) % 2147483648
      return low + math.floor(seed / 65536) % (high - low + 1)
    end
    for _ = 1, 150 do
      expect_good(lane_graph(random, direction))
    end
  end
end

T["render()"] = MiniTest.new_set()

T["render()"]["draws the keyword and its alias alike"] = function()
  local diagram = assert(render("swimlane LR\nsubgraph L\na --> b\nend"))
  eq(assert(render("swimlane-beta LR\nsubgraph L\na --> b\nend")).lines, diagram.lines)
end

T["render()"]["draws the title above the lanes"] = function()
  local diagram = assert(render("---\ntitle: Orders\n---\nswimlane\nsubgraph L\na\nend"))
  eq(vim.trim(diagram.lines[1]), "Orders")
end

T["render()"]["ignores styling"] = function()
  local plain = "swimlane LR\nsubgraph L [Lane]\na[Text] --> b\nend"
  local styled = [[
swimlane LR
classDef hot fill:#f00,stroke:#900;
subgraph L [Lane]
a[Text]:::hot --> b
end
class b hot
style a fill:#fff
style L fill:#eee
linkStyle 0 stroke:red
click a "https://example.com" "Tip" _blank
click b call back()]]
  eq(assert(render(styled)).lines, assert(render(plain)).lines)
  -- An icon is text, as in a flowchart.
  eq(render("swimlane\nsubgraph L\na[fa:fa-user Clerk]\nend") ~= nil, true)
end

T["render()"]["ignores a class with any character of an id"] = function()
  for _, class in ipairs({ "b:c", "b::c", "c&B", "a,b", "b.c", "b#c", "b-", "-b", "é" }) do
    for _, node in ipairs({ "A", "A[x]" }) do
      local source = "swimlane\nsubgraph L\n%s%s --> D%s\nend"
      local plain = assert(render(source:format(node, "", ""))).lines
      eq(assert(render(source:format(node, ":::" .. class, ""))).lines, plain)
      eq(assert(render(source:format(node, "", ":::" .. class))).lines, plain)
    end
  end
  local graph = parse("swimlane\nsubgraph L\nA:::x & B:::c:x-->D\nend")
  eq({ #graph.nodes, #graph.edges, graph.edges[2].tail }, { 3, 2, "cross" })
end

-- { name, source, kind, message }
local ERRORS = {
  { "a class without a name", "swimlane\nsubgraph L\nA::: --> B\nend", "syntax", 'line 3: cannot parse "::: --> B"' },
  { "two classes", "swimlane\nsubgraph L\nA:::b:::c --> D\nend", "syntax", 'line 3: cannot parse ":::c --> D"' },
  {
    "a link to a lane",
    "swimlane\nsubgraph L1\na\nend\nsubgraph L2\nb\nend\na --> L2",
    "unsupported",
    "line 8: links to or from a lane are not supported yet",
  },
  {
    "a link from an empty lane",
    "swimlane\nsubgraph L1\nend\nL1 --> a",
    "unsupported",
    "line 4: links to or from a lane are not supported yet",
  },
  {
    "an empty subgraph in a lane",
    "swimlane\nsubgraph L\na\nsubgraph inner\nend\nend",
    "unsupported",
    "line 4: a subgraph is empty",
  },
  {
    "a link to a subgraph in a lane without nodes",
    "swimlane\nsubgraph L\nsubgraph inner\nend\nend\na --> inner",
    "unsupported",
    "line 2: a subgraph is empty",
  },
  { "lanes without nodes", "swimlane\nsubgraph L\nend", "unsupported", "the diagram has no nodes" },
  {
    "a direction in a lane",
    "swimlane\nsubgraph L\ndirection LR\na\nend",
    "unsupported",
    "line 3: a direction of its own in a subgraph is not supported yet",
  },
  {
    "a direction in a lane that a link crosses",
    "swimlane\nsubgraph L\ndirection LR\na\nend\nb --> a",
    "unsupported",
    "line 3: a direction of its own in a subgraph is not supported yet",
  },
  {
    "a direction in a subgraph of a lane that a link crosses",
    "swimlane\nsubgraph L\nsubgraph inner\ndirection LR\na\nend\nb --> a\nend",
    "unsupported",
    "line 4: a direction of its own in a subgraph is not supported yet",
  },
  {
    "a direction of the whole diagram in a statement",
    "swimlane\ndirection TB\na",
    "unsupported",
    "line 2: direction statements are not supported yet",
  },
  { "another shape", "swimlane\nsubgraph L\na>Flag]\nend", "unsupported", "line 3: node shapes are not supported yet" },
  {
    "a text of several lines",
    'swimlane\nsubgraph L\na["first\nsecond"]\nend',
    "unsupported",
    "line 3: quoted texts of several lines are not supported yet",
  },
  {
    "an unquoted text of several lines",
    "swimlane\nsubgraph L\na[first\nsecond]\nend",
    "unsupported",
    "line 3: texts of several lines are not supported yet",
  },
  {
    "an unquoted title of several lines",
    "swimlane\nsubgraph L[first\nsecond]\na\nend",
    "unsupported",
    "line 2: texts of several lines are not supported yet",
  },
  {
    "an unquoted text that nothing closes",
    "swimlane\nsubgraph L\na[first\nend",
    "syntax",
    'line 3: cannot parse "[first"',
  },
  {
    "an & without a blank before it",
    "swimlane\nsubgraph L\na[x]&b\nend",
    "syntax",
    'line 3: cannot parse "&b"',
  },
  { "a text that nothing closes", 'swimlane\nsubgraph L\na["first\nend', "syntax", 'line 3: cannot parse "["first"' },
  { "a lane that is not closed", "swimlane\nsubgraph L\na", "syntax", "line 2: a subgraph is not closed" },
  { "a link without an end", "swimlane\nsubgraph L\na -->\nend", "syntax", "line 3: a link has no node after it" },
  { "an unknown direction", "swimlane XX\na", "syntax", 'line 1: unknown direction "XX"' },
}

for _, case in ipairs(ERRORS) do
  T["render()"]["gives the reason for " .. case[1]] = function()
    eq({ render(case[2]) }, { nil, { kind = case[3], message = case[4] } })
  end
end

T["render()"]["accepts the direction of the diagram in a lane and in a subgraph of it"] = function()
  local lines = { "swimlane LR", "subgraph L", "direction LR", "a", "subgraph S", "direction LR", "b", "end", "end" }
  local plain = { "swimlane LR", "subgraph L", "a", "subgraph S", "b", "end", "end" }
  eq(assert(render(table.concat(lines, "\n"))).lines, assert(render(table.concat(plain, "\n"))).lines)
end

T["render()"]["leaves out thousands of lanes without nodes at once"] = function()
  -- They are no part of the size the limits are for. One by one, they took about four seconds.
  local lines = { "swimlane", "subgraph L", "a", "end" }
  for index = 1, 12000 do
    vim.list_extend(lines, { "subgraph S" .. index, "end" })
  end
  local start = vim.uv.hrtime()
  local diagram = assert(render(table.concat(lines, "\n")))
  local elapsed = (vim.uv.hrtime() - start) / 1e6
  eq(diagram.lines, assert(render("swimlane\nsubgraph L\na\nend")).lines)
  if elapsed > 1500 then
    error(("leaving out 12000 lanes took %.0f ms"):format(elapsed), 0)
  end
end

T["render()"]["draws the largest diagrams it accepts without a long pause"] = function()
  -- Chains of links across many lanes: with texts, which make 200 ranks, and with a link from each node to
  -- one far away. The slowest take about 250 ms on a developer's machine.
  local cases = { { "TB", 50, true }, { "LR", 50, true }, { "TB", 50 }, { "LR", 50 }, { "TB", 10 }, { "LR", 10 } }
  for _, case in ipairs(cases) do
    local lanes, labeled = case[2], case[3]
    local lines = { "swimlane " .. case[1] }
    for lane = 1, lanes do
      lines[#lines + 1] = "subgraph L" .. lane
      for node = lane, 100, lanes do
        lines[#lines + 1] = "N" .. node
      end
      lines[#lines + 1] = "end"
    end
    for node = 1, labeled and 99 or 50 do
      lines[#lines + 1] = ("N%d -->%s N%d"):format(node, labeled and "|t|" or "", node + 1)
      if not labeled then
        lines[#lines + 1] = ("N%d --> N%d"):format(node, 101 - node)
      end
    end
    local start = vim.uv.hrtime()
    local diagram, err = render(table.concat(lines, "\n"))
    local elapsed = (vim.uv.hrtime() - start) / 1e6
    assert(diagram, err and err.message)
    if elapsed > 3000 then
      error(("drawing %d lanes %s took %.0f ms"):format(lanes, case[1], elapsed), 0)
    end
  end
end

T["lanes"]["keep a line straight for two columns"] = function()
  local source = "swimlane TD\nsubgraph L\nN2 --> N4\nN3 --> N4\nN3 --> N1\nend\nsubgraph M\nX --> Y\nend"
  eq(assert(render(source)).lines, {
    "┌─ L ────────────────────┐   ┌─ M ───┐",
    "│                        │   │       │",
    "│ ┌────┐   ┌────┐        │   │ ┌───┐ │",
    "│ │ N2 │   │ N3 │        │   │ │ X │ │",
    "│ └─┬──┘   └─┬──┘        │   │ └─┬─┘ │",
    "│   │ ┌──────┴──────┐    │   │   │   │",
    "│   ▼ ▼             ▼    │   │   ▼   │",
    "│ ┌────┐          ┌────┐ │   │ ┌───┐ │",
    "│ │ N4 │          │ N1 │ │   │ │ Y │ │",
    "│ └────┘          └────┘ │   │ └───┘ │",
    "│                        │   │       │",
    "└────────────────────────┘   └───────┘",
  })
end

return T
