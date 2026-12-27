---@brief The diagram type `json`: its keyword, its limits, and how it is drawn: the parser (lua/mermaid_text/json.lua),
--- the entries of the tree (lua/mermaid_text/json_tree.lua), which checks their number, and the layout
--- (lua/mermaid_text/tree.lua), which checks the width.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

---The largest document that is drawn whole. What is over `depth` or `text` is cut short, not an error.
---@type table<string, integer>
local LIMITS = {
  -- Levels of objects and arrays whose entries are drawn.
  depth = 20,
  -- Keys and items, each a row.
  nodes = 500,
  -- Cells of a string or a key, without its quotes.
  text = 80,
  columns = 700,
}

---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits)
  local root, err = require("mermaid_text.json").parse(source.lines, measure)
  if not root then
    return nil, err
  end
  local title_width = source.title and measure.width(source.title) or 0
  if title_width > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(title_width))
  end
  local entries, size_err = require("mermaid_text.json_tree").entries(root, {
    depth = limits.depth,
    nodes = limits.nodes,
    text = limits.text,
  }, measure)
  if not entries then
    return nil, size_err
  end
  local canvas, draw_err = require("mermaid_text.tree").draw(entries, measure, limits.columns)
  if canvas and source.title then
    canvas:title(source.title)
  end
  return canvas, draw_err
end

---@type mermaid_text.Type
return { name = "json", keywords = { "json" }, limits = LIMITS, draw = draw }
