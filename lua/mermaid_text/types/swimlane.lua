---@brief The diagram type `swimlane`: a flowchart whose subgraphs at the top are lanes. It is read by the parser
--- of flowcharts (lua/mermaid_text/flowchart.lua), checked by lua/mermaid_text/graph_limits.lua and drawn by
--- lua/mermaid_text/layout.lua, which know lanes.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

---The largest diagram that is laid out: the limits of a flowchart, as every node, link and subgraph is laid
---out as one of a flowchart. A lane has a border item on either side in every rank, but the lanes do not
---nest, so many of them take less time than as many nested frames.
---@type table<string, integer>
local LIMITS = {
  -- Also the most ranks that long links, and links with text, may add
  -- (lua/mermaid_text/graph_limits.lua).
  nodes = 100,
  edges = 100,
  -- The lanes that are drawn and the subgraphs in them.
  subgraphs = 50,
}

---@type mermaid_text.flowchart.Dialect
local DIALECT = { keywords = { "swimlane" }, lanes = true }

---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits)
  local graph, err = require("mermaid_text.flowchart").parse(source.lines, measure, limits.edges, DIALECT)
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
return { name = "swimlane", keywords = DIALECT.keywords, limits = LIMITS, draw = draw }
