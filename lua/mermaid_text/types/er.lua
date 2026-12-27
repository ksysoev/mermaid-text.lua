---@brief The diagram type `er` (entity relationship): its keyword, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/er.lua), the size checks (lua/mermaid_text/graph_limits.lua), and the layout
--- (lua/mermaid_text/layout.lua).

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local graph_limits = require("mermaid_text.graph_limits")

---The largest graph that is laid out, as for a flowchart (lua/mermaid_text/types/flowchart.lua).
---@type table<string, integer>
local LIMITS = {
  -- Entities. Also the most ranks that relationships may add: each has a text, which takes one
  -- (lua/mermaid_text/graph_limits.lua).
  nodes = 100,
  edges = 100,
  subgraphs = 50,
  node_rows = graph_limits.NODE_ROWS,
}

---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits)
  local graph, err = require("mermaid_text.er").parse(source.lines, measure, limits.edges, limits.subgraphs)
  if not graph then
    return nil, err
  end
  local size_err = graph_limits.check(graph, limits)
  if size_err then
    return nil, size_err
  end
  local canvas, boxes = require("mermaid_text.layout").draw(graph, measure)
  if not canvas then
    return nil, boxes --[[@as mermaid_text.Error]]
  end
  if source.title then
    canvas:title(source.title)
  end
  return canvas
end

---@type mermaid_text.Type
return { name = "er", keywords = { "erDiagram" }, limits = LIMITS, draw = draw }
