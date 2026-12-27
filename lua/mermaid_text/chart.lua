---@brief What the chart types share: numbers and percentages as they are shown, the ticks of an axis, and the legend, which
--- tells the fills of the series apart. The bars themselves are drawn by the canvas (`Canvas:meter()` of lua/mermaid_text/canvas.lua), by the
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
-- Below this step the values of an axis are shown with an exponent where that is shorter.
local SMALL = 1e-6

---The place of a series in a legend.
---@class mermaid_text.chart.Entry
---@field x integer of its fill, from the left of the legend
---@field y integer from its top
---@field series integer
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
  -- A value that is surely rounded to 0 is not formatted: the LuaJIT of Neovim 0.12 has a bug that writes wrong digits
  -- with `%.2f` for some that are very close to 0, such as 1e-300.
  local tiny = math.abs(value) < 10 ^ -(decimals + 1)
  local text = tiny and "0" or ("%." .. decimals .. "f"):format(value):gsub("%.?0+$", "")
  if text ~= "0" and text ~= "-0" then
    return text
  elseif value == 0 then
    return "0"
  end
  local least = "0." .. ("0"):rep(decimals - 1) .. "1"
  return value > 0 and "<" .. least or ">-" .. least
end

---`value` with all its digits: the shortest text that is read as the same number.
---@param value number
---@return string
function M.exact(value)
  local size = math.abs(value)
  -- With fewer digits than it has before its point, a number would have an exponent.
  local first = size >= 1 and size < 1e16 and math.floor(math.log(size) / math.log(10)) + 2 or 1
  for digits = first, 17 do
    local text = ("%." .. digits .. "g"):format(value)
    if tonumber(text) == value then
      return text
    end
  end
  return ("%.17g"):format(value)
end

---`share`, a part of 1, as a percentage with at most one decimal.
---@param share number
---@return string
function M.percent(share)
  return M.number(share * 100, 1) .. "%"
end

---The round numbers from `low` to `high` to put on an axis: the multiples of 1, 2 or 5 times a power of ten.
---@param low number
---@param high number more than `low`
---@param count integer about how many there should be: at most one more, and none when there is no round number between
---@return number[] values from low to high
---@return number step between two of them
function M.ticks(low, high, count)
  -- In parts, as the difference may be too large for a number.
  local least = high / count - low / count
  if least <= 0 then
    return {}, 1
  end
  local power = 10 ^ math.floor(math.log(least) / math.log(10))
  local step = 10 * power
  for _, factor in ipairs({ 5, 2, 1 }) do
    step = factor * power >= least and factor * power or step
  end
  if step == math.huge then
    return {}, step
  end
  ---@type number[]
  local values = {}
  -- A little less and more, as a multiple may be rounded to just outside.
  local first, last = math.ceil(low / step - 1e-9), math.floor(high / step + 1e-9)
  for index = 0, math.min(last - first, count) do
    values[index + 1] = (first + index) * step
  end
  return values, step
end

---A value on an axis as it is shown, with as many decimals as tell it from the next one.
---@param value number
---@param step number between two values there, more than 0
---@return string
function M.tick_label(value, step)
  if math.abs(value) < step * 1e-9 then
    return "0"
  end
  local place = math.floor(math.log(step) / math.log(10))
  if step < SMALL or math.abs(value) >= LARGE then
    -- The digits from the first one of the value to the second one of the step.
    local digits = math.floor(math.log(math.abs(value)) / math.log(10)) - place + 2
    return ("%." .. math.max(math.min(digits, 17), 1) .. "g"):format(value)
  end
  return M.number(value, math.max(1 - place, 1))
end

---Place the legend of the series `names`, in their order: side by side, in as many rows as they need.
---@param names string[] one line each
---@param width integer the cells it may take, at least 3
---@param measure mermaid_text.Measure
---@return mermaid_text.chart.Legend
function M.legend(names, width, measure)
  ---@type mermaid_text.chart.Legend
  local legend = { entries = {}, columns = 0, rows = #names > 0 and 1 or 0 }
  local x = 0
  for series, name in ipairs(names) do
    name = Text.cut(name, width - FILL, measure)
    local cells = FILL + measure.width(name)
    if x > 0 and x + cells > width then
      x, legend.rows = 0, legend.rows + 1
    end
    legend.entries[series] = { x = x, y = legend.rows - 1, series = series, name = name }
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
---@param draw_mark? fun(x: integer, y: integer, series: integer) draws what stands for a series; default its fill
function M.draw_legend(canvas, x, y, legend, draw_mark)
  for _, entry in ipairs(legend.entries) do
    if draw_mark then
      draw_mark(x + entry.x, y + entry.y, entry.series)
    else
      canvas:meter(x + entry.x, y + entry.y, 1, entry.series)
    end
    canvas:text(x + entry.x + FILL, y + entry.y, entry.name, "text")
  end
end

return M
