---@brief The layout of a tree as a list of rows, like a listing of folders: each entry on a row of its own, joined to
--- its parent above by a connector (`├──`, `└──` for the last one), with its description in a column beside all names.
--- No diagram type is known here: any tree can be drawn, given as a flat list of entries with their depth.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

local M = {}

---An entry of a tree. In a list of them each entry comes right after its parent or after what is below its sibling
---before it.
---@class mermaid_text.tree.Entry
---@field depth integer 1 for a root, else one more than its parent's
---@field name string one line
---@field value? string one line, drawn after the name and a space
---@field description? string one line

-- The columns a level takes: a connector and the space after it.
local STEP = 4
-- The columns between the longest name and the descriptions.
local GAP = 2

---Draw a tree. A single root stands at the left without a connector; several have one each, as if they were the
---children of a root that is not drawn. Connectors are of the kind "edge", names "node", values and descriptions "text".
---@param entries mermaid_text.tree.Entry[] at least one
---@param measure mermaid_text.Measure
---@param max_columns integer the widest drawing
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(entries, measure, max_columns)
  local roots = 0
  for _, entry in ipairs(entries) do
    roots = roots + (entry.depth == 1 and 1 or 0)
  end
  -- The connectors before an entry are one for each level, but for the one of a single root.
  local hidden = roots == 1 and 1 or 0

  -- The columns up to the end of the longest name with its value, and those of the longest description.
  local names, descriptions = 0, 0
  for _, entry in ipairs(entries) do
    local value = entry.value and 1 + measure.width(entry.value) or 0
    names = math.max(names, (entry.depth - hidden) * STEP + measure.width(entry.name) + value)
    descriptions = math.max(descriptions, entry.description and measure.width(entry.description) or 0)
  end
  local columns = names + (descriptions > 0 and GAP + descriptions or 0)
  if columns > max_columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(columns))
  end

  local canvas = require("mermaid_text.canvas").new(measure)
  -- From the last row up: whether a level has a row below that its line goes on to, the deepest such level, and
  -- so whether an entry is the last child of its parent.
  ---@type table<integer, boolean>
  local open = {}
  local deepest = 0
  for index = #entries, 1, -1 do
    local entry = entries[index]
    local level, y = entry.depth - hidden, index - 1
    for above = 1, level - 1 do
      if open[above] then
        canvas:text((above - 1) * STEP, y, "│", "edge")
      end
    end
    if level > 0 then
      canvas:text((level - 1) * STEP, y, open[level] and "├──" or "└──", "edge")
    end
    canvas:text(level * STEP, y, entry.name, "node")
    if entry.value then
      canvas:text(level * STEP + measure.width(entry.name) + 1, y, entry.value, "text")
    end
    if entry.description then
      canvas:text(names + GAP, y, entry.description, "text")
    end
    for below = level + 1, deepest do
      open[below] = nil
    end
    open[level], deepest = true, level
  end
  return canvas
end

return M
