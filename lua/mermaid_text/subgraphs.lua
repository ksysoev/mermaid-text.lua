---@brief The reading of the subgraphs that flowcharts and ER diagrams write as `subgraph` … `end`: which are open,
--- what each one names, and so what is in it. The parsers read the syntax, this module keeps the rules.
---
--- A node is a member of the first subgraph to end that names it in its body, as in Mermaid: a
--- subgraph nested in another ends first, so a node both name is the inner one's. An id that names
--- a subgraph is that subgraph wherever it is used, also in a link written before the subgraph.
--- A subgraph at the top that another one's body names is nested in that one, the first to end
--- that names it, as in Mermaid: `subgraph two; one; end` puts the subgraph `one` in `two`.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Directions = require("mermaid_text.directions")
local Graph = require("mermaid_text.graph")
local errors = require("mermaid_text.errors")

local M = {}

---A subgraph and what its body names.
---@class mermaid_text.subgraphs.Body
---@field subgraph mermaid_text.Subgraph
---@field lnum integer the line of its `subgraph` statement
---@field mentioned string[] the ids its statements name, in order, once each
---@field seen table<string, boolean>
---@field direction? mermaid_text.directions.Statement the last `direction` in it

---@class mermaid_text.Subgraphs
---@field private graph mermaid_text.Graph
---@field private open mermaid_text.subgraphs.Body[] the subgraphs being read, the innermost last
---@field private closed mermaid_text.subgraphs.Body[] the subgraphs read, in the order of their `end`
local Subgraphs = {}
Subgraphs.__index = Subgraphs

---The subgraphs of `graph`, none yet.
---@param graph mermaid_text.Graph
---@return mermaid_text.Subgraphs
function M.new(graph)
  return setmetatable({ graph = graph, open = {}, closed = {} }, Subgraphs)
end

---Note that a statement names `id`, a node or a subgraph: the innermost open subgraph may get it.
---@param id string
function Subgraphs:mention(id)
  local body = self.open[#self.open]
  if body and not body.seen[id] then
    body.seen[id] = true
    body.mentioned[#body.mentioned + 1] = id
  end
end

---Open the subgraph `id`, nested in the innermost open one. A node of that id, which a link before the
---subgraph named, becomes the subgraph.
---@param id string
---@param title string[] the lines of its title
---@param lnum integer the line of its `subgraph` statement
---@return boolean|nil ok nil when there is a subgraph of that id
---@return mermaid_text.Error|nil err
function Subgraphs:start(id, title, lnum)
  self.graph:remove_node(id)
  local parent = self.open[#self.open]
  local subgraph, err = self.graph:add_subgraph(id, title, parent and parent.subgraph)
  if not subgraph then
    return nil, errors.at_line(err --[[@as mermaid_text.Error]], lnum)
  end
  self:mention(id)
  self.open[#self.open + 1] = { subgraph = subgraph, lnum = lnum, mentioned = {}, seen = {} }
  return true
end

---Close the innermost open subgraph, at its `end`.
---@param lnum integer the line of the `end`
---@return boolean|nil ok nil when none is open
---@return mermaid_text.Error|nil err
function Subgraphs:finish(lnum)
  local body = table.remove(self.open)
  if not body then
    return nil, errors.at_line(errors.syntax("`end` without a subgraph"), lnum)
  end
  self.closed[#self.closed + 1] = body
  return true
end

---Note a `direction` statement of the innermost open subgraph, in place of the one before it.
---@param direction mermaid_text.Direction
---@param lnum integer
function Subgraphs:direct(direction, lnum)
  local body = self.open[#self.open]
  body.direction = { scope = body.subgraph, direction = direction, lnum = lnum }
end

---Whether a subgraph is open.
---@return boolean
function Subgraphs:is_open()
  return #self.open > 0
end

---The subgraphs of `graph` that have a node in them, at any depth.
---@param graph mermaid_text.Graph
---@return table<mermaid_text.Subgraph, boolean>
function M.with_nodes(graph)
  ---@type table<mermaid_text.Subgraph, boolean>
  local found = {}
  -- Not recursive, as thousands may be nested: a subgraph comes after the one it is in.
  for index = #graph.subgraphs, 1, -1 do
    local subgraph = graph.subgraphs[index]
    if #subgraph.nodes > 0 then
      found[subgraph] = true
    end
    if found[subgraph] and subgraph.parent then
      found[subgraph.parent] = true
    end
  end
  return found
end

---Give the subgraphs their members, now that every id is known to be a node or a subgraph: each
---subgraph, in the order of their `end`, takes the nodes its statements named that no subgraph
---took before, and the subgraphs they named that are at the top, unless that one is the subgraph
---or a subgraph it is in.
---@return boolean|nil ok nil when a subgraph is still open
---@return mermaid_text.Error|nil err
function Subgraphs:assign_members()
  if self:is_open() then
    return nil, errors.at_line(errors.syntax("a subgraph is not closed"), self.open[#self.open].lnum)
  end
  local graph = self.graph
  for _, body in ipairs(self.closed) do
    for _, id in ipairs(body.mentioned) do
      local named = graph:subgraph(id)
      if graph:node(id) then
        graph:add_member(body.subgraph, id)
      elseif named and not named.parent and not Graph.within(body.subgraph, named) then
        graph:nest(named, body.subgraph)
      end
    end
  end
  -- Once, after all of them, as there may be thousands.
  graph:order_subgraphs()
  return true
end

---@param subgraph mermaid_text.Subgraph
---@return mermaid_text.Subgraph|nil
local function parent_of(subgraph)
  return subgraph.parent
end

---The `direction` statements of the subgraphs.
---@private
---@return mermaid_text.directions.Statement[]
function Subgraphs:statements()
  ---@type mermaid_text.directions.Statement[]
  local statements = {}
  for _, body in ipairs(self.closed) do
    statements[#statements + 1] = body.direction
  end
  return statements
end

---Give each subgraph the direction it asks for, once the subgraphs have their members: where that is another one than
---around it, and no link crosses its frame.
function Subgraphs:apply_directions()
  local graph = self.graph
  ---@param id string an end of an edge
  ---@return mermaid_text.Subgraph|nil
  local function around(id)
    local subgraph = graph:subgraph(id)
    if subgraph then
      return subgraph.parent
    end
    return graph:subgraph_of(id)
  end
  ---@type mermaid_text.directions.Link[]
  local links = {}
  for index, edge in ipairs(graph.edges) do
    links[index] = { from = around(edge.from), to = around(edge.to) }
  end
  for subgraph, direction in pairs(Directions.changes(self:statements(), graph.direction, links, parent_of)) do
    subgraph.direction = direction
  end
end

---Check that no `direction` statement asks for another direction than the one around it, for a diagram that is drawn
---in one direction, once the subgraphs have their members.
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
function Subgraphs:check_directions()
  local lnum = Directions.first_change(self:statements(), self.graph.direction, {}, parent_of)
  if lnum then
    return nil, errors.not_supported("a direction of its own in a subgraph is", lnum)
  end
  return true
end

---Check what a layout cannot draw, once the subgraphs have their members: an empty subgraph, and a link
---between a subgraph and itself, or a node or a subgraph inside it.
---@param line_of fun(edge: mermaid_text.Edge): integer the line an edge is written on
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
function Subgraphs:check(line_of)
  local graph = self.graph
  ---@type table<mermaid_text.Subgraph, integer>
  local lnums = {}
  for _, body in ipairs(self.closed) do
    lnums[body.subgraph] = body.lnum
  end
  local with_nodes = M.with_nodes(graph)
  for _, subgraph in ipairs(graph.subgraphs) do
    if not with_nodes[subgraph] then
      -- Mermaid draws it as a node.
      return nil, errors.at_line(errors.unsupported("a subgraph is empty"), lnums[subgraph])
    end
  end
  for _, edge in ipairs(graph.edges) do
    local from, to = graph:subgraph(edge.from), graph:subgraph(edge.to)
    -- The subgraph of each end: its own for a subgraph, the one it is in for a node.
    local from_in = from or graph:subgraph_of(edge.from)
    local to_in = to or graph:subgraph_of(edge.to)
    if (from and Graph.within(to_in, from)) or (to and Graph.within(from_in, to)) then
      local what = from and from == to and "links from a subgraph to itself are"
        or "links between a subgraph and its own nodes are"
      return nil, errors.not_supported(what, line_of(edge))
    end
  end
  return true
end

return M
