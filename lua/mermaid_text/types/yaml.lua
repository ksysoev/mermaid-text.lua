---@brief The diagram type `yaml`: its keyword, its limits, and how it is drawn: the parser (lua/mermaid_text/yaml.lua),
--- and the tree of its value (lua/mermaid_text/json_tree.lua), as that of a JSON diagram.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

---The largest document that is drawn whole. What is over `depth` or `text` is cut short, not an error.
---@type table<string, integer>
local LIMITS = {
  -- Levels of mappings and sequences whose entries are drawn.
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
  local root, err = require("mermaid_text.yaml").parse(source.lines, measure)
  if not root then
    return nil, err
  end
  return require("mermaid_text.json_tree").draw(root, source.title, measure, {
    depth = limits.depth,
    nodes = limits.nodes,
    text = limits.text,
    columns = limits.columns,
  })
end

---@type mermaid_text.Type
return { name = "yaml", keywords = { "yaml" }, limits = LIMITS, draw = draw }
