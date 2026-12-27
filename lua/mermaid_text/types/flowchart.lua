---@brief The diagram type `flowchart`: its keywords, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/flowchart.lua), the size checks here, and the layout (lua/mermaid_text/layout.lua).

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

---The largest graph that is laid out. The layout is done at once, while the editor waits, and
---its time grows faster than the graph: the worst graphs of the default size (long edges that cross
---many ranks) take well under a third of a second, graphs a few times larger take seconds.
---@type table<string, integer>
local LIMITS = {
  -- Also the most ranks that long links, and links with text, may add (`long_link_ranks()`).
  nodes = 100,
  edges = 100,
  -- Each frame adds a border item on either side in every rank it spans, and nested frames are put in
  -- line round after round: hundreds of them around a few nodes take a third of a second and a canvas
  -- of over a thousand rows.
  subgraphs = 50,
}

---The ranks that the long links of `graph` add to the layout: a link of length n crosses n - 1
---ranks between its ends, each a point to place like a node. A link with text is at least two
---ranks long, as the layout puts its text on a rank of its own. A link from a node to itself is drawn
---beside the node, and adds none.
---@param graph mermaid_text.Graph
---@return integer
local function long_link_ranks(graph)
  local ranks = 0
  for _, edge in ipairs(graph.edges) do
    if edge.from ~= edge.to then
      local length = edge.label and math.max(edge.length, 2) or edge.length
      ranks = ranks + length - 1
    end
  end
  return ranks
end

---@param lines string[]
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(lines, measure, limits)
  local graph, err = require("mermaid_text.flowchart").parse(lines, measure, limits.edges)
  if not graph then
    return nil, err
  end
  if #graph.nodes > limits.nodes or #graph.edges > limits.edges then
    return nil, errors.too_large(("too large to draw (%d nodes, %d edges)"):format(#graph.nodes, #graph.edges))
  end
  if #graph.subgraphs > limits.subgraphs then
    return nil, errors.too_large(("too large to draw (%d subgraphs)"):format(#graph.subgraphs))
  end
  -- Each rank a long link crosses is laid out like a node: a few links of a thousand dashes
  -- would take seconds under the limits above.
  local ranks = long_link_ranks(graph)
  if ranks > limits.nodes then
    return nil, errors.too_large(("too large to draw (links %d ranks longer than the shortest)"):format(ranks))
  end
  local canvas, boxes = require("mermaid_text.layout").draw(graph, measure)
  if not canvas then
    return nil, boxes --[[@as mermaid_text.Error]]
  end
  return canvas
end

---@type mermaid_text.Type
return { name = "flowchart", keywords = { "flowchart", "graph" }, limits = LIMITS, draw = draw }
