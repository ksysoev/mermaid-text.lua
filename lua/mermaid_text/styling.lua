---@brief The styling statements (`classDef`, `class`, `style`, `click`) in diagrams whose lines are names: treeView
--- diagrams (lua/mermaid_text/treeview.lua), kanban boards (lua/mermaid_text/kanban.lua), Ishikawa diagrams
--- (lua/mermaid_text/ishikawa.lua), timelines (lua/mermaid_text/timeline.lua) and user journeys
--- (lua/mermaid_text/journey.lua). Mindmaps (lua/mermaid_text/mindmap.lua) have rules of their own, which the reader of a
--- source (lua/mermaid_text/source.lua) needs too. Railroad diagrams (lua/mermaid_text/railroad_scanner.lua) use it where
--- a rule is not closed. Mermaid has no such statements there; this package ignores them, as it does in the other types.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Text = require("mermaid_text.text")
local util = require("mermaid_text.util")

local M = {}

---The first words of the properties a style sets (`stroke-width`).
---@type string[]
-- stylua: ignore
M.PROPERTIES = {
  "align", "animation", "background", "border", "box", "color", "cursor", "display", "fill", "filter", "font", "height",
  "letter", "line", "margin", "max", "min", "opacity", "outline", "overflow", "padding", "rx", "ry", "shadow", "stroke",
  "text", "transform", "transition", "visibility", "white", "width", "word",
}

---Whether `name` is a property that a style sets, not a word of a text.
---@param name string letters and dashes
---@return boolean
function M.is_property(name)
  return util.contains(M.PROPERTIES, name:match("^%a+"))
end

---Whether what a `click` does is at `pos` of `line`: a link, with or without `href`, or a call.
---@param line string
---@param pos integer after the name of what is clicked and the white space there
---@return boolean
function M.is_action(line, pos)
  -- A link has a `/`, a `#` or a `:` in it, and only a tooltip (`"text"`) or a target (`_blank`) after it.
  local after_link = line:match('^"[^"%s/#:]*[/#:][^"%s]*"%s*()', pos)
  return line:find('^href%s+"', pos) ~= nil
    or after_link ~= nil and (after_link > #line or line:find('^[";_]', after_link) ~= nil)
    or line:find("^call%s+[%w_]+%(", pos) ~= nil
end

---Whether a line of a mindmap is styling, from `pos` on. Mindmaps have no statements for it, and Mermaid reads it as the
---text of a node. So only what has the whole form of one is styling, and `style guide` is a node. What may as well be a
---text, such as `click the button`, is styling only where no node may be.
---@param line string
---@param pos integer after the white space before it
---@param outside boolean whether no node may be here: the line is not below the root
---@return boolean
function M.is_mindmap_statement(line, pos, outside)
  local word, after = line:match("^(%a+)%s+[%w_,%-]+%s+()", pos)
  if word == "classDef" or word == "style" or word == "linkStyle" then
    local property = line:match("^([%a%-]+)%s*:%s*%S", after)
    return property ~= nil and M.is_property(property)
  elseif word == "click" then
    return M.is_action(line, after) or outside
  end
  return outside and word == "class" and Text.trim(line:sub(pos)):find("^[%w_,%-]+%s*;?$", after - pos + 1) ~= nil
end

---The names of the classes that the `classDef` statements of `lines` define.
---@param lines string[]
---@return table<string, boolean>
function M.classes(lines)
  local classes = {}
  for _, line in ipairs(lines) do
    for name in (Text.strip(line):match("^classDef%s+([%w_,%-]+)%s+[%a%-]+%s*:[^:]") or ""):gmatch("[^,]+") do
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

---Whether `text`, a line, is a styling statement of something in the diagram. One that styles anything else is a name to
---Mermaid, and may well be one: `click the "Save" button`.
---@param text string without white space around it
---@param classes table<string, boolean> the classes that are defined
---@param ids table<string, boolean> what the diagram has
---@return boolean
function M.applies(text, classes, ids)
  if not M.is_statement(text, classes) then
    return false
  end
  local target, property = text:match("^style%s+([^%s,]+)%S*%s+(%a+)")
  if target then
    return ids[target] == true and util.contains(M.PROPERTIES, property)
  end
  local action
  target, action = text:match("^click%s+(%S+)%s+(.*)$")
  if not target then
    return true
  end
  -- A link, with the tooltip and the target after it, or a call.
  local after = action:match('^"[^"]*"()') or action:match('^href%s+"[^"]*"()')
  after = after and (action:match('^%s*"[^"]*"()', after) or after)
  return ids[target] == true
    and (after ~= nil and action:find("^%s*_?%a*;?$", after) ~= nil or action:find("^call%s+[%w_.]+%s*%(") ~= nil)
end

return M
