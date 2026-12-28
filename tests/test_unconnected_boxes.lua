-- The rows of boxes and frames without any edge in drawings from top to bottom and bottom to top
-- (lua/mermaid_text/layout.lua): at most 120 columns wide each, in the order of the source.

local MiniTest = require("mini.test")

local Graph = require("mermaid_text.graph")
local layout = require("mermaid_text.layout")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local check = require("tests.check")

local eq = MiniTest.expect.equality

local ROW_WIDTH = 120

local T = MiniTest.new_set()

-- The boxes and frames that `source` is drawn with, by id: those layout.draw() returns, whatever the type, the graph
-- and the canvas.
local function drawn_boxes(source)
  local draw = layout.draw
  local boxes, frames = {}, {}
  ---@type mermaid_text.Graph|nil
  local graph
  ---@type mermaid_text.Canvas|nil
  local drawn_on
  local function recorded(...)
    graph = ...
    local canvas, drawn, drawn_frames, notes, rules = draw(...)
    drawn_on = canvas
    if canvas then
      ---@cast drawn mermaid_text.layout.Box[]
      for _, box in ipairs(drawn) do
        boxes[box.id] = box
      end
      for _, frame in ipairs(drawn_frames or {}) do
        frames[frame.id] = frame
      end
    end
    return canvas, drawn, drawn_frames, notes, rules
  end
  layout.draw = recorded
  local ok, diagram, err = pcall(mermaid.render, source, { measure = neovim })
  layout.draw = draw
  assert(ok, diagram)
  assert(diagram, err and err.message)
  return boxes, frames, assert(graph, "the type does not use the layout"), assert(drawn_on, "no canvas")
end

-- The rows that `list` of boxes stands in, in its order: a box that does not start after the one before it is the
-- first of a new row. Fails when a row is not below all of the one before it.
local function rows_of(list)
  local rows = {}
  local bottom, next_bottom, last = -1, -1, nil
  for _, box in ipairs(list) do
    if not last or box.x < last.x + last.width then
      rows[#rows + 1] = {}
      bottom = next_bottom
    end
    assert(box.y > bottom, ("%s is beside the row before it"):format(box.id))
    next_bottom = math.max(next_bottom, box.y + box.height - 1)
    table.insert(rows[#rows], box)
    last = box
  end
  return rows
end

local function row_width(row)
  return row[#row].x + row[#row].width - row[1].x
end

-- How many boxes each row has. Fails for a row that is too wide.
local function row_sizes(list)
  local sizes = {}
  for index, row in ipairs(rows_of(list)) do
    assert(#row == 1 or row_width(row) <= ROW_WIDTH, ("a row of %d columns"):format(row_width(row)))
    sizes[index] = #row
  end
  return sizes
end

-- The lines of `count` nodes with ids from `prefix`, each box 17 or 18 columns wide.
local function nodes(prefix, count)
  local lines = {}
  for index = 1, count do
    lines[index] = ("%s%d[Unconnected %s%d]"):format(prefix, index, prefix, index)
  end
  return table.concat(lines, "\n")
end

local function pick(boxes, prefix, count)
  local list = {}
  for index = 1, count do
    list[index] = boxes[prefix .. index]
  end
  return list
end

-- The lines of a subgraph `id` with `count` nodes in it, 26 columns wide for one and 21 more for each other one.
local function frame_of(id, count)
  return ("subgraph %s\n%s\nend"):format(id, nodes(id .. "_", count))
end

-- The lines of `count` subgraphs with ids from `prefix`, each 47 columns wide.
local function framed(prefix, count)
  local lines = {}
  for index = 1, count do
    lines[index] = frame_of(prefix .. index, 2)
  end
  return table.concat(lines, "\n")
end

-- The ids of `rows`, those of a row after each other.
local function ids_of(rows)
  return vim.tbl_map(function(row)
    return table.concat(
      vim.tbl_map(function(box)
        return box.id
      end, row),
      " "
    )
  end, rows)
end

-- The first cell with a line of an edge in `box`, its border included, or nil.
local function line_in(canvas, box)
  for y = box.y, box.y + box.height - 1 do
    for x = box.x, box.x + box.width - 1 do
      if select(2, canvas:get(x, y)) == "edge" then
        return ("%d,%d"):format(x, y)
      end
    end
  end
  return nil
end

local function draw(source)
  local boxes, frames, graph = drawn_boxes(source)
  eq(check.problem(graph), nil)
  return boxes, frames
end

for _, direction in ipairs({ "TD", "BT" }) do
  T[direction] = MiniTest.new_set()

  T[direction]["puts 20 nodes in rows, in the order of the source"] = function()
    local boxes = draw(("graph %s\n%s"):format(direction, nodes("n", 20)))
    eq(row_sizes(pick(boxes, "n", 20)), { 5, 5, 5, 5 })
  end

  T[direction]["fills the rows of a frame and of one nested in it on their own"] = function()
    local boxes, frames = draw(table.concat({
      "graph " .. direction,
      nodes("a", 7),
      "subgraph Outer",
      nodes("b", 8),
      "subgraph Inner",
      nodes("c", 11),
      "end",
      "end",
    }, "\n"))
    eq(row_sizes(pick(boxes, "a", 7)), { 5, 2 })
    eq(row_sizes(pick(boxes, "b", 8)), { 5, 3 })
    eq(row_sizes(pick(boxes, "c", 11)), { 5, 5, 1 })
    local inner, outer = frames.Inner, frames.Outer
    eq(inner.width <= ROW_WIDTH + 4, true)
    eq(inner.x > outer.x and inner.x + inner.width < outer.x + outer.width, true)
  end

  T[direction]["keeps the rows beside the connected nodes"] = function()
    local boxes = draw(table.concat({
      "graph " .. direction,
      nodes("n", 4),
      "A --> B --> C --> D",
      "A -- a label --> D",
      "B --> D",
      "n5[Unconnected n5]",
      "n6[Unconnected n6]",
      "n7[Unconnected n7]",
    }, "\n"))
    eq(row_sizes(pick(boxes, "n", 7)), { 5, 2 })
    for _, id in ipairs({ "A", "B", "C", "D" }) do
      eq(boxes[id].x + boxes[id].width < boxes.n1.x, true)
    end
  end

  T[direction]["keeps the boxes in their rows when links lead to and from their frame"] = function()
    local boxes, frames = draw(table.concat({
      "graph " .. direction,
      "A --> B --> S",
      "C -- a long label at the frame --> S",
      "S --> D --> E",
      "S -- another one --> F",
      "subgraph S",
      nodes("n", 9),
      "end",
    }, "\n"))
    eq(row_sizes(pick(boxes, "n", 9)), { 5, 4 })
    eq(frames.S.width <= ROW_WIDTH + 20, true)
  end

  T[direction]["gives a box wider than a row one of its own"] = function()
    local boxes = draw(table.concat({
      "graph " .. direction,
      "n1[one]",
      ("n2[%s]"):format(("wide "):rep(30)),
      "n3[three]",
      "n4[four]",
    }, "\n"))
    eq(row_sizes(pick(boxes, "n", 4)), { 1, 1, 2 })
  end

  T[direction]["starts a row at the 121st column"] = function()
    -- Two boxes and the 3 columns between them.
    local function sizes(width)
      local source = ("graph %s\nn1[%s]\nn2[%s]"):format(direction, ("a"):rep(56), ("b"):rep(width - 67))
      return row_sizes(pick(draw(source), "n", 2))
    end
    eq(sizes(120), { 2 })
    eq(sizes(121), { 1, 1 })
  end
end

for _, direction in ipairs({ "TD", "BT" }) do
  local set = MiniTest.new_set()
  T["frames " .. direction] = set

  -- The boxes and the frames of the diagram `lines`, both in one table.
  local function drawn(lines)
    local boxes, frames = draw(("graph %s\n%s"):format(direction, table.concat(lines, "\n")))
    return vim.tbl_extend("error", boxes, frames)
  end

  set["stand in rows, in the order of the source"] = function()
    local by_id = drawn({ framed("F", 7) })
    eq(row_sizes(pick(by_id, "F", 7)), { 2, 2, 2, 1 })
    for index = 1, 7 do
      eq(row_sizes(pick(by_id, ("F%d_"):format(index), 2)), { 2 })
    end
  end

  set["share the rows with the boxes beside them"] = function()
    local by_id = drawn({ "n1[one]", framed("F", 2), "n2[two]", "n3[three]", frame_of("F3", 3), "n4[four]" })
    local list = { by_id.n1, by_id.F1, by_id.F2, by_id.n2, by_id.n3, by_id.F3, by_id.n4 }
    eq(ids_of(rows_of(list)), { "n1 F1 F2 n2", "n3 F3 n4" })
    eq(#row_sizes(list), 2)
  end

  set["stand where they are first named"] = function()
    -- `n1` is named before the frame it is in, and `F2` before the box after it.
    local by_id =
      drawn({ "n1[one]", "n2[two]", "subgraph F1", "n1", nodes("a", 4), "end", "F2", "n3", frame_of("F2", 2) })
    eq(ids_of(rows_of({ by_id.n2, by_id.F1, by_id.F2, by_id.n3 })), { "n2 F1", "F2 n3" })
  end

  set["stand after the boxes before them, beside a subgraph with a direction of its own"] = function()
    -- A node of `D` is named before all of them.
    local by_id = drawn({ "a", nodes("n", 3), framed("F", 2), "subgraph D\ndirection LR\na --> d\nend" })
    eq(ids_of(rows_of({ by_id.n1, by_id.n2, by_id.n3, by_id.F1, by_id.F2, by_id.D })), { "n1 n2 n3 F1", "F2 D" })
  end

  set["with rows in it alone in the diagram is not crossed by a link"] = function()
    for _, link in ipairs({ "Z --> p1", "p1 --> Z" }) do
      local lines =
        { "graph " .. direction, "subgraph P", nodes("p", 7), "end", "subgraph O", nodes("q", 6), "end", link }
      local boxes, frames, _, canvas = drawn_boxes(table.concat(lines, "\n"))
      eq(row_sizes(pick(boxes, "q", 6)), { 5, 1 })
      eq(line_in(canvas, frames.O), nil)
    end
  end

  set["with rows in it leaves the boxes beside it where they were"] = function()
    -- No link runs through it, so it spans the ranks of the others.
    local by_id = drawn({ "A --> B --> C --> D", "subgraph O", nodes("n", 20), "end" })
    eq(row_sizes(pick(by_id, "n", 20)), { 5, 5, 5, 5 })
    for index, id in ipairs(direction == "TD" and { "A", "B", "C", "D" } or { "D", "C", "B", "A" }) do
      eq(by_id[id].y, by_id["n" .. 5 * index].y)
    end
  end

  set["leave a link beside them straight"] = function()
    -- As boxes in rows do.
    for _, rest in ipairs({ framed("F", 5), nodes("n", 14) }) do
      local source = ("graph %s\nA <-- Uses --> B\nB --> C\nsubgraph O\nC\n%s\nend"):format(direction, rest)
      local boxes, frames = draw(source)
      eq(boxes.A.x, boxes.B.x)
      eq(boxes.A.x + boxes.A.width < frames.O.x, true)
      -- No line is on the other side of the frame.
      eq(assert(mermaid.render(source, { measure = neovim })).width, frames.O.x + frames.O.width)
    end
  end

  set["stand in rows in another frame"] = function()
    local by_id = drawn({ "subgraph Outer", framed("F", 3), "n1[one]", "end", framed("G", 2) })
    eq(ids_of(rows_of({ by_id.F1, by_id.F2, by_id.F3, by_id.n1 })), { "F1 F2", "F3 n1" })
    -- The outer frame is as wide as its rows, with its border.
    eq(by_id.Outer.width, 101)
    eq(ids_of(rows_of({ by_id.Outer, by_id.G1, by_id.G2 })), { "Outer", "G1 G2" })
  end

  set["stand in rows beside a connected part"] = function()
    local by_id = drawn({
      "A --> B -- a label --> C --> D",
      framed("F", 3),
      "A --> D",
      "subgraph Outer",
      framed("G", 3),
      "X --> Y",
      "end",
      "D --> Outer",
      "C --> X",
    })
    eq(row_sizes(pick(by_id, "F", 3)), { 2, 1 })
    eq(row_sizes(pick(by_id, "G", 3)), { 2, 1 })
    for _, id in ipairs({ "A", "B", "C", "D" }) do
      eq(by_id[id].x + by_id[id].width < by_id.F1.x, true)
    end
  end

  set["stay among the connected boxes with a link to them or in them"] = function()
    -- Each link, and which of the five frames beside each other are still in the rows.
    for link, rest in pairs({
      ["A --> F2"] = { "F1 F3", "F4 F5" },
      ["F2 --> A"] = { "F1 F3", "F4 F5" },
      ["A --> F2_1"] = { "F1 F3", "F4 F5" },
      ["F2_1 --> F2_2"] = { "F1 F3", "F4 F5" },
      ["F2_1 --> F2_1"] = { "F1 F3", "F4 F5" },
      ["F2 --> F4"] = { "F1 F3", "F5" },
    }) do
      local by_id = drawn({ framed("F", 5), link })
      local list = {}
      for index = 1, 5 do
        if link:find("F" .. index, 1, true) then
          eq(by_id["F" .. index].x < by_id.F1.x, true)
        else
          list[#list + 1] = by_id["F" .. index]
        end
      end
      eq(ids_of(rows_of(list)), rest)
    end
  end

  set["stay among the connected boxes with a link in a frame nested in them"] = function()
    local by_id = drawn({
      "subgraph Outer",
      frame_of("F0", 2),
      "subgraph Inner",
      "a --> b",
      "end",
      "end",
      framed("F", 3),
    })
    eq(by_id.Outer.x < by_id.F1.x, true)
    eq(row_sizes(pick(by_id, "F", 3)), { 2, 1 })
  end

  set["have a row of their own when they are wider than one"] = function()
    local wide = ("subgraph Wide\nw[%s]\nend"):format(("w"):rep(130))
    local by_id = drawn({ "n1", wide, framed("F", 2) })
    eq(by_id.Wide.width, 138)
    eq(ids_of(rows_of({ by_id.n1, by_id.Wide, by_id.F1, by_id.F2 })), { "n1", "Wide", "F1 F2" })
  end

  set["start a row at the 121st column"] = function()
    -- A frame of 47 columns and one around a box of 4 columns and its text, 8 with the border, and 3 between them.
    local function rows(width)
      local by_id = drawn({ frame_of("F1", 2), ("subgraph F2\na[%s]\nend"):format(("a"):rep(width - 58)) })
      eq(by_id.F1.width + 3 + by_id.F2.width, width)
      return #rows_of({ by_id.F1, by_id.F2 })
    end
    eq(rows(120), 1)
    eq(rows(121), 2)
  end

  set["with a direction of their own stand in the rows too"] = function()
    local lines = {}
    for index = 1, 3 do
      lines[index] = ("subgraph F%d\ndirection LR\na%d[A long text in it] --> b%d[Another one]\nend"):format(
        index,
        index,
        index
      )
    end
    local by_id = drawn({ table.concat(lines, "\n"), framed("G", 2) })
    local list = { by_id.F1, by_id.F2, by_id.F3, by_id.G1, by_id.G2 }
    eq(row_sizes(list), { 2, 2, 1 })
    eq(by_id.a1.y, by_id.b1.y)
  end

  set["around one with a direction of its own and a link stay among the connected boxes"] = function()
    local by_id = drawn({
      "subgraph Outer",
      "subgraph Inner",
      "direction LR",
      "a --> b",
      "end",
      "n",
      "end",
      framed("F", 3),
    })
    eq(row_sizes(pick(by_id, "F", 3)), { 2, 1 })
    eq(by_id.Outer.x < by_id.F1.x, true)
  end
end

T["leaves the frames that fit in one row where they were"] = function()
  local source = "graph TD\nA --> B\nn1\nsubgraph F1\na\nend\nsubgraph F2\nb\nc\nend"
  eq(assert(mermaid.render(source, { measure = neovim })).lines, {
    "                 ┌─ F1 ──┐   ┌─ F2 ──────────┐",
    "                 │       │   │               │",
    "┌───┐   ┌────┐   │ ┌───┐ │   │ ┌───┐   ┌───┐ │",
    "│ A │   │ n1 │   │ │ a │ │   │ │ b │   │ c │ │",
    "└─┬─┘   └────┘   │ └───┘ │   │ └───┘   └───┘ │",
    "  │              │       │   │               │",
    "  │              └───────┘   └───────────────┘",
    "  │",
    "  ▼",
    "┌───┐",
    "│ B │",
    "└───┘",
  })
end

T["leaves the frames of a drawing from left to right in one column"] = function()
  for _, direction in ipairs({ "LR", "RL" }) do
    local _, frames = draw(("graph %s\n%s"):format(direction, framed("F", 6)))
    for index = 2, 6 do
      eq(frames["F" .. index].x, frames.F1.x)
      eq(frames["F" .. index].y > frames["F" .. index - 1].y, true)
    end
  end
end

T["leaves the frames in a lane beside each other"] = function()
  local _, frames = drawn_boxes("swimlane TD\nsubgraph Lane\n" .. framed("F", 4) .. "\nend")
  eq(#rows_of(pick(frames, "F", 4)), 1)
end

T["leaves the regions of a state beside each other in its frame"] = function()
  local lines = { "stateDiagram-v2" }
  for index = 1, 3 do
    lines[#lines + 1] = ("state F%d {\na%d\nb%d\n--\nc%d\nd%d\n}"):format(index, index, index, index, index)
    lines[#lines + 1] = ('state "%s" as n%d'):format(("x"):rep(40), index)
  end
  local boxes, frames, graph = drawn_boxes(table.concat(lines, "\n"))
  eq(check.problem(graph), nil)
  local list = { frames.F1, boxes.n1, frames.F2, boxes.n2, frames.F3, boxes.n3 }
  eq(ids_of(rows_of(list)), { "F1 n1", "F2 n2", "F3 n3" })
  eq(row_sizes({ boxes.a1, boxes.b1, boxes.c1, boxes.d1 }), { 4 })
end

T["fills rows in the regions of a state that is drawn by itself"] = function()
  -- From top to bottom, in a diagram from left to right.
  local lines = { "stateDiagram-v2", "direction LR", "state Both {" }
  for index = 1, 8 do
    lines[#lines + 1] = ('state "An unconnected state" as n%d'):format(index)
  end
  vim.list_extend(lines, { "state F {", "a", "}", "--", "b", "}" })
  local boxes, frames, graph = drawn_boxes(table.concat(lines, "\n"))
  eq(check.problem(graph), nil)
  local list = pick(boxes, "n", 8)
  list[9] = frames.F
  eq(row_sizes(list), { 4, 5 })
end

T["starts every row at one column"] = function()
  local boxes = draw("graph TD\nA --> B --> C\n" .. nodes("n", 14))
  local starts = vim.tbl_map(function(row)
    return row[1].x
  end, rows_of(pick(boxes, "n", 14)))
  eq(starts, { starts[1], starts[1], starts[1] })
end

T["moves the rows of a frame to its last rank with the frame's links"] = function()
  local boxes, frames = draw(table.concat({
    "graph TD",
    "A --> B --> C --> D --> E",
    "S --> F",
    "subgraph S",
    "E",
    nodes("n", 7),
    "end",
  }, "\n"))
  eq(row_sizes(pick(boxes, "n", 7)), { 5, 2 })
  eq(frames.S.y > boxes.C.y, true)
end

T["keeps the rows of a frame next to the links to it and to what is beside it"] = function()
  local frame = "subgraph S\n" .. nodes("n", 9) .. "\nend\n"
  for _, direction in ipairs({ "TD", "BT" }) do
    for _, links in ipairs({
      "X --> S\nX --> Y",
      "X --> S\nX --> Y\nX --> Z\nS --> Q\nY --> Q",
      "S --> X\nY --> X",
      "X --> S\nX -- label --> Y\nS --> Y",
    }) do
      local boxes, frames = draw(("graph %s\n%s%s"):format(direction, frame, links))
      eq(row_sizes(pick(boxes, "n", 9)), { 5, 4 })
      eq(frames.S.width <= ROW_WIDTH, true)
      eq(boxes.Y.x - (frames.S.x + frames.S.width) <= 3, true)
    end
  end
end

T["forks and joins the links of a frame at one place"] = function()
  for _, direction in ipairs({ "TD", "BT" }) do
    -- The links, and how many heads they are drawn with.
    for links, heads in pairs({ ["S --> A & B & C"] = 3, ["A & B & C --> S"] = 1 }) do
      local source = ("graph %s\n%s\nsubgraph S\n%s\nend"):format(direction, links, nodes("n", 9))
      local _, frames = draw(source)
      -- The rows are 102 columns, and the point of the links before them takes 3.
      eq(frames.S.width, 109)
      local drawing = table.concat(assert(mermaid.render(source, { measure = neovim })).lines, "\n")
      eq(select(2, drawing:gsub(direction == "TD" and "▼" or "▲", "")), heads)
    end
  end
end

T["keeps links that look different apart at a frame"] = function()
  draw("graph TD\nA --> S\nB -.-> S\nC --o S\nS --> D\nS ==> E\nsubgraph S\n" .. nodes("n", 9) .. "\nend")
end

T["leaves one blank row above the rows in a region"] = function()
  local lines = { "stateDiagram-v2", "state Both {" }
  for index = 1, 8 do
    lines[#lines + 1] = ('state "An unconnected state" as n%d'):format(index)
  end
  vim.list_extend(lines, { "--", "A --> B", "}" })
  local boxes, frames, graph = drawn_boxes(table.concat(lines, "\n"))
  eq(check.problem(graph), nil)
  eq(row_sizes(pick(boxes, "n", 8)), { 4, 4 })
  eq(boxes.n1.y, frames.Both.y + 2)
end

T["moves a note with its box"] = function()
  local lines = { "stateDiagram-v2" }
  local ids = {}
  for index = 1, 8 do
    ids[index] = "State" .. index
    lines[#lines + 1] = ids[index]
    lines[#lines + 1] = ("note right of %s : a note of this state"):format(ids[index])
  end
  local boxes, _, graph = drawn_boxes(table.concat(lines, "\n"))
  eq(check.problem(graph), nil)
  local list = vim.tbl_map(function(id)
    return boxes[id]
  end, ids)
  -- Each box is 10 columns, and its note 26 more.
  eq(row_sizes(list), { 3, 3, 2 })
end

T["crosses no links beside the rows that need not cross"] = function()
  local links = { "n6 --> n2 & n4", "n2 --> n7 & n1", "n5 --> n7", "n1 --> n4 --> n3" }
  local lines = { "flowchart BT" }
  for index, width in ipairs({ 9, 12, 7, 15, 8, 19, 10, 13, 17, 11, 9, 14, 18, 7 }) do
    lines[#lines + 1] = ("n%d[%s]"):format(index, ("x"):rep(width))
  end
  vim.list_extend(lines, links)
  local drawing = table.concat(assert(mermaid.render(table.concat(lines, "\n"), { measure = neovim })).lines, "\n")
  eq(select(2, drawing:gsub("│┐", "")) + select(2, drawing:gsub("┘│", "")), 0)
end

T["counts a link from a node to itself as a relation"] = function()
  local lines = { "graph TD" }
  for index = 1, 8 do
    lines[#lines + 1] = ("n%d[A node with a loop] --> n%d"):format(index, index)
  end
  eq(#rows_of(pick(draw(table.concat(lines, "\n")), "n", 8)), 1)
end

-- For each type of the layout, the line of an unconnected box with the id `Box<n>`.
local TYPES = {
  flowchart = { "graph TD", "Box%d[An unconnected box]" },
  state = { "stateDiagram-v2", 'state "An unconnected box" as Box%d' },
  class = { "classDiagram", 'class Box%d["An unconnected box"]' },
  er = { "erDiagram", 'Box%d["An unconnected box"]' },
  requirement = { "requirementDiagram", "element Box%d {\ntype: an unconnected box\n}" },
  usecase = { "usecase\ndirection TB", "Box%d(An unconnected box)" },
  agentflow = { "agentflow TB", 'Box%d["An unconnected box"]' },
  c4 = { "C4Context", 'System(Box%d, "An unconnected box")' },
  c4_beta = { "c4-beta", 'softwareSystem Box%d "An unconnected box"' },
}

for name, spec in pairs(TYPES) do
  T["works in the type " .. name] = function()
    local lines = { spec[1] }
    for index = 1, 12 do
      lines[#lines + 1] = spec[2]:format(index)
    end
    local boxes, _, graph = drawn_boxes(table.concat(lines, "\n"))
    local list = vim.tbl_map(function(node)
      return boxes[node.id]
    end, graph.nodes)
    eq(#list, 12)
    eq(#row_sizes(list) > 1, true)
  end
end

-- For the types with frames, a diagram of a frame, a box, another frame and another box. Where the syntax lets it, the
-- boxes in the frames are named before all of them.
local WIDE = ("w"):rep(40)
local FRAME_TYPES = {
  flowchart = [[
graph TD
a[W]
b[W]
subgraph F1
a
end
n1[W]
subgraph F2
b
end
n2]],
  state = [[
stateDiagram-v2
state "W" as a
state "W" as b
state F1 {
a
}
state "W" as n1
state F2 {
b
}
n2]],
  class = [[
classDiagram
class a["W"]
class b["W"]
namespace F1 {
class a
}
class n1["W"]
namespace F2 {
class b
}
class n2]],
  er = [[
erDiagram
direction TB
a["W"]
b["W"]
subgraph F1
a
end
n1["W"]
subgraph F2
b
end
n2]],
  agentflow = [[
agentflow TB
a["W"]
b["W"]
flow F1
a
end
n1["W"]
flow F2
b
end
n2]],
  usecase = [[
usecase
direction TB
systemBoundary F1
a(W)
end
n1(W)
systemBoundary F2
b(W)
end
n2(two)]],
  c4 = [[
C4Context
Boundary(F1, "one") {
System(a, "W")
}
System(n1, "W")
Boundary(F2, "two") {
System(b, "W")
}
System(n2, "x")]],
  c4_beta = [[
c4-beta
softwareSystem F1 "one" {
container a "W"
}
softwareSystem n1 "W"
softwareSystem F2 "two" {
container b "W"
}
softwareSystem n2 "x"]],
}

for name, source in pairs(FRAME_TYPES) do
  T["puts frames in the order of the source in the type " .. name] = function()
    local boxes, frames, graph = drawn_boxes((source:gsub("W", WIDE)))
    eq(check.problem(graph), nil)
    -- The ids of some types have more before the name.
    local by_name = {}
    for id, box in pairs(vim.tbl_extend("error", boxes, frames)) do
      by_name[id:match("%w+$")] = box
    end
    local list = { by_name.F1, by_name.n1, by_name.F2, by_name.n2 }
    eq(#list, 4)
    local rows = rows_of(list)
    eq({ #rows, #rows[1], #rows[2] }, { 2, 2, 2 })
  end
end

for _, direction in ipairs({ "LR", "RL" }) do
  T["leaves the boxes of a drawing " .. direction .. " in one column"] = function()
    local boxes = draw(("graph %s\n%s"):format(direction, nodes("n", 20)))
    for index = 2, 20 do
      eq(boxes["n" .. index].y, boxes["n" .. index - 1].y + 4)
    end
  end
end

T["leaves the boxes of a lane in one row"] = function()
  local boxes = drawn_boxes("swimlane TD\nsubgraph Lane\n" .. nodes("n", 10) .. "\nend")
  eq(#rows_of(pick(boxes, "n", 10)), 1)
end

-- A graph with wide unconnected nodes, in frames or not, and a few linked ones; links lead to frames too.
local function random_graph(random, direction)
  local graph = Graph.new(direction)
  local frames = {}
  for index = 1, random(0, 4) do
    local parent = frames[random(1, 4)]
    frames[index] = assert(graph:add_subgraph("S" .. index, { "Frame " .. index }, parent))
  end
  local linked = {}
  for index = 1, random(8, 30) do
    local id = "N" .. index
    local plain = random(1, 4) == 1
    graph:add_node(id, { ("x"):rep(plain and 1 or random(5, 60)), random(1, 4) == 1 and "two" or nil })
    if plain then
      linked[#linked + 1] = id
    end
    local frame = frames[random(1, 5)]
    if frame then
      graph:add_member(frame, id)
    end
  end
  for _, frame in ipairs(frames) do
    -- A frame without a node is no graph a parser makes.
    local id = "In" .. frame.id
    graph:add_node(id, { ("y"):rep(random(1, 40)) })
    graph:add_member(frame, id)
    if random(1, 3) == 1 then
      linked[#linked + 1] = frame.id
    end
  end
  for _ = 1, #linked > 1 and random(0, 6) or 0 do
    local from, to = linked[random(1, #linked)], linked[random(1, #linked)]
    if from ~= to then
      graph:add_edge(from, to, { label = random(1, 4) == 1 and { "label" } or nil })
    end
  end
  return graph
end

for _, direction in ipairs({ "TB", "BT" }) do
  T["hold the invariants in generated graphs drawn " .. direction] = function()
    local seed = 20260111
    local function random(low, high)
      seed = (seed * 1103515245 + 12345) % 2147483648
      return low + math.floor(seed / 65536) % (high - low + 1)
    end
    local drawn, wrapped = 0, 0
    for case = 1, 150 do
      local graph = random_graph(random, direction)
      local canvas, boxes = layout.draw(graph, neovim)
      if canvas then
        ---@cast boxes mermaid_text.layout.Box[]
        drawn = drawn + 1
        local context = ("case %d\n%s"):format(case, table.concat(canvas:lines(), "\n"))
        local found = check.problem(graph)
        if found then
          error(found .. ", " .. context, 0)
        end
        local connected, groups = {}, {}
        for _, edge in ipairs(graph.edges) do
          connected[edge.from], connected[edge.to] = true, true
        end
        for _, box in ipairs(boxes) do
          if not connected[box.id] then
            local frame = graph:subgraph_of(box.id)
            local key = frame and frame.id or ""
            groups[key] = groups[key] or {}
            table.insert(groups[key], box)
          end
        end
        for _, group in pairs(groups) do
          local width = -3
          for _, box in ipairs(group) do
            width = width + box.width + 3
          end
          if width > ROW_WIDTH then
            wrapped = wrapped + 1
            local ok, sizes = pcall(row_sizes, group)
            if not ok or #sizes < 2 then
              error(tostring(sizes) .. ", " .. context, 0)
            end
          end
        end
      else
        ---@cast boxes mermaid_text.Error
        eq(boxes.kind, "unsupported")
      end
    end
    -- The others have a link that would not end at its frame.
    eq(drawn > 100, true)
    eq(wrapped > 100, true)
  end
end

-- A graph with frames in frames, up to three deep, in any order with wide nodes, and a few links between nodes and
-- frames.
local function random_frames(random, direction)
  local graph = Graph.new(direction)
  local count, ends = 0, {}
  local function fill(parent, depth)
    for _ = 1, random(1, 5) do
      count = count + 1
      if depth < 3 and random(1, 2) == 1 then
        local inner = assert(graph:add_subgraph("S" .. count, { ("s"):rep(random(1, 30)) }, parent))
        ends[#ends + 1] = inner.id
        fill(inner, depth + 1)
      else
        local id = "N" .. count
        graph:add_node(id, { ("x"):rep(random(1, 40)) })
        ends[#ends + 1] = id
        if parent then
          graph:add_member(parent, id)
        end
      end
    end
  end
  fill(nil, 0)
  for _ = 1, #ends > 1 and random(0, 3) or 0 do
    local from, to = ends[random(1, #ends)], ends[random(1, #ends)]
    local from_frame, to_frame = graph:subgraph(from), graph:subgraph(to)
    local from_in, to_in = from_frame or graph:subgraph_of(from), to_frame or graph:subgraph_of(to)
    -- No link of a parser is between a frame and what is in it.
    local within = from_frame and Graph.within(to_in, from_frame) or to_frame and Graph.within(from_in, to_frame)
    if not within then
      graph:add_edge(from, to)
    end
  end
  return graph
end

-- The ids of the nodes and frames of `graph` that no edge is at, nor at anything in them, in the order they were
-- added in, by the frame around them.
local function unconnected_ids(graph)
  local connected = {}
  for _, edge in ipairs(graph.edges) do
    for _, id in ipairs({ edge.from, edge.to }) do
      connected[id] = true
      local subgraph = graph:subgraph(id) or graph:subgraph_of(id)
      while subgraph do
        connected[subgraph.id] = true
        subgraph = subgraph.parent
      end
    end
  end
  local groups = {}
  local function add(id, parent)
    if not connected[id] then
      local key = parent and parent.id or ""
      groups[key] = groups[key] or {}
      table.insert(groups[key], id)
    end
  end
  for _, node in ipairs(graph.nodes) do
    add(node.id, graph:subgraph_of(node.id))
  end
  for _, subgraph in ipairs(graph.subgraphs) do
    add(subgraph.id, subgraph.parent)
  end
  for _, ids in pairs(groups) do
    table.sort(ids, function(a, b)
      return tonumber(a:sub(2)) < tonumber(b:sub(2))
    end)
  end
  return groups
end

for _, direction in ipairs({ "TB", "BT" }) do
  T["put generated frames in rows, drawn " .. direction] = function()
    local seed = 20261228
    local function random(low, high)
      seed = (seed * 1103515245 + 12345) % 2147483648
      return low + math.floor(seed / 65536) % (high - low + 1)
    end
    local drawn, wrapped = 0, 0
    for case = 1, 150 do
      local graph = random_frames(random, direction)
      local canvas, boxes, frames = layout.draw(graph, neovim)
      if canvas then
        ---@cast boxes mermaid_text.layout.Box[]
        ---@cast frames mermaid_text.layout.Frame[]
        drawn = drawn + 1
        local context = ("case %d\n%s"):format(case, table.concat(canvas:lines(), "\n"))
        local found = check.problem(graph)
        if found then
          error(found .. ", " .. context, 0)
        end
        local by_id = {}
        for _, box in ipairs(vim.list_extend(vim.list_extend({}, boxes), frames)) do
          by_id[box.id] = box
        end
        for _, ids in pairs(unconnected_ids(graph)) do
          for _, id in ipairs(ids) do
            local crossed = graph:subgraph(id) and line_in(canvas, by_id[id])
            if crossed then
              error(("a line is in %s at %s, %s"):format(id, crossed, context), 0)
            end
          end
          local width = -3
          local group = vim.tbl_map(function(id)
            width = width + by_id[id].width + 3
            return by_id[id]
          end, ids)
          if #group > 1 and width > ROW_WIDTH then
            wrapped = wrapped + 1
            local ok, sizes = pcall(row_sizes, group)
            if not ok or #sizes < 2 then
              error(tostring(sizes) .. ", " .. context, 0)
            end
          end
        end
      else
        ---@cast boxes mermaid_text.Error
        eq(boxes.kind, "unsupported")
      end
    end
    eq(drawn > 100, true)
    eq(wrapped > 100, true)
  end
end

return T
