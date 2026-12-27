---@brief The diagram type `treeview`: its keyword, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/treeview.lua), the size checks here, and the layout (lua/mermaid_text/tree.lua), which checks
--- the width.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

---The largest tree that is drawn. Its time grows with the cells of the drawing.
---@type table<string, integer>
local LIMITS = {
  -- Entries, each a row.
  nodes = 500,
  -- Also bounds how deep the entries are nested: each level takes four.
  columns = 700,
}

---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits)
  local tree, err = require("mermaid_text.treeview").parse(source.lines, measure)
  if not tree then
    return nil, err
  end
  if #tree.entries > limits.nodes then
    return nil, errors.too_large(("too large to draw (%d nodes)"):format(#tree.entries))
  end
  -- The `title` of the diagram is drawn rather than the one of the front matter, unless it is empty.
  local title = tree.title ~= "" and tree.title or source.title
  local title_width = title and measure.width(title) or 0
  if title_width > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(title_width))
  end
  local canvas, draw_err = require("mermaid_text.tree").draw(tree.entries, measure, limits.columns)
  if canvas and title then
    canvas:title(title)
  end
  return canvas, draw_err
end

---@type mermaid_text.Type
return { name = "treeview", keywords = { "treeView" }, limits = LIMITS, draw = draw }
