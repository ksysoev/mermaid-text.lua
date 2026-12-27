---@brief The styling statements (`classDef`, `class`, `style`, `click`) in the diagram types that have none, treeView and
--- Ishikawa diagrams: to Mermaid a line with one is a text there like any other. Here it is ignored, as in the other
--- types. What tells a style or a click action from a text is also for mindmaps, which look at it in their own way.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Text = require("mermaid_text.text")
local util = require("mermaid_text.util")

local M = {}

-- The first words of the properties a style sets (`stroke-width`).
-- stylua: ignore
local PROPERTIES = {
  "align", "animation", "background", "border", "box", "color", "cursor", "display", "fill", "filter", "font", "height",
  "letter", "line", "margin", "max", "min", "opacity", "outline", "overflow", "padding", "rx", "ry", "shadow", "stroke",
  "text", "transform", "transition", "visibility", "white", "width", "word",
}

---Whether `name` is a property that a style sets, not a word of a text.
---@param name string letters and dashes
---@return boolean
function M.is_property(name)
  return util.contains(PROPERTIES, name:match("^%a+"))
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

---The classes that `text` defines, separated by commas, or nil when it is no `classDef` statement.
---@param text string a line without white space around it
---@return string|nil
local function definition(text)
  local names, property = text:match("^classDef%s+([%w_,%-]+)%s+([%a%-]+)%s*:[^:]")
  return names and M.is_property(property) and names or nil
end

---The names of the classes that the `classDef` statements of `lines` define.
---@param lines string[]
---@return table<string, boolean>
function M.defined_classes(lines)
  local classes = {}
  for _, line in ipairs(lines) do
    for name in (definition((Text.strip(line))) or ""):gmatch("[^,]+") do
      classes[name] = true
    end
  end
  return classes
end

---Whether `text`, a line, is a styling statement. Only a line with all the parts of one is, with a known property or a
---click action: `style guide`, `style of work: calm` and `class notes` are texts, and the `:::` of a class is no `:` of
---a style.
---@param text string without white space around it
---@param classes table<string, boolean> the classes that are defined
---@return boolean
function M.is_statement(text, classes)
  local property = text:match("^style%s+%S+%s+([%a%-]+)%s*:[^:]")
  local action = text:match("^click%s+%S+%s+()")
  local class = text:match("^class%s+[^%s\"']+%s+([%w_%-]+);?$")
  return definition(text) ~= nil
    or (property ~= nil and M.is_property(property))
    or (action ~= nil and M.is_action(text, action))
    or (class ~= nil and classes[class] == true)
end

return M
