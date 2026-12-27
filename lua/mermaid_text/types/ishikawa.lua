---@brief The diagram type `ishikawa`: its keyword, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/ishikawa.lua), the size checks here, and the layout (lua/mermaid_text/ishikawa_layout.lua).

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

---The largest Ishikawa diagram that is drawn. A drawing is made cell by cell, and its rows and columns are limited like
---those of a mindmap (lua/mermaid_text/types/mindmap.lua).
---@type table<string, integer>
local LIMITS = {
  -- The effect and the causes.
  nodes = 1000,
  rows = 1000,
  -- Also what limits the depth: each one takes a few columns.
  columns = 700,
}

---The title of the front matter is not drawn: in Mermaid the effect is the title.
---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits)
  local diagram, err = require("mermaid_text.ishikawa").parse(source.lines, measure)
  if not diagram then
    return nil, err
  end
  local nodes = #diagram.causes + 1
  if nodes > limits.nodes then
    return nil, errors.too_large(("too large to draw (%d nodes)"):format(nodes))
  end
  local size = { rows = limits.rows, columns = limits.columns }
  return require("mermaid_text.ishikawa_layout").draw(diagram, measure, size)
end

---@type mermaid_text.Type
return { name = "ishikawa", keywords = { "ishikawa" }, limits = LIMITS, draw = draw }
