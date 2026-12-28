---@brief Takes the subgraphs with a direction of their own, or others that the layout names, out of a
--- mermaid_text.Graph, for the layout: each becomes a graph of its own, and a node of the graph around it. No edge
--- crosses the frame of such a subgraph, so every edge is in one of these graphs: the ones to or from the subgraph
--- itself end at that node. A region stays a region of the graph around it, with that node as all that is in it.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Graph = require("mermaid_text.graph")

local M = {}

---A subgraph that is taken out, and what is in it.
---@class mermaid_text.graph_parts.Part
---@field subgraph mermaid_text.Subgraph
---@field graph mermaid_text.Graph its nodes, edges and subgraphs, at any depth
---@field whole boolean whether the subgraph itself is in that graph too, around all of it: one without a direction of its own

---@param graph mermaid_text.Graph the graph to add to
---@param node mermaid_text.Node
local function copy_node(graph, node)
  graph:add_node(node.id, node.label, node.shape, node.sections)
  for _, note in ipairs(node.notes or {}) do
    graph:add_note(node.id, note.side, note.text)
  end
end

---Put the nodes `moved` of `graph`, its last ones, where the source first names them: each before the first of the other
---nodes that is named after it. The others keep their order.
---@param graph mermaid_text.Graph
---@param moved table<string, boolean> by id
local function place_moved(graph, moved)
  ---@type mermaid_text.Node[], mermaid_text.Node[]
  local placed, others = {}, {}
  for _, node in ipairs(graph.nodes) do
    table.insert(moved[node.id] and placed or others, node)
  end
  table.sort(placed, function(a, b)
    return graph:named_before(a.id, b.id)
  end)
  local nodes, next_placed = {}, 1
  for _, node in ipairs(others) do
    while placed[next_placed] and graph:named_before(placed[next_placed].id, node.id) do
      nodes[#nodes + 1] = placed[next_placed]
      next_placed = next_placed + 1
    end
    nodes[#nodes + 1] = node
  end
  for index = next_placed, #placed do
    nodes[#nodes + 1] = placed[index]
  end
  graph.nodes = nodes
end

---Split `graph` at the outermost of its subgraphs with a direction of their own, or of those in `moved`. Those nested in
---them keep theirs, in the graph of the part.
---@param graph mermaid_text.Graph
---@param moved? table<string, boolean> the ids of other subgraphs to take out; no edge may lead to something in one, or from it, and none is a region
---@return mermaid_text.Graph around the graph with a node in place of each part, of the id of its subgraph: where the first node of the part was, or, for one in `moved`, where the source first names the subgraph
---@return mermaid_text.graph_parts.Part[] parts empty when no subgraph is taken out: `around` is then `graph`
function M.split(graph, moved)
  moved = moved or {}
  ---@type mermaid_text.graph_parts.Part[]
  local parts = {}
  -- The part each subgraph is in, or is itself.
  ---@type table<mermaid_text.Subgraph, mermaid_text.graph_parts.Part>
  local part_of = {}
  -- A subgraph comes after the one it is in.
  for _, subgraph in ipairs(graph.subgraphs) do
    local part = subgraph.parent and part_of[subgraph.parent]
    if not part and (subgraph.direction or moved[subgraph.id]) then
      part = {
        subgraph = subgraph,
        graph = Graph.new(subgraph.direction or graph.direction, graph),
        whole = subgraph.direction == nil,
      }
      parts[#parts + 1] = part
    end
    part_of[subgraph] = part
  end
  if #parts == 0 then
    return graph, parts
  end

  local around = Graph.new(graph.direction, graph)
  around.lanes = graph.lanes
  -- Each subgraph but those of the parts, in the graph it goes to.
  ---@type table<mermaid_text.Subgraph, mermaid_text.Subgraph>
  local copies = {}
  for _, subgraph in ipairs(graph.subgraphs) do
    local part = part_of[subgraph]
    local outermost = part ~= nil and part.subgraph == subgraph
    if not part or part.whole or not outermost then
      local into = part and part.graph or around
      local parent = not outermost and copies[subgraph.parent] or nil
      -- The ids are those of `graph`, so none is there twice.
      local copy = into:add_subgraph(subgraph.id, subgraph.title, parent) --[[@as mermaid_text.Subgraph]]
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
    if not part or part.whole or subgraph ~= part.subgraph then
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
  if next(moved) then
    place_moved(around, moved)
  end
  return around, parts
end

return M
