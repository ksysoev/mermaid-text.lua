---@brief The layout of mindmaps: a tree that grows to the right from its root, with branches of box-drawing lines.
---
---                 ┌─ Origins
---     ( mindmap )─┼─ Research ─┬─ On effectiveness
---                 └─ Tools     └─ On automatic creation
---
--- The nodes of one depth start in one column, and between two columns are the branches: a line out of the parent, one
--- down past its children and one to each of them, all at the middles of the nodes. The children of a node are below
--- each other in the order of the source, as close as what is below them allows: a leaf leaves the rows beside it to the
--- nodes below its siblings. Their parent is at the middle between the first and the last.
---
--- Nothing here calls itself, however deep the tree is: a node comes after its parent in the source, so a loop over
--- the nodes meets the parents first, and one from the end the children.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Canvas = require("mermaid_text.canvas")
local errors = require("mermaid_text.errors")

local M = {}

-- The borders of the shapes. A plain node has none.
---@type table<mermaid_text.mindmap.Shape, mermaid_text.canvas.Shape>
local BORDERS = { rect = "rect", round = "round", circle = "circle", hexagon = "hexagon" }

---A node, placed. Its rows are those of its own part of the tree until `place_rows()` is done.
---@class mermaid_text.mindmap.Item
---@field node mermaid_text.mindmap.Node
---@field children mermaid_text.mindmap.Item[]
---@field text_width integer
---@field width integer with its border
---@field height integer with its border
---@field x integer
---@field middle integer the row the branches meet it at
---@field offset integer the rows its part of the tree is moved down in that of its parent
---@field outline? mermaid_text.mindmap.Outline of its part of the tree; nil once its parent has it

---The nodes at the edges of a part of the tree, by their depth.
---@class mermaid_text.mindmap.Outline
---@field highest table<integer, mermaid_text.mindmap.Edge>
---@field lowest table<integer, mermaid_text.mindmap.Edge>

---@class mermaid_text.mindmap.Edge
---@field item mermaid_text.mindmap.Item
---@field row integer the first row of the highest node, the last one of the lowest

---@param node mermaid_text.mindmap.Node
---@param measure mermaid_text.Measure
---@return mermaid_text.mindmap.Item
local function new_item(node, measure)
  local text_width = 0
  for _, line in ipairs(node.label) do
    text_width = math.max(text_width, measure.width(line))
  end
  local plain = node.shape == "plain"
  return {
    node = node,
    children = {},
    text_width = text_width,
    width = plain and text_width or math.max(text_width, 1) + 4,
    height = #node.label + (plain and 0 or 2),
    x = 0,
    middle = 0,
    offset = 0,
  }
end

---The first row of `item`.
---@param item mermaid_text.mindmap.Item
---@return integer
local function top_of(item)
  return item.middle - math.floor((item.height - 1) / 2)
end

---The rows to leave blank between two nodes, one above the other. Two texts without a border need one when either has
---several lines, or these would read as one text.
---@param above mermaid_text.mindmap.Item
---@param below mermaid_text.mindmap.Item
---@return integer
local function gap_between(above, below)
  local plain = above.node.shape == "plain" and below.node.shape == "plain"
  return plain and math.max(above.height, below.height) > 1 and 1 or 0
end

---Place the children of `item` below each other, and `item` at their middle.
---@param item mermaid_text.mindmap.Item its children have their outlines
local function place_children(item)
  ---@type mermaid_text.mindmap.Outline
  local outline = { highest = {}, lowest = {} }
  for index, child in ipairs(item.children) do
    local part = child.outline
    ---@cast part mermaid_text.mindmap.Outline
    child.outline = nil
    if index > 1 then
      child.offset = -math.huge
      for depth, below in pairs(part.highest) do
        local above = outline.lowest[depth]
        if above then
          local first = above.row + 1 + gap_between(above.item, below.item)
          child.offset = math.max(child.offset, first - below.row)
        end
      end
    end
    for depth, edge in pairs(part.highest) do
      outline.highest[depth] = outline.highest[depth] or { item = edge.item, row = edge.row + child.offset }
    end
    for depth, edge in pairs(part.lowest) do
      outline.lowest[depth] = { item = edge.item, row = edge.row + child.offset }
    end
  end
  local first, last = item.children[1], item.children[#item.children]
  if first then
    item.middle = math.floor((first.offset + first.middle + last.offset + last.middle) / 2)
  end
  local top, depth = top_of(item), item.node.depth
  outline.highest[depth] = { item = item, row = top }
  outline.lowest[depth] = { item = item, row = top + item.height - 1 }
  item.outline = outline
end

---Give the nodes their rows, the first of them being 0.
---@param items mermaid_text.mindmap.Item[]
---@return integer height
local function place_rows(items)
  for index = #items, 1, -1 do
    place_children(items[index])
  end
  local first, last = math.huge, -math.huge
  local outline = items[1].outline
  ---@cast outline mermaid_text.mindmap.Outline
  for depth, edge in pairs(outline.highest) do
    first, last = math.min(first, edge.row), math.max(last, outline.lowest[depth].row)
  end
  ---@type table<mermaid_text.mindmap.Item, integer>
  local moved = { [items[1]] = -first }
  for _, item in ipairs(items) do
    item.middle = item.middle + moved[item]
    for _, child in ipairs(item.children) do
      moved[child] = moved[item] + child.offset
    end
  end
  return last - first + 1
end

---Give the nodes their columns.
---@param items mermaid_text.mindmap.Item[]
---@return table<integer, integer> trunks the x of the lines past the children of the nodes, by the depth of these nodes
---@return integer width
local function place_columns(items)
  -- The widest node of each depth. A text without a border has a blank on each side, but none before the root.
  ---@type table<integer, integer>
  local widths = {}
  for _, item in ipairs(items) do
    local depth = item.node.depth
    local blanks = item.node.shape ~= "plain" and 0 or depth == 0 and 1 or 2
    widths[depth] = math.max(widths[depth] or 0, item.width + blanks)
  end
  ---@type table<integer, integer>, table<integer, integer>
  local starts, trunks = { [0] = 0 }, {}
  for depth = 0, #widths do
    trunks[depth] = starts[depth] + widths[depth] + 1
    starts[depth + 1] = trunks[depth] + 2
  end
  local width = 0
  for _, item in ipairs(items) do
    local depth = item.node.depth
    item.x = starts[depth] + (item.node.shape == "plain" and depth > 0 and 1 or 0)
    width = math.max(width, item.x + item.width)
  end
  return trunks, width
end

---@param canvas mermaid_text.Canvas
---@param item mermaid_text.mindmap.Item
---@param measure mermaid_text.Measure
local function draw_node(canvas, item, measure)
  local node, top = item.node, top_of(item)
  local shape = BORDERS[node.shape]
  if not shape then
    for index, line in ipairs(node.label) do
      canvas:text(item.x, top + index - 1, line, "text")
    end
    return
  end
  canvas:box(item.x, top, item.width, item.height, shape)
  for index, line in ipairs(node.label) do
    local x = item.x + math.floor((item.width - measure.width(line)) / 2)
    canvas:text(x, top + index, line, "text")
  end
end

---Draw the lines from `item` to its children. A line that meets a border ends on it, one that meets a text without a
---border leaves a blank.
---@param canvas mermaid_text.Canvas
---@param item mermaid_text.mindmap.Item
---@param trunk integer
local function draw_branches(canvas, item, trunk)
  local children = item.children
  if #children == 0 then
    return
  end
  local right = item.x + item.width
  canvas:line(item.node.shape == "plain" and right + 1 or right - 1, item.middle, trunk, item.middle, "edge")
  canvas:line(trunk, children[1].middle, trunk, children[#children].middle, "edge")
  for _, child in ipairs(children) do
    canvas:line(trunk, child.middle, child.node.shape == "plain" and child.x - 2 or child.x, child.middle, "edge")
  end
end

---Draw a mindmap.
---@param diagram mermaid_text.mindmap.Diagram
---@param measure mermaid_text.Measure
---@param limits { rows: integer, columns: integer } the most rows and columns of the drawing
---@param title_rows integer the rows its title adds
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(diagram, measure, limits, title_rows)
  ---@type mermaid_text.mindmap.Item[]
  local items = {}
  for index, node in ipairs(diagram.nodes) do
    items[index] = new_item(node, measure)
    if node.parent then
      local siblings = items[node.parent].children
      siblings[#siblings + 1] = items[index]
    end
  end
  -- The columns first: a tree too deep for the limit is no work for the rows.
  local trunks, width = place_columns(items)
  if width > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(width))
  end
  local rows = place_rows(items) + title_rows
  if rows > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(rows))
  end
  local canvas = Canvas.new(measure)
  for _, item in ipairs(items) do
    draw_node(canvas, item, measure)
  end
  -- After all the nodes: where a branch ends on a border, the cell stays one of the node.
  for _, item in ipairs(items) do
    draw_branches(canvas, item, trunks[item.node.depth])
  end
  return canvas
end

return M
