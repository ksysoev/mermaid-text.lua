---@brief The layout of a cynefin diagram: a frame for each domain at its fixed place, complex and complicated above
--- chaotic and clear, and confusion in a row between them. The four corners have one size, the drawing takes the whole
--- width it is given, and the items wrap to their frames.
---
--- A transition is an arrow where there is room for its label beside it: between two domains that share a side of the
--- grid, and between confusion and a corner. There is one arrow at most for a pair of domains in one direction, and one
--- for confusion and a corner. Any other transition, such as a diagonal one, is a line of the list below the grid.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

-- A width over any limit, and still one that every Lua counts with exactly: with a larger one the sums may overflow.
local MAX_WIDTH = 2 ^ 31
-- The least width of a corner: the longest title with a space, a line and a corner of the frame on each side.
local MIN_CORNER = 17
-- The least cells between two corners, without and with an arrow.
local MIN_GAP = 2
local MIN_ARROW_GAP = 5
-- The least width of the frame of confusion, with its title.
local MIN_CENTER = 15
-- What the frame of confusion is wider than the gap at least, so that an arrow at its side ends below a corner.
local CENTER_OVERLAP = 6
-- The cells on each side of a text in a frame: the border and a space.
local SIDE = 2
local MARKER = "- "
-- The most lines of a label beside an arrow.
local MAX_LABEL = 4
-- The least rows of an arrow between confusion and a corner.
local MIN_BAND = 2
-- The cells of an arrow in the list.
local LISTED_ARROW = 3

---@type table<mermaid_text.cynefin.Domain, string>
local TITLES = {
  complex = "Complex",
  complicated = "Complicated",
  clear = "Clear",
  chaotic = "Chaotic",
  confusion = "Confusion",
}

---Where a corner is: 0 or 1 for left or right, and for above or below.
---@type table<mermaid_text.cynefin.Domain, { x: integer, y: integer }>
local CORNERS = {
  complex = { x = 0, y = 0 },
  complicated = { x = 1, y = 0 },
  chaotic = { x = 0, y = 1 },
  clear = { x = 1, y = 1 },
}

---A transition drawn as an arrow.
---@class mermaid_text.cynefin.Arrow
---@field transition mermaid_text.cynefin.Transition
---@field lines string[] its label, wrapped; may be empty
---@field width integer the cells of the widest line

---The arrows between corners, by the row (0 or 1) of the horizontal ones and by the side of the vertical ones, and those
---between confusion and a corner, by the corner.
---@class mermaid_text.cynefin.Arrows
---@field across table<integer, mermaid_text.cynefin.Arrow[]>
---@field down table<integer, mermaid_text.cynefin.Arrow[]> the first one is nearer to the side of the drawing
---@field center table<mermaid_text.cynefin.Domain, mermaid_text.cynefin.Arrow>

---The sizes of the drawing, in cells.
---@class mermaid_text.cynefin.Grid
---@field width integer
---@field gap integer between two corners beside each other
---@field corner integer the width of a corner
---@field height integer the height of a corner
---@field side integer beside confusion, on either side
---@field above integer the rows between the corners above and confusion
---@field middle integer the rows between the corners above and those below

---The items of a domain as rows of text.
---@param items string[][]
---@param width integer of the frame
---@param measure mermaid_text.Measure
---@return string[]
local function item_rows(items, width, measure)
  local rows = {}
  for _, item in ipairs(items) do
    for index, line in ipairs(Text.wrap(item, width - 2 * SIDE - #MARKER, measure)) do
      rows[#rows + 1] = (index == 1 and MARKER or "  ") .. line
    end
  end
  return rows
end

---The arrow of `transition`, or nil when its label does not fit beside it: it has a word that is too wide, or too many
---lines.
---@param transition mermaid_text.cynefin.Transition
---@param room integer the cells for the label
---@param measure mermaid_text.Measure
---@return mermaid_text.cynefin.Arrow|nil
local function fit(transition, room, measure)
  if not transition.label then
    return { transition = transition, lines = {}, width = 0 }
  end
  for _, line in ipairs(transition.label) do
    for word in line:gmatch("%S+") do
      if measure.width(word) > room then
        return nil
      end
    end
  end
  if room < 1 or #transition.label > MAX_LABEL then
    return nil
  end
  local lines = Text.wrap(transition.label, room, measure)
  if #lines > MAX_LABEL then
    return nil
  end
  local width = 0
  for _, line in ipairs(lines) do
    width = math.max(width, measure.width(line))
  end
  return { transition = transition, lines = lines, width = width }
end

---The first of `transitions` that fits as an arrow.
---@param transitions mermaid_text.cynefin.Transition[]
---@param room integer the cells for its label
---@param measure mermaid_text.Measure
---@return mermaid_text.cynefin.Arrow|nil
local function first_fitting(transitions, room, measure)
  for _, transition in ipairs(transitions) do
    local arrow = fit(transition, room, measure)
    if arrow then
      return arrow
    end
  end
end

---The transitions between two domains, in either direction or only from the first to the second.
---@param transitions mermaid_text.cynefin.Transition[]
---@param a mermaid_text.cynefin.Domain
---@param b mermaid_text.cynefin.Domain
---@param one_way? boolean
---@return mermaid_text.cynefin.Transition[]
local function between(transitions, a, b, one_way)
  local found = {}
  for _, transition in ipairs(transitions) do
    local from, to = transition.from, transition.to
    if (from == a and to == b) or (not one_way and from == b and to == a) then
      found[#found + 1] = transition
    end
  end
  return found
end

---The rows of the arrows between two corners beside each other, each with its label above it. A blank row is between a
---line and the label below it, so that it is clear which one the label belongs to.
---@param arrows mermaid_text.cynefin.Arrow[]
---@return integer
local function stack_rows(arrows)
  local rows = 0
  for index, arrow in ipairs(arrows) do
    rows = rows + #arrow.lines + 1 + ((index > 1 and #arrow.lines > 0) and 1 or 0)
  end
  return rows
end

---The cells that the arrows at a side of confusion take, a blank one at the end included.
---@param arrows mermaid_text.cynefin.Arrow[]
---@return integer
local function lanes_width(arrows)
  local width = #arrows > 0 and 1 or 0
  for _, arrow in ipairs(arrows) do
    -- The line and a blank, and the label with one between them.
    width = width + 2 + (arrow.width > 0 and arrow.width + 1 or 0)
  end
  return width
end

---The arrows between two corners above each other. The one up is nearer to the side of the drawing, where the title of
---the frame it starts from does not reach.
---@param transitions mermaid_text.cynefin.Transition[]
---@param upper mermaid_text.cynefin.Domain
---@param lower mermaid_text.cynefin.Domain
---@param side integer the most cells beside confusion
---@param measure mermaid_text.Measure
---@return mermaid_text.cynefin.Arrow[]
local function pick_down(transitions, upper, lower, side, measure)
  -- What two arrows leave for their labels. When one label needs more than half of it, it gets what the other leaves.
  local room = side - 7
  local half = math.floor(room / 2)
  local ups, downs = between(transitions, lower, upper, true), between(transitions, upper, lower, true)
  local up, down = first_fitting(ups, half, measure), first_fitting(downs, half, measure)
  if up and not down then
    down = first_fitting(downs, room - up.width, measure)
  elseif down and not up then
    up = first_fitting(ups, room - down.width, measure)
  end
  if up and down then
    return { up, down }
  end
  return { first_fitting(between(transitions, upper, lower), side - 4, measure) }
end

---Choose the transitions that are arrows, and the widths of the frames, which leave room for their labels.
---@param transitions mermaid_text.cynefin.Transition[]
---@param width integer
---@param measure mermaid_text.Measure
---@return mermaid_text.cynefin.Arrows
---@return mermaid_text.cynefin.Grid grid its heights are still 0
local function pick(transitions, width, measure)
  ---@type mermaid_text.cynefin.Arrows
  local arrows = { across = {}, down = {}, center = {} }
  local gap = MIN_GAP
  local max_gap = math.min(math.floor(width / 4), width - 2 * MIN_CORNER)
  for row, pair in pairs({ [0] = { "complex", "complicated" }, [1] = { "chaotic", "clear" } }) do
    local found = {}
    local seen = {}
    for _, transition in ipairs(max_gap >= MIN_ARROW_GAP and between(transitions, pair[1], pair[2]) or {}) do
      local arrow = not seen[transition.from] and fit(transition, max_gap - 2, measure)
      if arrow then
        seen[transition.from] = true
        found[#found + 1] = arrow
        gap = math.max(gap, MIN_ARROW_GAP, arrow.width + 2)
      end
    end
    arrows.across[row] = found
  end
  -- The cell that is left over goes to the gap, so that the corners are equal.
  gap = gap + (width - gap) % 2
  local corner = math.floor((width - gap) / 2)

  local least_center = math.max(MIN_CENTER, math.floor(width / 3), gap + CENTER_OVERLAP)
  local max_side = math.floor((width - least_center) / 2)
  -- With the frame of confusion no wider than a corner.
  local needed = math.ceil((width - corner) / 2)
  arrows.down[0] = pick_down(transitions, "complex", "chaotic", max_side, measure)
  arrows.down[1] = pick_down(transitions, "complicated", "clear", max_side, measure)
  for domain, place in pairs(CORNERS) do
    local lanes = lanes_width(arrows.down[place.x])
    local arrow = first_fitting(between(transitions, "confusion", domain), max_side - lanes, measure)
    arrows.center[domain] = arrow
    needed = math.max(needed, lanes + (arrow and arrow.width or 0))
  end
  local side = math.min(needed, max_side)
  return arrows, { width = width, gap = gap, corner = corner, height = 0, side = side, above = 0, middle = 0 }
end

---Set the heights of the grid.
---@param grid mermaid_text.cynefin.Grid changed in place
---@param arrows mermaid_text.cynefin.Arrows
---@param rows table<mermaid_text.cynefin.Domain, string[]> the items
local function set_heights(grid, arrows, rows)
  grid.height = 2 + math.max(1, stack_rows(arrows.across[0]), stack_rows(arrows.across[1]))
  -- The rows between confusion and the corners above and below it.
  local bands = { [0] = 0, [1] = 0 }
  for domain, place in pairs(CORNERS) do
    grid.height = math.max(grid.height, 2 + #rows[domain])
    local arrow = arrows.center[domain]
    if arrow then
      bands[place.y] = math.max(bands[place.y], MIN_BAND, #arrow.lines)
    end
  end
  local center = 2 + math.max(1, #rows.confusion)
  grid.middle = bands[0] + center + bands[1]
  local spare = 0
  for _, lanes in pairs(arrows.down) do
    for _, arrow in ipairs(lanes) do
      spare = math.max(spare, #arrow.lines - grid.middle)
    end
  end
  grid.above = bands[0] + math.floor(spare / 2)
  grid.middle = grid.middle + spare
end

---Draw the frame of a domain with its items.
---@param canvas mermaid_text.Canvas
---@param domain mermaid_text.cynefin.Domain
---@param x integer
---@param y integer
---@param width integer
---@param height integer
---@param rows string[]
---@param at? integer the x of its title
local function draw_domain(canvas, domain, x, y, width, height, rows, at)
  canvas:frame(x, y, width, height, TITLES[domain], 1, at)
  for index, row in ipairs(rows) do
    canvas:text(x + SIDE, y + index, row, "text")
  end
end

---Draw an arrow between the borders of two frames that are above each other, with its label beside it.
---@param canvas mermaid_text.Canvas
---@param arrow mermaid_text.cynefin.Arrow
---@param x integer
---@param top integer its first row, below a border
---@param bottom integer its last row, above a border
---@param up boolean
---@param label_x integer where the label starts, or ends when `to_left`
---@param to_left boolean whether the label is on the left of the line
---@param measure mermaid_text.Measure
local function draw_vertical(canvas, arrow, x, top, bottom, up, label_x, to_left, measure)
  canvas:line(x, top, x, bottom, "edge")
  if up then
    canvas:join(x, bottom + 1, x, bottom)
  else
    canvas:join(x, top - 1, x, top)
  end
  canvas:arrow(x, up and top or bottom, up and "up" or "down")
  local y = top + math.floor((bottom - top + 1 - #arrow.lines) / 2)
  for index, line in ipairs(arrow.lines) do
    canvas:text(to_left and label_x - measure.width(line) + 1 or label_x, y + index - 1, line, "text")
  end
end

---Draw the arrows between two corners beside each other.
---@param canvas mermaid_text.Canvas
---@param arrows mermaid_text.cynefin.Arrow[]
---@param y integer the top of the corners
---@param grid mermaid_text.cynefin.Grid
---@param measure mermaid_text.Measure
local function draw_across(canvas, arrows, y, grid, measure)
  local left, right = grid.corner, grid.corner + grid.gap - 1
  y = y + 1 + math.floor((grid.height - 2 - stack_rows(arrows)) / 2)
  for index, arrow in ipairs(arrows) do
    if index > 1 and #arrow.lines > 0 then
      y = y + 1
    end
    for _, line in ipairs(arrow.lines) do
      canvas:text(left + math.floor((grid.gap - measure.width(line)) / 2), y, line, "text")
      y = y + 1
    end
    canvas:line(left, y, right, y, "edge")
    if CORNERS[arrow.transition.to].x == 1 then
      canvas:join(left - 1, y, left, y)
      canvas:arrow(right, y, "right")
    else
      canvas:join(right + 1, y, right, y)
      canvas:arrow(left, y, "left")
    end
    y = y + 1
  end
end

---The column of an arrow between confusion and a corner.
---@param grid mermaid_text.cynefin.Grid
---@param on_right boolean the side of the corner
---@return integer
local function center_arrow_x(grid, on_right)
  return on_right and grid.width - grid.side - 2 or grid.side + 1
end

---Where the title of a corner starts: after an arrow that starts on its top border at the usual place of the title.
---@param domain mermaid_text.cynefin.Domain
---@param x integer of the corner
---@param arrows mermaid_text.cynefin.Arrows
---@param grid mermaid_text.cynefin.Grid
---@return integer|nil at nil for the usual place
local function title_start(domain, x, arrows, grid)
  local place, arrow = CORNERS[domain], arrows.center[domain]
  if place.y == 0 or not arrow or arrow.transition.to ~= "confusion" then
    return nil
  end
  local tail = center_arrow_x(grid, place.x == 1)
  return (tail >= x + 2 and tail <= x + #TITLES[domain] + 3) and tail + 1 or nil
end

---Draw the arrows in the row of confusion: those between two corners above each other, over its whole height, and those
---between confusion and a corner.
---@param canvas mermaid_text.Canvas
---@param arrows mermaid_text.cynefin.Arrows
---@param grid mermaid_text.cynefin.Grid
---@param top integer its first row
---@param center_height integer of the frame of confusion
---@param measure mermaid_text.Measure
local function draw_down(canvas, arrows, grid, top, center_height, measure)
  local bottom = top + grid.middle - 1
  for side, lanes in pairs(arrows.down) do
    local on_right = side == 1
    -- Counted from the side of the drawing.
    local at = 1
    for _, arrow in ipairs(lanes) do
      local x = on_right and grid.width - 1 - at or at
      local up = CORNERS[arrow.transition.to].y == 0
      draw_vertical(canvas, arrow, x, top, bottom, up, on_right and x - 2 or x + 2, on_right, measure)
      at = at + lanes_width({ arrow }) - 1
    end
  end
  local center_top = top + grid.above
  for domain, place in pairs(CORNERS) do
    local arrow = arrows.center[domain]
    if arrow then
      local on_right, below = place.x == 1, place.y == 1
      local x = center_arrow_x(grid, on_right)
      local first, last = top, center_top - 1
      if below then
        first, last = center_top + center_height, bottom
      end
      local up = (arrow.transition.to == "confusion") == below
      draw_vertical(canvas, arrow, x, first, last, up, on_right and x + 2 or x - 2, not on_right, measure)
    end
  end
end

---A transition of the list below the grid.
---@class mermaid_text.cynefin.Listed
---@field from string
---@field to string with a colon when it has a label
---@field lines string[] its label, wrapped; may be empty

---The transitions that are no arrows, as the list shows them.
---@param transitions mermaid_text.cynefin.Transition[]
---@param arrows mermaid_text.cynefin.Arrows
---@param width integer
---@param measure mermaid_text.Measure
---@return mermaid_text.cynefin.Listed[]
---@return integer rows those of the list, with a blank one above
local function list_others(transitions, arrows, width, measure)
  ---@type table<mermaid_text.cynefin.Transition, boolean>
  local drawn = {}
  for _, group in ipairs({ arrows.across[0], arrows.across[1], arrows.down[0], arrows.down[1] }) do
    for _, arrow in ipairs(group) do
      drawn[arrow.transition] = true
    end
  end
  for _, arrow in pairs(arrows.center) do
    drawn[arrow.transition] = true
  end
  local listed, rows = {}, 0
  for _, transition in ipairs(transitions) do
    if not drawn[transition] then
      local from, to = TITLES[transition.from], TITLES[transition.to] .. (transition.label and ":" or "")
      local room = width - #from - #to - LISTED_ARROW - 3
      local lines = transition.label and Text.wrap(transition.label, room, measure) or {}
      listed[#listed + 1] = { from = from, to = to, lines = lines }
      rows = rows + math.max(1, #lines)
    end
  end
  return listed, rows > 0 and rows + 1 or 0
end

---Draw the list of the transitions that are no arrows.
---@param canvas mermaid_text.Canvas
---@param listed mermaid_text.cynefin.Listed[]
---@param y integer
local function draw_list(canvas, listed, y)
  for _, item in ipairs(listed) do
    canvas:text(0, y, item.from, "text")
    local x = #item.from + 1
    canvas:line(x, y, x + LISTED_ARROW - 1, y, "edge")
    canvas:arrow(x + LISTED_ARROW - 1, y, "right")
    x = x + LISTED_ARROW + 1
    canvas:text(x, y, item.to, "text")
    for index, line in ipairs(item.lines) do
      canvas:text(x + #item.to + 1, y + index - 1, line, "text")
    end
    y = y + math.max(1, #item.lines)
  end
end

---Draw a cynefin diagram.
---@param model mermaid_text.Cynefin
---@param measure mermaid_text.Measure
---@param width integer the cells the drawing takes
---@param limits table<string, integer> `rows` and `columns` of the drawing
---@param title? string drawn above it
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(model, measure, width, limits, title)
  width = math.min(width, MAX_WIDTH)
  local needed = 2 * MIN_CORNER + MIN_GAP
  if width < needed then
    return nil, errors.too_large(("too large to draw (the framework needs a width of %d)"):format(needed))
  elseif width > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(width))
  end
  local above = title and Text.wrap({ title }, width, measure) or {}
  local arrows, grid = pick(model.transitions, width, measure)
  local center_width = width - 2 * grid.side
  ---@type table<mermaid_text.cynefin.Domain, string[]>
  local rows = {}
  for domain, items in pairs(model.items) do
    rows[domain] = item_rows(items, domain == "confusion" and center_width or grid.corner, measure)
  end
  set_heights(grid, arrows, rows)
  local listed, list_rows = list_others(model.transitions, arrows, width, measure)
  local grid_rows = 2 * grid.height + grid.middle
  if #above + grid_rows + list_rows > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(#above + grid_rows + list_rows))
  end

  local canvas = require("mermaid_text.canvas").new(measure)
  for index, line in ipairs(above) do
    canvas:text(math.floor((width - measure.width(line)) / 2), index - 1, line, "text")
  end
  -- The first rows of the corners above, of the row of confusion and of the corners below.
  local top = #above
  local middle = top + grid.height
  local tops = { [0] = top, [1] = middle + grid.middle }
  for domain, place in pairs(CORNERS) do
    local x = place.x * (grid.corner + grid.gap)
    local at = title_start(domain, x, arrows, grid)
    draw_domain(canvas, domain, x, tops[place.y], grid.corner, grid.height, rows[domain], at)
  end
  local center_height = 2 + math.max(1, #rows.confusion)
  local title_x = grid.side + math.floor((center_width - #TITLES.confusion - 2) / 2)
  local center_y = middle + grid.above
  draw_domain(canvas, "confusion", grid.side, center_y, center_width, center_height, rows.confusion, title_x)
  for row, group in pairs(arrows.across) do
    draw_across(canvas, group, tops[row], grid, measure)
  end
  draw_down(canvas, arrows, grid, middle, center_height, measure)
  draw_list(canvas, listed, top + grid_rows + 1)
  return canvas
end

return M
