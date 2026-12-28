-- Subgraphs with a direction of their own in flowcharts: how lua/mermaid_text/graph_parts.lua takes them out of the
-- graph, and lua/mermaid_text/layout.lua draws them. Which subgraphs have one is in tests/test_parser.lua. The modules
-- touch no buffer: the cases run in the runner, without a child Neovim.

local MiniTest = require("mini.test")

local Graph = require("mermaid_text.graph")
local Parts = require("mermaid_text.graph_parts")
local check = require("tests.check")
local flowchart = require("mermaid_text.flowchart")
local layout = require("mermaid_text.layout")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")

local eq = MiniTest.expect.equality

local follows = check.follows

local DIRECTIONS = { "TB", "BT", "LR", "RL" }

local T = MiniTest.new_set()

local function parse(source)
  return assert(flowchart.parse(vim.split(source, "\n", { plain = true }), neovim))
end

-- The boxes and the frames of a drawing that has nothing wrong, by id.
local function places(source)
  local graph = parse(source)
  eq(check.problem(graph), nil)
  local canvas, boxes, frames = layout.draw(graph, neovim)
  assert(canvas and frames, boxes)
  local by_id = {}
  for _, item in ipairs(vim.list_extend(vim.list_extend({}, boxes), frames)) do
    by_id[item.id] = item
  end
  return by_id, boxes, frames
end

local function lines_of(source)
  return assert(mermaid.render(source, { measure = neovim })).lines
end

T["a direction of its own"] = MiniTest.new_set()

for _, outer in ipairs(DIRECTIONS) do
  for _, inner in ipairs(DIRECTIONS) do
    T["a direction of its own"][("is %s in %s"):format(inner, outer)] = function()
      local by_id = places(
        ("graph %s\nsubgraph one\ndirection %s\na -->|x| b --> c\nend\np -->|to| one ==> q"):format(outer, inner)
      )
      eq(follows(by_id.a, by_id.b, inner), true)
      eq(follows(by_id.b, by_id.c, inner), true)
      eq(follows(by_id.p, by_id.one, outer), true)
      eq(follows(by_id.one, by_id.q, outer), true)
    end
  end
end

T["a direction of its own"]["nests, and is the one of a subgraph without one"] = function()
  local by_id = places(table.concat({
    "graph LR",
    "subgraph one",
    "direction TB",
    "subgraph two",
    "a --> b",
    "end",
    "subgraph three",
    "direction RL",
    "c --> d",
    "subgraph four",
    "direction BT",
    "e --> f",
    "end",
    "d --> four",
    "end",
    "two --> three",
    "end",
    "x --> one",
  }, "\n"))
  eq(follows(by_id.a, by_id.b, "TB"), true)
  eq(follows(by_id.two, by_id.three, "TB"), true)
  eq(follows(by_id.c, by_id.d, "RL"), true)
  eq(follows(by_id.d, by_id.four, "RL"), true)
  eq(follows(by_id.e, by_id.f, "BT"), true)
  eq(follows(by_id.x, by_id.one, "LR"), true)
end

T["a direction of its own"]["is ignored when a link crosses the frame"] = function()
  local source = "graph LR\nsubgraph one\ndirection TB\na --> b\nend\nc --> a"
  eq(lines_of(source), lines_of((source:gsub("direction TB\n", ""))))
end

T["a direction of its own"]["is the one of the rows of unconnected boxes"] = function()
  local lines = { "graph LR", "subgraph one", "direction TB" }
  for index = 1, 30 do
    lines[#lines + 1] = "node" .. index
  end
  lines[#lines + 1] = "end"
  local by_id = places(table.concat(lines, "\n"))
  eq(by_id.node1.y, by_id.node2.y)
  eq(by_id.node30.y > by_id.node1.y, true)
  eq(by_id.one.width <= 124, true)
end

T["the frame"] = MiniTest.new_set()

T["the frame"]["is whole around one node"] = function()
  eq(lines_of("graph LR\nsubgraph one\ndirection TB\na\nend"), {
    "┌─ one ─┐",
    "│       │",
    "│ ┌───┐ │",
    "│ │ a │ │",
    "│ └───┘ │",
    "│       │",
    "└───────┘",
  })
end

T["the frame"]["is as long as its title, which no line crosses"] = function()
  eq(lines_of("graph TB\nsubgraph one [A long title]\ndirection LR\na\nend\nx --- one --- y"), {
    "               ┌───┐",
    "               │ x │",
    "               └─┬─┘",
    "                 │",
    "                 │",
    "┌─ A long title ─┴─┐",
    "│                  │",
    "│      ┌───┐       │",
    "│      │ a │       │",
    "│      └───┘       │",
    "│                  │",
    "└────────┬─────────┘",
    "         │",
    "         │",
    "       ┌─┴─┐",
    "       │ y │",
    "       └───┘",
  })
  for _, outer in ipairs(DIRECTIONS) do
    for _, inner in ipairs(DIRECTIONS) do
      local source = "graph %s\nsubgraph one [A title far longer than what is in it]\ndirection %s\na\nend\n"
        .. "x & y & z --> one\none -.->|label| p\none o--o q"
      places(source:format(outer, inner))
    end
  end
end

T["the frame"]["is where the links between two such subgraphs end"] = function()
  for _, outer in ipairs(DIRECTIONS) do
    for _, inner in ipairs(DIRECTIONS) do
      local source = "graph %s\nsubgraph one\ndirection %s\na --> b\nend\nsubgraph two\ndirection %s\nc --> d\nend\n"
        .. "one <-->|both| two\none --- two\ntwo ==x one\ntwo -.->|out| e"
      places(source:format(outer, inner, inner))
    end
  end
end

T["the frame"]["is in the one of a subgraph without a direction"] = function()
  local by_id = places(
    "graph TB\nsubgraph out\nsubgraph one\ndirection LR\na --> b\nend\np --> one\nend\nx --> p\nout --> y\nx --> out"
  )
  eq(follows(by_id.a, by_id.b, "LR"), true)
  eq(follows(by_id.p, by_id.one, "TB"), true)
end

T["the drawing"] = MiniTest.new_set()

T["the drawing"]["reports its boxes and frames in the order of the graph"] = function()
  local _, boxes, frames =
    places("graph LR\nx\na\nsubgraph one\nsubgraph two\ndirection TB\nb --> c\nend\nend\nsubgraph three\na\nend\nz")
  local function ids(list)
    return vim.tbl_map(function(item)
      return item.id
    end, list)
  end
  eq(ids(boxes), { "x", "a", "b", "c", "z" })
  eq(ids(frames), { "one", "two", "three" })
end

T["the drawing"]["holds notes, compartments, loops and the texts of ends"] = function()
  -- No flowchart has them, but the model does.
  for _, outer in ipairs(DIRECTIONS) do
    for _, inner in ipairs(DIRECTIONS) do
      if outer ~= inner then
        local graph = Graph.new(outer)
        local one = assert(graph:add_subgraph("one"))
        one.direction = inner
        graph:add_node("a", nil, nil, { { rows = { { "id", "int" } } } })
        graph:add_node("actor", nil, "actor")
        graph:add_note("a", "left", { "before" })
        graph:add_note("a", "right", { "after" })
        for _, id in ipairs({ "a", "actor", "b" }) do
          graph:add_node(id)
          graph:add_member(one, id)
        end
        graph:add_edge("a", "b", { head = "zero_or_more", tail = "one", head_label = "0..*" })
        graph:add_edge("a", "a", { head = "arrow", label = { "again" } })
        graph:add_edge("actor", "b", { head = "arrow" })
        graph:add_edge("x", "one", { head = "triangle", head_label = "1..n", tail_label = "1" })
        graph:add_note("x", "right", { "outside" })
        eq(check.problem(graph), nil)
      end
    end
  end
end

T["the drawing"]["gives the error of what cannot be laid out inside, with its line"] = function()
  local graph = Graph.new("LR")
  local one = assert(graph:add_subgraph("one"))
  one.direction = "TB"
  local two = assert(graph:add_subgraph("two", nil, one))
  graph:add_node("a")
  graph:add_node("b")
  graph:add_node("c")
  graph:add_member(two, "a")
  graph:add_member(two, "b")
  graph:add_member(one, "c")
  graph:add_edge("a", "c", { lnum = 4 })
  graph:add_edge("c", "b", { lnum = 5 })
  graph:add_edge("c", "two", { lnum = 7 })
  local canvas, err = layout.draw(graph, neovim)
  eq(canvas, nil)
  eq(err, { kind = "unsupported", message = "line 7: a link to a subgraph would not end at its frame" })
end

T["the drawing"]["is counted by the limits as a whole, and its errors have their lines"] = function()
  local source = "graph LR\nsubgraph one\ndirection TB\nsubgraph two\ndirection LR\na --> b --> c\nend\nend"
  local function message(limits)
    local _, err = mermaid.render(source, { measure = neovim, limits = { flowchart = limits } })
    return err and err.message
  end
  eq(message({ nodes = 3, edges = 2, subgraphs = 2 }), nil)
  eq(message({ nodes = 2 }), "too large to draw (3 nodes, 2 edges)")
  eq(message({ edges = 1 }), "too large to draw (more than 1 edges)")
  eq(message({ subgraphs = 1 }), "too large to draw (2 subgraphs)")
  local _, err = mermaid.render((source:gsub("a %-%->", "a ~~~")), { measure = neovim })
  eq(err, { kind = "unsupported", message = "line 6: invisible links are not supported yet" })
  _, err = mermaid.render("graph LR\nsubgraph one\ndirection TB\na\nsubgraph two\ndirection LR\nend\nend")
  eq(err, { kind = "unsupported", message = "line 5: a subgraph is empty" })
end

T["the drawing"]["of as many nested subgraphs as may be is made without a long pause"] = function()
  local limits = mermaid.TYPES[1].limits
  local lines = { "graph TB" }
  for index = 1, limits.subgraphs do
    vim.list_extend(lines, { "subgraph S" .. index, "direction " .. (index % 2 == 1 and "LR" or "TB") })
  end
  for index = 1, limits.nodes - 1 do
    lines[#lines + 1] = ("N%d --> N%d"):format(index, index + 1)
  end
  for _ = 1, limits.subgraphs do
    lines[#lines + 1] = "end"
  end
  local start = vim.uv.hrtime()
  lines_of(table.concat(lines, "\n"))
  -- About 100 ms on a developer's machine.
  eq((vim.uv.hrtime() - start) / 1e6 < 3000, true)
end

T["the shared check"] = MiniTest.new_set()

T["the shared check"]["looks at each subgraph in its own direction"] = function()
  local graph = parse("graph LR\nsubgraph one\ndirection TB\na --> b\nend\nx --> one\none --> x")
  eq(check.problem(graph), nil)
  -- The same drawing, checked against a graph that asks for other directions.
  local draw = layout.draw
  local function problem_with(direction)
    ---@diagnostic disable-next-line: duplicate-set-field
    layout.draw = function(other, ...)
      if other ~= graph then
        return draw(other, ...)
      end
      other.subgraphs[1].direction = "TB"
      local results = { draw(other, ...) }
      other.subgraphs[1].direction = direction
      return unpack(results)
    end
    local ok, problem = pcall(check.problem, graph)
    layout.draw = draw
    assert(ok, problem)
    return problem
  end
  eq(problem_with("TB"), nil)
  eq(problem_with("BT"), "the edge from a to b does not run BT")
  eq(problem_with("LR"), "the edge from a to b does not run LR")
  eq(problem_with(nil), "the edge from a to b does not run LR")
end

T["parts"] = MiniTest.new_set()

T["parts"]["are none in a graph with one direction"] = function()
  local graph = parse("graph LR\nsubgraph one\na --> b\nend")
  local around, parts = Parts.split(graph)
  eq(rawequal(around, graph), true)
  eq(parts, {})
end

T["parts"]["leave a region where it is, with one node in it"] = function()
  local graph = Graph.new("TB")
  local one = assert(graph:add_subgraph("one"))
  local first, second = assert(graph:add_region("one:1", one)), assert(graph:add_region("one:2", one))
  first.direction = "LR"
  for id, region in pairs({ a = first, b = second }) do
    graph:add_node(id)
    graph:add_member(region, id)
  end
  local around, parts = Parts.split(graph)
  local regions = around:subgraph("one").children
  eq({ #regions, regions[1].region, regions[2].region }, { 2, true, true })
  eq({ regions[1].nodes, regions[2].nodes }, { { "one:1" }, { "b" } })
  eq({ #parts, parts[1].graph.direction, #parts[1].graph.nodes }, { 1, "LR", 1 })
  eq(check.problem(graph), nil)
end

T["parts"]["have the regions of their subgraph at the top"] = function()
  -- One with regions, a line between two of them, one with a direction of its own, and more lines at its frame than
  -- there is room for beside the regions.
  for _, outer in ipairs(DIRECTIONS) do
    for _, inner in ipairs(DIRECTIONS) do
      local graph = Graph.new(outer)
      local one = assert(graph:add_subgraph("one"))
      one.direction = inner
      for index, id in ipairs({ "a", "b", "c" }) do
        local region = assert(graph:add_region("one:" .. index, one))
        region.direction = index == 3 and outer ~= inner and outer or nil
        for _, node in ipairs({ id, id .. "2" }) do
          graph:add_node(node)
          graph:add_member(region, node)
        end
        graph:add_edge(id, id .. "2", { head = "arrow" })
      end
      graph:add_edge("a2", "b", { head = "arrow" })
      for index = 1, 9 do
        graph:add_node("x" .. index)
        graph:add_edge("one", "x" .. index, { head = "arrow" })
      end
      eq({ outer, inner, check.problem(graph) }, { outer, inner, nil })
      local _, parts = Parts.split(graph)
      local regions = parts[1].graph.subgraphs
      eq({ #parts, #regions, regions[1].region, regions[1].parent }, { 1, 3, true, nil })
    end
  end
end

T["parts"]["are the outermost subgraphs with a direction, each a node of the graph around"] = function()
  local graph = parse(table.concat({
    "graph LR",
    "x --> one",
    "subgraph out",
    "subgraph one",
    "direction TB",
    "subgraph two",
    "direction RL",
    "a --> b",
    "end",
    "c --> two",
    "end",
    "end",
  }, "\n"))
  local around, parts = Parts.split(graph)
  local function described(each)
    local nodes, edges, subgraphs = {}, {}, {}
    for index, node in ipairs(each.nodes) do
      local subgraph = each:subgraph_of(node.id)
      nodes[index] = node.id .. (subgraph and " in " .. subgraph.id or "")
    end
    for index, edge in ipairs(each.edges) do
      edges[index] = edge.from .. " " .. edge.to
    end
    for index, subgraph in ipairs(each.subgraphs) do
      subgraphs[index] = subgraph.id .. (subgraph.direction and " " .. subgraph.direction or "")
    end
    return { each.direction, nodes, edges, subgraphs }
  end
  eq(described(around), { "LR", { "x", "one in out" }, { "x one" }, { "out" } })
  eq(#parts, 1)
  eq(parts[1].subgraph.id, "one")
  eq(described(parts[1].graph), { "TB", { "a in two", "b in two", "c" }, { "a b", "c two" }, { "two RL" } })
end

-- The columns of several subgraphs side by side would add up, and a drawing from left to right would change.
T["a direction of its own"]["is drawn as narrow as it can be, with a bend for two columns"] = function()
  eq(lines_of("graph LR\nsubgraph S\ndirection TB\nN2 --> N4\nN3 --> N4\nN3 --> N1\nend"), {
    "┌─ S ──────────────────┐",
    "│                      │",
    "│ ┌────┐   ┌────┐      │",
    "│ │ N2 │   │ N3 │      │",
    "│ └─┬──┘   └─┬──┘      │",
    "│   └┐ ┌─────┴────┐    │",
    "│    ▼ ▼          ▼    │",
    "│  ┌────┐       ┌────┐ │",
    "│  │ N4 │       │ N1 │ │",
    "│  └────┘       └────┘ │",
    "│                      │",
    "└──────────────────────┘",
  })
end

return T
