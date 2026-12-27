---@brief The diagram type `sankey`: its keyword, its limits, and how it is drawn: the parser (lua/mermaid_text/sankey.lua),
--- the number of flows, checked here, and the layout (lua/mermaid_text/sankey_layout.lua), which checks the size of the
--- drawing.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

---The largest diagram that is drawn. Its time grows with the cells of the drawing.
---@type table<string, integer>
local LIMITS = {
  flows = 500,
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
  local chart, err = require("mermaid_text.sankey").parse(source.lines, measure)
  if not chart then
    return nil, err
  end
  if chart.flows > limits.flows then
    return nil, errors.too_large(("too large to draw (%d flows)"):format(chart.flows))
  end
  return require("mermaid_text.sankey_layout").draw(chart, measure, width, limits, source.title)
end

---@type mermaid_text.Type
return { name = "sankey", keywords = { "sankey" }, limits = LIMITS, draw = draw }
