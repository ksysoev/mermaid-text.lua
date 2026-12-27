---@brief The diagram type `architecture`: its keyword, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/architecture.lua) and the layout (lua/mermaid_text/architecture_layout.lua), which is its own: the
--- layout of a flowchart puts all edges in one direction, and these leave a box at any of its four sides.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

---The largest diagram that is laid out.
---@type table<string, integer>
local LIMITS = {
  -- Services and junctions.
  nodes = 100,
  edges = 100,
  groups = 50,
  -- Members of all `align` statements together.
  aligned = 200,
  -- The most lines in the box of a service.
  node_rows = 100,
}

---Why `model` is too large to draw, or nil when it is not.
---@param model mermaid_text.architecture.Model
---@param limits table<string, integer>
---@return mermaid_text.Error|nil
local function check(model, limits)
  if #model.nodes > limits.nodes or #model.edges > limits.edges then
    return errors.too_large(("too large to draw (%d nodes, %d edges)"):format(#model.nodes, #model.edges))
  end
  if #model.groups > limits.groups then
    return errors.too_large(("too large to draw (%d groups)"):format(#model.groups))
  end
  local aligned = 0
  for _, align in ipairs(model.aligns) do
    aligned = aligned + #align.members
  end
  if aligned > limits.aligned then
    return errors.too_large(("too large to draw (%d aligned nodes)"):format(aligned))
  end
  for _, node in ipairs(model.nodes) do
    if #node.label > limits.node_rows then
      return errors.too_large(("too large to draw (%d rows in a node)"):format(#node.label))
    end
  end
  return nil
end

---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits)
  local model, err = require("mermaid_text.architecture").parse(source.lines, measure)
  if not model then
    return nil, err
  end
  local size_err = check(model, limits)
  if size_err then
    return nil, size_err
  end
  local canvas = require("mermaid_text.architecture_layout").draw(model, measure)
  if source.title then
    canvas:title(source.title)
  end
  return canvas
end

---@type mermaid_text.Type
return { name = "architecture", keywords = { "architecture" }, limits = LIMITS, draw = draw }
