---@brief The layout of a treemap: boxes that tile a rectangle of the width it is given, about half as high as it is wide
--- in cells, as a cell is about twice as high as it is wide. A leaf is a box, and a section a frame with its children in
--- it. The cells of a leaf, its border included, are in proportion to its value.
---
--- The boxes are placed as in a squarified treemap: the largest first, in strips at the left or at the top of what is left,
--- each with as many boxes as makes them the closest to squares and to their parts of the area. All sizes are whole cells, and no box is smaller than
--- the least one that holds a number. So that this never ends in a corner without room, `heights_of()` knows a height
--- that is enough for the boxes that are left, and a strip that leaves less is not taken.
---
--- The frames of sections take cells too. How many is known only when the boxes are placed, so they are placed a few
--- times, each time with the cells the frames took before, and the most exact one is drawn.
---
--- A box without room for its text has a number, and the text is in a list below the map.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

-- A width over any limit, and still one that every Lua counts with exactly.
local MAX_WIDTH = 2 ^ 31
-- The least width of a map, so that the list below it has room for some text.
local MIN_WIDTH = 10
-- The height of the least box: one line of text in its border.
local MIN_HEIGHT = 3
-- The cells a border takes, of the width and of the height.
local BORDER = 2
-- The cells the top side of a frame takes beside its title: `┌─ ` and ` ─┐`.
local TITLE_EDGES = 6
-- The least room for a name that is cut: two characters and the `…`.
local MIN_NAME = 3
-- The cells between a number of the list and its text.
local LIST_GAP = 2
-- How many boxes beside each other `heights_of()` tries.
local MOST_BESIDE = 8
-- How high a map is at least, as a multiple of the least height that its boxes have room in.
local SPARE = 1.5
-- How many times longer than the other side a side is at the most for a strip along it.
local MOST_LONG = 4
-- How often the boxes are placed.
local PASSES = 8
-- The least weight of a leaf, as a part of the largest one: a smaller value makes no difference.
local MIN_WEIGHT = 1e-9

---A box of the map.
---@class mermaid_text.treemap.Tile
---@field name string
---@field digits? string the value of a leaf
---@field value number as a part of the largest one; of a section the sum of its leaves
---@field weight number the area it should get, in the unit of the values: with the frames for a section
---@field order integer its place in the source
---@field min_width integer
---@field group? mermaid_text.treemap.Group what is in a section
---@field x integer
---@field y integer
---@field width integer
---@field height integer

---The boxes that tile one rectangle.
---@class mermaid_text.treemap.Group
---@field tiles mermaid_text.treemap.Tile[] from the largest value to the smallest
---@field leaves integer[] for each tile, how many leaves are in a row from it on
---@field min_width integer
---@field heights table<integer, number[]> see heights_of(), by the width

---Boxes beside each other or above each other.
---@class mermaid_text.treemap.Strip
---@field count integer
---@field thickness integer across the strip
---@field sizes integer[] of the boxes along the strip
---@field score number how good it is, 1 for the best: how far its box that is the least like a square is from one, times how
--- far a box of it, or what it leaves for the others, is from its part of the area

---The tiles of `nodes`, without those that have no value.
---@param nodes mermaid_text.treemap.Node[]
---@param largest number the largest value of all
---@param all mermaid_text.treemap.Tile[] gets the tiles in the order of the source
---@return mermaid_text.treemap.Tile[]
local function tiles_of(nodes, largest, all)
  ---@type mermaid_text.treemap.Tile[]
  local tiles = {}
  for _, node in ipairs(nodes) do
    ---@type mermaid_text.treemap.Tile
    local tile = {
      name = node.name,
      digits = node.digits,
      value = 0,
      weight = 0,
      order = #all + 1,
      min_width = 0,
      x = 0,
      y = 0,
      width = 0,
      height = 0,
    }
    all[tile.order] = tile
    if node.value then
      tile.value = node.value > 0 and math.max(node.value / largest, MIN_WEIGHT) or 0
    else
      local children = tiles_of(node.children, largest, all)
      for _, child in ipairs(children) do
        tile.value = tile.value + child.value
      end
      tile.group = { tiles = children, leaves = {}, min_width = 0, heights = {} }
    end
    if tile.value > 0 then
      tiles[#tiles + 1] = tile
    else
      -- Nothing in it has a value either, so it is the last one.
      for index = #all, tile.order, -1 do
        all[index] = nil
      end
    end
  end
  return tiles
end

---Sort the tiles of a group and set the least widths, also of all that is in them.
---@param group mermaid_text.treemap.Group
---@param leaf_width integer the least width of a leaf
local function prepare(group, leaf_width)
  local tiles = group.tiles
  table.sort(tiles, function(a, b)
    if a.value ~= b.value then
      return a.value > b.value
    end
    return a.order < b.order
  end)
  local leaves = 0
  for index = #tiles, 1, -1 do
    local tile = tiles[index]
    tile.weight, tile.min_width = tile.value, leaf_width
    leaves = tile.group and 0 or leaves + 1
    if tile.group then
      prepare(tile.group, leaf_width)
      tile.min_width = tile.group.min_width + BORDER
    end
    group.leaves[index] = leaves
    group.min_width = math.max(group.min_width, tile.min_width)
  end
end

local heights_of

---A height that is enough for a tile of a width, infinite when none is. A wider one never needs more.
---@param tile mermaid_text.treemap.Tile
---@param width integer
---@return number
local function height_of(tile, width)
  if width < tile.min_width then
    return math.huge
  end
  return tile.group and heights_of(tile.group, width - BORDER)[1] + BORDER or MIN_HEIGHT
end

---For each tile of a group, a height that is enough for it and those after it in a rectangle of `width`: the least one
---of rows in which the tiles have equal widths. The next one after the last tile is 0.
---
---Two things hold, and place() relies on them: more width never needs more height, nor do fewer tiles.
---@param group mermaid_text.treemap.Group
---@param width integer
---@return number[]
function heights_of(group, width)
  local heights = group.heights[width]
  if heights then
    return heights
  end
  local tiles = group.tiles
  heights = { [#tiles + 1] = 0 }
  for first = #tiles, 1, -1 do
    local least = math.huge
    local leaves = group.leaves[first]
    if leaves > 0 then
      local beside = math.min(leaves, math.floor(width / tiles[first].min_width))
      least = beside > 0 and MIN_HEIGHT + heights[first + beside] or least
    end
    -- With leaves only, that is the least one.
    if first + leaves <= #tiles then
      for count = 1, math.min(MOST_BESIDE, #tiles - first + 1) do
        local share, tallest = math.floor(width / count), 0
        for index = first, first + count - 1 do
          tallest = math.max(tallest, height_of(tiles[index], share))
        end
        least = math.min(least, tallest + heights[first + count])
      end
    end
    heights[first] = least
  end
  group.heights[width] = heights
  return heights
end

---The least whole number from `low` to `high` for which `holds` is true, when it is true for all after that one.
---@param low integer
---@param high integer
---@param holds fun(number: integer): boolean
---@return integer|nil
local function least_where(low, high, holds)
  if low > high or not holds(high) then
    return nil
  end
  while low < high do
    local middle = math.floor((low + high) / 2)
    if holds(middle) then
      high = middle
    else
      low = middle + 1
    end
  end
  return high
end

---The least width that `height` is enough for, infinite when none up to `most` is.
---@param tile mermaid_text.treemap.Tile
---@param height integer
---@param most integer
---@return number
local function width_of(tile, height, most)
  if not tile.group then
    return height >= MIN_HEIGHT and tile.min_width or math.huge
  end
  return least_where(tile.min_width, most, function(width)
    return height_of(tile, width) <= height
  end) or math.huge
end

---Share `length` among `count` tiles in proportion to their weights, with at least its own one of `least` for each.
---@param tiles mermaid_text.treemap.Tile[]
---@param first integer
---@param length integer at least the sum of `least`
---@param least number[] whole
---@return integer[]
local function share_length(tiles, first, length, least)
  local count = #least
  ---@type table<integer, boolean> those that get their least size, as their part would be less
  local held = {}
  local left, weight
  repeat
    left, weight = length, 0
    for index = 1, count do
      left = left - (held[index] and least[index] or 0)
      weight = weight + (held[index] and 0 or tiles[first + index - 1].weight)
    end
    local changed = false
    for index = 1, count do
      if not held[index] and left * tiles[first + index - 1].weight / weight < least[index] then
        held[index], changed = true, true
      end
    end
  until not changed
  ---@type integer[], integer[], table<integer, number>
  local sizes, order, parts = {}, {}, {}
  local spare = length
  for index = 1, count do
    local exact = held[index] and least[index] or left * tiles[first + index - 1].weight / weight
    sizes[index] = math.floor(exact)
    parts[index] = held[index] and -1 or exact - sizes[index]
    order[index] = index
    spare = spare - sizes[index]
  end
  -- The cells left by rounding down go to those that lost the most.
  table.sort(order, function(a, b)
    if parts[a] ~= parts[b] then
      return parts[a] > parts[b]
    end
    return a < b
  end)
  for index = 1, spare do
    local at = order[(index - 1) % count + 1]
    sizes[at] = sizes[at] + 1
  end
  return sizes
end

---The strip with `count` tiles from `first` on, at the left (`down`) or at the top of a rectangle, as thick as their part
---of the weights or as near to it as leaves room for all.
---@param group mermaid_text.treemap.Group
---@param first integer
---@param count integer
---@param width integer of the rectangle
---@param height integer
---@param down boolean whether the tiles are above each other
---@param part number of the area, for these tiles
---@return mermaid_text.treemap.Strip|nil
local function strip_of(group, first, count, width, height, down, part)
  local tiles = group.tiles
  local along, across = down and height or width, down and width or height
  -- The least size along the strip of each tile, and whether there is room for them.
  ---@param thickness integer
  ---@return boolean
  ---@return number[]
  local function least_sizes(thickness)
    local sizes, sum = {}, 0
    for index = 1, count do
      local tile = tiles[first + index - 1]
      sizes[index] = down and height_of(tile, thickness) or width_of(tile, thickness, width)
      sum = sum + sizes[index]
      if sum > along then
        return false, sizes
      end
    end
    return true, sizes
  end
  -- Whether the tiles after the strip have room beside it.
  ---@param thickness integer
  ---@return boolean
  local function leaves_room(thickness)
    if first + count > #tiles then
      return thickness == across
    elseif down then
      return heights_of(group, width - thickness)[first + count] <= height
    end
    return heights_of(group, width)[first + count] <= height - thickness
  end
  ---@type integer|nil
  local thickness = across
  if first + count <= #tiles then
    thickness = math.min(math.max(math.floor(across * part + 0.5), 1), across - 1)
    if not least_sizes(thickness) then
      thickness = least_where(thickness + 1, across - 1, function(size)
        return (least_sizes(size))
      end)
    elseif not leaves_room(thickness) then
      local less = least_where(across - thickness + 1, across - 1, function(rest)
        return leaves_room(across - rest)
      end)
      thickness = less and across - less
    end
  end
  if not thickness or thickness < 1 or not leaves_room(thickness) then
    return nil
  end
  local has_room, least = least_sizes(thickness)
  if not has_room then
    return nil
  end
  local sizes = share_length(tiles, first, along, least)
  local shape, area = 1, 1
  if first + count <= #tiles then
    local left = (across - thickness) / across / (1 - part)
    area = math.max(left, 1 / left)
  end
  local weight = 0
  for index = 1, count do
    weight = weight + tiles[first + index - 1].weight
  end
  for index, size in ipairs(sizes) do
    local ratio = down and thickness / (2 * size) or size / (2 * thickness)
    local cells = thickness * size / (width * height) / (part * tiles[first + index - 1].weight / weight)
    shape, area = math.max(shape, ratio, 1 / ratio), math.max(area, cells, 1 / cells)
  end
  return { count = count, thickness = thickness, sizes = sizes, score = shape * area }
end

---The strip that the tiles from `first` on start with: with as many tiles as gives it the best score.
---@param group mermaid_text.treemap.Group
---@param first integer
---@param width integer
---@param height integer
---@param down boolean
---@return mermaid_text.treemap.Strip|nil
local function best_strip(group, first, width, height, down)
  local tiles = group.tiles
  local all = 0
  for index = first, #tiles do
    all = all + tiles[index].weight
  end
  ---@type mermaid_text.treemap.Strip|nil
  local best
  local sum, least = 0, 0
  for count = 1, #tiles - first + 1 do
    local tile = tiles[first + count - 1]
    sum, least = sum + tile.weight, least + (down and MIN_HEIGHT or tile.min_width)
    if least > (down and height or width) then
      break
    end
    local strip = strip_of(group, first, count, width, height, down, sum / all)
    if best and (not strip or strip.score >= best.score) then
      break
    end
    best = strip
  end
  return best
end

---Place the tiles of a group, and what is in them, in a rectangle that `heights_of()` says is high enough.
---@param group mermaid_text.treemap.Group
---@param x integer
---@param y integer
---@param width integer
---@param height integer
local function place(group, x, y, width, height)
  local first = 1
  while first <= #group.tiles do
    local down = width >= 2 * height
    local strip = best_strip(group, first, width, height, down)
    -- Along the longer side only where that is not much longer: elsewhere such a strip is seldom better, and takes long.
    local ratio = width / (2 * height)
    if not strip or math.max(ratio, 1 / ratio) < MOST_LONG then
      local other = best_strip(group, first, width, height, not down)
      if not strip or (other and other.score < strip.score) then
        down = not down
        strip = other
      end
    end
    -- There is always one at the top: the first row of heights_of().
    strip = assert(strip, "the tiles have room")
    local at = 0
    for index = 1, strip.count do
      local tile, size = group.tiles[first + index - 1], strip.sizes[index]
      if down then
        tile.x, tile.y, tile.width, tile.height = x, y + at, strip.thickness, size
      else
        tile.x, tile.y, tile.width, tile.height = x + at, y, size, strip.thickness
      end
      at = at + size
      if tile.group then
        place(tile.group, tile.x + 1, tile.y + 1, tile.width - BORDER, tile.height - BORDER)
      end
    end
    if down then
      x, width = x + strip.thickness, width - strip.thickness
    else
      y, height = y + strip.thickness, height - strip.thickness
    end
    first = first + strip.count
  end
end

---The cells of the leaves in a group.
---@param group mermaid_text.treemap.Group
---@param cells table<mermaid_text.treemap.Tile, integer> gets those of each tile
---@return integer
local function count_cells(group, cells)
  local sum = 0
  for _, tile in ipairs(group.tiles) do
    cells[tile] = tile.group and count_cells(tile.group, cells) or tile.width * tile.height
    sum = sum + cells[tile]
  end
  return sum
end

---Place all tiles in the rectangle of the map.
---@param group mermaid_text.treemap.Group
---@param all mermaid_text.treemap.Tile[] also those in sections
---@param width integer
---@param height integer enough for them
local function place_all(group, all, width, height)
  local value = 0
  for _, tile in ipairs(group.tiles) do
    value = value + tile.value
  end
  local least = math.huge
  ---@type integer[][]
  local best = {}
  for _ = 1, PASSES do
    place(group, 0, 0, width, height)
    ---@type table<mermaid_text.treemap.Tile, integer>
    local cells = {}
    local scale = count_cells(group, cells) / value
    -- How far the leaves are from their parts of the cells, all together. One whose part is less than the smallest box
    -- should have that.
    local off = 0
    for _, tile in ipairs(all) do
      if tile.group then
        tile.weight = tile.value + (tile.width * tile.height - cells[tile]) / scale
      else
        local ratio = cells[tile] / math.max(tile.value * scale, tile.min_width * MIN_HEIGHT)
        off = off + math.max(ratio, 1 / ratio) - 1
      end
    end
    if off < least then
      least = off
      for index, tile in ipairs(all) do
        best[index] = { tile.x, tile.y, tile.width, tile.height }
      end
    end
  end
  for index, tile in ipairs(all) do
    tile.x, tile.y, tile.width, tile.height = best[index][1], best[index][2], best[index][3], best[index][4]
  end
end

---`name`, cut when it is wider than `room`; nil when there is too little room to tell what it is.
---@param name string
---@param room integer
---@param measure mermaid_text.Measure
---@return string|nil
local function fit_name(name, room, measure)
  if measure.width(name) <= room then
    return name
  end
  return room >= MIN_NAME and Text.cut(name, room, measure) or nil
end

---`name` in lines of at most `room` cells: wrapped at its spaces, or cut when a word is too long or the lines are too many.
---@param name string
---@param room integer
---@param most integer lines
---@param measure mermaid_text.Measure
---@return string[]|nil
local function name_lines(name, room, most, measure)
  for word in name:gmatch("%S+") do
    if measure.width(word) > room then
      most = 1
    end
  end
  if most == 1 or measure.width(name) <= room then
    local line = fit_name(name, room, measure)
    return line and { line }
  end
  local lines = Text.wrap({ name }, room, measure)
  if #lines > most then
    local last = fit_name(Text.unwrapped(name, lines, most), room, measure)
    if not last then
      return nil
    end
    for index = #lines, most + 1, -1 do
      lines[index] = nil
    end
    lines[most] = last
  end
  return lines
end

---The text in the box of a leaf: its name, and its value below it or, on a single line, after it.
---@param tile mermaid_text.treemap.Tile
---@param measure mermaid_text.Measure
---@return string[]|nil lines nil when it has no room
local function leaf_lines(tile, measure)
  local columns, rows = tile.width - BORDER, tile.height - BORDER
  local digits = tile.digits or ""
  if #digits > columns then
    return nil
  elseif tile.name == "" then
    return { digits }
  elseif rows == 1 then
    local name = fit_name(tile.name, columns - #digits - 1, measure)
    return name and { name .. " " .. digits }
  end
  local lines = name_lines(tile.name, columns, rows - 1, measure)
  if lines then
    lines[#lines + 1] = digits
  end
  return lines
end

---Draw a tile, with `number` in it when its text has no room.
---@param canvas mermaid_text.Canvas
---@param tile mermaid_text.treemap.Tile
---@param top integer the row of the top of the map
---@param number integer
---@param measure mermaid_text.Measure
---@return boolean numbered whether the number is in it
local function draw_tile(canvas, tile, top, number, measure)
  local y = top + tile.y
  if tile.group then
    local title = fit_name(tile.name, tile.width - TITLE_EDGES, measure)
    if title and title ~= "" then
      canvas:frame(tile.x, y, tile.width, tile.height, title, tile.order)
      return false
    end
    canvas:box(tile.x, y, tile.width, tile.height)
    if tile.name ~= "" then
      canvas:text(tile.x + 1, y, tostring(number), "text")
    end
    return tile.name ~= ""
  end
  canvas:box(tile.x, y, tile.width, tile.height)
  local lines = leaf_lines(tile, measure)
  local numbered = not lines
  lines = lines or { tostring(number) }
  local above = math.floor((tile.height - #lines) / 2)
  for index, line in ipairs(lines) do
    canvas:text(tile.x + math.floor((tile.width - measure.width(line)) / 2), y + above + index - 1, line, "text")
  end
  return numbered
end

---The rows of the list below the map: the texts of the numbered tiles.
---@param tiles mermaid_text.treemap.Tile[]
---@param width integer
---@param measure mermaid_text.Measure
---@return string[]
local function list_rows(tiles, width, measure)
  ---@type string[]
  local rows = {}
  local digits = #tostring(#tiles)
  for number, tile in ipairs(tiles) do
    local text = tile.name
    if tile.digits then
      text = text .. (text ~= "" and ": " or "") .. tile.digits
    end
    for index, line in ipairs(Text.wrap({ text }, width - digits - LIST_GAP, measure)) do
      local start = index == 1 and ("%" .. digits .. "d"):format(number) or (" "):rep(digits)
      rows[#rows + 1] = start .. (" "):rep(LIST_GAP) .. line
    end
  end
  return rows
end

---Draw the map in a height, with the title above it and the list below it.
---@param group mermaid_text.treemap.Group
---@param all mermaid_text.treemap.Tile[] also those in sections
---@param width integer
---@param height integer enough for the boxes
---@param above string[] the lines of the title
---@param measure mermaid_text.Measure
---@return mermaid_text.Canvas
---@return integer rows of the whole drawing
local function draw_map(group, all, width, height, above, measure)
  place_all(group, all, width, height)
  local canvas = require("mermaid_text.canvas").new(measure)
  for index, line in ipairs(above) do
    canvas:text(math.floor((width - measure.width(line)) / 2), index - 1, line, "text")
  end
  ---@type mermaid_text.treemap.Tile[]
  local numbered = {}
  for _, tile in ipairs(all) do
    if draw_tile(canvas, tile, #above, #numbered + 1, measure) then
      numbered[#numbered + 1] = tile
    end
  end
  local list = list_rows(numbered, width, measure)
  for index, line in ipairs(list) do
    canvas:text(0, #above + height + index, line, "text")
  end
  return canvas, #above + height + (#list > 0 and #list + 1 or 0)
end

---Draw a treemap.
---@param map mermaid_text.Treemap
---@param measure mermaid_text.Measure
---@param width integer the cells the drawing may take
---@param limits table<string, integer> `rows` and `columns` of the drawing
---@param title? string drawn above it
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(map, measure, width, limits, title)
  width = math.min(width, MAX_WIDTH)
  ---@param nodes mermaid_text.treemap.Node[]
  ---@return number
  local function largest_of(nodes)
    local largest = 0
    for _, node in ipairs(nodes) do
      largest = math.max(largest, node.value or largest_of(node.children))
    end
    return largest
  end
  ---@type mermaid_text.treemap.Tile[]
  local all = {}
  ---@type mermaid_text.treemap.Group
  local group =
    { tiles = tiles_of(map.nodes, largest_of(map.nodes), all), leaves = {}, min_width = MIN_WIDTH, heights = {} }
  -- Any box has room for any number.
  prepare(group, #tostring(#all) + BORDER)
  if width < group.min_width then
    return nil, errors.too_large(("too large to draw (needs a width of %d)"):format(group.min_width))
  elseif width > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(width))
  end
  local above = title and Text.wrap({ title }, width, measure) or {}
  local half, least = math.floor(width / 2 + 0.5), heights_of(group, width)[1]
  if #above + math.max(half, least) > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(#above + math.max(half, least)))
  end
  half = math.max(half, least)
  -- In the least height all boxes would be the smallest ones, those of large values too.
  local height = math.max(half, math.min(math.floor(least * SPARE), limits.rows - #above))
  local canvas, rows = draw_map(group, all, width, height, above, measure)
  if rows > limits.rows and height > half then
    -- Without the spare rows there may be room for the list.
    canvas, rows = draw_map(group, all, width, half, above, measure)
  end
  if rows > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(rows))
  end
  return canvas
end

return M
