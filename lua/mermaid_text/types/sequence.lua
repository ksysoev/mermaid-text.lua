---@brief The diagram type `sequence`: its keywords, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/sequence.lua), the size checks (lua/mermaid_text/sequence_limits.lua), and the
--- layout (lua/mermaid_text/sequence_layout.lua).

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

---The largest sequence diagram that is drawn. Its layout takes a time that grows with the items
---times the participants, a few tens of milliseconds at the default sizes, but its drawing grows with
---both too: a row or more for every item, a column of text for every participant, and four
---columns for every level of blocks.
---@type table<string, integer>
local LIMITS = {
  participants = 30,
  -- Messages and notes together.
  items = 200,
  blocks = 50,
  -- How deep blocks are nested.
  block_depth = 8,
  -- Rows as lua/mermaid_text/sequence_limits.lua counts them. The limits above bound neither the lines of a
  -- text (`<br>`) nor the parts of a block (`else`, `and`, `option`), and each is a row over all the participants: a
  -- diagram of tens of thousands of them takes seconds.
  rows = 1000,
  -- `activate` and `deactivate` statements: they take no row, so no other limit counts them.
  activations = 1000,
  -- No other limit bounds the length of a text, and a drawing is made cell by cell: the widest one of
  -- the most rows, full of text, takes a few hundred milliseconds, one of tens of thousands of columns
  -- seconds.
  columns = 700,
}

---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits)
  local sequence, err = require("mermaid_text.sequence").parse(source.lines, measure)
  if not sequence then
    return nil, err
  end
  return require("mermaid_text.sequence_limits").draw(sequence, measure, limits, source.title)
end

---@type mermaid_text.Type
return { name = "sequence", keywords = { "sequenceDiagram" }, limits = LIMITS, draw = draw }
