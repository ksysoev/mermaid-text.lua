---@brief The diagram type `flowchart`: its keywords, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/flowchart.lua), and the function that checks the size of a graph, lays it out and puts its title
--- (lua/mermaid_text/graph_limits.lua).

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

---The largest graph that is laid out. The layout is done at once, while the editor waits, and
---its time grows faster than the graph: the worst graphs of the default size (long edges that cross
---many ranks) take well under a third of a second, graphs a few times larger take seconds.
---@type table<string, integer>
local LIMITS = {
  -- Also the most ranks that long links, and links with text, may add
  -- (lua/mermaid_text/graph_limits.lua).
  nodes = 100,
  edges = 100,
  -- Each frame adds a border item on either side in every rank it spans, and nested frames are put in
  -- line round after round: hundreds of them around a few nodes take a third of a second and a canvas
  -- of over a thousand rows.
  subgraphs = 50,
}

---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits)
  local graph, err = require("mermaid_text.flowchart").parse(source.lines, measure, limits.edges)
  if not graph then
    return nil, err
  end
  return require("mermaid_text.graph_limits").draw(graph, measure, limits, source.title)
end

---@type mermaid_text.Type
return { name = "flowchart", keywords = { "flowchart", "graph" }, limits = LIMITS, draw = draw }
