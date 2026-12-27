---@brief The ways of the edges of an architecture diagram through its grid (lua/mermaid_text/architecture_grid.lua).
--- They run on a lattice: an odd coordinate, `2c + 1`, is the lane through the middle of column `c`, and an even one,
--- `2c`, the channel before it, where the sides of frames are too. The same holds for rows. A route leaves a cell at
--- the side its edge names, goes through channels and empty cells, and comes in at the side of the other end. It
--- stays in the innermost group that holds both ends, and out of every group that holds neither of them.
---
--- Each route is the shortest one, where a turn, a crossing and a line that another route is on count as a detour.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local M = {}

-- What a route costs: a step to the next point of the lattice, a turn, a route it crosses, and a step on a line that
-- another route is on.
local STEP, TURN, CROSSING, SHARED = 2, 5, 4, 1

-- The routes on a line that count: from there on, one more makes no difference.
local MOST_SHARED = 3

-- The states of all searches together after which the rest of the routes is found without regard to the others. An
-- editor waits for the drawing, and only the largest diagrams come this far.
local MOST_STATES = 110000

---The directions a route goes in, by their numbers from 1. Those next to each other are at a right angle.
---@type { x: integer, y: integer }[]
local STEPS = { { x = 1, y = 0 }, { x = 0, y = 1 }, { x = -1, y = 0 }, { x = 0, y = -1 } }

---The direction away from a node at each of its sides.
---@type table<mermaid_text.architecture.Side, integer>
local OUTWARD = { R = 1, B = 2, L = 3, T = 4 }

---@type mermaid_text.architecture.Side[]
local SIDES = { "R", "B", "L", "T" }

---A straight piece of a route.
---@class mermaid_text.architecture_routes.Leg
---@field way integer its direction
---@field x1 integer where it starts on the lattice; the middle of its cell for an end at a node or a label
---@field y1 integer
---@field x2 integer
---@field y2 integer the same point as the start when it ends at a frame and turns at once
---@field aside? boolean it only goes from one track of a lane to another

---@class mermaid_text.architecture_routes.Route
---@field link mermaid_text.architecture_grid.Link
---@field from_side mermaid_text.architecture.Side the side it leaves its first end at
---@field to_side mermaid_text.architecture.Side
---@field legs mermaid_text.architecture_routes.Leg[] the first one is at a right angle to `from_side`, the last one to `to_side`

---@class mermaid_text.architecture_routes.Router
---@field grid mermaid_text.architecture_grid.Grid
---@field width integer the points of the lattice on a line
---@field height integer
---@field taken table<integer, boolean> the points in the middle of a cell that is not empty
---@field groups table<mermaid_text.architecture_grid.Item, mermaid_text.architecture_grid.Item[]> the groups right in a group
---@field holders table<integer, mermaid_text.architecture_grid.Item> the innermost group around a point, for those asked for
---@field lines { [1]: table<integer, integer>, [2]: table<integer, integer> } the routes that go over a point, by the point: left to right, and up and down
---@field states integer the states looked at, in all searches
local Router = {}
Router.__index = Router

---The innermost group that a point is inside, not on the side of.
---@param x integer
---@param y integer
---@return mermaid_text.architecture_grid.Item
function Router:holder(x, y)
  local point = y * self.width + x
  local holder = self.holders[point]
  if holder then
    return holder
  end
  ---@type mermaid_text.architecture_grid.Item|nil
  local inner = self.grid.root
  while inner do
    holder, inner = inner, nil
    for _, group in ipairs(self.groups[holder] or {}) do
      if x > 2 * group.x and x < 2 * (group.x + group.w) and y > 2 * group.y and y < 2 * (group.y + group.h) then
        inner = group
        break
      end
    end
  end
  self.holders[point] = holder
  return holder
end

---The point of the lattice where a route leaves `item` at its end: the one next to the node, or next to the frame of
---its group.
---@param item mermaid_text.architecture_grid.End
---@param side mermaid_text.architecture.Side
---@return integer x
---@return integer y
local function port(item, side)
  local cell = item.item
  local block = item.group and cell.parent --[[@as mermaid_text.architecture_grid.Item]] or cell
  local x, y = 2 * cell.x + 1, 2 * cell.y + 1
  if side == "L" then
    return 2 * block.x, y
  elseif side == "R" then
    return 2 * (block.x + block.w), y
  elseif side == "T" then
    return x, 2 * block.y
  end
  return x, 2 * (block.y + block.h)
end

---A list of numbers by their cost, the cheapest first, and the last one added first among equals.
---@class mermaid_text.architecture_routes.Queue
---@field buckets table<integer, integer[]>
---@field cost integer the least cost there may be
---@field count integer

---@param queue mermaid_text.architecture_routes.Queue
---@param cost integer
---@param value integer
local function push(queue, cost, value)
  local bucket = queue.buckets[cost]
  if not bucket then
    bucket = {}
    queue.buckets[cost] = bucket
  end
  bucket[#bucket + 1] = value
  queue.cost, queue.count = math.min(queue.cost, cost), queue.count + 1
end

---@param queue mermaid_text.architecture_routes.Queue not empty
---@return integer value
local function pop(queue)
  local bucket = queue.buckets[queue.cost]
  while not bucket or #bucket == 0 do
    queue.cost = queue.cost + 1
    bucket = queue.buckets[queue.cost]
  end
  queue.count = queue.count - 1
  return table.remove(bucket)
end

---The groups a route may go through: those around one of its ends.
---@param link mermaid_text.architecture_grid.Link
---@return table<mermaid_text.architecture_grid.Item, boolean>
local function open_groups(link)
  ---@type table<mermaid_text.architecture_grid.Item, boolean>
  local open = {}
  for _, item in ipairs({ link.from, link.to }) do
    local group = item.item.parent
    if item.group and group then
      group = group.parent
    end
    while group do
      open[group] = true
      group = group.parent
    end
  end
  return open
end

---The corners of the cheapest way for `link`.
---@param link mermaid_text.architecture_grid.Link
---@param sides mermaid_text.architecture.Side[] the sides it may leave its first end at
---@return mermaid_text.architecture_routes.Route
function Router:search(link, sides)
  local width, taken = self.width, self.taken
  local to_side = link.to.side --[[@as mermaid_text.architecture.Side]]
  local goal_x, goal_y = port(link.to, to_side)
  local goal_way = (OUTWARD[to_side] + 1) % 4 + 1
  local scope, open = link.scope, open_groups(link)
  local left, right = 2 * scope.x, 2 * (scope.x + scope.w)
  local top, bottom = 2 * scope.y, 2 * (scope.y + scope.h)

  local goal_step = STEPS[goal_way]

  -- What the rest of the way costs at least: its steps, and the turns it cannot do without.
  local function rest(x, y, way)
    local dx, dy = goal_x - x, goal_y - y
    local turns = 2
    if way ~= goal_way then
      turns = (way + goal_way) % 2 == 1 and 1 or 2
    elseif dx * goal_step.y == 0 and dy * goal_step.x == 0 and dx * goal_step.x + dy * goal_step.y >= 0 then
      turns = 0
    end
    return STEP * ((dx < 0 and -dx or dx) + (dy < 0 and -dy or dy)) + TURN * turns
  end

  -- A state is a point and the direction it was reached in.
  ---@type table<integer, integer>, table<integer, integer>, table<integer, boolean>
  local costs, before, done = {}, {}, {}
  -- Looked up for every step, of which there are many.
  local holders, lines = self.holders, self.lines
  local shared_cost, crossing_cost = SHARED, CROSSING
  if self.states > MOST_STATES then
    shared_cost, crossing_cost = 0, 0
  end
  ---@type mermaid_text.architecture_routes.Queue
  local queue = { buckets = {}, cost = math.huge, count = 0 }
  for _, side in ipairs(sides) do
    local x, y = port(link.from, side)
    local way = OUTWARD[side]
    local state = (y * width + x) * 4 + way - 1
    costs[state] = 0
    push(queue, rest(x, y, way), state)
  end
  ---@type integer|nil
  local last
  while queue.count > 0 do
    local state = pop(queue)
    if not done[state] then
      done[state] = true
      self.states = self.states + 1
      local way = state % 4 + 1
      local point = (state - way + 1) / 4
      local x = point % width
      local y = (point - x) / width
      if x == goal_x and y == goal_y and (way == goal_way or (way - goal_way) % 2 == 1) then
        last = state
        break
      end
      local cost = costs[state]
      for turn = -1, 1 do
        local next_way = way + turn
        next_way = next_way == 0 and 4 or next_way == 5 and 1 or next_way
        local step = STEPS[next_way]
        local next_x, next_y = x + step.x, y + step.y
        local next_point = next_y * width + next_x
        local next_state = next_point * 4 + next_way - 1
        if
          not done[next_state]
          and next_x >= left
          and next_x <= right
          and next_y >= top
          and next_y <= bottom
          and not taken[next_point]
          and open[holders[next_point] or self:holder(next_x, next_y)]
        then
          local axis = next_way % 2 == 1 and 1 or 2
          local shared, crossed = lines[axis][next_point] or 0, lines[3 - axis][next_point] or 0
          local next_cost = cost
            + STEP
            + (turn ~= 0 and TURN or 0)
            + shared_cost * (shared < MOST_SHARED and shared or MOST_SHARED)
            + crossing_cost * crossed
          local known = costs[next_state]
          if not known or next_cost < known then
            costs[next_state], before[next_state] = next_cost, state
            push(queue, next_cost + rest(next_x, next_y, next_way), next_state)
          end
        end
      end
    end
  end
  assert(last, "an edge without a route")
  return self:trace(link, last, before, goal_way)
end

---The route that ends in the state `last`.
---@param link mermaid_text.architecture_grid.Link
---@param last integer
---@param before table<integer, integer> the state before a state
---@param goal_way integer the direction it comes in at its end
---@return mermaid_text.architecture_routes.Route
function Router:trace(link, last, before, goal_way)
  ---@type integer[]
  local states = {}
  ---@type integer|nil
  local state = last
  while state do
    table.insert(states, 1, state)
    state = before[state]
  end
  local function unpack_state(value)
    local way = value % 4 + 1
    local point = math.floor(value / 4)
    return point % self.width, math.floor(point / self.width), way
  end
  local x, y, way = unpack_state(states[1])
  local from_side = SIDES[way]
  ---@type mermaid_text.architecture_routes.Leg
  local leg = { way = way, x1 = x, y1 = y, x2 = x, y2 = y }
  local legs = { leg }
  for index = 2, #states do
    local next_x, next_y, next_way = unpack_state(states[index])
    if next_way ~= leg.way then
      leg = { way = next_way, x1 = x, y1 = y, x2 = x, y2 = y }
      legs[#legs + 1] = leg
    end
    x, y = next_x, next_y
    leg.x2, leg.y2 = x, y
  end
  if leg.way ~= goal_way then
    leg = { way = goal_way, x1 = x, y1 = y, x2 = x, y2 = y }
    legs[#legs + 1] = leg
  end
  if not link.from.group then
    legs[1].x1, legs[1].y1 = 2 * link.from.item.x + 1, 2 * link.from.item.y + 1
  end
  if not link.to.group then
    leg.x2, leg.y2 = 2 * link.to.item.x + 1, 2 * link.to.item.y + 1
  end
  return { link = link, from_side = from_side, to_side = link.to.side, legs = legs }
end

---Count `route` in the lines that other routes cross or share, or take it out again.
---@param route mermaid_text.architecture_routes.Route
---@param change 1|-1
function Router:count(route, change)
  for _, leg in ipairs(route.legs) do
    local step, lines = STEPS[leg.way], self.lines[(leg.way - 1) % 2 + 1]
    local x, y = leg.x1, leg.y1
    for _ = 0, math.abs(leg.x2 - leg.x1) + math.abs(leg.y2 - leg.y1) do
      local point = y * self.width + x
      lines[point] = (lines[point] or 0) + change
      x, y = x + step.x, y + step.y
    end
  end
end

---The sides `link` may leave its first end at. The second part of an edge with a label leaves the label at any side
---but the one the first part came in at.
---@param link mermaid_text.architecture_grid.Link
---@param entries table<mermaid_text.architecture_grid.Item, mermaid_text.architecture.Side> by label
---@return mermaid_text.architecture.Side[]
local function start_sides(link, entries)
  if link.from.side then
    return { link.from.side }
  end
  local sides = {}
  for _, side in ipairs(SIDES) do
    if side ~= entries[link.from.item] then
      sides[#sides + 1] = side
    end
  end
  return sides
end

---Whether another route crosses `route`, or is on a line with it.
---@param route mermaid_text.architecture_routes.Route not counted
---@return boolean
function Router:meets_others(route)
  for _, leg in ipairs(route.legs) do
    local step = STEPS[leg.way]
    local x, y = leg.x1, leg.y1
    for _ = 0, math.abs(leg.x2 - leg.x1) + math.abs(leg.y2 - leg.y1) do
      local point = y * self.width + x
      if (self.lines[1][point] or 0) + (self.lines[2][point] or 0) > 0 then
        return true
      end
      x, y = x + step.x, y + step.y
    end
  end
  return false
end

---Find the routes of the links of `grid`: first those of the ends that are close to each other, then once more those
---that meet others, now that all others are known.
---@param grid mermaid_text.architecture_grid.Grid
---@return mermaid_text.architecture_routes.Route[] routes in the order of the links
function M.find(grid)
  local router = setmetatable({
    grid = grid,
    width = 2 * grid.columns + 1,
    height = 2 * grid.rows + 1,
    taken = {},
    groups = {},
    holders = {},
    lines = { {}, {} },
    states = 0,
  }, Router)
  for _, cell in ipairs(grid.cells) do
    router.taken[(2 * cell.y + 1) * router.width + 2 * cell.x + 1] = true
  end
  for _, group in ipairs(grid.groups) do
    router.groups[group.parent] = router.groups[group.parent] or {}
    table.insert(router.groups[group.parent], group)
  end
  ---@type table<mermaid_text.architecture_grid.Item, mermaid_text.architecture.Side>
  local entries = {}
  ---@type integer[], number[]
  local order, lengths = {}, {}
  for index, link in ipairs(grid.links) do
    local from, to = link.from.item, link.to.item
    order[index] = index
    lengths[index] = math.abs(from.x - to.x) + math.abs(from.y - to.y) + index / (#grid.links + 1)
    if to.label then
      entries[to] = link.to.side
    end
  end
  table.sort(order, function(a, b)
    return lengths[a] < lengths[b]
  end)
  ---@type mermaid_text.architecture_routes.Route[]
  local routes = {}
  for _ = 1, 2 do
    for _, index in ipairs(order) do
      local link = grid.links[index]
      ---@type mermaid_text.architecture_routes.Route|nil
      local route = routes[index]
      if route and router.states <= MOST_STATES then
        router:count(route, -1)
        if router:meets_others(route) then
          route = nil
        else
          router:count(route, 1)
        end
      end
      if not route then
        route = router:search(link, start_sides(link, entries))
        router:count(route, 1)
        routes[index] = route
      end
    end
  end
  return routes
end

return M
