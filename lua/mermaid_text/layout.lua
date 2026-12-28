---@brief The layout of a mermaid_text.Graph as a text diagram: boxes in ranks, joined by lines
--- with arrowheads. A layered layout: edges that close a cycle are turned around, every node
--- gets a rank (the longest path that leads to it), an edge over several ranks gets a place of
--- its own in each rank it passes, the ranks are ordered to cross few edges, and the lines are
--- routed in the gaps between the ranks. All of it is worked out on two abstract axes, `m` (the
--- main one, along which the ranks follow each other) and `c` (the cross one, along a rank), and
--- mapped to the canvas at the end, so the four directions share every step.
---
--- Lines are read as flows that never turn back: a line leaves a box, may fork and may join
--- others, and ends in an arrowhead. For that reading to be right, the edges between two ranks are
--- grouped into nets, a net being a set of boxes that all point at the same boxes. A net is one
--- connected set of lines with a single place (a port) on each of its boxes, and two nets never
--- share a line: they only cross, one passing over the other, so a `┼` is always a junction.
--- The edges of a net look alike: the same line (normal, dotted or thick) and the same heads. Edges
--- between the same two nodes are never in one net, so each has a line of its own.
--- An edge without a head at an end joins the box there, as a line leaving it does; one with a
--- head at both ends has none of its ends joined.
---
--- The label of an edge is a vertex of its own, in a rank in the middle of the edge, which is made
--- at least two ranks long for it: the edge's line passes through the label's text, and the rank
--- keeps room around it as for a box, so a label is never on a box, another label or a line of
--- another edge.
---
--- An end of an edge may have a head and a text of its own, next to its box or frame. Top-down, the
--- text is to the right of the line, on the row next to the box: the ports of a side are as far apart
--- as their texts need, and the room of a text that is longer than the box comes after the box. Left to
--- right it is on the line, after the head. The gaps between the ranks, and the blank cells between a
--- frame and what it holds, are long enough for the heads and the texts of the ends there. The edges of
--- a net have the same texts, as they have the same heads.
---
--- A node may have compartments: rows of text under its label, each section of them below a rule that
--- joins the border. They are what is in the box, and count for nothing else than its size.
---
--- An edge from a node to itself (a self-loop) takes no part in the ranks. It leaves its box and comes
--- back on the side at the end of the cross axis (the right one top-down, the bottom one left to
--- right), which no other edge uses. The box is long enough for the loop's two ends, and its place in
--- the rank has room for the loop and its label after the box.
---
--- A note is a box beside its node on the cross axis, also in the node's place in the rank: a left one
--- before the box, a right one after the box and its loops. No line of an edge is there. A dotted line joins
--- the two, in the middle of the box, or past its loops when they are between the two: the box is long enough
--- for both.
---
--- A subgraph is a cluster: its vertices are next to each other in every rank it spans, inside
--- those of the cluster it is nested in, and the clusters nested in one parent keep one order
--- across the ranks. A cluster has a border item at either end of its vertices in each of its
--- ranks, which keeps room for the sides of its frame, and the border items of a side are put in
--- line; the ranks where a cluster starts or ends have a band for the top or the bottom of its
--- frame. So a frame holds its own boxes, and no box, label or point of an edge between other
--- nodes. The frames are drawn first, and lines pass over their borders. An edge to or from a
--- subgraph is laid out as one to or from a node in it, and its line is cut where it meets the
--- frame, so it ends at the frame; one whose other end is in a rank the subgraph spans, beside the
--- frame, is not drawn.
---
--- A region of a subgraph is a cluster too, one without a frame. It spans every rank of the subgraph, so the
--- regions are side by side, in their order, and the left border items of each but the first are
--- where the dashed rule before it runs. The other border items of regions take no room.
---
--- Boxes that no edge starts or ends at, those of one subgraph or those of none, stand in one rank when they
--- fit in ROW_WIDTH columns, top-down and bottom-up. Else they are filled into rows of that width, each in a
--- rank of its own, and are a cluster too: a block without a frame, after all that is beside it. An edge to
--- or from the subgraph they are in is never laid out at one of them, but at a point beside the block.
--- A subgraph that no edge is at, nor at anything in it, is such a box of what is around it, frame and all: it counts
--- in the width of a row, and when there are several rows it goes into one of them.
---
--- In a graph with lanes, each subgraph at the top is a band across the whole diagram: its cluster spans every
--- rank. The cross axis is split into slots that are the same in every rank: one for each lane, in the
--- graph's order, one after each lane for the points of the edges between lanes, and the last one for the
--- nodes in no lane. The slots are placed one by one, only by the nets inside each, and then put side by side: an
--- edge between two lanes does not pull the boxes of either. It crosses a lane it does not end in along a
--- track of a gap, where no box is.
---
--- A subgraph with a direction of its own is laid out by itself, with all that is in it, and drawn on a canvas of its
--- own. The layout around it places it as a box, with a frame and a title around that drawing (a picture). No edge
--- crosses its frame, so the edges around it end at the frame as at any other box. The picture of a region has no frame
--- and no title, and is all that is in the region. The regions of such a subgraph are clusters at the top of its
--- drawing, and the rules between them go on to the frame around the picture. An unconnected subgraph in a row is drawn
--- as a picture too. The rest of this module knows one direction only: M.draw() takes the graph apart and puts the
--- drawings together.

-- On macOS arm64, run this module in LuaJIT's interpreter, not compiled. The layout branches so
-- much that LuaJIT compiles, drops and recompiles its code without end, and there that code is now
-- and then wrong: drawings came out garbled on Neovim 0.11.7 (ksysoev/rubric.nvim#72), and drawing a few
-- thousand diagrams in a row crashed one Neovim in four, 0.11.7 and 0.12.6 alike. It was not seen
-- on other platforms, which keep the compiler: it draws the largest diagrams faster. The other
-- modules a diagram goes through do the same.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Canvas = require("mermaid_text.canvas")
local Graph = require("mermaid_text.graph")
local Parts = require("mermaid_text.graph_parts")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local M = {}

---A place in a rank: a node's box, or a point an edge over several ranks passes through, which
---may hold the edge's label.
---@class mermaid_text.layout.Vertex
---@field id integer its index in the list of vertices
---@field node? mermaid_text.Node nil for a point of a long edge
---@field picture? mermaid_text.layout.Picture what is in the box of a subgraph that is drawn by itself; nil for any other node
---@field sections? mermaid_text.layout.Section[] the compartments of a node that are drawn; nil for a node without any
---@field line? mermaid_text.Line the line of the edge a point is on
---@field label? string[] the lines of the label a point holds
---@field label_m? integer where the label's text starts on the main axis
---@field label_msize? integer the size of the label's text along the main axis
---@field rank integer from 1
---@field order integer its position in its rank, from 1
---@field up mermaid_text.layout.Port[] the ports on the side that faces the rank before
---@field down mermaid_text.layout.Port[] the ports on the side that faces the rank after
---@field csize integer its size along the cross axis, `beside` included
---@field msize integer its size along the main axis
---@field loops? mermaid_text.layout.Loop[] the self-loops of a node; nil for none
---@field beside integer the cells after the box, for its self-loops and the texts of the ends of edges
---@field box_offset integer where its box starts on the cross axis, from `c`: after the notes on its left
---@field box_csize integer the size of its box along the cross axis
---@field notes? mermaid_text.layout.Note[] the notes of a node; nil for none
---@field past_loops? integer where the dotted line of its notes on the right is on the main axis, from the start of its box; nil for one in the middle, without loops
---@field c integer where it starts on the cross axis
---@field m integer where it starts on the main axis
---@field slot integer its place among the lanes and what is between them, the same for all of a lane; 0 in a graph without lanes
---@field cluster? mermaid_text.layout.Cluster the cluster a node is a member of, or a point is inside; nil at the top
---@field border? mermaid_text.layout.Cluster the cluster a border item is a side of
---@field side? "left"|"right" the side of its cluster's block a border item is on
---@field sides? mermaid_text.layout.Sides the sides of an actor that have a border; nil for any other node
---@field cut? boolean a point inside the frame a line is cut short at, which is not drawn (see split_edges())

---A subgraph with a direction of its own, or an unconnected one in a row of a block, drawn by itself.
---@class mermaid_text.layout.Picture
---@field title? string its title on one line; nil when no frame is drawn around it: for a region, and for an unconnected subgraph, whose frame is on its canvas
---@field title_width integer 0 without a title
---@field linked boolean whether an edge is in it
---@field canvas mermaid_text.Canvas what is in its frame
---@field width integer the cells across of that canvas, and of the boxes on it
---@field height integer
---@field boxes mermaid_text.layout.Box[] the boxes on that canvas
---@field frames mermaid_text.layout.Frame[]
---@field notes mermaid_text.layout.NoteBox[]
---@field rules mermaid_text.layout.Rule[] the rules between its regions
---@field x integer where that canvas starts on the one around it, once it is drawn there
---@field y integer

---A rule between two regions at the top of a drawing, from one side of the canvas to the other.
---@class mermaid_text.layout.Rule
---@field at integer its column, or its row when it is horizontal
---@field horizontal boolean
---@field group integer the canvas group of its line

---Which sides of an actor are drawn as a line, as those of a box are. An actor has no border: a line ends at its figure
---or its label. A side where a line would miss both, as there are more of them than fit, has one, and so has the side
---of its self-loops, so that no two lines meet at the actor.
---@class mermaid_text.layout.Sides
---@field up boolean the side that faces the rank before
---@field down boolean the side that faces the rank after
---@field beside boolean the side of the self-loops

---A compartment of a node as it is drawn, below its rule.
---@class mermaid_text.layout.Section
---@field rows string[][] the cells of each row
---@field columns integer[] where each column starts, from the start of the rows
---@field height integer its rows on the canvas, without the rule

---An edge from a node to itself. Its ends are on the side of the box at the end of the cross axis.
---@class mermaid_text.layout.Loop
---@field edge mermaid_text.Edge
---@field m integer where it leaves the box on the main axis, from the start of the box
---@field msize integer the cells it takes along the main axis, its two ends included
---@field csize integer the cells it takes along the cross axis, after the box
---@field turn integer where its line runs along the main axis: its cross position, 1 for the cell next to the box
---@field label_c integer where its label starts on the cross axis, counted as `turn` is
---@field label_width integer the cells of the widest line of its label, 0 without one
---@field label_m integer the cells between either end of the loop and its label, along the main axis

---A note beside a node.
---@class mermaid_text.layout.Note
---@field side "left"|"right"
---@field text string[]
---@field offset integer where it starts on the cross axis, from the `c` of its vertex
---@field csize integer its size along the cross axis, the border included
---@field msize integer its size along the main axis, the border included
---@field m integer where it starts on the main axis

---A subgraph as it is laid out.
---@class mermaid_text.layout.Cluster
---@field subgraph? mermaid_text.Subgraph nil for a block of unconnected boxes
---@field index integer its position in the graph's list of subgraphs; the blocks come after them
---@field rows? mermaid_text.layout.Vertex[][] of a block of unconnected boxes: those of each of its ranks; nil for a subgraph
---@field region boolean whether it is a region of its parent, without a frame
---@field ruled boolean whether a rule runs before it: a region that is not the first
---@field parent? mermaid_text.layout.Cluster nil at the top, where regions are in the drawing of a subgraph with a direction of its own
---@field children mermaid_text.layout.Cluster[]
---@field depth integer 1 for a cluster at the top, one more for each level of nesting
---@field lane boolean it is a lane
---@field slot integer the slot of its vertices
---@field title string its title on one line
---@field title_width integer
---@field first integer the first rank it spans
---@field last integer the last rank it spans
---@field lefts mermaid_text.layout.Vertex[] its left border items, one per rank
---@field rights mermaid_text.layout.Vertex[] its right border items
---@field crossers mermaid_text.layout.Vertex[] its vertices in the rank whose band holds the top side of its frame on the canvas
---@field top_side "up"|"down" the side of those vertices whose lines cross the top side of its frame on the canvas
---@field top integer where its frame starts on the main axis
---@field bottom integer where its frame ends on the main axis
---@field clear_top integer the least blank cells before its frame, when it is in another one that starts in the same rank
---@field clear_bottom integer the least blank cells after its frame, when it is in another one that ends in the same rank
---@field crossed? integer right to left: where the rank after the last gap whose lines cross the top side of its frame starts on the main axis

---An edge as it is laid out: from the lower rank to the higher one.
---@class mermaid_text.layout.Edge
---@field from integer id of the vertex in the lower rank
---@field to integer id of the vertex in the higher rank
---@field reversed boolean the edge points from `to` to `from`
---@field line mermaid_text.Line
---@field upper_head? mermaid_text.Head the head at `from`
---@field lower_head? mermaid_text.Head the head at `to`
---@field upper_text? string the text next to the end at `from`
---@field lower_text? string the text next to the end at `to`
---@field length integer the least number of ranks between `from` and `to`
---@field label? string[] the lines of the edge's label
---@field upper_clip? mermaid_text.layout.Cluster the cluster `from` stands for, when the edge's end there is a subgraph
---@field lower_clip? mermaid_text.layout.Cluster the cluster `to` stands for
---@field lane integer 1, or one more for each edge before it with the same ends, line, heads and texts at its ends
---@field lnum? integer the line of the source it is written on

---The part of an edge between two neighbouring ranks.
---@class mermaid_text.layout.Segment
---@field upper mermaid_text.layout.Vertex the end in the lower rank
---@field lower mermaid_text.layout.Vertex the end in the higher rank
---@field reversed boolean it points at `upper`
---@field line mermaid_text.Line
---@field upper_head? mermaid_text.Head the head of its edge at the upper end, drawn when that end is a node or a frame
---@field lower_head? mermaid_text.Head the head of its edge at the lower end, drawn when that end is a node or a frame
---@field upper_text? string the text of its edge at the upper end, drawn where a head is
---@field lower_text? string the text of its edge at the lower end
---@field upper_clip? mermaid_text.layout.Cluster the cluster whose frame the line ends at instead of its upper vertex
---@field lower_clip? mermaid_text.layout.Cluster the cluster whose frame the line ends at instead of its lower vertex
---@field lane integer the one of its edge

---The lines between two neighbouring ranks that join every vertex of `uppers` to every vertex of
---`lowers`.
---@class mermaid_text.layout.Net
---@field index integer its position among the nets of its gap
---@field group integer its number among all the nets: the canvas group of its lines
---@field reversed boolean its edges point at the upper ends
---@field line mermaid_text.Line
---@field upper_head? mermaid_text.Head the head at its upper ends that are nodes or frames
---@field lower_head? mermaid_text.Head the head at its lower ends that are nodes or frames
---@field upper_text? string the text at its upper ends that are nodes or frames
---@field lower_text? string the text at its lower ends that are nodes or frames
---@field upper_width integer the cells of `upper_text`, 0 without one
---@field lower_width integer the cells of `lower_text`
---@field uppers mermaid_text.layout.Port[]
---@field lowers mermaid_text.layout.Port[]
---@field near? table<integer, mermaid_text.layout.Near> its ports by slot, in a graph with lanes

---The ports of a net in one slot.
---@class mermaid_text.layout.Near
---@field uppers mermaid_text.layout.Port[]
---@field lowers mermaid_text.layout.Port[]

---Where a net touches a vertex.
---@class mermaid_text.layout.Port
---@field vertex mermaid_text.layout.Vertex
---@field net mermaid_text.layout.Net
---@field key number the mean order of the vertices at the net's other end
---@field offset integer along the cross axis, from the start of the vertex
---@field clip? mermaid_text.layout.Cluster the cluster whose frame its line ends at, short of the vertex
---@field inset? integer at a side of an actor without a border: how far inside its box the last cell of the line, or its head, is: 0 for the first cell of the box

---A piece of a net that takes one track of its gap: stubs to the ports of the upper rank,
---stubs to the ports of the lower rank, and the line along the track that joins them. A net is
---one part, or two joined by a link when its stubs would run over another net's.
---@class mermaid_text.layout.Part
---@field net mermaid_text.layout.Net
---@field ups mermaid_text.layout.Port[]
---@field downs mermaid_text.layout.Port[]
---@field link? integer cross position of the line that joins the two parts of a net
---@field before? mermaid_text.layout.Part the part that must be on an earlier track (the other part of the net)
---@field track? integer from 1; nil for a part that is one straight line

---The numbers that differ between top-down and left-to-right diagrams.
---@class mermaid_text.layout.Metrics
---@field horizontal boolean the ranks follow each other along x
---@field port_step integer the distance between two ports of a box's side
---@field node_gap integer the room between two boxes of a rank
---@field line_gap integer the room between a line and its neighbour in a rank
---@field min_gap integer the least room between two ranks
---@field lead integer rows of a gap kept free before its tracks

---A box as it was drawn.
---@class mermaid_text.layout.Box
---@field id string the node's id
---@field x integer
---@field y integer
---@field width integer
---@field height integer

---The frame of a subgraph as it was drawn.
---@class mermaid_text.layout.Frame
---@field id string the subgraph's id
---@field x integer
---@field y integer
---@field width integer
---@field height integer

---A note as it was drawn.
---@class mermaid_text.layout.NoteBox
---@field id string the id of its node
---@field side "left"|"right"
---@field text string[]
---@field x integer
---@field y integer
---@field width integer
---@field height integer

-- How many times the ranks are ordered and placed again, down and up.
local ORDER_ROUNDS = 6
local PLACE_ROUNDS = 8
-- The columns that boxes in line, and so straight lines, are worth, top-down and bottom-up: an earlier round of placing
-- the ranks is kept only when it saves more. From 4 on, a graph whose boxes drift could get wider with more rounds.
local STRAIGHT_WORTH = 2
-- How many times the border items of the frames may be put in line before the layout gives up:
-- far more than any diagram needs, so a layout that would not settle fails instead of hanging. Frames
-- side by side can take a round each, so many of them are given more rounds.
local ALIGN_ROUNDS = 200
local ALIGN_ROUNDS_PER_FRAME = 4
-- The blank cells between the side of a frame and what it holds.
local FRAME_PAD = 1
-- The cells between a line and the text of its end beside it, the first cell of the text included.
local TEXT_STEP = 2
-- The blank cells between two self-loops of a box, along its side.
local LOOP_GAP = 1
-- The dotted line between a box and its note, by whether the ranks follow each other along x: the note is then
-- above or below the box, else beside it. The room between the two is its length, but for the loops there.
local NOTE_JOINS = { [true] = "┆", [false] = "┄" }
local NOTE_GAP = { [true] = 1, [false] = 2 }
-- The rows of the stick figure of an actor, and its cells across.
local FIGURE_SIZE = 3
-- The blank cells between two columns of a compartment.
local COLUMN_GAP = 2
-- The columns a row of unconnected boxes may take, top-down and bottom-up. A wider box has a row of its own.
local ROW_WIDTH = 120

---What a shape adds to a box: cells across and down for its extra lines, and how far from the
---ends of a side a port must stay, on the top and bottom sides and on the left and right ones,
---so it does not land on a corner or a part of the border that is no straight line.
---@class mermaid_text.layout.ShapeMetrics
---@field width integer
---@field height integer
---@field across integer the margin on the top and the bottom side
---@field down integer the margin on the left and the right side
---@field bare? { across: integer, down: integer } of a shape without a border or a label, a single row or column: its least width in a row, its least height in a column

---@type table<mermaid_text.Shape, mermaid_text.layout.ShapeMetrics>
local SHAPES = {
  rect = { width = 0, height = 0, across = 1, down = 1 },
  round = { width = 0, height = 0, across = 1, down = 1 },
  stadium = { width = 0, height = 0, across = 1, down = 1 },
  rhombus = { width = 0, height = 0, across = 1, down = 1 },
  -- The inner sides of a subroutine, and the line under the top of a cylinder.
  subroutine = { width = 2, height = 0, across = 2, down = 1 },
  cylinder = { width = 0, height = 1, across = 1, down = 2 },
  -- The corners are inset by a cell.
  circle = { width = 0, height = 0, across = 2, down = 1 },
  hexagon = { width = 0, height = 0, across = 2, down = 1 },
  start = { width = 0, height = 0, across = 0, down = 0, bare = { across = 1, down = 1 } },
  ["end"] = { width = 0, height = 0, across = 0, down = 0, bare = { across = 1, down = 1 } },
  -- A bar goes on past the lines at its ends.
  bar = { width = 0, height = 0, across = 1, down = 1, bare = { across = 7, down = 3 } },
  -- An actor has no border, but keeps the cells of its sides: its label is a cell away from what is beside it. Above
  -- and below it has a row more only for a side with a border (see size_actor()).
  actor = { width = 0, height = FIGURE_SIZE - 2, across = 2, down = 0 },
}

---@type mermaid_text.layout.Metrics
local VERTICAL = { horizontal = false, port_step = 2, node_gap = 3, line_gap = 2, min_gap = 2, lead = 0 }
---@type mermaid_text.layout.Metrics
local HORIZONTAL = { horizontal = true, port_step = 1, node_gap = 1, line_gap = 1, min_gap = 3, lead = 1 }

---@param node? mermaid_text.Node
---@param id integer
---@return mermaid_text.layout.Vertex
local function new_vertex(node, id)
  return {
    id = id,
    node = node,
    rank = 1,
    order = 0,
    up = {},
    down = {},
    csize = 1,
    msize = 0,
    beside = 0,
    slot = 0,
    box_offset = 0,
    box_csize = 1,
    c = 0,
    m = 0,
  }
end

---A cluster without a parent.
---@param index integer
---@param title string
---@param title_width integer
---@return mermaid_text.layout.Cluster
local function new_cluster(index, title, title_width)
  return {
    index = index,
    region = false,
    ruled = false,
    children = {},
    depth = 1,
    lane = false,
    slot = 0,
    title = title,
    title_width = title_width,
    first = math.huge,
    last = -math.huge,
    lefts = {},
    rights = {},
    crossers = {},
    top_side = "up",
    top = 0,
    bottom = 0,
    clear_top = 1,
    clear_bottom = 1,
  }
end

---Whether `cluster` is drawn as a frame: a region and a block of unconnected boxes are not.
---@param cluster mermaid_text.layout.Cluster
---@return boolean
local function has_frame(cluster)
  return not cluster.region and not cluster.rows
end

---The clusters of the subgraphs of `graph`, in the graph's order, and the cluster of each subgraph.
---@param graph mermaid_text.Graph
---@param measure mermaid_text.Measure
---@return mermaid_text.layout.Cluster[]
---@return table<mermaid_text.Subgraph, mermaid_text.layout.Cluster>
local function make_clusters(graph, measure)
  ---@type mermaid_text.layout.Cluster[]
  local clusters = {}
  ---@type table<mermaid_text.Subgraph, mermaid_text.layout.Cluster>
  local by_subgraph = {}
  for index, subgraph in ipairs(graph.subgraphs) do
    local title = table.concat(subgraph.title, " ")
    local cluster = new_cluster(index, title, measure.width(title))
    cluster.subgraph = subgraph
    cluster.region = subgraph.region == true
    clusters[index] = cluster
    by_subgraph[subgraph] = cluster
  end
  local lanes, regions = 0, 0
  -- A subgraph comes after its parent: the parent's depth and slot are known.
  for _, cluster in ipairs(clusters) do
    local parent = cluster.subgraph.parent and by_subgraph[cluster.subgraph.parent]
    if parent then
      cluster.parent = parent
      cluster.depth = parent.depth + 1
      cluster.ruled = cluster.region and #parent.children > 0
      cluster.slot = parent.slot
      parent.children[#parent.children + 1] = cluster
    elseif graph.lanes then
      lanes = lanes + 1
      cluster.lane = true
      -- The odd slots are between the lanes.
      cluster.slot = 2 * lanes
    elseif cluster.region then
      cluster.ruled = regions > 0
      regions = regions + 1
    end
  end
  return clusters, by_subgraph
end

---Whether `inner` is `outer` or nested in it.
---@param inner mermaid_text.layout.Cluster|nil
---@param outer mermaid_text.layout.Cluster
---@return boolean
local function inside(inner, outer)
  while inner do
    if inner == outer then
      return true
    end
    inner = inner.parent
  end
  return false
end

---The nodes an edge to or from the subgraph `subgraph` may be laid out to or from, by vertex id:
---its members at any depth in the graph's order, first those that no other member points at
---(for an edge to it, `way` "in") or that point at no other member (for one from it, "out").
---@param graph mermaid_text.Graph
---@param ids table<string, integer> the vertex id of each node
---@param subgraph mermaid_text.Subgraph
---@param way "in"|"out"
---@return integer[]
local function stand_ins(graph, ids, subgraph, way)
  ---@type table<string, boolean>
  local members = {}
  for _, node in ipairs(graph.nodes) do
    members[node.id] = Graph.within(graph:subgraph_of(node.id), subgraph)
  end
  ---@type table<string, boolean>
  local linked = {}
  for _, edge in ipairs(graph.edges) do
    if edge.from ~= edge.to and members[edge.from] and members[edge.to] then
      linked[way == "in" and edge.to or edge.from] = true
    end
  end
  local first, rest = {}, {}
  for _, node in ipairs(graph.nodes) do
    if members[node.id] then
      table.insert(linked[node.id] and rest or first, ids[node.id])
    end
  end
  return util.extend(first, rest)
end

---Turn `edge` around: its ends change places, and it points the other way.
---@param edge mermaid_text.layout.Edge
local function turn(edge)
  edge.reversed = not edge.reversed
  edge.from, edge.to = edge.to, edge.from
  edge.upper_head, edge.lower_head = edge.lower_head, edge.upper_head
  edge.upper_text, edge.lower_text = edge.lower_text, edge.upper_text
  edge.upper_clip, edge.lower_clip = edge.lower_clip, edge.upper_clip
end

---The edges of `graph` between vertex ids, the ones that close a cycle turned around: found
---as the edges that lead back to a node still being visited, walking from the nodes in source
---order. An end that is a subgraph is laid out as one of its nodes (see stand_ins()), one that no
---other edge joins to the other end; the edge keeps the cluster to end its line at. The edges from a
---node to itself are not among them: they go to the loops of its vertex.
---@param graph mermaid_text.Graph
---@param by_subgraph table<mermaid_text.Subgraph, mermaid_text.layout.Cluster>
---@param pictures table<string, mermaid_text.layout.Picture> by node id
---@return mermaid_text.layout.Vertex[] vertices one per node, in source order
---@return mermaid_text.layout.Edge[]
local function orient(graph, by_subgraph, pictures)
  ---@type mermaid_text.layout.Vertex[]
  local vertices = {}
  ---@type table<string, integer>
  local ids = {}
  for index, node in ipairs(graph.nodes) do
    vertices[index] = new_vertex(node, index)
    local subgraph = graph:subgraph_of(node.id)
    vertices[index].cluster = subgraph and by_subgraph[subgraph]
    vertices[index].picture = pictures[node.id]
    ids[node.id] = index
  end
  -- The pairs of vertices an edge joins already: an edge to a subgraph takes another pair when it
  -- can. Its line is cut short at the frame (see split_edges()), so it is still told apart from
  -- the other edge's.
  ---@type table<string, boolean>
  local joined = {}
  local function pair(a, b)
    return math.min(a, b) .. "," .. math.max(a, b)
  end
  for _, edge in ipairs(graph.edges) do
    if ids[edge.from] and ids[edge.to] then
      joined[pair(ids[edge.from], ids[edge.to])] = true
    end
  end
  ---@type mermaid_text.layout.Edge[]
  local edges = {}
  ---@type table<integer, mermaid_text.layout.Edge[]>
  local leaving = {}
  -- How many edges there are of each look between two ends.
  ---@type table<string, integer>
  local lanes = {}
  ---@param edge mermaid_text.Edge
  local function add(edge)
    local from, to = ids[edge.from], ids[edge.to]
    local from_subgraph, to_subgraph = graph:subgraph(edge.from), graph:subgraph(edge.to)
    if from_subgraph or to_subgraph then
      local froms = from_subgraph and stand_ins(graph, ids, from_subgraph, "out") or { from }
      local tos = to_subgraph and stand_ins(graph, ids, to_subgraph, "in") or { to }
      from, to = froms[1], tos[1]
      local found = false
      for _, a in ipairs(froms) do
        for _, b in ipairs(tos) do
          if not found and not joined[pair(a, b)] then
            from, to, found = a, b, true
          end
        end
      end
      joined[pair(from, to)] = true
    end
    local alike = table.concat({
      edge.from,
      edge.to,
      edge.line,
      edge.tail or "",
      edge.head or "",
      edge.tail_label or "",
      edge.head_label or "",
    }, "\0")
    lanes[alike] = (lanes[alike] or 0) + 1
    ---@type mermaid_text.layout.Edge
    local laid_out = {
      from = from,
      to = to,
      reversed = false,
      line = edge.line,
      upper_head = edge.tail,
      lower_head = edge.head,
      upper_text = edge.tail_label,
      lower_text = edge.head_label,
      -- A label needs a rank of its own between the two nodes.
      length = edge.label and math.max(edge.length, 2) or edge.length,
      label = edge.label,
      upper_clip = from_subgraph and by_subgraph[from_subgraph],
      lower_clip = to_subgraph and by_subgraph[to_subgraph],
      lane = lanes[alike],
      lnum = edge.lnum,
    }
    edges[#edges + 1] = laid_out
    leaving[from] = leaving[from] or {}
    table.insert(leaving[from], laid_out)
  end
  for _, edge in ipairs(graph.edges) do
    local id = ids[edge.from]
    if id and edge.from == edge.to then
      local vertex = vertices[id]
      vertex.loops = vertex.loops or {}
      table.insert(
        vertex.loops,
        { edge = edge, m = 0, msize = 0, csize = 0, turn = 0, label_c = 0, label_width = 0, label_m = 0 }
      )
    else
      add(edge)
    end
  end
  ---@type table<integer, "open"|"done">
  local state = {}
  local function visit(id)
    state[id] = "open"
    for _, edge in ipairs(leaving[id] or {}) do
      if state[edge.to] == "open" then
        edge.reversed = true
      elseif not state[edge.to] then
        visit(edge.to)
      end
    end
    state[id] = "done"
  end
  for id = 1, #vertices do
    if not state[id] then
      visit(id)
    end
  end
  for _, edge in ipairs(edges) do
    if edge.reversed then
      edge.reversed = false
      turn(edge)
    end
  end
  return vertices, edges
end

---Put the boxes that no edge starts or ends at in rows, when those of a subgraph, or those of none, do not fit in
---ROW_WIDTH columns side by side: they become the members of a block, a new cluster in the one they were in. The
---rows are filled in the order of the graph, and read from the top of the canvas down.
---@param graph mermaid_text.Graph drawn top-down or bottom-up, without lanes
---@param vertices mermaid_text.layout.Vertex[] the vertices of the nodes
---@param clusters mermaid_text.layout.Cluster[] the blocks are added to it
---@param fill fun(boxes: mermaid_text.layout.Vertex[]): mermaid_text.layout.Vertex[][] the rows of a list of boxes
---@return mermaid_text.layout.Cluster[] blocks
local function make_blocks(graph, vertices, clusters, fill)
  ---@type table<string, boolean>
  local connected = {}
  for _, edge in ipairs(graph.edges) do
    connected[edge.from], connected[edge.to] = true, true
  end
  ---@type { parent?: mermaid_text.layout.Cluster, boxes: mermaid_text.layout.Vertex[] }[]
  local groups = {}
  ---@type table<mermaid_text.layout.Cluster|"top", { parent?: mermaid_text.layout.Cluster, boxes: mermaid_text.layout.Vertex[] }>
  local group_of = {}
  for _, vertex in ipairs(vertices) do
    if not connected[vertex.node.id] then
      local key = vertex.cluster or "top"
      if not group_of[key] then
        group_of[key] = { parent = vertex.cluster, boxes = {} }
        groups[#groups + 1] = group_of[key]
      end
      table.insert(group_of[key].boxes, vertex)
    end
  end
  ---@type mermaid_text.layout.Cluster[]
  local blocks = {}
  for _, group in ipairs(groups) do
    local rows = fill(group.boxes)
    if #rows > 1 then
      local block = new_cluster(#clusters + 1, "", 0)
      block.rows = {}
      for index = 1, #rows do
        -- The ranks of a bottom-up diagram go up the canvas.
        local row = rows[graph.direction == "BT" and #rows + 1 - index or index]
        block.rows[index] = row
        for _, vertex in ipairs(row) do
          vertex.cluster = block
        end
      end
      local parent = group.parent
      if parent then
        block.parent = parent
        block.depth = parent.depth + 1
        parent.children[#parent.children + 1] = block
      end
      clusters[#clusters + 1] = block
      blocks[#blocks + 1] = block
    end
  end
  return blocks
end

---Give every vertex its rank: the highest rank that points at it plus the length of that edge,
---one for most edges. A vertex nothing points at then moves next to the first one it points at,
---so its edges are short. The rows of a block of unconnected boxes follow each other as if edges led from
---each to the next, and move together.
---
---An edge to or from a subgraph keeps its other end out of the ranks the subgraph spans: after
---all of the subgraph's nodes for an edge from it, before them for one to it, so that its line can
---be cut at the frame (see split_edges()). It does so through two gates of the subgraph's
---cluster, ranked like vertices: one that every node in it points at (its exit) and one that
---points at every node in it (its entry), both at no distance. These edges are taken after the
---others, in source order: one that would close a cycle through a gate is turned around when
---that closes none, as a frame can only be after or before the other end, not both. One that
---closes a cycle either way keeps only the rank of its own vertices, and the layout gives up on it.
---@param vertices mermaid_text.layout.Vertex[] the vertices of the nodes
---@param edges mermaid_text.layout.Edge[] without cycles; an edge to or from a subgraph may be turned around
---@param blocks mermaid_text.layout.Cluster[] the blocks of unconnected boxes
local function assign_ranks(vertices, edges, blocks)
  local count = #vertices
  local ranks, waiting, entering = {}, {}, {}
  ---@type table<integer, { to: integer, length: integer }[]>
  local leaving = {}
  for id = 1, count do
    ranks[id], waiting[id], leaving[id], entering[id] = 1, 0, {}, 0
  end
  local function link(from, to, length)
    waiting[to] = waiting[to] + 1
    entering[to] = entering[to] + 1
    table.insert(leaving[from], { to = to, length = length })
  end
  for _, edge in ipairs(edges) do
    if not edge.upper_clip and not edge.lower_clip then
      link(edge.from, edge.to, edge.length)
    end
  end
  for _, block in ipairs(blocks) do
    for index = 2, #block.rows do
      for _, before in ipairs(block.rows[index - 1]) do
        for _, vertex in ipairs(block.rows[index]) do
          link(before.id, vertex.id, 1)
        end
      end
    end
  end
  ---@type table<mermaid_text.layout.Cluster, table<"exit"|"entry", integer>>
  local gates = {}
  ---@param cluster mermaid_text.layout.Cluster
  ---@param way "exit"|"entry"
  ---@return integer
  local function gate(cluster, way)
    gates[cluster] = gates[cluster] or {}
    if not gates[cluster][way] then
      count = count + 1
      ranks[count], waiting[count], leaving[count], entering[count] = 1, 0, {}, 0
      gates[cluster][way] = count
      for id, vertex in ipairs(vertices) do
        if inside(vertex.cluster, cluster) then
          if way == "exit" then
            link(id, count, 0)
          else
            link(count, id, 0)
          end
        end
      end
    end
    return gates[cluster][way]
  end
  ---Whether a path leads from `from` to `to`.
  local function reaches(from, to)
    local seen, stack = { [from] = true }, { from }
    while #stack > 0 do
      local id = table.remove(stack)
      if id == to then
        return true
      end
      for _, next in ipairs(leaving[id]) do
        if not seen[next.to] then
          seen[next.to] = true
          stack[#stack + 1] = next.to
        end
      end
    end
    return false
  end
  ---Link the ends of `edge` through the gates of its clusters, unless that closes a cycle.
  ---@param edge mermaid_text.layout.Edge
  ---@return boolean linked
  local function link_gates(edge)
    local from = edge.upper_clip and gate(edge.upper_clip, "exit") or edge.from
    local to = edge.lower_clip and gate(edge.lower_clip, "entry") or edge.to
    if reaches(to, from) then
      return false
    end
    link(from, to, edge.length)
    return true
  end
  for _, edge in ipairs(edges) do
    if edge.upper_clip or edge.lower_clip then
      if not link_gates(edge) then
        turn(edge)
        if not link_gates(edge) then
          -- The other edges hold no cycle, so one way at least closes none.
          if reaches(edge.to, edge.from) then
            turn(edge)
          end
          link(edge.from, edge.to, edge.length)
        end
      end
    end
  end
  local ready = {}
  for id = 1, count do
    if waiting[id] == 0 then
      ready[#ready + 1] = id
    end
  end
  local done = 0
  while done < #ready do
    done = done + 1
    local id = ready[done]
    for _, next in ipairs(leaving[id]) do
      local to = next.to
      ranks[to] = math.max(ranks[to], ranks[id] + next.length)
      waiting[to] = waiting[to] - 1
      if waiting[to] == 0 then
        ready[#ready + 1] = to
      end
    end
  end
  ---The last rank the vertex `id` can be in, for those it points at.
  ---@param id integer
  ---@return integer
  local function nearest(id)
    local rank = math.huge
    for _, next in ipairs(leaving[id]) do
      rank = math.min(rank, ranks[next.to] - next.length)
    end
    return rank
  end
  for id, vertex in ipairs(vertices) do
    local in_block = vertex.cluster and vertex.cluster.rows
    if not in_block and entering[id] == 0 and #leaving[id] > 0 then
      ranks[id] = nearest(id)
    end
    vertex.rank = ranks[id]
  end
  for _, block in ipairs(blocks) do
    -- Only the gates of the subgraphs it is in are linked to a block: the same ones to all of a row.
    local last = block.rows[#block.rows][1].id
    if entering[block.rows[1][1].id] == 0 and #leaving[last] > 0 then
      local shift = nearest(last) - ranks[last]
      for _, row in ipairs(block.rows) do
        for _, vertex in ipairs(row) do
          vertex.rank = vertex.rank + shift
        end
      end
    end
  end
end

---Give the vertices of the nodes their slots: the one of their lane, or the last one.
---@param vertices mermaid_text.layout.Vertex[]
---@param clusters mermaid_text.layout.Cluster[] with lanes
local function assign_slots(vertices, clusters)
  local last = 0
  for _, cluster in ipairs(clusters) do
    last = math.max(last, cluster.slot)
  end
  for _, vertex in ipairs(vertices) do
    vertex.slot = vertex.cluster and vertex.cluster.slot or last + 2
  end
end

---The slot of the points of an edge that leads from the slot `from` to the slot `to`: the one next to `from`
---on the way, between two lanes.
---@param from integer
---@param to integer
---@return integer
local function slot_between(from, to)
  if from == to then
    return from
  end
  return from < to and from + 1 or from - 1
end

---Give every cluster the ranks it spans: those of its nodes and of the nodes nested in it. A lane spans
---all of them, and a region those of the cluster it is a region of, or all of them at the top.
---@param vertices mermaid_text.layout.Vertex[] the vertices of the nodes, ranked
---@param clusters mermaid_text.layout.Cluster[]
local function span_clusters(vertices, clusters)
  local last = 1
  for _, vertex in ipairs(vertices) do
    local cluster = vertex.cluster
    while cluster do
      cluster.first = math.min(cluster.first, vertex.rank)
      cluster.last = math.max(cluster.last, vertex.rank)
      cluster = cluster.parent
    end
    last = math.max(last, vertex.rank)
  end
  for _, cluster in ipairs(clusters) do
    if cluster.lane then
      cluster.first, cluster.last = 1, last
    end
  end
  for _, cluster in ipairs(clusters) do
    if cluster.region then
      local parent = cluster.parent
      cluster.first, cluster.last = parent and parent.first or 1, parent and parent.last or last
    end
  end
end

---The innermost cluster that holds both `a` and `b`, or nil for the top.
---@param a mermaid_text.layout.Cluster|nil
---@param b mermaid_text.layout.Cluster|nil
---@return mermaid_text.layout.Cluster|nil
local function common_cluster(a, b)
  while a and not inside(b, a) do
    a = a.parent
  end
  return a
end

---Cut every edge into segments between neighbouring ranks, with a new vertex in each rank the
---edge passes. The label of an edge is on the vertex in its middle rank. The points of an edge
---are inside the innermost cluster that holds both its ends.
---
---An end that stands for a subgraph is laid out at one of its nodes, but its line must read as
---ending at the frame: it is cut where it first meets the frame on its way from the other end.
---So the line only covers the ranks after the last one the subgraph spans (before the first, at
---the lower end), and starts from the node there or, when the node is in an earlier rank, from a
---point of the subgraph's own in its last rank, which is not drawn: only the segment that leaves
---it is, from one cell outside the frame. When the other end is in a rank the subgraph spans, the
---line cannot meet the frame from outside its ranks, and the edge cannot be drawn. A box in a block of
---unconnected ones is never the end of a line: it would grow for the line, and be pulled out of its row. A
---point of the subgraph's own is there instead, whatever the box's rank: one for all the lines into the
---subgraph and one for all those out of it, so that they join and fork as they do at a box.
---@param vertices mermaid_text.layout.Vertex[] the new vertices are added to it
---@param edges mermaid_text.layout.Edge[]
---@return mermaid_text.layout.Segment[][]|nil gaps the segments after each rank, by rank; nil for an edge that cannot be drawn
---@return mermaid_text.Error|nil err
local function split_edges(vertices, edges)
  local last_rank = 1
  for _, vertex in ipairs(vertices) do
    last_rank = math.max(last_rank, vertex.rank)
  end
  ---@type mermaid_text.layout.Segment[][]
  local gaps = {}
  for rank = 1, last_rank - 1 do
    gaps[rank] = {}
  end
  ---A point of `edge` in `rank`, inside `cluster`.
  ---@param edge mermaid_text.layout.Edge
  ---@param rank integer
  ---@param cluster mermaid_text.layout.Cluster|nil
  ---@param slot integer
  ---@return mermaid_text.layout.Vertex
  local function new_point(edge, rank, cluster, slot)
    local point = new_vertex(nil, #vertices + 1)
    point.rank = rank
    point.line = edge.line
    point.cluster = cluster
    point.slot = slot
    vertices[#vertices + 1] = point
    return point
  end
  ---@param vertex mermaid_text.layout.Vertex
  ---@return boolean
  local function in_block(vertex)
    return vertex.cluster ~= nil and vertex.cluster.rows ~= nil
  end
  ---@type table<mermaid_text.layout.Cluster, table<integer, mermaid_text.layout.Vertex>>
  local shared = {}
  ---The point in `rank` that `cluster` has for `edge` instead of the node `vertex`.
  ---@param edge mermaid_text.layout.Edge
  ---@param rank integer
  ---@param cluster mermaid_text.layout.Cluster
  ---@param vertex mermaid_text.layout.Vertex
  ---@return mermaid_text.layout.Vertex
  local function cut_point(edge, rank, cluster, vertex)
    local points = shared[cluster] or {}
    local point = in_block(vertex) and points[rank] or new_point(edge, rank, cluster, vertex.slot)
    point.cut = true
    if in_block(vertex) then
      points[rank] = point
      shared[cluster] = points
    end
    return point
  end
  for _, edge in ipairs(edges) do
    local first, last = vertices[edge.from], vertices[edge.to]
    local upper_clip, lower_clip = edge.upper_clip, edge.lower_clip
    -- The ranks the line is drawn over, from the frames at its ends.
    local top = upper_clip and upper_clip.last or first.rank
    local bottom = lower_clip and lower_clip.first or last.rank
    -- The ranking keeps a rank between the two for a label when it can (see assign_ranks()).
    if top >= bottom or (edge.label and bottom - top < 2) then
      local unfit = errors.unsupported("a link to a subgraph would not end at its frame")
      return nil, edge.lnum and errors.at_line(unfit, edge.lnum) or unfit
    end
    local middle = math.floor((top + bottom) / 2)
    local head, tail = first, last
    if top > first.rank or in_block(first) then
      head = cut_point(edge, top, upper_clip --[[@as mermaid_text.layout.Cluster]], first)
    end
    if bottom < last.rank or in_block(last) then
      tail = cut_point(edge, bottom, lower_clip --[[@as mermaid_text.layout.Cluster]], last)
    end
    local cluster = common_cluster(first.cluster, last.cluster)
    local slot = slot_between(first.slot, last.slot)
    local upper = head
    ---@param lower mermaid_text.layout.Vertex
    local function add(lower)
      table.insert(gaps[lower.rank - 1], {
        upper = upper,
        lower = lower,
        reversed = edge.reversed,
        line = edge.line,
        upper_head = edge.upper_head,
        lower_head = edge.lower_head,
        upper_text = edge.upper_text,
        lower_text = edge.lower_text,
        upper_clip = upper == head and upper_clip or nil,
        lower_clip = lower == tail and lower_clip or nil,
        lane = edge.lane,
      })
      upper = lower
    end
    for rank = top + 1, bottom - 1 do
      local point = new_point(edge, rank, cluster, slot)
      point.label = rank == middle and edge.label or nil
      add(point)
    end
    add(tail)
  end
  return gaps
end

---Add the border items of the lanes, or of all the other clusters: one on either side in each rank a cluster
---spans. Those of the lanes come later (see place_slots()): nothing needs them to order the ranks, and there
---are many, as a lane spans every rank.
---@param vertices mermaid_text.layout.Vertex[] the new vertices are added to it
---@param clusters mermaid_text.layout.Cluster[]
---@param lanes boolean
local function add_borders(vertices, clusters, lanes)
  for _, cluster in ipairs(clusters) do
    for rank = cluster.first, cluster.lane == lanes and cluster.last or 0 do
      for _, side in ipairs({ "left", "right" }) do
        local border = new_vertex(nil, #vertices + 1)
        border.rank = rank
        border.border = cluster
        border.side = side
        border.slot = cluster.slot
        if not has_frame(cluster) and not (side == "left" and cluster.ruled) then
          border.csize = 0
        end
        vertices[#vertices + 1] = border
        table.insert(side == "left" and cluster.lefts or cluster.rights, border)
      end
    end
  end
end

---The vertices of each rank, in the order they were made: the nodes in source order, then the
---points of long edges, then the border items.
---@param vertices mermaid_text.layout.Vertex[]
---@return mermaid_text.layout.Vertex[][]
local function rank_lists(vertices)
  ---@type mermaid_text.layout.Vertex[][]
  local ranks = {}
  for _, vertex in ipairs(vertices) do
    ranks[vertex.rank] = ranks[vertex.rank] or {}
    table.insert(ranks[vertex.rank], vertex)
    vertex.order = #ranks[vertex.rank]
  end
  return ranks
end

---The number of pairs of segments that cross, over all gaps.
---@param gaps mermaid_text.layout.Segment[][]
---@return integer
local function count_crossings(gaps)
  local count = 0
  for _, segments in ipairs(gaps) do
    for first = 1, #segments - 1 do
      local a = segments[first]
      for second = first + 1, #segments do
        local b = segments[second]
        if (a.upper.order - b.upper.order) * (a.lower.order - b.lower.order) < 0 then
          count = count + 1
        end
      end
    end
  end
  return count
end

---The cluster whose block holds `vertex` in its rank: the one of a node or a point, or the one a
---border item is a side of.
---@param vertex mermaid_text.layout.Vertex
---@return mermaid_text.layout.Cluster|nil
local function home(vertex)
  return vertex.border or vertex.cluster
end

---A thing to sort in the block of a cluster: a vertex, or the block of a cluster nested in it.
---@class mermaid_text.layout.Item
---@field slot integer the slot of its vertices, which comes before the key
---@field key number
---@field order integer the order of its first vertex, which breaks ties
---@field vertex? mermaid_text.layout.Vertex
---@field cluster? mermaid_text.layout.Cluster
---@field members? mermaid_text.layout.Vertex[] the vertices of a nested block, in their order

---Sort a rank by `keys`, keeping the vertices of each cluster next to each other, nested as the
---clusters are, with its border items at either end: the vertices and the nested blocks of a
---block are sorted by slot, then by key, a nested block by the mean key of its vertices. A block of
---unconnected boxes comes after them, and its own boxes stay in the order of the graph.
---@param rank mermaid_text.layout.Vertex[]
---@param keys table<integer, number> by vertex id
---@param places? table<mermaid_text.layout.Cluster, integer> an order the nested blocks of each block must be in, which they take in the places the sorting gave the blocks
local function arrange(rank, keys, places)
  ---@param cluster mermaid_text.layout.Cluster|nil
  ---@param members mermaid_text.layout.Vertex[]
  ---@param out mermaid_text.layout.Vertex[]
  local function block(cluster, members, out)
    ---@type mermaid_text.layout.Item[]
    local items = {}
    ---@type table<mermaid_text.layout.Cluster, mermaid_text.layout.Item>
    local nested = {}
    local left, right
    for _, vertex in ipairs(members) do
      local own = home(vertex)
      if cluster and vertex.border == cluster then
        if vertex.side == "left" then
          left = vertex
        else
          right = vertex
        end
      elseif own == cluster then
        local key = cluster and cluster.rows and vertex.id or keys[vertex.id]
        items[#items + 1] = { slot = vertex.slot, key = key, order = vertex.order, vertex = vertex }
      else
        -- The cluster nested directly in this one on the way to the vertex's own.
        local child = own --[[@as mermaid_text.layout.Cluster]]
        while child.parent ~= cluster do
          child = child.parent --[[@as mermaid_text.layout.Cluster]]
        end
        local item = nested[child]
        if not item then
          item = { slot = vertex.slot, key = 0, order = vertex.order, cluster = child, members = {} }
          nested[child] = item
          items[#items + 1] = item
        end
        table.insert(item.members, vertex)
      end
    end
    for _, item in ipairs(items) do
      if item.members then
        -- By the vertices that have a place to go, unless the block has border items only.
        local sum, count, all = 0, 0, 0
        for _, vertex in ipairs(item.members) do
          all = all + keys[vertex.id]
          if not vertex.border then
            sum, count = sum + keys[vertex.id], count + 1
          end
        end
        item.key = item.cluster.rows and math.huge or count > 0 and sum / count or all / #item.members
      end
    end
    table.sort(items, function(a, b)
      if a.slot ~= b.slot then
        return a.slot < b.slot
      end
      if a.key ~= b.key then
        return a.key < b.key
      end
      return a.order < b.order
    end)
    if places then
      local slots, blocks = {}, {}
      for index, item in ipairs(items) do
        if item.cluster then
          slots[#slots + 1], blocks[#blocks + 1] = index, item
        end
      end
      table.sort(blocks, function(a, b)
        return places[a.cluster] < places[b.cluster]
      end)
      for index, slot in ipairs(slots) do
        items[slot] = blocks[index]
      end
    end
    if left then
      out[#out + 1] = left
    end
    for _, item in ipairs(items) do
      if item.vertex then
        out[#out + 1] = item.vertex
      else
        block(item.cluster, item.members --[[@as mermaid_text.layout.Vertex[] ]], out)
      end
    end
    if right then
      out[#out + 1] = right
    end
  end
  ---@type mermaid_text.layout.Vertex[]
  local out = {}
  block(nil, rank, out)
  for order, vertex in ipairs(out) do
    rank[order] = vertex
    vertex.order = order
  end
end

---Put the nested blocks of each cluster, and the blocks at the top, in one order in every rank:
---by where they are in the ranks they span, on average, the lanes by their slots, and regions as they are
---in the graph; a block of unconnected boxes is after the others. Two clusters that changed places from one rank to the next would have frames that cross.
---@param ranks mermaid_text.layout.Vertex[][]
---@param clusters mermaid_text.layout.Cluster[]
local function settle_clusters(ranks, clusters)
  ---@type table<mermaid_text.layout.Cluster, number>
  local sums = {}
  ---@type table<mermaid_text.layout.Cluster, integer>
  local counts = {}
  for _, rank in ipairs(ranks) do
    ---@type table<mermaid_text.layout.Cluster, boolean>
    local seen = {}
    for index, vertex in ipairs(rank) do
      local cluster = home(vertex)
      -- Where its block starts: its first vertex, and the first of every cluster it is in.
      while cluster and not seen[cluster] do
        seen[cluster] = true
        sums[cluster] = (sums[cluster] or 0) + index / #rank
        counts[cluster] = (counts[cluster] or 0) + 1
        cluster = cluster.parent
      end
    end
  end
  ---@type table<mermaid_text.layout.Cluster, integer>
  local places = {}
  ---@param siblings mermaid_text.layout.Cluster[]
  local function order(siblings)
    local sorted = util.copy(siblings)
    table.sort(sorted, function(a, b)
      if a.slot ~= b.slot then
        return a.slot < b.slot
      elseif (a.rows ~= nil) ~= (b.rows ~= nil) then
        return b.rows ~= nil
      elseif a.region then
        return a.index < b.index
      end
      local mean_a, mean_b = sums[a] / counts[a], sums[b] / counts[b]
      if mean_a ~= mean_b then
        return mean_a < mean_b
      end
      return a.index < b.index
    end)
    for place, cluster in ipairs(sorted) do
      places[cluster] = place
    end
  end
  local tops = {}
  for _, cluster in ipairs(clusters) do
    if not cluster.parent then
      tops[#tops + 1] = cluster
    end
    order(cluster.children)
  end
  order(tops)
  for _, rank in ipairs(ranks) do
    local keys = {}
    for _, vertex in ipairs(rank) do
      keys[vertex.id] = vertex.order
    end
    arrange(rank, keys, places)
  end
end

---Sort a rank by the mean order of each vertex's neighbours in the rank next to it. A vertex
---without neighbours there keeps its place; equal vertices keep their order. With clusters, the
---blocks of each stay whole (see arrange()).
---@param rank mermaid_text.layout.Vertex[]
---@param segments mermaid_text.layout.Segment[] the gap between the two ranks
---@param own "upper"|"lower" the end of a segment that is in `rank`
---@param other "upper"|"lower"
---@param clustered boolean
local function sort_rank(rank, segments, own, other, clustered)
  local sums, counts = {}, {}
  for _, segment in ipairs(segments) do
    local id = segment[own].id
    sums[id] = (sums[id] or 0) + segment[other].order
    counts[id] = (counts[id] or 0) + 1
  end
  local keys = {}
  for _, vertex in ipairs(rank) do
    keys[vertex.id] = counts[vertex.id] and sums[vertex.id] / counts[vertex.id] or vertex.order
  end
  if clustered then
    arrange(rank, keys)
    return
  end
  table.sort(rank, function(a, b)
    if keys[a.id] ~= keys[b.id] then
      return keys[a.id] < keys[b.id]
    end
    return a.order < b.order
  end)
  for order, vertex in ipairs(rank) do
    vertex.order = order
  end
end

---How much the lines lean: how far apart the ends of each are, as parts of their ranks.
---@param ranks mermaid_text.layout.Vertex[][]
---@param gaps mermaid_text.layout.Segment[][]
---@return number
local function lean(ranks, gaps)
  local sum = 0
  for index, segments in ipairs(gaps) do
    for _, segment in ipairs(segments) do
      sum = sum + math.abs(segment.upper.order / #ranks[index] - segment.lower.order / #ranks[index + 1])
    end
  end
  return sum
end

---Put the points and boxes of each rank next to where their lines come from in the rank before, and what is in a
---cluster and has no line from there where that cluster is there. For a graph with a block: the points of a line
---beside one are after it at first, and no crossing tells that the line runs around the block.
---@param ranks mermaid_text.layout.Vertex[][]
---@param gaps mermaid_text.layout.Segment[][]
---@param clusters mermaid_text.layout.Cluster[]
local function follow_lines(ranks, gaps, clusters)
  settle_clusters(ranks, clusters)
  for index = 2, #ranks do
    ---@type table<integer, number>, table<integer, integer>
    local sums, counts = {}, {}
    for _, segment in ipairs(gaps[index - 1]) do
      local id = segment.lower.id
      sums[id] = (sums[id] or 0) + segment.upper.order
      counts[id] = (counts[id] or 0) + 1
    end
    ---@type table<integer, number>
    local keys = {}
    for _, vertex in ipairs(ranks[index]) do
      local cluster = home(vertex)
      while cluster and (cluster.rows or cluster.first >= index) do
        cluster = cluster.parent
      end
      if counts[vertex.id] then
        keys[vertex.id] = sums[vertex.id] / counts[vertex.id]
      else
        keys[vertex.id] = cluster and cluster.lefts[index - cluster.first].order or vertex.order
      end
    end
    arrange(ranks[index], keys)
  end
end

---Order the vertices of each rank so that few segments cross: sweeps down and up the ranks, each
---sorting a rank by its neighbours, keeping the best order found. With clusters, an order is kept
---only once their blocks are in one order in every rank.
---@param ranks mermaid_text.layout.Vertex[][]
---@param gaps mermaid_text.layout.Segment[][]
---@param clusters mermaid_text.layout.Cluster[]
local function order_ranks(ranks, gaps, clusters)
  local clustered = #clusters > 0
  ---@type mermaid_text.layout.Vertex[][]
  local best
  local fewest = math.huge
  ---@param slope? number how much the lines of the best ranks so far lean: of two with as few crossings, those that lean less are kept
  local function keep(slope)
    if clustered then
      settle_clusters(ranks, clusters)
    end
    local crossings = count_crossings(gaps)
    if crossings < fewest or (slope and crossings == fewest and lean(ranks, gaps) <= slope) then
      fewest = crossings
      best = {}
      for index, rank in ipairs(ranks) do
        best[index] = util.copy(rank)
      end
    end
  end
  ---Put the ranks in the best order so far.
  local function restore()
    for index, rank in ipairs(best) do
      ranks[index] = util.copy(rank)
      for order, vertex in ipairs(rank) do
        vertex.order = order
      end
    end
  end
  keep()
  for _, cluster in ipairs(clusters) do
    if cluster.rows then
      local slope = lean(ranks, gaps)
      follow_lines(ranks, gaps, clusters)
      keep(slope)
      restore()
      break
    end
  end
  for _ = 1, ORDER_ROUNDS do
    if fewest == 0 then
      break
    end
    for index = 2, #ranks do
      sort_rank(ranks[index], gaps[index - 1], "lower", "upper", clustered)
    end
    keep()
    for index = #ranks - 1, 1, -1 do
      sort_rank(ranks[index], gaps[index], "upper", "lower", clustered)
    end
    keep()
  end
  restore()
end

---What the edges of a segment look like, as a key: the segments of a net all have the same. The lane
---is part of it, so edges between the same two nodes that look alike do not share their lines.
---@param segment mermaid_text.layout.Segment
---@return string
local function look(segment)
  return table.concat({
    segment.line,
    segment.upper_head or "",
    segment.lower_head or "",
    segment.upper_text or "",
    segment.lower_text or "",
    segment.lane,
  }, "\0")
end

---An end of a segment: its vertex, and the cluster whose frame its line ends at, if any.
---@class mermaid_text.layout.End
---@field vertex mermaid_text.layout.Vertex
---@field clip? mermaid_text.layout.Cluster

---What an end stands for, as a key: a line cut short at a frame is another end than one that
---reaches the vertex.
---@param item mermaid_text.layout.End
---@return string
local function end_key(item)
  return item.clip and ("%d/%d"):format(item.vertex.id, item.clip.index) or tostring(item.vertex.id)
end

---A start of the flows of a gap: a vertex and the look of the segments that leave it.
---@class mermaid_text.layout.Start
---@field vertex mermaid_text.layout.Vertex
---@field clip? mermaid_text.layout.Cluster
---@field segment mermaid_text.layout.Segment the first of its segments, for its look
---@field ends mermaid_text.layout.End[]

---Group the segments of a gap that point one way into nets. The segments are grouped by the
---vertex their flow starts at and by their look, and groups of one look that end at the same
---vertices are one net: a net joins each of its starts to each of its ends, and every start is in
---one net only.
---@param segments mermaid_text.layout.Segment[]
---@param reversed boolean which segments to group
---@param nets mermaid_text.layout.Net[] the nets are added to it
---@param measure mermaid_text.Measure
local function group_segments(segments, reversed, nets, measure)
  local from, to = reversed and "lower" or "upper", reversed and "upper" or "lower"
  local from_clip, to_clip = from .. "_clip", to .. "_clip"
  ---@type mermaid_text.layout.Start[]
  local starts = {}
  ---@type table<string, mermaid_text.layout.Start>
  local by_start = {}
  for _, segment in ipairs(segments) do
    if segment.reversed == reversed then
      local clip = segment[from_clip]
      local key = end_key({ vertex = segment[from], clip = clip }) .. ";" .. look(segment)
      local start = by_start[key]
      if not start then
        start = { vertex = segment[from], clip = clip, segment = segment, ends = {} }
        by_start[key] = start
        starts[#starts + 1] = start
      end
      table.insert(start.ends, { vertex = segment[to], clip = segment[to_clip] })
    end
  end
  ---@type table<string, mermaid_text.layout.Net>
  local by_ends = {}
  for _, start in ipairs(starts) do
    local ids = {}
    for index, item in ipairs(start.ends) do
      ids[index] = end_key(item)
    end
    table.sort(ids)
    local key = table.concat(ids, ",") .. ";" .. look(start.segment)
    local net = by_ends[key]
    if not net then
      local segment = start.segment
      net = {
        index = #nets + 1,
        group = 0,
        reversed = reversed,
        line = segment.line,
        upper_head = segment.upper_head,
        lower_head = segment.lower_head,
        upper_text = segment.upper_text,
        lower_text = segment.lower_text,
        upper_width = measure.width(segment.upper_text or ""),
        lower_width = measure.width(segment.lower_text or ""),
        uppers = {},
        lowers = {},
      }
      by_ends[key] = net
      nets[#nets + 1] = net
      for _, item in ipairs(start.ends) do
        table.insert(
          reversed and net.uppers or net.lowers,
          { vertex = item.vertex, net = net, key = 0, offset = 0, clip = item.clip }
        )
      end
    end
    table.insert(
      reversed and net.lowers or net.uppers,
      { vertex = start.vertex, net = net, key = 0, offset = 0, clip = start.clip }
    )
  end
end

---The mean order of the vertices of `ports`.
---@param ports mermaid_text.layout.Port[]
---@return number
local function mean_order(ports)
  local sum = 0
  for _, port in ipairs(ports) do
    sum = sum + port.vertex.order
  end
  return sum / #ports
end

---Order the ports of one side of a vertex by where their nets lead, so that the nets do not
---cross on their way out.
---@param ports mermaid_text.layout.Port[]
local function sort_ports(ports)
  table.sort(ports, function(a, b)
    if a.key ~= b.key then
      return a.key < b.key
    end
    if a.net.reversed ~= b.net.reversed then
      return b.net.reversed
    end
    return a.net.index < b.net.index
  end)
end

---The nets of every gap, each with its ports, which are also listed on their vertices.
---@param ranks mermaid_text.layout.Vertex[][]
---@param gaps mermaid_text.layout.Segment[][]
---@param measure mermaid_text.Measure
---@return mermaid_text.layout.Net[][] by gap
local function build_nets(ranks, gaps, measure)
  ---@type mermaid_text.layout.Net[][]
  local all = {}
  local count = 0
  for index, segments in ipairs(gaps) do
    ---@type mermaid_text.layout.Net[]
    local nets = {}
    group_segments(segments, false, nets, measure)
    group_segments(segments, true, nets, measure)
    for _, net in ipairs(nets) do
      count = count + 1
      net.group = count
      for _, port in ipairs(net.uppers) do
        port.key = mean_order(net.lowers)
        table.insert(port.vertex.down, port)
      end
      for _, port in ipairs(net.lowers) do
        port.key = mean_order(net.uppers)
        table.insert(port.vertex.up, port)
      end
    end
    all[index] = nets
  end
  for _, rank in ipairs(ranks) do
    for _, vertex in ipairs(rank) do
      sort_ports(vertex.up)
      sort_ports(vertex.down)
    end
  end
  return all
end

---Whether an end of an edge is drawn at `port`: its line reaches a box or a frame there, and does not
---go on as the point of a long edge.
---@param port mermaid_text.layout.Port
---@return boolean
local function is_end(port)
  return port.vertex.node ~= nil or port.clip ~= nil
end

---The cells of the text at `port`, 0 when there is none.
---@param port mermaid_text.layout.Port
---@param side "up"|"down" the side of its vertex the port is on
---@return integer
local function text_width(port, side)
  if not is_end(port) then
    return 0
  end
  return side == "up" and port.net.lower_width or port.net.upper_width
end

---Where the ports of a side `csize` long are: a step apart, or as far as the texts between them need,
---around the middle of the side, a single port in the middle.
---@param csize integer
---@param ports mermaid_text.layout.Port[]
---@param side "up"|"down"
---@param metrics mermaid_text.layout.Metrics
---@return integer[]
local function port_places(csize, ports, side, metrics)
  ---@type integer[]
  local places = {}
  local place, texts = 0, false
  for index, port in ipairs(ports) do
    local width = text_width(port, side)
    texts = texts or width > 0
    places[index] = place
    local after = ports[index + 1]
    if metrics.horizontal then
      -- The texts are on the lines: a blank row between two of them.
      place = place + ((width > 0 or (after and text_width(after, side) > 0)) and 2 or metrics.port_step)
    else
      -- The text is after the line, nearer to it than to the next one.
      place = place + math.max(metrics.port_step, width > 0 and TEXT_STEP + width + TEXT_STEP or 0)
    end
  end
  local first = math.floor((csize - 1) / 2) - metrics.port_step * math.floor((#ports - 1) / 2)
  if texts then
    first = math.floor((csize - 1 - places[#places]) / 2)
  end
  for index in ipairs(places) do
    places[index] = first + places[index]
  end
  return places
end

---The cells a head takes along its line, or the one of the line an end without a head has there.
---@param head? mermaid_text.Head
---@return integer
local function head_length(head)
  return head and Canvas.head_length(head) or 1
end

---Give the self-loops of `vertex`, whose box has its size, their sizes and their places: one after the
---other along the box, which grows along the main axis when they need more room. The line of a loop
---leaves the box, runs along it through the middle of the label, and comes back. The text of an end is on
---its line when that runs along x, and else to the right of it, as those of the other edges are. With a note
---behind the loops, the box has a cell more after the last one, for the dotted line of the note.
---@param vertex mermaid_text.layout.Vertex a box
---@param metrics mermaid_text.layout.Metrics
---@param measure mermaid_text.Measure
---@param direction mermaid_text.Direction
local function size_loops(vertex, metrics, measure, direction)
  local loops = vertex.loops
  if not loops then
    return
  end
  local total = LOOP_GAP * (#loops - 1)
  -- The cells each loop needs after its right end on the canvas, in a row, for the text there.
  ---@type integer[]
  local after = {}
  for index, loop in ipairs(loops) do
    local edge = loop.edge
    local label = edge.label or {}
    local tail_width, head_width = measure.width(edge.tail_label or ""), measure.width(edge.head_label or "")
    local texts = tail_width + head_width > 0
    local width = 0
    for _, line in ipairs(label) do
      width = math.max(width, measure.width(line))
    end
    loop.label_width = width
    -- The label's text on the two axes, and the cells of it before the line along the box.
    local label_m = metrics.horizontal and width or #label
    local label_c = metrics.horizontal and #label or width
    local before = math.max(math.floor((label_c - 1) / 2), 0)
    -- The cell next to the box is for the head, and in a row a piece of line shows after it.
    loop.turn = 2 + before
    for _, item in ipairs({ { edge.tail, tail_width }, { edge.head, head_width } }) do
      local length, text = head_length(item[1]), item[2]
      if metrics.horizontal then
        loop.turn = math.max(loop.turn, length + 1)
      else
        -- The text has a space on either side, and a piece of line after it.
        loop.turn = math.max(loop.turn, length + 2 + (text > 0 and text + 2 or 0))
      end
    end
    if metrics.horizontal and texts and #label > 0 then
      -- A blank row between the texts of the ends and the label.
      loop.turn = math.max(loop.turn, 3 + before)
    end
    loop.label_c = loop.turn - before
    loop.csize = math.max(loop.turn, loop.label_c + label_c - 1)
    -- The corners, and the label between them, in a row with a space on either side.
    loop.msize = 2 + math.max(1, label_m + (metrics.horizontal and #label > 0 and 2 or 0))
    after[index] = 0
    if metrics.horizontal then
      local left, right = tail_width, head_width
      if direction == "RL" then
        left, right = right, left
      end
      -- Two blanks after a text, so it reads as the one of the line before it (LOOP_GAP is another).
      loop.msize = math.max(loop.msize, left > 0 and left + TEXT_STEP + 3 or 0)
      after[index] = right > 0 and right + TEXT_STEP + 1 or 0
      loop.label_m = math.floor((loop.msize - 2 - (label_m + 2)) / 2)
    elseif texts and #label > 0 then
      loop.label_m = 1
      loop.msize = loop.msize + 2
    end
    vertex.beside = math.max(vertex.beside, loop.csize)
    total = total + loop.msize + after[index]
  end
  -- The side the loops are on runs along the main axis.
  local shape = SHAPES[vertex.node.shape] or SHAPES.rect
  local margin = metrics.horizontal and shape.across or math.max(shape.down, 1)
  local missing = math.max(total + 2 * margin - vertex.msize, 0)
  -- Two cells at a time, so the label stays in the middle.
  vertex.msize = vertex.msize + missing + missing % 2
  local noted = #util.filter(vertex.node.notes or {}, function(note)
    return note.side == "right"
  end) > 0
  if noted and vertex.msize - total < 2 * margin + 1 then
    vertex.msize = vertex.msize + 1
  end
  local m = math.floor((vertex.msize - total) / 2)
  for index, loop in ipairs(loops) do
    loop.m = m + (direction == "RL" and after[index] or 0)
    m = m + loop.msize + after[index] + LOOP_GAP
  end
  if noted then
    -- As far from the last loop as the loops are from each other, where the box has the room.
    vertex.past_loops = math.min(m, vertex.msize - 1 - margin)
  end
end

---The compartments of `node` that are drawn: those with rows, and the empty ones to be kept. A column
---without any text takes no room.
---@param node mermaid_text.Node
---@param measure mermaid_text.Measure
---@return mermaid_text.layout.Section[]|nil sections nil for a node without compartments
---@return integer width the cells of the widest row
---@return integer height the rows of all of them, their rules included
local function size_sections(node, measure)
  if not node.sections then
    return nil, 0, 0
  end
  ---@type mermaid_text.layout.Section[]
  local sections = {}
  local width, height = 0, 0
  for _, section in ipairs(node.sections) do
    if #section.rows > 0 or section.keep_empty then
      ---@type integer[]
      local widths = {}
      for _, row in ipairs(section.rows) do
        for index, cell in ipairs(row) do
          widths[index] = math.max(widths[index] or 0, measure.width(cell))
        end
      end
      ---@type integer[]
      local columns = {}
      local used = 0
      for index, column_width in ipairs(widths) do
        local gap = (used > 0 and column_width > 0) and COLUMN_GAP or 0
        columns[index] = used + gap
        used = used + gap + column_width
      end
      local rows = math.max(#section.rows, 1)
      sections[#sections + 1] = { rows = section.rows, columns = columns, height = rows }
      width = math.max(width, used)
      height = height + 1 + rows
    end
  end
  return sections, width, height
end

---Give the notes of `vertex`, whose box and loops have their sizes, their sizes and their places: the left
---ones before the box, the right ones after it and its loops, the first of a side next to the box. The ports of
---the vertex move with its box.
---@param vertex mermaid_text.layout.Vertex
---@param metrics mermaid_text.layout.Metrics
---@param measure mermaid_text.Measure
local function size_notes(vertex, metrics, measure)
  if not (vertex.node and vertex.node.notes) then
    return
  end
  local gap = NOTE_GAP[metrics.horizontal]
  ---@type mermaid_text.layout.Note[]
  local notes = {}
  for index, note in ipairs(vertex.node.notes) do
    local width, height = 0, #note.text + 2
    for _, line in ipairs(note.text) do
      width = math.max(width, measure.width(line) + 4)
    end
    notes[index] = {
      side = note.side,
      text = note.text,
      offset = 0,
      csize = metrics.horizontal and height or width,
      msize = metrics.horizontal and width or height,
      m = 0,
    }
    if note.side == "left" then
      vertex.box_offset = vertex.box_offset + notes[index].csize + gap
    end
  end
  local before, after = vertex.box_offset, vertex.box_offset + vertex.csize
  for _, note in ipairs(notes) do
    if note.side == "left" then
      before = before - gap - note.csize
      note.offset = before
    else
      note.offset = after + gap
      after = note.offset + note.csize
    end
  end
  vertex.csize = after
  vertex.notes = notes
  for _, side in ipairs({ vertex.up, vertex.down }) do
    for _, port in ipairs(side) do
      port.offset = port.offset + vertex.box_offset
    end
  end
end

---The first and the last cell of a label line `width` wide, in the middle of the box of an actor.
---@param box_width integer
---@param width integer
---@return integer first counted from 0
---@return integer last
local function label_cells(box_width, width)
  local first = 1 + math.floor((box_width - 2 - width) / 2)
  return first, first + math.max(width, 1) - 1
end

---Whether nothing is to be seen of a label line.
---@param line string
---@return boolean
local function is_blank(line)
  return Text.trim(line) == ""
end

---Find the sides of the actor `vertex` that have a border, once its box has its size along the cross axis, and give
---the box a row for each of those above and below it. The one below the self-loops, left to right, it has already.
---@param vertex mermaid_text.layout.Vertex
---@param metrics mermaid_text.layout.Metrics
---@param measure mermaid_text.Measure
---@param direction mermaid_text.Direction
local function size_actor(vertex, metrics, measure, direction)
  local label = vertex.node.label
  local beside = vertex.loops ~= nil
  -- Whether a line at `place` on a side comes to the figure or the label.
  ---@param side "up"|"down"
  ---@param place integer
  ---@return boolean
  local function reaches(side, place)
    if metrics.horizontal then
      local row = place - (vertex.csize - (beside and 1 or 0) - FIGURE_SIZE - #label)
      local line = label[row - FIGURE_SIZE + 1]
      return row >= 0 and (row < FIGURE_SIZE or line ~= nil and not is_blank(line))
    elseif (side == "up") == (direction == "TB") then
      -- The head.
      return place == math.floor((vertex.csize - 1) / 2)
    end
    local line = label[#label]
    local first, last = label_cells(vertex.csize, measure.width(line))
    return not is_blank(line) and place >= first and place <= last
  end
  ---@param side "up"|"down"
  ---@return boolean
  local function missed(side)
    for index, place in ipairs(port_places(vertex.csize, vertex[side], side, metrics)) do
      if not vertex[side][index].clip and not reaches(side, place) then
        return true
      end
    end
    return false
  end
  vertex.sides = { up = missed("up"), down = missed("down"), beside = beside }
  if not metrics.horizontal then
    vertex.msize = vertex.msize + (vertex.sides.up and 1 or 0) + (vertex.sides.down and 1 or 0)
  end
end

---Give the box of `vertex` the size of its picture, if it has one, with the frame around it.
---@param vertex mermaid_text.layout.Vertex
---@param metrics mermaid_text.layout.Metrics
local function size_picture(vertex, metrics)
  local picture = vertex.picture
  if not picture then
    return
  end
  local width, height = picture.width, picture.height
  if picture.title then
    -- The border, and the blank cells inside it.
    local around = 2 * (1 + FRAME_PAD)
    width, height = math.max(width + around, picture.title_width + 6), height + around
  end
  vertex.csize = metrics.horizontal and height or width
  vertex.msize = metrics.horizontal and width or height
end

---Where the ports on a side of the box of `vertex` are (see port_places()). On the side with the title of a picture,
---the top one on the canvas, they are after the title: as near to the middle of the side as it lets them.
---@param vertex mermaid_text.layout.Vertex
---@param side "up"|"down"
---@param metrics mermaid_text.layout.Metrics
---@param direction mermaid_text.Direction
---@return integer[]
local function box_places(vertex, side, metrics, direction)
  local places = port_places(vertex.csize, vertex[side], side, metrics)
  local titled = vertex.picture and vertex.picture.title
  if #places > 0 and titled and not metrics.horizontal and (side == "up") == (direction == "TB") then
    -- The corner, a piece of the border on either side of the title, and the spaces around it.
    local shift = math.max(vertex.picture.title_width + 5 - places[1], 0)
    for index in ipairs(places) do
      places[index] = places[index] + shift
    end
  end
  return places
end

---Give every vertex its size and its ports their place. A box is its label, and its compartments
---under it, with a space on either side and a border, and the extra lines of its shape; it grows when its ports need more
---room than that, or its self-loops do, whose room comes after the box; its notes have theirs before and
---after that. A mark and a bar have no label: they only grow for their ports. The label of an edge is its
---text with a space on either side, the line passing through its middle. A text at the end of an edge
---that is longer than the box it is at, top-down, has its room after the box, where the self-loops are.
---@param vertices mermaid_text.layout.Vertex[]
---@param metrics mermaid_text.layout.Metrics
---@param measure mermaid_text.Measure
---@param direction mermaid_text.Direction
local function size_vertices(vertices, metrics, measure, direction)
  for _, vertex in ipairs(vertices) do
    if vertex.node then
      local shape = SHAPES[vertex.node.shape] or SHAPES.rect
      local sections, width, sections_height = size_sections(vertex.node, measure)
      vertex.sections = sections
      for _, line in ipairs(vertex.node.label) do
        width = math.max(width, measure.width(line))
      end
      if vertex.node.shape == "actor" then
        -- Room for the figure, also over a label without any text.
        width = math.max(width, FIGURE_SIZE - 2)
      end
      width = width + 4 + shape.width
      local height = #vertex.node.label + sections_height + 2 + shape.height
      vertex.csize = metrics.horizontal and height or width
      vertex.msize = metrics.horizontal and width or height
      size_picture(vertex, metrics)
      if shape.bare then
        vertex.csize = metrics.horizontal and shape.bare.down or shape.bare.across
        vertex.msize = 1
      end
      -- No port on a corner, or on a part of the border that is no straight line.
      local margin = metrics.horizontal and shape.down or shape.across
      local actor = vertex.node.shape == "actor"
      if actor and metrics.horizontal and vertex.loops then
        -- The border on the side of the loops, a row below the label where no line of an edge ends.
        vertex.csize = vertex.csize + 1
        margin = 1
      end
      ---@param side "up"|"down"
      ---@return boolean
      local function fits(side)
        local places = box_places(vertex, side, metrics, direction)
        return #places == 0 or (places[1] >= margin and places[#places] <= vertex.csize - 1 - margin)
      end
      while not (fits("up") and fits("down")) do
        -- Two cells at a time, so the label stays in the middle.
        vertex.csize = vertex.csize + metrics.port_step
      end
      if actor then
        size_actor(vertex, metrics, measure, direction)
      end
      size_loops(vertex, metrics, measure, direction)
    elseif vertex.label then
      local width = 0
      for _, line in ipairs(vertex.label) do
        width = math.max(width, measure.width(line))
      end
      vertex.csize = metrics.horizontal and #vertex.label or width + 2
      vertex.msize = metrics.horizontal and width + 2 or #vertex.label
    elseif vertex.cut then
      -- The lines of several nets may end at the frame here.
      for _, side in ipairs({ "up", "down" }) do
        local places = port_places(vertex.csize, vertex[side], side, metrics)
        while #places > 0 and (places[1] < 0 or places[#places] >= vertex.csize) do
          vertex.csize = vertex.csize + metrics.port_step
          places = port_places(vertex.csize, vertex[side], side, metrics)
        end
      end
    end
    for _, side in ipairs({ "up", "down" }) do
      local places = box_places(vertex, side, metrics, direction)
      for index, port in ipairs(vertex[side]) do
        port.offset = places[index]
        local width = metrics.horizontal and 0 or text_width(port, side)
        if width > 0 then
          vertex.beside = math.max(vertex.beside, port.offset + TEXT_STEP + width - vertex.csize)
        end
      end
    end
    -- Only now: the ports are around the middle of the box.
    vertex.box_csize = vertex.csize
    vertex.csize = vertex.csize + vertex.beside
    size_notes(vertex, metrics, measure)
  end
end

---Fill rows of at most ROW_WIDTH columns with `boxes`, in their order: each box goes to the last row when it fits
---there. No edge is at the boxes, so their sizes are known before the ranks are.
---@param boxes mermaid_text.layout.Vertex[]
---@param metrics mermaid_text.layout.Metrics
---@param measure mermaid_text.Measure
---@param direction mermaid_text.Direction
---@return mermaid_text.layout.Vertex[][]
local function fill_rows(boxes, metrics, measure, direction)
  ---@type mermaid_text.layout.Vertex[]
  local sized = {}
  for index, vertex in ipairs(boxes) do
    sized[index] = new_vertex(vertex.node, vertex.id)
    sized[index].picture = vertex.picture
  end
  size_vertices(sized, metrics, measure, direction)
  ---@type mermaid_text.layout.Vertex[][]
  local rows = {}
  local used = math.huge
  for index, vertex in ipairs(boxes) do
    used = used + metrics.node_gap + sized[index].csize
    if used > ROW_WIDTH then
      rows[#rows + 1] = {}
      used = sized[index].csize
    end
    table.insert(rows[#rows], vertex)
  end
  return rows
end

---The room between two neighbours of a rank. The side of a frame keeps a blank cell to what the
---frame holds, and the room of a box to what is outside it.
---@param a mermaid_text.layout.Vertex
---@param b mermaid_text.layout.Vertex
---@param metrics mermaid_text.layout.Metrics
---@return integer
local function room(a, b, metrics)
  if a.border or b.border then
    if a.csize == 0 and a.border and b.border and b.border.ruled and a.border.parent == b.border.parent then
      -- Between two regions: the blank cell before the rule.
      return a.border == b.border and 0 or FRAME_PAD
    end
    local opens = a.side == "left" and inside(home(b), a.border)
    local closes = b.side == "right" and inside(home(a), b.border)
    if opens or closes then
      -- The side of a region that is not drawn keeps no room of its own.
      return ((opens and a.csize == 0) or (closes and b.csize == 0)) and 0 or FRAME_PAD
    end
    return (a.node or a.border) and (b.node or b.border) and metrics.node_gap or metrics.line_gap
  end
  return a.node and b.node and metrics.node_gap or metrics.line_gap
end

---A cross position and how much it counts; `port` is the port it is the position of.
---@class mermaid_text.layout.Place
---@field place integer
---@field weight integer
---@field port? mermaid_text.layout.Port
---@field net? mermaid_text.layout.Net the net that asks for the position

---The middle of `places`, each counted `weight` times: the place half of the weight is not
---after, or the mean of the two middle places when the weight is split evenly between them.
---@param places mermaid_text.layout.Place[] not empty; sorted by place on return
---@return integer middle
---@return mermaid_text.layout.Place first the middle place, or the first of the two
---@return mermaid_text.layout.Place|nil second the second of the two
local function middle_place(places)
  table.sort(places, function(a, b)
    return a.place < b.place
  end)
  local total = 0
  for _, item in ipairs(places) do
    total = total + item.weight
  end
  local seen = 0
  for index, item in ipairs(places) do
    seen = seen + item.weight
    if seen * 2 == total then
      local after = places[index + 1]
      return math.floor((item.place + after.place) / 2), item, after
    elseif seen * 2 > total then
      return item.place, item, nil
    end
  end
  return places[#places].place, places[#places], nil
end

---The cross position of a port.
---@param port mermaid_text.layout.Port
---@return integer
local function column(port)
  return port.vertex.c + port.offset
end

---The middle cross position of `ports`, a box counting twice as much as the point of a long
---edge: a line between two boxes is the one to keep straight.
---@param ports mermaid_text.layout.Port[]
---@return integer middle
---@return mermaid_text.layout.Port first the middle port, or the first of the two
---@return mermaid_text.layout.Port|nil second the second of the two
local function middle_port(ports)
  ---@type mermaid_text.layout.Place[]
  local places = {}
  for index, port in ipairs(ports) do
    places[index] = { place = column(port), weight = port.vertex.node and 2 or 1, port = port }
  end
  local middle, first, second = middle_place(places)
  return middle,
    first.port, --[[@as mermaid_text.layout.Port]]
    second and second.port
end

---What middle_port() returned for the ports of a net on one rank, by the list of the ports: it is
---asked once for each of them, while no vertex moves.
---@alias mermaid_text.layout.Middles table<mermaid_text.layout.Port[], { middle: integer, first: mermaid_text.layout.Port, second?: mermaid_text.layout.Port }>

---middle_port(), remembered in `middles`.
---@param ports mermaid_text.layout.Port[]
---@param middles mermaid_text.layout.Middles
---@return integer middle
---@return mermaid_text.layout.Port first
---@return mermaid_text.layout.Port|nil second
local function known_middle(ports, middles)
  if #ports == 1 then
    return column(ports[1]), ports[1], nil
  end
  local known = middles[ports]
  if not known then
    local middle, first, second = middle_port(ports)
    known = { middle = middle, first = first, second = second }
    middles[ports] = known
  end
  return known.middle, known.first, known.second
end

---What the placing of a rank goes by, each by vertex id.
---@class mermaid_text.layout.Wishes
---@field wanted table<integer, integer> where the vertex would be; for one with a leader, how far after its leader
---@field weights table<integer, integer> how much holds the vertex there; 0 for one that only follows or stays, -1 for one that is placed after those
---@field leaders table<integer, mermaid_text.layout.Vertex> the vertex it keeps its distance to

---The ports a net has on the rank of `port`, and the ones on the other rank. With lanes, only those in the
---slot of `port`: there may be none on the other rank.
---@param port mermaid_text.layout.Port
---@param side "up"|"down" the side of its vertex the port is on
---@return mermaid_text.layout.Port[] own
---@return mermaid_text.layout.Port[] others
local function net_ports(port, side)
  local near = port.net.near and port.net.near[port.vertex.slot] or port.net
  if side == "up" then
    return near.lowers, near.uppers
  end
  return near.uppers, near.lowers
end

---The vertex `vertex` keeps its distance to: the middle one of a net on `side` in which it is
---not the middle itself.
---@param vertex mermaid_text.layout.Vertex
---@param side "up"|"down"
---@param middles mermaid_text.layout.Middles
---@return mermaid_text.layout.Vertex|nil
local function leader_of(vertex, side, middles)
  for _, port in ipairs(vertex[side]) do
    local own = net_ports(port, side)
    local _, first, second = known_middle(own, middles)
    if first ~= port and second ~= port then
      return first.vertex
    end
  end
  return nil
end

---Where the nets of `vertex` on `side` ask it to be, each net in which it is the middle one.
---@param vertex mermaid_text.layout.Vertex
---@param side "up"|"down"
---@param middles mermaid_text.layout.Middles
---@return mermaid_text.layout.Place[]
local function asked_places(vertex, side, middles)
  ---@type mermaid_text.layout.Place[]
  local places = {}
  for _, port in ipairs(vertex[side]) do
    local own, others = net_ports(port, side)
    local own_middle, first, second = known_middle(own, middles)
    if #others > 0 and (first == port or second == port) then
      local target, other = known_middle(others, middles)
      -- A long edge passing by weighs less than a line between two boxes or along a long edge.
      local weight = (vertex.node == nil) == (other.vertex.node == nil) and 2 or 1
      places[#places + 1] = { place = vertex.c + target - own_middle, weight = weight, net = port.net }
    end
  end
  return places
end

---Where each vertex of `rank` would be if its nets were in line with the rank next to it. Of the
---ports a net has on one rank, the middle one wants to be in line with the middle port on the
---other rank, and the others keep their distance to it. So a box is in the middle of the boxes
---it points at, the boxes of a fork or a merge stay as far apart as they are, and one line at
---least of a net is straight. A vertex with several nets there takes the middle one of what
---they ask. One without nets there keeps its distance to the vertex it follows on its other
---side, or stays where it is. In a rank with a row of a block of unconnected boxes, the row and the border items
---weigh least: they are many, and their wish to stay would keep the others apart.
---@param rank mermaid_text.layout.Vertex[]
---@param side "up"|"down" the side of the vertices that faces the other rank
---@return mermaid_text.layout.Wishes
local function wishes_of(rank, side)
  ---@type mermaid_text.layout.Wishes
  local wishes = { wanted = {}, weights = {}, leaders = {} }
  ---@type mermaid_text.layout.Middles
  local middles = {}
  local with_row = false
  for _, vertex in ipairs(rank) do
    with_row = with_row or (vertex.border ~= nil and vertex.border.rows ~= nil)
  end
  for _, vertex in ipairs(rank) do
    local places = asked_places(vertex, side, middles)
    local total = 0
    for _, place in ipairs(places) do
      total = total + place.weight
    end
    local cluster = home(vertex)
    local yields = with_row and (vertex.border ~= nil or cluster ~= nil and cluster.rows ~= nil)
    wishes.weights[vertex.id] = yields and -1 or total
    local leader = leader_of(vertex, side, middles) or leader_of(vertex, side == "up" and "down" or "up", middles)
    if #places > 0 then
      -- Between two nets, one is straight: the mean would bend both. The same one on either
      -- rank (a forward net, the first one), or the two ranks would pull each other along for
      -- ever.
      local _, first, second = middle_place(places)
      if second then
        local same_way = first.net.reversed == second.net.reversed
        local earlier = same_way and second.net.group < first.net.group
        if earlier or (first.net.reversed and not second.net.reversed) then
          first = second
        end
      end
      wishes.wanted[vertex.id] = first.place
    elseif leader then
      wishes.wanted[vertex.id] = vertex.c - leader.c
      wishes.leaders[vertex.id] = leader
    else
      wishes.wanted[vertex.id] = vertex.c
    end
  end
  return wishes
end

---The middle of `values`: the mean of the two middle ones when their number is even.
---@param values number[] sorted
---@return number
local function median(values)
  local half = math.floor((#values + 1) / 2)
  return #values % 2 == 1 and values[half] or (values[half] + values[half + 1]) / 2
end

---The numbers nearest to `values` (by the sum of what each is off) among those where none is
---less than the one before it: a run of values that are out of order all become the middle one
---of them, so most of them get what they ask.
---@param values number[]
---@return number[]
local function in_order(values)
  ---@type { values: number[], middle: number }[]
  local runs = {}
  for _, value in ipairs(values) do
    runs[#runs + 1] = { values = { value }, middle = value }
    while #runs > 1 and runs[#runs - 1].middle > runs[#runs].middle do
      local last = table.remove(runs)
      local run = runs[#runs]
      util.extend(run.values, last.values)
      table.sort(run.values)
      run.middle = median(run.values)
    end
  end
  local result = {}
  for _, run in ipairs(runs) do
    for _ = 1, #run.values do
      result[#result + 1] = run.middle
    end
  end
  return result
end

---Move the vertices of `rank` as near to where they would be as their order and the room
---between them allow. The vertices that weigh most are placed first, and the others around them;
---vertices of one weight that are in each other's way share what they are off.
---@param rank mermaid_text.layout.Vertex[]
---@param wishes mermaid_text.layout.Wishes
---@param metrics mermaid_text.layout.Metrics
local function place_rank(rank, wishes, metrics)
  -- Where each vertex is when the rank is packed. A vertex is placed by its shift from there:
  -- the order and the room are kept as long as no shift is less than the one before it.
  local packed, levels, seen = { 0 }, {}, {}
  for index, vertex in ipairs(rank) do
    local before = rank[index - 1]
    if before then
      packed[index] = packed[index - 1] + before.csize + room(before, vertex, metrics)
    end
    local weight = wishes.weights[vertex.id]
    if not seen[weight] then
      seen[weight] = true
      levels[#levels + 1] = weight
    end
  end
  table.sort(levels, function(a, b)
    return a > b
  end)
  ---@type table<integer, integer>
  local shifts = {}
  for _, level in ipairs(levels) do
    local members, values = {}, {}
    for index, vertex in ipairs(rank) do
      if wishes.weights[vertex.id] == level then
        local place = wishes.wanted[vertex.id]
        local leader = wishes.leaders[vertex.id]
        if leader then
          -- After the leader's new place when it has one: it may be placed with this vertex.
          place = (shifts[leader.order] and packed[leader.order] + shifts[leader.order] or leader.c) + place
        end
        members[#members + 1] = index
        values[#values + 1] = place - packed[index]
      end
    end
    local placed = in_order(values)
    -- Between the vertices placed before: the nearest one on either side is the limit.
    local low, high = {}, {}
    local limit = -math.huge
    for index = 1, #rank do
      limit = shifts[index] or limit
      low[index] = limit
    end
    limit = math.huge
    for index = #rank, 1, -1 do
      limit = shifts[index] or limit
      high[index] = limit
    end
    for position, index in ipairs(members) do
      shifts[index] = math.min(math.max(math.floor(placed[position] + 0.5), low[index]), high[index])
    end
  end
  for index, vertex in ipairs(rank) do
    vertex.c = packed[index] + shifts[index]
  end
end

---Where each vertex starts on the cross axis.
---@alias mermaid_text.layout.Places table<mermaid_text.layout.Vertex, integer>

---Where the vertices of `ranks` are now.
---@param ranks mermaid_text.layout.Vertex[][]
---@return mermaid_text.layout.Places
local function places_of(ranks)
  ---@type mermaid_text.layout.Places
  local places = {}
  for _, rank in ipairs(ranks) do
    for _, vertex in ipairs(rank) do
      places[vertex] = vertex.c
    end
  end
  return places
end

---Place the vertices along the cross axis: packed at first, then pulled towards their neighbours
---in the ranks before and after, in turns. In some graphs these never settle, and each round moves
---some vertices a step further, so the places after each round are returned: keep_round() takes
---the best ones.
---@param ranks mermaid_text.layout.Vertex[][]
---@param metrics mermaid_text.layout.Metrics
---@param count integer how many rounds
---@param centered? boolean pack the ranks around one middle, not from one start
---@return mermaid_text.layout.Places[] rounds
local function place_cross(ranks, metrics, count, centered)
  for _, rank in ipairs(ranks) do
    local place = 0
    for index, vertex in ipairs(rank) do
      vertex.c = place
      place = place + vertex.csize + (rank[index + 1] and room(vertex, rank[index + 1], metrics) or 0)
    end
    for _, vertex in ipairs(centered and rank or {}) do
      vertex.c = vertex.c - math.floor(place / 2)
    end
  end
  ---@type mermaid_text.layout.Places[]
  local rounds = {}
  for round = 1, count do
    for index = 2, #ranks do
      place_rank(ranks[index], wishes_of(ranks[index], "up"), metrics)
    end
    for index = #ranks - 1, 1, -1 do
      place_rank(ranks[index], wishes_of(ranks[index], "down"), metrics)
    end
    rounds[round] = places_of(ranks)
  end
  return rounds
end

---Give the vertices the places of the best round, once `finish` has put the frames around them: the
---last one, whose vertices are best in line, unless the narrowest drawing saves more than `spare`
---cells. Of rounds that are equally narrow the later one is taken.
---@param rounds mermaid_text.layout.Places[]
---@param ranks mermaid_text.layout.Vertex[][] all the vertices that `finish` moves
---@param spare integer how much larger than the narrowest drawing that of the last round may be
---@param finish fun(): integer|nil, mermaid_text.Error|nil moves the vertices from where a round left them to where they are drawn, and returns the size of the drawing along the cross axis, or nil when the frames do not settle
---@return boolean|nil ok nil when the frames do not settle in any round
---@return mermaid_text.Error|nil err
local function keep_round(rounds, ranks, spare, finish)
  ---@type mermaid_text.layout.Places|nil, integer, mermaid_text.Error|nil
  local best, narrowest, err = nil, math.huge, nil
  -- Of the rounds whose frames settle.
  ---@type mermaid_text.layout.Places|nil, integer
  local last, last_size = nil, math.huge
  for _, places in ipairs(rounds) do
    for vertex, c in pairs(places) do
      vertex.c = c
    end
    local size, finish_err = finish()
    if size then
      last, last_size = places_of(ranks), size
      if size <= narrowest then
        best, narrowest = last, size
      end
    end
    err = finish_err or err
  end
  if not best or not last then
    return nil, err
  end
  for vertex, c in pairs(last_size - narrowest <= spare and last or best) do
    vertex.c = c
  end
  return true
end

---Where the title of a frame on its top side starts (the space before it) and the least cross
---position of the frame's right side, in a top-down or bottom-up diagram, where the lines into
---the frame's first rank (top-down; its last bottom-up) cross that side: before them when it fits
---there, else after them.
---@param cluster mermaid_text.layout.Cluster
---@param left integer the cross position of the frame's left side
---@return integer at
---@return integer right
local function title_place(cluster, left)
  local first, last = math.huge, -math.huge
  for _, vertex in ipairs(cluster.crossers) do
    for _, port in ipairs(vertex[cluster.top_side]) do
      first, last = math.min(first, vertex.c + port.offset), math.max(last, vertex.c + port.offset)
    end
  end
  local at = left + 2
  -- A line of the border between a line that crosses it and the title.
  if first <= at + cluster.title_width + 2 then
    at = last + 2
  end
  return at, at + cluster.title_width + 3
end

---Move the points where lines end at the frame around `block` back to the left side of the frame, in the
---ranks of the block: its rows all start after them, so points far apart in two ranks would leave a blank strip.
---@param ranks mermaid_text.layout.Vertex[][]
---@param block mermaid_text.layout.Cluster a block of unconnected boxes
---@param metrics mermaid_text.layout.Metrics
local function gather_points(ranks, block, metrics)
  local parent = block.parent
  if not parent then
    return
  end
  ---@type { rank: mermaid_text.layout.Vertex[], first: integer, last: integer }[] what is before each row
  local befores = {}
  local start = math.huge
  for _, border in ipairs(block.lefts) do
    local rank = ranks[border.rank]
    local first = parent.lefts[border.rank - parent.first + 1].order + 1
    if first < border.order then
      befores[#befores + 1] = { rank = rank, first = first, last = border.order - 1 }
      start = math.min(start, rank[first].c)
    end
  end
  for _, before in ipairs(befores) do
    local least = start
    for order = before.first, before.last do
      local vertex = before.rank[order]
      if vertex.cut then
        vertex.c = math.min(vertex.c, least)
      end
      least = vertex.c + vertex.csize + room(vertex, before.rank[order + 1], metrics)
    end
  end
end

---Put the sides of each frame as close to what it holds as the ranks allow: the left border items
---at the place of the one that can be furthest to the right, unless an item before one of them is
---in the way; the right ones at the place of the one that must be furthest to the right. Inner
---frames first, as an outer one goes around them. The placing of the ranks left the border items,
---which nothing pulls, where they were packed. The rows of a block of unconnected boxes all start at its
---left side, without spare room between their boxes.
---@param ranks mermaid_text.layout.Vertex[][]
---@param clusters mermaid_text.layout.Cluster[]
---@param metrics mermaid_text.layout.Metrics
local function fit_frames(ranks, clusters, metrics)
  local inner_first = util.copy(clusters)
  table.sort(inner_first, function(a, b)
    if a.depth ~= b.depth then
      return a.depth > b.depth
    end
    return a.index < b.index
  end)
  for _, cluster in ipairs(inner_first) do
    if cluster.rows then
      gather_points(ranks, cluster, metrics)
    end
    -- A rank where the frame holds nothing does not count: its two border items are where they
    -- were packed.
    local tight, least, packed = math.huge, -math.huge, -math.huge
    for _, border in ipairs(cluster.lefts) do
      local rank = ranks[border.rank]
      local after, before = rank[border.order + 1], rank[border.order - 1]
      if after.border ~= cluster then
        tight = math.min(tight, after.c - room(border, after, metrics) - border.csize)
      end
      -- Around a block of unconnected boxes, the side of the frame it is in is still where it was packed, and
      -- comes to it later: some rows may have moved away from there with what is beside them.
      if before and not (cluster.rows and before.side == "left") then
        least = math.max(least, before.c + before.csize + room(before, border, metrics))
      end
      packed = math.max(packed, border.c)
    end
    local left = math.max(tight < math.huge and tight or packed, least)
    local right = left + 1 + FRAME_PAD
    for index, border in ipairs(cluster.lefts) do
      border.c = left
      local rank, last = ranks[border.rank], cluster.rights[index].order - 1
      for order = border.order + 1, cluster.rows and last or 0 do
        rank[order].c = rank[order - 1].c + rank[order - 1].csize + room(rank[order - 1], rank[order], metrics)
      end
      local before = rank[last]
      if before ~= border then
        right = math.max(right, before.c + before.csize + room(before, cluster.rights[index], metrics))
      end
    end
    for _, border in ipairs(cluster.rights) do
      border.c = right
    end
  end
end

---Put the border items of each frame in line, the left ones and the right ones, and move what
---follows them in a rank out of their way, until nothing moves. A frame is at least as wide as its
---title needs, in a top-down or bottom-up diagram. Everything only moves along the cross axis
---towards its end, so the order and the room in each rank stay.
---@param ranks mermaid_text.layout.Vertex[][]
---@param clusters mermaid_text.layout.Cluster[]
---@param metrics mermaid_text.layout.Metrics
---@return boolean|nil ok nil when it does not settle
---@return mermaid_text.Error|nil err
local function align_frames(ranks, clusters, metrics)
  local rounds = math.max(ALIGN_ROUNDS, ALIGN_ROUNDS_PER_FRAME * #clusters)
  for _ = 1, rounds do
    local moved = false
    ---@param vertex mermaid_text.layout.Vertex
    ---@param c integer
    local function push(vertex, c)
      if vertex.c < c then
        vertex.c = c
        moved = true
      end
    end
    for _, cluster in ipairs(clusters) do
      local left, right = -math.huge, -math.huge
      for index, border in ipairs(cluster.lefts) do
        left, right = math.max(left, border.c), math.max(right, cluster.rights[index].c)
      end
      if not metrics.horizontal and has_frame(cluster) then
        right = math.max(right, select(2, title_place(cluster, left)))
      end
      for index, border in ipairs(cluster.lefts) do
        push(border, left)
        push(cluster.rights[index], right)
      end
    end
    for _, rank in ipairs(ranks) do
      for index = 2, #rank do
        local before = rank[index - 1]
        push(rank[index], before.c + before.csize + room(before, rank[index], metrics))
      end
    end
    if not moved then
      return true
    end
  end
  local detail = debug.traceback(("the frames did not settle in %d rounds"):format(rounds))
  return nil, errors.internal("cannot draw the frames of the subgraphs", detail)
end

---Put each mark of a start and an end back in line with what its edges lead to, as far as its neighbours in
---the rank allow: aligning the frames moves the nodes in them, but not a mark, which is so small that
---nothing pushes it. An edge to a frame may lead to a mark in it, so that one is moved first.
---@param ranks mermaid_text.layout.Vertex[][]
---@param metrics mermaid_text.layout.Metrics
local function straighten_marks(ranks, metrics)
  ---@param rank mermaid_text.layout.Vertex[]
  ---@param mark "start"|"end"
  ---@param side "up"|"down"
  local function straighten(rank, mark, side)
    for index, vertex in ipairs(rank) do
      local places = vertex.node and vertex.node.shape == mark and asked_places(vertex, side, {}) or {}
      if #places > 0 then
        local before, after = rank[index - 1], rank[index + 1]
        local low = before and before.c + before.csize + room(before, vertex, metrics) or -math.huge
        local high = after and after.c - room(vertex, after, metrics) - vertex.csize or math.huge
        vertex.c = math.max(math.min((middle_place(places)), high), low)
      end
    end
  end
  for index = #ranks, 1, -1 do
    straighten(ranks[index], "start", "down")
  end
  for _, rank in ipairs(ranks) do
    straighten(rank, "end", "up")
  end
end

---The first and the last cross position a part reaches.
---@param part mermaid_text.layout.Part
---@return integer first
---@return integer last
local function span(part)
  local first, last = math.huge, -math.huge
  for _, ports in ipairs({ part.ups, part.downs }) do
    for _, port in ipairs(ports) do
      first, last = math.min(first, column(port)), math.max(last, column(port))
    end
  end
  if part.link then
    first, last = math.min(first, part.link), math.max(last, part.link)
  end
  return first, last
end

---Take out the room that nothing needs along the cross axis: where no vertex is and no net
---passes, in any rank, the room of a gap between two boxes is enough. Parts of the diagram that
---are not joined would else stay as far apart as the placing left them. The diagram then starts
---at 0.
---@param ranks mermaid_text.layout.Vertex[][]
---@param nets mermaid_text.layout.Net[][]
---@param metrics mermaid_text.layout.Metrics
---@param clusters mermaid_text.layout.Cluster[] the title of a frame on the cross axis keeps its room
---@return integer size of the diagram along the cross axis
local function close_gaps(ranks, nets, metrics, clusters)
  ---@type { [1]: integer, [2]: integer }[]
  local taken = {}
  if not metrics.horizontal then
    for _, cluster in ipairs(clusters) do
      if has_frame(cluster) then
        local at = title_place(cluster, cluster.lefts[1].c)
        -- The title, the spaces around it and a line of the border on either side.
        taken[#taken + 1] = { at - 1, at + cluster.title_width + 2 }
      end
    end
  end
  for _, rank in ipairs(ranks) do
    for _, vertex in ipairs(rank) do
      taken[#taken + 1] = { vertex.c, vertex.c + vertex.csize - 1 }
    end
  end
  for _, gap in ipairs(nets) do
    for _, net in ipairs(gap) do
      taken[#taken + 1] = { span({ net = net, ups = net.uppers, downs = net.lowers }) }
    end
  end
  table.sort(taken, function(a, b)
    return a[1] < b[1]
  end)
  -- From each cross position in `starts` on, everything moves back by the shift of that index.
  local starts, shifts = { taken[1][1] }, { taken[1][1] }
  local last = taken[1][2]
  for _, range in ipairs(taken) do
    local spare = range[1] - last - 1 - metrics.node_gap
    if spare > 0 then
      starts[#starts + 1] = range[1]
      shifts[#shifts + 1] = shifts[#shifts] + spare
    end
    last = math.max(last, range[2])
  end
  for _, rank in ipairs(ranks) do
    for _, vertex in ipairs(rank) do
      local shift = 0
      for index, start in ipairs(starts) do
        shift = vertex.c >= start and shifts[index] or shift
      end
      vertex.c = vertex.c - shift
    end
  end
  return last - shifts[#shifts] + 1
end

---Place the vertices of a graph with lanes along the cross axis: those of each slot on their own, with the
---frames in it, by the nets inside the slot, and the slots side by side, as close as the room between their
---vertices allows in every rank. The round to keep, see keep_round(), is the same for all slots, as a line
---between two of them can keep room in both. The lanes get their border items here.
---@param vertices mermaid_text.layout.Vertex[] the new vertices are added to it
---@param ranks mermaid_text.layout.Vertex[][]
---@param nets mermaid_text.layout.Net[][]
---@param clusters mermaid_text.layout.Cluster[]
---@param metrics mermaid_text.layout.Metrics
---@param count integer how many rounds
---@param spare integer see keep_round()
---@return boolean|nil ok nil when the frames do not settle in any round
---@return mermaid_text.Error|nil err
local function place_slots(vertices, ranks, nets, clusters, metrics, count, spare)
  add_borders(vertices, clusters, true)
  for _, gap in ipairs(nets) do
    for _, net in ipairs(gap) do
      ---@type table<integer, mermaid_text.layout.Near>
      local near = {}
      for _, side in ipairs({ "uppers", "lowers" }) do
        for _, port in ipairs(net[side]) do
          local slot = port.vertex.slot
          near[slot] = near[slot] or { uppers = {}, lowers = {} }
          table.insert(near[slot][side], port)
        end
      end
      net.near = near
    end
  end
  ---@type integer[]
  local slots = {}
  -- The vertices of each slot, by rank, the ranks that have some, and its clusters.
  ---@type table<integer, { ranks: mermaid_text.layout.Vertex[][], used: mermaid_text.layout.Vertex[][], clusters: mermaid_text.layout.Cluster[] }>
  local parts = {}
  for index, rank in ipairs(ranks) do
    for _, vertex in ipairs(rank) do
      local part = parts[vertex.slot]
      if not part then
        part = { ranks = {}, used = {}, clusters = {} }
        for other = 1, #ranks do
          part.ranks[other] = {}
        end
        parts[vertex.slot] = part
        slots[#slots + 1] = vertex.slot
      end
      if #part.ranks[index] == 0 then
        part.used[#part.used + 1] = part.ranks[index]
      end
      table.insert(part.ranks[index], vertex)
      -- Its position in the slot, until the slots are put together.
      vertex.order = #part.ranks[index]
    end
  end
  for _, cluster in ipairs(clusters) do
    table.insert(parts[cluster.slot].clusters, cluster)
  end
  table.sort(slots)
  -- The places of all the slots after each round.
  ---@type mermaid_text.layout.Places[]
  local rounds = {}
  for _, slot in ipairs(slots) do
    local part = parts[slot]
    for round, places in ipairs(place_cross(part.used, metrics, count, true)) do
      rounds[round] = rounds[round] or {}
      for vertex, c in pairs(places) do
        rounds[round][vertex] = c
      end
    end
    for _, cluster in ipairs(part.clusters) do
      for index, rank in ipairs(cluster.lane and part.ranks or {}) do
        table.insert(rank, 1, cluster.lefts[index])
        table.insert(rank, cluster.rights[index])
        for order, vertex in ipairs(rank) do
          vertex.order = order
        end
      end
    end
  end
  for index, rank in ipairs(ranks) do
    local order = 0
    for _, slot in ipairs(slots) do
      for _, vertex in ipairs(parts[slot].ranks[index]) do
        order = order + 1
        rank[order] = vertex
      end
    end
  end
  local ok, err = keep_round(rounds, ranks, spare, function()
    -- The last vertex of each rank in the slots placed so far.
    ---@type table<integer, mermaid_text.layout.Vertex>
    local ends = {}
    for _, slot in ipairs(slots) do
      local part = parts[slot]
      for _, cluster in ipairs(part.clusters) do
        for _, border in ipairs(cluster.lane and cluster.lefts or {}) do
          -- In no frame's way until fit_frames(), which does the inner frames first, gives it its place.
          border.c = -math.huge
        end
      end
      fit_frames(part.ranks, part.clusters, metrics)
      local settled, frames_err = align_frames(part.ranks, part.clusters, metrics)
      if not settled then
        return nil, frames_err
      end
      local shift = -math.huge
      for index, rank in ipairs(part.ranks) do
        local before = ends[index]
        if rank[1] then
          local start = before and before.c + before.csize + room(before, rank[1], metrics) or 0
          shift = math.max(shift, start - rank[1].c)
        end
      end
      for index, rank in ipairs(part.ranks) do
        for _, vertex in ipairs(rank) do
          vertex.c = vertex.c + shift
        end
        ends[index] = rank[#rank] or ends[index]
      end
    end
    return close_gaps(ranks, nets, metrics, clusters)
  end)
  if not ok then
    return nil, err
  end
  -- The slots are put together: from here on, the position of a vertex is the one in its whole rank.
  for _, rank in ipairs(ranks) do
    for order, vertex in ipairs(rank) do
      vertex.order = order
    end
  end
  return true
end

---Cut `part` in two: one that holds its upper stubs and one that holds its lower stubs, joined
---by a link at a cross position that no port of the gap uses.
---@param part mermaid_text.layout.Part
---@param taken table<integer, boolean> the cross positions in use; the link's is added
---@return mermaid_text.layout.Part upper
---@return mermaid_text.layout.Part lower
local function split_part(part, taken)
  local first, last = span(part)
  local middle = math.floor((first + last) / 2)
  -- Never before the first cross position: the drawing starts there, and a line before it would
  -- be outside the canvas.
  local function free(place)
    return place >= 0 and not taken[place]
  end
  -- Next to no stub either, when there is such a place: two lines side by side are hard to tell
  -- apart.
  local function roomy(place)
    return free(place) and not taken[place - 1] and not taken[place + 1]
  end
  local link
  for step = 0, last - first do
    link = link or (roomy(middle + step) and middle + step) or (roomy(middle - step) and middle - step)
  end
  local step = 0
  while not link do
    link = (free(middle + step) and middle + step) or (free(middle - step) and middle - step) or nil
    step = step + 1
  end
  taken[link] = true
  ---@type mermaid_text.layout.Part
  local upper = { net = part.net, ups = part.ups, downs = {}, link = link }
  ---@type mermaid_text.layout.Part
  local lower = { net = part.net, ups = {}, downs = part.downs, link = link, before = upper }
  return upper, lower
end

---The parts that must be on an earlier track than each part: a part whose stub from the upper
---rank is at the cross position of another part's stub to the lower rank has to turn away
---before that one arrives, or the two would be one line.
---@param parts mermaid_text.layout.Part[]
---@return table<mermaid_text.layout.Part, mermaid_text.layout.Part[]>
local function earlier_parts(parts)
  ---@type table<integer, mermaid_text.layout.Part>
  local arriving = {}
  for _, part in ipairs(parts) do
    for _, port in ipairs(part.downs) do
      arriving[column(port)] = part
    end
  end
  ---@type table<mermaid_text.layout.Part, mermaid_text.layout.Part[]>
  local earlier = {}
  for _, part in ipairs(parts) do
    earlier[part] = { part.before }
  end
  for _, part in ipairs(parts) do
    for _, port in ipairs(part.ups) do
      local other = arriving[column(port)]
      if other and other ~= part then
        table.insert(earlier[other], part)
      end
    end
  end
  return earlier
end

---How many times the lines of two parts cross when `upper` is on an earlier track than `lower`:
---the stubs of `lower` to the upper rank pass the track of `upper`, and the stubs of `upper` to
---the lower rank pass the track of `lower`.
---@param upper mermaid_text.layout.Part
---@param lower mermaid_text.layout.Part
---@return integer
local function crossings(upper, lower)
  local count = 0
  local first, last = span(upper)
  for _, port in ipairs(lower.ups) do
    count = count + ((column(port) >= first and column(port) <= last) and 1 or 0)
  end
  first, last = span(lower)
  for _, port in ipairs(upper.downs) do
    count = count + ((column(port) >= first and column(port) <= last) and 1 or 0)
  end
  return count
end

---Sort `parts` so that each comes after the parts that must be on an earlier track. Of the parts
---that may come next, the one whose lines cross the least when it is before the others does.
---@param parts mermaid_text.layout.Part[]
---@param earlier table<mermaid_text.layout.Part, mermaid_text.layout.Part[]>
---@return mermaid_text.layout.Part[] sorted
---@return mermaid_text.layout.Part|nil stuck a part of a circle of such demands, when there is one
local function sort_parts(parts, earlier)
  local sorted, placed = {}, {}
  -- What each part gains by coming before all the others left, kept up to date as parts are
  -- placed: counting the crossings of every pair again for each place takes far longer.
  ---@type table<mermaid_text.layout.Part, integer>
  local gains = {}
  for _, part in ipairs(parts) do
    gains[part] = 0
  end
  for index, part in ipairs(parts) do
    for second = index + 1, #parts do
      local other = parts[second]
      local gain = crossings(other, part) - crossings(part, other)
      gains[part] = gains[part] + gain
      gains[other] = gains[other] - gain
    end
  end
  while #sorted < #parts do
    ---@type mermaid_text.layout.Part|nil
    local best
    local best_gain = -math.huge
    for _, part in ipairs(parts) do
      local free = not placed[part]
      for _, other in ipairs(earlier[part]) do
        free = free and placed[other] == true
      end
      if free and gains[part] > best_gain then
        best, best_gain = part, gains[part]
      end
    end
    if not best then
      break
    end
    placed[best] = true
    sorted[#sorted + 1] = best
    for _, part in ipairs(parts) do
      if not placed[part] then
        gains[part] = gains[part] - (crossings(best, part) - crossings(part, best))
      end
    end
  end
  for _, part in ipairs(parts) do
    -- Only a part with stubs on both sides can be in a circle, and cutting it breaks the circle.
    if not placed[part] and #part.ups > 0 and #part.downs > 0 then
      return sorted, part
    end
  end
  return sorted, nil
end

---The parts of a gap that need a track, in the order of their tracks. A circle of parts that
---each must come before the next is broken by cutting one of them in two.
---@param nets mermaid_text.layout.Net[]
---@param blocked integer[] cross positions no link may use: the sides of the frames the gap passes
---@return mermaid_text.layout.Part[] sorted the parts with a track, each after those it must follow
---@return table<mermaid_text.layout.Part, mermaid_text.layout.Part[]> earlier
---@return mermaid_text.layout.Part[] straight the parts that are one straight line
local function gap_parts(nets, blocked)
  ---@type mermaid_text.layout.Part[]
  local parts, straight = {}, {}
  ---@type table<integer, boolean>
  local taken = {}
  for _, c in ipairs(blocked) do
    taken[c] = true
  end
  for _, net in ipairs(nets) do
    ---@type mermaid_text.layout.Part
    local part = { net = net, ups = net.uppers, downs = net.lowers }
    local first, last = span(part)
    for _, ports in ipairs({ net.uppers, net.lowers }) do
      for _, port in ipairs(ports) do
        taken[column(port)] = true
      end
    end
    table.insert(first == last and straight or parts, part)
  end
  while true do
    local earlier = earlier_parts(parts)
    local sorted, stuck = sort_parts(parts, earlier)
    if not stuck then
      return sorted, earlier, straight
    end
    local upper, lower = split_part(stuck, taken)
    for index, part in ipairs(parts) do
      if part == stuck then
        parts[index] = upper
        table.insert(parts, index + 1, lower)
        break
      end
    end
  end
end

---Give the parts of a gap their tracks: each on the first track after the ones it must follow
---where the line along the track meets no other part's.
---@param nets mermaid_text.layout.Net[]
---@param blocked integer[] see gap_parts()
---@return mermaid_text.layout.Part[] parts all the parts of the gap
---@return integer tracks the number of tracks used
local function assign_tracks(nets, blocked)
  local sorted, earlier, straight = gap_parts(nets, blocked)
  ---@type { [1]: integer, [2]: integer }[][]
  local tracks = {}
  for _, part in ipairs(sorted) do
    local track = 1
    for _, other in ipairs(earlier[part]) do
      track = math.max(track, other.track + 1)
    end
    local first, last = span(part)
    local function taken()
      for _, used in ipairs(tracks[track] or {}) do
        if first <= used[2] + 1 and last >= used[1] - 1 then
          return true
        end
      end
      return false
    end
    while taken() do
      track = track + 1
    end
    part.track = track
    for index = #tracks + 1, track do
      tracks[index] = {}
    end
    table.insert(tracks[track], { first, last })
  end
  for _, part in ipairs(straight) do
    sorted[#sorted + 1] = part
  end
  return sorted, #tracks
end

---A gap as it is drawn.
---@class mermaid_text.layout.Gap
---@field parts mermaid_text.layout.Part[]
---@field first_track integer main position of its first track

---The clusters with a frame that are directly in `cluster`, or in a region of it.
---@param cluster mermaid_text.layout.Cluster
---@return mermaid_text.layout.Cluster[]
local function framed_children(cluster)
  local framed = {}
  for _, child in ipairs(cluster.children) do
    if child.region then
      util.extend(framed, util.filter(child.children, has_frame))
    elseif has_frame(child) then
      framed[#framed + 1] = child
    end
  end
  return framed
end

---Whether an end of an edge is drawn at one of `ports`.
---@param ports mermaid_text.layout.Port[]
---@return boolean
local function any_end(ports)
  for _, port in ipairs(ports) do
    if is_end(port) then
      return true
    end
  end
  return false
end

---The cells the ends of a net at `ports` need along their lines, for the head and the text there.
---@param net mermaid_text.layout.Net
---@param way "upper"|"lower" the ends of the net that `ports` are
---@param ports mermaid_text.layout.Port[]
---@param metrics mermaid_text.layout.Metrics
---@return integer
local function end_room(net, way, ports, metrics)
  ---@type mermaid_text.Head|nil
  local head = net[way .. "_head"]
  ---@type integer
  local width = net[way .. "_width"]
  if not any_end(ports) then
    return head and 1 or 0
  elseif width == 0 then
    return head and head_length(head) or 0
  elseif metrics.horizontal then
    -- The spaces on either side of the text, and a piece of line after it.
    return head_length(head) + width + 3
  end
  return head_length(head)
end

---Give each cluster the blank cells its frame needs around it, for the ends of the lines cut at it.
---@param nets mermaid_text.layout.Net[][]
---@param metrics mermaid_text.layout.Metrics
local function clear_frames(nets, metrics)
  for _, gap in ipairs(nets) do
    for _, net in ipairs(gap) do
      for _, port in ipairs(net.uppers) do
        if port.clip then
          port.clip.clear_bottom = math.max(port.clip.clear_bottom, end_room(net, "upper", { port }, metrics))
        end
      end
      for _, port in ipairs(net.lowers) do
        if port.clip then
          port.clip.clear_top = math.max(port.clip.clear_top, end_room(net, "lower", { port }, metrics))
        end
      end
    end
  end
end

---The blank cells between the boxes of `rank` and the frames that start (`side` "up") or end ("down")
---there: one, or more for the ends of edges at the boxes in such a frame.
---@param rank mermaid_text.layout.Vertex[]
---@param side "up"|"down"
---@param metrics mermaid_text.layout.Metrics
---@return integer
local function frame_pad(rank, side, metrics)
  local pad = 1
  for _, vertex in ipairs(rank) do
    local cluster = vertex.node and vertex.cluster
    if cluster and (side == "up" and cluster.first or cluster.last) == vertex.rank then
      for _, port in ipairs(vertex[side]) do
        if not port.clip then
          pad = math.max(pad, end_room(port.net, side == "up" and "lower" or "upper", { port }, metrics))
        end
      end
    end
  end
  return pad
end

---How far before the boxes of `rank` the frame of `cluster`, which starts there, does: the frames
---nested in it that start there too are between.
---@param cluster mermaid_text.layout.Cluster
---@param rank integer
---@param pad integer the blank cells between the boxes and the innermost frames
---@return integer
local function opening_distance(cluster, rank, pad)
  local distance = pad + 1
  for _, child in ipairs(framed_children(cluster)) do
    if child.first == rank then
      distance = math.max(distance, opening_distance(child, rank, pad) + 1 + child.clear_top)
    end
  end
  return distance
end

---The cross positions of the sides of the frames and of the rules between regions the gap after `rank` passes.
---@param clusters mermaid_text.layout.Cluster[]
---@param rank integer
---@return integer[]
local function blocked_columns(clusters, rank)
  ---@type integer[]
  local blocked = {}
  for _, cluster in ipairs(clusters) do
    if cluster.first <= rank and cluster.last > rank then
      if has_frame(cluster) or cluster.ruled then
        blocked[#blocked + 1] = cluster.lefts[1].c
      end
      if has_frame(cluster) then
        blocked[#blocked + 1] = cluster.rights[1].c
      end
    end
  end
  return blocked
end

---The frames whose left side on the cross axis (their top on the canvas, left to right and right
---to left) a line along a track of the gap after `rank` crosses.
---@param parts mermaid_text.layout.Part[] the parts of the gap
---@param clusters mermaid_text.layout.Cluster[]
---@param rank integer
---@return mermaid_text.layout.Cluster[]
local function crossed_frames(parts, clusters, rank)
  ---@type mermaid_text.layout.Cluster[]
  local crossed = {}
  for _, cluster in ipairs(clusters) do
    local left = cluster.lefts[1].c
    local passed = has_frame(cluster) and cluster.first <= rank and cluster.last > rank
    for _, part in ipairs(passed and parts or {}) do
      local first, last = span(part)
      if part.track and first < left and last > left then
        crossed[#crossed + 1] = cluster
        break
      end
    end
  end
  return crossed
end

---Give the frames that start in `rank` their tops, in the band before its boxes, and return where
---the boxes start.
---@param opening mermaid_text.layout.Cluster[] the clusters whose first rank it is
---@param rank integer
---@param start integer where the rank starts on the main axis
---@param pad integer see opening_distance()
---@return integer
local function open_frames(opening, rank, start, pad)
  local band = 0
  local distances = {}
  for _, cluster in ipairs(opening) do
    distances[cluster] = opening_distance(cluster, rank, pad)
    band = math.max(band, distances[cluster])
  end
  for _, cluster in ipairs(opening) do
    -- The lanes start together, whatever is in them.
    cluster.top = cluster.lane and start or start + band - distances[cluster]
  end
  return start + band
end

---Give a frame that ends in `rank` its bottom, after those nested in it that end there, and long
---enough for its title left to right and right to left (see place_main()).
---@param cluster mermaid_text.layout.Cluster
---@param rank integer
---@param after integer where the boxes of the rank end on the main axis
---@param direction mermaid_text.Direction
---@param pad integer the blank cells between the boxes and the innermost frames
---@return integer bottom
local function close_frame(cluster, rank, after, direction, pad)
  local bottom = after + pad
  for _, child in ipairs(framed_children(cluster)) do
    if child.last == rank then
      bottom = math.max(bottom, child.bottom + 1 + child.clear_bottom)
    end
  end
  if direction == "LR" or direction == "RL" then
    bottom = math.max(bottom, cluster.top + cluster.title_width + 5)
  end
  if direction == "RL" and cluster.crossed then
    bottom = math.max(bottom, cluster.crossed + cluster.title_width + 4)
  end
  cluster.bottom = bottom
  return bottom
end

---The cells the longest box, note or label of `rank` takes along the main axis.
---@param rank mermaid_text.layout.Vertex[]
---@return integer
local function rank_size(rank)
  -- A rank that only long edges pass, which a longer link makes, has a cell of each of their lines.
  local size = 1
  for _, vertex in ipairs(rank) do
    size = math.max(size, vertex.msize)
    for _, note in ipairs(vertex.notes or {}) do
      size = math.max(size, note.msize)
    end
  end
  return size
end

---Where the dotted lines of the notes on a side of `vertex` are on the main axis: in the middle of its box, or
---past the loops on that side.
---@param vertex mermaid_text.layout.Vertex
---@param side "left"|"right"
---@param direction mermaid_text.Direction
---@return integer
local function note_line(vertex, side, direction)
  if side == "right" and vertex.past_loops then
    return vertex.m + vertex.past_loops
  end
  if vertex.sides and direction == "RL" then
    -- The middle on the canvas, where the figure of an actor is.
    return vertex.m + math.ceil((vertex.msize - 1) / 2)
  end
  return vertex.m + math.floor((vertex.msize - 1) / 2)
end

---Place the ranks and the gaps between them along the main axis. A rank is as long as its
---longest box, note or label, and a shorter one sits in its middle, but for a note whose dotted line would
---miss its text there: it is as far off as the line needs. A gap has a row for each of its
---tracks, and rows before and after them for the heads and the texts of the ends there. A rank where
---frames start has a band before its boxes for their tops, two rows for each frame nested in the next
---(its border and a blank row, or more of them for such ends); one where frames end has a band after
---them for their bottoms. Left to right and right to left, the title of a frame runs along the main
---axis, from the start of its frame on the canvas: the frame is as long as its title needs, and the
---gaps whose lines cross the top side of the frame (on the canvas) are kept clear of the title.
---@param ranks mermaid_text.layout.Vertex[][]
---@param nets mermaid_text.layout.Net[][]
---@param metrics mermaid_text.layout.Metrics
---@param clusters mermaid_text.layout.Cluster[]
---@param direction mermaid_text.Direction
---@return mermaid_text.layout.Gap[] gaps
---@return integer extent the length of the diagram along the main axis
local function place_main(ranks, nets, metrics, clusters, direction)
  ---@type table<integer, mermaid_text.layout.Cluster[]>
  local opening, closing = {}, {}
  for _, cluster in ipairs(clusters) do
    if has_frame(cluster) then
      opening[cluster.first] = opening[cluster.first] or {}
      table.insert(opening[cluster.first], cluster)
      closing[cluster.last] = closing[cluster.last] or {}
      table.insert(closing[cluster.last], cluster)
    end
  end
  for _, list in pairs(closing) do
    -- The inner frames first: an outer one ends after them.
    table.sort(list, function(a, b)
      if a.depth ~= b.depth then
        return a.depth > b.depth
      end
      return a.index < b.index
    end)
  end
  clear_frames(nets, metrics)
  ---@type mermaid_text.layout.Gap[]
  local gaps = {}
  local start = 0
  for index, rank in ipairs(ranks) do
    ---@type mermaid_text.layout.Part[], integer
    local parts, tracks = {}, 0
    ---@type mermaid_text.layout.Cluster[]
    local crossed = {}
    if nets[index] then
      parts, tracks = assign_tracks(nets[index], blocked_columns(clusters, index))
      crossed = metrics.horizontal and crossed_frames(parts, clusters, index) or {}
    end
    local size = rank_size(rank)
    local boxes = open_frames(opening[index] or {}, index, start, frame_pad(rank, "up", metrics))
    local finish = boxes + size
    local pad = frame_pad(rank, "down", metrics)
    for _, cluster in ipairs(direction == "LR" and crossed or {}) do
      -- The title ends before the gap; its frame started in this rank or before.
      finish = math.max(finish, cluster.top + cluster.title_width + 5)
    end
    for _, cluster in ipairs(closing[index] or {}) do
      finish = math.max(finish, close_frame(cluster, index, boxes + size, direction, pad) + 1)
    end
    for _, cluster in ipairs(closing[index] or {}) do
      -- The lanes end together, with the diagram.
      cluster.bottom = cluster.lane and finish - 1 or cluster.bottom
    end
    for _, vertex in ipairs(rank) do
      if vertex.label then
        vertex.label_m = boxes + math.floor((size - vertex.msize) / 2)
        vertex.label_msize = vertex.msize
      end
      -- The point of a long edge is a line through the whole rank, under its label if it has one.
      if vertex.node then
        vertex.m = boxes + math.floor((size - vertex.msize) / 2)
        for _, note in ipairs(vertex.notes or {}) do
          note.m = boxes + math.floor((size - note.msize) / 2)
          -- The middles of the box and of the note are each rounded, so they may be a cell apart, and a line past
          -- the loops is not in the middle. It is not at the end of the box, so the note stays in the rank.
          local line = note_line(vertex, note.side, direction)
          note.m = math.max(line - note.msize + 2, math.min(note.m, line - 1))
        end
      else
        vertex.msize = finish - start
        vertex.m = start
      end
    end
    start = finish
    if nets[index] then
      -- The heads and the texts next to the upper rank take the first rows, those next to the lower
      -- one the last.
      local lead, trail, length = metrics.lead, 1, metrics.min_gap
      local least = tracks
      local upper_texts, lower_texts = false, false
      for _, net in ipairs(nets[index]) do
        local upper = end_room(net, "upper", net.uppers, metrics)
        local lower = end_room(net, "lower", net.lowers, metrics)
        lead, trail = math.max(lead, upper), math.max(trail, lower)
        -- A cell of line at least is left of each line.
        length = math.max(length, upper + 1 + lower)
        -- A line with a head at both ends needs a cell between them, on a track or not.
        least = (upper > 0 and lower > 0) and math.max(least, 1) or least
        upper_texts = upper_texts or (net.upper_width > 0 and any_end(net.uppers))
        lower_texts = lower_texts or (net.lower_width > 0 and any_end(net.lowers))
      end
      if upper_texts and lower_texts then
        -- A row between the texts of either rank.
        least = math.max(least, 1)
      end
      gaps[index] = { parts = parts, first_track = start + lead }
      start = start + math.max(length, lead + least + trail)
    end
    for _, cluster in ipairs(direction == "RL" and crossed or {}) do
      cluster.crossed = start
    end
  end
  return gaps, start
end

---Draws on the canvas at positions given on the layout's two axes.
---@class mermaid_text.layout.Pen
---@field canvas mermaid_text.Canvas
---@field direction mermaid_text.Direction
---@field extent integer the length of the diagram along the main axis
---@field measure mermaid_text.Measure
local Pen = {}
Pen.__index = Pen

---The arrowhead of a forward edge and of a reversed one, by direction.
---@type table<mermaid_text.Direction, { [1]: string, [2]: string }>
local ARROWS = {
  TB = { "down", "up" },
  BT = { "up", "down" },
  LR = { "right", "left" },
  RL = { "left", "right" },
}

---The canvas cell of a position: the main axis is y for a top-down diagram and x for a
---left-to-right one, counted from the far end for the two reverse directions.
---@param m integer
---@param c integer
---@return integer x
---@return integer y
function Pen:cell(m, c)
  if self.direction == "TB" then
    return c, m
  elseif self.direction == "BT" then
    return c, self.extent - 1 - m
  elseif self.direction == "LR" then
    return m, c
  end
  return self.extent - 1 - m, c
end

---@param m1 integer
---@param c1 integer
---@param m2 integer
---@param c2 integer
---@param net? mermaid_text.layout.Net the net the line is part of; nil for the point of a long edge
---@param line? mermaid_text.Line the line of the point of a long edge; a net's lines are drawn with its own
function Pen:line(m1, c1, m2, c2, net, line)
  local x1, y1 = self:cell(m1, c1)
  local x2, y2 = self:cell(m2, c2)
  self.canvas:line(x1, y1, x2, y2, "edge", net and net.group, net and net.line or line)
end

---@param m integer
---@param c integer
---@param upward boolean the head points at the upper rank
---@param head mermaid_text.Head
function Pen:arrow(m, c, upward, head)
  local x, y = self:cell(m, c)
  self.canvas:arrow(x, y, ARROWS[self.direction][upward and 2 or 1], head)
end

---Where the parts of an actor are on the canvas: its box, its figure and the rows of its figure and its label.
---@class mermaid_text.layout.ActorRows
---@field x integer
---@field y integer
---@field right integer the last column of the box
---@field bottom integer the last row of the box
---@field centre integer the column of the middle of the figure
---@field top integer the row of the head
---@field first table<integer, integer> the first cell of what is drawn in a row
---@field last table<integer, integer>

---Tell the ports of the actor `vertex` how far their lines go on inside its box, on the sides without a border.
---@param vertex mermaid_text.layout.Vertex
---@param rows mermaid_text.layout.ActorRows
function Pen:actor_ports(vertex, rows)
  local horizontal = self.direction == "LR" or self.direction == "RL"
  local forward = self.direction == "LR" or self.direction == "TB"
  for _, side in ipairs({ "up", "down" }) do
    -- Whether the ports are on the left or the top on the canvas.
    local near = (side == "up") == forward
    for _, port in ipairs(vertex[side]) do
      if not port.clip and not vertex.sides[side] then
        if horizontal then
          -- A blank cell before the row.
          local row = column(port)
          port.inset = near and rows.first[row] - 2 - rows.x or rows.right - rows.last[row] - 2
        else
          -- Next to the head of the figure or the label. A line without a head joins it.
          local head = port.net.upper_head
          if side == "up" then
            head = port.net.lower_head
          end
          port.inset = (near and rows.top - rows.y or rows.bottom - (rows.top + FIGURE_SIZE + #vertex.node.label - 1))
            - (head and 1 or 0)
        end
      end
    end
  end
end

---Draw the dotted lines of the notes of the actor `vertex` inside its box.
---@param vertex mermaid_text.layout.Vertex
---@param rows mermaid_text.layout.ActorRows
function Pen:actor_notes(vertex, rows)
  local horizontal = self.direction == "LR" or self.direction == "RL"
  -- The dotted line of a note goes on inside the box too, unless it starts at the border on the side of the self-loops.
  local middle = rows.y + math.floor((rows.bottom - rows.y) / 2)
  if self.direction == "BT" then
    middle = rows.y + math.ceil((rows.bottom - rows.y) / 2)
  end
  local label, label_bottom = vertex.node.label, rows.bottom
  for index = #label, 1, -1 do
    if not is_blank(label[index]) then
      break
    end
    label_bottom = label_bottom - 1
  end
  -- Only the first note of a side is beside the actor.
  ---@type table<string, boolean>
  local seen = {}
  for _, note in ipairs(vertex.notes or {}) do
    local joined = not seen[note.side] and (note.side == "left" or not vertex.sides.beside)
    seen[note.side] = true
    if joined and horizontal and note.side == "left" then
      self.canvas:line(rows.centre, rows.y, rows.centre, rows.top, "edge", nil, "dotted")
    elseif joined and not horizontal and note.side == "left" then
      self.canvas:line(rows.x, middle, rows.first[middle] - 2, middle, "edge", nil, "dotted")
    elseif joined and horizontal and label_bottom < rows.bottom then
      -- Up to the last line of the label that is not blank.
      for row = label_bottom + 1, rows.bottom do
        self.canvas:text(rows.centre, row, "┆", "edge")
      end
    elseif joined and not horizontal then
      self.canvas:line(rows.last[middle] + 2, middle, rows.right, middle, "edge", nil, "dotted")
    end
  end
end

---Draw the actor `vertex`, whose box is given, with the sides that have a border, and tell its ports how far the lines
---go on inside the box on the others.
---@param vertex mermaid_text.layout.Vertex
---@param x integer
---@param y integer
---@param width integer
---@param height integer
function Pen:actor(vertex, x, y, width, height)
  local label, sides = vertex.node.label, vertex.sides --[[@as mermaid_text.layout.Sides]]
  local horizontal = self.direction == "LR" or self.direction == "RL"
  -- The sides on the canvas.
  local forward = self.direction == "LR" or self.direction == "TB"
  local before, after = sides[forward and "up" or "down"], sides[forward and "down" or "up"]
  local right, bottom = x + width - 1, y + height - 1
  local borders = {
    { before, x, y, horizontal and x or right, horizontal and bottom or y },
    { after, horizontal and right or x, horizontal and y or bottom, right, bottom },
    { sides.beside, horizontal and x or right, horizontal and bottom or y, right, bottom },
  }
  for _, border in ipairs(borders) do
    if border[1] then
      self.canvas:line(border[2], border[3], border[4], border[5], "node")
    end
  end

  -- In the middle of the rows between the borders. Left to right a note or a loop is below: the rows to spare are above.
  local first_row = y + ((not horizontal and before) and 1 or 0)
  local last_row = bottom - ((horizontal and sides.beside or not horizontal and after) and 1 or 0)
  local spare = last_row - first_row + 1 - FIGURE_SIZE - #label
  local centre, top = x + math.floor((width - 1) / 2), first_row + (horizontal and spare or math.floor(spare / 2))
  self.canvas:box(centre - 1, top, FIGURE_SIZE, FIGURE_SIZE, "actor")
  -- The first and the last cell of each row.
  ---@type table<integer, integer>, table<integer, integer>
  local first, last = {}, {}
  for row = top, top + FIGURE_SIZE - 1 do
    first[row], last[row] = centre - 1, centre + 1
  end
  first[top], last[top] = centre, centre
  for index, line in ipairs(label) do
    local row = top + FIGURE_SIZE + index - 1
    local from, to = label_cells(width, self.measure.width(line))
    first[row], last[row] = x + from, x + to
    self.canvas:text(x + from, row, line, "text")
  end

  local rows = { x = x, y = y, right = right, bottom = bottom, centre = centre, top = top, first = first, last = last }
  self:actor_ports(vertex, rows)
  self:actor_notes(vertex, rows)
end

---Draw the picture of a vertex in the middle of its box, with its frame if it has one, to which the rules of the
---picture go on.
---@param picture mermaid_text.layout.Picture
---@param x integer
---@param y integer
---@param width integer
---@param height integer
function Pen:picture(picture, x, y, width, height)
  if picture.title then
    self.canvas:frame(x, y, width, height, picture.title)
  end
  picture.x = x + math.floor((width - picture.width) / 2)
  picture.y = y + math.floor((height - picture.height) / 2)
  self.canvas:put(picture.x, picture.y, picture.canvas)
  for _, rule in ipairs(picture.rules) do
    if rule.horizontal then
      local row, last = picture.y + rule.at, picture.x + picture.width - 1
      self.canvas:line(x + 1, row, picture.x, row, "edge", rule.group, "dotted")
      self.canvas:line(last, row, x + width - 2, row, "edge", rule.group, "dotted")
    else
      local column_x, last = picture.x + rule.at, picture.y + picture.height - 1
      self.canvas:line(column_x, y + 1, column_x, picture.y, "edge", rule.group, "dotted")
      self.canvas:line(column_x, last, column_x, y + height - 2, "edge", rule.group, "dotted")
    end
  end
end

---Draw the box of `vertex` with its label, each line in the middle of the room its shape leaves, and
---its compartments under the label. The rows a box with compartments has to spare are at its end, in the
---last one.
---@param vertex mermaid_text.layout.Vertex
---@return mermaid_text.layout.Box
function Pen:box(vertex)
  local first = vertex.c + vertex.box_offset
  local x1, y1 = self:cell(vertex.m, first)
  local x2, y2 = self:cell(vertex.m + vertex.msize - 1, first + vertex.box_csize - 1)
  local x, y = math.min(x1, x2), math.min(y1, y2)
  local width, height = math.abs(x2 - x1) + 1, math.abs(y2 - y1) + 1
  local shape = vertex.node.shape
  if shape == "actor" then
    self:actor(vertex, x, y, width, height)
    return { id = vertex.node.id, x = x, y = y, width = width, height = height }
  elseif vertex.picture then
    self:picture(vertex.picture, x, y, width, height)
    return { id = vertex.node.id, x = x, y = y, width = width, height = height }
  end
  self.canvas:box(x, y, width, height, shape)
  local extra = SHAPES[shape] or SHAPES.rect
  -- The extra lines of a shape are on its top and on its sides.
  local inner_x, inner_y = x + 1 + math.floor(extra.width / 2), y + 1 + extra.height
  local inner_width, inner_height = width - 2 - extra.width, height - 2 - extra.height
  -- A mark and a bar have no room for one.
  local label, sections = extra.bare and {} or vertex.node.label, vertex.sections or {}
  local label_height = #sections > 0 and #label or inner_height
  local top = inner_y + math.floor((label_height - #label) / 2)
  for index, line in ipairs(label) do
    local left = inner_x + math.floor((inner_width - self.measure.width(line)) / 2)
    -- The label of a node with compartments is their title, told apart from the rows.
    self.canvas:text(left, top + index - 1, line, vertex.sections and "node" or "text")
  end
  local rule = inner_y + label_height
  for _, section in ipairs(sections) do
    -- From border to border, which it joins where they are straight lines.
    self.canvas:line(x, rule, x + width - 1, rule, "node")
    for index, row in ipairs(section.rows) do
      for column_index, cell in ipairs(row) do
        self.canvas:text(inner_x + 1 + section.columns[column_index], rule + index, cell, "text")
      end
    end
    rule = rule + 1 + section.height
  end
  return { id = vertex.node.id, x = x, y = y, width = width, height = height }
end

---Draw the self-loops of `vertex`, each with its label over the line along the box. A loop leaves the
---box at its end nearer to the start of the main axis, so it points the way the other edges do.
---@param vertex mermaid_text.layout.Vertex with loops
function Pen:loops(vertex)
  local horizontal = self.direction == "LR" or self.direction == "RL"
  -- The last cell of the box on the cross axis, where the loops start.
  local side = vertex.c + vertex.box_offset + vertex.box_csize - 1
  for _, loop in ipairs(vertex.loops) do
    local edge, first, along = loop.edge, vertex.m + loop.m, side + loop.turn
    local last = first + loop.msize - 1
    ---@param m integer
    ---@param head? mermaid_text.Head
    ---@param text? string
    local function finish(m, head, text)
      -- A line with a head there starts next to the box, one without joins its border.
      self:line(m, side + (head and 1 or 0), m, along, nil, edge.line)
      if head then
        local x, y = self:cell(m, side + 1)
        self.canvas:arrow(x, y, horizontal and "up" or "left", head)
      end
      if text and horizontal then
        local x, y = self:cell(m, side + 1)
        self.canvas:text(x + TEXT_STEP, y, text, "text")
      elseif text then
        local x, y = self:cell(m, side + 1 + head_length(head))
        self.canvas:text(x, y, " " .. text .. " ", "text")
      end
    end
    finish(first, edge.tail, edge.tail_label)
    finish(last, edge.head, edge.head_label)
    self:line(first, along, last, along, nil, edge.line)
    if edge.label then
      local x1, y1 = self:cell(first + 1 + loop.label_m, side + loop.label_c)
      local x2, y2 = self:cell(last - 1 - loop.label_m, side + loop.label_c)
      local x, y = math.min(x1, x2), math.min(y1, y2)
      if horizontal then
        -- The spaces on either side of the text, on the row of the line.
        local _, line_row = self:cell(first, along)
        self.canvas:text(x, line_row, (" "):rep(loop.label_width + 2), "text")
        x = x + 1
      end
      for index, line in ipairs(edge.label) do
        local left = x + math.floor((loop.label_width - self.measure.width(line)) / 2)
        self.canvas:text(left, y + index - 1, line, "text")
      end
    end
  end
end

---Draw the notes of `vertex`, each joined to what is before it on its side by a dotted line: the box, whose
---loops are on the way to the first one on the right, or a note.
---@param vertex mermaid_text.layout.Vertex with notes
---@return mermaid_text.layout.NoteBox[]
function Pen:notes(vertex)
  local horizontal = self.direction == "LR" or self.direction == "RL"
  local gap = NOTE_GAP[horizontal]
  -- The cell after the box, where the line to the first note on the right starts.
  local after = vertex.c + vertex.box_offset + vertex.box_csize
  ---@type mermaid_text.layout.NoteBox[]
  local drawn = {}
  for _, note in ipairs(vertex.notes) do
    local first = vertex.c + note.offset
    local x1, y1 = self:cell(note.m, first)
    local x2, y2 = self:cell(note.m + note.msize - 1, first + note.csize - 1)
    local x, y = math.min(x1, x2), math.min(y1, y2)
    local width, height = math.abs(x2 - x1) + 1, math.abs(y2 - y1) + 1
    self.canvas:box(x, y, width, height)
    for index, line in ipairs(note.text) do
      self.canvas:text(x + 2, y + index, line, "text")
    end
    local from, to = first + note.csize, first + note.csize + gap - 1
    if note.side == "right" then
      from, to = after, first - 1
      after = first + note.csize
    end
    local line = note_line(vertex, note.side, self.direction)
    for c = from, to do
      local left, top = self:cell(line, c)
      self.canvas:text(left, top, NOTE_JOINS[horizontal], "edge")
    end
    drawn[#drawn + 1] =
      { id = vertex.node.id, side = note.side, text = note.text, x = x, y = y, width = width, height = height }
  end
  return drawn
end

---Write the label of `vertex` over the line through it, each line of text in the middle of the
---label's room. In a left-to-right diagram the line runs along a line of the text: the spaces on
---either side of that one are written too, so the line stops a cell before the text.
---@param vertex mermaid_text.layout.Vertex with a label
function Pen:label(vertex)
  local label = vertex.label --[[@as string[] ]]
  local label_m = vertex.label_m --[[@as integer]]
  local x1, y1 = self:cell(label_m, vertex.c)
  local x2, y2 = self:cell(label_m + vertex.label_msize - 1, vertex.c + vertex.csize - 1)
  local x, y = math.min(x1, x2), math.min(y1, y2)
  local width = math.abs(x2 - x1) + 1
  local horizontal = self.direction == "LR" or self.direction == "RL"
  -- The row the line runs along, left to right: the one of the label's port.
  local _, line_row = self:cell(label_m, column(vertex.up[1]))
  for index, line in ipairs(label) do
    local row = y + index - 1
    if horizontal and row == line_row then
      self.canvas:text(x, row, (" "):rep(width), "text")
    end
    local left = x + 1 + math.floor((width - 2 - self.measure.width(line)) / 2)
    self.canvas:text(left, row, line, "text")
  end
end

---The last cell of the line of `port`, or its head, inside the box of an actor, on the main axis.
---@param port mermaid_text.layout.Port with an inset
---@param upper boolean it is an upper port of its net
---@return integer
local function inset_end(port, upper)
  local vertex = port.vertex
  return upper and vertex.m + vertex.msize - 1 - port.inset or vertex.m + port.inset
end

---The cell of the line of `port` next to the box or the frame it ends at, on the main axis.
---@param port mermaid_text.layout.Port
---@param upper boolean it is an upper port of its net
---@return integer
local function first_cell(port, upper)
  if port.clip then
    return upper and port.clip.bottom + 1 or port.clip.top - 1
  end
  local vertex = port.vertex
  if port.inset then
    return inset_end(port, upper)
  end
  return upper and vertex.m + vertex.msize or vertex.m - 1
end

---Where the stub of an upper port starts on the main axis: on the border of its box, which the
---line joins, or next to the box when the stub ends in a head. A line cut short at a frame starts
---next to the frame, which it joins when it has no head.
---@param port mermaid_text.layout.Port
---@return integer
local function upper_end(port)
  if port.clip then
    return port.clip.bottom + 1
  elseif port.inset then
    return inset_end(port, true)
  end
  local vertex = port.vertex
  local head = port.net.upper_head ~= nil and vertex.node ~= nil
  return vertex.m + vertex.msize - (head and 0 or 1)
end

---Where the stub of a lower port ends on the main axis.
---@param port mermaid_text.layout.Port
---@return integer
local function lower_end(port)
  if port.clip then
    return port.clip.top - 1
  elseif port.inset then
    return inset_end(port, false)
  end
  local vertex = port.vertex
  local head = port.net.lower_head ~= nil and vertex.node ~= nil
  return vertex.m - (head and 1 or 0)
end

---Draw the line along the track of a part.
---@param part mermaid_text.layout.Part
---@param gap mermaid_text.layout.Gap
function Pen:track(part, gap)
  if part.track then
    local track = gap.first_track + part.track - 1
    local first, last = span(part)
    self:line(track, first, track, last, part.net)
  end
end

---Draw the stubs of a part, and the link to its other part. They are drawn after the lines
---along the tracks: where a stub crosses another net's track, it passes over it.
---@param part mermaid_text.layout.Part
---@param gap mermaid_text.layout.Gap
function Pen:stubs(part, gap)
  if not part.track then
    local upper, lower = part.ups[1], part.downs[1]
    self:line(upper_end(upper), column(upper), lower_end(lower), column(lower), part.net)
    return
  end
  local track = gap.first_track + part.track - 1
  for _, port in ipairs(part.ups) do
    self:line(upper_end(port), column(port), track, column(port), part.net)
  end
  for _, port in ipairs(part.downs) do
    self:line(track, column(port), lower_end(port), column(port), part.net)
  end
  if part.before then
    self:line(gap.first_track + part.before.track - 1, part.link, track, part.link, part.net)
  end
end

---Join the lines of a net that end at a frame without a head to the frame's border.
---@param net mermaid_text.layout.Net
function Pen:joins(net)
  for _, port in ipairs(net.upper_head and {} or net.uppers) do
    if port.clip then
      local x1, y1 = self:cell(upper_end(port), column(port))
      local x2, y2 = self:cell(port.clip.bottom, column(port))
      self.canvas:join(x1, y1, x2, y2)
    end
  end
  for _, port in ipairs(net.lower_head and {} or net.lowers) do
    if port.clip then
      local x1, y1 = self:cell(lower_end(port), column(port))
      local x2, y2 = self:cell(port.clip.top, column(port))
      self.canvas:join(x1, y1, x2, y2)
    end
  end
end

---Draw the frame of a cluster, with its own canvas group, and its title on the top side of the
---frame on the canvas: from the start of that side, or, top-down and bottom-up, after the lines
---that cross it when they leave no room before them (see title_place()).
---@param cluster mermaid_text.layout.Cluster
---@return mermaid_text.layout.Frame
function Pen:frame(cluster)
  local left, right = cluster.lefts[1].c, cluster.rights[1].c
  local x1, y1 = self:cell(cluster.top, left)
  local x2, y2 = self:cell(cluster.bottom, right)
  local x, y = math.min(x1, x2), math.min(y1, y2)
  local width, height = math.abs(x2 - x1) + 1, math.abs(y2 - y1) + 1
  local at = nil
  if self.direction == "TB" or self.direction == "BT" then
    -- The cross axis is x.
    at = title_place(cluster, left)
  end
  self.canvas:frame(x, y, width, height, cluster.title, -cluster.index, at)
  return { id = cluster.subgraph.id, x = x, y = y, width = width, height = height }
end

---Draw the rule before a region: a dashed line of its own canvas group, from one side of the frame around the
---regions to the other, or of the canvas when the regions are at the top.
---@param cluster mermaid_text.layout.Cluster a region that is not the first
---@return mermaid_text.layout.Rule|nil rule nil when it is in a frame
function Pen:rule(cluster)
  local c, parent = cluster.lefts[1].c, cluster.parent
  local x1, y1 = self:cell(parent and parent.top + 1 or 0, c)
  local x2, y2 = self:cell(parent and parent.bottom - 1 or self.extent - 1, c)
  self.canvas:line(x1, y1, x2, y2, "edge", -cluster.index, "dotted")
  if parent then
    return nil
  end
  local horizontal = self.direction == "LR" or self.direction == "RL"
  return { at = horizontal and y1 or x1, horizontal = horizontal, group = -cluster.index }
end

---Draw the heads of a net: next to the boxes and the frames at its ends that have one.
---@param net mermaid_text.layout.Net
function Pen:arrows(net)
  for _, port in ipairs(net.upper_head and net.uppers or {}) do
    if is_end(port) then
      self:arrow(upper_end(port), column(port), true, net.upper_head)
    end
  end
  for _, port in ipairs(net.lower_head and net.lowers or {}) do
    if is_end(port) then
      self:arrow(lower_end(port), column(port), false, net.lower_head)
    end
  end
end

---Write the texts of the ends of a net, next to the boxes and the frames there: to the right of the
---line, or, in a left-to-right diagram, over it after the head, with a space on either side.
---@param net mermaid_text.layout.Net
function Pen:end_texts(net)
  local horizontal = self.direction == "LR" or self.direction == "RL"
  ---@param port mermaid_text.layout.Port
  ---@param upper boolean
  ---@param text string
  ---@param width integer
  ---@param head? mermaid_text.Head
  local function write(port, upper, text, width, head)
    local m, c = first_cell(port, upper), column(port)
    if not horizontal then
      local x, y = self:cell(m, c)
      self.canvas:text(x + TEXT_STEP, y, text, "text")
      return
    end
    local step = upper and 1 or -1
    local near = m + step * head_length(head)
    local x1, y = self:cell(near, c)
    local x2 = self:cell(near + step * (width + 1), c)
    self.canvas:text(math.min(x1, x2), y, " " .. text .. " ", "text")
  end
  for _, port in ipairs(net.upper_text and net.uppers or {}) do
    if is_end(port) then
      write(port, true, net.upper_text, net.upper_width, net.upper_head)
    end
  end
  for _, port in ipairs(net.lower_text and net.lowers or {}) do
    if is_end(port) then
      write(port, false, net.lower_text, net.lower_width, net.lower_head)
    end
  end
end

---The vertices of each cluster in the rank whose band holds the top side of its frame on the
---canvas, whose lines cross that side: the first rank top-down, the last bottom-up.
---@param ranks mermaid_text.layout.Vertex[][]
---@param clusters mermaid_text.layout.Cluster[]
---@param direction mermaid_text.Direction
local function find_crossers(ranks, clusters, direction)
  for _, cluster in ipairs(clusters) do
    cluster.top_side = direction == "BT" and "down" or "up"
    local rank = ranks[direction == "BT" and cluster.last or cluster.first]
    for _, vertex in ipairs(rank) do
      if not vertex.border and inside(vertex.cluster, cluster) then
        cluster.crossers[#cluster.crossers + 1] = vertex
      end
    end
  end
end

---Draw `graph`, all of it in its direction.
---@param graph mermaid_text.Graph with at least one node
---@param pictures table<string, mermaid_text.layout.Picture> the nodes that are drawn as a frame around a picture, by id
---@param measure mermaid_text.Measure
---@param rounds? integer see M.draw()
---@param inner? boolean see M.draw()
---@return mermaid_text.Canvas|nil canvas nil when the graph cannot be laid out
---@return mermaid_text.layout.Box[]|mermaid_text.Error boxes the boxes drawn, in the order of the graph's nodes; the reason when there is no canvas
---@return mermaid_text.layout.Frame[]|nil frames the frames of the subgraphs, in the order of the graph's subgraphs, without the regions
---@return mermaid_text.layout.NoteBox[]|nil notes the notes drawn, in the order of the graph's nodes
---@return mermaid_text.layout.Rule[]|nil rules the rules between regions at the top
local function draw_part(graph, pictures, measure, rounds, inner)
  local metrics = (graph.direction == "LR" or graph.direction == "RL") and HORIZONTAL or VERTICAL
  local clusters, by_subgraph = make_clusters(graph, measure)
  local vertices, edges = orient(graph, by_subgraph, pictures)
  ---@type mermaid_text.layout.Cluster[]
  local blocks = {}
  if not metrics.horizontal and not graph.lanes then
    blocks = make_blocks(graph, vertices, clusters, function(boxes)
      return fill_rows(boxes, metrics, measure, graph.direction)
    end)
  end
  assign_ranks(vertices, edges, blocks)
  span_clusters(vertices, clusters)
  local lanes = graph.lanes and #clusters > 0
  if lanes then
    assign_slots(vertices, clusters)
  end
  local segments, err = split_edges(vertices, edges)
  if not segments then
    return nil, err --[[@as mermaid_text.Error]]
  end
  add_borders(vertices, clusters, false)
  local ranks = rank_lists(vertices)
  order_ranks(ranks, segments, clusters)
  local nets = build_nets(ranks, segments, measure)
  size_vertices(vertices, metrics, measure, graph.direction)
  find_crossers(ranks, clusters, graph.direction)
  local spare = (metrics.horizontal or inner) and 0 or STRAIGHT_WORTH
  local ok, place_err
  if lanes then
    ok, place_err = place_slots(vertices, ranks, nets, clusters, metrics, rounds or PLACE_ROUNDS, spare)
  else
    ok, place_err = keep_round(place_cross(ranks, metrics, rounds or PLACE_ROUNDS), ranks, spare, function()
      fit_frames(ranks, clusters, metrics)
      local settled, frames_err = align_frames(ranks, clusters, metrics)
      if settled then
        straighten_marks(ranks, metrics)
        -- A line that crosses the top of a frame may have moved, and the frame's title with it.
        settled, frames_err = align_frames(ranks, clusters, metrics)
      end
      if not settled then
        return nil, frames_err
      end
      return close_gaps(ranks, nets, metrics, clusters)
    end)
  end
  if not ok then
    return nil, place_err --[[@as mermaid_text.Error]]
  end
  local gaps, extent = place_main(ranks, nets, metrics, clusters, graph.direction)

  ---@type mermaid_text.layout.Pen
  local pen =
    setmetatable({ canvas = Canvas.new(measure), measure = measure, direction = graph.direction, extent = extent }, Pen)
  -- The frames first, the outer ones before the ones nested in them: the lines pass over them.
  ---@type mermaid_text.layout.Frame[]
  local frames = {}
  ---@type table<integer, mermaid_text.layout.Frame>
  local frame_by_index = {}
  ---@type mermaid_text.layout.Rule[]
  local rules = {}
  local outer_first = util.copy(clusters)
  table.sort(outer_first, function(a, b)
    if a.depth ~= b.depth then
      return a.depth < b.depth
    end
    return a.index < b.index
  end)
  for _, cluster in ipairs(outer_first) do
    if has_frame(cluster) then
      frame_by_index[cluster.index] = pen:frame(cluster)
    elseif cluster.ruled then
      rules[#rules + 1] = pen:rule(cluster)
    end
  end
  for index = 1, #clusters do
    frames[#frames + 1] = frame_by_index[index]
  end
  ---@type mermaid_text.layout.Box[]
  local boxes = {}
  ---@type mermaid_text.layout.NoteBox[]
  local notes = {}
  for _, vertex in ipairs(vertices) do
    if vertex.node then
      boxes[#boxes + 1] = pen:box(vertex)
      if vertex.notes then
        util.extend(notes, pen:notes(vertex))
      end
      if vertex.loops then
        pen:loops(vertex)
      end
    elseif not vertex.border and not vertex.cut then
      -- Through the port of the point, which is in the middle of a label.
      local c = column(vertex.up[1])
      pen:line(vertex.m, c, vertex.m + vertex.msize - 1, c, nil, vertex.line)
    end
  end
  for _, gap in ipairs(gaps) do
    for _, part in ipairs(gap.parts) do
      pen:track(part, gap)
    end
  end
  for index, gap in ipairs(gaps) do
    for _, part in ipairs(gap.parts) do
      pen:stubs(part, gap)
    end
    for _, net in ipairs(nets[index]) do
      pen:arrows(net)
      pen:joins(net)
    end
  end
  -- The labels last: the lines that end at a label or pass through it are under its text.
  for _, gap in ipairs(nets) do
    for _, net in ipairs(gap) do
      pen:end_texts(net)
    end
  end
  for _, vertex in ipairs(vertices) do
    if vertex.label then
      pen:label(vertex)
    end
  end
  return pen.canvas, boxes, frames, notes, rules
end

---Add the boxes, frames or notes of a picture to `list`, moved to where they are on the canvas around it.
---@generic T: { x: integer, y: integer }
---@param list T[]
---@param items T[] they are not changed, as a picture may be drawn more than once
---@param picture mermaid_text.layout.Picture
local function add_moved(list, items, picture)
  for _, item in ipairs(items) do
    local copy = {}
    for key, value in pairs(item) do
      copy[key] = value
    end
    copy.x, copy.y = item.x + picture.x, item.y + picture.y
    list[#list + 1] = copy
  end
end

---Draw `graph` as draw_part() does, with the boxes, frames and notes of the pictures in it among those returned. They
---are in no order.
---@param graph mermaid_text.Graph with at least one node
---@param pictures table<string, mermaid_text.layout.Picture> by id; nodes that are not in the graph may be there too
---@param measure mermaid_text.Measure
---@param rounds? integer see M.draw()
---@param inner? boolean see M.draw()
---@return mermaid_text.Canvas|nil canvas nil when the graph cannot be laid out
---@return mermaid_text.layout.Box[]|mermaid_text.Error boxes the reason when there is no canvas
---@return mermaid_text.layout.Frame[]|nil frames
---@return mermaid_text.layout.NoteBox[]|nil notes
---@return mermaid_text.layout.Rule[]|nil rules
local function draw_pictures(graph, pictures, measure, rounds, inner)
  local canvas, drawn, frames, notes, rules = draw_part(graph, pictures, measure, rounds, inner)
  if not canvas then
    return nil, drawn
  end
  ---@cast drawn mermaid_text.layout.Box[]
  ---@cast frames mermaid_text.layout.Frame[]
  ---@cast notes mermaid_text.layout.NoteBox[]
  ---@type mermaid_text.layout.Box[]
  local boxes = {}
  for _, box in ipairs(drawn) do
    local picture = pictures[box.id]
    if picture then
      if picture.title then
        frames[#frames + 1] = box --[[@as mermaid_text.layout.Frame]]
      end
      add_moved(boxes, picture.boxes, picture)
      add_moved(frames, picture.frames, picture)
      add_moved(notes, picture.notes, picture)
    else
      boxes[#boxes + 1] = box
    end
  end
  return canvas, boxes, frames, notes, rules
end

---The picture of a part of a graph.
---@param part mermaid_text.graph_parts.Part
---@param measure mermaid_text.Measure
---@param canvas mermaid_text.Canvas what draw_pictures() returned for what is in the part, and so are the next ones
---@param boxes mermaid_text.layout.Box[]
---@param frames mermaid_text.layout.Frame[]
---@param notes mermaid_text.layout.NoteBox[]
---@param rules mermaid_text.layout.Rule[]
---@return mermaid_text.layout.Picture
local function new_picture(part, measure, canvas, boxes, frames, notes, rules)
  local width, height = canvas:width(), canvas:height()
  for _, box in ipairs(boxes) do
    -- The sides of an actor may be blank.
    width, height = math.max(width, box.x + box.width), math.max(height, box.y + box.height)
  end
  -- The frame of a whole part is on the canvas.
  local framed = not part.whole and not part.subgraph.region
  local title = framed and table.concat(part.subgraph.title, " ") or nil
  return {
    title = title,
    title_width = title and measure.width(title) or 0,
    linked = #part.graph.edges > 0,
    canvas = canvas,
    width = width,
    height = height,
    boxes = boxes,
    frames = frames,
    notes = notes,
    rules = rules,
    x = 0,
    y = 0,
  }
end

---What no edge of a graph is at, by the subgraph it is directly in: nodes, and subgraphs without an edge to or from
---anything in them.
---@class mermaid_text.layout.Unconnected
---@field boxes table<mermaid_text.Subgraph|"top", string[]> the ids of the nodes
---@field frames table<mermaid_text.Subgraph|"top", string[]> the ids of the subgraphs, without the regions

---@param graph mermaid_text.Graph
---@param pictures table<string, mermaid_text.layout.Picture> by node id
---@return mermaid_text.layout.Unconnected
local function find_unconnected(graph, pictures)
  ---@type table<string, boolean>
  local connected = {}
  ---@type table<mermaid_text.Subgraph, boolean>
  local around = {}
  ---@param subgraph mermaid_text.Subgraph|nil
  local function connect(subgraph)
    while subgraph and not around[subgraph] do
      around[subgraph] = true
      subgraph = subgraph.parent
    end
  end
  for _, edge in ipairs(graph.edges) do
    for _, id in ipairs({ edge.from, edge.to }) do
      connected[id] = true
      connect(graph:subgraph(id) or graph:subgraph_of(id))
    end
  end
  ---@type mermaid_text.layout.Unconnected
  local found = { boxes = {}, frames = {} }
  ---@param lists table<mermaid_text.Subgraph|"top", string[]>
  ---@param parent mermaid_text.Subgraph|nil
  ---@param id string
  local function add(lists, parent, id)
    local key = parent or "top"
    lists[key] = lists[key] or {}
    table.insert(lists[key], id)
  end
  for _, node in ipairs(graph.nodes) do
    local subgraph = graph:subgraph_of(node.id)
    if not connected[node.id] then
      add(found.boxes, subgraph, node.id)
    end
    if pictures[node.id] and pictures[node.id].linked then
      connect(subgraph)
    end
  end
  for _, subgraph in ipairs(graph.subgraphs) do
    if not around[subgraph] and not subgraph.region then
      add(found.frames, subgraph.parent, subgraph.id)
    end
  end
  return found
end

---Find the subgraphs that go into the rows of unconnected boxes: those that no edge is at, nor at anything in them,
---when they and the unconnected boxes beside them do not fit in ROW_WIDTH columns side by side. The innermost ones are
---looked at first, so each is drawn once, with those in it where they are to be, to see how wide it is.
---@param graph mermaid_text.Graph without subgraphs with a direction of their own
---@param pictures table<string, mermaid_text.layout.Picture> by node id; those of the subgraphs found are added to it, by subgraph id
---@param measure mermaid_text.Measure
---@param rounds? integer see M.draw()
---@return table<string, boolean>|nil moved the subgraphs found, by id; nil when one of them cannot be laid out
---@return table<string, boolean>|mermaid_text.Error alone the other unconnected subgraphs with several rows in them, by id, whose pictures are there too
local function find_moved(graph, pictures, measure, rounds)
  ---@type table<string, boolean>, table<string, boolean>
  local moved, alone = {}, {}
  if graph.direction == "LR" or graph.direction == "RL" or graph.lanes or #graph.subgraphs == 0 then
    return moved, alone
  end
  local unconnected = find_unconnected(graph, pictures)
  -- The subgraphs that span the ranks of several rows in them, by id.
  ---@type table<string, boolean>
  local has_rows = {}
  ---@param parent mermaid_text.Subgraph|"top"
  ---@return mermaid_text.Error|nil err
  local function look_in(parent)
    local boxes, frames = unconnected.boxes[parent] or {}, unconnected.frames[parent] or {}
    ---@type table<string, boolean>
    local taken = {}
    local with_rows = false
    for _, id in ipairs(frames) do
      taken[id] = true
      with_rows = with_rows or has_rows[id] == true
    end
    if #boxes + #frames < 2 and not with_rows then
      return nil
    end
    local around, parts = Parts.split(graph, taken)
    for _, part in ipairs(parts) do
      local inside_part = Parts.split(part.graph, moved)
      local canvas, drawn, drawn_frames, notes, rules = draw_pictures(inside_part, pictures, measure, rounds, true)
      if not canvas then
        return drawn --[[@as mermaid_text.Error]]
      end
      ---@cast drawn mermaid_text.layout.Box[]
      ---@cast drawn_frames mermaid_text.layout.Frame[]
      ---@cast notes mermaid_text.layout.NoteBox[]
      ---@cast rules mermaid_text.layout.Rule[]
      pictures[part.subgraph.id] = new_picture(part, measure, canvas, drawn, drawn_frames, notes, rules)
    end
    ---@type mermaid_text.layout.Vertex[]
    local vertices = {}
    for _, id in ipairs(util.extend(util.copy(boxes), frames)) do
      local vertex = new_vertex(around:node(id), #vertices + 1)
      vertex.picture = pictures[id]
      vertices[#vertices + 1] = vertex
    end
    local several = #fill_rows(vertices, VERTICAL, measure, graph.direction) > 1
    if several then
      for _, id in ipairs(frames) do
        moved[id] = true
      end
    elseif with_rows then
      for _, id in ipairs(frames) do
        alone[id] = has_rows[id]
      end
    end
    if (several or with_rows) and parent ~= "top" then
      has_rows[parent.id] = true
      if parent.region and parent.parent then
        -- The rows of a region are in the frame around it.
        has_rows[parent.parent.id] = true
      end
    end
    return nil
  end
  -- A subgraph comes after the one it is in.
  for index = #graph.subgraphs, 1, -1 do
    local err = look_in(graph.subgraphs[index])
    if err then
      return nil, err
    end
  end
  local err = look_in("top")
  if err then
    return nil, err
  end
  return moved, alone
end

---Sort boxes, frames or notes by the place of their ids in `order`; those of one id keep their order.
---@generic T: { id: string }
---@param list T[]
---@param order { id: string }[]
---@return T[]
local function sort_by_id(list, order)
  ---@type table<string, table[]>
  local by_id = {}
  for _, item in ipairs(list) do
    by_id[item.id] = by_id[item.id] or {}
    table.insert(by_id[item.id], item)
  end
  local sorted = {}
  for _, item in ipairs(order) do
    util.extend(sorted, by_id[item.id] or {})
  end
  return sorted
end

---Whether a line runs through one of the subgraphs `alone`, which no edge is at: between the rows in it.
---@param canvas mermaid_text.Canvas
---@param frames mermaid_text.layout.Frame[]
---@param alone table<string, boolean> by id
---@return boolean
local function crosses(canvas, frames, alone)
  ---@param x integer
  ---@param y integer
  ---@return boolean
  local function is_line(x, y)
    return select(2, canvas:get(x, y)) == "edge"
  end
  for _, frame in ipairs(frames) do
    if alone[frame.id] then
      -- On the border only, as the lines of notes and the rules between regions are inside.
      local right, bottom = frame.x + frame.width - 1, frame.y + frame.height - 1
      for x = frame.x, right do
        if is_line(x, frame.y) or is_line(x, bottom) then
          return true
        end
      end
      for y = frame.y, bottom do
        if is_line(frame.x, y) or is_line(right, y) then
          return true
        end
      end
    end
  end
  return false
end

---Draw `graph` as a text diagram. The subgraphs with a direction of their own are drawn first, each as a graph of its
---own, and then placed in the drawing around them. So are the unconnected ones that go into rows (see find_moved()), and
---those with rows in them that a line would run through.
---@param graph mermaid_text.Graph with at least one node
---@param measure mermaid_text.Measure
---@param rounds? integer how many times the ranks are placed, for the specs; PLACE_ROUNDS by default
---@param inner? boolean the drawing goes into another one: it is kept as narrow as it can be, as the columns of several would add up
---@return mermaid_text.Canvas|nil canvas nil when the graph cannot be laid out
---@return mermaid_text.layout.Box[]|mermaid_text.Error boxes the boxes drawn, in the order of the graph's nodes; the reason when there is no canvas
---@return mermaid_text.layout.Frame[]|nil frames the frames of the subgraphs, in the order of the graph's subgraphs, without the regions
---@return mermaid_text.layout.NoteBox[]|nil notes the notes drawn, in the order of the graph's nodes
---@return mermaid_text.layout.Rule[]|nil rules the rules between regions at the top, in the drawing of a subgraph
function M.draw(graph, measure, rounds, inner)
  local around, parts = Parts.split(graph)
  ---@type table<string, mermaid_text.layout.Picture>
  local pictures = {}
  for _, part in ipairs(parts) do
    local canvas, boxes, frames, notes, rules = M.draw(part.graph, measure, rounds, true)
    if not canvas then
      return nil, boxes
    end
    ---@cast boxes mermaid_text.layout.Box[]
    ---@cast frames mermaid_text.layout.Frame[]
    ---@cast notes mermaid_text.layout.NoteBox[]
    ---@cast rules mermaid_text.layout.Rule[]
    pictures[part.subgraph.id] = new_picture(part, measure, canvas, boxes, frames, notes, rules)
  end
  local moved, alone = find_moved(around, pictures, measure, rounds)
  if not moved then
    return nil, alone --[[@as mermaid_text.Error]]
  end
  ---@cast alone table<string, boolean>
  local placed = Parts.split(around, moved)
  local canvas, boxes, frames, notes, rules = draw_pictures(placed, pictures, measure, rounds, inner)
  if
    canvas and crosses(canvas, frames --[[@as mermaid_text.layout.Frame[] ]], alone)
  then
    for id in pairs(alone) do
      moved[id] = true
    end
    placed = Parts.split(around, moved)
    canvas, boxes, frames, notes, rules = draw_pictures(placed, pictures, measure, rounds, inner)
  end
  if not canvas or placed == graph then
    return canvas, boxes, frames, notes, rules
  end
  ---@cast boxes mermaid_text.layout.Box[]
  ---@cast frames mermaid_text.layout.Frame[]
  ---@cast notes mermaid_text.layout.NoteBox[]
  return canvas,
    sort_by_id(boxes, graph.nodes),
    sort_by_id(frames, graph.subgraphs),
    sort_by_id(notes, graph.nodes),
    rules
end

return M
