---@brief The styling statements (`classDef`, `class`, `style`, `click`) in diagrams whose lines are names: treeView
--- diagrams (lua/mermaid_text/treeview.lua), kanban boards (lua/mermaid_text/kanban.lua) and user journeys
--- (lua/mermaid_text/journey.lua). Mindmaps
--- (lua/mermaid_text/mindmap.lua) have rules of their own, and share the names of the properties. Mermaid has no such
--- statements there; this package ignores them, as it does in the other types.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local M = {}

---The first words of the properties a style sets (`stroke-width`).
---@type string[]
-- stylua: ignore
M.PROPERTIES = {
  "align", "animation", "background", "border", "box", "color", "cursor", "display", "fill", "filter", "font", "height",
  "letter", "line", "margin", "max", "min", "opacity", "outline", "overflow", "padding", "rx", "ry", "shadow", "stroke",
  "text", "transform", "transition", "visibility", "white", "width", "word",
}

---The names of the classes that the `classDef` statements of `lines` define.
---@param lines string[]
---@return table<string, boolean>
function M.classes(lines)
  local classes = {}
  for _, line in ipairs(lines) do
    for name in (line:match("^%s*classDef%s+([%w_,%-]+)%s+[%a%-]+%s*:[^:]") or ""):gmatch("[^,]+") do
      classes[name] = true
    end
  end
  return classes
end

---Whether `text`, a line, is a styling statement of the other diagram types. To Mermaid it is a name in these, so
---only a line with all the parts of a statement is one: `style guide` and `class notes` are names, and the `:::` of a
---class is no `:` of a style.
---@param text string without white space around it
---@param classes table<string, boolean> the classes that are defined
---@return boolean
function M.is_statement(text, classes)
  local class = text:match("^class%s+[^%s\"']+%s+([%w_%-]+);?$")
  return text:find("^classDef%s+[%w_,%-]+%s+[%a%-]+%s*:[^:]") ~= nil
    or text:find("^style%s+%S+%s+[%a%-]+%s*:[^:]") ~= nil
    or text:find('^click%s+%S+%s+"') ~= nil
    or text:find("^click%s+%S+%s+href%s") ~= nil
    or text:find("^click%s+%S+%s+call%s") ~= nil
    or (class ~= nil and classes[class] == true)
end

return M
