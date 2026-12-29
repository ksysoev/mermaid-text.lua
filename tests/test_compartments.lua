-- Nodes with compartments: their model (lua/mermaid_text/graph.lua), layout and drawing
-- (lua/mermaid_text/layout.lua), and the limit on their rows (lua/mermaid_text/graph_limits.lua), with the
-- function there that draws a graph within its limits. No parser makes them here: the graphs are built by hand.

local MiniTest = require("mini.test")

local Graph = require("mermaid_text.graph")
local check = require("tests.check")
local graph_limits = require("mermaid_text.graph_limits")
local layout = require("mermaid_text.layout")
local neovim = require("tests.neovim_measure")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local DIRECTIONS = { "TB", "BT", "LR", "RL" }

-- A section of one column.
local function list(...)
  local rows = {}
  for index, text in ipairs({ ... }) do
    rows[index] = { text }
  end
  return { rows = rows }
end

local function draw(graph)
  local canvas, boxes = layout.draw(graph, neovim)
  assert(canvas, boxes)
  eq(check.problem(graph), nil)
  return canvas
end

-- The drawing of one node.
local function draw_node(label, sections, shape)
  local graph = Graph.new()
  graph:add_node("N", label, shape, sections)
  return draw(graph):lines()
end

T["sections"] = MiniTest.new_set()

T["sections"]["are drawn under the title, each below a rule"] = function()
  eq(draw_node({ "Customer" }, { list("+id: int", "+name: string") }), {
    "┌───────────────┐",
    "│   Customer    │",
    "├───────────────┤",
    "│ +id: int      │",
    "│ +name: string │",
    "└───────────────┘",
  })
  eq(draw_node({ "Customer" }, { list("+id: int", "+name: string"), list("+orders()") }), {
    "┌───────────────┐",
    "│   Customer    │",
    "├───────────────┤",
    "│ +id: int      │",
    "│ +name: string │",
    "├───────────────┤",
    "│ +orders()     │",
    "└───────────────┘",
  })
  eq(draw_node({ "C" }, { list("a"), list("b"), list("c") }), {
    "┌───┐",
    "│ C │",
    "├───┤",
    "│ a │",
    "├───┤",
    "│ b │",
    "├───┤",
    "│ c │",
    "└───┘",
  })
end

T["sections"]["leave the lines of the title centered"] = function()
  eq(draw_node({ "«interface»", "Shape" }, { list("+area()") }), {
    "┌─────────────┐",
    "│ «interface» │",
    "│    Shape    │",
    "├─────────────┤",
    "│ +area()     │",
    "└─────────────┘",
  })
end

T["sections"]["are drawn without rows only when asked"] = function()
  eq(draw_node({ "Empty" }, { { rows = {} }, { rows = {} } }), {
    "┌───────┐",
    "│ Empty │",
    "└───────┘",
  })
  eq(draw_node({ "Empty" }, { { rows = {}, keep_empty = true }, list("+run()") }), {
    "┌────────┐",
    "│ Empty  │",
    "├────────┤",
    "│        │",
    "├────────┤",
    "│ +run() │",
    "└────────┘",
  })
end

T["sections"]["align their columns, a short row leaving the rest empty"] = function()
  local rows = {
    { "string", "名前", "PK", "the 👍 name" },
    { "int", "age" },
    { "date", "born", "", "optional" },
  }
  eq(draw_node({ "PERSON" }, { { rows = rows }, list("x") }), {
    "┌───────────────────────────────┐",
    "│            PERSON             │",
    "├───────────────────────────────┤",
    "│ string  名前  PK  the 👍 name │",
    "│ int     age                   │",
    "│ date    born      optional    │",
    "├───────────────────────────────┤",
    "│ x                             │",
    "└───────────────────────────────┘",
  })
end

T["sections"]["give a column without text no room"] = function()
  eq(draw_node({ "E" }, { { rows = { { "", "int", "", "id" }, { "", "string", "", "name" } } } }), {
    "┌──────────────┐",
    "│      E       │",
    "├──────────────┤",
    "│ int     id   │",
    "│ string  name │",
    "└──────────────┘",
  })
end

T["sections"]["keep the border straight under the given measure"] = function()
  local rows = { "+名前: 文字列", "+mood: 👨‍👩‍👧 👍🏽", "+café: é", "+plain" }
  local sizes = {}
  for name, measure in pairs({
    neovim = neovim,
    default = require("mermaid_text.measure"),
    -- One that finds every character but ASCII and the box characters three cells wide.
    odd = {
      chars = neovim.chars,
      width = function(text)
        local width = 0
        for _, char in ipairs(neovim.chars(text)) do
          width = width + ((#char == 1 or char:find("^\226[\148\149]")) and 1 or 3)
        end
        return width
      end,
    },
  }) do
    local graph = Graph.new()
    graph:add_node("N", { "日本" }, nil, { list(unpack(rows)) })
    local canvas = assert(layout.draw(graph, measure))
    for _, line in ipairs(canvas:lines()) do
      eq({ name, measure.width(line) }, { name, canvas:width() })
    end
    sizes[name] = canvas:width()
  end
  eq(sizes.odd > sizes.neovim, true)
end

T["sections"]["are kept by a node that is named again"] = function()
  local graph = Graph.new()
  local sections = { list("x") }
  graph:add_node("A", nil, nil, sections)
  graph:add_edge("A", "B")
  eq(graph:add_node("A", { "Title" }).sections, sections)
  eq(graph:node("B").sections, nil)
end

T["edges"] = MiniTest.new_set()

T["edges"]["attach to the top and the bottom"] = function()
  local graph = Graph.new("TB")
  graph:add_edge("A", "N")
  graph:add_edge("N", "B")
  graph:add_node("N", nil, nil, { list("+id: int"), list("+run()") })
  eq(draw(graph):lines(), {
    "   ┌───┐",
    "   │ A │",
    "   └─┬─┘",
    "     │",
    "     ▼",
    "┌──────────┐",
    "│    N     │",
    "├──────────┤",
    "│ +id: int │",
    "├──────────┤",
    "│ +run()   │",
    "└────┬─────┘",
    "     │",
    "     ▼",
    "   ┌───┐",
    "   │ B │",
    "   └───┘",
  })
end

T["edges"]["attach to the left and the right, joining a rule that ends there"] = function()
  local graph = Graph.new("LR")
  graph:add_edge("A", "N")
  graph:add_edge("N", "B")
  graph:add_node("N", nil, nil, { list("+id: int", "+run()") })
  eq(draw(graph):lines(), {
    "        ┌──────────┐",
    "┌───┐   │    N     │   ┌───┐",
    "│ A ├──►├──────────┼──►│ B │",
    "└───┘   │ +id: int │   └───┘",
    "        │ +run()   │",
    "        └──────────┘",
  })
end

T["edges"]["and self-loops that need more room leave it in the last section"] = function()
  local graph = Graph.new("LR")
  for index = 1, 6 do
    graph:add_edge("N", "B" .. index, { label = { tostring(index) }, line = index % 2 == 0 and "dotted" or "normal" })
  end
  graph:add_node("N", nil, nil, { list("a") })
  local lines = draw(graph):lines()
  eq(#lines > 7, true)
  graph = Graph.new("TB")
  graph:add_edge("N", "N", { head = "arrow", label = { "1", "2", "3", "4", "5" } })
  graph:add_node("N", nil, nil, { list("a") })
  eq(draw(graph):lines(), {
    "┌───┐",
    "│ N ├──┐",
    "├───┤  1",
    "│ a │  2",
    "│   │  3",
    "│   │  4",
    "│   │  5",
    "│   │◄─┘",
    "└───┘",
  })
end

T["runs"] = function()
  local graph = Graph.new()
  graph:add_node("N", { "T" }, nil, { { rows = { { "int", "id" } } } })
  eq(draw(graph):chunks(), {
    { { "┌─────────┐", "node" } },
    { { "│", "node" }, { "    " }, { "T", "node" }, { "    " }, { "│", "node" } },
    { { "├─────────┤", "node" } },
    { { "│", "node" }, { " " }, { "int", "text" }, { "  " }, { "id", "text" }, { " " }, { "│", "node" } },
    { { "└─────────┘", "node" } },
  })
end

T["invariants"] = MiniTest.new_set()

T["invariants"]["hold for every shape, in the four directions"] = function()
  local shapes = { "rect", "round", "stadium", "subroutine", "cylinder", "circle", "rhombus", "hexagon" }
  for _, direction in ipairs(DIRECTIONS) do
    local graph = Graph.new(direction)
    for index, shape in ipairs(shapes) do
      graph:add_node(shape, { "Title", shape }, shape, { list("a", "long row"), { rows = {}, keep_empty = true } })
      graph:add_edge(shape, shapes[index % #shapes + 1], { head = index % 2 == 0 and "arrow" or nil })
    end
    eq({ direction, check.problem(graph) }, { direction, nil })
  end
end

T["invariants"]["hold for generated graphs"] = function()
  -- A generator of its own, so every run draws the same graphs.
  local state = 17
  local function random(max)
    state = (state * 16807) % 2147483647
    return state % max + 1
  end
  local texts = { "+id", "名前", "👍 ok", "+a long member", "x" }
  local heads = { "arrow", "circle", "cross" }
  local undrawn = 0
  for round = 1, 400 do
    local graph = Graph.new(DIRECTIONS[random(4)])
    local count = random(5) + 1
    for index = 1, count do
      local sections = {}
      for section = 1, random(4) - 1 do
        local rows = {}
        for row = 1, random(5) - 1 do
          rows[row] = {}
          for cell = 1, random(3) do
            rows[row][cell] = texts[random(#texts)]
          end
        end
        sections[section] = { rows = rows, keep_empty = random(2) == 1 }
      end
      graph:add_node("N" .. index, nil, nil, random(4) > 1 and sections or nil)
    end
    if random(3) == 1 then
      local subgraph = assert(graph:add_subgraph("S"))
      graph:add_member(subgraph, "N1")
      graph:add_member(subgraph, "N2")
    end
    for index = 1, random(8) do
      local head = heads[random(4)]
      graph:add_edge("N" .. random(count), "N" .. random(count), {
        head = head,
        tail = random(4) == 1 and head or nil,
        label = random(3) == 1 and { "e" .. index } or nil,
      })
    end
    local canvas = layout.draw(graph, neovim)
    if canvas then
      eq({ round, check.problem(graph) }, { round, nil })
    else
      undrawn = undrawn + 1
    end
  end
  eq(undrawn, 0)
end

T["limits"] = MiniTest.new_set()

local LIMITS = { nodes = 2, edges = 1, subgraphs = 1 }

T["limits"]["count a node with compartments once"] = function()
  local graph = Graph.new()
  graph:add_node("A", nil, nil, { list("a", "b"), list("c") })
  graph:add_node("B", nil, nil, { list("a", "b"), list("c") })
  eq(graph_limits.check(graph, LIMITS), nil)
  graph:add_node("C")
  eq(graph_limits.check(graph, LIMITS), { kind = "too_large", message = "too large to draw (3 nodes, 0 edges)" })
end

T["limits"]["hold for the rows of a node, all its sections together"] = function()
  local limits = { nodes = 2, edges = 1, subgraphs = 1, node_rows = 3 }
  local graph = Graph.new()
  graph:add_node("A", { "Two", "lines" }, nil, { list("a", "b"), { rows = {}, keep_empty = true }, list("c") })
  graph:add_node("B", nil, nil, { list("a", "b", "c") })
  eq(graph_limits.check(graph, limits), nil)
  graph:add_node("B", nil, nil, { list("a", "b", "c"), list("d") })
  eq(graph_limits.check(graph, limits), { kind = "too_large", message = "too large to draw (4 rows in a node)" })
end

T["limits"]["have a default for the rows of a node"] = function()
  local rows = {}
  for index = 1, graph_limits.NODE_ROWS do
    rows[index] = { "x" }
  end
  local graph = Graph.new()
  graph:add_node("A", nil, nil, { { rows = rows } })
  eq(graph_limits.check(graph, LIMITS), nil)
  rows[#rows + 1] = { "x" }
  eq(graph_limits.check(graph, LIMITS), { kind = "too_large", message = "too large to draw (101 rows in a node)" })
end

T["graph_limits.draw()"] = MiniTest.new_set()

-- Run `run` with `stub` in the place of the layout's draw(), and return its results.
local function with_layout(stub, run)
  local original = layout.draw
  layout.draw = stub
  local ok, canvas, err = pcall(run)
  layout.draw = original
  assert(ok, canvas)
  return canvas, err
end

local function one_node()
  local graph = Graph.new()
  graph:add_node("A")
  return graph
end

T["graph_limits.draw()"]["puts the title above the drawing, and none for nil and an empty one"] = function()
  local plain = { "┌───┐", "│ A │", "└───┘" }
  for _, case in ipairs({
    { title = nil, lines = plain },
    { title = "", lines = plain },
    { title = "One", lines = { " One", "┌───┐", "│ A │", "└───┘" } },
  }) do
    local canvas, err = graph_limits.draw(one_node(), neovim, LIMITS, case.title)
    assert(canvas, err)
    eq(canvas:lines(), case.lines)
    eq(err, nil)
  end
end

T["graph_limits.draw()"]["does not lay out a graph over the limits"] = function()
  local graph = one_node()
  graph:add_node("B")
  graph:add_node("C")
  local calls = 0
  local canvas, err = with_layout(function()
    calls = calls + 1
  end, function()
    return graph_limits.draw(graph, neovim, LIMITS, "Title")
  end)
  eq(calls, 0)
  eq(canvas, nil)
  eq(err, { kind = "too_large", message = "too large to draw (3 nodes, 0 edges)" })
end

T["graph_limits.draw()"]["returns the error of the layout"] = function()
  local failure = { kind = "internal", message = "cannot draw" }
  local canvas, err = with_layout(function()
    return nil, failure
  end, function()
    return graph_limits.draw(one_node(), neovim, LIMITS, "Title")
  end)
  eq(canvas, nil)
  eq(err, failure)
end

return T
