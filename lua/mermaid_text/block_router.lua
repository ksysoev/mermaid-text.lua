---@brief The search for the paths of links over a board of cells: each path goes from a cell beside one box to
--- a cell beside another, around everything that is in the way, and takes its cells for itself. No diagram is
--- known here: lua/mermaid_text/block_layout.lua sets up the board and draws the paths.
---
--- A path crosses the side of a frame and another path at right angles only, and only where both run
--- straight, so a drawing shows which line goes where. Of the paths there are, the cheapest is taken:
--- a short one with few turns and crossings, not close along a box or another path.
---
--- Coordinates are 0-based, x to the right and y down. The outermost cells of a board are walls.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local util = require("mermaid_text.util")

local M = {}

---The ways a path goes from a cell to the next. An odd one is vertical, and the one two further is its reverse.
---@alias mermaid_text.router.Way 1|2|3|4

M.UP, M.RIGHT, M.DOWN, M.LEFT = 1, 2, 3, 4

---What a cell is worth: the costs of a path.
local STEP = 4
local TURN = 24
-- The side of a frame that the path need not cross, and another path.
local CROSS = 32
-- The cells beside a box, and beside another path, also when it is crossed.
local BESIDE_BOX = 2
local BESIDE_PATH = 6

-- How far the search looks around the goals for a way out before it starts.
local NEAR = 300

---The axis a cell can be crossed along: a path that runs along it, or a side of a frame across it, is there.
---@alias mermaid_text.router.Axis "vertical"|"horizontal"

---A place where a path may start or end.
---@class mermaid_text.router.Port
---@field x integer the cell beside the box
---@field y integer
---@field way mermaid_text.router.Way from the box to that cell
---@field cost integer

---What a path is to join.
---@class mermaid_text.router.Request
---@field starts mermaid_text.router.Port[]
---@field goals mermaid_text.router.Port[]
---@field target { x: integer, y: integer, width: integer, height: integer } the box of the goals
---@field head boolean whether its last cell has a head, so that it does not turn there
---@field tail boolean the same for its first cell
---@field free table<any, boolean> the frames whose sides it has to cross
---@field closed table<any, boolean> the frames whose sides it may not cross
---@field rough integer how much more than it does a cell on the way to the end is taken to cost: 0 finds the
--- cheapest path, more finds one that may cost more, in fewer steps
---@field most? integer what the path may cost at most; default no limit

---A path: its cells in order, the first and the last beside the boxes.
---@class mermaid_text.router.Path
---@field cells { x: integer, y: integer }[]
---@field start mermaid_text.router.Port
---@field goal mermaid_text.router.Port
---@field cost integer

---A place for a label on a path.
---@class mermaid_text.router.Place
---@field x integer the text's first column
---@field y integer its first row
---@field width integer
---@field height integer
---@field row? integer the row of the line, when it runs to the side: it has a blank cell on either side of the text

---@class mermaid_text.Router
---@field private width integer
---@field private height integer
---@field private walls table<integer, boolean> by cell: nothing passes there
---@field private paths table<integer, integer> by cell: the axis of the path there, 1 for vertical, 0 for horizontal
---@field private sides table<integer, integer> by cell: the axis that the side of a frame there is crossed along
---@field private owners table<integer, any> by cell: the frame of that side
---@field private beside table<integer, integer> by cell: what it costs more
---@field private steps integer how many more cells the searches may look at
local Router = {}
Router.__index = Router

---An empty board.
---@param width integer
---@param height integer
---@param steps integer how many cells all searches on it may look at, one counted again for each way it is entered
---@return mermaid_text.Router
function M.new(width, height, steps)
  local router = setmetatable({
    width = width,
    height = height,
    walls = {},
    paths = {},
    sides = {},
    owners = {},
    beside = {},
    steps = steps,
  }, Router)
  -- Nothing leaves the board: the cell after the last one of a row is the first one of the next.
  for _, y in ipairs({ 0, height - 1 }) do
    router:wall(0, y, width, 1)
  end
  for _, x in ipairs({ 0, width - 1 }) do
    router:wall(x, 0, 1, height)
  end
  return router
end

---How many more cells the searches may look at.
---@return integer
function Router:steps_left()
  return self.steps
end

---@private
---@param x integer
---@param y integer
---@return integer
function Router:cell(x, y)
  return y * self.width + x
end

---Make the cells of a rectangle walls.
---@param x integer
---@param y integer
---@param width integer
---@param height integer
function Router:wall(x, y, width, height)
  for row = y, y + height - 1 do
    for column = x, x + width - 1 do
      self.walls[self:cell(column, row)] = true
    end
  end
end

---Make the border of a box a wall. Nothing gets inside.
---@param x integer
---@param y integer
---@param width integer
---@param height integer
function Router:box(x, y, width, height)
  self:wall(x, y, width, 1)
  self:wall(x, y + height - 1, width, 1)
  self:wall(x, y, 1, height)
  self:wall(x + width - 1, y, 1, height)
  for column = x, x + width - 1 do
    self.beside[self:cell(column, y - 1)] = BESIDE_BOX
    self.beside[self:cell(column, y + height)] = BESIDE_BOX
  end
  for row = y, y + height - 1 do
    self.beside[self:cell(x - 1, row)] = BESIDE_BOX
    self.beside[self:cell(x + width, row)] = BESIDE_BOX
  end
end

---Put a frame on the board: its sides can be crossed, but not at a corner.
---@param x integer
---@param y integer
---@param width integer
---@param height integer
---@param owner any what `free` and `closed` of a request name it by
function Router:frame(x, y, width, height, owner)
  local right, bottom = x + width - 1, y + height - 1
  for column = x, right do
    for _, row in ipairs({ y, bottom }) do
      self.sides[self:cell(column, row)], self.owners[self:cell(column, row)] = 1, owner
    end
  end
  for row = y, bottom do
    for _, column in ipairs({ x, right }) do
      self.sides[self:cell(column, row)], self.owners[self:cell(column, row)] = 0, owner
    end
  end
  -- The corners, and the cells next to them: a line right beside a corner hides it.
  for _, row in ipairs({ y, bottom }) do
    self:wall(x, row, 2, 1)
    self:wall(right - 1, row, 2, 1)
  end
  for _, column in ipairs({ x, right }) do
    self:wall(column, y + 1, 1, 1)
    self:wall(column, bottom - 1, 1, 1)
  end
end

---@private
---@param x integer
---@param y integer
---@return boolean
function Router:is_on(x, y)
  return x >= 0 and y >= 0 and x < self.width and y < self.height
end

---Whether nothing is in a cell.
---@param x integer
---@param y integer
---@return boolean
function Router:is_free(x, y)
  if not self:is_on(x, y) then
    return false
  end
  local cell = self:cell(x, y)
  return not (self.walls[cell] or self.paths[cell] or self.sides[cell])
end

---The least that a path from a cell to `target` costs, `way` being how it got to the cell: the cells
---between, and the turns it takes to end at a right angle to a side.
---@param target { x: integer, y: integer, width: integer, height: integer }
---@param x integer
---@param y integer
---@param way mermaid_text.router.Way
---@param step integer what a cell between costs
---@return integer
local function least_cost(target, x, y, way, step)
  local across, down = 0, 0
  ---@type mermaid_text.router.Way|nil, mermaid_text.router.Way|nil
  local sideways, upright
  if x < target.x then
    across, sideways = target.x - 1 - x, 2
  elseif x >= target.x + target.width then
    across, sideways = x - target.x - target.width, 4
  end
  if y < target.y then
    down, upright = target.y - 1 - y, 3
  elseif y >= target.y + target.height then
    down, upright = y - target.y - target.height, 1
  end
  local turns
  if way == sideways or way == upright then
    turns = (sideways and upright) and 1 or 0
  elseif sideways and upright then
    turns = 2
  else
    turns = (way % 2 == (sideways or upright or way) % 2) and 2 or 1
  end
  return (across + down) * step + turns * TURN
end

---The states of a search, kept by what a path through each costs at least. Of those that cost the same, the one
---put in last comes out first.
---@class mermaid_text.router.Queue
---@field buckets table<integer, integer[]>
---@field least integer
---@field most integer

---@param queue mermaid_text.router.Queue
---@param cost integer
---@param state integer
local function put(queue, cost, state)
  local bucket = queue.buckets[cost]
  if not bucket then
    bucket = {}
    queue.buckets[cost] = bucket
  end
  bucket[#bucket + 1] = state
  queue.least = math.min(queue.least, cost)
  queue.most = math.max(queue.most, cost)
end

---@param queue mermaid_text.router.Queue
---@return integer|nil state
local function take(queue)
  while queue.least <= queue.most do
    local bucket = queue.buckets[queue.least]
    local count = bucket and #bucket or 0
    if count > 0 then
      local state = bucket[count]
      bucket[count] = nil
      return state
    end
    queue.least = queue.least + 1
  end
end

---What a step of a path into a cell costs, or nil when it cannot go there.
---@private
---@param cell integer
---@param axis integer of the step: 1 for vertical, 0 for horizontal
---@param request mermaid_text.router.Request
---@return integer|nil
function Router:step_cost(cell, axis, request)
  if self.walls[cell] then
    return nil
  end
  local cost = STEP + (self.beside[cell] or 0)
  local path, side = self.paths[cell], self.sides[cell]
  if path then
    if side or path == axis then
      return nil
    end
    cost = cost + CROSS
  elseif side then
    local owner = self.owners[cell]
    if side ~= axis or request.closed[owner] then
      return nil
    end
    cost = cost + (request.free[owner] and 0 or CROSS)
  end
  return cost
end

---A search under way. A state is a cell and the way into it: `cell * 4 + way - 1`.
---@class mermaid_text.router.Search
---@field request mermaid_text.router.Request
---@field step integer what a cell on the way to the end is taken to cost
---@field queue mermaid_text.router.Queue
---@field costs table<integer, integer> by state: what the cheapest path to it found so far costs
---@field parents table<integer, integer> by state: the one before it on that path
---@field done table<integer, boolean> the states whose cheapest path is known
---@field starts table<integer, mermaid_text.router.Port> by state
---@field goals table<integer, mermaid_text.router.Port> by cell
---@field goal mermaid_text.router.Port|nil where the cheapest path found so far ends

-- The state after the last cell, by which the cost of the end of a path is counted.
local FINISH = -1

---Go on from `state` to the end of the path, when its cell is beside the box to join.
---@param search mermaid_text.router.Search
---@param state integer
---@param straight boolean whether the path does not turn in its cell
local function reach(search, state, straight)
  local request, way = search.request, state % 4 + 1
  local port = search.goals[math.floor(state / 4)]
  if not port or way == port.way or (search.starts[state] and request.head and request.tail) then
    return
  end
  -- The way into the box is the reverse of the one out of it. A line without a head may turn beside it.
  local turned = way ~= (port.way + 1) % 4 + 1
  if turned and (request.head or straight) then
    return
  end
  local total = search.costs[state] + port.cost + (turned and TURN or 0)
  if total < (search.costs[FINISH] or math.huge) then
    search.costs[FINISH], search.parents[FINISH], search.goal = total, state, port
    put(search.queue, total, FINISH)
  end
end

---Go on from `state` to the cells next to its own.
---@private
---@param search mermaid_text.router.Search
---@param state integer
---@param straight boolean whether the path does not turn in its cell
function Router:expand(search, state, straight)
  local width, target = self.width, search.request.target
  local costs, done, most = search.costs, search.done, search.request.most or math.huge
  local cell, way = math.floor(state / 4), state % 4 + 1
  for next_way = 1, 4 do
    local turned = next_way ~= way
    if not (turned and straight) and (next_way - way) % 4 ~= 2 then
      local next_cell = cell + (next_way == 1 and -width or next_way == 2 and 1 or next_way == 3 and width or -1)
      local next_state = next_cell * 4 + next_way - 1
      local step = not done[next_state] and self:step_cost(next_cell, next_way % 2, search.request)
      if step then
        local total = costs[state] + step + (turned and TURN or 0)
        if total < (costs[next_state] or math.huge) and total <= most then
          costs[next_state], search.parents[next_state] = total, state
          local x, y = next_cell % width, math.floor(next_cell / width)
          put(search.queue, total + least_cost(target, x, y, next_way, search.step), next_state)
        end
      end
    end
  end
end

---The path that a search found, from its last state back to its first one.
---@private
---@param search mermaid_text.router.Search
---@return mermaid_text.router.Path
function Router:trace(search)
  local states = {}
  ---@type integer|nil
  local state = search.parents[FINISH]
  while state do
    states[#states + 1] = state
    state = search.parents[state]
  end
  local cells = {}
  for index = #states, 1, -1 do
    local cell = math.floor(states[index] / 4)
    cells[#cells + 1] = { x = cell % self.width, y = math.floor(cell / self.width) }
  end
  return {
    cells = cells,
    start = search.starts[states[#states]],
    goal = search.goal --[[@as mermaid_text.router.Port]],
    cost = search.costs[FINISH],
  }
end

---The first cell that `path` goes through twice. A line cannot turn at its head or its tail, and may go straight on
---there and come back around: it would run through its own end.
---@param path mermaid_text.router.Path
---@return { x: integer, y: integer }|nil
local function crossed_twice(path)
  ---@type table<string, boolean>
  local seen = {}
  for _, cell in ipairs(path.cells) do
    local key = cell.x .. "," .. cell.y
    if seen[key] then
      return cell
    end
    seen[key] = true
  end
end

---`request` without the end of `path` that is in `cell`, the start or else the goal.
---@param request mermaid_text.router.Request
---@param path mermaid_text.router.Path
---@param cell { x: integer, y: integer }
---@return mermaid_text.router.Request
local function without(request, path, cell)
  local at_start = path.start.x == cell.x and path.start.y == cell.y
  local dropped = at_start and path.start or path.goal
  local function is_kept(port)
    return port ~= dropped
  end
  ---@type mermaid_text.router.Request
  return {
    starts = at_start and util.filter(request.starts, is_kept) or request.starts,
    goals = at_start and request.goals or util.filter(request.goals, is_kept),
    target = request.target,
    head = request.head,
    tail = request.tail,
    free = request.free,
    closed = request.closed,
    rough = request.rough,
    most = request.most,
  }
end

---Whether the goals are closed in by what is on the board: the cells a path can come from, seen from the goals, are
---few and none is a start. The search from the starts would look at the rest of the board first.
---@private
---@param request mermaid_text.router.Request
---@param goals table<integer, mermaid_text.router.Port> the free ones, by cell
---@param starts table<integer, mermaid_text.router.Port> the free ones, by state
---@return boolean
function Router:is_closed(request, goals, starts)
  local width = self.width
  ---@type table<integer, boolean>
  local is_start, seen = {}, {}
  for state in pairs(starts) do
    is_start[math.floor(state / 4)] = true
  end
  -- States as in a search, but for a path walked from its end.
  ---@type integer[]
  local states = {}
  for _, port in ipairs(request.goals) do
    local cell = self:cell(port.x, port.y)
    if goals[cell] == port then
      states[#states + 1] = cell * 4 + port.way - 1
      seen[states[#states]] = true
    end
  end
  local index = 1
  while states[index] do
    local cell, way = math.floor(states[index] / 4), states[index] % 4 + 1
    if is_start[cell] or index > NEAR + #request.goals then
      return false
    end
    local straight = self.paths[cell] or self.sides[cell]
    for next_way = 1, 4 do
      if next_way == way or not straight and (next_way - way) % 4 ~= 2 then
        local next_cell = cell + (next_way == 1 and -width or next_way == 2 and 1 or next_way == 3 and width or -1)
        local state = next_cell * 4 + next_way - 1
        if not seen[state] and self:step_cost(next_cell, next_way % 2, request) then
          seen[state] = true
          states[#states + 1] = state
        end
      end
    end
    index = index + 1
    self.steps = self.steps - 1
  end
  return true
end

---Find the cheapest path. It takes no cells of the board yet: see `take()`.
---@param request mermaid_text.router.Request
---@return mermaid_text.router.Path|nil path nil when there is none, or when the steps are used up
function Router:find(request)
  ---@type mermaid_text.router.Search
  local search = {
    request = request,
    step = STEP + request.rough,
    queue = { buckets = {}, least = math.huge, most = 0 },
    costs = {},
    parents = {},
    done = {},
    starts = {},
    goals = {},
  }
  for _, port in ipairs(request.goals) do
    if self:is_free(port.x, port.y) then
      search.goals[self:cell(port.x, port.y)] = port
    end
  end
  for _, port in ipairs(request.starts) do
    if self:is_free(port.x, port.y) then
      local state = self:cell(port.x, port.y) * 4 + port.way - 1
      search.starts[state], search.costs[state] = port, port.cost
      put(search.queue, port.cost + least_cost(request.target, port.x, port.y, port.way, search.step), state)
    end
  end
  if self:is_closed(request, search.goals, search.starts) then
    return nil
  end
  while self.steps > 0 do
    local state = take(search.queue)
    if not state then
      return nil
    elseif state == FINISH then
      local path = self:trace(search)
      local twice = crossed_twice(path)
      if not twice then
        return path
      end
      return self:find(without(request, path, twice))
    elseif not search.done[state] then
      search.done[state] = true
      self.steps = self.steps - 1
      local cell = math.floor(state / 4)
      local crosses = self.paths[cell] or self.sides[cell]
      local straight = crosses ~= nil or (request.tail and search.starts[state] ~= nil)
      reach(search, state, straight)
      self:expand(search, state, straight)
    end
  end
end

---Go straight from the cell after `x`, `y` to the one at `to_x`, `to_y`, as a path may: across the sides of frames and
---other paths, and with room to turn at the end. It uses up steps.
---@param x integer
---@param y integer
---@param to_x integer
---@param to_y integer in the same row or column
---@param request mermaid_text.router.Request
---@return integer|nil cost nil when something is in the way
function Router:walk(x, y, to_x, to_y, request)
  local dx = to_x > x and 1 or to_x < x and -1 or 0
  local dy = to_y > y and 1 or to_y < y and -1 or 0
  if not self:is_free(to_x, to_y) then
    return nil
  end
  local cost = 0
  while x ~= to_x or y ~= to_y do
    x, y = x + dx, y + dy
    self.steps = self.steps - 1
    local step = self:step_cost(self:cell(x, y), dx == 0 and 1 or 0, request)
    if not step then
      return nil
    end
    cost = cost + step
  end
  return cost
end

-- How many more rows and cells, and how many ports of each side, a loop tries for a way past what is there.
local LOOP_ROWS = 8
local LOOP_CELLS = 30
local LOOP_PORTS = 4

---A path from a box around one of its corners back to it, with room for a text of `width` cells and `height` rows on
---its run above or below the box. A search looks for the cheapest path, which has no run as long as that.
---@param request mermaid_text.router.Request the start and the goal are of the same box, `target`
---@param width integer
---@param height integer
---@return mermaid_text.router.Path|nil
---@return mermaid_text.router.Place|nil
function Router:find_loop(request, width, height)
  local box = request.target
  -- The rows of the text over and under its line.
  local over = math.floor((height - 1) / 2)
  local under = height - 1 - over
  -- The head and the tail have a cell of their own before the turn.
  local away = (request.head or request.tail) and 2 or 1
  ---@type mermaid_text.router.Path|nil, mermaid_text.router.Place|nil
  local best, best_place

  ---The ports on one side, those with the least `rank` first.
  ---@param ports mermaid_text.router.Port[]
  ---@param way mermaid_text.router.Way
  ---@param rank fun(port: mermaid_text.router.Port): integer
  ---@return mermaid_text.router.Port[]
  local function side_of(ports, way, rank)
    local found = util.filter(ports, function(port)
      return port.way == way and self:is_free(port.x, port.y)
    end)
    table.sort(found, function(a, b)
      local first, second = rank(a), rank(b)
      return first < second or (first == second and a.x * self.height + a.y < b.x * self.height + b.y)
    end)
    for index = #found, LOOP_PORTS + 1, -1 do
      found[index] = nil
    end
    return found
  end

  ---Take the loop between two ports with its run in row `y`, if there is one and it is the cheapest so far.
  ---@param beside mermaid_text.router.Port on the left or the right side
  ---@param along mermaid_text.router.Port on the top or the bottom side
  ---@param y integer
  ---@param reversed boolean whether the path starts at `along`
  ---@return boolean
  local function join(beside, along, y, reversed)
    local outward = beside.way == M.RIGHT and 1 or -1
    local down = self:walk(along.x, along.y, along.x, y, request)
    if not down then
      return false
    end
    local nearest = math.max((beside.x - along.x) * outward + away - 1, width + 5)
    local x, across = along.x, 0
    for distance = 1, nearest + LOOP_CELLS do
      x = x + outward
      local step = self:is_on(x, y) and self:step_cost(self:cell(x, y), 0, request)
      self.steps = self.steps - 1
      if not step then
        return false
      end
      across = across + step
      local out = distance >= nearest and self:is_free(x, y) and self:walk(beside.x, beside.y, x, beside.y, request)
      local up = out and self:walk(x, beside.y, x, y, request)
      if up then
        local first, last = beside, along
        local turns = { { x = x, y = beside.y }, { x = x, y = y }, { x = along.x, y = y } }
        if reversed then
          first, last, turns = along, beside, { turns[3], turns[2], turns[1] }
        end
        local path = M.path({ first, turns[1], turns[2], turns[3], last })
        path.cost = beside.cost + along.cost + down + across + out + up
        if best and best.cost <= path.cost then
          return true
        end
        self.steps = self.steps - #path.cells
        local place = self:place(path, width, height, request.head, request.tail)
        if place then
          best, best_place = path, place
          return true
        end
      end
    end
    return false
  end

  ---@param side mermaid_text.router.Way
  ---@param level mermaid_text.router.Way
  ---@param reversed boolean
  local function try(side, level, reversed)
    local outward = side == M.RIGHT and 1 or -1
    local corner = (side == M.RIGHT and box.x + box.width - 1 or box.x) + outward * away
    local starts, goals = request.starts, request.goals
    local besides = side_of(reversed and goals or starts, side, function(port)
      return port.cost
    end)
    -- The text is above or below the box when that is wide enough.
    local alongs = side_of(reversed and starts or goals, level, function(port)
      return math.abs(port.x - corner + outward * (width + 5))
    end)
    local down = level == M.DOWN and 1 or -1
    local least = math.max(away - 1, down > 0 and over or under)
    for row = least, least + LOOP_ROWS do
      for _, along in ipairs(alongs) do
        for _, beside in ipairs(besides) do
          if self.steps <= 0 or join(beside, along, along.y + down * row, reversed) then
            return
          end
        end
      end
    end
  end

  for _, reversed in ipairs({ false, true }) do
    for _, side in ipairs({ M.RIGHT, M.LEFT }) do
      try(side, M.DOWN, reversed)
      try(side, M.UP, reversed)
    end
  end
  return best, best_place
end

---The path through `points`, from a port to a port, each on a line with the one before it.
---@param points { x: integer, y: integer }[] the first and the last are ports
---@return mermaid_text.router.Path
function M.path(points)
  local start, goal = points[1], points[#points]
  ---@cast start mermaid_text.router.Port
  ---@cast goal mermaid_text.router.Port
  local cells = { { x = start.x, y = start.y } }
  for index = 2, #points do
    local x, y, to = points[index - 1].x, points[index - 1].y, points[index]
    while x ~= to.x or y ~= to.y do
      x = x + (to.x > x and 1 or to.x < x and -1 or 0)
      y = y + (to.y > y and 1 or to.y < y and -1 or 0)
      cells[#cells + 1] = { x = x, y = y }
    end
  end
  return { cells = cells, start = start, goal = goal, cost = 0 }
end

---The way from each cell of a path to the next, after the way into the first one: `ways[i]` goes into cell i and
---`ways[i + 1]` out of it, into the box at the end.
---@param path mermaid_text.router.Path
---@return mermaid_text.router.Way[]
function M.ways(path)
  local ways = { path.start.way }
  for index = 2, #path.cells do
    local from, to = path.cells[index - 1], path.cells[index]
    ways[index] = to.x > from.x and 2 or to.x < from.x and 4 or to.y > from.y and 3 or 1
  end
  ways[#ways + 1] = (path.goal.way + 1) % 4 + 1
  return ways
end

---Whether a text of `width` cells and `height` rows has room at `x`, `y`, with a blank cell on either side.
---@private
---@param x integer
---@param y integer
---@param width integer
---@param height integer
---@param covered fun(cell: integer): boolean whether the text may cover a cell of its own path
---@return boolean
function Router:has_room(x, y, width, height, covered)
  for row = y, y + height - 1 do
    for column = x - 1, x + width do
      if not self:is_free(column, row) or not covered(self:cell(column, row)) then
        return false
      end
    end
  end
  return true
end

---Find a place for a text on `path`, near the middle of a run that is near the middle of the path: on a run to
---the left or right, with a cell of the line on either side, or over a run up or down, with one above and one
---below.
---@param path mermaid_text.router.Path not taken yet
---@param width integer of the text
---@param height integer
---@param head boolean whether the last cell of the path has a head
---@param tail boolean whether the first one has
---@return mermaid_text.router.Place|nil
function Router:place(path, width, height, head, tail)
  local cells, ways = path.cells, M.ways(path)
  ---@type table<integer, integer>
  local own = {}
  for index, cell in ipairs(cells) do
    own[self:cell(cell.x, cell.y)] = index
  end
  -- For each cell, the first and the last one of the straight run that goes into it.
  local run, run_end = { 1 }, {}
  for index = 2, #cells do
    run[index] = ways[index] == ways[index - 1] and run[index - 1] or index - 1
  end
  for index = #cells, 1, -1 do
    run_end[index] = ways[index + 1] == ways[index] and run_end[index + 1] or index
  end
  ---@type mermaid_text.router.Place|nil
  local best
  local best_distance = math.huge
  for first = 2, #cells do
    local way = ways[first]
    local upright = way % 2 == 1
    -- On a line to the side the label covers a blank cell on either side of it too.
    local last = first + (upright and height or width + 2) - 1
    -- Twice as far from the middle of its run counts as much as from that of the path.
    local distance = 2 * math.abs(first + last - run[first] - run_end[first]) + math.abs(first + last - #cells - 1)
    -- The cells before and after it are pieces of line, or, above and below it, a head.
    local ended = not upright and ((first == 2 and tail) or (last + 1 == #cells and head))
    if last < #cells and distance < best_distance and not ended then
      local straight = ways[first - 1] == way and run[last + 1] < first and ways[last + 2] == way
      local from, to = cells[first], cells[last]
      local x, y = math.min(from.x, to.x) + 1, from.y - math.floor((height - 1) / 2)
      if upright then
        x, y = from.x - math.floor((width - 1) / 2), math.min(from.y, to.y)
      end
      local function covered(cell)
        local index = own[cell]
        return not index or (index >= first and index <= last)
      end
      if straight and self:has_room(x, y, width, height, covered) then
        best, best_distance =
          { x = x, y = y, width = width, height = height, row = not upright and from.y or nil }, distance
      end
    end
  end
  return best
end

---Take the cells of `path`: other paths cross it at right angles or go around it. Its turns and ends, and the label on
---it, are walls to them.
---@param path mermaid_text.router.Path
---@param place? mermaid_text.router.Place of its label
function Router:take(path, place)
  local cells, ways = path.cells, M.ways(path)
  for index, at in ipairs(cells) do
    local cell = self:cell(at.x, at.y)
    if self.paths[cell] or self.sides[cell] or index == 1 or index == #cells or ways[index] ~= ways[index + 1] then
      self.walls[cell] = true
    end
    self.paths[cell] = ways[index] % 2
    for _, offset in ipairs({ -self.width, 1, self.width, -1 }) do
      self.beside[cell + offset] = BESIDE_PATH
    end
  end
  if place then
    self:wall(place.x - 1, place.y, place.width + 2, place.height)
  end
end

return M
