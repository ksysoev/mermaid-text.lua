---@brief The layout of a pie chart. A circle has no faithful shape in text, so it is a table with a row for each slice: its
--- label, a bar, its percentage and, with `showData`, its value. The bar of the largest slice takes all the room that the
--- texts leave in the width the chart is given, and the others are in proportion to it.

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
-- The cells between the labels and the bars, between the longest bar and the percentages, and before the values.
local LABEL_GAP, PERCENT_GAP, VALUE_GAP = 2, 1, 2
-- The least cells of the longest bar.
local MIN_BAR = 4
-- The labels take at most one of so many parts of the width.
local LABEL_PART = 3
-- A width over any limit, and still one that every Lua counts with exactly.
local MAX_WIDTH = 2 ^ 31

---A slice as it is drawn.
---@class mermaid_text.pie.Row
---@field label string
---@field length number of its bar, as a part of the longest one
---@field percent string
---@field value string

---The rows of a chart, with their labels whole.
---@param slices mermaid_text.pie.Slice[]
---@return mermaid_text.pie.Row[]
local function place(slices)
  local largest = 0
  for _, slice in ipairs(slices) do
    largest = math.max(largest, slice.value)
  end
  -- Of the lengths rather than the values, whose sum may be too large for a number.
  local sum = 0
  for _, slice in ipairs(slices) do
    sum = sum + slice.value / largest
  end
  ---@type mermaid_text.pie.Row[]
  local rows = {}
  for index, slice in ipairs(slices) do
    local length = slice.value / largest
    rows[index] = {
      label = slice.label,
      length = length,
      percent = Chart.percent(length / sum),
      value = Chart.number(slice.value),
    }
  end
  return rows
end

---Draw a pie chart.
---@param pie mermaid_text.Pie
---@param measure mermaid_text.Measure
---@param width integer the cells the drawing may take
---@param limits table<string, integer> `rows` and `columns` of the drawing
---@param title? string drawn above it
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(pie, measure, width, limits, title)
  width = math.min(width, MAX_WIDTH)
  local rows = place(pie.slices)
  local widest, percent_width, value_width = 0, 0, 0
  for _, row in ipairs(rows) do
    widest = math.max(widest, measure.width(row.label))
    percent_width = math.max(percent_width, #row.percent)
    value_width = math.max(value_width, #row.value)
  end
  local fixed = LEFT + LABEL_GAP + PERCENT_GAP + percent_width + (pie.show_data and VALUE_GAP + value_width or 0)
  -- The cells of the labels and of the longest bar in a drawing of `columns`.
  ---@param columns integer
  ---@return integer label_width
  ---@return integer bar_width
  local function share(columns)
    local label_width = math.min(widest, math.floor(columns / LABEL_PART))
    return label_width, columns - fixed - label_width
  end
  local label_width, bar_width = share(width)
  if bar_width < MIN_BAR then
    local needed = width
    repeat
      needed = needed + 1
    until select(2, share(needed)) >= MIN_BAR
    return nil, errors.too_large(("too large to draw (needs a width of %d)"):format(needed))
  end
  local above = title and Text.wrap({ title }, width - LEFT, measure) or {}
  if width > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(width))
  elseif #above + #rows > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(#above + #rows))
  end

  local canvas = require("mermaid_text.canvas").new(measure)
  for index, line in ipairs(above) do
    canvas:text(LEFT, index - 1, line, "text")
  end
  local bar_x = LEFT + label_width + LABEL_GAP
  -- Where the percentages and the values end.
  local percent_end = bar_x + bar_width + PERCENT_GAP + percent_width
  local value_end = percent_end + VALUE_GAP + value_width
  for index, row in ipairs(rows) do
    local y = #above + index - 1
    canvas:text(LEFT, y, Text.cut(row.label, label_width, measure), "text")
    canvas:meter(bar_x, y, row.length * bar_width)
    canvas:text(percent_end - #row.percent, y, row.percent, "text")
    if pie.show_data then
      canvas:text(value_end - #row.value, y, row.value, "text")
    end
  end
  return canvas
end

return M
