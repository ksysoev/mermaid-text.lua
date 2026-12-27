---@brief The diagram type `mindmap`: its keyword, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/mindmap.lua), the size checks here, and the layout (lua/mermaid_text/mindmap_layout.lua).

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

---The largest mindmap that is drawn. A drawing is made cell by cell, and its rows and columns are limited like those of a
---sequence diagram (lua/mermaid_text/types/sequence.lua).
---@type table<string, integer>
local LIMITS = {
  nodes = 1000,
  rows = 1000,
  -- Also what limits the depth: each one takes a few columns.
  columns = 700,
}

---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits)
  local diagram, err = require("mermaid_text.mindmap").parse(source.lines, measure, source.left_out)
  if not diagram then
    return nil, err
  end
  if #diagram.nodes > limits.nodes then
    return nil, errors.too_large(("too large to draw (%d nodes)"):format(#diagram.nodes))
  end
  local title_width = source.title and measure.width(source.title) or 0
  if title_width > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(title_width))
  end
  local size = { rows = limits.rows, columns = limits.columns }
  local canvas, draw_err = require("mermaid_text.mindmap_layout").draw(diagram, measure, size, source.title and 1 or 0)
  if canvas and source.title then
    canvas:title(source.title)
  end
  return canvas, draw_err
end

---@type mermaid_text.Type
return { name = "mindmap", keywords = { "mindmap" }, limits = LIMITS, draw = draw }
