---@brief The diagram type `class`: its keywords, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/class.lua), the size checks (there and in lua/mermaid_text/graph_limits.lua), and the
--- layout (lua/mermaid_text/layout.lua).

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

---The largest class diagram that is laid out: a graph of the size of the largest flowchart (see
---lua/mermaid_text/types/flowchart.lua).
---@type table<string, integer>
local LIMITS = {
  -- Classes, the interfaces of lollipops, and the notes that are beside no class. Also the most ranks that relations
  -- with a label may add (lua/mermaid_text/graph_limits.lua).
  nodes = 100,
  edges = 100,
  -- Namespaces, also those that only a dotted name makes.
  subgraphs = 50,
  notes = 50,
  -- The members and annotations of a class, and the lines of a note.
  node_rows = 100,
}

---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits)
  local graph, err = require("mermaid_text.class").parse(source.lines, measure, limits)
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
return { name = "class", keywords = { "classDiagram", "classDiagram-v2" }, limits = LIMITS, draw = draw }
