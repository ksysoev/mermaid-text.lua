-- The rows of boxes without any edge in drawings from top to bottom and bottom to top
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

-- The boxes and frames that `source` is drawn with, by id: those layout.draw() returns, whatever the type.
local function drawn_boxes(source)
  local draw = layout.draw
  local boxes, frames = {}, {}
  ---@type mermaid_text.Graph|nil
  local graph
  local function recorded(...)
    graph = ...
    local canvas, drawn, drawn_frames, notes = draw(...)
    if canvas then
      ---@cast drawn mermaid_text.layout.Box[]
      for _, box in ipairs(drawn) do
        boxes[box.id] = box
      end
      for _, frame in ipairs(drawn_frames or {}) do
        frames[frame.id] = frame
      end
    end
    return canvas, drawn, drawn_frames, notes
  end
  layout.draw = recorded
  local ok, diagram, err = pcall(mermaid.render, source, { measure = neovim })
  layout.draw = draw
  assert(ok, diagram)
  assert(diagram, err and err.message)
  return boxes, frames, assert(graph, "the type does not use the layout")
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

return T
