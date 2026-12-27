---@brief The layout of block diagrams: the grid of a mermaid_text.BlockDiagram as a canvas. The author of the
--- diagram chooses the place of every block, so there is nothing to arrange: a grid has columns of one width, that
--- of its widest block, and rows as high as their highest one, and a block fills its cells. A block with blocks
--- in it is a frame with a grid of its own.
---
--- The links are routed between the blocks (lua/mermaid_text/block_router.lua). First with little room
--- between them; when a link finds no path, or its label no place, everything is laid out again with more
--- room, up to the last of LEVELS. What is still left then is not drawn: an error, never a wrong drawing.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local block_router = require("mermaid_text.block_router")
local canvas = require("mermaid_text.canvas")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local M = {}

---What a shape adds to a box, and where lines may meet it.
---@class mermaid_text.block.ShapeMetrics
---@field width integer cells for its extra lines
---@field height integer
---@field across integer how far from the ends of the top and the bottom side a line stays
---@field sides boolean whether a line meets any row of the left and the right side, not only those in the middle

---@type table<mermaid_text.Shape, mermaid_text.block.ShapeMetrics>
local SHAPES = {
  rect = { width = 0, height = 0, across = 1, sides = true },
  round = { width = 0, height = 0, across = 1, sides = true },
  stadium = { width = 0, height = 0, across = 1, sides = false },
  rhombus = { width = 0, height = 0, across = 1, sides = false },
  subroutine = { width = 2, height = 0, across = 2, sides = true },
  cylinder = { width = 0, height = 1, across = 1, sides = true },
  circle = { width = 0, height = 0, across = 2, sides = false },
  hexagon = { width = 0, height = 0, across = 2, sides = false },
}

---The room around blocks: the blank cells between two columns and between two rows, and those between a frame
---and what is in it.
---@class mermaid_text.block.Spacing
---@field across integer
---@field down integer
---@field pad_across integer
---@field pad_down integer

---The spacing where no link starts or ends.
---@type mermaid_text.block.Spacing
local TIGHT = { across = 2, down = 1, pad_across = 1, pad_down = 0 }

---A try to lay the diagram out.
---@class mermaid_text.block.Level
---@field spacing mermaid_text.block.Spacing where links are
---@field wide? boolean whether columns are far enough apart for the labels
---@field high? boolean whether rows are
---@field detours? boolean whether a link whose shortest path has no place for its label may take a longer one
---@field grow integer how much larger blocks with many links are

-- The first levels are as close as a line and its head allow, with room for labels only where they need it.
---@type mermaid_text.block.Spacing
local CLOSE = { across = 4, down = 2, pad_across = 2, pad_down = 1 }

---@type mermaid_text.block.Level[]
local LEVELS = {
  { spacing = CLOSE, grow = 0 },
  { spacing = CLOSE, grow = 0, high = true },
  { spacing = CLOSE, grow = 0, wide = true },
  { spacing = CLOSE, grow = 0, wide = true, high = true },
  { spacing = CLOSE, grow = 0, wide = true, high = true, detours = true },
  {
    spacing = { across = 6, down = 4, pad_across = 4, pad_down = 2 },
    grow = 1,
    wide = true,
    high = true,
    detours = true,
  },
  {
    spacing = { across = 10, down = 6, pad_across = 6, pad_down = 4 },
    grow = 2,
    wide = true,
    high = true,
    detours = true,
  },
  {
    spacing = { across = 16, down = 10, pad_across = 10, pad_down = 7 },
    grow = 3,
    wide = true,
    high = true,
    detours = true,
  },
}

-- How many paths a link with a label tries at a level with detours.
local PATHS = 6

-- How often a level is tried: a link without room goes first in the next try.
local TRIES = 8
-- With more links than this left to route, or in all, trying a level in other ways takes too long.
local MANY = 20
-- The cells the searches of one drawing may look at, all together. It bounds the time of a drawing.
local STEPS = 1000000
-- The blank cells around the grid for links that go around it: these, and one more for each link up to LANES.
local MARGIN = 3
local LANES = 12

-- What a port away from the middle of its side costs, by its distance: a little more than walking there, up to
-- FAR cells, and little more further on, as a straight line is better than one from the middle.
local PORT_STEP = 7
local FAR = 6

-- The names of the router's ways, by their number, as the canvas has them.
---@type mermaid_text.canvas.Direction[]
local NAMES = { "up", "right", "down", "left" }

---A block with its size and place.
---@class mermaid_text.block.Item
---@field block mermaid_text.block.Block
---@field width integer
---@field height integer
---@field x integer
---@field y integer
---@field column integer its place in the grid around it, from 0
---@field row integer
---@field span integer the columns it takes, no more than are left in its row
---@field label_width integer
---@field title string|nil of a composite
---@field grid mermaid_text.block.Grid|nil of a composite

---@class mermaid_text.block.Grid
---@field items mermaid_text.block.Item[] without the spaces
---@field columns integer
---@field rows integer
---@field column_width integer
---@field heights table<integer, integer> by row, from 0: the height of its highest block; nil for a row of spaces
---@field spacing mermaid_text.block.Spacing

---A diagram being laid out.
---@class mermaid_text.block.Layout
---@field diagram mermaid_text.BlockDiagram
---@field measure mermaid_text.Measure
---@field max_rows integer
---@field max_columns integer
---@field title_rows integer the rows above the drawing
---@field level mermaid_text.block.Level
---@field spacing mermaid_text.block.Spacing where links are
---@field linked table<mermaid_text.block.Block, boolean> the composites with an end of a link in them
---@field degrees table<mermaid_text.block.Block, integer> the ends of links at each block
---@field labels table<mermaid_text.block.Edge, { width: integer, height: integer }>
---@field items table<mermaid_text.block.Block, mermaid_text.block.Item>
---@field order mermaid_text.block.Item[] all of them, a frame before what is in it
local Layout = {}
Layout.__index = Layout

-- The rows of a row of the grid that has only spaces: those of a box with one line.
local SPACE_HEIGHT = 3

---The widest of `lines`.
---@param measure mermaid_text.Measure
---@param lines string[]
---@return integer
local function text_width(measure, lines)
  local width = 0
  for _, line in ipairs(lines) do
    width = math.max(width, measure.width(line))
  end
  return width
end

---Whether a drawing of this size, or a part of one, is within the limits.
---@param width integer
---@param height integer
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
function Layout:check_size(width, height)
  local rows = height + self.title_rows
  if width > self.max_columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(width))
  elseif rows > self.max_rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(rows))
  end
  return true
end

---The size of a box around its label.
---@param item mermaid_text.block.Item
function Layout:size_box(item)
  local block = item.block
  local shape = SHAPES[block.shape]
  item.label_width = text_width(self.measure, block.label)
  item.width = math.max(item.label_width, 1) + 4 + shape.width
  item.height = #block.label + 2 + shape.height
end

---The spacing of a level where links are. The room for the labels is that of the links between blocks side by side,
---across, and between blocks above one another, down, as they were placed by the try before. The last levels have
---room for each label in both ways.
---@param level mermaid_text.block.Level
---@return mermaid_text.block.Spacing
function Layout:spacing_of(level)
  local spacing = level.spacing
  local across, down = spacing.across, spacing.down
  for _, edge in ipairs(self.diagram.edges) do
    local label, from, to = self.labels[edge], self.items[edge.from], self.items[edge.to]
    local above, beside = false, false
    if from and to and level.grow == 0 then
      above = from.x < to.x + to.width and to.x < from.x + from.width
      beside = from.y < to.y + to.height and to.y < from.y + from.height
    end
    if label and level.wide and not above then
      -- A cell of line and a blank on either side, and the heads.
      across = math.max(across, label.width + 6)
    end
    if label and level.high and not beside then
      down = math.max(down, label.height + 2)
    end
  end
  return { across = across, down = down, pad_across = spacing.pad_across, pad_down = spacing.pad_down }
end

---Give the blocks of `block` their places in its grid.
---@param block mermaid_text.block.Block
---@return mermaid_text.block.Grid
function Layout:arrange(block)
  ---@type mermaid_text.block.Grid
  local grid = {
    items = {},
    columns = 0,
    rows = 1,
    column_width = 1,
    heights = {},
    spacing = self.linked[block] and self.spacing or TIGHT,
  }
  local position, columns = 0, block.columns
  for _, child in ipairs(block.children) do
    if child.kind == "space" then
      position = position + child.cells
    else
      local column = columns and position % columns or position
      local span = columns and math.min(child.span, columns - column) or child.span
      grid.items[#grid.items + 1] = {
        block = child,
        width = 0,
        height = 0,
        x = 0,
        y = 0,
        column = column,
        row = columns and math.floor(position / columns) or 0,
        span = span,
        label_width = 0,
      }
      position = position + span
    end
  end
  -- Columns that nothing stands in take no room.
  grid.columns = math.max(columns and math.min(columns, position) or position, 1)
  grid.rows = columns and math.max(math.ceil(position / columns), 1) or 1
  return grid
end

---The size of a grid whose columns are `column_width` wide, without the padding.
---@param grid mermaid_text.block.Grid
---@return integer width
---@return integer height
local function grid_size(grid)
  local height, filled = 0, 0
  for _, row_height in pairs(grid.heights) do
    height, filled = height + row_height, filled + 1
  end
  return grid.columns * (grid.column_width + grid.spacing.across) - grid.spacing.across,
    height + (grid.rows - filled) * SPACE_HEIGHT + (grid.rows - 1) * grid.spacing.down
end

---Size the block of `item` and everything in it.
---@param item mermaid_text.block.Item
---@return boolean|nil ok
---@return mermaid_text.Error|nil err when it alone is too large, before anything is made for each row or column
function Layout:size(item)
  local block = item.block
  if block.kind ~= "composite" then
    self:size_box(item)
  else
    local grid = self:arrange(block)
    item.grid = grid
    for _, child in ipairs(grid.items) do
      local ok, err = self:size(child)
      if not ok then
        return nil, err
      end
      local room = child.width - (child.span - 1) * grid.spacing.across
      grid.column_width = math.max(grid.column_width, math.ceil(room / child.span))
      grid.heights[child.row] = math.max(grid.heights[child.row] or 0, child.height)
    end
    item.width, item.height = grid_size(grid)
    if block.parent then
      item.width = item.width + 2 * grid.spacing.pad_across + 2
      item.height = item.height + 2 * grid.spacing.pad_down + 2
    end
    if block.label then
      item.title = util.trim((table.concat(block.label, " "):gsub("%s+", " ")))
      item.label_width = self.measure.width(item.title)
      item.width = math.max(item.width, item.label_width + 6)
    end
  end
  -- Larger when more links end at it than its sides have room for.
  local grow, degree = self.level.grow, self.degrees[block] or 0
  if grow > 0 and degree > 2 then
    item.width = math.max(item.width, 3 + 2 * grow * math.ceil(degree / 6))
    item.height = math.max(item.height, 2 + grow * math.ceil(degree / 4))
  end
  return self:check_size(item.width, item.height)
end

---Place `item` in a cell, which it fills, and what is in it: a frame larger than its grid gives the columns what
---there is to spare, each the same, and the rows the rest.
---@param item mermaid_text.block.Item
---@param x integer
---@param y integer
---@param width integer
---@param height integer
function Layout:place(item, x, y, width, height)
  item.x, item.y, item.width, item.height = x, y, width, height
  self.items[item.block] = item
  self.order[#self.order + 1] = item
  local grid = item.grid
  if not grid then
    return
  end
  local spacing = grid.spacing
  if item.block.parent then
    x, y = x + 1 + spacing.pad_across, y + 1 + spacing.pad_down
    width, height = width - 2 - 2 * spacing.pad_across, height - 2 - 2 * spacing.pad_down
  end
  local inner_width, inner_height = grid_size(grid)
  local more = math.floor((width - inner_width) / grid.columns)
  grid.column_width = grid.column_width + more
  x = x + math.floor((width - inner_width - more * grid.columns) / 2)
  local spare = height - inner_height
  ---@type table<integer, integer>, table<integer, integer>
  local tops, heights = {}, {}
  for row = 0, grid.rows - 1 do
    local extra = math.floor(spare / grid.rows) + (row < spare % grid.rows and 1 or 0)
    tops[row], heights[row] = y, (grid.heights[row] or SPACE_HEIGHT) + extra
    y = y + heights[row] + spacing.down
  end
  local step = grid.column_width + spacing.across
  for _, child in ipairs(grid.items) do
    local child_width = child.span * step - spacing.across
    self:place(child, x + child.column * step, tops[child.row], child_width, heights[child.row])
  end
end

---The places where links may meet the box or the frame of `item`, but for those in `taken`.
---@param item mermaid_text.block.Item
---@param taken table<string, boolean> by the cell of the border, "x,y"
---@param head boolean whether the line has a head there: only then it may meet the title of a frame
---@return mermaid_text.router.Port[]
local function ports_of(item, taken, head)
  local block = item.block
  local shape = block.kind == "composite" and SHAPES.rect or SHAPES[block.shape]
  local right, bottom = item.x + item.width - 1, item.y + item.height - 1
  local middle_x, middle_y = item.x + math.floor((item.width - 1) / 2), item.y + math.floor((item.height - 1) / 2)
  ---@type mermaid_text.router.Port[]
  local ports = {}
  ---@param x integer of the border
  ---@param y integer
  ---@param way mermaid_text.router.Way
  ---@param distance integer from the middle of the side
  local function add(x, y, way, distance)
    if taken[x .. "," .. y] or (distance == 0 and block.kind == "arrow" and block.directions[NAMES[way]]) then
      return
    end
    local cost = PORT_STEP * math.min(distance, FAR) + math.max(distance - FAR, 0)
    -- Beside a port that has a line: it would be hard to tell the two apart.
    local across = way % 2 == 1 and 1 or 0
    local down = 1 - across
    if taken[(x - across) .. "," .. (y - down)] or taken[(x + across) .. "," .. (y + down)] then
      cost = cost + PORT_STEP * 2
    end
    local dx, dy = way == 2 and 1 or way == 4 and -1 or 0, way == 3 and 1 or way == 1 and -1 or 0
    ports[#ports + 1] = { x = x + dx, y = y + dy, way = way, cost = cost }
  end
  for x = item.x + shape.across, right - shape.across do
    if head or not item.title or x < item.x + 2 or x > item.x + item.label_width + 3 then
      add(x, item.y, block_router.UP, math.abs(x - middle_x))
    end
    add(x, bottom, block_router.DOWN, math.abs(x - middle_x))
  end
  local first, last = item.y + 1 + shape.height, bottom - 1
  if shape.sides then
    middle_y = math.max(middle_y, first)
  else
    -- The point of a side of an even height is two rows.
    first, last = middle_y, item.y + math.ceil((item.height - 1) / 2)
  end
  for y = first, last do
    add(right, y, block_router.RIGHT, math.abs(y - middle_y))
    add(item.x, y, block_router.LEFT, math.abs(y - middle_y))
  end
  return ports
end

---The cell of the border that `port` is beside.
---@param port mermaid_text.router.Port
---@return integer x
---@return integer y
local function border_cell(port)
  local way = port.way
  return port.x - (way == 2 and 1 or way == 4 and -1 or 0), port.y - (way == 3 and 1 or way == 1 and -1 or 0)
end

---A link with its path.
---@class mermaid_text.block.Route
---@field edge mermaid_text.block.Edge
---@field path mermaid_text.router.Path
---@field place mermaid_text.router.Place|nil of its label

---The links being routed, over the blocks where they are placed.
---@class mermaid_text.block.Routing
---@field router mermaid_text.Router
---@field taken table<mermaid_text.block.Block, table<string, boolean>> the cells of each border that have a line
---@field routes mermaid_text.block.Route[]

---The frames around `block`.
---@param block mermaid_text.block.Block
---@return table<mermaid_text.block.Block, boolean>
local function frames_around(block)
  local frames = {}
  local parent = block.parent
  while parent do
    frames[parent] = true
    parent = parent.parent
  end
  return frames
end

---The board with the blocks on it.
---@param width integer
---@param height integer
---@param steps integer
---@return mermaid_text.Router
function Layout:board(width, height, steps)
  local router = block_router.new(width, height, steps)
  for _, item in ipairs(self.order) do
    if not item.grid then
      router:box(item.x, item.y, item.width, item.height)
    elseif item.block.parent then
      router:frame(item.x, item.y, item.width, item.height, item.block)
      if item.title then
        router:wall(item.x + 2, item.y, item.label_width + 2, 1)
      end
    end
  end
  return router
end

---The path of `edge`, which joins a block to itself and has a label: around a corner of the block, the label on
---the run above or below it. The router looks for the shortest path, which has no run as long as that.
---@param routing mermaid_text.block.Routing
---@param edge mermaid_text.block.Edge
---@param ports mermaid_text.router.Port[]
---@return mermaid_text.router.Path|nil
function Layout:find_loop(routing, edge, ports)
  local item, label = self.items[edge.from], self.labels[edge]
  -- The rows of the label over and under its line.
  local over = math.floor((label.height - 1) / 2)
  local under = label.height - 1 - over
  -- The head and the tail have a cell of their own before the turn.
  local reach = (edge.head or edge.tail) and 2 or 1
  ---@type mermaid_text.router.Path|nil
  local best
  for _, side in ipairs({ block_router.RIGHT, block_router.LEFT }) do
    for _, level in ipairs({ block_router.DOWN, block_router.UP }) do
      local outward = side == block_router.RIGHT and 1 or -1
      local corner_x = (side == block_router.RIGHT and item.x + item.width - 1 or item.x) + outward * reach
      -- Where the run of the label starts, when the block is wide enough for it.
      local ideal = corner_x - outward * (label.width + 5)
      ---@type mermaid_text.router.Port|nil, mermaid_text.router.Port|nil
      local beside, along
      for _, port in ipairs(ports) do
        if port.way == side and (not beside or port.cost < beside.cost) then
          beside = port
        elseif port.way == level and (not along or math.abs(port.x - ideal) < math.abs(along.x - ideal)) then
          along = port
        end
      end
      if beside and along then
        local far_x = along.x + outward * (label.width + 5)
        corner_x = outward > 0 and math.max(corner_x, far_x) or math.min(corner_x, far_x)
        local down = level == block_router.DOWN and 1 or -1
        local corner_y = along.y + down * math.max(reach - 1, down > 0 and over or under)
        local far, near = { x = corner_x, y = corner_y }, { x = along.x, y = corner_y }
        local path = block_router.path({ beside, { x = corner_x, y = beside.y }, far, near, along })
        if routing.router:is_clear(path) and (not best or path.cost < best.cost) then
          best = path
        end
      end
    end
  end
  return best
end

---The cheapest path of `edge`, not taken yet.
---@param routing mermaid_text.block.Routing
---@param edge mermaid_text.block.Edge
---@param is_open fun(port: mermaid_text.router.Port): boolean whether it may start or end at a port
---@return mermaid_text.router.Path|nil
function Layout:find_path(routing, edge, is_open)
  local from, to = self.items[edge.from], self.items[edge.to]
  local starts = util.filter(ports_of(from, routing.taken[edge.from] or {}, edge.tail ~= nil), is_open)
  local goals = util.filter(ports_of(to, routing.taken[edge.to] or {}, edge.head ~= nil), is_open)
  local free = {}
  local around_from, around_to = frames_around(edge.from), frames_around(edge.to)
  for _, item in ipairs(self.order) do
    free[item.block] = around_from[item.block] ~= around_to[item.block] or nil
  end
  ---@type mermaid_text.router.Request
  local request = {
    starts = starts,
    goals = goals,
    target = to,
    head = edge.head ~= nil,
    tail = edge.tail ~= nil,
    free = free,
    closed = { [edge.from] = true, [edge.to] = true },
    rough = self.level.grow > 0,
  }
  if from ~= to then
    return routing.router:find(request)
  elseif self.labels[edge] then
    return self:find_loop(routing, edge, starts)
  end
  -- A link from a block to itself goes around a corner of it.
  ---@type mermaid_text.router.Path|nil
  local best
  for _, way in ipairs({ block_router.RIGHT, block_router.DOWN, block_router.LEFT, block_router.UP }) do
    request.starts = util.filter(starts, function(port)
      return port.way == way
    end)
    request.goals = util.filter(goals, function(port)
      return port.way % 2 ~= way % 2
    end)
    local path = routing.router:find(request)
    if path and (not best or path.cost < best.cost) then
      best = path
    end
  end
  return best
end

---Remember that a line ends at `port` of `block`: no other ends there.
---@param routing mermaid_text.block.Routing
---@param block mermaid_text.block.Block
---@param port mermaid_text.router.Port
local function take_port(routing, block, port)
  local x, y = border_cell(port)
  routing.taken[block] = routing.taken[block] or {}
  routing.taken[block][x .. "," .. y] = true
end

---Route `edge`, and take the cells of its path.
---@param routing mermaid_text.block.Routing
---@param edge mermaid_text.block.Edge
---@return boolean routed false when there is no path, or no place on it for the label
function Layout:route(routing, edge)
  local label = self.labels[edge]
  -- The ports of the paths without a place for the label. The next path stays away from them, each time further.
  ---@type { port: mermaid_text.router.Port, distance: integer }[]
  local closed = {}
  local function is_open(port)
    for _, each in ipairs(closed) do
      local distance = math.abs(port.x - each.port.x) + math.abs(port.y - each.port.y)
      if port.way == each.port.way and distance < each.distance then
        return false
      end
    end
    return true
  end
  for try = 1, label and self.level.detours and PATHS or 1 do
    local path = self:find_path(routing, edge, is_open)
    if not path then
      return false
    end
    local place = label and routing.router:place(path, label.width, label.height, edge.head ~= nil, edge.tail ~= nil)
    if place or not label then
      routing.router:take(path, place)
      take_port(routing, edge.from, path.start)
      take_port(routing, edge.to, path.goal)
      routing.routes[#routing.routes + 1] = { edge = edge, path = path, place = place }
      return true
    end
    closed[#closed + 1] = { port = path.start, distance = 2 ^ (try - 1) }
    closed[#closed + 1] = { port = path.goal, distance = 2 ^ (try - 1) }
  end
  return false
end

---Lay the diagram out with the room of its level, and route its links in the order of `edges`.
---@param edges mermaid_text.block.Edge[] the ones to route first; the others follow, the nearest blocks first
---@param steps integer how many cells the searches may look at
---@return mermaid_text.block.Attempt|nil
---@return mermaid_text.Error|nil err when the grid is too large
function Layout:attempt(edges, steps)
  self.items, self.order = {}, {}
  ---@type mermaid_text.block.Item
  local root = {
    block = self.diagram.root,
    width = 0,
    height = 0,
    x = 0,
    y = 0,
    column = 0,
    row = 0,
    span = 1,
    label_width = 0,
  }
  local ok, err = self:size(root)
  if not ok then
    return nil, err
  end
  local margin = #self.diagram.edges > 0 and MARGIN + math.min(#self.diagram.edges, LANES) or 0
  local margin_x, margin_y = margin, margin
  for _, label in pairs(self.labels) do
    margin_x, margin_y = math.max(margin_x, margin + label.width), math.max(margin_y, margin + label.height)
  end
  self:place(root, margin_x, margin_y, root.width, root.height)
  if #self.diagram.edges == 0 then
    return { routes = {}, steps = steps }
  end
  ---@type mermaid_text.block.Routing
  local routing =
    { router = self:board(root.width + 2 * margin_x, root.height + 2 * margin_y, steps), taken = {}, routes = {} }
  for _, edge in ipairs(self:sorted(edges)) do
    if not self:route(routing, edge) then
      return { routes = routing.routes, steps = routing.router:steps_left(), stuck = edge }
    end
  end
  return { routes = routing.routes, steps = routing.router:steps_left() }
end

---What came of a try to lay the diagram out.
---@class mermaid_text.block.Attempt
---@field routes mermaid_text.block.Route[] of the links up to the first that has no room
---@field steps integer what is left of the steps
---@field stuck? mermaid_text.block.Edge the link that has no path, or no place for its label

---Lay the diagram out with as little room as its links need.
---@return mermaid_text.block.Route[]|nil
---@return mermaid_text.Error|nil err
function Layout:solve()
  local edges = self.diagram.edges
  local steps = STEPS
  ---@type mermaid_text.Error|nil
  local size_err
  ---@type mermaid_text.block.Edge|nil
  local stuck
  ---@type table<string, boolean>
  local tried = {}
  for _, level in ipairs(LEVELS) do
    local spacing = self:spacing_of(level)
    self.level, self.spacing = level, spacing
    -- A level that only makes room for labels may have the same as one before it.
    local detours = level.detours and next(self.labels) ~= nil
    local key = ("%d,%d,%d,%s"):format(spacing.across, spacing.down, level.grow, tostring(detours or false))
    -- With many links, paths soon run out for the others: more room comes first.
    local crowded = level.detours and level.grow == 0 and #edges > MANY
    local useful = not tried[key] and not crowded
    tried[key] = true
    ---@type mermaid_text.block.Edge[]
    local first = {}
    for _ = 1, useful and TRIES or 0 do
      local attempt, err = self:attempt(first, steps)
      if not attempt then
        size_err = err
        break
      elseif not attempt.stuck then
        return attempt.routes
      end
      steps, stuck = attempt.steps, attempt.stuck
      -- Another order helps when only the last links have no room, and not a link that was the first already.
      if #edges - #attempt.routes > MANY or util.contains(first, stuck) then
        break
      end
      table.insert(first, 1, stuck)
    end
    if #edges == 0 or steps <= 0 then
      break
    end
  end
  if size_err and (steps > 0 or not stuck) then
    return nil, size_err
  end
  ---@cast stuck mermaid_text.block.Edge
  return nil, self:no_path(stuck)
end

---The error for a link that has no room, also not at the last level.
---@param edge mermaid_text.block.Edge
---@return mermaid_text.Error
function Layout:no_path(edge)
  local function name(block)
    return Text.clip(block.id or "", self.measure)
  end
  local message = ('no free path for the link from "%s" to "%s"'):format(name(edge.from), name(edge.to))
  return errors.at_line(errors.unsupported(message), edge.lnum)
end

---The edges in the order they are routed: `first`, then the others, those between near blocks before those
---between far ones, which have more ways to go.
---@param first mermaid_text.block.Edge[]
---@return mermaid_text.block.Edge[]
function Layout:sorted(first)
  local ranks, sorted = {}, util.copy(self.diagram.edges)
  for index, edge in ipairs(sorted) do
    local a, b = self.items[edge.from], self.items[edge.to]
    local across = math.max(a.x - b.x - b.width, b.x - a.x - a.width, 0)
    local down = math.max(a.y - b.y - b.height, b.y - a.y - a.height, 0)
    ranks[edge] = { across + 2 * down, index }
  end
  for index, edge in ipairs(first) do
    ranks[edge] = { -1, index }
  end
  table.sort(sorted, function(a, b)
    if ranks[a][1] ~= ranks[b][1] then
      return ranks[a][1] < ranks[b][1]
    end
    return ranks[a][2] < ranks[b][2]
  end)
  return sorted
end

---Move everything to the top left corner, without the margin that no link needed.
---@param routes mermaid_text.block.Route[]
---@return integer width
---@return integer height
function Layout:crop(routes)
  local left, top, right, bottom = math.huge, math.huge, 0, 0
  local function cover(x, y, width, height)
    left, top = math.min(left, x), math.min(top, y)
    right, bottom = math.max(right, x + width), math.max(bottom, y + height)
  end
  for _, item in ipairs(self.order) do
    if item.block.parent then
      cover(item.x, item.y, item.width, item.height)
    end
  end
  for _, route in ipairs(routes) do
    for _, cell in ipairs(route.path.cells) do
      cover(cell.x, cell.y, 1, 1)
    end
    if route.place then
      cover(route.place.x, route.place.y, route.place.width, route.place.height)
    end
  end
  for _, item in ipairs(self.order) do
    item.x, item.y = item.x - left, item.y - top
  end
  for _, route in ipairs(routes) do
    local path, place = route.path, route.place
    for _, cell in ipairs(path.cells) do
      cell.x, cell.y = cell.x - left, cell.y - top
    end
    -- Of this path alone: the ports are made anew for each link.
    for _, point in ipairs({ path.start, path.goal, place }) do
      point.x, point.y = point.x - left, point.y - top
    end
    if place and place.row then
      place.row = place.row - top
    end
  end
  return right - left, bottom - top
end

---Draws a layout.
---@class mermaid_text.block.Pen
---@field canvas mermaid_text.Canvas
---@field layout mermaid_text.block.Layout
---@field groups table<mermaid_text.block.Item, integer> the group of the lines of each frame
---@field group integer the last group used
local Pen = {}
Pen.__index = Pen

---A group for lines that join no others.
---@return integer
function Pen:next_group()
  self.group = self.group + 1
  return self.group
end

---Draw a frame, with its title if it has one.
---@param item mermaid_text.block.Item
function Pen:frame(item)
  local group = self:next_group()
  self.groups[item] = group
  local x, y, right, bottom = item.x, item.y, item.x + item.width - 1, item.y + item.height - 1
  if item.title then
    self.canvas:frame(x, y, item.width, item.height, item.title, group)
    return
  end
  self.canvas:line(x, y, right, y, "node", group)
  self.canvas:line(x, bottom, right, bottom, "node", group)
  self.canvas:line(x, y, x, bottom, "node", group)
  self.canvas:line(right, y, right, bottom, "node", group)
end

---Draw a box, its label in the middle, and the arrowheads of a block arrow in the middle of its sides.
---@param item mermaid_text.block.Item
function Pen:box(item)
  local block, x, y, width, height = item.block, item.x, item.y, item.width, item.height
  self.canvas:box(x, y, width, height, block.shape)
  local shape, measure = SHAPES[block.shape], self.layout.measure
  -- The extra line of a cylinder is on its top.
  local top = y + 1 + shape.height + math.floor((height - 2 - shape.height - #block.label) / 2)
  for index, line in ipairs(block.label) do
    self.canvas:text(x + math.floor((width - measure.width(line)) / 2), top + index - 1, line, "text")
  end
  local middle_x, middle_y = x + math.floor((width - 1) / 2), y + math.floor((height - 1) / 2)
  local places = {
    up = { middle_x, y },
    down = { middle_x, y + height - 1 },
    left = { x, middle_y },
    right = { x + width - 1, middle_y },
  }
  for _, side in ipairs(NAMES) do
    if block.directions[side] then
      self.canvas:arrow(places[side][1], places[side][2], side)
    end
  end
end

---Join a line without a head to the border of the box or the frame it ends at. The path is drawn between the
---two calls: the first makes the cell beside the border, the second joins it to a frame, whose group is another.
---@param route mermaid_text.block.Route
---@param group integer of the line
---@param joined boolean whether the path is drawn
function Pen:ends(route, group, joined)
  local edge, path = route.edge, route.path
  local ends = {
    { block = edge.from, port = path.start, head = edge.tail },
    { block = edge.to, port = path.goal, head = edge.head },
  }
  for _, each in ipairs(ends) do
    local x, y = border_cell(each.port)
    local frame = self.groups[self.layout.items[each.block]]
    if each.head and joined then
      self.canvas:arrow(each.port.x, each.port.y, NAMES[(each.port.way + 1) % 4 + 1], each.head)
    elseif not each.head and not joined then
      self.canvas:line(x, y, each.port.x, each.port.y, "edge", frame or group, edge.line)
    elseif not each.head and frame then
      self.canvas:join(x, y, each.port.x, each.port.y)
    end
  end
end

---Draw a link. Its line has a gap where its label is.
---@param route mermaid_text.block.Route
function Pen:route(route)
  local cells, place, label = route.path.cells, route.place, route.edge.label
  local group = self:next_group()
  -- By row, the columns of the text and of a blank cell on either side.
  ---@type table<integer, { [1]: integer, [2]: integer }>
  local gaps = {}
  if place and label then
    for index, line in ipairs(label) do
      local width = self.layout.measure.width(line)
      local x, y = place.x + math.floor((place.width - width) / 2), place.y + index - 1
      -- The blank cells beside it are part of the text where the line goes on after them.
      local blank = y == place.row and 1 or 0
      self.canvas:text(x - blank, y, (" "):rep(blank) .. line .. (" "):rep(blank), "text")
      gaps[y] = { x - 1, x + width }
    end
  end
  local function is_hidden(cell)
    local gap = gaps[cell.y]
    return gap ~= nil and cell.x >= gap[1] and cell.x <= gap[2]
  end
  self:ends(route, group, false)
  for index = 2, #cells do
    local from, to = cells[index - 1], cells[index]
    if not is_hidden(from) and not is_hidden(to) then
      self.canvas:line(from.x, from.y, to.x, to.y, "edge", group, route.edge.line)
    end
  end
  self:ends(route, group, true)
end

---Draw a block diagram.
---@param diagram mermaid_text.BlockDiagram
---@param measure mermaid_text.Measure
---@param limits { rows: integer, columns: integer } the most rows and columns of the drawing
---@param title_rows integer the rows above the drawing, which count too
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(diagram, measure, limits, title_rows)
  ---@type mermaid_text.block.Layout
  local layout = setmetatable({
    diagram = diagram,
    measure = measure,
    max_rows = limits.rows,
    max_columns = limits.columns,
    title_rows = title_rows,
    level = LEVELS[1],
    spacing = LEVELS[1].spacing,
    linked = {},
    degrees = {},
    labels = {},
    items = {},
    order = {},
  }, Layout)
  for _, edge in ipairs(diagram.edges) do
    for _, block in ipairs({ edge.from, edge.to }) do
      layout.degrees[block] = (layout.degrees[block] or 0) + 1
      for frame in pairs(frames_around(block)) do
        layout.linked[frame] = true
      end
    end
    if edge.label then
      layout.labels[edge] = { width = text_width(measure, edge.label), height = #edge.label }
    end
  end
  local routes, err = layout:solve()
  if not routes then
    return nil, err
  end
  local width, height = layout:crop(routes)
  local ok
  ok, err = layout:check_size(width, height)
  if not ok then
    return nil, err
  end
  ---@type mermaid_text.block.Pen
  local pen = setmetatable({ canvas = canvas.new(measure), layout = layout, groups = {}, group = 0 }, Pen)
  for _, item in ipairs(layout.order) do
    if not item.grid then
      pen:box(item)
    elseif item.block.parent then
      pen:frame(item)
    end
  end
  for _, route in ipairs(routes) do
    pen:route(route)
  end
  return pen.canvas
end

return M
