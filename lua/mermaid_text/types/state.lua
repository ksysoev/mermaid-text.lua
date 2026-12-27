---@brief The diagram type `state`: its keywords, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/state.lua), the size checks (there and in lua/mermaid_text/graph_limits.lua), and the
--- layout (lua/mermaid_text/layout.lua).

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

---The largest state diagram that is laid out: a graph of the size of the largest flowchart (see
---lua/mermaid_text/types/flowchart.lua).
---@type table<string, integer>
local LIMITS = {
  -- States, with each start and end, choice, fork and join. Also the most ranks that transitions with text
  -- may add (lua/mermaid_text/graph_limits.lua).
  nodes = 100,
  edges = 100,
  -- Composite states, and the regions of those that have several.
  subgraphs = 50,
  notes = 50,
  -- The lines of a note, and the descriptions of a state after its first.
  node_rows = 100,
}

---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits)
  local graph, err = require("mermaid_text.state").parse(source.lines, measure, limits, source.left_out)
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
return { name = "state", keywords = { "stateDiagram-v2", "stateDiagram" }, limits = LIMITS, draw = draw }
