---@brief The diagram type `packet`: its keyword, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/packet.lua), the number of fields, checked here, and the layout
--- (lua/mermaid_text/packet_layout.lua), which checks the size of the drawing.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

---The largest packet that is drawn. Its time grows with the cells of the drawing.
---@type table<string, integer>
local LIMITS = {
  fields = 500,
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
  local packet, err = require("mermaid_text.packet").parse(source.lines, measure)
  if not packet then
    return nil, err
  end
  if #packet.fields > limits.fields then
    return nil, errors.too_large(("too large to draw (%d fields)"):format(#packet.fields))
  end
  -- As in Mermaid, the `title` of the diagram is drawn rather than the one of the front matter.
  return require("mermaid_text.packet_layout").draw(packet, measure, width, limits, packet.title or source.title)
end

---@type mermaid_text.Type
return { name = "packet", keywords = { "packet" }, limits = LIMITS, draw = draw }
