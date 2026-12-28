---@brief The diagram type `eventmodeling`: its keyword, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/eventmodeling.lua), the numbers of frames and links, checked here, and the layout
--- (lua/mermaid_text/eventmodeling_layout.lua), which checks the size of the drawing.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

---The largest event modeling diagram that is drawn. Its time grows with the cells of the drawing.
---@type table<string, integer>
local LIMITS = {
  frames = 200,
  links = 400,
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
  local model, err = require("mermaid_text.eventmodeling").parse(source.lines, measure, source.left_out)
  if not model then
    return nil, err
  end
  local links = 0
  for _, frame in ipairs(model.frames) do
    links = links + #frame.sources
  end
  if #model.frames > limits.frames then
    return nil, errors.too_large(("too large to draw (%d frames)"):format(#model.frames))
  elseif links > limits.links then
    return nil, errors.too_large(("too large to draw (%d links)"):format(links))
  end
  return require("mermaid_text.eventmodeling_layout").draw(model, measure, width, limits, source.title)
end

---@type mermaid_text.Type
return { name = "eventmodeling", keywords = { "eventmodeling" }, limits = LIMITS, draw = draw }
