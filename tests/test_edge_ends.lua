-- The ends of edges: heads of every kind, different ones at the two ends, and a text at each end, in the
-- model (lua/mermaid_text/graph.lua), the layout (lua/mermaid_text/layout.lua) and on the canvas
-- (lua/mermaid_text/canvas.lua). No parser makes most of them: the graphs are built by hand.

local MiniTest = require("mini.test")

local Canvas = require("mermaid_text.canvas")
local Graph = require("mermaid_text.graph")
local check = require("tests.check")
local default_measure = require("mermaid_text.measure")
local layout = require("mermaid_text.layout")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local DIRECTIONS = { "TB", "BT", "LR", "RL" }

-- Every head, as it is drawn where the line points up, down, left and right: its cells along the line, the
-- one next to the box last.
local HEADS = {
  arrow = { "▲", "▼", "◄", "►" },
  circle = { "○", "○", "○", "○" },
  cross = { "×", "×", "×", "×" },
  open = { "^", "v", "<", ">" },
  triangle = { "△", "▽", "◁", "▷" },
  diamond = { "◆", "◆", "◆", "◆" },
  hollow_diamond = { "◇", "◇", "◇", "◇" },
  one = { "┿┿", "┿┿", "╂╂", "╂╂" },
  zero_or_one = { "○┿", "○┿", "○╂", "○╂" },
  one_or_more = { "┿v", "┿^", "╂>", "╂<" },
  zero_or_more = { "○v", "○^", "○>", "○<" },
}
local NAMES = vim.tbl_keys(HEADS)
table.sort(NAMES)
local WAYS = { "up", "down", "left", "right" }
local STEP = { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } }
-- Where the head at the end of an edge points, and the one at its start, by the direction of the graph.
local POINTS = { TB = { 2, 1 }, BT = { 1, 2 }, LR = { 4, 3 }, RL = { 3, 4 } }

local function draw(graph)
  local canvas, boxes = layout.draw(graph, neovim)
  assert(canvas, boxes)
  eq(check.problem(graph), nil)
  return canvas, boxes
end

-- The drawing of the edges `edges`, each `{ from, to, options }`.
local function draw_edges(direction, edges)
  local graph = Graph.new(direction)
  for _, edge in ipairs(edges) do
    graph:add_edge(edge[1], edge[2], edge[3])
  end
  return draw(graph):lines()
end

-- The cells of the line that points `way` at `box`, whose only line there is in the middle of its side: as
-- many as `cells` has, the one next to the box last.
local function cells_at(canvas, box, way, cells)
  local dx, dy = STEP[way][1], STEP[way][2]
  local x = dx == 0 and box.x + math.floor((box.width - 1) / 2) or dx > 0 and box.x - 1 or box.x + box.width
  local y = dy == 0 and box.y + math.floor((box.height - 1) / 2) or dy > 0 and box.y - 1 or box.y + box.height
  local found = ""
  for index = vim.fn.strchars(cells) - 1, 0, -1 do
    local glyph, kind = canvas:get(x - dx * index, y - dy * index)
    eq(kind, "edge")
    found = found .. glyph
  end
  return found
end

T["heads"] = MiniTest.new_set()

for _, name in ipairs(NAMES) do
  T["heads"][name .. " points at its box in every direction, at either end and at both"] = function()
    for _, direction in ipairs(DIRECTIONS) do
      for _, line in ipairs({ "normal", "dotted" }) do
        local at_end, at_start = POINTS[direction][1], POINTS[direction][2]
        for _, ends in ipairs({ { true, false }, { false, true }, { true, true } }) do
          local graph = Graph.new(direction)
          graph:add_edge("A", "B", { line = line, head = ends[1] and name or nil, tail = ends[2] and name or nil })
          local canvas, boxes = draw(graph)
          if ends[1] then
            eq(cells_at(canvas, boxes[2], at_end, HEADS[name][at_end]), HEADS[name][at_end])
          end
          if ends[2] then
            eq(cells_at(canvas, boxes[1], at_start, HEADS[name][at_start]), HEADS[name][at_start])
          end
        end
      end
    end
  end
end

T["heads"]["differ at the two ends, each with any other"] = function()
  for _, direction in ipairs(DIRECTIONS) do
    for _, head in ipairs(NAMES) do
      for _, tail in ipairs(NAMES) do
        local graph = Graph.new(direction)
        graph:add_edge("A", "B", { head = head, tail = tail })
        local canvas, boxes = draw(graph)
        local at_end, at_start = POINTS[direction][1], POINTS[direction][2]
        eq(cells_at(canvas, boxes[2], at_end, HEADS[head][at_end]), HEADS[head][at_end])
        eq(cells_at(canvas, boxes[1], at_start, HEADS[tail][at_start]), HEADS[tail][at_start])
      end
    end
  end
end

T["heads"]["are one cell wide in each of their cells"] = function()
  for _, measure in ipairs({ default_measure, neovim }) do
    eq(Canvas.single_width(measure), true)
    for _, name in ipairs(NAMES) do
      for way, cells in ipairs(HEADS[name]) do
        local canvas = Canvas.new(measure)
        canvas:arrow(1, 1, WAYS[way], name)
        local drawn = 0
        for _, line in ipairs(canvas:lines()) do
          for _, glyph in ipairs(vim.fn.split(vim.trim(line), "\\zs")) do
            eq({ glyph, measure.width(glyph) }, { glyph, 1 })
            drawn = drawn + 1
          end
        end
        eq({ name, drawn }, { name, vim.fn.strchars(cells) })
        eq({ name, Canvas.head_length(name) }, { name, drawn })
      end
    end
  end
end

T["heads"]["need every glyph drawn to be one cell wide"] = function()
  for _, name in ipairs(NAMES) do
    for way, cells in ipairs(HEADS[name]) do
      for _, glyph in ipairs(vim.fn.split(cells, "\\zs")) do
        local wide = {
          chars = neovim.chars,
          width = function(text)
            return text == glyph and 2 or neovim.width(text)
          end,
        }
        local canvas = Canvas.new(wide)
        canvas:line(0, 0, 4, 0, "edge")
        eq(canvas:fits(), true)
        canvas:arrow(2, 2, WAYS[way], name)
        eq({ glyph, canvas:fits() }, { glyph, false })
      end
    end
  end
end

T["heads"]["that are not one cell wide refuse only the diagrams that have them"] = function()
  local wide = {
    chars = neovim.chars,
    width = function(text)
      return vim.tbl_contains({ "△", "◆", "◇", "┿", "╂" }, text) and 2 or neovim.width(text)
    end,
  }
  for _, source in ipairs({ "graph TD\nA o--> B", "sequenceDiagram\nA->>B: x" }) do
    eq(mermaid.render(source, { measure = wide }), mermaid.render(source, { measure = neovim }))
  end
  -- No parser makes such a head yet: the layout is given a graph that has one.
  local layout_draw = layout.draw
  MiniTest.finally(function()
    rawset(layout, "draw", layout_draw)
  end)
  rawset(layout, "draw", function(_, measure)
    local graph = Graph.new()
    graph:add_edge("A", "B", { head = "diamond" })
    return layout_draw(graph, measure)
  end)
  eq({ mermaid.render("graph TD\nA --> B", { measure = wide }) }, {
    nil,
    { kind = "glyph_width", message = "needs single-width box characters" },
  })
  eq(mermaid.render("graph TD\nA --> B", { measure = neovim }) ~= nil, true)
end

T["heads"]["of a net are one at the box its edges share"] = function()
  local inherits = { tail = "triangle" }
  eq(draw_edges("TB", { { "Shape", "Circle", inherits }, { "Shape", "Square", inherits } }), {
    "      ┌───────┐",
    "      │ Shape │",
    "      └───────┘",
    "          △",
    "    ┌─────┴──────┐",
    "    │            │",
    "┌───┴────┐   ┌───┴────┐",
    "│ Circle │   │ Square │",
    "└────────┘   └────────┘",
  })
end

T["heads"]["draw the relations of class diagrams"] = function()
  local edges = {
    { "Shape", "Circle", { tail = "triangle", line = "dotted" } },
    { "Circle", "Point", { tail = "diamond", head = "open" } },
  }
  eq(draw_edges("TB", edges), {
    "┌───────┐",
    "│ Shape │",
    "└───────┘",
    "    △",
    "    ┆",
    "┌───┴────┐",
    "│ Circle │",
    "└────────┘",
    "    ◆",
    "    │",
    "    v",
    "┌───────┐",
    "│ Point │",
    "└───────┘",
  })
  eq(draw_edges("RL", edges), {
    "┌───────┐   ┌────────┐   ┌───────┐",
    "│ Point │<─◆│ Circle ├┄┄▷│ Shape │",
    "└───────┘   └────────┘   └───────┘",
  })
end

T["heads"]["draw the relations of ER diagrams"] = function()
  local edges = {
    { "USER", "ORDER", { tail = "one", head = "zero_or_more" } },
    { "USER", "CARD", { tail = "zero_or_one", head = "one_or_more", line = "dotted" } },
  }
  eq(draw_edges("TB", edges), {
    " ┌──────┐",
    " │ USER │",
    " └──────┘",
    "    ┿ ┿",
    "    ┿ ○",
    "    │ └┄┄┄┄┄┄┄┄┐",
    "    ○          ┿",
    "    ^          ^",
    "┌───────┐   ┌──────┐",
    "│ ORDER │   │ CARD │",
    "└───────┘   └──────┘",
  })
  eq(draw_edges("LR", edges), {
    "┌──────┐     ┌───────┐",
    "│ USER │╂╂─○<│ ORDER │",
    "│      │╂○┐  └───────┘",
    "└──────┘  ┆",
    "          ┆  ┌──────┐",
    "          └╂<│ CARD │",
    "             └──────┘",
  })
end

T["texts"] = MiniTest.new_set()

T["texts"]["are next to their ends, beside the line or on it"] = function()
  local edges =
    { { "A", "B", { tail = "diamond", head = "arrow", tail_label = "1", head_label = "0..*", label = { "has" } } } }
  eq(draw_edges("TB", edges), {
    "┌───┐",
    "│ A │",
    "└───┘",
    "  ◆ 1",
    "  │",
    "  │",
    " has",
    "  │",
    "  │",
    "  ▼ 0..*",
    "┌───┐",
    "│ B │",
    "└───┘",
  })
  eq(draw_edges("BT", edges), {
    "┌───┐",
    "│ B │",
    "└───┘",
    "  ▲ 0..*",
    "  │",
    "  │",
    " has",
    "  │",
    "  │",
    "  ◆ 1",
    "┌───┐",
    "│ A │",
    "└───┘",
  })
  eq(draw_edges("LR", edges), {
    "┌───┐                      ┌───┐",
    "│ A │◆ 1 ─── has ─── 0..* ►│ B │",
    "└───┘                      └───┘",
  })
  eq(draw_edges("RL", edges), {
    "┌───┐                      ┌───┐",
    "│ B │◄ 0..* ─── has ─── 1 ◆│ A │",
    "└───┘                      └───┘",
  })
end

T["texts"]["leave a piece of line at an end without a head"] = function()
  local edges = { { "A", "B", { tail_label = "1", head_label = "2" } } }
  eq(draw_edges("TB", edges), {
    "┌───┐",
    "│ A │",
    "└─┬─┘",
    "  │ 1",
    "  │",
    "  │ 2",
    "┌─┴─┐",
    "│ B │",
    "└───┘",
  })
  eq(draw_edges("LR", edges), {
    "┌───┐           ┌───┐",
    "│ A ├─ 1 ─── 2 ─┤ B │",
    "└───┘           └───┘",
  })
end

T["texts"]["are text, and the heads edges"] = function()
  local graph = Graph.new("LR")
  graph:add_edge("A", "B", { tail = "one", head = "zero_or_more", tail_label = "1", head_label = "n" })
  eq(draw(graph):chunks()[2], {
    { "│", "node" },
    { " " },
    { "A", "text" },
    { " " },
    { "│", "node" },
    { "╂╂", "edge" },
    { " 1 ", "text" },
    { "───", "edge" },
    { " n ", "text" },
    { "○<", "edge" },
    { "│", "node" },
    { " " },
    { "B", "text" },
    { " " },
    { "│", "node" },
  })
  graph = Graph.new("TB")
  graph:add_edge("A", "B", { head = "zero_or_more", head_label = "n" })
  local rows = draw(graph):chunks()
  eq(rows[#rows - 3], {
    { "  " },
    { "^", "edge" },
    { " " },
    { "n", "text" },
  })
end

-- Several edges between two boxes, with the texts and the heads that take the most room.
local function several(count)
  local edges = {}
  for index = 1, count do
    edges[index] = {
      "A",
      "B",
      {
        head = index == 1 and "arrow" or index == 2 and "one_or_more" or nil,
        tail = index == 2 and "one" or nil,
        tail_label = "t" .. index,
        head_label = ("0..%d"):format(index),
        label = index == 2 and { "mid" } or nil,
      },
    }
  end
  return edges
end

T["texts"]["of two edges on a side have room each"] = function()
  eq(draw_edges("TB", several(2)), {
    "┌───────┐",
    "│   A   │",
    "└┬──────┘",
    " │ t1  ┿ t2",
    " │     ┿",
    " │     └─┐",
    " │       │",
    " │      mid",
    " │       │",
    " │       │",
    " │       ┿",
    " ▼ 0..1  ^ 0..2",
    "┌─────────┐",
    "│    B    │",
    "└─────────┘",
  })
  eq(draw_edges("LR", several(2)), {
    "┌───┐                         ┌───┐",
    "│   ├─ t1 ───────────── 0..1 ►│   │",
    "│ A │                         │ B │",
    "│   │╂╂ t2 ─── mid ─── 0..2 ╂<│   │",
    "└───┘                         └───┘",
  })
end

T["texts"]["of three edges on a side have room each"] = function()
  eq(draw_edges("TB", several(3)), {
    "  ┌─────────────┐",
    "  │      A      │",
    "  └┬───────────┬┘",
    "   │ t1  ┿ t2  │ t3",
    "   │     ┿     │",
    " ┌─┘     │     └─┐",
    " │       │       │",
    " │      mid      │",
    " │       │       │",
    " │       │       │",
    " │       ┿       │",
    " ▼ 0..1  ^ 0..2  │ 0..3",
    "┌────────────────┴┐",
    "│        B        │",
    "└─────────────────┘",
  })
  eq(draw_edges("BT", several(3)), {
    "┌─────────────────┐",
    "│        B        │",
    "└────────────────┬┘",
    " ▲ 0..1  v 0..2  │ 0..3",
    " │       ┿       │",
    " │       │       │",
    " │       │       │",
    " │      mid      │",
    " │       │       │",
    " └─┐     │     ┌─┘",
    "   │     ┿     │",
    "   │ t1  ┿ t2  │ t3",
    "  ┌┴───────────┴┐",
    "  │      A      │",
    "  └─────────────┘",
  })
  eq(draw_edges("LR", several(3)), {
    "┌───┐                         ┌───┐",
    "│   ├─ t1 ───────────── 0..1 ►│   │",
    "│   │                         │   │",
    "│ A │╂╂ t2 ─── mid ─── 0..2 ╂<│ B │",
    "│   │                         │   │",
    "│   ├─ t3 ───────────── 0..3 ─┤   │",
    "└───┘                         └───┘",
  })
  eq(draw_edges("RL", several(3)), {
    "┌───┐                         ┌───┐",
    "│   │◄ 0..1 ───────────── t1 ─┤   │",
    "│   │                         │   │",
    "│ B │>╂ 0..2 ─── mid ─── t2 ╂╂│ A │",
    "│   │                         │   │",
    "│   ├─ 0..3 ───────────── t3 ─┤   │",
    "└───┘                         └───┘",
  })
end

T["texts"]["of edges to several boxes have room each"] = function()
  local edges = {
    { "A", "B", { head = "arrow", head_label = "a long text" } },
    { "A", "C", { head = "arrow", tail_label = "x", head_label = "1" } },
    { "A", "D", { head = "arrow", tail_label = "y", label = { "z" } } },
  }
  eq(draw_edges("TB", edges), {
    "                 ┌─────────┐",
    "                 │    A    │",
    "                 └┬─┬────┬─┘",
    "                  │ │ x  │ y",
    "  ┌───────────────┘ │    └┐",
    "  ▼ a long text     ▼ 1   │",
    "┌───┐             ┌───┐   │",
    "│ B │             │ C │   z",
    "└───┘             └───┘   │",
    "                          │",
    "                          ▼",
    "                        ┌───┐",
    "                        │ D │",
    "                        └───┘",
  })
  eq(draw_edges("LR", edges), {
    "                          ┌───┐",
    "          ┌─ a long text ►│ B │",
    "┌───┐     │               └───┘",
    "│   ├─────┘",
    "│   │                     ┌───┐",
    "│ A ├─ x ───────────── 1 ►│ C │",
    "│   │                     └───┘",
    "│   ├─ y ─┐                       ┌───┐",
    "└───┘     └──────────────── z ───►│ D │",
    "                                  └───┘",
  })
end

T["texts"]["of alike edges are one at the box they share"] = function()
  local options = { head = "arrow", tail_label = "1", head_label = "*" }
  local edges = { { "A", "B", options }, { "A", "C", options } }
  eq(draw_edges("TB", edges), {
    "    ┌───┐",
    "    │ A │",
    "    └─┬─┘",
    "      │ 1",
    "  ┌───┴───┐",
    "  ▼ *     ▼ *",
    "┌───┐   ┌───┐",
    "│ B │   │ C │",
    "└───┘   └───┘",
  })
  eq(draw_edges("LR", edges), {
    "                ┌───┐",
    "          ┌─ * ►│ B │",
    "┌───┐     │     └───┘",
    "│ A ├─ 1 ─┤",
    "└───┘     │     ┌───┐",
    "          └─ * ►│ C │",
    "                └───┘",
  })
end

T["texts"]["longer than a box have room after it, and leave its size"] = function()
  local edges = {
    { "A", "B", { head = "arrow", tail_label = "名前 and more", head_label = "a long text" } },
    { "C", "D", { head = "one", tail_label = "x" } },
  }
  eq(draw_edges("TB", edges), {
    "┌───┐               ┌───┐",
    "│ A │               │ C │",
    "└─┬─┘               └─┬─┘",
    "  │ 名前 and more     │ x",
    "  │                   │",
    "  │                   ┿",
    "  ▼ a long text       ┿",
    "┌───┐               ┌───┐",
    "│ B │               │ D │",
    "└───┘               └───┘",
  })
  eq(draw_edges("BT", edges), {
    "┌───┐               ┌───┐",
    "│ B │               │ D │",
    "└───┘               └───┘",
    "  ▲ a long text       ┿",
    "  │                   ┿",
    "  │                   │",
    "  │ 名前 and more     │ x",
    "┌─┴─┐               ┌─┴─┐",
    "│ A │               │ C │",
    "└───┘               └───┘",
  })
end

T["texts"]["stay at their ends when an edge is turned around"] = function()
  local edges = {
    { "A", "B" },
    { "B", "A", { tail = "one", head = "open", tail_label = "at B", head_label = "at A" } },
  }
  eq(draw_edges("TB", edges), {
    "┌───┐",
    "│ A │",
    "└┬──┘",
    " │ ^ at A",
    " │ │",
    " │ ┿",
    " ▼ ┿ at B",
    "┌───┐",
    "│ B │",
    "└───┘",
  })
  eq(draw_edges("LR", edges), {
    "┌───┐                  ┌───┐",
    "│   ├─────────────────►│   │",
    "│ A │                  │ B │",
    "│   │< at A ─── at B ╂╂│   │",
    "└───┘                  └───┘",
  })
end

T["loops"] = MiniTest.new_set()

T["loops"]["have heads and texts at both ends"] = function()
  local edges = {
    { "A", "A", { tail = "one", head = "zero_or_more", tail_label = "1", head_label = "0..*", label = { "manages" } } },
    { "A", "A", { tail = "diamond", head_label = "x" } },
  }
  eq(draw_edges("TB", edges), {
    "┌───┐",
    "│   │╂╂ 1 ────┐",
    "│   │         │",
    "│   │      manages",
    "│   │         │",
    "│ A │>○ 0..* ─┘",
    "│   │",
    "│   │◆────┐",
    "│   │     │",
    "│   ├─ x ─┘",
    "└───┘",
  })
  eq(draw_edges("BT", edges), {
    "┌───┐",
    "│   ├─ x ─┐",
    "│   │     │",
    "│   │◆────┘",
    "│   │",
    "│ A │>○ 0..* ─┐",
    "│   │         │",
    "│   │      manages",
    "│   │         │",
    "│   │╂╂ 1 ────┘",
    "└───┘",
  })
  eq(draw_edges("LR", edges), {
    "┌───────────────────────────┐",
    "│             A             │",
    "└─────────────────────┬─────┘",
    " ┿ 1       v 0..*   ◆ │ x",
    " ┿         ○        └─┘",
    " └ manages ┘",
  })
  eq(draw_edges("RL", edges), {
    "┌───────────────────────┐",
    "│           A           │",
    "└─┬─────────────────────┘",
    "  │ x  ◆ v 0..*    ┿ 1",
    "  └────┘ ○         ┿",
    "         └ manages ┘",
  })
end

T["frames"] = MiniTest.new_set()

-- Two frames, one in the other, with an edge to the inner one and one to the box in it.
local function nested(direction)
  local graph = Graph.new(direction)
  local outer = assert(graph:add_subgraph("S"))
  local inner = assert(graph:add_subgraph("T", nil, outer))
  graph:add_node("B")
  graph:add_member(inner, "B")
  graph:add_edge("A", "T", { tail = "one", head = "zero_or_more", head_label = "n" })
  graph:add_edge("A", "B", { tail = "one", head = "one_or_more", head_label = "m" })
  return graph
end

T["frames"]["have room for the heads and texts at them and in them"] = function()
  eq(draw(nested("TB")):lines(), {
    "  ┌─────┐",
    "  │  A  │",
    "  └─────┘",
    "     ┿ ┿",
    "     ┿ ┿",
    "     │ └──┐",
    "     │    │",
    "     │    │",
    "┌────│────│─ S ───┐",
    "│    ○    │       │",
    "│    ^ n  │       │",
    "│ ┌───────│─ T ─┐ │",
    "│ │       ┿     │ │",
    "│ │       ^ m   │ │",
    "│ │ ┌───────┐   │ │",
    "│ │ │   B   │   │ │",
    "│ │ └───────┘   │ │",
    "│ │             │ │",
    "│ └─────────────┘ │",
    "│                 │",
    "└─────────────────┘",
  })
  eq(draw(nested("LR")):lines(), {
    "              ┌─ S ─────────────────┐",
    "              │                     │",
    "              │      ┌─ T ────────┐ │",
    "              │      │            │ │",
    "┌───┐         │      │      ┌───┐ │ │",
    "│ A │╂╂───────── n ○<│      │   │ │ │",
    "│   │╂╂┐      │      │      │ B │ │ │",
    "└───┘  └─────────────── m ╂<│   │ │ │",
    "              │      │      └───┘ │ │",
    "              │      │            │ │",
    "              │      └────────────┘ │",
    "              │                     │",
    "              └─────────────────────┘",
  })
  draw(nested("BT"))
  draw(nested("RL"))
end

T["model"] = MiniTest.new_set()

T["model"]["tells edges with other texts at their ends apart"] = function()
  local graph = Graph.new()
  eq(graph:add_edge("A", "B", { head_label = "1" }), true)
  eq(graph:add_edge("A", "B", { head_label = "1" }), false)
  eq(graph:add_edge("A", "B", { head_label = "2" }), true)
  eq(graph:add_edge("A", "B", { tail_label = "1" }), true)
  eq(graph:add_edge("A", "B", {}), true)
  -- An empty text is none.
  eq(graph:add_edge("A", "B", { head_label = "", tail_label = "" }), false)
  eq(#graph.edges, 4)
end

T["invariants"] = MiniTest.new_set()

-- How many graphs are generated: more of them is a longer search.
local ROUNDS = tonumber(vim.env.MERMAID_TEXT_ROUNDS) or 600

T["invariants"]["read the heads and the texts of the ends from the drawing"] = function()
  -- What check.problem() rests on: the reader must find what is drawn, not what was asked.
  for _, direction in ipairs(DIRECTIONS) do
    local graph = Graph.new(direction)
    graph:add_edge(
      "A",
      "B",
      { tail = "one", head = "zero_or_more", tail_label = "1", label = { "x" }, line = "dotted" }
    )
    graph:add_edge("B", "C", { tail = "triangle", tail_label = "p", head_label = "q" })
    graph:add_edge("C", "C", { tail = "diamond", head = "open", head_label = "r" })
    local canvas, boxes = draw(graph)
    local edges, found = check.read_edges(canvas, boxes)
    eq(edges, {
      'A(1){one}-{zero_or_more}B dotted "x"',
      "C(q)-{triangle}B(p)",
      "C(r){open}-{diamond}C",
    })
    eq(vim.tbl_values(found), { 2, 2, 2 })
  end
  -- An open arrowhead that points away from its box is no head, and neither are toes alone.
  local canvas = Canvas.new(neovim)
  canvas:box(0, 0, 5, 3)
  canvas:line(5, 1, 9, 1, "edge")
  canvas:arrow(5, 1, "right", "open")
  eq(check.read_edges(canvas, { { id = "A", x = 0, y = 0, width = 5, height = 3 } }), {})
end

T["invariants"]["hold for generated graphs"] = function()
  -- A generator of its own, so every run draws the same graphs.
  local state = 29
  local function random(max)
    state = (state * 16807) % 2147483647
    return state % max + 1
  end
  local function maybe(list, chance)
    return random(chance) == 1 and list[random(#list)] or nil
  end
  local texts = { "1", "0..*", "名前", "a long text", "1..n" }
  local lines = { "normal", "dotted", "thick" }
  local shapes = { "rect", "round", "stadium", "subroutine", "cylinder", "circle", "rhombus", "hexagon" }
  local undrawn = 0
  for round = 1, ROUNDS do
    local graph = Graph.new(DIRECTIONS[random(4)])
    local count = random(5) + 1
    local ends = {}
    for index = 1, count do
      ends[index] = "N" .. index
      graph:add_node(ends[index], nil, shapes[random(#shapes)])
    end
    if random(3) == 1 then
      local outer = assert(graph:add_subgraph("S"))
      local inner = assert(graph:add_subgraph("T", nil, outer))
      graph:add_member(inner, "N1")
      graph:add_member(random(2) == 1 and inner or outer, "N2")
      if count > 2 then
        vim.list_extend(ends, { "S", "T" })
      end
    end
    for index = 1, random(7) do
      local from, to = ends[random(#ends)], ends[random(#ends)]
      if not (graph:subgraph(from) and graph:subgraph(to)) then
        graph:add_edge(from, to, {
          head = maybe(NAMES, 2),
          tail = maybe(NAMES, 2),
          head_label = maybe(texts, 2),
          tail_label = maybe(texts, 2),
          label = random(3) == 1 and { "e" .. index } or nil,
          line = lines[random(3)],
          length = random(4) == 1 and 2 or 1,
        })
      end
    end
    local canvas, err = layout.draw(graph, neovim)
    if canvas then
      eq({ round, check.problem(graph) }, { round, nil })
    else
      eq({ round, err.kind }, { round, "unsupported" })
      undrawn = undrawn + 1
    end
  end
  -- An edge between a frame and what is beside or in it is not drawn (see lua/mermaid_text/layout.lua).
  eq(undrawn < ROUNDS / 4, true)
end

return T
