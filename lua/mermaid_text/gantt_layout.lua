---@brief The layout of a gantt chart: a row for each task, with its name and a bar on an axis of dates, which has its ticks
--- and their texts below the bars. The names take a part of the width that the chart is given, wrapped to it, and the axis
--- the rest. The kinds of tasks are told apart by the fills of the bars, and explained in a legend.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Axis = require("mermaid_text.gantt_axis")
local Canvas = require("mermaid_text.canvas")
local Chart = require("mermaid_text.chart")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

-- Where the title and the names of the sections start, and how much further right those of the tasks in a section do.
local LEFT, INDENT = 1, 2
-- The cells between the names and the bars.
local NAME_GAP = 2
-- The most of the width that the names and what is left of them take.
local NAME_PART = 2 / 5
-- The least cells of the axis.
local MIN_AXIS = 10
-- The rows of the axis: its line, and the texts.
local AXIS_ROWS = 2
-- A width over any limit, and still one that every Lua counts with exactly.
local MAX_WIDTH = 2 ^ 31

---The kinds of tasks, in the order of the legend. Of the kinds that a task is, the first one here with the least `rank` is
---the one that shows.
---@type { name: string, tag?: mermaid_text.gantt.Tag, series?: integer, rank: integer }[]
local KINDS = {
  { name = "task", series = 1, rank = 5 },
  { name = "active", tag = "active", series = 2, rank = 3 },
  { name = "critical", tag = "crit", series = 3, rank = 2 },
  { name = "done", tag = "done", series = 4, rank = 4 },
  { name = "milestone", tag = "milestone", rank = 1 },
}

---A row of a chart: the name of a section, or a task.
---@class mermaid_text.gantt.Row
---@field lines string[]
---@field index? integer the number of the task
---@field kind? integer an index in KINDS

---@param task mermaid_text.gantt.Task
---@return integer index in KINDS
local function kind_of(task)
  local found = 1
  for index, kind in ipairs(KINDS) do
    if kind.tag and task.tags[kind.tag] and kind.rank < KINDS[found].rank then
      found = index
    end
  end
  return found
end

---@param lines string[]
---@param measure mermaid_text.Measure
---@return integer
local function widest(lines, measure)
  local width = 0
  for _, line in ipairs(lines) do
    width = math.max(width, measure.width(line))
  end
  return width
end

---The cells of the names, wrapped, and of the axis in a drawing of `width`.
---@param width integer
---@param name_x integer where the names start
---@param natural integer the width of the names on lines of their own
---@return integer name_width
---@return integer axis_width
local function share(width, name_x, natural)
  local name_width = math.min(natural, math.floor(width * NAME_PART) - name_x)
  return name_width, width - name_x - name_width - NAME_GAP
end

---The rows of a chart, with the names wrapped. A section without tasks has none, as in Mermaid.
---@param chart mermaid_text.Gantt
---@param measure mermaid_text.Measure
---@param width integer of the drawing
---@param name_width integer
---@return mermaid_text.gantt.Row[]
---@return integer height
local function place_rows(chart, measure, width, name_width)
  ---@type mermaid_text.gantt.Row[]
  local rows = {}
  local height, index = 0, 0
  ---@param row mermaid_text.gantt.Row
  local function add(row)
    rows[#rows + 1] = row
    height = height + #row.lines
  end
  for _, section in ipairs(chart.sections) do
    if section.name and #section.tasks > 0 then
      add({ lines = Text.wrap(section.name, width - LEFT, measure) })
    end
    for _, task in ipairs(section.tasks) do
      index = index + 1
      add({ lines = Text.wrap(task.name, name_width, measure), index = index, kind = kind_of(task) })
    end
  end
  return rows, height
end

---The kinds of tasks that are in `rows`, for the legend; none when all are plain ones.
---@param rows mermaid_text.gantt.Row[]
---@return integer[] indices in KINDS
local function kinds_in(rows)
  ---@type table<integer, boolean>
  local present = {}
  for _, row in ipairs(rows) do
    if row.kind then
      present[row.kind] = true
    end
  end
  ---@type integer[]
  local kinds = {}
  for index in ipairs(KINDS) do
    if present[index] then
      kinds[#kinds + 1] = index
    end
  end
  return (#kinds > 1 or not present[1]) and kinds or {}
end

---The instants the axis goes from and to: as in Mermaid, from the first start to the last end, or to a start after it.
---@param spans mermaid_text.gantt.Span[]
---@return number first
---@return number last
local function range(spans)
  local first, last = spans[1].start, spans[1].start
  for _, span in ipairs(spans) do
    first = math.min(first, span.start)
    last = math.max(last, span.start, span.finish)
  end
  return first, last
end

---Draw the line of the axis with its ticks, and their texts below. A text starts at its tick, or further left where it
---would go over the edge, and is left out where it would touch the one before.
---@param canvas mermaid_text.Canvas
---@param x integer
---@param y integer
---@param width integer
---@param ticks mermaid_text.gantt.Tick[]
---@param column fun(time: number): integer of an instant, from `x` on
---@param measure mermaid_text.Measure
local function draw_axis(canvas, x, y, width, ticks, column, measure)
  canvas:line(x, y, x + width - 1, y, "edge")
  local free = 0
  for _, tick in ipairs(ticks) do
    local at = x + math.min(column(tick.time), width - 1)
    canvas:connect(at, y, Canvas.DOWN, "edge")
    local text = Text.cut(tick.text, x + width, measure)
    local cells = measure.width(text)
    local text_x = math.min(at, x + width - cells)
    if text_x >= free then
      canvas:text(text_x, y + 1, text, "text")
      free = text_x + cells + 1
    end
  end
end

---Draw a gantt chart.
---@param chart mermaid_text.Gantt
---@param spans mermaid_text.gantt.Span[] when its tasks start and end
---@param measure mermaid_text.Measure
---@param width integer the cells the drawing may take
---@param limits table<string, integer> `rows` and `columns` of the drawing
---@param title? string of the front matter, for a chart without one of its own
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(chart, spans, measure, width, limits, title)
  width = math.min(width, MAX_WIDTH)
  -- A name may have no width at all, such as a zero-width space.
  local name_x, natural = LEFT, 1
  for _, section in ipairs(chart.sections) do
    if section.name and #section.tasks > 0 then
      name_x = LEFT + INDENT
    end
    for _, task in ipairs(section.tasks) do
      natural = math.max(natural, widest(task.name, measure))
    end
  end
  local name_width, axis_width = share(width, name_x, natural)
  if name_width < 1 or axis_width < MIN_AXIS then
    local needed = 0
    repeat
      needed = needed + 1
      name_width, axis_width = share(needed, name_x, natural)
    until name_width >= 1 and axis_width >= MIN_AXIS
    return nil, errors.too_large(("too large to draw (needs a width of %d)"):format(needed))
  elseif width > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(width))
  end
  local heading = chart.title or (title and { title })
  local above = heading and Text.wrap(heading, width - LEFT, measure) or {}
  local rows, height = place_rows(chart, measure, width, name_width)
  local kinds = kinds_in(rows)
  ---@type string[]
  local names = {}
  for index, kind in ipairs(kinds) do
    names[index] = KINDS[kind].name
  end
  local legend = Chart.legend(names, width - LEFT, measure)
  local count = #above + height + AXIS_ROWS + (#kinds > 0 and 1 + legend.rows or 0)
  if count > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(count))
  end
  -- Wrapped names may need less than their part. The axis takes the rest.
  name_width = 0
  for _, row in ipairs(rows) do
    if row.index then
      name_width = math.max(name_width, widest(row.lines, measure))
    end
  end
  local axis_x = name_x + name_width + NAME_GAP
  axis_width = width - axis_x

  local first, last = range(spans)
  ---The column of an instant on the axis: `axis_width`, which is after it, for the last one.
  ---@param time number
  ---@return integer
  local function column(time)
    return last > first and math.floor((time - first) / (last - first) * axis_width + 0.5) or 0
  end

  local canvas = Canvas.new(measure)
  local y = 0
  ---@param x integer
  ---@param lines string[]
  local function write(x, lines)
    for index, line in ipairs(lines) do
      canvas:text(x, y + index - 1, line, "text")
    end
  end
  write(LEFT, above)
  y = #above
  for _, row in ipairs(rows) do
    write(row.index and name_x or LEFT, row.lines)
    local span, kind = spans[row.index], KINDS[row.kind]
    if kind and kind.tag == "milestone" then
      -- One that ends before it starts may have its middle before the axis.
      local middle = math.max(column((span.start + span.finish) / 2), 0)
      canvas:box(axis_x + math.min(middle, axis_width - 1), y, 1, 1, "milestone")
    elseif kind and span.finish >= span.start then
      -- One cell at least, also at the end of the axis. There is no bar for a task that ends before it starts.
      local from = math.min(column(span.start), axis_width - 1)
      canvas:meter(axis_x + from, y, math.max(column(span.drawn_finish) - from, 1), kind.series)
    end
    y = y + #row.lines
  end
  draw_axis(canvas, axis_x, y, axis_width, Axis.ticks(chart, first, last, axis_width, measure), column, measure)
  Chart.draw_legend(canvas, LEFT, y + AXIS_ROWS + 1, legend, function(at_x, at_y, index)
    local series = KINDS[kinds[index]].series
    if series then
      canvas:meter(at_x, at_y, 1, series)
    else
      canvas:box(at_x, at_y, 1, 1, "milestone")
    end
  end)
  return canvas
end

return M
