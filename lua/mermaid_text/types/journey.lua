---@brief The diagram type `journey`: its keyword, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/journey.lua), the number of tasks, checked here, and the layout
--- (lua/mermaid_text/journey_layout.lua), which checks the size of the drawing.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

---The largest user journey that is drawn. Its time grows with the cells of the drawing.
---@type table<string, integer>
local LIMITS = {
  tasks = 500,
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
  local journey, err = require("mermaid_text.journey").parse(source.lines, measure)
  if not journey then
    return nil, err
  end
  local tasks = 0
  for _, section in ipairs(journey.sections) do
    tasks = tasks + #section.tasks
  end
  if tasks > limits.tasks then
    return nil, errors.too_large(("too large to draw (%d tasks)"):format(tasks))
  end
  return require("mermaid_text.journey_layout").draw(journey, measure, width, limits, source.title)
end

---@type mermaid_text.Type
return { name = "journey", keywords = { "journey" }, limits = LIMITS, draw = draw }
