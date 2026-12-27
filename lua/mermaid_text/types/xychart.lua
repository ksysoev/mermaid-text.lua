---@brief The diagram type `xychart`: its keyword, its limits, and how it is drawn: the parser (lua/mermaid_text/xychart.lua),
--- the number of series and values, checked here, and the layout (lua/mermaid_text/xychart_layout.lua), which checks the
--- size of the drawing.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

---The largest chart that is drawn. Its time grows with the cells of the drawing. `height` is no limit but a setting: the
---rows of the plot of a vertical chart.
---@type table<string, integer>
local LIMITS = {
  series = 50,
  values = 2000,
  height = 16,
  rows = 1000,
  columns = 700,
}

---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@param width integer
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits, width)
  local chart, err = require("mermaid_text.xychart").parse(source.lines, measure)
  if not chart then
    return nil, err
  end
  local values = 0
  for _, series in ipairs(chart.series) do
    values = values + #series.values
  end
  if #chart.series > limits.series then
    return nil, errors.too_large(("too large to draw (%d series)"):format(#chart.series))
  elseif values > limits.values then
    return nil, errors.too_large(("too large to draw (%d values)"):format(values))
  end
  -- As in Mermaid, the `title` of the diagram is drawn rather than the one of the front matter.
  return require("mermaid_text.xychart_layout").draw(chart, measure, width, limits, chart.title or source.title)
end

---@type mermaid_text.Type
return { name = "xychart", keywords = { "xychart" }, limits = LIMITS, draw = draw }
