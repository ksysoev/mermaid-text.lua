---@brief What the chart types share: numbers and percentages as they are shown, and the legend, which tells the fills of
--- the series apart. The bars themselves are drawn by the canvas (`Canvas:meter()` of lua/mermaid_text/canvas.lua), by the
--- number of their series.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Text = require("mermaid_text.text")

local M = {}

-- The cells of a fill in a legend with the space after it, and those between two entries.
local FILL, ENTRY_GAP = 2, 3
-- From here on a number is shown with an exponent. Every Lua counts with exactly those below it.
local LARGE = 1e15

---The number of a series, which chooses its fill, or the mark that stands for it.
---@alias mermaid_text.chart.Series integer|"milestone"

---The place of a series in a legend.
---@class mermaid_text.chart.Entry
---@field x integer of its fill, from the left of the legend
---@field y integer from its top
---@field series mermaid_text.chart.Series
---@field name string cut to the width of the legend

---@class mermaid_text.chart.Legend
---@field entries mermaid_text.chart.Entry[]
---@field columns integer
---@field rows integer

---`value` as it is shown: rounded, without zeros at its end. One that would be rounded to 0 is shown as less than the
---smallest number there is room for (`<0.01`).
---@param value number
---@param decimals? integer the most it has, at least 1; default 2
---@return string
function M.number(value, decimals)
  decimals = decimals or 2
  if math.abs(value) >= LARGE then
    return ("%.3g"):format(value)
  end
  local text = ("%." .. decimals .. "f"):format(value):gsub("%.?0+$", "")
  if text ~= "0" and text ~= "-0" then
    return text
  elseif value == 0 then
    return "0"
  end
  local least = "0." .. ("0"):rep(decimals - 1) .. "1"
  return value > 0 and "<" .. least or ">-" .. least
end

---`share`, a part of 1, as a percentage with at most one decimal.
---@param share number
---@return string
function M.percent(share)
  return M.number(share * 100, 1) .. "%"
end

---Place the legend of the series `names`, in their order: side by side, in as many rows as they need.
---@param names string[] one line each
---@param width integer the cells it may take, at least 3
---@param measure mermaid_text.Measure
---@param shown? mermaid_text.chart.Series[] the series each name is of; default the first, the second and so on
---@return mermaid_text.chart.Legend
function M.legend(names, width, measure, shown)
  ---@type mermaid_text.chart.Legend
  local legend = { entries = {}, columns = 0, rows = #names > 0 and 1 or 0 }
  local x = 0
  for index, name in ipairs(names) do
    name = Text.cut(name, width - FILL, measure)
    local cells = FILL + measure.width(name)
    if x > 0 and x + cells > width then
      x, legend.rows = 0, legend.rows + 1
    end
    legend.entries[index] = { x = x, y = legend.rows - 1, series = shown and shown[index] or index, name = name }
    legend.columns = math.max(legend.columns, x + cells)
    x = x + cells + ENTRY_GAP
  end
  return legend
end

---Draw a legend with its top left corner at `x`, `y`.
---@param canvas mermaid_text.Canvas
---@param x integer
---@param y integer
---@param legend mermaid_text.chart.Legend
function M.draw_legend(canvas, x, y, legend)
  for _, entry in ipairs(legend.entries) do
    local series = entry.series
    if type(series) == "number" then
      canvas:meter(x + entry.x, y + entry.y, 1, series)
    else
      ---@cast series "milestone"
      canvas:box(x + entry.x, y + entry.y, 1, 1, series)
    end
    canvas:text(x + entry.x + FILL, y + entry.y, entry.name, "text")
  end
end

return M
