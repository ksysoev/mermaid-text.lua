---@brief The diagram type `agentflow`: its keyword, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/agentflow.lua), the size checks (lua/mermaid_text/graph_limits.lua), and the layout
--- (lua/mermaid_text/layout.lua).

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

---The largest diagram that is laid out: the limits of a flowchart (lua/mermaid_text/types/flowchart.lua), as
---the layout is the same.
---@type table<string, integer>
local LIMITS = {
  -- The nodes that are drawn. Also the most ranks that long links, and links with text, may add
  -- (lua/mermaid_text/graph_limits.lua).
  nodes = 100,
  -- Those in collapsed containers too, as they are counted while they are read.
  edges = 100,
  -- Containers, the collapsed ones and those in them too.
  subgraphs = 50,
}

---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits)
  local parse = require("mermaid_text.agentflow").parse
  local graph, err = parse(source.lines, measure, limits.edges, limits.subgraphs)
  if not graph then
    return nil, err
  end
  local size_err = require("mermaid_text.graph_limits").check(graph, limits)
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
return { name = "agentflow", keywords = { "agentflow" }, limits = LIMITS, draw = draw }
