---@brief The layout of a radar chart. Axes around a point have no faithful shape in text, so it is a list of the axes, each
--- with a bar and a value for every curve. All bars are on one scale, from `min` to `max` of the chart, whose end takes all
--- the room that the texts leave in the width the chart is given. A legend tells the curves apart.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Chart = require("mermaid_text.chart")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

-- Where the title and the labels start.
local LEFT = 1
-- The cells between the labels and the bars, between the longest bar and the values, and between the title and the legend.
local LABEL_GAP, VALUE_GAP, TITLE_GAP = 2, 1, 3
-- The least cells of a bar as long as the scale.
local MIN_BAR = 4
-- The labels take at most one of so many parts of the width.
local LABEL_PART = 3
-- A width over any limit, and still one that every Lua counts with exactly.
local MAX_WIDTH = 2 ^ 31

---The cells of the widest of `lines`.
---@param lines string[]
---@param measure mermaid_text.Measure
---@return integer
local function widest(lines, measure)
  local cells = 0
  for _, line in ipairs(lines) do
    cells = math.max(cells, measure.width(line))
  end
  return cells
end

---The part of the scale up to `value`. A scale without a range has none.
---@param value number
---@param min number
---@param max number
---@return number share from 0 to 1
local function share_of(value, min, max)
  if value <= min or max <= min then
    return 0
  end
  return math.min((value - min) / (max - min), 1)
end

---Draw a radar chart.
---@param chart mermaid_text.Radar
---@param measure mermaid_text.Measure
---@param width integer the cells the drawing may take
---@param limits table<string, integer> `rows` and `columns` of the drawing
---@param title? string drawn above it
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(chart, measure, width, limits, title)
  width = math.min(width, MAX_WIDTH)
  local largest, value_width = 0, 0
  ---@type string[]
  local names = {}
  for index, curve in ipairs(chart.curves) do
    names[index] = curve.label
    for _, value in ipairs(curve.values) do
      largest = math.max(largest, value)
      value_width = math.max(value_width, #Chart.number(value))
    end
  end

  local label_width = widest(chart.axes, measure)
  local fixed = LEFT + LABEL_GAP + VALUE_GAP + value_width
  -- The cells of the labels and of the longest bar in a drawing of `columns`.
  ---@param columns integer
  ---@return integer labels
  ---@return integer bar
  local function share(columns)
    local labels = math.min(label_width, math.floor(columns / LABEL_PART))
    return labels, columns - fixed - labels
  end
  local room, bar_width = share(width)
  if bar_width < MIN_BAR then
    local needed = width
    repeat
      needed = needed + 1
    until select(2, share(needed)) >= MIN_BAR
    return nil, errors.too_large(("too large to draw (needs a width of %d)"):format(needed))
  elseif width > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(width))
  end

  local above = title and Text.wrap({ title }, width - LEFT, measure) or {}
  local legend = Chart.legend(#names > 1 and names or {}, width - LEFT, measure)
  -- Beside the title when there is room, and below it otherwise.
  local beside = #above == 1
    and legend.rows == 1
    and LEFT + measure.width(above[1]) + TITLE_GAP + legend.columns <= width
  local count = #above + (beside and 0 or legend.rows)
  local top = count
  ---@type string[][]
  local labels = {}
  label_width = 0
  for index, label in ipairs(chart.axes) do
    labels[index] = Text.wrap({ label }, math.max(room, 1), measure)
    label_width = math.max(label_width, widest(labels[index], measure))
    count = count + math.max(#labels[index], #names)
  end
  if count > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(count))
  end
  -- Wrapped labels may need less than their part. The bars take the rest.
  bar_width = width - fixed - label_width

  local canvas = require("mermaid_text.canvas").new(measure)
  for index, line in ipairs(above) do
    canvas:text(LEFT, index - 1, line, "text")
  end
  Chart.draw_legend(canvas, beside and width - legend.columns or LEFT, beside and 0 or #above, legend)
  local bar_x = LEFT + label_width + LABEL_GAP
  local max, y = chart.max or largest, top
  for index, lines in ipairs(labels) do
    for row, line in ipairs(lines) do
      canvas:text(LEFT, y + row - 1, line, "text")
    end
    for series, curve in ipairs(chart.curves) do
      local value = curve.values[index]
      canvas:meter(bar_x, y + series - 1, share_of(value, chart.min, max) * bar_width, series)
      local text = Chart.number(value)
      canvas:text(width - #text, y + series - 1, text, "text")
    end
    y = y + math.max(#lines, #names)
  end
  return canvas
end

return M
