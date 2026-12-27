---@brief The layout of an XY chart: bars and lines between two axes, on a grid of cells that fits in the width the chart is
--- given. A vertical chart has the categories side by side and the values up, a horizontal one the categories below each
--- other and the values to the right. Both are laid out the same way: `across` counts the cells along the axis of the
--- categories, `along` those along the axis of the values, both from 0 where the axes meet.
---
--- The place of a value is a level: how many cells it is from there, with a fraction. A bar ends at its level, exact to an
--- eighth of a cell, and a point is in the cell where a bar of its value would end. The tick of a value is in the cell that
--- its level is the end of.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Canvas = require("mermaid_text.canvas")
local Chart = require("mermaid_text.chart")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

-- Where the titles and the longest label on the left start.
local LEFT = 1
-- The least cells of a category: a label of two and a space. A number needs no label of its own.
local MIN_CATEGORY, MIN_NUMBER = 3, 2
-- The space between two categories is at least one cell, and one of so many parts of them.
local GAP_PART = 4
-- The least columns of the plot of a horizontal chart.
local MIN_PLOT = 8
-- The categories of a horizontal chart take at most one of so many parts of the width.
local LABEL_PART = 3
-- The rows and the columns a tick of the axis of the values needs at least.
local TICK_ROWS, TICK_COLUMNS = 2, 4
-- The least difference between the ends of a range, as a part of the larger one: closer ones differ by rounding only.
local MIN_RANGE = 1e-12
-- No horizontal chart needs a width of more: the numbers below it and a third of the width for the labels are far less.
local MOST_NEEDED = 1000
-- A width over any limit, and still one that every Lua counts with exactly.
local MAX_WIDTH = 2 ^ 31

---How values become levels.
---@class mermaid_text.xychart.Scale
---@field sign integer -1 for a range from its larger end to the smaller one, whose values are counted negative; 1 otherwise
---@field low number the ends of the range, by that sign
---@field high number
---@field cells integer along the axis
---@field base integer the level where bars start
---@field unit? number the cells of a value of 1, when bars start at 0; nil when the range takes all the cells

---The columns of a vertical chart that a category takes, or the rows of a horizontal one.
---@class mermaid_text.xychart.Slots
---@field count integer
---@field size integer the cells of each
---@field bars integer how many bars are in one
---@field bar integer the cells across of a bar
---@field offset integer the cells before the first bar
---@field center integer the cell with the points and the label

---A label on an axis, with the cell it belongs to.
---@class mermaid_text.xychart.Tick
---@field at integer
---@field label string

---The range of the axis of the values: the one the source gives, or that of the values that are drawn. With bars this one
---has 0 in it, or the smallest one would have no length.
---@param chart mermaid_text.XyChart
---@param count integer the values drawn of a series
---@param has_bars boolean
---@return number from
---@return number to not equal to `from`
local function range_of(chart, count, has_bars)
  local from, to = chart.y.from, chart.y.to
  if not from or not to then
    from, to = has_bars and 0 or math.huge, has_bars and 0 or -math.huge
    for _, series in ipairs(chart.series) do
      for index = 1, math.min(#series.values, count) do
        from, to = math.min(from, series.values[index]), math.max(to, series.values[index])
      end
    end
  end
  if math.abs(to - from) > math.max(math.abs(from), math.abs(to)) * MIN_RANGE then
    return from, to
  elseif from == 0 then
    return 0, 1
  end
  -- One value alone is in the middle.
  return from - math.abs(from) / 2, to + math.abs(to) / 2
end

---Fit a range on an axis of `cells`. As in Mermaid, bars start at 0 when the range goes below it, and at the end of the
---axis otherwise. As a cell can have only one end of a bar in it, 0 is then between two cells, and one of the ends of the
---range may be a little before the end of the axis.
---@param from number
---@param to number not equal to `from`
---@param cells integer at least 2
---@param has_bars boolean
---@return mermaid_text.xychart.Scale
local function fit(from, to, cells, has_bars)
  local sign = from > to and -1 or 1
  ---@type mermaid_text.xychart.Scale
  local scale = { sign = sign, low = from * sign, high = to * sign, cells = cells, base = 0 }
  if not has_bars or math.min(from, to) >= 0 or math.max(from, to) < 0 then
    return scale
  end
  for base = 0, cells do
    local below = scale.low < 0 and base / -scale.low or math.huge
    local above = scale.high > 0 and (cells - base) / scale.high or math.huge
    local unit = math.min(below, above)
    if unit > (scale.unit or 0) then
      scale.base, scale.unit = base, unit
    end
  end
  return scale
end

---The level of `value`, one outside the range at its nearest end.
---@param scale mermaid_text.xychart.Scale
---@param value number
---@return number
local function level_of(scale, value)
  value = math.max(math.min(value * scale.sign, scale.high), scale.low)
  if scale.unit then
    return scale.base + value * scale.unit
  end
  -- Of halves, as the difference may be too large for a number.
  return (value / 2 - scale.low / 2) / (scale.high / 2 - scale.low / 2) * scale.cells
end

---The cell whose end is the nearest to `level` from there on; -1, the cell of the axis, for a level of 0.
---@param level number
---@return integer
local function cell_of(level)
  return math.ceil(math.floor(level * 8 + 0.5) / 8) - 1
end

---The cell of a point: the one that a bar of its value ends in.
---@param scale mermaid_text.xychart.Scale
---@param value number
---@return integer
local function point_cell(scale, value)
  local length = level_of(scale, value) - scale.base
  -- As the meter of the canvas counts them.
  local cells = math.max(cell_of(math.abs(length)) + 1, 1)
  if length < 0 then
    return scale.base - cells
  end
  return length > 0 and scale.base + cells - 1 or math.max(scale.base - 1, 0)
end

---@param scale mermaid_text.xychart.Scale
---@param count integer about how many
---@return mermaid_text.xychart.Tick[]
local function value_ticks(scale, count)
  local values, step = Chart.ticks(scale.low, scale.high, count)
  ---@type mermaid_text.xychart.Tick[]
  local ticks = {}
  for index, value in ipairs(values) do
    ticks[index] =
      { at = cell_of(level_of(scale, value * scale.sign)), label = Chart.tick_label(value * scale.sign, step) }
  end
  return ticks
end

---Share the cells of a slot between its bars and the space to the next one.
---@param count integer
---@param size integer the cells, at least `bars` and `gap`
---@param bars integer
---@param gap integer the least cells of the space
---@return mermaid_text.xychart.Slots
local function slots_of(count, size, bars, gap)
  ---@type mermaid_text.xychart.Slots
  local slots = { count = count, size = size, bars = bars, bar = 0, offset = 0, center = math.floor(size / 2) }
  if bars > 0 then
    slots.bar = math.floor((size - gap) / bars)
    slots.offset = math.ceil((size - bars * slots.bar) / 2)
    slots.center = slots.offset + math.floor((bars * slots.bar - 1) / 2)
  end
  return slots
end

---The labels of the slots: the categories, or the numbers of the x axis.
---@param chart mermaid_text.XyChart
---@param count integer
---@return string[]
local function slot_labels(chart, count)
  if chart.x.categories then
    return chart.x.categories
  end
  -- As in Mermaid, the first series numbers the axis, and the others go over the same range.
  local from, to = chart.x.from or 1, chart.x.to or #chart.series[1].values
  local step = count > 1 and to / (count - 1) - from / (count - 1) or 0
  -- The numbers have the decimals of both ends too, which may be no multiples of the step.
  local shown_step = math.abs(step)
  for _, value in ipairs({ from, to }) do
    local decimals = Chart.exact(value):match("%.(%d+)$") or ""
    shown_step = math.min(shown_step, 2 * 10 ^ -#decimals)
  end
  ---@type string[]
  local labels = {}
  for index = 1, count do
    -- The same number in every slot when the range has only one.
    labels[index] = step == 0 and Chart.exact(from) or Chart.tick_label(from + (index - 1) * step, shown_step)
  end
  return labels
end

---Place the labels of `ticks` below the cells they belong to, centered there.
---@param ticks mermaid_text.xychart.Tick[] from left to right
---@param plot_x integer
---@param width integer that they are kept in
---@param measure mermaid_text.Measure
---@return integer[]|nil starts nil when two would touch
local function place_labels(ticks, plot_x, width, measure)
  ---@type integer[]
  local starts = {}
  local free = 0
  for index, tick in ipairs(ticks) do
    local cells = measure.width(tick.label)
    local start = plot_x + tick.at - math.floor((cells - 1) / 2)
    start = math.max(math.min(start, width - cells), 0)
    if start < free then
      return nil
    end
    starts[index], free = start, start + cells + 1
  end
  return starts
end

---The ticks of the slots of a vertical chart, with the place of their labels. A category has its label cut to its columns;
---of the numbers, only as many have one as have room.
---@param chart mermaid_text.XyChart
---@param slots mermaid_text.xychart.Slots
---@param labels string[]
---@param plot_x integer
---@param width integer
---@param measure mermaid_text.Measure
---@return mermaid_text.xychart.Tick[]
---@return integer[] starts
local function slot_ticks(chart, slots, labels, plot_x, width, measure)
  local stride = 0
  while true do
    stride = stride + 1
    ---@type mermaid_text.xychart.Tick[]
    local ticks = {}
    for index = 1, slots.count, stride do
      local label = Text.cut(labels[index], chart.x.categories and slots.size - 1 or width, measure)
      ticks[#ticks + 1] = { at = (index - 1) * slots.size + slots.center, label = label }
    end
    local starts = place_labels(ticks, plot_x, width, measure)
    if starts then
      return ticks, starts
    end
  end
end

---The ticks below a horizontal chart: as many as have room, and none when it is not enough for the two that a scale needs.
---@param scale mermaid_text.xychart.Scale
---@param plot_x integer
---@param width integer
---@param measure mermaid_text.Measure
---@return mermaid_text.xychart.Tick[]
---@return integer[] starts
local function bottom_ticks(scale, plot_x, width, measure)
  for count = math.floor(scale.cells / TICK_COLUMNS), 1, -1 do
    local ticks = value_ticks(scale, count)
    local starts = place_labels(ticks, plot_x, width, measure)
    if starts and #ticks > 1 then
      return ticks, starts
    end
  end
  return {}, {}
end

---The series that the legend names: those with a name, and of several bars or lines without one all, by their number.
---@param chart mermaid_text.XyChart
---@return string[] names
---@return { kind: "bar"|"line", number: integer }[] marks of the names: which one of its kind each is
local function legend_of(chart)
  local totals = { bar = 0, line = 0 }
  for _, series in ipairs(chart.series) do
    totals[series.kind] = totals[series.kind] + 1
  end
  local numbers = { bar = 0, line = 0 }
  ---@type string[], { kind: "bar"|"line", number: integer }[]
  local names, marks = {}, {}
  for _, series in ipairs(chart.series) do
    local kind = series.kind
    numbers[kind] = numbers[kind] + 1
    if series.name ~= "" or totals[kind] > 1 then
      names[#names + 1] = series.name ~= "" and series.name or ("%s %d"):format(kind, numbers[kind])
      marks[#marks + 1] = { kind = kind, number = numbers[kind] }
    end
  end
  return names, marks
end

---The bars and lines being drawn.
---@class mermaid_text.xychart.Plot
---@field canvas mermaid_text.Canvas
---@field scale mermaid_text.xychart.Scale
---@field slots mermaid_text.xychart.Slots
---@field place fun(across: integer, along: integer): integer, integer the cell of the canvas
---@field ends table<integer, table<integer, boolean>> the cells where a bar ends, by `across` and `along`

---Draw the bars of a series.
---@param plot mermaid_text.xychart.Plot
---@param values number[]
---@param number integer of the series among those with bars
---@param horizontal boolean
local function draw_bars(plot, values, number, horizontal)
  local slots, base = plot.slots, plot.scale.base
  for index = 1, math.min(#values, slots.count) do
    local length = level_of(plot.scale, values[index]) - base
    local forward = length > 0
    local direction = horizontal and (forward and "right" or "left") or (forward and "up" or "down")
    local first = (index - 1) * slots.size + slots.offset + (number - 1) * slots.bar
    for across = first, first + slots.bar - 1 do
      local x, y = plot.place(across, forward and base or base - 1)
      local cells = plot.canvas:meter(x, y, math.abs(length), number, direction)
      plot.ends[across] = plot.ends[across] or {}
      plot.ends[across][forward and base + cells - 1 or base - cells] = cells > 0
    end
  end
end

---The cells of the points of a line. One with another number of values than there are slots goes over all of them.
---@param plot mermaid_text.xychart.Plot
---@param values number[]
---@param categories boolean
---@return { across: integer, along: integer }[]
local function points_of(plot, values, categories)
  local slots = plot.slots
  ---@type { across: integer, along: integer }[]
  local points = {}
  for index = 1, math.min(#values, slots.count) do
    local across = (index - 1) * slots.size
    if not categories and #values > 1 then
      across = math.floor((index - 1) * (slots.count - 1) * slots.size / (#values - 1) + 0.5)
    end
    points[index] = { across = across + slots.center, along = point_cell(plot.scale, values[index]) }
  end
  return points
end

---Where the line between two points turns: in the space between two bars when there is one, beside where the other lines do.
---@param slots mermaid_text.xychart.Slots
---@param from integer the cells across of the two points, at least two apart
---@param to integer
---@param number integer of the line
---@param lines integer how many there are
---@return integer
local function turn_of(slots, from, to, number, lines)
  local first, last = from + 1, to - 1
  if slots.bars > 0 then
    local taken = slots.bars * slots.bar
    first = math.floor(from / slots.size) * slots.size + slots.offset + taken
    last = first + slots.size - taken - 1
  end
  return first + math.floor((last - first + 1) * (2 * number - 1) / (2 * lines))
end

---Draw the line that joins the points of a series. It goes over the bars, but for the cells where they end, which tell their
---length.
---@param plot mermaid_text.xychart.Plot
---@param points { across: integer, along: integer }[]
---@param number integer of the series among the lines
---@param lines integer how many there are
local function draw_line(plot, points, number, lines)
  local canvas = plot.canvas
  ---@param from_across integer
  ---@param from_along integer
  ---@param to_across integer
  ---@param to_along integer
  local function stroke(from_across, from_along, to_across, to_along)
    for across = from_across, to_across do
      local ends = plot.ends[across] or {}
      for along = math.min(from_along, to_along), math.max(from_along, to_along) do
        if not ends[along] then
          canvas:uncover(plot.place(across, along))
        end
      end
    end
    local x1, y1 = plot.place(from_across, from_along)
    local x2, y2 = plot.place(to_across, to_along)
    canvas:line(x1, y1, x2, y2, "edge", number)
  end
  for index = 1, #points - 1 do
    local from, to = points[index], points[index + 1]
    local turn = turn_of(plot.slots, from.across, to.across, number, lines)
    stroke(from.across, from.along, turn, from.along)
    stroke(turn, from.along, turn, to.along)
    stroke(turn, to.along, to.across, to.along)
    canvas:round(plot.place(turn, from.along))
    canvas:round(plot.place(turn, to.along))
  end
end

---Draw all the series: the bars, the lines over them, and the points over both.
---@param plot mermaid_text.xychart.Plot
---@param chart mermaid_text.XyChart
local function draw_series(plot, chart)
  ---@type { across: integer, along: integer }[][]
  local lines = {}
  local bars = 0
  for _, series in ipairs(chart.series) do
    if series.kind == "bar" then
      bars = bars + 1
      draw_bars(plot, series.values, bars, chart.horizontal)
    else
      lines[#lines + 1] = points_of(plot, series.values, chart.x.categories ~= nil)
    end
  end
  for number, points in ipairs(lines) do
    draw_line(plot, points, number, #lines)
  end
  for number, points in ipairs(lines) do
    for _, point in ipairs(points) do
      local x, y = plot.place(point.across, point.along)
      plot.canvas:point(x, y, number)
    end
  end
end

---@param value integer
---@param what string
---@return mermaid_text.Error
local function too_large(value, what)
  return errors.too_large(("too large to draw (%d %s)"):format(value, what))
end

---@param width integer
---@return mermaid_text.Error
local function too_narrow(width)
  return errors.too_large(("too large to draw (needs a width of %d)"):format(width))
end

---Draw an XY chart.
---@param chart mermaid_text.XyChart
---@param measure mermaid_text.Measure
---@param width integer the cells the drawing may take
---@param limits table<string, integer> `rows` and `columns` of the drawing, and `height`, the rows of a vertical plot
---@param title? string drawn above it
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(chart, measure, width, limits, title)
  width = math.min(width, MAX_WIDTH)
  local horizontal, categories = chart.horizontal, chart.x.categories
  if width > limits.columns then
    return nil, too_large(width, "columns")
  end
  local bars, longest = 0, 0
  for _, series in ipairs(chart.series) do
    bars = bars + (series.kind == "bar" and 1 or 0)
    longest = math.max(longest, #series.values)
  end
  -- A line turns between two categories, in a cell of its own where there is room.
  local turns = math.max(#chart.series - bars, 1)
  local count = categories and #categories or longest
  local labels = slot_labels(chart, count)
  local from, to = range_of(chart, count, bars > 0)
  local least_slot = math.max(bars + 1, categories and MIN_CATEGORY or MIN_NUMBER)

  -- The plot, and the labels on its left.
  ---@type mermaid_text.xychart.Tick[]
  local side = {}
  ---@type mermaid_text.xychart.Tick[], integer[]
  local bottom, starts
  local plot_x, plot_columns, plot_rows, slots, scale
  if horizontal then
    slots = slots_of(count, math.max(bars, 1) + turns, bars, turns)
    plot_rows = count * slots.size
    local widest = 0
    for _, label in ipairs(labels) do
      widest = math.max(widest, measure.width(label))
    end
    ---Fit the plot in a drawing of `columns`, with the labels, a space and the axis before it.
    ---@param columns integer
    ---@return boolean fits
    local function fit_plot(columns)
      -- A number that is cut would be another one.
      local label = categories and math.min(widest, math.floor(columns / LABEL_PART)) or widest
      plot_x = LEFT + label + 2
      plot_columns = columns - plot_x
      if plot_columns < MIN_PLOT then
        return false
      end
      scale = fit(from, to, plot_columns, bars > 0)
      bottom, starts = bottom_ticks(scale, plot_x, columns, measure)
      return #bottom > 0
    end
    if not fit_plot(width) then
      local needed = width
      repeat
        needed = needed + 1
      until fit_plot(needed) or needed >= MOST_NEEDED
      return nil, too_narrow(needed)
    end
  else
    plot_rows = math.max(limits.height, 2)
    scale = fit(from, to, plot_rows, bars > 0)
    side = value_ticks(scale, math.floor(plot_rows / TICK_ROWS))
    plot_x = LEFT + 2
    for _, tick in ipairs(side) do
      plot_x = math.max(plot_x, LEFT + measure.width(tick.label) + 2)
    end
    local size = math.floor((width - plot_x) / count)
    if size < least_slot then
      return nil, too_narrow(plot_x + count * least_slot)
    end
    local gap = math.max(math.floor(size / GAP_PART), math.min(turns, math.floor(size / 2)))
    slots = slots_of(count, size, bars, math.min(gap, size - bars))
    plot_columns = count * size
  end

  -- What is above and below it.
  local above = title and Text.wrap({ title }, width - LEFT, measure) or {}
  local side_title = horizontal and chart.x.title or chart.y.title
  for _, line in ipairs(side_title ~= "" and Text.wrap({ side_title }, width - LEFT, measure) or {}) do
    above[#above + 1] = line
  end
  local bottom_title = horizontal and chart.y.title or chart.x.title
  local below = bottom_title ~= "" and Text.wrap({ bottom_title }, width - LEFT, measure) or {}
  local names, marks = legend_of(chart)
  local legend = Chart.legend(names, width - LEFT, measure)
  local rows = #above + plot_rows + 2 + #below + legend.rows
  if rows > limits.rows then
    return nil, too_large(rows, "rows")
  end

  if horizontal then
    for index, label in ipairs(labels) do
      local at = (index - 1) * slots.size + slots.center
      side[index] = { at = at, label = Text.cut(label, plot_x - LEFT - 2, measure) }
    end
  else
    bottom, starts = slot_ticks(chart, slots, labels, plot_x, width, measure)
  end

  local canvas = Canvas.new(measure)
  local plot_y = #above
  local axis_x, axis_y = plot_x - 1, plot_y + plot_rows
  for index, line in ipairs(above) do
    canvas:text(LEFT, index - 1, line, "text")
  end
  canvas:line(axis_x, plot_y, axis_x, axis_y, "edge")
  canvas:line(axis_x, axis_y, axis_x + plot_columns, axis_y, "edge")
  for _, tick in ipairs(side) do
    local y = horizontal and plot_y + tick.at or axis_y - 1 - tick.at
    canvas:text(axis_x - 1 - measure.width(tick.label), y, tick.label, "text")
    canvas:connect(axis_x, y, Canvas.LEFT, "edge")
  end
  for index, tick in ipairs(bottom) do
    canvas:connect(plot_x + tick.at, axis_y, Canvas.DOWN, "edge")
    canvas:text(starts[index], axis_y + 1, tick.label, "text")
  end
  for index, line in ipairs(below) do
    local cells = measure.width(line)
    local x = plot_x + math.floor((plot_columns - cells) / 2)
    canvas:text(math.max(math.min(x, width - cells), LEFT), axis_y + 1 + index, line, "text")
  end
  draw_series({
    canvas = canvas,
    scale = scale,
    slots = slots,
    place = function(across, along)
      if horizontal then
        return plot_x + along, plot_y + across
      end
      return plot_x + across, axis_y - 1 - along
    end,
    ends = {},
  }, chart)
  Chart.draw_legend(canvas, LEFT, axis_y + 2 + #below, legend, function(x, y, index)
    local mark = marks[index]
    if mark.kind == "bar" then
      canvas:meter(x, y, 1, mark.number)
    else
      canvas:point(x, y, mark.number)
    end
  end)
  return canvas
end

return M
