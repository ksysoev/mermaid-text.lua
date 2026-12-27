---@brief Where the nodes of a mermaid_text.architecture.Model go: each gets a cell, a column and a row, of one grid
--- for the whole diagram. The sides an edge names are hints: `a:R -- L:b` puts `a` before `b` on the same row,
--- `a:B -- T:b` puts `a` above `b` in the same column, and `a:T -- L:b` puts `b` above `a` and to the right of it.
--- `align` lines nodes up. A label of an edge is an item with a cell of its own, between the two ends, so nothing
--- else is ever drawn where it is.
---
--- A group is placed before the group it is in, and is a block of cells there. So a group holds the cells of its own
--- members and no others, and as the blocks end up on one grid, columns and rows line up across groups. In a group,
--- the hints are constraints on the distance of two items along an axis, which are taken in one by one. One that
--- contradicts those before it is left out: first that the two are in line, then which one comes first. When hints put
--- two items in one cell, the last one of those that do is left out too. As a group is placed without the ones around it,
--- what the hints across its frame say of its members, by way of nodes outside, is found first, on a grid without
--- groups, and taken in after its own hints. Items that no hint keeps apart are put one below the other when their
--- edges leave them left and right, else side by side. Items that no edge connects are placed on their own, and then
--- packed.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local util = require("mermaid_text.util")

local M = {}

---An item to place: a node, the label of an edge, a group, or the blank of a group without members. A group's `x`
---and `y` are counted in the group it is in until everything is placed.
---@class mermaid_text.architecture_grid.Item
---@field node? mermaid_text.architecture.Node
---@field label? string[] the lines of the label of an edge
---@field group? mermaid_text.architecture.Group nil for the whole diagram too
---@field members? mermaid_text.architecture_grid.Item[] what is in a group, and in the whole diagram
---@field parent? mermaid_text.architecture_grid.Item the group it is in; nil for the whole diagram
---@field depth integer 0 for the whole diagram, one more for each group around it
---@field lnum integer
---@field x integer its first column, from 0
---@field y integer its first row, from 0
---@field w integer the columns it takes
---@field h integer the rows it takes
---@field across integer the ends of edges to outside the item that are at a left or a right side
---@field along integer the ends of edges to outside the item that are at a top or a bottom side
---@field hints mermaid_text.architecture_grid.Hint[] of a group: those between two of its members

---An end of a link.
---@class mermaid_text.architecture_grid.End
---@field item mermaid_text.architecture_grid.Item a node or a label
---@field side? mermaid_text.architecture.Side nil for any side of a label that the other link of the label is not at
---@field group boolean it is at the frame of the node's group
---@field head boolean

---An edge as it is drawn: whole, or one of the two parts of an edge with a label.
---@class mermaid_text.architecture_grid.Link
---@field from mermaid_text.architecture_grid.End
---@field to mermaid_text.architecture_grid.End
---@field scope mermaid_text.architecture_grid.Item the innermost group that holds both ends, or the whole diagram

---What is known of the places of two items.
---@class mermaid_text.architecture_grid.Hint
---@field from mermaid_text.architecture_grid.Item a node or a label
---@field to mermaid_text.architecture_grid.Item a node or a label
---@field x integer -1 when `from` is to the left of `to`, 1 when it is to the right, else 0
---@field y integer -1 when `from` is above `to`, 1 when it is below, else 0
---@field line? "x"|"y" the coordinate they share: "x" in a column, "y" on a row
---@field implied? { axis: mermaid_text.architecture_grid.Axis, distance: integer } what other hints together say of the two: `to` is at least so far after `from`, or in line with it when the distance is 0

---The grid of a diagram.
---@class mermaid_text.architecture_grid.Grid
---@field columns integer
---@field rows integer
---@field root mermaid_text.architecture_grid.Item the whole diagram
---@field cells mermaid_text.architecture_grid.Item[] the items without members
---@field groups mermaid_text.architecture_grid.Item[] a parent comes before the groups in it
---@field links mermaid_text.architecture_grid.Link[]
---@field hints mermaid_text.architecture_grid.Hint[] those of all groups, the ones that count first at the start

---@alias mermaid_text.architecture_grid.Axis "x"|"y"

---@type table<mermaid_text.architecture.Side, mermaid_text.architecture.Side>
M.OPPOSITE = { L = "R", R = "L", T = "B", B = "T" }

---Where the other end of an edge is from a side: the axis, and -1 when it comes after on it.
---@type table<mermaid_text.architecture.Side, { [1]: mermaid_text.architecture_grid.Axis, [2]: integer }>
local TOWARDS = { L = { "x", 1 }, R = { "x", -1 }, T = { "y", 1 }, B = { "y", -1 } }

-- The items without edges on a row, at least.
local SHELF = 4

-- How often a group is placed again without only the hints that put two items in one cell. After that, half of them
-- are left out each time: only a large diagram full of contradictions comes this far.
local CAREFUL_ROUNDS = 10

---@param parent mermaid_text.architecture_grid.Item|nil
---@param lnum integer
---@return mermaid_text.architecture_grid.Item
local function new_item(parent, lnum)
  local depth = parent and parent.depth + 1 or 0
  ---@type mermaid_text.architecture_grid.Item
  local item =
    { parent = parent, depth = depth, lnum = lnum, x = 0, y = 0, w = 1, h = 1, across = 0, along = 0, hints = {} }
  if parent then
    parent.members[#parent.members + 1] = item
  end
  return item
end

---The innermost group that holds both items, and the two members of it that are or hold them.
---@param a mermaid_text.architecture_grid.Item
---@param b mermaid_text.architecture_grid.Item not `a`, nor in it or around it
---@return mermaid_text.architecture_grid.Item scope
---@return mermaid_text.architecture_grid.Item in_a
---@return mermaid_text.architecture_grid.Item in_b
local function common(a, b)
  while a.depth > b.depth do
    a = a.parent or a
  end
  while b.depth > a.depth do
    b = b.parent or b
  end
  while a.parent ~= b.parent do
    a, b = a.parent or a, b.parent or b
  end
  return a.parent or a, a, b
end

---Count the end of an edge at `side` of `item` for it and for the groups it leaves.
---@param item mermaid_text.architecture_grid.Item
---@param side mermaid_text.architecture.Side|nil
---@param scope mermaid_text.architecture_grid.Item
local function count_end(item, side, scope)
  while side and item ~= scope do
    if side == "L" or side == "R" then
      item.across = item.across + 1
    else
      item.along = item.along + 1
    end
    item = item.parent --[[@as mermaid_text.architecture_grid.Item]]
  end
end

---The hint of the sides at the two ends of a link: none, but that they are connected, when they are the same.
---@param from mermaid_text.architecture_grid.Item
---@param from_side mermaid_text.architecture.Side
---@param to mermaid_text.architecture_grid.Item
---@param to_side mermaid_text.architecture.Side
---@return mermaid_text.architecture_grid.Hint
local function hint_of(from, from_side, to, to_side)
  ---@type mermaid_text.architecture_grid.Hint
  local hint = { from = from, to = to, x = 0, y = 0 }
  if from_side ~= to_side then
    local axis, order = TOWARDS[from_side][1], TOWARDS[from_side][2]
    hint[axis] = order
    axis, order = TOWARDS[to_side][1], TOWARDS[to_side][2]
    hint[axis] = -order
    if M.OPPOSITE[from_side] == to_side then
      hint.line = axis == "x" and "y" or "x"
    end
  end
  return hint
end

---Keep in line only one pair of nodes for a side of a node: when three edges come in on one side, only one can be
---straight. It is the one in the middle, as the nodes at their other ends are put next to each other in their order.
---@param hints mermaid_text.architecture_grid.Hint[]
---@param ports string[][] the two sides each hint joins, each as a key
local function choose_straight(hints, ports)
  ---@type table<string, integer[]>
  local by_port = {}
  for index, hint in ipairs(hints) do
    for _, key in ipairs(hint.line and ports[index] or {}) do
      by_port[key] = by_port[key] or {}
      table.insert(by_port[key], index)
    end
  end
  ---@type table<string, boolean>, table<integer, boolean>
  local used, straight = {}, {}
  for _, middle_only in ipairs({ true, false }) do
    for index, hint in ipairs(hints) do
      local fits = hint.line ~= nil and not straight[index]
      for _, key in ipairs(ports[index]) do
        local of_port = by_port[key] or {}
        fits = fits and not used[key] and (not middle_only or of_port[math.ceil(#of_port / 2)] == index)
      end
      if fits then
        straight[index] = true
        used[ports[index][1]], used[ports[index][2]] = true, true
      end
    end
  end
  for index, hint in ipairs(hints) do
    hint.line = straight[index] and hint.line or nil
  end
end

---The items of a model with their links and hints, not placed yet.
---@param model mermaid_text.architecture.Model
---@return mermaid_text.architecture_grid.Grid
local function make_items(model)
  local root = new_item(nil, 0)
  root.members = {}
  ---@type mermaid_text.architecture_grid.Grid
  local grid = { columns = 0, rows = 0, root = root, cells = {}, groups = {}, links = {}, hints = {} }
  ---@type table<string, mermaid_text.architecture_grid.Item>
  local by_id = {}
  for _, group in ipairs(model.groups) do
    local item = new_item(group.parent and by_id[group.parent] or root, group.lnum)
    item.group, item.members = group, {}
    by_id[group.id] = item
    grid.groups[#grid.groups + 1] = item
  end
  for _, node in ipairs(model.nodes) do
    local item = new_item(node.group and by_id[node.group] or root, node.lnum)
    item.node = node
    by_id[node.id] = item
    grid.cells[#grid.cells + 1] = item
  end
  for _, align in ipairs(model.aligns) do
    for index = 2, #align.members do
      local from, to = by_id[align.members[index - 1]], by_id[align.members[index]]
      local on_row = align.axis == "row"
      ---@type mermaid_text.architecture_grid.Hint
      local hint =
        { from = from, to = to, x = on_row and -1 or 0, y = on_row and 0 or -1, line = on_row and "y" or "x" }
      grid.hints[#grid.hints + 1] = hint
    end
  end
  ---@type mermaid_text.architecture_grid.Hint[], string[][]
  local hints, ports = {}, {}
  ---@param from mermaid_text.architecture_grid.Item
  ---@param from_side mermaid_text.architecture.Side
  ---@param to mermaid_text.architecture_grid.Item
  ---@param to_side mermaid_text.architecture.Side
  ---@param keys string[]
  local function add_hint(from, from_side, to, to_side, keys)
    hints[#hints + 1] = hint_of(from, from_side, to, to_side)
    ports[#ports + 1] = keys
  end
  for index, edge in ipairs(model.edges) do
    local from, to = by_id[edge.from.node], by_id[edge.to.node]
    -- An edge from a node to itself stays in the node's group.
    local scope = from == to and from.parent or common(from, to) --[[@as mermaid_text.architecture_grid.Item]]
    count_end(from, edge.from.side, scope)
    count_end(to, edge.to.side, scope)
    ---@type mermaid_text.architecture_grid.End
    local first = { item = from, side = edge.from.side, group = edge.from.group, head = edge.from.head }
    ---@type mermaid_text.architecture_grid.End
    local last = { item = to, side = edge.to.side, group = edge.to.group, head = edge.to.head }
    local from_key, to_key = edge.from.side .. edge.from.node, edge.to.side .. edge.to.node
    if edge.label then
      local item = new_item(scope, edge.lnum)
      item.label = edge.label
      grid.cells[#grid.cells + 1] = item
      local entry, exit = M.OPPOSITE[edge.from.side], M.OPPOSITE[edge.to.side]
      count_end(item, entry, scope)
      count_end(item, exit, scope)
      table.insert(
        grid.links,
        { from = first, to = { item = item, side = entry, group = false, head = false }, scope = scope }
      )
      table.insert(grid.links, { from = { item = item, group = false, head = false }, to = last, scope = scope })
      add_hint(from, edge.from.side, item, entry, { from_key, "from " .. index })
      -- An edge that comes back to the side it left at has its label before the turn.
      add_hint(item, exit == entry and edge.to.side or exit, to, edge.to.side, { "to " .. index, to_key })
    else
      grid.links[#grid.links + 1] = { from = first, to = last, scope = scope }
      if from ~= to then
        add_hint(from, edge.from.side, to, edge.to.side, { from_key, to_key })
      end
    end
  end
  choose_straight(hints, ports)
  for _, hint in ipairs(hints) do
    grid.hints[#grid.hints + 1] = hint
  end
  for _, hint in ipairs(grid.hints) do
    table.insert(common(hint.from, hint.to).hints, hint)
  end
  for _, item in ipairs(grid.groups) do
    if #item.members == 0 then
      grid.cells[#grid.cells + 1] = new_item(item, item.lnum)
    end
  end
  return grid
end

---What Solver:keep() is called with.
---@alias mermaid_text.architecture_grid.Constraint { [1]: mermaid_text.architecture_grid.Axis, [2]: mermaid_text.architecture_grid.Item, [3]: mermaid_text.architecture_grid.Item, [4]: integer, [5]: mermaid_text.architecture_grid.Hint? }

---The least distances between items along one axis, and the first places that keep them.
---@class mermaid_text.architecture_grid.Line
---@field places table<mermaid_text.architecture_grid.Item, integer>
---@field after table<mermaid_text.architecture_grid.Item, { [1]: mermaid_text.architecture_grid.Item, [2]: integer, [3]: mermaid_text.architecture_grid.Hint? }[]> the items after an item, how far they are at least, and the hint that may be left out for it

---The constraints on the items of a group.
---@class mermaid_text.architecture_grid.Solver
---@field x mermaid_text.architecture_grid.Line
---@field y mermaid_text.architecture_grid.Line
---@field undo (fun())[] what takes back each step, for a constraint that does not fit in
local Solver = {}
Solver.__index = Solver

---@param items mermaid_text.architecture_grid.Item[]
---@return mermaid_text.architecture_grid.Solver
local function new_solver(items)
  local self = setmetatable({ x = { places = {}, after = {} }, y = { places = {}, after = {} }, undo = {} }, Solver)
  for _, item in ipairs(items) do
    self.x.places[item], self.y.places[item] = 0, 0
    self.x.after[item], self.y.after[item] = {}, {}
  end
  return self
end

---Keep `to` at least `distance` after `from`, and move what must move for it.
---@param axis mermaid_text.architecture_grid.Axis
---@param from mermaid_text.architecture_grid.Item
---@param to mermaid_text.architecture_grid.Item
---@param distance integer may be negative
---@param hint? mermaid_text.architecture_grid.Hint the one that says so, when it may be left out
---@return boolean ok false when the constraints before it do not allow it; some items are moved then
function Solver:keep(axis, from, to, distance, hint)
  local places, after, undo = self[axis].places, self[axis].after, self.undo
  table.insert(after[from], { to, distance, hint })
  undo[#undo + 1] = function()
    table.remove(after[from])
  end
  if places[to] >= places[from] + distance then
    return true
  end
  local function move(item, place)
    local before = places[item]
    places[item] = place
    undo[#undo + 1] = function()
      places[item] = before
    end
  end
  move(to, places[from] + distance)
  local queue, first = { to }, 1
  while queue[first] do
    local item = queue[first]
    first = first + 1
    for _, pair in ipairs(after[item]) do
      local place = places[item] + pair[2]
      if places[pair[1]] < place then
        if pair[1] == from then
          -- It would move the item it is counted from, and so on without end.
          return false
        end
        move(pair[1], place)
        queue[#queue + 1] = pair[1]
      end
    end
  end
  return true
end

---Take in all of `constraints`, or none of them.
---@param constraints mermaid_text.architecture_grid.Constraint[] the arguments of keep()
---@return boolean ok
function Solver:try(constraints)
  self.undo = {}
  for _, item in ipairs(constraints) do
    if not self:keep(item[1], item[2], item[3], item[4], item[5]) then
      for index = #self.undo, 1, -1 do
        self.undo[index]()
      end
      return false
    end
  end
  return true
end

---Put `a` before `b` along `axis`.
---@param axis mermaid_text.architecture_grid.Axis
---@param a mermaid_text.architecture_grid.Item
---@param b mermaid_text.architecture_grid.Item
---@return mermaid_text.architecture_grid.Constraint
local function in_order(axis, a, b)
  return { axis, a, b, axis == "x" and a.w or a.h }
end

---How far `cell` is from the start of `holder`, which is it or a group around it.
---@param cell mermaid_text.architecture_grid.Item
---@param holder mermaid_text.architecture_grid.Item
---@param axis mermaid_text.architecture_grid.Axis
---@return integer
local function offset_in(cell, holder, axis)
  local offset = 0
  while cell ~= holder do
    offset = offset + cell[axis]
    cell = cell.parent --[[@as mermaid_text.architecture_grid.Item]]
  end
  return offset
end

---Take in `hint`, or what the hints before it leave of it.
---@param solver mermaid_text.architecture_grid.Solver
---@param hint mermaid_text.architecture_grid.Hint
---@param in_line boolean whether it may put the two in line, and an implied one be taken in at all
---@param from mermaid_text.architecture_grid.Item the item of the solver that is or holds the first node of the hint
---@param to mermaid_text.architecture_grid.Item
local function take_hint(solver, hint, in_line, from, to)
  local implied = hint.implied
  if implied then
    local offset = offset_in(hint.from, from, implied.axis) - offset_in(hint.to, to, implied.axis)
    if in_line then
      solver:try({
        { implied.axis, from, to, implied.distance + offset, hint },
        implied.distance == 0 and { implied.axis, to, from, -offset, hint } or nil,
      })
    end
    return
  end
  local orders = {}
  for _, axis in ipairs({ "x", "y" }) do
    if hint[axis] ~= 0 then
      orders[#orders + 1] = hint[axis] < 0 and in_order(axis, from, to) or in_order(axis, to, from)
    end
  end
  if hint.line and in_line then
    local distance = offset_in(hint.from, from, hint.line) - offset_in(hint.to, to, hint.line)
    local both = { { hint.line, from, to, distance, hint }, { hint.line, to, from, -distance, hint } }
    -- Members of an alignment stay in line, in another order.
    if not solver:try({ orders[1], both[1], both[2] }) and not solver:try(orders) then
      solver:try(both)
    end
    return
  end
  if not solver:try(orders) then
    for _, order in ipairs(orders) do
      solver:try({ order })
    end
  end
end

---Whether two items take a cell both.
---@param solver mermaid_text.architecture_grid.Solver
---@param a mermaid_text.architecture_grid.Item
---@param b mermaid_text.architecture_grid.Item
---@return boolean
local function overlap(solver, a, b)
  local xs, ys = solver.x.places, solver.y.places
  return xs[a] < xs[b] + b.w and xs[b] < xs[a] + a.w and ys[a] < ys[b] + b.h and ys[b] < ys[a] + a.h
end

---Keep the items that take a cell both apart.
---@param solver mermaid_text.architecture_grid.Solver
---@param items mermaid_text.architecture_grid.Item[]
---@return mermaid_text.architecture_grid.Item[][] stuck the pairs that the hints put in one cell
local function separate(solver, items)
  ---@type table<mermaid_text.architecture_grid.Item, table<mermaid_text.architecture_grid.Item, boolean>>, mermaid_text.architecture_grid.Item[][]
  local known, stuck = {}, {}
  local moved = true
  while moved do
    moved = false
    for i, a in ipairs(items) do
      for j = i + 1, #items do
        local b = items[j]
        if overlap(solver, a, b) and not (known[a] and known[a][b]) then
          local stack = a.across + b.across > a.along + b.along
          local first, second = stack and "y" or "x", stack and "x" or "y"
          if
            not solver:try({ in_order(first, a, b) })
            and not solver:try({ in_order(first, b, a) })
            and not solver:try({ in_order(second, a, b) })
            and not solver:try({ in_order(second, b, a) })
          then
            known[a] = known[a] or {}
            known[a][b] = true
            stuck[#stuck + 1] = { a, b }
          else
            moved = true
          end
        end
      end
    end
  end
  return util.filter(stuck, function(pair)
    return overlap(solver, pair[1], pair[2])
  end)
end

---The hints that may be left out among those that keep `a` from being before `b` along an axis: those on the way that
---puts `b` the furthest before `a`.
---@param line mermaid_text.architecture_grid.Line
---@param a mermaid_text.architecture_grid.Item
---@param b mermaid_text.architecture_grid.Item
---@param found table<mermaid_text.architecture_grid.Hint, boolean> gets the hints
local function find_culprits(line, a, b, found)
  ---@type table<mermaid_text.architecture_grid.Item, integer>, table<mermaid_text.architecture_grid.Item, { [1]: mermaid_text.architecture_grid.Item, [2]: mermaid_text.architecture_grid.Hint? }>
  local furthest, before = { [b] = 0 }, {}
  local queue, first = { b }, 1
  while queue[first] do
    local item = queue[first]
    first = first + 1
    for _, pair in ipairs(line.after[item]) do
      local distance = furthest[item] + pair[2]
      if distance > (furthest[pair[1]] or -math.huge) then
        furthest[pair[1]], before[pair[1]] = distance, { item, pair[3] }
        queue[#queue + 1] = pair[1]
      end
    end
  end
  local step = before[a]
  while step do
    if step[2] then
      found[step[2]] = true
    end
    step = before[step[1]]
  end
end

---Leave out a hint for each pair of `stuck`: the last one of those that put the two in one cell.
---@param solver mermaid_text.architecture_grid.Solver
---@param stuck mermaid_text.architecture_grid.Item[][]
---@param hints mermaid_text.architecture_grid.Hint[]
---@param dropped table<mermaid_text.architecture_grid.Hint, boolean> gets the hints
local function drop_culprits(solver, stuck, hints, dropped)
  for _, pair in ipairs(stuck) do
    ---@type table<mermaid_text.architecture_grid.Hint, boolean>
    local found = {}
    for _, line in ipairs({ solver.x, solver.y }) do
      find_culprits(line, pair[1], pair[2], found)
      find_culprits(line, pair[2], pair[1], found)
    end
    ---@type mermaid_text.architecture_grid.Hint|nil
    local last
    local done = false
    for _, hint in ipairs(hints) do
      if found[hint] then
        -- What is left out for another pair may do for this one.
        done, last = done or dropped[hint], hint
      end
    end
    if last and not done then
      dropped[last] = true
    end
  end
end

---Move the items that have more edges to what is after them than to what is before them as far as they can go: the
---first places that keep the constraints are far from an item that comes late.
---@param solver mermaid_text.architecture_grid.Solver
---@param items mermaid_text.architecture_grid.Item[]
---@param hints mermaid_text.architecture_grid.Hint[]
---@param axis mermaid_text.architecture_grid.Axis
local function tighten(solver, items, hints, axis)
  local places = solver[axis].places
  ---@type table<mermaid_text.architecture_grid.Item, integer>
  local pull = {}
  for _, hint in ipairs(hints) do
    local _, from, to = common(hint.from, hint.to)
    if hint[axis] ~= 0 then
      local way = places[from] < places[to] and 1 or -1
      pull[from], pull[to] = (pull[from] or 0) + way, (pull[to] or 0) - way
    end
  end
  ---@type mermaid_text.architecture_grid.Item[]
  local order = {}
  for index, item in ipairs(items) do
    order[index] = item
  end
  local start = {}
  for index, item in ipairs(items) do
    start[item] = places[item] * (#items + 1) + index
  end
  table.sort(order, function(a, b)
    return start[a] > start[b]
  end)
  for _, item in ipairs(order) do
    local before = places[item]
    local last = math.huge
    for _, pair in ipairs(solver[axis].after[item]) do
      last = math.min(last, places[pair[1]] - pair[2])
    end
    if (pull[item] or 0) > 0 and last < math.huge then
      for place = last, before + 1, -1 do
        places[item] = place
        local free = true
        for _, other in ipairs(items) do
          free = free and (other == item or not overlap(solver, item, other))
        end
        if free then
          break
        end
        places[item] = before
      end
    end
  end
end

---The items that hints connect, as lists, each in the order of `items`.
---@param items mermaid_text.architecture_grid.Item[]
---@param hints mermaid_text.architecture_grid.Hint[]
---@return { items: mermaid_text.architecture_grid.Item[], hints: mermaid_text.architecture_grid.Hint[] }[]
local function components(items, hints)
  ---@type table<mermaid_text.architecture_grid.Item, mermaid_text.architecture_grid.Item>
  local leaders = {}
  local function leader(item)
    while leaders[item] do
      item = leaders[item]
    end
    return item
  end
  for _, hint in ipairs(hints) do
    local _, from, to = common(hint.from, hint.to)
    from, to = leader(from), leader(to)
    if from ~= to then
      leaders[to] = from
    end
  end
  local parts, by_leader = {}, {}
  for _, item in ipairs(items) do
    local first = leader(item)
    if not by_leader[first] then
      by_leader[first] = { items = {}, hints = {} }
      parts[#parts + 1] = by_leader[first]
    end
    table.insert(by_leader[first].items, item)
  end
  for _, hint in ipairs(hints) do
    local _, from = common(hint.from, hint.to)
    table.insert(by_leader[leader(from)].hints, hint)
  end
  return parts
end

---Place the items of a component, from 0.
---@param items mermaid_text.architecture_grid.Item[]
---@param hints mermaid_text.architecture_grid.Hint[]
---@return integer w the columns it takes
---@return integer h the rows it takes
local function place_component(items, hints)
  ---@type table<mermaid_text.architecture_grid.Hint, boolean>
  local dropped = {}
  local solver
  local round = 0
  while true do
    round = round + 1
    solver = new_solver(items)
    for _, hint in ipairs(hints) do
      local _, from, to = common(hint.from, hint.to)
      take_hint(solver, hint, not dropped[hint], from, to)
    end
    -- Only items in line cannot be kept apart: this ends when no two of them are, at the latest.
    local stuck = separate(solver, items)
    if #stuck == 0 then
      break
    elseif round <= CAREFUL_ROUNDS then
      drop_culprits(solver, stuck, hints, dropped)
    else
      local rest = util.filter(hints, function(hint)
        return (hint.line or hint.implied) and not dropped[hint] or false
      end)
      for index = math.floor(#rest / 2) + 1, #rest do
        dropped[rest[index]] = true
      end
    end
  end
  tighten(solver, items, hints, "x")
  tighten(solver, items, hints, "y")
  local w, h = 0, 0
  local left, top = math.huge, math.huge
  for _, item in ipairs(items) do
    left, top = math.min(left, solver.x.places[item]), math.min(top, solver.y.places[item])
  end
  for _, item in ipairs(items) do
    item.x, item.y = solver.x.places[item] - left, solver.y.places[item] - top
    w, h = math.max(w, item.x + item.w), math.max(h, item.y + item.h)
  end
  return w, h
end

---Place the members of `holder` and the groups in it, and size it.
---@param holder mermaid_text.architecture_grid.Item
local function place(holder)
  for _, item in ipairs(holder.members) do
    if item.members then
      place(item)
    end
  end
  local order = {}
  for index, item in ipairs(holder.members) do
    order[item] = index
  end
  table.sort(holder.members, function(a, b)
    if a.lnum ~= b.lnum then
      return a.lnum < b.lnum
    end
    return order[a] < order[b]
  end)
  local parts = components(holder.members, holder.hints)
  local sizes, area, widest = {}, 0, SHELF
  for index, part in ipairs(parts) do
    local w, h = place_component(part.items, part.hints)
    sizes[index] = { w, h }
    area, widest = area + w * h, math.max(widest, w)
  end
  -- Side by side, on as many rows as make about a square of a lot of them.
  widest = holder.across > holder.along and 1 or math.max(widest, math.ceil(math.sqrt(area)))
  local x, y, shelf = 0, 0, 0
  holder.w, holder.h = 0, 0
  for index, part in ipairs(parts) do
    local w, h = sizes[index][1], sizes[index][2]
    if x > 0 and x + w > widest then
      x, y, shelf = 0, y + shelf, 0
    end
    for _, item in ipairs(part.items) do
      item.x, item.y = item.x + x, item.y + y
    end
    x, shelf = x + w, math.max(shelf, h)
    holder.w, holder.h = math.max(holder.w, x), math.max(holder.h, y + shelf)
  end
end

---How far items are after each other at least, for those that the constraints of `line` connect.
---@param line mermaid_text.architecture_grid.Line
---@param items mermaid_text.architecture_grid.Item[] all of them take one cell
---@return table<mermaid_text.architecture_grid.Item, table<mermaid_text.architecture_grid.Item, integer>> distances 0 for items in line
local function distances_of(line, items)
  -- Items in line are one: the constraints between the others all lead to a later place.
  ---@type table<mermaid_text.architecture_grid.Item, mermaid_text.architecture_grid.Item[]>
  local in_line = {}
  for _, item in ipairs(items) do
    in_line[item] = { item }
  end
  for _, item in ipairs(items) do
    for _, pair in ipairs(line.after[item]) do
      local a, b = in_line[item], in_line[pair[1]]
      if pair[2] == 0 and a ~= b then
        for _, other in ipairs(b) do
          a[#a + 1] = other
          in_line[other] = a
        end
      end
    end
  end
  ---@type mermaid_text.architecture_grid.Item[]
  local order, numbers = {}, {}
  for index, item in ipairs(items) do
    order[index], numbers[item] = item, index
  end
  table.sort(order, function(a, b)
    if line.places[a] ~= line.places[b] then
      return line.places[a] < line.places[b]
    end
    return numbers[a] < numbers[b]
  end)
  ---@type table<mermaid_text.architecture_grid.Item, table<mermaid_text.architecture_grid.Item, integer>>
  local distances = {}
  for _, start in ipairs(items) do
    ---@type table<mermaid_text.architecture_grid.Item, integer>
    local from_start = {}
    for _, item in ipairs(in_line[start]) do
      from_start[item] = 0
    end
    for _, item in ipairs(order) do
      local distance = from_start[item]
      for _, pair in ipairs(distance and line.after[item] or {}) do
        if pair[2] > 0 and distance + pair[2] > (from_start[pair[1]] or 0) then
          for _, other in ipairs(in_line[pair[1]]) do
            from_start[other] = distance + pair[2]
          end
        end
      end
    end
    distances[start] = from_start
  end
  return distances
end

---Add to each group what the hints across frames say of the nodes in it: where they are to each other when all hints
---are taken in on a grid without groups.
---@param grid mermaid_text.architecture_grid.Grid
local function add_implied(grid)
  local across = false
  for _, hint in ipairs(grid.hints) do
    across = across or hint.from.parent ~= hint.to.parent
  end
  if not across then
    return
  end
  local solver = new_solver(grid.cells)
  for _, hint in ipairs(grid.hints) do
    take_hint(solver, hint, true, hint.from, hint.to)
  end
  for _, exact in ipairs({ true, false }) do
    for _, axis in ipairs({ "x", "y" }) do
      local distances = distances_of(solver[axis], grid.cells)
      for _, from in ipairs(grid.cells) do
        for _, to in ipairs(grid.cells) do
          local distance = distances[from][to]
          if from ~= to and distance and (distance == 0) == exact and from.parent ~= grid.root then
            local scope = common(from, to)
            if scope ~= grid.root then
              table.insert(
                scope.hints,
                { from = from, to = to, x = 0, y = 0, implied = { axis = axis, distance = distance } }
              )
            end
          end
        end
      end
    end
  end
end

---Take the columns, or the rows, without a cell out of `grid`.
---@param grid mermaid_text.architecture_grid.Grid
---@param axis mermaid_text.architecture_grid.Axis
---@return integer count those that are left
local function close_up(grid, axis)
  local size = axis == "x" and "w" or "h"
  ---@type table<integer, boolean>
  local used = {}
  for _, cell in ipairs(grid.cells) do
    used[cell[axis]] = true
  end
  ---@type table<integer, integer>
  local places = {}
  local count = 0
  for index = 0, grid.root[size] do
    places[index] = count
    count = count + (used[index] and 1 or 0)
  end
  for _, cell in ipairs(grid.cells) do
    cell[axis] = places[cell[axis]]
  end
  for _, group in ipairs(grid.groups) do
    local first, last = math.huge, 0
    for _, cell in ipairs(grid.cells) do
      local holder = cell.parent
      while holder and holder ~= group do
        holder = holder.parent
      end
      if holder then
        first, last = math.min(first, cell[axis]), math.max(last, cell[axis])
      end
    end
    group[axis], group[size] = first, last - first + 1
  end
  return count
end

---Place the nodes and the labels of `model` on a grid.
---@param model mermaid_text.architecture.Model
---@return mermaid_text.architecture_grid.Grid
function M.place(model)
  local grid = make_items(model)
  add_implied(grid)
  place(grid.root)
  -- Places in the whole diagram. A parent comes before the groups in it.
  for _, items in ipairs({ grid.groups, grid.cells }) do
    for _, item in ipairs(items) do
      item.x, item.y = item.x + item.parent.x, item.y + item.parent.y
    end
  end
  grid.columns, grid.rows = close_up(grid, "x"), close_up(grid, "y")
  grid.root.w, grid.root.h = grid.columns, grid.rows
  return grid
end

return M
