---@brief The diagram type `radar`: its keyword, its limits, and how it is drawn: the parser (lua/mermaid_text/radar.lua),
--- which checks the number of axes and curves, and the layout (lua/mermaid_text/radar_layout.lua), which checks the size of
--- the drawing.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

---The largest chart that is drawn. Its time grows with the cells of the drawing.
---@type table<string, integer>
local LIMITS = {
  axes = 200,
  curves = 50,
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
  local chart, err = require("mermaid_text.radar").parse(source.lines, measure, limits)
  if not chart then
    return nil, err
  end
  -- As in Mermaid, the `title` of the diagram is drawn rather than the one of the front matter.
  return require("mermaid_text.radar_layout").draw(chart, measure, width, limits, chart.title or source.title)
end

---@type mermaid_text.Type
return { name = "radar", keywords = { "radar" }, limits = LIMITS, draw = draw }
