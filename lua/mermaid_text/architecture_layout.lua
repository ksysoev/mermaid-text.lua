---@brief The layout of an architecture diagram as text. The nodes and the labels of edges get cells of a grid
--- (lua/mermaid_text/architecture_grid.lua), the edges routes along its lanes and channels
--- (lua/mermaid_text/architecture_routes.lua). Here the lanes and channels get their sizes, and all of it its place
--- on the canvas.
---
--- The straight pieces of the routes are put on tracks. Two pieces that touch on the same line of the lattice get
--- tracks of their own, so two edges never share a cell but where they cross, and there one passes over the other.
--- Only edges that meet at a junction are joined: the pieces on both sides of it are on one track, and those that
--- leave it at one side run together until their ways part. An edge that ends at a frame has a track of its own there:
--- where another one goes on into the group, it leaves that one before the frame. So a `┼` always is a junction. The
--- pieces on both sides of a label are on one track too, and the label is written there.
---
--- The tracks of a lane are counted from its middle, and a box is made large enough for the tracks that end at it. A
--- channel holds, one after the other, the frames that close in it, the innermost first, the tracks between them,
--- and the frames that open in it. A track is inside the frame of the innermost group that holds both ends of its
--- edge. A cell next to a box or a frame is never on a track, so a head there is on no other line.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Canvas = require("mermaid_text.canvas")
local Grid = require("mermaid_text.architecture_grid")
local Routes = require("mermaid_text.architecture_routes")

local M = {}

---The distances along an axis, in cells. `step`: from a track to the next one. `edge`: the blanks between a track and
---a box or a frame that is not around it. `gap`: the blanks between two boxes or frames, `crossed`: when a line crosses
---there, and `two_heads`: when that line has a head at both ends.
---@class mermaid_text.architecture_layout.Metrics
---@field step integer
---@field edge integer
---@field gap integer
---@field crossed integer
---@field two_heads integer

---@type table<mermaid_text.architecture_grid.Axis, mermaid_text.architecture_layout.Metrics>
local METRICS = {
  x = { step = 2, edge = 2, gap = 3, crossed = 3, two_heads = 3 },
  y = { step = 1, edge = 1, gap = 1, crossed = 2, two_heads = 3 },
}

-- How often the tracks are put in order: the best order of a line depends on that of the lines it meets.
local ORDER_ROUNDS = 3

-- Offsets that sort pieces of different zones, and of different tracks of a zone, between two lines of the lattice.
local ZONE, TRACK = 1e-3, 1e-7

---@type table<mermaid_text.architecture.Side, mermaid_text.canvas.Direction>
local INWARD = { L = "right", R = "left", T = "down", B = "up" }

---A run that leaves another one, and to which side of it: -1 to the left or up, 1 to the right or down.
---@class mermaid_text.architecture_layout.Turn
---@field run mermaid_text.architecture_layout.Run
---@field way integer 0 when that is not known yet

---Straight pieces of routes that are one line on the canvas.
---@class mermaid_text.architecture_layout.Run
---@field axis mermaid_text.architecture_grid.Axis the one it runs along
---@field line integer its line on the lattice
---@field zone integer where in a channel it is: 0 between the frames that close and those that open there
---@field first number where it starts on the lattice, along its axis
---@field last number
---@field fixed number[] where it ends at a node or a frame, along its axis
---@field straight integer the ends at nodes
---@field heads integer
---@field turns mermaid_text.architecture_layout.Turn[] the runs that leave it
---@field meets mermaid_text.architecture_layout.Run[] the runs it goes through a junction with
---@field track integer
---@field joined? mermaid_text.architecture_layout.Run the run it is a part of
---@field low number where it starts, tracks included, while a line is put in order
---@field high number

---A channel, or a lane, on the canvas.
---@class mermaid_text.architecture_layout.Band
---@field size integer the cells it takes
---@field zones table<integer, integer> of a channel: where the first track of a zone is
---@field closing table<integer, integer> of a channel: where the frame is that closes there, by its level
---@field opening table<integer, integer> of a channel: where the frame is that opens there, by its level
---@field before integer of a lane: its cells before its middle
---@field start integer

---What the layout keeps of a diagram.
---@class mermaid_text.architecture_layout.Layout
---@field grid mermaid_text.architecture_grid.Grid
---@field routes mermaid_text.architecture_routes.Route[]
---@field measure mermaid_text.Measure
---@field runs mermaid_text.architecture_layout.Run[] those that are part of no other
---@field parts mermaid_text.architecture_layout.Run[][] the run of each leg of each route
---@field levels table<mermaid_text.architecture_grid.Axis, { first: table<mermaid_text.architecture_grid.Item, integer>, last: table<mermaid_text.architecture_grid.Item, integer> }> how many frames in a group open, and close, on the same line as it
---@field depths table<mermaid_text.architecture_grid.Axis, { first: table<integer, integer>, last: table<integer, integer> }> the frames, one in the other, that open, and close, on a line
---@field bands table<mermaid_text.architecture_grid.Axis, table<integer, mermaid_text.architecture_layout.Band>> by the line of the lattice
---@field boxes table<mermaid_text.architecture_grid.Item, mermaid_text.architecture_layout.Box> of the nodes and labels
---@field extra table<mermaid_text.architecture_grid.Axis, table<integer, integer[]>> the cells added before and after the middle of a lane, for the titles of frames
local Layout = {}
Layout.__index = Layout

---The cells a node or a label takes on each side of the middle of its cell of the grid.
---@class mermaid_text.architecture_layout.Box
---@field left integer
---@field right integer
---@field up integer
---@field down integer
---@field text_width integer
---@field x integer of a label and a junction, which are where their lines are: how far that is from the middle of the lane
---@field y integer

---@type table<mermaid_text.architecture_grid.Axis, mermaid_text.architecture_grid.Axis>
local OTHER = { x = "y", y = "x" }

---@type table<mermaid_text.architecture_grid.Axis, string>
local SIZE = { x = "w", y = "h" }

---@param run mermaid_text.architecture_layout.Run
---@return mermaid_text.architecture_layout.Run
local function whole(run)
  while run.joined do
    run = run.joined or run
  end
  return run
end

---Make `a` and `b` one run.
---@param a mermaid_text.architecture_layout.Run
---@param b mermaid_text.architecture_layout.Run on the same line, in the same zone
local function join(a, b)
  a, b = whole(a), whole(b)
  if a == b then
    return
  end
  b.joined = a
  a.first, a.last = math.min(a.first, b.first), math.max(a.last, b.last)
  a.straight, a.heads = a.straight + b.straight, a.heads + b.heads
  for _, list in ipairs({ "fixed", "turns" }) do
    for _, item in ipairs(b[list]) do
      table.insert(a[list], item)
    end
  end
end

---Count the frames that open and close on each line, and where each is among them.
---@param axis mermaid_text.architecture_grid.Axis
function Layout:count_frames(axis)
  local levels = { first = {}, last = {} }
  local depths = { first = {}, last = {} }
  local size = SIZE[axis]
  local groups = self.grid.groups
  -- The groups in a group come after it.
  for index = #groups, 1, -1 do
    local group = groups[index]
    local parent = group.parent --[[@as mermaid_text.architecture_grid.Item]]
    local first, last = 2 * group[axis], 2 * (group[axis] + group[size])
    for side, line in pairs({ first = first, last = last }) do
      local level = levels[side][group] or 0
      levels[side][group] = level
      depths[side][line] = math.max(depths[side][line] or 0, level + 1)
      local parent_line = side == "first" and 2 * parent[axis] or 2 * (parent[axis] + parent[size])
      if parent.group and parent_line == line then
        levels[side][parent] = math.max(levels[side][parent] or 0, level + 1)
      end
    end
  end
  self.levels[axis], self.depths[axis] = levels, depths
end

---The zone of a piece on `line`, across `axis`, of an edge whose ends are both in `scope`.
---@param axis mermaid_text.architecture_grid.Axis
---@param line integer
---@param scope mermaid_text.architecture_grid.Item
---@return integer
function Layout:zone(axis, line, scope)
  if not scope.group or line % 2 == 1 then
    return 0
  end
  local levels, depths = self.levels[axis], self.depths[axis]
  if line == 2 * (scope[axis] + scope[SIZE[axis]]) then
    return levels.last[scope] - depths.last[line]
  elseif line == 2 * scope[axis] then
    return depths.first[line] - levels.first[scope]
  end
  return 0
end

---Where a route ends, on the lattice: at the side of the node, or of the frame.
---@param item mermaid_text.architecture_grid.End
---@param side mermaid_text.architecture.Side
---@param place integer of the middle of the cell, or of the line the frame is on
---@return number
local function end_place(item, side, place)
  local outward = (side == "R" or side == "B") and 1 or -1
  if item.group then
    return place - outward / 4
  elseif item.item.node and item.item.node.kind == "junction" then
    return place
  end
  return place + outward / 2
end

---Where edges leave a junction at one side and go straight on, let those that end at a frame that another one passes, or
---ends at too, step aside in the first channel: they get a leg there from one track of the lane to another.
function Layout:step_aside()
  ---@type table<string, { route: mermaid_text.architecture_routes.Route, backward: boolean, stub: boolean, reach: integer }[]>, string[]
  local by_side, keys = {}, {}
  for _, route in ipairs(self.routes) do
    local link = route.link
    for _, backward in ipairs({ false, true }) do
      local from, to = link.from, link.to
      local side = route.from_side
      if backward then
        from, to, side = to, from, route.to_side
      end
      if from.item.node and from.item.node.kind == "junction" and not from.group then
        local leg = route.legs[backward and #route.legs or 1]
        local axis = leg.way % 2 == 1 and "x" or "y"
        local key = ("%d %d %s"):format(from.item.x, from.item.y, side)
        if not by_side[key] then
          by_side[key] = {}
          keys[#keys + 1] = key
        end
        table.insert(by_side[key], {
          route = route,
          backward = backward,
          stub = #route.legs == 1 and to.group ~= nil and to.group ~= false,
          reach = math.abs(leg[axis .. "2"] - leg[axis .. "1"]),
        })
      end
    end
  end
  for _, key in ipairs(keys) do
    local furthest
    for _, edge in ipairs(by_side[key]) do
      -- One of those that reach as far as any stays on the line.
      if not furthest or edge.reach > furthest.reach or (edge.reach == furthest.reach and not edge.stub) then
        furthest = edge
      end
    end
    for _, edge in ipairs(by_side[key]) do
      if edge.stub and edge ~= furthest then
        local leg = edge.route.legs[1]
        local x, y = leg.x1, leg.y1
        if edge.backward then
          x, y = leg.x2, leg.y2
        end
        local out = (leg.way <= 2 and 1 or -1) * (edge.backward and -1 or 1)
        if leg.way % 2 == 1 then
          x = x + out
        else
          y = y + out
        end
        edge.route.legs = {
          { way = leg.way, x1 = leg.x1, y1 = leg.y1, x2 = x, y2 = y },
          { way = leg.way % 2 + 1, x1 = x, y1 = y, x2 = x, y2 = y, aside = true },
          { way = leg.way, x1 = x, y1 = y, x2 = leg.x2, y2 = leg.y2 },
        }
      end
    end
  end
end

---Make the runs of the legs of each route.
function Layout:make_runs()
  for index, route in ipairs(self.routes) do
    ---@type mermaid_text.architecture_layout.Run[]
    local parts = {}
    for number, leg in ipairs(route.legs) do
      local axis = leg.way % 2 == 1 and "x" or "y"
      local from, to = leg[axis .. "1"], leg[axis .. "2"]
      local line = leg[OTHER[axis] .. "1"]
      ---@type mermaid_text.architecture_layout.Run
      local run = {
        axis = axis,
        line = line,
        zone = self:zone(OTHER[axis], line, route.link.scope),
        first = 0,
        last = 0,
        fixed = {},
        straight = 0,
        heads = 0,
        turns = {},
        meets = {},
        track = 0,
        low = 0,
        high = 0,
      }
      run.first, run.last = math.min(from, to), math.max(from, to)
      for _, at_end in ipairs({
        { number == 1, route.link.from, route.from_side, from },
        { number == #route.legs, route.link.to, route.to_side, to },
      }) do
        if at_end[1] then
          local place = end_place(at_end[2], at_end[3], at_end[4])
          table.insert(run.fixed, place)
          if not at_end[2].group then
            -- A run ends beside the middle of a box, not on it: another one may end at the other side.
            if at_end[3] == "R" or at_end[3] == "B" then
              run.first = place
            else
              run.last = place
            end
          end
          run.straight = run.straight + (at_end[2].group and 0 or 1)
          run.heads = run.heads + (at_end[2].head and 1 or 0)
        end
      end
      parts[number] = run
      local before = parts[number - 1]
      if before then
        local leg_before = route.legs[number - 1]
        local way, way_before = leg.way <= 2 and 1 or -1, leg_before.way <= 2 and 1 or -1
        -- Which way a leg to another track of the lane goes is known only when the tracks are.
        way, way_before = leg.aside and 0 or way, leg_before.aside and 0 or way_before
        table.insert(before.turns, { run = run, way = way })
        table.insert(run.turns, { run = before, way = -way_before })
      end
    end
    self.parts[index] = parts
  end
end

---Join the runs that meet at a junction, those on both sides of a label, and those that leave a junction at one side
---up to where their ways part. The last leg to a frame is joined with none.
function Layout:join_runs()
  ---@type table<mermaid_text.architecture_grid.Item, table<mermaid_text.architecture_grid.Axis, mermaid_text.architecture_layout.Run>>
  local through = {}
  ---@type table<mermaid_text.architecture_grid.Item, table<string, mermaid_text.architecture_layout.Run>>
  local shared = {}
  for index, route in ipairs(self.routes) do
    local parts = self.parts[index]
    for _, backward in ipairs({ false, true }) do
      local at_end = backward and route.link.to or route.link.from
      local item = at_end.item
      local is_junction = item.node ~= nil and item.node.kind == "junction" and not at_end.group
      if is_junction or item.label then
        local run = parts[backward and #parts or 1]
        through[item] = through[item] or {}
        if through[item][run.axis] then
          join(through[item][run.axis], run)
        end
        through[item][run.axis] = run
      end
      if is_junction then
        shared[item] = shared[item] or {}
        local key = ""
        for step = 1, #parts do
          local number = backward and #parts + 1 - step or step
          local leg = route.legs[number]
          local way = backward and (leg.way + 1) % 4 + 1 or leg.way
          key = ("%s %d/%d"):format(key, way, parts[number].zone)
          local far_end = backward and route.link.from or route.link.to
          if step == #parts and far_end.group then
            break
          elseif shared[item][key] then
            join(shared[item][key], parts[number])
          else
            shared[item][key] = parts[number]
          end
          key = ("%s %d,%d"):format(key, backward and leg.x1 or leg.x2, backward and leg.y1 or leg.y2)
        end
      end
    end
  end
  for _, parts in ipairs(self.parts) do
    for number, run in ipairs(parts) do
      if not run.joined then
        self.runs[#self.runs + 1] = run
      end
      parts[number] = whole(run)
    end
  end
  for _, run in ipairs(self.runs) do
    for _, turn in ipairs(run.turns) do
      turn.run = whole(turn.run)
    end
  end
  for _, runs in pairs(through) do
    if runs.x and runs.y then
      table.insert(whole(runs.x).meets, whole(runs.y))
    end
  end
end

---Where `run` is across its axis, on the lattice, its zone and its track included.
---@param run mermaid_text.architecture_layout.Run
---@return number
local function place_of(run)
  return run.line + run.zone * ZONE + run.track * TRACK
end

---How much a line at `place` crosses `run`: half when it is as far as an end of it.
---@param run mermaid_text.architecture_layout.Run
---@param place number
---@return number
local function crosses(run, place)
  if place < run.low or place > run.high then
    return 0
  end
  return (place == run.low or place == run.high) and 0.5 or 1
end

---The crossings between two runs of a line, and the runs that leave them, when `a` is before `b`.
---@param a mermaid_text.architecture_layout.Run
---@param b mermaid_text.architecture_layout.Run
---@return number
local function crossings(a, b)
  local count = 0
  for _, turn in ipairs(a.turns) do
    if turn.way > 0 then
      count = count + crosses(b, place_of(turn.run))
    end
  end
  for _, turn in ipairs(b.turns) do
    if turn.way < 0 then
      count = count + crosses(a, place_of(turn.run))
    end
  end
  return count
end

---Whether two runs of a line may not be on one track.
---@param a mermaid_text.architecture_layout.Run
---@param b mermaid_text.architecture_layout.Run
---@return boolean
local function touch(a, b)
  return a.first <= b.last and b.first <= a.last
end

---Set where each run starts and ends, its tracks included.
---@param runs mermaid_text.architecture_layout.Run[]
local function set_spans(runs)
  for _, run in ipairs(runs) do
    run.low, run.high = math.huge, -math.huge
    for _, place in ipairs(run.fixed) do
      run.low, run.high = math.min(run.low, place), math.max(run.high, place)
    end
    for _, turn in ipairs(run.turns) do
      local place = place_of(turn.run)
      run.low, run.high = math.min(run.low, place), math.max(run.high, place)
    end
  end
end

---Give the runs of a line and a zone their tracks: in the order with the fewest crossings, the first of `runs` on
---track 0 and the others as close to it as they can be.
---@param runs mermaid_text.architecture_layout.Run[] the ones to keep straight first
local function assign_tracks(runs)
  set_spans(runs)
  ---@type mermaid_text.architecture_layout.Run[]
  local order = {}
  local middle = 1
  for _, run in ipairs(runs) do
    -- The crossings with `run` at the start, and then at each place further on.
    local cost = 0
    ---@type number[]
    local changes = {}
    for index, other in ipairs(order) do
      changes[index] = 0
      if touch(run, other) then
        local before = crossings(run, other)
        cost = cost + before
        changes[index] = crossings(other, run) - before
      end
    end
    local best, best_cost, best_distance = 1, math.huge, math.huge
    for index = 1, #order + 1 do
      cost = cost + (changes[index - 1] or 0)
      -- The places next to the middle one are after it and before it.
      local distance = index > middle and index - middle - 0.5 or middle - index + 1
      if cost < best_cost or (cost == best_cost and distance < best_distance) then
        best, best_cost, best_distance = index, cost, distance
      end
    end
    table.insert(order, best, run)
    if #order > 1 and best <= middle then
      middle = middle + 1
    end
  end
  for step = 1, -1, -2 do
    for index = step == 1 and middle or middle - 1, step == 1 and #order or 1, step do
      local run = order[index]
      run.track = 0
      for other = step == 1 and middle or #order, index - step, step do
        local track = order[other].track + step
        if (track - run.track) * step > 0 and touch(run, order[other]) then
          run.track = track
        end
      end
    end
  end
end

---Give every run its track.
function Layout:set_tracks()
  ---@type table<string, mermaid_text.architecture_layout.Run[]>, mermaid_text.architecture_layout.Run[][]
  local by_line, lines = {}, {}
  local numbers = {}
  for index, run in ipairs(self.runs) do
    numbers[run] = index
    local key = ("%s %d %d"):format(run.axis, run.line, run.zone)
    if not by_line[key] then
      by_line[key] = {}
      lines[#lines + 1] = by_line[key]
    end
    table.insert(by_line[key], run)
  end
  for _, runs in ipairs(lines) do
    table.sort(runs, function(a, b)
      if a.straight ~= b.straight then
        return a.straight > b.straight
      elseif a.last - a.first ~= b.last - b.first then
        return a.last - a.first > b.last - b.first
      end
      return numbers[a] < numbers[b]
    end)
  end
  for _ = 1, ORDER_ROUNDS do
    for _, runs in ipairs(lines) do
      assign_tracks(runs)
    end
  end
  for _, runs in ipairs(lines) do
    local lowest = 0
    for _, run in ipairs(runs) do
      lowest = run.line % 2 == 0 and math.min(lowest, run.track) or 0
    end
    for _, run in ipairs(runs) do
      run.track = run.track - lowest
    end
  end
end

---The cells between the middle of a lane and a track of it.
---@param run mermaid_text.architecture_layout.Run
---@return integer
local function lane_offset(run)
  return run.track * METRICS[OTHER[run.axis]].step
end

---Size the boxes: large enough for their texts, and for the runs that end at them.
function Layout:size_boxes()
  local measure = self.measure
  for _, cell in ipairs(self.grid.cells) do
    local lines = cell.label or cell.node and cell.node.label or {}
    local width = 0
    for _, line in ipairs(lines) do
      width = math.max(width, measure.width(line))
    end
    ---@type mermaid_text.architecture_layout.Box
    local box = { left = 0, right = 0, up = 0, down = 0, text_width = width, x = 0, y = 0 }
    if cell.label then
      box.left = math.floor((width - 1) / 2) + 1
      box.right = width + 1 - box.left
      box.up = math.floor((#lines - 1) / 2)
      box.down = #lines - 1 - box.up
    elseif cell.node and cell.node.kind == "service" then
      box.left = math.floor((width + 3) / 2)
      box.right = width + 3 - box.left
      -- The rows of a cylinder's top are one more than those of a box.
      box.up = math.floor((#lines - 1) / 2) + (cell.node.shape == "cylinder" and 2 or 1)
      box.down = #lines - 1 - math.floor((#lines - 1) / 2) + 1
    end
    self.boxes[cell] = box
  end
  for index, route in ipairs(self.routes) do
    local parts = self.parts[index]
    for _, item in ipairs({ { route.link.from, parts[1] }, { route.link.to, parts[#parts] } }) do
      local cell, run = item[1].item, item[2]
      local box, offset = self.boxes[cell], lane_offset(run)
      if cell.label or (cell.node.kind == "junction" and not item[1].group) then
        box[OTHER[run.axis]] = offset
      elseif not item[1].group then
        if run.axis == "y" then
          box.left, box.right = math.max(box.left, 1 - offset), math.max(box.right, 1 + offset)
        else
          box.up = math.max(box.up, (cell.node.shape == "cylinder" and 2 or 1) - offset)
          box.down = math.max(box.down, 1 + offset)
        end
      end
    end
  end
end

---Size the lanes along `axis`: the columns for "x".
---@param axis mermaid_text.architecture_grid.Axis
function Layout:size_lanes(axis)
  ---@type table<integer, integer>, table<integer, integer>
  local before, after = {}, {}
  local function hold(lane, low, high)
    before[lane], after[lane] = math.max(before[lane] or 0, -low), math.max(after[lane] or 0, high)
  end
  for cell, box in pairs(self.boxes) do
    local offset = box[axis]
    if axis == "x" then
      hold(cell.x, offset - box.left, offset + box.right)
    else
      hold(cell.y, offset - box.up, offset + box.down)
    end
  end
  for _, run in ipairs(self.runs) do
    if run.axis ~= axis and run.line % 2 == 1 then
      hold((run.line - 1) / 2, lane_offset(run), lane_offset(run))
    end
  end
  for lane = 0, self.grid[axis == "x" and "columns" or "rows"] - 1 do
    local extra = self.extra[axis][lane] or { 0, 0 }
    local first, last = (before[lane] or 0) + extra[1], (after[lane] or 0) + extra[2]
    self.bands[axis][2 * lane + 1] =
      { size = first + 1 + last, before = first, start = 0, zones = {}, closing = {}, opening = {} }
  end
end

---Size a channel along `axis`, and place the frames and the tracks in it.
---@param axis mermaid_text.architecture_grid.Axis
---@param line integer its line on the lattice
---@param tracks table<integer, integer> the tracks in each zone
---@param gap integer the blanks between the boxes and frames on its two sides when it has no tracks
---@param last_line integer the last channel
function Layout:size_channel(axis, line, tracks, gap, last_line)
  local metrics = METRICS[axis]
  local closings, openings = self.depths[axis].last[line] or 0, self.depths[axis].first[line] or 0
  ---@type mermaid_text.architecture_layout.Band
  local band = { size = 0, before = 0, start = 0, zones = {}, closing = {}, opening = {} }
  -- Nothing is before the first channel, nor after the last one: `at` is the last cell that is taken.
  local at = line == 0 and closings == 0 and -1 or 0
  local empty = line == 0
  local function add_tracks(zone, before, after, blanks)
    local count = tracks[zone] or 0
    if count > 0 then
      band.zones[zone] = at + 1 + (empty and 0 or before)
      at = band.zones[zone] + (count - 1) * metrics.step + after
      empty = false
    elseif not empty then
      at = at + blanks
    end
  end
  for level = 0, closings - 1 do
    add_tracks(level - closings, metrics.edge, 1, 1)
    band.closing[level] = at + 1
    at = at + 1
  end
  local at_end = line == last_line
  add_tracks(0, metrics.edge, at_end and 0 or metrics.edge, at_end and 0 or gap)
  for level = openings - 1, 0, -1 do
    band.opening[level] = at + 1
    at = at + 1
    empty = false
    add_tracks(openings - level, 1, metrics.edge, 1)
  end
  band.size = line == 0 and at + 1 or at
  band.before = line == 0 and 1 or 0
  self.bands[axis][line] = band
end

---Size the channels and place the bands along `axis`.
---@param axis mermaid_text.architecture_grid.Axis
function Layout:place_bands(axis)
  self:size_lanes(axis)
  local last_line = 2 * self.grid[axis == "x" and "columns" or "rows"]
  ---@type table<integer, table<integer, integer>>, table<integer, integer>
  local tracks, gaps = {}, {}
  local metrics = METRICS[axis]
  for _, run in ipairs(self.runs) do
    if run.axis ~= axis then
      tracks[run.line] = tracks[run.line] or {}
      tracks[run.line][run.zone] = math.max(tracks[run.line][run.zone] or 0, run.track + 1)
    else
      -- A line needs room for its ends only, next to a box, a frame or a junction.
      local blanks = run.heads > 1 and metrics.two_heads or metrics.crossed
      for _, place in ipairs(run.fixed) do
        for _, line in ipairs({ 2 * math.ceil(place / 2 - 0.5), 2 * math.floor(place / 2 + 0.5) }) do
          if line >= run.first and line <= run.last then
            gaps[line] = math.max(gaps[line] or 0, blanks)
          end
        end
      end
    end
  end
  local start = 0
  for line = 0, last_line do
    if line % 2 == 0 then
      self:size_channel(axis, line, tracks[line] or {}, gaps[line] or metrics.gap, last_line)
    end
    local band = self.bands[axis][line]
    band.start = start
    start = start + band.size
  end
end

---Where `run` is on the canvas, across its axis.
---@param run mermaid_text.architecture_layout.Run
---@return integer
function Layout:track_place(run)
  local across = OTHER[run.axis]
  local band = self.bands[across][run.line]
  if run.line % 2 == 1 then
    return band.start + band.before + lane_offset(run)
  end
  return band.start - 1 + band.before + band.zones[run.zone] + run.track * METRICS[across].step
end

---The first and the last cell of the frame of `group` along `axis`.
---@param group mermaid_text.architecture_grid.Item
---@param axis mermaid_text.architecture_grid.Axis
---@return integer first
---@return integer last
function Layout:frame_place(group, axis)
  local first = self.bands[axis][2 * group[axis]]
  local last = self.bands[axis][2 * (group[axis] + group[SIZE[axis]])]
  return first.start - 1 + first.before + first.opening[self.levels[axis].first[group]],
    last.start - 1 + last.closing[self.levels[axis].last[group]]
end

---The middle of `cell` on the canvas.
---@param cell mermaid_text.architecture_grid.Item
---@param axis mermaid_text.architecture_grid.Axis
---@return integer
function Layout:middle(cell, axis)
  local band = self.bands[axis][2 * cell[axis] + 1]
  return band.start + band.before + self.boxes[cell][axis]
end

---@param group mermaid_text.architecture_grid.Item
---@return string
local function title_of(group)
  return table.concat(group.group.title, " ")
end

---Where the title of `group` goes on its frame, so that no line cuts it: the x of the blank before it.
---@param group mermaid_text.architecture_grid.Item
---@param crossers table<mermaid_text.architecture_grid.Item, mermaid_text.architecture_layout.Run[]> the runs that cross the top of a frame, or end there
---@return integer|nil x nil when there is no room
---@return integer missing the cells that are missing after the last line
---@return boolean cut whether a line crosses the top
function Layout:title_place(group, crossers)
  local first, last = self:frame_place(group, "x")
  local width = self.measure.width(title_of(group)) + 2
  ---@type integer[]
  local places = {}
  for _, run in ipairs(crossers[group] or {}) do
    places[#places + 1] = self:track_place(run)
  end
  table.sort(places)
  places[#places + 1] = last - 1
  local from = first + 2
  for index, place in ipairs(places) do
    if place - from >= width then
      return from, 0, #places > 1
    elseif index < #places then
      from = math.max(from, place + 2)
    end
  end
  return nil, width - (last - 1 - from), #places > 1
end

---The vertical runs that cross the top of each frame, or end at it from above.
---@return table<mermaid_text.architecture_grid.Item, mermaid_text.architecture_layout.Run[]>
function Layout:title_crossers()
  ---@type table<mermaid_text.architecture_grid.Item, mermaid_text.architecture_layout.Run[]>
  local crossers = {}
  for _, group in ipairs(self.grid.groups) do
    crossers[group] = {}
    local top = 2 * group.y
    local zone = self.depths.y.first[top] - self.levels.y.first[group]
    for _, run in ipairs(self.runs) do
      if run.axis == "y" and run.line > 2 * group.x and run.line < 2 * (group.x + group.w) then
        local above, below = run.first < top, run.last > top
        for _, turn in ipairs(run.turns) do
          if turn.run.line == top then
            above = above or turn.run.zone < zone
            below = below or turn.run.zone >= zone
          end
        end
        for _, place in ipairs(run.fixed) do
          -- Also at a frame that closes or opens in the same channel.
          above, below = above or place < top, below or place > top
        end
        if above and below then
          table.insert(crossers[group], run)
        end
      end
    end
  end
  return crossers
end

---Place everything, and widen the groups whose titles have no room.
function Layout:place()
  self:size_boxes()
  self:place_bands("y")
  self:place_bands("x")
  local crossers = self:title_crossers()
  for _, group in ipairs(self.grid.groups) do
    local x, missing, cut = self:title_place(group, crossers)
    while not x do
      -- On both sides of the boxes, or after the line that crosses the frame.
      for lane = cut and group.x + group.w - 1 or group.x, group.x + group.w - 1 do
        local extra = self.extra.x[lane] or { 0, 0 }
        local cells = math.ceil(missing / (cut and 1 or group.w))
        local before = cut and 0 or math.floor(cells / 2)
        self.extra.x[lane] = { extra[1] + before, extra[2] + cells - before }
      end
      self:place_bands("x")
      x, missing, cut = self:title_place(group, crossers)
    end
  end
end

---Draw the lines of a text around the middle `x`, `y`.
---@param canvas mermaid_text.Canvas
---@param lines string[]
---@param x integer
---@param y integer the row of the first line
---@param width integer of the widest line
function Layout:draw_text(canvas, lines, x, y, width)
  for index, line in ipairs(lines) do
    local offset = math.floor((width - self.measure.width(line)) / 2)
    canvas:text(x - math.floor((width - 1) / 2) + offset, y + index - 1, line, "text")
  end
end

---Draw a node or a label.
---@param canvas mermaid_text.Canvas
---@param cell mermaid_text.architecture_grid.Item
---@param connected table<mermaid_text.architecture_grid.Item, boolean> the junctions with edges
function Layout:draw_cell(canvas, cell, connected)
  local box, x, y = self.boxes[cell], self:middle(cell, "x"), self:middle(cell, "y")
  if cell.label then
    self:draw_text(canvas, cell.label, x, y - box.up, box.text_width)
  elseif cell.node and cell.node.kind == "junction" then
    if not connected[cell] then
      canvas:text(x, y, "┼", "edge")
    end
  elseif cell.node then
    local top = cell.node.shape == "cylinder" and 2 or 1
    canvas:box(x - box.left, y - box.up, box.left + 1 + box.right, box.up + 1 + box.down, cell.node.shape)
    local spare = box.up + box.down - top - #cell.node.label
    -- The box may be wider on one side, for the lines that end there.
    local shift = math.floor((box.right - box.left) / 2)
    self:draw_text(canvas, cell.node.label, x + shift, y - box.up + top + math.floor(spare / 2), box.text_width)
  end
end

---Where the line of a route starts at one of its ends, along the axis of the run there: on the border of a box without
---a head, else in the cell next to it.
---@param item mermaid_text.architecture_grid.End
---@param side mermaid_text.architecture.Side
---@param run mermaid_text.architecture_layout.Run
---@return integer place
---@return integer outward 1 or -1
function Layout:line_start(item, side, run)
  local cell, axis = item.item, run.axis
  local outward = (side == "R" or side == "B") and 1 or -1
  if item.group then
    local first, last = self:frame_place(cell.parent --[[@as mermaid_text.architecture_grid.Item]], axis)
    return (outward > 0 and last or first) + outward, outward
  end
  local middle, box = self:middle(cell, axis), self.boxes[cell]
  if cell.label then
    if axis == "x" then
      -- Next to the text of its row, which may be shorter than others.
      local width = self.measure.width(cell.label[box.up + 1])
      local first = middle - math.floor((box.text_width - 1) / 2) + math.floor((box.text_width - width) / 2)
      return outward > 0 and first + width + 1 or first - 2, outward
    end
    return outward > 0 and middle + box.down + 1 or middle - box.up - 1, outward
  elseif cell.node.kind == "junction" then
    return middle, outward
  end
  local border = axis == "x" and (outward > 0 and box.right or -box.left) or (outward > 0 and box.down or -box.up)
  return middle + border + (item.head and outward or 0), outward
end

---Draw the line of a route, without its heads.
---@param canvas mermaid_text.Canvas
---@param index integer its number
---@param net integer the group of its lines on the canvas
function Layout:draw_route(canvas, index, net)
  local route, parts = self.routes[index], self.parts[index]
  for number, run in ipairs(parts) do
    local place = self:track_place(run)
    local from = number > 1 and self:track_place(parts[number - 1])
      or self:line_start(route.link.from, route.from_side, run)
    local to = number < #parts and self:track_place(parts[number + 1])
      or self:line_start(route.link.to, route.to_side, run)
    if run.axis == "x" then
      canvas:line(from, place, to, place, "edge", net)
    else
      canvas:line(place, from, place, to, "edge", net)
    end
  end
end

---Draw the ends of a route: their heads, and their joints with frames.
---@param canvas mermaid_text.Canvas
---@param index integer the number of the route
function Layout:draw_ends(canvas, index)
  local route, parts = self.routes[index], self.parts[index]
  for _, at_end in ipairs({
    { route.link.from, route.from_side, parts[1] },
    { route.link.to, route.to_side, parts[#parts] },
  }) do
    local item, side, run = at_end[1], at_end[2], at_end[3]
    local place, outward = self:line_start(item, side, run)
    local across = self:track_place(run)
    if item.head then
      if not item.group and item.item.node.kind == "junction" then
        place = place + outward
      end
      canvas:arrow(run.axis == "x" and place or across, run.axis == "x" and across or place, INWARD[side])
    elseif item.group then
      if run.axis == "x" then
        canvas:join(place - outward, across, place, across)
      else
        canvas:join(across, place - outward, across, place)
      end
    end
  end
end

---The number of the net of each route: the routes that meet at a junction or a label are one.
---@return integer[]
function Layout:nets()
  ---@type integer[], table<mermaid_text.architecture_grid.Item, integer>
  local nets, by_item = {}, {}
  local function first_of(net)
    while nets[net] ~= net do
      net = nets[net]
    end
    return net
  end
  for index, route in ipairs(self.routes) do
    nets[index] = index
    for _, item in ipairs({ route.link.from, route.link.to }) do
      local cell = item.item
      if cell.label or (cell.node.kind == "junction" and not item.group) then
        local other = by_item[cell]
        by_item[cell] = other or index
        nets[first_of(index)] = first_of(other or index)
      end
    end
  end
  for index = 1, #nets do
    nets[index] = first_of(index)
  end
  return nets
end

---Where two lines of one net cross and do not meet, draw one that passes over the other: on the canvas they join.
---@param canvas mermaid_text.Canvas
---@param nets integer[]
function Layout:part_crossings(canvas, nets)
  ---@type table<integer, table<mermaid_text.architecture_grid.Axis, mermaid_text.architecture_layout.Run[]>>
  local by_net = {}
  ---@type table<mermaid_text.architecture_layout.Run, boolean>
  local seen = {}
  for index, parts in ipairs(self.parts) do
    local net = by_net[nets[index]] or { x = {}, y = {} }
    by_net[nets[index]] = net
    for _, run in ipairs(parts) do
      if not seen[run] then
        seen[run] = true
        table.insert(net[run.axis], run)
      end
    end
  end
  for _, net in pairs(by_net) do
    for _, across in ipairs(net.x) do
      ---@type table<mermaid_text.architecture_layout.Run, boolean>
      local met = {}
      for _, turn in ipairs(across.turns) do
        met[turn.run] = true
      end
      for _, run in ipairs(across.meets) do
        met[run] = true
      end
      for _, down in ipairs(net.y) do
        local x, y = place_of(down), place_of(across)
        if not met[down] and x > across.low and x < across.high and y > down.low and y < down.high then
          canvas:text(self:track_place(down), self:track_place(across), "│", "edge")
        end
      end
    end
  end
end

---@param canvas mermaid_text.Canvas
function Layout:draw(canvas)
  local crossers = self:title_crossers()
  for index, group in ipairs(self.grid.groups) do
    local left, right = self:frame_place(group, "x")
    local top, bottom = self:frame_place(group, "y")
    canvas:frame(
      left,
      top,
      right - left + 1,
      bottom - top + 1,
      title_of(group),
      index,
      (self:title_place(group, crossers))
    )
  end
  ---@type table<mermaid_text.architecture_grid.Item, boolean>
  local connected = {}
  for _, route in ipairs(self.routes) do
    connected[route.link.from.item] = connected[route.link.from.item] or not route.link.from.group
    connected[route.link.to.item] = connected[route.link.to.item] or not route.link.to.group
  end
  for _, cell in ipairs(self.grid.cells) do
    self:draw_cell(canvas, cell, connected)
  end
  local nets = self:nets()
  for index = 1, #self.routes do
    self:draw_route(canvas, index, #self.grid.groups + nets[index])
  end
  set_spans(self.runs)
  self:part_crossings(canvas, nets)
  -- Last, as a line that is drawn over a frame takes the joint of another one.
  for index = 1, #self.routes do
    self:draw_ends(canvas, index)
  end
end

---Draw an architecture diagram.
---@param model mermaid_text.architecture.Model
---@param measure mermaid_text.Measure
---@return mermaid_text.Canvas
function M.draw(model, measure)
  local grid = Grid.place(model)
  local layout = setmetatable({
    grid = grid,
    routes = Routes.find(grid),
    measure = measure,
    runs = {},
    parts = {},
    levels = {},
    depths = {},
    bands = { x = {}, y = {} },
    boxes = {},
    extra = { x = {}, y = {} },
  }, Layout)
  layout:count_frames("x")
  layout:count_frames("y")
  layout:step_aside()
  layout:make_runs()
  layout:join_runs()
  layout:set_tracks()
  layout:place()
  local canvas = Canvas.new(measure)
  layout:draw(canvas)
  return canvas
end

return M
