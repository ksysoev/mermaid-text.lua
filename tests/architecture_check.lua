-- A reader of drawn architecture diagrams for the specs (tests/test_architecture.lua, tests/test_docs.lua): it finds
-- the boxes, the frames and the labels in a drawing, follows the lines from each side of each of them, and compares
-- what they join with the edges of the model. It knows nothing of the layout but the drawing. Not a spec itself.
-- Plain Lua, so that it runs without Neovim too.

-- Interpreted like the modules that draw (see lua/mermaid_text/layout.lua).
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local architecture = require("mermaid_text.architecture")
local layout = require("mermaid_text.architecture_layout")
local measure = require("mermaid_text.measure")
local read = require("mermaid_text.source").read

local M = {}

-- What a line glyph connects to.
local SIDES = {
  ["│"] = { T = true, B = true },
  ["─"] = { L = true, R = true },
  ["┌"] = { B = true, R = true },
  ["┐"] = { B = true, L = true },
  ["└"] = { T = true, R = true },
  ["┘"] = { T = true, L = true },
  ["├"] = { T = true, B = true, R = true },
  ["┤"] = { T = true, B = true, L = true },
  ["┬"] = { B = true, L = true, R = true },
  ["┴"] = { T = true, L = true, R = true },
  ["┼"] = { T = true, B = true, L = true, R = true },
}
-- Where a head points.
local HEADS = { ["▲"] = "T", ["▼"] = "B", ["◄"] = "L", ["►"] = "R" }
local BACK = { L = "R", R = "L", T = "B", B = "T" }
local STEP = { L = { -1, 0 }, R = { 1, 0 }, T = { 0, -1 }, B = { 0, 1 } }

-- The drawing as a grid of characters, all one cell wide, and its rows with a "\1" for each character that is not
-- ASCII, to look for texts in.
local function read_cells(lines)
  local cells, rows = {}, {}
  for y, line in ipairs(lines) do
    cells[y] = {}
    for char in line:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
      table.insert(cells[y], char)
    end
    local ascii = {}
    for x, char in ipairs(cells[y]) do
      ascii[x] = #char == 1 and char or "\1"
    end
    rows[y] = table.concat(ascii)
  end
  return cells, rows
end

local function cell_at(cells, x, y)
  return cells[y] and cells[y][x] or " "
end

-- Where `text` is; it must be there once.
local function find_text(rows, text)
  local found_x, found_y
  for y, row in ipairs(rows) do
    local x = row:find(text, 1, true)
    if x then
      if found_x or row:find(text, x + 1, true) then
        error(text .. " is drawn twice", 0)
      end
      found_x, found_y = x, y
    end
  end
  if not found_x then
    error(text .. " is not drawn", 0)
  end
  return found_x, found_y
end

-- The number of steps from x, y to one of `glyphs`.
local function walk(cells, x, y, side, glyphs)
  local step = STEP[side]
  for count = 1, 100000 do
    x, y = x + step[1], y + step[2]
    local char = cell_at(cells, x, y)
    if glyphs[char] then
      return count
    elseif not cells[y] or x < 1 or x > #cells[y] then
      break
    end
  end
  error("a border is not closed", 0)
end

local BORDERS = { ["│"] = true, ["├"] = true, ["┤"] = true }
local TOPS, BOTTOMS = { ["┌"] = true, ["╭"] = true }, { ["└"] = true, ["╰"] = true }

-- The rectangle of the box around the text at x, y.
local function find_box(cells, x, y)
  local left, right = x - walk(cells, x, y, "L", BORDERS), x + walk(cells, x, y, "R", BORDERS)
  local top, bottom = y - walk(cells, left, y, "T", TOPS), y + walk(cells, left, y, "B", BOTTOMS)
  return { left = left, right = right, top = top, bottom = bottom }
end

-- The rectangle of the frame with its title at x, y.
local function find_frame(cells, x, y)
  local left, right = x - walk(cells, x, y, "L", TOPS), x + walk(cells, x, y, "R", { ["┐"] = true })
  local bottom = y + walk(cells, left, y, "B", BOTTOMS)
  if cell_at(cells, right, bottom) ~= "┘" then
    error("a frame is no rectangle", 0)
  end
  return { left = left, right = right, top = y, bottom = bottom }
end

local function holds(outer, inner)
  return outer.left < inner.left and outer.right > inner.right and outer.top < inner.top and outer.bottom > inner.bottom
end

local function apart(a, b)
  return a.right < b.left or b.right < a.left or a.bottom < b.top or b.bottom < a.top
end

-- The cells of a side of a rectangle, without its corners.
local function side_cells(rect, side)
  local list = {}
  if side == "L" or side == "R" then
    for y = rect.top + 1, rect.bottom - 1 do
      list[#list + 1] = { side == "L" and rect.left or rect.right, y }
    end
  else
    for x = rect.left + 1, rect.right - 1 do
      list[#list + 1] = { x, side == "T" and rect.top or rect.bottom }
    end
  end
  return list
end

local function on_border(rect, x, y)
  if x < rect.left or x > rect.right or y < rect.top or y > rect.bottom then
    return false
  end
  return x == rect.left or x == rect.right or y == rect.top or y == rect.bottom
end

-- What the line going to `side` into the cell x, y comes to there: the name of an end, or nil when it goes on.
local function end_at(drawing, x, y, side, head)
  local mark = head and ">" or ""
  local char = cell_at(drawing.cells, x, y)
  local connects = SIDES[char] and SIDES[char][BACK[side]] or false
  for name, box in pairs(drawing.boxes) do
    if on_border(box, x, y) then
      if connects == head then
        error("a line and " .. name .. " do not fit together", 0)
      end
      return name .. ":" .. BACK[side] .. mark
    end
  end
  for name, frame in pairs(drawing.frames) do
    if on_border(frame, x, y) and not (connects and SIDES[char][side]) then
      if connects == head then
        error("a line and the frame of " .. name .. " do not fit together", 0)
      end
      return name .. ":" .. BACK[side] .. mark
    end
  end
  for name, label in pairs(drawing.labels) do
    local blank = (side == "L" or side == "R") and 1 or 0
    if x >= label.left - blank and x <= label.right + blank and y >= label.top and y <= label.bottom then
      return name
    end
  end
end

-- Follow the lines from the cell x, y to `side`, and give the ends they come to, "." being the end of a line at a
-- junction. `seen` gets each way out of an end.
local function follow(drawing, x, y, side, seen)
  local ends, todo, visited = {}, { { x, y, side } }, {}
  seen[("%d,%d,%s"):format(x, y, side)] = true
  while #todo > 0 do
    local at = table.remove(todo)
    x, y, side = at[1], at[2], at[3]
    local head = HEADS[cell_at(drawing.cells, x, y)] == side
    x, y = x + STEP[side][1], y + STEP[side][2]
    local key = ("%d,%d,%s"):format(x, y, side)
    if not visited[key] then
      visited[key] = true
      local name = end_at(drawing, x, y, side, head)
      local char = cell_at(drawing.cells, x, y)
      local sides = SIDES[char]
      local out = ("%d,%d,%s"):format(x, y, BACK[side])
      if name then
        if not seen[out] then
          ends[#ends + 1] = name
        end
        seen[out] = true
      elseif sides and sides[BACK[side]] then
        for next_side in pairs(sides) do
          if next_side ~= BACK[side] then
            todo[#todo + 1] = { x, y, next_side }
          end
        end
      elseif char == " " then
        ends[#ends + 1] = "."
      elseif char == "│" or char == "─" or HEADS[char] == side or HEADS[char] == BACK[side] then
        -- A head at a junction, or another line that passes over this one.
        todo[#todo + 1] = { x, y, side }
      else
        error(('a line breaks off at %d, %d: "%s"'):format(x, y, char), 0)
      end
    end
  end
  return ends
end

-- What the lines of the drawing join: for each connected set of lines, its ends in order.
local function drawn_nets(drawing)
  local nets, seen = {}, {}
  for _, rects in ipairs({ drawing.boxes, drawing.frames }) do
    for name, rect in pairs(rects) do
      for side, step in pairs(STEP) do
        for _, cell in ipairs(side_cells(rect, side)) do
          local x, y = cell[1], cell[2]
          local sides = SIDES[cell_at(drawing.cells, x, y)] or {}
          -- A line over the side of a frame is no end.
          local joined = sides[side] and not sides[BACK[side]]
          local head = HEADS[cell_at(drawing.cells, x + step[1], y + step[2])] == BACK[side] and not sides[side]
          if (joined or head) and not seen[("%d,%d,%s"):format(x, y, side)] then
            local ends = follow(drawing, x, y, side, seen)
            ends[#ends + 1] = name .. ":" .. side .. (head and ">" or "")
            table.sort(ends)
            nets[#nets + 1] = table.concat(ends, " ")
          end
        end
      end
    end
  end
  table.sort(nets)
  return nets
end

-- What the edges of the model join, written like drawn_nets(). A label ends the lines on both sides of it.
local function model_nets(model, by_id)
  local parents, ends, sides = {}, {}, {}
  local function leader(key)
    while parents[key] do
      key = parents[key]
    end
    return key
  end
  local function add(key, item)
    local node = by_id[item.node]
    if node.kind == "junction" and not item.group then
      local from, to = leader(key), leader("junction " .. item.node)
      if from ~= to then
        parents[from] = to
      end
      sides[item.node] = sides[item.node] or {}
      sides[item.node][item.side] = true
      return
    end
    local name = item.group and by_id[node.group].name or node.name
    ends[#ends + 1] = { key, name .. ":" .. item.side .. (item.head and ">" or "") }
  end
  for index, edge in ipairs(model.edges) do
    local second = edge.label and index .. " after" or index .. " before"
    add(index .. " before", edge.from)
    add(second, edge.to)
    if edge.label then
      ends[#ends + 1] = { index .. " before", "e" .. index .. ";" }
      ends[#ends + 1] = { second, "e" .. index .. ";" }
    end
  end
  for id, used in pairs(sides) do
    -- A junction with lines at one side only is where they end.
    if next(used, (next(used))) == nil then
      ends[#ends + 1] = { "junction " .. id, "." }
    end
  end
  local by_leader, nets = {}, {}
  for _, item in ipairs(ends) do
    local key = leader(item[1])
    by_leader[key] = by_leader[key] or {}
    table.insert(by_leader[key], item[2])
  end
  for _, list in pairs(by_leader) do
    table.sort(list)
    local net = table.concat(list, " ")
    -- Lines between labels and junctions only start at no box.
    if net:find(":") then
      nets[#nets + 1] = net
    end
  end
  table.sort(nets)
  return nets
end

-- Give everything a name of its own, as wide as its text was. The names are drawn in place of the texts.
local function rename(model)
  local by_id = {}
  local function name(prefix, index, lines)
    local width = 0
    for _, line in ipairs(lines) do
      width = math.max(width, measure.width(line))
    end
    local text = prefix .. index .. ";"
    local renamed = { text .. ("x"):rep(width - #text) }
    for row = 2, #lines do
      renamed[row] = ("x"):rep(measure.width(lines[row]))
    end
    return text, renamed
  end
  for index, group in ipairs(model.groups) do
    by_id[group.id] = group
    group.name, group.title = name("g", index, { table.concat(group.title, " ") })
  end
  for index, node in ipairs(model.nodes) do
    by_id[node.id] = node
    if node.kind == "service" then
      node.name, node.label = name("s", index, node.label)
    end
  end
  for index, edge in ipairs(model.edges) do
    if edge.label then
      edge.name, edge.label = name("e", index, edge.label)
    end
  end
  return by_id
end

-- Whether the node or group `item` is in the group `outer`, at any depth.
local function is_member(by_id, item, outer)
  local id = item.group or item.parent
  while id and id ~= outer.id do
    id = by_id[id].parent
  end
  return id ~= nil
end

local function check(model)
  local by_id = rename(model)
  local lines = layout.draw(model, measure):lines()
  local cells, rows = read_cells(lines)
  local drawing = { cells = cells, boxes = {}, frames = {}, labels = {} }
  local rects = {}
  for _, group in ipairs(model.groups) do
    local x, y = find_text(rows, group.name)
    local rect = find_frame(cells, x, y)
    drawing.frames[group.name] = rect
    rects[#rects + 1] = { item = group, rect = rect }
  end
  for _, node in ipairs(model.nodes) do
    if node.name then
      local x, y = find_text(rows, node.name)
      local rect = find_box(cells, x, y)
      drawing.boxes[node.name] = rect
      rects[#rects + 1] = { item = node, rect = rect }
    end
  end
  for _, edge in ipairs(model.edges) do
    if edge.label then
      local x, y = find_text(rows, edge.name)
      local width = 0
      for _, line in ipairs(edge.label) do
        width = math.max(width, #line)
      end
      local left = x - math.floor((width - #edge.label[1]) / 2)
      local rect = { left = left, right = left + width - 1, top = y, bottom = y + #edge.label - 1 }
      drawing.labels[edge.name] = rect
      rects[#rects + 1] = { item = edge, rect = rect, label = true }
    end
  end
  for i, a in ipairs(rects) do
    for j = i + 1, #rects do
      local b = rects[j]
      local member = not b.label and a.item.title and is_member(by_id, b.item, a.item)
      if member and not holds(a.rect, b.rect) then
        error(a.item.name .. " does not hold " .. b.item.name, 0)
      elseif not member and not apart(a.rect, b.rect) and not (b.label and holds(a.rect, b.rect)) then
        error(a.item.name .. " is not apart from " .. b.item.name, 0)
      end
    end
  end
  local drawn, wanted = drawn_nets(drawing), model_nets(model, by_id)
  if table.concat(drawn, "\n") ~= table.concat(wanted, "\n") then
    error("drawn:\n" .. table.concat(drawn, "\n") .. "\nbut the edges are:\n" .. table.concat(wanted, "\n"), 0)
  end
end

---What is wrong with the drawing of `source`: a box or a frame where it must not be, or an edge that is not drawn
---from the side of one end to the side of the other.
---@param source string
---@return string|nil problem nil when all is right
function M.problem(source)
  local model, err = architecture.parse(assert(read(source, measure)).lines, measure)
  if not model then
    return err and err.message
  end
  local ok, problem = pcall(check, model)
  return not ok and tostring(problem) or nil
end

-- What makes a random diagram: its lines, the random numbers of a seed, and what is declared.
local function new_maker(seed)
  -- A generator of our own (Park and Miller's), as math.random() differs between Lua versions.
  local state = seed * 7919 % 2147483647 + 1
  local maker = { lines = { "architecture" }, parents = {}, group_of = {}, junctions = {} }
  function maker.random(count)
    state = state * 16807 % 2147483647
    return math.floor(state / 2147483647 * count) + 1
  end
  function maker.chance(percent)
    return maker.random(100) <= percent
  end
  function maker.add(...)
    table.insert(maker.lines, table.concat({ ... }))
  end
  function maker.is_inside(group, outer)
    while group and group ~= outer do
      group = maker.parents[group]
    end
    return group == outer
  end
  return maker
end

local ICONS = { "", "", "(server)", "(database)", "(cloud)[One<br>two]", "[A wide service]" }

local function add_declarations(maker, groups, nodes)
  local random, chance = maker.random, maker.chance
  for index = 1, groups do
    local parent = index > 1 and chance(40) and random(index - 1) or nil
    maker.parents[index] = parent
    maker.add("group g", index, chance(20) and "[A title of some length]" or "", parent and " in g" .. parent or "")
  end
  for index = 1, nodes do
    local group = groups > 0 and chance(70) and random(groups) or nil
    maker.group_of[index] = group
    maker.junctions[index] = chance(25)
    local place = group and " in g" .. group or ""
    if maker.junctions[index] then
      maker.add("junction n", index, place)
    else
      maker.add("service n", index, ICONS[random(#ICONS)], place)
    end
  end
end

-- An end of a random edge. `other` is the node at its other end.
local function random_end(maker, node, side, other)
  local group = maker.group_of[node]
  local at_frame = group and not maker.is_inside(maker.group_of[other], group) and maker.chance(30)
  return { node = node, side = side, group = at_frame and "{group}" or "", junction = maker.junctions[node] }
end

local function add_edge(maker, nodes, used)
  local random, chance = maker.random, maker.chance
  local from, to, from_side = random(nodes), random(nodes), ({ "L", "R", "T", "B" })[random(4)]
  -- Mostly the sides that face each other, as people write them.
  local to_side = chance(60) and BACK[from_side] or ({ "L", "R", "T", "B" })[random(4)]
  if from == to and from_side == to_side then
    return
  end
  local a, b = random_end(maker, from, from_side, to), random_end(maker, to, to_side, from)
  local a_key, b_key = "n" .. from .. a.group .. from_side, "n" .. to .. b.group .. to_side
  -- Two edges from one side of a junction to the same side of a node are one line.
  if used[a_key .. b_key] then
    return
  end
  used[a_key .. b_key], used[b_key .. a_key] = true, true
  local label = chance(20) and "-[label]-" or chance(10) and "-[two<br>rows]-" or "--"
  local line = { " ", chance(25) and "<" or "", label, chance(50) and ">" or "", " " }
  maker.add("n", from, a.group, ":", from_side, table.concat(line), to_side, ":n", to, b.group)
end

---A diagram made of `seed`: groups in groups, services, junctions, edges between any sides, with and without heads,
---labels and `{group}`, and alignments, which may all contradict each other.
---@param seed integer
---@return string source
function M.random(seed)
  local maker = new_maker(seed)
  local groups, nodes = maker.random(5) - 1, 1 + maker.random(8)
  add_declarations(maker, groups, nodes)
  local used = {}
  for _ = 1, maker.random(10) do
    add_edge(maker, nodes, used)
  end
  if nodes > 2 and maker.chance(30) then
    local first = maker.random(nodes - 2)
    maker.add("align ", maker.chance(50) and "row" or "column", " n", first, " n", first + 2, " n", first + 1)
  end
  return table.concat(maker.lines, "\n")
end

---The source of a random diagram whose edges are all true of one grid, the same for a seed everywhere: up to two groups
---that are blocks of cells there, and edges with the sides that the nodes at their ends are at.
---@param seed integer
---@return string source
---@return { [1]: string, [2]: string, [3]: integer, [4]: integer }[] orders the ids of two nodes, and -1, 0 or 1 where the first one is before, in line with or after the second one, along x and y
function M.consistent(seed)
  local maker = new_maker(seed)
  local random = maker.random
  local columns, rows = random(5) + 1, random(5) + 1
  local blocks = {}
  for _ = 1, 8 do
    local left, top = random(columns), random(rows)
    local block = {
      left = left,
      top = top,
      right = math.min(columns, left + random(5) - 1),
      bottom = math.min(rows, top + random(5) - 1),
    }
    if #blocks == 0 or (#blocks == 1 and apart(blocks[1], block)) then
      blocks[#blocks + 1] = block
      maker.add("group g", #blocks)
    end
  end
  local places = {}
  for x = 1, columns do
    for y = 1, rows do
      if maker.chance(60) then
        table.insert(places, random(#places + 1), { left = x, right = x, top = y, bottom = y })
      end
    end
  end
  for index, place in ipairs(places) do
    local group = ""
    for number, block in ipairs(blocks) do
      group = apart(place, block) and group or " in g" .. number
    end
    maker.add("service n", index, group)
  end
  local orders = {}
  for _ = 1, #places > 1 and random(#places * 2) or 0 do
    local from, to = random(#places), random(#places)
    if from ~= to then
      local a, b = places[from], places[to]
      local x = a.left < b.left and -1 or a.left > b.left and 1 or 0
      local y = a.top < b.top and -1 or a.top > b.top and 1 or 0
      local side_x, side_y = x < 0 and "R" or "L", y < 0 and "B" or "T"
      -- From the side towards the other node on one axis, to the side towards this one on the other axis if it can be.
      local by_x = y == 0 or (x ~= 0 and maker.chance(50))
      local from_side = by_x and side_x or side_y
      local to_side = (x == 0 or y == 0) and BACK[from_side] or BACK[by_x and side_y or side_x]
      maker.add("n", from, ":", from_side, " -- ", to_side, ":n", to)
      orders[#orders + 1] = { "n" .. from, "n" .. to, x, y }
    end
  end
  return table.concat(maker.lines, "\n"), orders
end

return M
