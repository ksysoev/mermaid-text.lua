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
--- two items in one cell, the last one of those that do is left out too, an alignment after all others. As a group is
--- placed without the ones around it, what the hints across its frame say of its members, by way of nodes outside, is
--- found first, on a grid without groups, and taken in after its own hints. Such a hint orders the nodes, and only
--- then, if that fits in, the blocks they are in. When the hints all fit together on the grid without groups, but not
--- with groups placed so, the nodes are placed there instead, and groups are only kept apart from each other and from
--- the nodes that are not in them. Items that no hint keeps apart are put one below the other when their edges leave
--- them left and right, else side by side. Items that no edge connects are placed on their own, and then packed.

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
---@field align? boolean it is of an alignment, not of an edge
---@field beside? boolean what they are in is to be in that order too, one block of cells after the other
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

-- The steps of the work on a diagram, constraints and pairs of items looked at, up to which a group is placed again
-- without only the hints that put two items in one cell. After that, half of them are left out each time. An editor waits
-- for the drawing, and only a large diagram full of contradictions comes this far.
local MOST_STEPS = 1000000

-- For how many pairs of items in one cell a hint is looked for each time. The others often are apart after it.
local CAREFUL_PAIRS = 20

-- How often places that keep all hints are looked for, when there are any without the groups.
local MOST_TRIES = 20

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
      local hint = {
        from = from,
        to = to,
        x = on_row and -1 or 0,
        y = on_row and 0 or -1,
        line = on_row and "y" or "x",
        align = true,
      }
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

---The work on a diagram so far, in all its groups.
---@class mermaid_text.architecture_grid.Work
---@field steps integer

---The constraints on the items of a group.
---@class mermaid_text.architecture_grid.Solver
---@field x mermaid_text.architecture_grid.Line
---@field y mermaid_text.architecture_grid.Line
---@field work mermaid_text.architecture_grid.Work
---@field undo (fun())[] what takes back each step, for a constraint that does not fit in
local Solver = {}
Solver.__index = Solver

---@param items mermaid_text.architecture_grid.Item[]
---@param work mermaid_text.architecture_grid.Work
---@return mermaid_text.architecture_grid.Solver
local function new_solver(items, work)
  local self =
    setmetatable({ x = { places = {}, after = {} }, y = { places = {}, after = {} }, work = work, undo = {} }, Solver)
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
    self.work.steps = self.work.steps + 1 + #after[item]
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
---@param hint? mermaid_text.architecture_grid.Hint the one that says so, when it may be left out
---@return mermaid_text.architecture_grid.Constraint
local function in_order(axis, a, b, hint)
  return { axis, a, b, axis == "x" and a.w or a.h, hint }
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

---Take in `hint`, or what the hints before it leave of it. The nodes are put in order, and not the groups they are in:
---a node may be beside a group, between two of its rows. separate() keeps the two apart.
---@param solver mermaid_text.architecture_grid.Solver
---@param hint mermaid_text.architecture_grid.Hint
---@param in_line boolean whether it may put the two in line
---@param from mermaid_text.architecture_grid.Item the item of the solver that is or holds the first node of the hint
---@param to mermaid_text.architecture_grid.Item
local function take_hint(solver, hint, in_line, from, to)
  local implied = hint.implied
  if implied then
    local offset = offset_in(hint.from, from, implied.axis) - offset_in(hint.to, to, implied.axis)
    solver:try({
      { implied.axis, from, to, implied.distance + offset, hint },
      implied.distance == 0 and { implied.axis, to, from, -offset, hint } or nil,
    })
    return
  end
  local orders = {}
  for _, axis in ipairs({ "x", "y" }) do
    if hint[axis] ~= 0 then
      if hint.beside then
        orders[#orders + 1] = hint[axis] < 0 and in_order(axis, from, to, hint) or in_order(axis, to, from, hint)
      else
        local distance = offset_in(hint.from, from, axis) - offset_in(hint.to, to, axis)
        orders[#orders + 1] = hint[axis] < 0 and { axis, from, to, distance + 1, hint }
          or { axis, to, from, 1 - distance, hint }
      end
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
---@param most integer the number of pairs that cannot be kept apart after which it gives up
---@return mermaid_text.architecture_grid.Item[][] stuck the pairs that the hints put in one cell
local function separate(solver, items, most)
  ---@type table<mermaid_text.architecture_grid.Item, table<mermaid_text.architecture_grid.Item, boolean>>, mermaid_text.architecture_grid.Item[][]
  local known, stuck = {}, {}
  local xs, ys = solver.x.places, solver.y.places
  local moved = true
  while moved do
    moved = false
    for i, a in ipairs(items) do
      solver.work.steps = solver.work.steps + #items - i
      for j = i + 1, #items do
        local b = items[j]
        -- Most pairs are apart, and there are a lot of them: seen here first, without a call.
        local x, y = xs[b] - xs[a], ys[b] - ys[a]
        if x < a.w and -x < b.w and y < a.h and -y < b.h and not (known[a] and known[a][b]) then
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
            if #stuck == most then
              return stuck
            end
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
---@param work mermaid_text.architecture_grid.Work
---@param a mermaid_text.architecture_grid.Item
---@param b mermaid_text.architecture_grid.Item
---@param found table<mermaid_text.architecture_grid.Hint, boolean> gets the hints
local function find_culprits(line, work, a, b, found)
  ---@type table<mermaid_text.architecture_grid.Item, integer>, table<mermaid_text.architecture_grid.Item, { [1]: mermaid_text.architecture_grid.Item, [2]: mermaid_text.architecture_grid.Hint? }>
  local furthest, before = { [b] = 0 }, {}
  local queue, first = { b }, 1
  while queue[first] do
    local item = queue[first]
    first = first + 1
    work.steps = work.steps + 1 + #line.after[item]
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

---What is left out of a hint: "line" when its nodes are kept in order but not in line, "all" when they are not either.
---@alias mermaid_text.architecture_grid.Dropped "line"|"all"

---Leave out a part of a hint: that its nodes are in line first, then all of it.
---@param hint mermaid_text.architecture_grid.Hint
---@param dropped table<mermaid_text.architecture_grid.Hint, mermaid_text.architecture_grid.Dropped>
local function drop(hint, dropped)
  dropped[hint] = hint.line and not dropped[hint] and "line" or "all"
end

---Whether a part of a hint can be left out that no one asked for: that the ends of an edge are in line, when they still
---are in order, or what is only derived from other hints. An alignment is asked for.
---@param hint mermaid_text.architecture_grid.Hint
---@param dropped table<mermaid_text.architecture_grid.Hint, mermaid_text.architecture_grid.Dropped>
---@return boolean
local function is_loose(hint, dropped)
  local derived = hint.implied ~= nil or hint.beside == true
  return not dropped[hint] and (derived or (hint.line ~= nil and not hint.align))
end

---Leave out a hint for each pair of `stuck`: the last one of those that put the two in one cell, a
---loose one if there is one.
---@param solver mermaid_text.architecture_grid.Solver
---@param stuck mermaid_text.architecture_grid.Item[][]
---@param hints mermaid_text.architecture_grid.Hint[]
---@param dropped table<mermaid_text.architecture_grid.Hint, mermaid_text.architecture_grid.Dropped> gets the hints
local function drop_culprits(solver, stuck, hints, dropped)
  ---@type table<mermaid_text.architecture_grid.Hint, boolean>
  local now = {}
  for _, pair in ipairs(stuck) do
    ---@type table<mermaid_text.architecture_grid.Hint, boolean>
    local found = {}
    for _, line in ipairs({ solver.x, solver.y }) do
      find_culprits(line, solver.work, pair[1], pair[2], found)
      find_culprits(line, solver.work, pair[2], pair[1], found)
    end
    ---@type mermaid_text.architecture_grid.Hint|nil, mermaid_text.architecture_grid.Hint|nil
    local last, last_loose
    local done = false
    for _, hint in ipairs(hints) do
      if found[hint] then
        -- What is left out for another pair may do for this one.
        done, last = done or now[hint], hint
        last_loose = is_loose(hint, dropped) and hint or last_loose
      end
    end
    last = last_loose or last
    if last and not done then
      now[last] = true
      drop(last, dropped)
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
---@param work mermaid_text.architecture_grid.Work
---@return integer w the columns it takes
---@return integer h the rows it takes
local function place_component(items, hints, work)
  ---@type mermaid_text.architecture_grid.Hint[]
  local all = util.extend({}, hints)
  for _, hint in ipairs(hints) do
    local _, from, to = common(hint.from, hint.to)
    if not hint.implied and (from.members or to.members) then
      all[#all + 1] = { from = hint.from, to = hint.to, x = hint.x, y = hint.y, beside = true }
    end
  end
  ---@type table<mermaid_text.architecture_grid.Hint, mermaid_text.architecture_grid.Dropped>
  local dropped = {}
  local solver
  while true do
    local careful = work.steps < MOST_STEPS
    solver = new_solver(items, work)
    for _, hint in ipairs(all) do
      if dropped[hint] ~= "all" then
        local _, from, to = common(hint.from, hint.to)
        take_hint(solver, hint, not dropped[hint], from, to)
      end
    end
    -- Without any hint all can be kept apart: this ends then, at the latest.
    local stuck = separate(solver, items, careful and CAREFUL_PAIRS or 1)
    if #stuck == 0 then
      break
    elseif careful then
      drop_culprits(solver, stuck, all, dropped)
    else
      local rest = util.filter(all, function(hint)
        return is_loose(hint, dropped)
      end)
      if #rest == 0 then
        rest = util.filter(all, function(hint)
          return dropped[hint] ~= "all"
        end)
      end
      for index = math.floor(#rest / 2) + 1, #rest do
        drop(rest[index], dropped)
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
---@param work mermaid_text.architecture_grid.Work
local function place(holder, work)
  for _, item in ipairs(holder.members) do
    if item.members then
      place(item, work)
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
    local w, h = place_component(part.items, part.hints, work)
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

---Whether how far `to` is after `from` follows from how far they are from another node of the same group: for a hundred
---nodes there would be thousands of such hints.
---@param cells mermaid_text.architecture_grid.Item[] those in the group, at any depth
---@param from mermaid_text.architecture_grid.Item
---@param to mermaid_text.architecture_grid.Item
---@param distances table<mermaid_text.architecture_grid.Item, table<mermaid_text.architecture_grid.Item, integer>>
---@return boolean
local function follows(cells, from, to, distances)
  local after = distances[from]
  local distance = after[to]
  -- Of nodes in line, the first one stands for the others: `from` and `to` are the first ones so far.
  local past_from, past_to = false, false
  for _, by in ipairs(cells) do
    if by == from then
      past_from = true
    elseif by == to then
      past_to = true
    else
      local first = after[by]
      local second = first and distances[by][to]
      if second and first + second >= distance then
        local between = distance == 0 and not past_to
        if (first > 0 or not past_from or between) and (second > 0 or not past_to) then
          return true
        end
      end
    end
  end
  return false
end

---The hints that the places of the nodes do not keep.
---@param hints mermaid_text.architecture_grid.Hint[]
---@param xs table<mermaid_text.architecture_grid.Item, integer>
---@param ys table<mermaid_text.architecture_grid.Item, integer>
---@return integer
local function count_broken(hints, xs, ys)
  local count = 0
  for _, hint in ipairs(hints) do
    local kept = true
    for axis, places in pairs({ x = xs, y = ys }) do
      local distance = places[hint.to] - places[hint.from]
      kept = kept and (hint.line ~= axis or distance == 0) and (hint[axis] == 0 or distance * hint[axis] < 0)
    end
    count = count + (kept and 0 or 1)
  end
  return count
end

---Add to each group what the hints across frames say of the nodes in it: where they are to each other when all hints
---are taken in on a grid without groups.
---@param grid mermaid_text.architecture_grid.Grid
---@param work mermaid_text.architecture_grid.Work
---@return boolean fit whether that grid keeps all hints
local function add_implied(grid, work)
  local solver = new_solver(grid.cells, work)
  for _, hint in ipairs(grid.hints) do
    take_hint(solver, hint, true, hint.from, hint.to)
  end
  local known = { x = distances_of(solver.x, grid.cells), y = distances_of(solver.y, grid.cells) }
  ---@type table<mermaid_text.architecture_grid.Item, mermaid_text.architecture_grid.Item[]>
  local cells = {}
  for _, cell in ipairs(grid.cells) do
    local holder = cell.parent
    while holder and holder ~= grid.root do
      cells[holder] = cells[holder] or {}
      table.insert(cells[holder], cell)
      holder = holder.parent
    end
  end
  ---@param exact boolean whether to add the nodes in line, or those that are not
  local function add(exact)
    for _, axis in ipairs({ "x", "y" }) do
      local distances = known[axis]
      for a, from in ipairs(grid.cells) do
        for b, to in ipairs(grid.cells) do
          local distance = distances[from][to]
          if a ~= b and distance and (distance == 0) == exact and (a < b or not exact) then
            local scope = common(from, to)
            if scope ~= grid.root and not follows(cells[scope], from, to, distances) then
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
  add(true)
  add(false)
  return count_broken(grid.hints, solver.x.places, solver.y.places) == 0
end

---A node, a label or a group on the grid without groups, and what stands for its two ends there: itself, or for a group
---an item before all in it and one after them.
---@class mermaid_text.architecture_grid.Block
---@field item mermaid_text.architecture_grid.Item
---@field holder? mermaid_text.architecture_grid.Block the group it is in
---@field first mermaid_text.architecture_grid.Item
---@field last mermaid_text.architecture_grid.Item
---@field left integer
---@field right integer
---@field top integer
---@field bottom integer

---Whether `item` is `holder` or in it.
---@param item mermaid_text.architecture_grid.Item|nil
---@param holder mermaid_text.architecture_grid.Item
---@return boolean
local function is_in(item, holder)
  while item and item ~= holder do
    item = item.parent
  end
  return item == holder
end

---How far what is after `block` is from its last item: that of a group is after all in it already.
---@param block mermaid_text.architecture_grid.Block
---@return integer
local function length_of(block)
  return block.item.members and 0 or 1
end

---Set the cells that `blocks` cover.
---@param solver mermaid_text.architecture_grid.Solver
---@param blocks mermaid_text.architecture_grid.Block[] a group before what is in it
local function cover(solver, blocks)
  local xs, ys = solver.x.places, solver.y.places
  for _, block in ipairs(blocks) do
    if block.item.members then
      block.left, block.right, block.top, block.bottom = math.huge, 0, math.huge, 0
    else
      local x, y = xs[block.item], ys[block.item]
      block.left, block.right, block.top, block.bottom = x, x, y, y
    end
  end
  for index = #blocks, 1, -1 do
    local block = blocks[index]
    local holder = block.holder
    if holder then
      holder.left, holder.right = math.min(holder.left, block.left), math.max(holder.right, block.right)
      holder.top, holder.bottom = math.min(holder.top, block.top), math.max(holder.bottom, block.bottom)
    end
  end
  solver.work.steps = solver.work.steps + #blocks
end

---Keep two blocks apart that cover a cell both, by the way that moves them the least.
---@param solver mermaid_text.architecture_grid.Solver
---@param a mermaid_text.architecture_grid.Block
---@param b mermaid_text.architecture_grid.Block
---@return boolean ok false when the hints do not allow it
local function part(solver, a, b)
  local stack = a.item.across + b.item.across > a.item.along + b.item.along
  local x, y = stack and 0.5 or 0, stack and 0 or 0.5
  local ways = {
    { "x", a, b, a.right - b.left + x },
    { "x", b, a, b.right - a.left + x + 0.1 },
    { "y", a, b, a.bottom - b.top + y },
    { "y", b, a, b.bottom - a.top + y + 0.1 },
  }
  table.sort(ways, function(one, other)
    return one[4] < other[4]
  end)
  for _, way in ipairs(ways) do
    if solver:try({ { way[1], way[2].last, way[3].first, length_of(way[2]) } }) then
      return true
    end
  end
  return false
end

---Place the nodes and labels as all hints say, on a grid where the groups are only what holds their members, and as large
---as it takes. place() makes compact groups, but each on its own, so hints across several frames may not fit together.
---@param grid mermaid_text.architecture_grid.Grid not placed yet
---@param work mermaid_text.architecture_grid.Work
---@param early integer[][] the pairs of blocks to keep apart first, by their numbers
---@return integer[]|nil stuck two blocks that the hints and the pairs before them leave no way to keep apart
local function stretch(grid, work, early)
  local items = util.extend({}, grid.cells)
  ---@type mermaid_text.architecture_grid.Block[], table<mermaid_text.architecture_grid.Item, mermaid_text.architecture_grid.Block>
  local blocks, by_item = {}, {}
  -- The groups first: a node finds a place between them more easily than they do around it.
  for _, list in ipairs({ grid.groups, grid.cells }) do
    for _, item in ipairs(list) do
      local first, last = item, item
      if item.members then
        first, last = new_item(nil, 0), new_item(nil, 0)
        util.extend(items, { first, last })
      end
      local holder = item.parent and by_item[item.parent]
      local block =
        { item = item, holder = holder, first = first, last = last, left = 0, right = 0, top = 0, bottom = 0 }
      blocks[#blocks + 1], by_item[item] = block, block
    end
  end
  local solver = new_solver(items, work)
  for _, hint in ipairs(grid.hints) do
    take_hint(solver, hint, true, hint.from, hint.to)
  end
  for _, block in ipairs(blocks) do
    if block.holder then
      for _, axis in ipairs({ "x", "y" }) do
        solver:keep(axis, block.holder.first, block.first, 0)
        solver:keep(axis, block.last, block.holder.last, length_of(block))
      end
    end
  end
  cover(solver, blocks)
  for _, pair in ipairs(early) do
    if not part(solver, blocks[pair[1]], blocks[pair[2]]) then
      return pair
    end
    cover(solver, blocks)
  end
  local moved = true
  while moved do
    moved = false
    for i, a in ipairs(blocks) do
      work.steps = work.steps + #blocks - i
      for j = i + 1, #blocks do
        local b = blocks[j]
        if
          a.left <= b.right
          and b.left <= a.right
          and a.top <= b.bottom
          and b.top <= a.bottom
          and not is_in(a.item, b.item)
          and not is_in(b.item, a.item)
        then
          if not part(solver, a, b) then
            return { i, j }
          end
          cover(solver, blocks)
          moved = true
        end
      end
    end
  end
  for _, cell in ipairs(grid.cells) do
    cell.x, cell.y = solver.x.places[cell], solver.y.places[cell]
    grid.root.w, grid.root.h = math.max(grid.root.w, cell.x + 1), math.max(grid.root.h, cell.y + 1)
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

---Whether a hint across frames is there, as only then the nodes of a group depend on those outside.
---@param grid mermaid_text.architecture_grid.Grid
---@return boolean
local function has_hints_across(grid)
  for _, hint in ipairs(grid.hints) do
    if hint.from.parent ~= hint.to.parent then
      return true
    end
  end
  return false
end

---The grid of `model` with all hints kept, or nil when none is found.
---@param model mermaid_text.architecture.Model
---@param work mermaid_text.architecture_grid.Work
---@return mermaid_text.architecture_grid.Grid|nil
local function stretched(model, work)
  ---@type integer[][]
  local early = {}
  for _ = 1, MOST_TRIES do
    local grid = make_items(model)
    local stuck = stretch(grid, work, early)
    if not stuck then
      return grid
    elseif work.steps > MOST_STEPS then
      return nil
    end
    -- What was left to the end had no way any more: it goes first the next time.
    early = util.filter(early, function(pair)
      return pair[1] ~= stuck[1] or pair[2] ~= stuck[2]
    end)
    table.insert(early, 1, stuck)
  end
end

---Place the nodes and the labels of `model` on a grid.
---@param model mermaid_text.architecture.Model
---@return mermaid_text.architecture_grid.Grid
function M.place(model)
  ---@type mermaid_text.architecture_grid.Work
  local work = { steps = 0 }
  local grid = make_items(model)
  local fit = has_hints_across(grid) and add_implied(grid, work)
  place(grid.root, work)
  -- Places in the whole diagram. A parent comes before the groups in it.
  for _, items in ipairs({ grid.groups, grid.cells }) do
    for _, item in ipairs(items) do
      item.x, item.y = item.x + item.parent.x, item.y + item.parent.y
    end
  end
  ---@type table<mermaid_text.architecture_grid.Item, integer>, table<mermaid_text.architecture_grid.Item, integer>
  local xs, ys = {}, {}
  for _, cell in ipairs(grid.cells) do
    xs[cell], ys[cell] = cell.x, cell.y
  end
  if fit and count_broken(grid.hints, xs, ys) > 0 then
    grid = stretched(model, work) or grid
  end
  grid.columns, grid.rows = close_up(grid, "x"), close_up(grid, "y")
  grid.root.w, grid.root.h = grid.columns, grid.rows
  return grid
end

return M
