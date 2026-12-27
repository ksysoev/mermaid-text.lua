---@brief The diagram type `kanban`: its keyword, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/kanban.lua), the number of tasks, checked here, and the layout (lua/mermaid_text/kanban_layout.lua),
--- which checks the size of the drawing.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

---The largest board that is drawn. Its time grows with the cells of the drawing.
---@type table<string, integer>
local LIMITS = {
  tasks = 200,
  rows = 1000,
  -- Of the drawing, not of the board: each column of the board takes several.
  columns = 700,
}

---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@param width integer
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits, width)
  local board, err = require("mermaid_text.kanban").parse(source.lines, measure, source.left_out)
  if not board then
    return nil, err
  end
  local tasks = 0
  for _, column in ipairs(board.columns) do
    tasks = tasks + #column.tasks
  end
  if tasks > limits.tasks then
    return nil, errors.too_large(("too large to draw (%d tasks)"):format(tasks))
  end
  return require("mermaid_text.kanban_layout").draw(board, measure, width, limits, source.title)
end

---@type mermaid_text.Type
return { name = "kanban", keywords = { "kanban" }, limits = LIMITS, draw = draw }
