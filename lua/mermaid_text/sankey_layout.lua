---@brief The layout of a sankey diagram. Bands that branch and join have no faithful shape in text, so it is a list of the
--- flows by source, each with a bar and its value, and below it a table of the nodes with what flows in and out of them. All
--- bars are on one scale: the one of the largest flow takes all the room that the texts leave in the width the diagram is
--- given.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Chart = require("mermaid_text.chart")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

-- Where the title and the names start.
local LEFT = 1
-- The cells of an arrow with a space on both sides.
local ARROW = 5
-- The cells between the targets and the bars, between the longest bar and the values, and before a column of the table.
local BAR_GAP, VALUE_GAP, COLUMN_GAP = 2, 1, 2
-- The least cells of the longest bar, and the part of the room for names and bars that is kept for it.
local MIN_BAR, BAR_PART = 4, 4
-- The least cells of a column of longer names.
local MIN_NAME = 3
-- The headers of the table.
local TOTALS, IN, OUT = "Totals", "in", "out"
-- The most decimals of a number.
local MAX_DECIMALS = 3
-- A number that is shown as less than the smallest one. LuaJIT writes wrong digits for some that are far smaller.
local LITTLE = 1e-9
-- From here on `Chart.number()` shows a number with an exponent.
local LARGE = 1e15
-- A width over any limit, and still one that every Lua counts with exactly.
local MAX_WIDTH = 2 ^ 31

---The decimals that all numbers of the diagram are shown with: those of the value that has the most. With as many, the totals
---are the sums of the values as they are shown.
---@param chart mermaid_text.Sankey
---@return integer
local function decimals_of(chart)
  local decimals = 0
  for _, group in ipairs(chart.groups) do
    for _, flow in ipairs(group.flows) do
      while decimals < MAX_DECIMALS and tonumber(("%." .. decimals .. "f"):format(flow.value)) ~= flow.value do
        decimals = decimals + 1
      end
    end
  end
  return decimals
end

---`value` as it is shown.
---@param value number
---@param decimals integer
---@return string
local function show(value, decimals)
  value = value > 0 and math.max(value, LITTLE) or value
  local text = Chart.number(value, math.max(decimals, 1))
  if value >= LARGE or text:find("<", 1, true) then
    return text
  end
  return ("%." .. decimals .. "f"):format(value)
end

---The cells of the widest of the labels of `nodes`.
---@param nodes mermaid_text.sankey.Node[]
---@param measure mermaid_text.Measure
---@return integer
local function widest(nodes, measure)
  local cells = 0
  for _, node in ipairs(nodes) do
    cells = math.max(cells, measure.width(node.label))
  end
  return cells
end

---Share `room` between the names of the sources, those of the targets, and the bars.
---@param room integer in cells
---@param sources integer the cells of the widest name of a source
---@param targets integer the same of a target
---@return integer|nil source_width nil when there is too little room
---@return integer target_width
---@return integer bar_width
local function share(room, sources, targets)
  local names = room - math.max(math.floor(room / BAR_PART), MIN_BAR)
  if names < math.min(sources, MIN_NAME) + math.min(targets, MIN_NAME) then
    return nil, 0, 0
  end
  -- A column that needs less than half of it leaves the rest to the other one.
  local source_width = math.min(sources, math.max(math.floor(names / 2), names - targets))
  local target_width = math.min(targets, names - source_width)
  return source_width, target_width, room - source_width - target_width
end

---Draw a sankey diagram.
---@param chart mermaid_text.Sankey
---@param measure mermaid_text.Measure
---@param width integer the cells the drawing may take
---@param limits table<string, integer> `rows` and `columns` of the drawing
---@param title? string drawn above it
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(chart, measure, width, limits, title)
  width = math.min(width, MAX_WIDTH)
  local decimals = decimals_of(chart)
  ---@type mermaid_text.sankey.Node[], mermaid_text.sankey.Node[]
  local sources, targets = {}, {}
  local largest, value_width = 0, 0
  for index, group in ipairs(chart.groups) do
    sources[index] = group.source
    for _, flow in ipairs(group.flows) do
      targets[#targets + 1] = flow.target
      largest = math.max(largest, flow.value)
      value_width = math.max(value_width, #show(flow.value, decimals))
    end
  end
  local in_width, out_width = #IN, #OUT
  for _, node in ipairs(chart.nodes) do
    in_width = math.max(in_width, #show(node.inflow, decimals))
    out_width = math.max(out_width, #show(node.outflow, decimals))
  end

  local source_cells, target_cells = widest(sources, measure), widest(targets, measure)
  local fixed = LEFT + ARROW + BAR_GAP + VALUE_GAP + value_width
  local source_width, target_width, bar_width = share(width - fixed, source_cells, target_cells)
  local table_fixed = LEFT + COLUMN_GAP + in_width + COLUMN_GAP + out_width
  if not source_width or width < table_fixed + #TOTALS then
    local needed = math.max(width, table_fixed + #TOTALS)
    while not share(needed - fixed, source_cells, target_cells) do
      needed = needed + 1
    end
    return nil, errors.too_large(("too large to draw (needs a width of %d)"):format(needed))
  elseif width > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(width))
  end
  local above = title and Text.wrap({ title }, width - LEFT, measure) or {}
  -- With the line below the flows and the headers of the table.
  local rows = #above + chart.flows + 2 + #chart.nodes
  if rows > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(rows))
  end

  local canvas = require("mermaid_text.canvas").new(measure)
  ---@param right integer the x after its end
  ---@param y integer
  ---@param text string
  local function text_until(right, y, text)
    canvas:text(right - #text, y, text, "text")
  end
  for index, line in ipairs(above) do
    canvas:text(LEFT, index - 1, line, "text")
  end

  local arrow_x = LEFT + source_width + 1
  local target_x = LEFT + source_width + ARROW
  local bar_x = target_x + target_width + BAR_GAP
  local y = #above
  for _, group in ipairs(chart.groups) do
    canvas:text(LEFT, y, Text.cut(group.source.label, source_width, measure), "text")
    for _, flow in ipairs(group.flows) do
      canvas:line(arrow_x, y, arrow_x + ARROW - 3, y, "edge")
      canvas:arrow(arrow_x + ARROW - 3, y, "right")
      canvas:text(target_x, y, Text.cut(flow.target.label, target_width, measure), "text")
      canvas:meter(bar_x, y, largest > 0 and flow.value / largest * bar_width or 0)
      text_until(width, y, show(flow.value, decimals))
      y = y + 1
    end
  end

  canvas:line(LEFT, y, width - 1, y, "edge")
  local name_width = math.min(math.max(widest(chart.nodes, measure), #TOTALS), width - table_fixed)
  local in_end = LEFT + name_width + COLUMN_GAP + in_width
  local out_end = in_end + COLUMN_GAP + out_width
  canvas:text(LEFT, y + 1, TOTALS, "text")
  text_until(in_end, y + 1, IN)
  text_until(out_end, y + 1, OUT)
  for index, node in ipairs(chart.nodes) do
    local row = y + 1 + index
    canvas:text(LEFT, row, Text.cut(node.label, name_width, measure), "text")
    text_until(in_end, row, show(node.inflow, decimals))
    text_until(out_end, row, show(node.outflow, decimals))
  end
  return canvas
end

return M
