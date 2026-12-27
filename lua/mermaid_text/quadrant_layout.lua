---@brief The layout of a quadrant chart: a frame split in four that takes the width it is given, half as high as it is
--- wide in cells, as a cell is about twice as high as it is wide. The labels of the x-axis are below the frame and those
--- of the y-axis in a column at its left.
---
--- A point is a `●` in the frame, on the side of the middle lines that its coordinates are on. Its name is beside it
--- where it overlaps nothing. Otherwise a number is, and the name is in a list below the chart. Points on one cell share
--- a number.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Chart = require("mermaid_text.chart")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local M = {}

-- A width over any limit, and still one that every Lua counts with exactly.
local MAX_WIDTH = 2 ^ 31
-- The least width of the frame: six cells for a quadrant.
local MIN_FRAME = 15
-- The labels of the y-axis take at most one of so many parts of the width.
local LABEL_PART = 4
-- The cells between the labels of the y-axis and the frame, and between those of the x-axis.
local LABEL_GAP = 1
-- The cells between a point and its name, and the least ones between a name and anything else on its row.
local NAME_GAP, FREE_GAP = 1, 2
-- The cells between a number of the list and the name.
local LIST_GAP = 2

-- What a title is listed as that has no room in its quadrant.
---@type string[]
local PLACES = { "Top right: ", "Top left: ", "Bottom left: ", "Bottom right: " }

---The frame, in cells. Its inside starts at `left`, `top` and is `columns` wide and `rows` high, both odd.
---@class mermaid_text.quadrant.Frame
---@field left integer
---@field top integer
---@field columns integer
---@field rows integer
---@field middle_x integer the column of the line in the middle
---@field middle_y integer the row of the line in the middle

---The points on one cell.
---@class mermaid_text.quadrant.Spot
---@field x integer
---@field y integer
---@field points mermaid_text.quadrant.Point[]

---A text at its place in the frame.
---@class mermaid_text.quadrant.Label
---@field x integer
---@field y integer
---@field text string

---What is on the cells of the frame, by row and column.
---@alias mermaid_text.quadrant.Taken table<integer, table<integer, "point"|"text">>

---The cell of `value`, a coordinate, among `cells` of an axis, from 0 on. One that is not 0.5 is never on the middle cell.
---@param value number from 0 to 1
---@param cells integer odd
---@return integer
local function cell_of(value, cells)
  local middle = (cells - 1) / 2
  local cell = math.floor(value * cells)
  if value < 0.5 then
    return math.min(cell, middle - 1)
  elseif value > 0.5 then
    return math.min(math.max(cell, middle + 1), cells - 1)
  end
  return middle
end

---The points by the cell they are on, in the order of the first one of each.
---@param points mermaid_text.quadrant.Point[]
---@param frame mermaid_text.quadrant.Frame
---@return mermaid_text.quadrant.Spot[]
local function place_points(points, frame)
  ---@type mermaid_text.quadrant.Spot[]
  local spots = {}
  ---@type table<integer, mermaid_text.quadrant.Spot>
  local known = {}
  for _, point in ipairs(points) do
    local column, row = cell_of(point.x, frame.columns), frame.rows - 1 - cell_of(point.y, frame.rows)
    local key = row * frame.columns + column
    if not known[key] then
      known[key] = { x = frame.left + column, y = frame.top + row, points = {} }
      spots[#spots + 1] = known[key]
    end
    table.insert(known[key].points, point)
  end
  return spots
end

---Whether the cells from `first` to `last` of row `y` are in the frame with nothing on them, nor on the `gap` cells on
---both sides.
---@param taken mermaid_text.quadrant.Taken
---@param frame mermaid_text.quadrant.Frame
---@param y integer
---@param first integer
---@param last integer
---@param gap integer
---@param own? integer the x of the point that the cells belong to, which does not count
---@return boolean
local function is_free(taken, frame, y, first, last, gap, own)
  if first < frame.left or last >= frame.left + frame.columns then
    return false
  end
  local row = taken[y] or {}
  for x = first - gap, last + gap do
    if row[x] and x ~= own then
      return false
    end
  end
  return true
end

---@param taken mermaid_text.quadrant.Taken changed in place
---@param y integer
---@param first integer
---@param last integer
---@param what "point"|"text"
local function take(taken, y, first, last, what)
  taken[y] = taken[y] or {}
  for x = first, last do
    taken[y][x] = what
  end
end

---The cells of a quadrant without the lines around it.
---@param frame mermaid_text.quadrant.Frame
---@param quadrant integer
---@return integer left
---@return integer top
---@return integer columns
---@return integer rows
local function inside(frame, quadrant)
  local on_right, above = quadrant == 1 or quadrant == 4, quadrant <= 2
  local left = on_right and frame.middle_x + 1 or frame.left
  return left, above and frame.top or frame.middle_y + 1, frame.middle_x - frame.left, frame.middle_y - frame.top
end

---Place the title of a quadrant: in the middle of it in a chart without points, and otherwise in the first rows from its
---top that no point is on, or at least where it overlaps none.
---@param lines string[]
---@param quadrant integer
---@param frame mermaid_text.quadrant.Frame
---@param taken mermaid_text.quadrant.Taken changed in place
---@param measure mermaid_text.Measure
---@return mermaid_text.quadrant.Label[]|nil labels nil when there is no room for it
local function place_title(lines, quadrant, frame, taken, measure)
  local left, top, columns, rows = inside(frame, quadrant)
  lines = Text.wrap(lines, columns - 2, measure)
  local spare = rows - #lines
  if spare < 0 then
    return nil
  end
  ---@param y integer
  ---@param align number the part of the free cells that is at the left of a line
  ---@param whole_row boolean whether nothing may be on the rows
  ---@return mermaid_text.quadrant.Label[]|nil
  local function try(y, align, whole_row)
    ---@type mermaid_text.quadrant.Label[]
    local labels = {}
    for index, line in ipairs(lines) do
      local width = measure.width(line)
      local x = left + 1 + math.floor((columns - 2 - width) * align)
      local first, last = x, x + width - 1
      if whole_row then
        -- With the line in the middle: beside a point on it, the title would look like its name.
        first, last = math.min(left, frame.middle_x), math.max(left + columns - 1, frame.middle_x)
      end
      if width > columns - 2 or not is_free(taken, frame, y + index - 1, first, last, whole_row and 0 or FREE_GAP) then
        return nil
      end
      labels[index] = { x = x, y = y + index - 1, text = line }
    end
    return labels
  end

  ---@type mermaid_text.quadrant.Label[]|nil
  local labels
  if next(taken) == nil then
    labels = try(top + math.floor(spare / 2), 0.5, true)
  end
  for _, option in ipairs({ { 0.5, true }, { 0.5, false }, { 0, false }, { 1, false } }) do
    for y = top, top + spare do
      labels = labels or try(y, option[1], option[2])
    end
  end
  return labels
end

---Place `text` beside a point: at its right, or at its left, and rather not over the line in the middle.
---@param text string
---@param width integer its cells
---@param spot mermaid_text.quadrant.Spot
---@param frame mermaid_text.quadrant.Frame
---@param taken mermaid_text.quadrant.Taken changed in place
---@param own_gap integer the cells between it and the point
---@param gap integer the least cells between it and anything else
---@return mermaid_text.quadrant.Label|nil
local function place_beside(text, width, spot, frame, taken, own_gap, gap)
  local right, left = spot.x + 1 + own_gap, spot.x - own_gap - width
  for _, may_cross in ipairs({ false, true }) do
    for _, x in ipairs({ right, left }) do
      local first, last = math.min(x, spot.x), math.max(x + width - 1, spot.x)
      local crosses = first < frame.middle_x and last > frame.middle_x
        or spot.x ~= frame.middle_x and (first == frame.middle_x or last == frame.middle_x)
      if (may_cross or not crosses) and is_free(taken, frame, spot.y, x, x + width - 1, gap, spot.x) then
        take(taken, spot.y, x, x + width - 1, "text")
        return { x = x, y = spot.y, text = text }
      end
    end
  end
end

---Place the names of the points, and the numbers of those whose name has no room.
---@param spots mermaid_text.quadrant.Spot[]
---@param frame mermaid_text.quadrant.Frame
---@param taken mermaid_text.quadrant.Taken changed in place
---@param measure mermaid_text.Measure
---@return mermaid_text.quadrant.Label[] labels
---@return mermaid_text.quadrant.Spot[] numbered by their number
local function place_names(spots, frame, taken, measure)
  ---@type mermaid_text.quadrant.Label[], mermaid_text.quadrant.Spot[]
  local labels, numbered = {}, {}
  for _, spot in ipairs(spots) do
    local name = spot.points[1].name
    if #spot.points > 1 then
      numbered[#numbered + 1] = spot
    elseif name ~= "" then
      local label = place_beside(name, measure.width(name), spot, frame, taken, NAME_GAP, FREE_GAP)
      labels[#labels + 1] = label
      numbered[#numbered + 1] = not label and spot or nil
    end
  end
  for number, spot in ipairs(numbered) do
    local text = tostring(number)
    -- With a free cell at least: next to another number or point it would be read as a part of that one.
    for gap = FREE_GAP, 1, -1 do
      local label = place_beside(text, #text, spot, frame, taken, 0, gap)
      if label then
        labels[#labels + 1] = label
        break
      end
    end
  end
  return labels, numbered
end

---The rows of the list below the chart: the titles without room, and the names of the numbered points with their
---coordinates, which tell a point also where not even its number has room.
---@param titles string[] each with the place of its quadrant
---@param numbered mermaid_text.quadrant.Spot[]
---@param width integer
---@param measure mermaid_text.Measure
---@return string[]
local function list_rows(titles, numbered, width, measure)
  local rows = Text.wrap(titles, width, measure)
  local digits = #tostring(#numbered)
  local indent = digits + LIST_GAP
  for number, spot in ipairs(numbered) do
    for index, point in ipairs(spot.points) do
      local name = point.name ~= "" and point.name .. " " or ""
      local text = ("%s[%s, %s]"):format(name, Chart.number(point.x), Chart.number(point.y))
      for line_index, line in ipairs(Text.wrap({ text }, width - indent, measure)) do
        local start = (index == 1 and line_index == 1) and ("%" .. digits .. "d"):format(number) or (" "):rep(digits)
        rows[#rows + 1] = start .. (" "):rep(LIST_GAP) .. line
      end
    end
  end
  return rows
end

---The width of the labels of the y-axis: the least one that breaks no word, but at most a part of the drawing.
---@param axis mermaid_text.quadrant.Axis
---@param width integer of the drawing
---@param measure mermaid_text.Measure
---@return integer
local function column_width(axis, width, measure)
  local widest = 0
  for _, label in ipairs({ axis.low or "", axis.high or "" }) do
    for word in label:gmatch("%S+") do
      widest = math.max(widest, measure.width(word))
    end
  end
  return math.min(widest, math.floor(width / LABEL_PART))
end

---`label` wrapped to `width`, with at most `rows` lines: the last one is cut when there are more.
---@param label string|nil
---@param width integer
---@param rows integer
---@param measure mermaid_text.Measure
---@return string[]
local function wrap_label(label, width, rows, measure)
  if not label then
    return {}
  end
  local lines = Text.wrap({ label }, width, measure)
  if #lines <= rows then
    return lines
  end
  local kept = {}
  for index = 1, rows - 1 do
    kept[index] = lines[index]
  end
  kept[rows] = Text.cut(Text.unwrapped(label, lines, rows) .. (" "):rep(width) .. ".", width, measure)
  return kept
end

---Draw a quadrant chart.
---@param chart mermaid_text.Quadrant
---@param measure mermaid_text.Measure
---@param width integer the cells the drawing may take
---@param limits table<string, integer> `rows` and `columns` of the drawing
---@param title? string drawn above it
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(chart, measure, width, limits, title)
  width = math.min(width, MAX_WIDTH)
  -- The cells of the labels of the y-axis, with the gap after them, and of the frame in a drawing of `columns`.
  ---@param columns integer
  ---@return integer labels_width
  ---@return integer frame_width
  local function share(columns)
    local labels_width = column_width(chart.y, columns, measure)
    labels_width = labels_width > 0 and labels_width + LABEL_GAP or 0
    local left = columns - labels_width
    return labels_width, left - (left + 1) % 2
  end
  local labels_width, frame_width = share(width)
  if frame_width < MIN_FRAME then
    local needed = width
    repeat
      needed = needed + 1
    until select(2, share(needed)) >= MIN_FRAME
    return nil, errors.too_large(("too large to draw (needs a width of %d)"):format(needed))
  elseif width > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(width))
  end
  local above = title and Text.wrap({ title }, width, measure) or {}
  local frame_height = math.floor(frame_width / 2)
  frame_height = frame_height + (frame_height + 1) % 2
  ---@type mermaid_text.quadrant.Frame
  local frame = {
    left = labels_width + 1,
    top = #above + 1,
    columns = frame_width - 2,
    rows = frame_height - 2,
    middle_x = labels_width + (frame_width - 1) / 2,
    middle_y = #above + (frame_height - 1) / 2,
  }

  local spots = place_points(chart.points, frame)
  ---@type mermaid_text.quadrant.Taken
  local taken = {}
  for _, spot in ipairs(spots) do
    take(taken, spot.y, spot.x, spot.x, "point")
  end
  ---@type mermaid_text.quadrant.Label[], string[]
  local titles, listed_titles = {}, {}
  for quadrant = 1, 4 do
    local lines = chart.titles[quadrant] or {}
    local labels = #lines > 0 and place_title(lines, quadrant, frame, taken, measure)
    if labels then
      util.extend(titles, labels)
    elseif #lines > 0 then
      listed_titles[#listed_titles + 1] = PLACES[quadrant] .. table.concat(lines, " ")
    end
  end
  for _, label in ipairs(titles) do
    take(taken, label.y, label.x, label.x + measure.width(label.text) - 1, "text")
  end
  local names, numbered = place_names(spots, frame, taken, measure)
  local list = list_rows(listed_titles, numbered, width, measure)
  local half = (frame_width - 1) / 2
  local low = chart.x.low and Text.wrap({ chart.x.low }, half, measure) or {}
  local high = chart.x.high and Text.wrap({ chart.x.high }, half, measure) or {}
  local below = #above + frame_height + math.max(#low, #high)
  local rows = below + (#list > 0 and #list + 1 or 0)
  if rows > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(rows))
  end

  local canvas = require("mermaid_text.canvas").new(measure)
  for index, line in ipairs(above) do
    canvas:text(math.floor((width - measure.width(line)) / 2), index - 1, line, "text")
  end
  local right, bottom = labels_width + frame_width - 1, #above + frame_height - 1
  canvas:box(labels_width, #above, frame_width, frame_height)
  canvas:line(frame.middle_x, #above, frame.middle_x, bottom, "node")
  canvas:line(labels_width, frame.middle_y, right, frame.middle_y, "node")
  if labels_width > 0 then
    local column, most = labels_width - LABEL_GAP, (frame_height - 1) / 2
    for index, line in ipairs(wrap_label(chart.y.high, column, most, measure)) do
      canvas:text(column - measure.width(line), #above + index - 1, line, "text")
    end
    local lines = wrap_label(chart.y.low, column, most, measure)
    for index, line in ipairs(lines) do
      canvas:text(column - measure.width(line), bottom - #lines + index, line, "text")
    end
  end
  for index, line in ipairs(low) do
    canvas:text(labels_width, bottom + index, line, "text")
  end
  for index, line in ipairs(high) do
    canvas:text(right + 1 - measure.width(line), bottom + index, line, "text")
  end
  for _, label in ipairs(titles) do
    canvas:text(label.x, label.y, label.text, "text")
  end
  for _, spot in ipairs(spots) do
    canvas:box(spot.x, spot.y, 1, 1, "start")
  end
  for _, label in ipairs(names) do
    canvas:text(label.x, label.y, label.text, "text")
    -- The line in the middle ends a cell before and after a name.
    for _, x in ipairs(label.y == frame.middle_y and { label.x - 1, label.x + measure.width(label.text) } or {}) do
      if x >= frame.left and x <= right - 1 and x ~= frame.middle_x and not taken[label.y][x] then
        canvas:text(x, label.y, " ", "text")
      end
    end
  end
  for index, line in ipairs(list) do
    canvas:text(0, below + index, line, "text")
  end
  return canvas
end

return M
