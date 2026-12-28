---@brief Takes the subgraphs with a direction of their own out of a mermaid_text.Graph, for the layout: each
--- becomes a graph of its own, and a node of the graph around it. No edge crosses the frame of such a subgraph, so
--- every edge is in one of these graphs: the ones to or from the subgraph itself end at that node. A region stays a
--- region of the graph around it, with that node as all that is in it. The regions of such a subgraph are at the top of
--- its graph.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Graph = require("mermaid_text.graph")

local M = {}

---A subgraph with a direction of its own, and what is in it.
---@class mermaid_text.graph_parts.Part
---@field subgraph mermaid_text.Subgraph
---@field graph mermaid_text.Graph its nodes, edges and subgraphs, at any depth, without the subgraph itself

---@param graph mermaid_text.Graph the graph to add to
---@param node mermaid_text.Node
local function copy_node(graph, node)
  graph:add_node(node.id, node.label, node.shape, node.sections)
  for _, note in ipairs(node.notes or {}) do
    graph:add_note(node.id, note.side, note.text)
  end
end

---Split `graph` at the outermost of its subgraphs with a direction of their own. Those nested in them keep theirs, in
---the graph of the part.
---@param graph mermaid_text.Graph
---@return mermaid_text.Graph around the graph with a node in place of each part, of the id of its subgraph, where the first node of the part was
---@return mermaid_text.graph_parts.Part[] parts empty when no subgraph has a direction of its own: `around` is then `graph`
function M.split(graph)
  ---@type mermaid_text.graph_parts.Part[]
  local parts = {}
  -- The part each subgraph is in, or is itself.
  ---@type table<mermaid_text.Subgraph, mermaid_text.graph_parts.Part>
  local part_of = {}
  -- A subgraph comes after the one it is in.
  for _, subgraph in ipairs(graph.subgraphs) do
    local part = subgraph.parent and part_of[subgraph.parent]
    if not part and subgraph.direction then
      part = { subgraph = subgraph, graph = Graph.new(subgraph.direction) }
      parts[#parts + 1] = part
    end
    part_of[subgraph] = part
  end
  if #parts == 0 then
    return graph, parts
  end

  local around = Graph.new(graph.direction)
  around.lanes = graph.lanes
  -- Each subgraph but those of the parts, in the graph it goes to.
  ---@type table<mermaid_text.Subgraph, mermaid_text.Subgraph>
  local copies = {}
  for _, subgraph in ipairs(graph.subgraphs) do
    local part = part_of[subgraph]
    if not part or part.subgraph ~= subgraph then
      local into = part and part.graph or around
      -- The ids are those of `graph`, so none is there twice.
      local copy = into:add_subgraph(subgraph.id, subgraph.title, copies[subgraph.parent]) --[[@as mermaid_text.Subgraph]]
      copy.region = subgraph.region
      copy.direction = subgraph.direction
      copies[subgraph] = copy
    elseif subgraph.region then
      -- The node has the id of the region, so its place needs another one. No id of a parser has a "\0".
      local place = around:add_region("\0" .. subgraph.id, copies[subgraph.parent]) --[[@as mermaid_text.Subgraph]]
      copies[subgraph] = place
    end
  end
  ---@param into mermaid_text.Graph
  ---@param id string
  ---@param subgraph mermaid_text.Subgraph|nil the subgraph of `graph` it is directly in
  local function add_member(into, id, subgraph)
    local copy = subgraph and copies[subgraph]
    if copy then
      into:add_member(copy, id)
    end
  end
  for _, node in ipairs(graph.nodes) do
    local subgraph = graph:subgraph_of(node.id)
    local part = subgraph and part_of[subgraph]
    if part then
      around:add_node(part.subgraph.id)
      add_member(around, part.subgraph.id, part.subgraph.region and part.subgraph or part.subgraph.parent)
    end
    local into = part and part.graph or around
    copy_node(into, node)
    if not part or subgraph ~= part.subgraph then
      add_member(into, node.id, subgraph)
    end
  end
  for _, edge in ipairs(graph.edges) do
    -- Both ends are in one part, or neither is: an end that is the subgraph of a part is a node around it.
    local subgraph = graph:subgraph(edge.from)
    local part = part_of[subgraph or graph:subgraph_of(edge.from)]
    if part and part.subgraph == subgraph then
      part = nil
    end
    local into = part and part.graph or around
    into:add_edge(edge.from, edge.to, edge --[[@as mermaid_text.EdgeOptions]])
  end
  return around, parts
end

return M
