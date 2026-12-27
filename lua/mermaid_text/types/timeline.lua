---@brief The diagram type `timeline`: its keyword, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/timeline.lua), the numbers of periods and events, checked here, and the layout
--- (lua/mermaid_text/timeline_layout.lua), which checks the size of the drawing.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

---The largest timeline that is drawn. Its time grows with the cells of the drawing.
---@type table<string, integer>
local LIMITS = {
  periods = 200,
  events = 500,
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
  local timeline, err = require("mermaid_text.timeline").parse(source.lines, measure)
  if not timeline then
    return nil, err
  end
  local periods, events = 0, 0
  for _, section in ipairs(timeline.sections) do
    periods = periods + #section.periods
    for _, period in ipairs(section.periods) do
      events = events + #period.events
    end
  end
  if periods > limits.periods then
    return nil, errors.too_large(("too large to draw (%d periods)"):format(periods))
  elseif events > limits.events then
    return nil, errors.too_large(("too large to draw (%d events)"):format(events))
  end
  return require("mermaid_text.timeline_layout").draw(timeline, measure, width, limits, source.title)
end

---@type mermaid_text.Type
return { name = "timeline", keywords = { "timeline" }, limits = LIMITS, draw = draw }
