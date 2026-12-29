---@brief The size checks of a mermaid_text.Graph before it is laid out, and its drawing, for every diagram type that
--- draws one. Each type declares its own limits (lua/mermaid_text/types/) and passes the ones in force.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

local M = {}

---The default of the limit `node_rows`, for a type whose nodes have compartments to declare. It holds
---for a type that declares none too.
---@type integer
M.NODE_ROWS = 100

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

---The rows of the compartments of `node`, all sections together.
---@param node mermaid_text.Node
---@return integer
local function row_count(node)
  local rows = 0
  for _, section in ipairs(node.sections or {}) do
    rows = rows + #section.rows
  end
  return rows
end

---Why `graph` is too large to draw, or nil when it is not. The limits are `nodes`, also the most ranks
---that long links may add, `edges`, `subgraphs`, which a type without them leaves out, and `node_rows`,
---the most rows in the compartments of one node, or in one note. A node counts once, whatever is in it.
---@param graph mermaid_text.Graph
---@param limits table<string, integer>
---@return mermaid_text.Error|nil
function M.check(graph, limits)
  if #graph.nodes > limits.nodes or #graph.edges > limits.edges then
    return errors.too_large(("too large to draw (%d nodes, %d edges)"):format(#graph.nodes, #graph.edges))
  end
  if #graph.subgraphs > (limits.subgraphs or 0) then
    return errors.too_large(("too large to draw (%d subgraphs)"):format(#graph.subgraphs))
  end
  -- Each rank a long link crosses is laid out like a node: a few links of a thousand dashes
  -- would take seconds under the limits above.
  local ranks = long_link_ranks(graph)
  if ranks > limits.nodes then
    return errors.too_large(("too large to draw (links %d ranks longer than the shortest)"):format(ranks))
  end
  for _, node in ipairs(graph.nodes) do
    local rows = row_count(node)
    if rows > (limits.node_rows or M.NODE_ROWS) then
      return errors.too_large(("too large to draw (%d rows in a node)"):format(rows))
    end
    for _, note in ipairs(node.notes or {}) do
      if #note.text > (limits.node_rows or M.NODE_ROWS) then
        return errors.too_large(("too large to draw (%d rows in a note)"):format(#note.text))
      end
    end
  end
  return nil
end

---Draw `graph` when it is within `limits`: check its size, lay it out, put the title above it.
---@param graph mermaid_text.Graph what the type's parser returned
---@param measure mermaid_text.Measure
---@param limits table<string, integer> the limits in force for the type
---@param title? string the title to put above the drawing; nil or "" puts none
---@return mermaid_text.Canvas|nil canvas
---@return mermaid_text.Error|nil err why there is no canvas
function M.draw(graph, measure, limits, title)
  local size_err = M.check(graph, limits)
  if size_err then
    return nil, size_err
  end
  -- Required here, not at the top: a type that requires this module at its top, for NODE_ROWS, does not load the
  -- layout until it draws.
  local canvas, boxes = require("mermaid_text.layout").draw(graph, measure)
  if not canvas then
    -- The layout returns its error in the place of the boxes.
    return nil, boxes --[[@as mermaid_text.Error]]
  end
  if title and title ~= "" then
    canvas:title(title)
  end
  return canvas
end

return M
