---@brief The diagram type `block`: its keyword, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/block.lua), the size checks here, and the layout (lua/mermaid_text/block_layout.lua).

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

---The largest block diagram that is drawn.
---@type table<string, integer>
local LIMITS = {
  -- Those with blocks in them too; spaces do not count, the rows and columns they take do.
  blocks = 100,
  -- The time of a drawing goes into the paths of the links. The search for them gives up after a number of
  -- steps (lua/mermaid_text/block_layout.lua). The slowest diagrams take up to 4 s on Lua 5.1, and about 7 s when
  -- the machine is busy.
  edges = 100,
  -- How deep blocks are nested.
  block_depth = 8,
  -- A few characters ask for a grid of any size (`space:100000`, `a:5000`), and a drawing is made cell by
  -- cell. The limits are those of a sequence diagram (lua/mermaid_text/types/sequence.lua).
  rows = 1000,
  columns = 700,
}

---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits)
  local diagram, err = require("mermaid_text.block").parse(source.lines, measure, limits.block_depth)
  if not diagram then
    return nil, err
  end
  if diagram.count > limits.blocks or #diagram.edges > limits.edges then
    local reason = "too large to draw (%d blocks, %d edges)"
    return nil, errors.too_large(reason:format(diagram.count, #diagram.edges))
  end
  local title_width = source.title and measure.width(source.title) or 0
  if title_width > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(title_width))
  end
  local size = { rows = limits.rows, columns = limits.columns }
  local title_rows = source.title and 1 or 0
  local canvas, draw_err = require("mermaid_text.block_layout").draw(diagram, measure, size, title_rows)
  if canvas and source.title then
    canvas:title(source.title)
  end
  return canvas, draw_err
end

---@type mermaid_text.Type
return { name = "block", keywords = { "block" }, limits = LIMITS, draw = draw }
