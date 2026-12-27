---@brief The diagram type `c4`: its keywords, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/c4.lua, and lua/mermaid_text/c4_beta.lua for `c4-beta`), the size checks (there, in
--- lua/mermaid_text/c4_graph.lua and in lua/mermaid_text/graph_limits.lua), and the layout
--- (lua/mermaid_text/layout.lua).

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

---The largest C4 diagram that is laid out: a graph of the size of the largest flowchart (see
---lua/mermaid_text/types/flowchart.lua).
---@type table<string, integer>
local LIMITS = {
  -- Elements, and the boundaries that hold nothing, which are boxes. Also the most ranks that relations with a text may
  -- add (lua/mermaid_text/graph_limits.lua).
  nodes = 100,
  edges = 100,
  -- Boundaries and deployment nodes that hold something.
  subgraphs = 50,
  -- The rows of a box: its name, its type and its description, once wrapped.
  node_rows = 100,
}

---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits)
  -- `c4-beta` is no other name of a keyword here, but a syntax of its own.
  local parser = source.word == "c4-beta" and require("mermaid_text.c4_beta") or require("mermaid_text.c4")
  local graph, title = parser.parse(source.lines, measure, limits)
  if not graph then
    return nil, title --[[@as mermaid_text.Error]]
  end
  local size_err = require("mermaid_text.graph_limits").check(graph, limits)
  if size_err then
    return nil, size_err
  end
  local canvas, boxes = require("mermaid_text.layout").draw(graph, measure)
  if not canvas then
    return nil, boxes --[[@as mermaid_text.Error]]
  end
  -- As in Mermaid, the `title` of the diagram is drawn rather than the one of the front matter, also an empty one.
  title = title or source.title
  if title and title ~= "" then
    canvas:title(title --[[@as string]])
  end
  return canvas
end

---@type mermaid_text.Type
return {
  name = "c4",
  keywords = { "C4Context", "C4Container", "C4Component", "C4Dynamic", "C4Deployment", "c4-beta" },
  limits = LIMITS,
  draw = draw,
}
