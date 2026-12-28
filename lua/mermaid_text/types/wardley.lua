---@brief The diagram type `wardley`: its keyword, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/wardley.lua), the number of components, links and notes, checked here, and the layout
--- (lua/mermaid_text/wardley_layout.lua), which checks the size of the drawing.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

---The largest map that is drawn. Its time grows with the links and the cells of the drawing.
---@type table<string, integer>
local LIMITS = {
  components = 200,
  links = 300,
  notes = 100,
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
  local map, err = require("mermaid_text.wardley").parse(source.lines, measure, source.left_out)
  if not map then
    return nil, err
  end
  local counts = { components = #map.nodes, links = #map.links, notes = #map.notes + #map.annotations }
  for _, name in ipairs({ "components", "links", "notes" }) do
    if counts[name] > limits[name] then
      return nil, errors.too_large(("too large to draw (%d %s)"):format(counts[name], name))
    end
  end
  -- As in Mermaid, the `title` of the diagram is drawn rather than the one of the front matter.
  return require("mermaid_text.wardley_layout").draw(map, measure, width, limits, map.title or source.title)
end

---@type mermaid_text.Type
return { name = "wardley", keywords = { "wardley" }, limits = LIMITS, draw = draw }
