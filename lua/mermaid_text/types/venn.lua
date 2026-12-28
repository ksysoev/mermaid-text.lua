---@brief The diagram type `venn`: its keyword, its limits, and how it is drawn: the parser (lua/mermaid_text/venn.lua),
--- which checks the number of regions and texts, and the layout (lua/mermaid_text/venn_layout.lua), which checks the size of
--- the drawing.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

---The largest diagram that is drawn. Its time grows with the cells of the drawing.
---@type table<string, integer>
local LIMITS = {
  regions = 500,
  texts = 2000,
  rows = 1000,
  columns = 700,
}

---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@param width integer
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits, width)
  local venn, err = require("mermaid_text.venn").parse(source.lines, measure, limits, source.left_out)
  if not venn then
    return nil, err
  end
  -- As in Mermaid, the `title` of the diagram is drawn rather than the one of the front matter.
  return require("mermaid_text.venn_layout").draw(venn, measure, width, limits, venn.title or source.title)
end

---@type mermaid_text.Type
return { name = "venn", keywords = { "venn" }, limits = LIMITS, draw = draw }
