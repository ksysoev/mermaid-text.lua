---@brief The model of a diagram made of nodes and edges: what a parser builds and a layout draws.
--- Nodes keep the order they were first named in, edges that look different may join the same two
--- nodes, an edge may lead from a node to itself, and nothing here knows the syntax the diagram was
--- written in or how it will be drawn. Nodes may be grouped in
--- subgraphs, which nest: a node is a member of one subgraph at most, and an end of an edge may be
--- a subgraph instead of a node.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local M = {}

---@alias mermaid_text.Direction "TB"|"BT"|"LR"|"RL"

---The outline of a node: a rectangle, one with rounded corners, a stadium (round ends), a
---subroutine (double sides), a cylinder (a database), a circle, a rhombus (a decision) or a
---hexagon. Three have no outline and show no label: the marks of a start and an end, and a bar across the
---edges, where they fork or join. An actor is a stick figure with the label under it, without an outline too.
---@alias mermaid_text.Shape "rect"|"round"|"stadium"|"subroutine"|"cylinder"|"circle"|"rhombus"|"hexagon"|"start"|"end"|"bar"|"actor"

---How the line of an edge is drawn.
---@alias mermaid_text.Line "normal"|"dotted"|"thick"

---What an end of an edge has on it: an arrowhead, a circle or a cross; of UML, an open arrowhead, a
---hollow triangle (inheritance), a filled diamond (composition) or a hollow one (aggregation); or how
---many there are at that end, as a crow's foot.
---@alias mermaid_text.Head "arrow"|"circle"|"cross"|"open"|"triangle"|"diamond"|"hollow_diamond"|"one"|"zero_or_one"|"one_or_more"|"zero_or_more"

---A compartment of a node: rows of text under its title, below a rule.
---@class mermaid_text.Section
---@field rows string[][] the cells of each row, one line of text each; the cells of a column are aligned, and a row may have fewer cells than others
---@field keep_empty? boolean draw the section also when it has no rows, as a blank row; default false

---A note on a node, drawn in a box of its own beside it. Left to right and right to left, where the edges use
---those sides, a left one is above the node and a right one below it.
---@class mermaid_text.Note
---@field side "left"|"right"
---@field text string[] its lines

---@class mermaid_text.Node
---@field id string
---@field label string[] the lines of the node's text; its id until it gets a label
---@field shape mermaid_text.Shape "rect" until it gets another one
---@field sections? mermaid_text.Section[] the compartments under the label, which is then their title; nil for a plain node
---@field notes? mermaid_text.Note[] nil for none; of several on a side, the first is next to the node

---@class mermaid_text.Edge
---@field from string id of the node the edge leaves, or of a subgraph
---@field to string id of the node the edge points at, or of a subgraph; the one of `from` for a self-loop
---@field line mermaid_text.Line
---@field head? mermaid_text.Head what the end at `to` has; nil for none
---@field tail? mermaid_text.Head what the end at `from` has; nil for none
---@field length integer the least number of ranks the edge spans, from 1
---@field label? string[] the lines of the edge's text
---@field lnum? integer the line of the source it is written on, for the error when it cannot be laid out
---@field head_label? string the text next to the end at `to`, one line, such as `0..*`; nil for none
---@field tail_label? string the text next to the end at `from`

---What an edge looks like, for `add_edge()`. A field left out is the one of a `-->` link,
---except the heads: with options, an end without a head has none.
---@class mermaid_text.EdgeOptions
---@field line? mermaid_text.Line default "normal"
---@field head? mermaid_text.Head
---@field tail? mermaid_text.Head
---@field length? integer default 1
---@field label? string[]
---@field lnum? integer
---@field head_label? string an empty one is none
---@field tail_label? string

---A group of nodes drawn in a frame with a title. Its own nodes are its direct members; the nodes
---of the subgraphs nested in it are inside its frame too. A region is a part of the subgraph it is in, drawn
---beside the other regions with a dashed rule between them, without a frame or a title: a subgraph
---with regions has at least two of them, and holds nothing else. Regions are at the top only in the graph that
---lua/mermaid_text/graph_parts.lua makes of such a subgraph.
---@class mermaid_text.Subgraph
---@field id string
---@field title string[] the lines of its title; its id until it gets one
---@field parent? mermaid_text.Subgraph the subgraph it is nested in; nil for one at the top
---@field children mermaid_text.Subgraph[] the subgraphs nested directly in it, in the order they were added
---@field nodes string[] the ids of its direct members, in the order they were added
---@field region? boolean whether it is a region; no edge has one as its end
---@field direction? mermaid_text.Direction the direction of what is in it, when it is not the one around it; nil for the one around it. No edge may lead from something in such a subgraph to something outside of it

---The ids of a graph's nodes and subgraphs in the order they were first named in.
---@class mermaid_text.graph.Names
---@field count integer
---@field places table<string, integer> by id, from 1

---@class mermaid_text.Graph
---@field direction mermaid_text.Direction where the edges point: top to bottom, left to right, or the reverse of either; a subgraph may have another one
---@field nodes mermaid_text.Node[] in the order they were first named
---@field edges mermaid_text.Edge[] in the order they were first written
---@field subgraphs mermaid_text.Subgraph[] in the order they were added, but a subgraph after the one it is nested in
---@field lanes? boolean the subgraphs at the top are lanes: bands side by side across the whole diagram, in their order
---@field names mermaid_text.graph.Names shared with the graphs made of parts of this one
---@field private by_id table<string, mermaid_text.Node>
---@field private seen table<string, mermaid_text.Edge[]> the edges added, by "from\0to"
---@field private subgraph_by_id table<string, mermaid_text.Subgraph>
---@field private member_of table<string, mermaid_text.Subgraph> the subgraph of each member node, by its id
local Graph = {}
Graph.__index = Graph

---An empty graph.
---@param direction? mermaid_text.Direction default "TB"
---@param source? mermaid_text.Graph the graph whose nodes and subgraphs go into this one: their ids keep the order they were first named in there
---@return mermaid_text.Graph
function M.new(direction, source)
  return setmetatable({
    direction = direction or "TB",
    nodes = {},
    edges = {},
    subgraphs = {},
    by_id = {},
    seen = {},
    subgraph_by_id = {},
    member_of = {},
    names = source and source.names or { count = 0, places = {} },
  }, Graph)
end

---Note that the source names `id`, a node or a subgraph. Adding one does so too: this is for a parser that adds them
---in another order than that of the source.
---@param id string
function Graph:name(id)
  local names = self.names
  if not names.places[id] then
    names.count = names.count + 1
    names.places[id] = names.count
  end
end

---Whether the source names `a` before `b`, each a node or a subgraph.
---@param a string
---@param b string
---@return boolean
function Graph:named_before(a, b)
  return self.names.places[a] < self.names.places[b]
end

---Add the node `id`, or give the node a new label, shape or compartments when it exists. The id
---must not be the one of a subgraph.
---@param id string
---@param label? string[] the lines of its text; nil keeps the label it has
---@param shape? mermaid_text.Shape nil keeps the shape it has
---@param sections? mermaid_text.Section[] nil keeps the compartments it has
---@return mermaid_text.Node
function Graph:add_node(id, label, shape, sections)
  local node = self.by_id[id]
  if not node then
    node = { id = id, label = { id }, shape = "rect" }
    self.by_id[id] = node
    self.nodes[#self.nodes + 1] = node
    self:name(id)
  end
  if label then
    node.label = label
  end
  if shape then
    node.shape = shape
  end
  if sections then
    node.sections = sections
  end
  return node
end

---Put a note beside the node `id`, which the graph must have, after the ones on that side.
---@param id string
---@param side "left"|"right"
---@param text string[] its lines
function Graph:add_note(id, side, text)
  local node = self.by_id[id]
  node.notes = node.notes or {}
  table.insert(node.notes, { side = side, text = text })
end

---The node `id`, if the graph has it.
---@param id string
---@return mermaid_text.Node|nil
function Graph:node(id)
  return self.by_id[id]
end

---Whether two edges between the same nodes look the same.
---@param a mermaid_text.Edge
---@param b mermaid_text.Edge
---@return boolean
local function same_look(a, b)
  return a.line == b.line
    and a.head == b.head
    and a.tail == b.tail
    and a.length == b.length
    and a.head_label == b.head_label
    and a.tail_label == b.tail_label
    and util.same_list(a.label, b.label)
end

---Add an edge between two nodes, which are added when they are missing, or between a node and a
---subgraph or two subgraphs: an id that names a subgraph is that subgraph. The two ends may be the
---same node. An edge the graph has already is not added again; one from and to the same ends that
---looks different is another edge.
---@param from string
---@param to string
---@param opts? mermaid_text.EdgeOptions what the edge looks like; nil for a `-->` link
---@return boolean added false when the graph has the same edge already
function Graph:add_edge(from, to, opts)
  for _, id in ipairs({ from, to }) do
    if not self.subgraph_by_id[id] then
      self:add_node(id)
    end
  end
  ---@type mermaid_text.Edge
  local edge
  if opts then
    edge = {
      from = from,
      to = to,
      line = opts.line or "normal",
      head = opts.head,
      tail = opts.tail,
      length = opts.length or 1,
      label = opts.label,
      lnum = opts.lnum,
      head_label = opts.head_label ~= "" and opts.head_label or nil,
      tail_label = opts.tail_label ~= "" and opts.tail_label or nil,
    }
  else
    edge = { from = from, to = to, line = "normal", head = "arrow", length = 1 }
  end
  local key = from .. "\0" .. to
  local seen = self.seen[key] or {}
  self.seen[key] = seen
  for _, other in ipairs(seen) do
    if same_look(other, edge) then
      return false
    end
  end
  seen[#seen + 1] = edge
  self.edges[#self.edges + 1] = edge
  return true
end

---Take the node `id` out of the graph, with its membership: a parser that added a node for an id
---that turns out to name a subgraph. Its edges stay, their end now being the subgraph.
---@param id string
function Graph:remove_node(id)
  local node = self.by_id[id]
  if not node then
    return
  end
  self.by_id[id] = nil
  for index, other in ipairs(self.nodes) do
    if other == node then
      table.remove(self.nodes, index)
      break
    end
  end
  local subgraph = self.member_of[id]
  if subgraph then
    self.member_of[id] = nil
    for index, member in ipairs(subgraph.nodes) do
      if member == id then
        table.remove(subgraph.nodes, index)
        break
      end
    end
  end
end

---Add the subgraph `id`, nested in `parent` or at the top.
---@param id string
---@param title? string[] the lines of its title; nil for its id
---@param parent? mermaid_text.Subgraph
---@return mermaid_text.Subgraph|nil subgraph nil when the graph has a subgraph or a node of that id
---@return mermaid_text.Error|nil err
function Graph:add_subgraph(id, title, parent)
  if self.subgraph_by_id[id] then
    return nil, errors.unsupported(('two subgraphs are named "%s"'):format(id))
  end
  if self.by_id[id] then
    return nil, errors.unsupported(('"%s" names a node and a subgraph'):format(id))
  end
  ---@type mermaid_text.Subgraph
  local subgraph = { id = id, title = title or { id }, parent = parent, children = {}, nodes = {} }
  self.subgraph_by_id[id] = subgraph
  self.subgraphs[#self.subgraphs + 1] = subgraph
  self:name(id)
  if parent then
    parent.children[#parent.children + 1] = subgraph
  end
  return subgraph
end

---Add a region to `parent`, after the ones it has.
---@param id string
---@param parent mermaid_text.Subgraph
---@return mermaid_text.Subgraph|nil region nil when the graph has a subgraph or a node of that id
---@return mermaid_text.Error|nil err
function Graph:add_region(id, parent)
  local region, err = self:add_subgraph(id, {}, parent)
  if region then
    region.region = true
  end
  return region, err
end

---Nest `subgraph`, which is at the top, in `parent`, with the subgraphs in it: a parser that
---learns only after both were added that one is in the other. `parent` must not be in `subgraph`.
---The list of subgraphs keeps its order: call `order_subgraphs()` once all of them are nested.
---@param subgraph mermaid_text.Subgraph
---@param parent mermaid_text.Subgraph
function Graph:nest(subgraph, parent)
  subgraph.parent = parent
  parent.children[#parent.children + 1] = subgraph
end

---Put each subgraph after the one it is in again, once `nest()` has nested some: the subgraphs at
---the top in their order, each followed by the ones in it.
function Graph:order_subgraphs()
  -- Not recursive, as thousands may be nested. The next one is the last of `waiting`.
  ---@type mermaid_text.Subgraph[]
  local waiting = {}
  for index = #self.subgraphs, 1, -1 do
    local subgraph = self.subgraphs[index]
    if not subgraph.parent then
      waiting[#waiting + 1] = subgraph
    end
  end
  ---@type mermaid_text.Subgraph[]
  local ordered = {}
  while #waiting > 0 do
    local subgraph = table.remove(waiting)
    ordered[#ordered + 1] = subgraph
    for index = #subgraph.children, 1, -1 do
      waiting[#waiting + 1] = subgraph.children[index]
    end
  end
  self.subgraphs = ordered
end

---Take subgraphs at the top out of the graph, with the subgraphs in them. None of them may have a node or be
---an end of an edge.
---@param drop fun(subgraph: mermaid_text.Subgraph): boolean whether to take out this one, asked for each at the top
function Graph:remove_subgraphs(drop)
  ---@type table<mermaid_text.Subgraph, boolean>
  local removed = {}
  -- In one pass, as there may be thousands: a subgraph comes after the one it is in.
  self.subgraphs = util.filter(self.subgraphs, function(each)
    if each.parent then
      removed[each] = removed[each.parent]
    else
      removed[each] = drop(each)
    end
    if removed[each] then
      self.subgraph_by_id[each.id] = nil
    end
    return not removed[each]
  end)
end

---Make the node `id` a direct member of `subgraph`. A node is a member of one subgraph at most:
---one that is a member already stays where it is.
---@param subgraph mermaid_text.Subgraph
---@param id string a node of the graph
---@return boolean added
function Graph:add_member(subgraph, id)
  if self.member_of[id] or not self.by_id[id] then
    return false
  end
  self.member_of[id] = subgraph
  subgraph.nodes[#subgraph.nodes + 1] = id
  return true
end

---The subgraph `id`, if the graph has it.
---@param id string
---@return mermaid_text.Subgraph|nil
function Graph:subgraph(id)
  return self.subgraph_by_id[id]
end

---The subgraph the node `id` is a direct member of, or nil for a node at the top.
---@param id string
---@return mermaid_text.Subgraph|nil
function Graph:subgraph_of(id)
  return self.member_of[id]
end

---Whether `inner` is `outer` or nested in it, at any depth.
---@param inner mermaid_text.Subgraph|nil
---@param outer mermaid_text.Subgraph
---@return boolean
function M.within(inner, outer)
  while inner do
    if inner == outer then
      return true
    end
    inner = inner.parent
  end
  return false
end

return M
