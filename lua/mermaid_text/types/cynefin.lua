---@brief The diagram type `cynefin`: its keywords, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/cynefin.lua), the number of items and transitions, checked here, and the layout
--- (lua/mermaid_text/cynefin_layout.lua), which checks the size of the drawing.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

---The largest diagram that is drawn. Its time grows with the cells of the drawing.
---@type table<string, integer>
local LIMITS = {
  items = 200,
  transitions = 100,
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
  local model, err = require("mermaid_text.cynefin").parse(source.lines, measure)
  if not model then
    return nil, err
  end
  local count = 0
  for _, items in pairs(model.items) do
    count = count + #items
  end
  if count > limits.items then
    return nil, errors.too_large(("too large to draw (%d items)"):format(count))
  elseif #model.transitions > limits.transitions then
    return nil, errors.too_large(("too large to draw (%d transitions)"):format(#model.transitions))
  end
  -- As in Mermaid, the `title` of the diagram is drawn rather than the one of the front matter.
  return require("mermaid_text.cynefin_layout").draw(model, measure, width, limits, model.title or source.title)
end

-- The keywords with a colon are written out, as `-beta` comes before it.
---@type mermaid_text.Type
return { name = "cynefin", keywords = { "cynefin", "cynefin:", "cynefin-beta:" }, limits = LIMITS, draw = draw }
