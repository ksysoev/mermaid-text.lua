---@brief The diagram type `zenuml`: its keyword, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/zenuml.lua), and what it shares with sequence diagrams: the size checks
--- (lua/mermaid_text/sequence_limits.lua) and the layout (lua/mermaid_text/sequence_layout.lua).

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

---The largest ZenUML diagram that is drawn: as large as a sequence diagram (lua/mermaid_text/types/sequence.lua).
---@type table<string, integer>
local LIMITS = {
  participants = 30,
  -- Messages, replies and comments together. Each activation has a message, so none need a limit.
  items = 200,
  blocks = 50,
  -- How deep `{ … }` are nested, those of calls too. Only those of blocks take columns.
  block_depth = 20,
  rows = 1000,
  columns = 700,
}

---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits)
  local sequence, err = require("mermaid_text.zenuml").parse(source.lines, measure, limits.block_depth)
  if not sequence then
    return nil, err
  end
  return require("mermaid_text.sequence_limits").draw(sequence, measure, limits, sequence.title or source.title)
end

---@type mermaid_text.Type
return { name = "zenuml", keywords = { "zenuml" }, limits = LIMITS, draw = draw }
