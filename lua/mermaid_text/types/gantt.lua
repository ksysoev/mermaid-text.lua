---@brief The diagram type `gantt`: its keyword, its limits, and how it is drawn: the parser (lua/mermaid_text/gantt.lua),
--- the number of tasks, checked here, their dates (lua/mermaid_text/gantt_schedule.lua), which count the days that are
--- looked at, and the layout (lua/mermaid_text/gantt_layout.lua), which checks the size of the drawing.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

---The largest chart that is drawn. Its time grows with the cells of the drawing, and with `excludes` also with the days of
---its tasks.
---@type table<string, integer>
local LIMITS = {
  tasks = 500,
  days = 100000,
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
  local chart, err = require("mermaid_text.gantt").parse(source.lines, measure)
  if not chart then
    return nil, err
  end
  if #chart.tasks > limits.tasks then
    return nil, errors.too_large(("too large to draw (%d tasks)"):format(#chart.tasks))
  end
  local spans
  spans, err = require("mermaid_text.gantt_schedule").spans(chart, measure, limits)
  if not spans then
    return nil, err
  end
  return require("mermaid_text.gantt_layout").draw(chart, spans, measure, width, limits, source.title)
end

---@type mermaid_text.Type
return { name = "gantt", keywords = { "gantt" }, limits = LIMITS, draw = draw }
