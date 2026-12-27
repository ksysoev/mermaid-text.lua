---@brief A JSON value (lua/mermaid_text/json.lua) as the entries of a tree (lua/mermaid_text/tree.lua): one for each key
--- of an object and each item of an array, with a scalar after it. What is not shown whole has a `…`: a long string, and
--- an object or an array that is collapsed or nested too deep, which is drawn as `{…}` or `[…]` with the number of its
--- entries.
--- The values of YAML diagrams (lua/mermaid_text/yaml.lua) are drawn here too.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

local M = {}

---@class mermaid_text.json_tree.Limits
---@field depth integer the levels of objects and arrays whose entries are drawn, the document's own the first
---@field nodes integer the most entries of the tree
---@field text integer the cells of the longest string that is shown whole
---@field columns integer the widest drawing

---`text` as a string is shown: in quotes, with a space for each control character, and cut to `width` cells when it is
---longer.
---@param text string
---@param width integer
---@param measure mermaid_text.Measure
---@return string
local function quoted(text, width, measure)
  text = text:gsub("%c", " "):gsub("\194[\128-\159]", " ")
  if measure.width(text) > width then
    local chars = measure.chars(text)
    -- One cell is for the `…`.
    local count, cells = 0, 1
    while chars[count + 1] do
      cells = cells + measure.width(chars[count + 1])
      if cells > width then
        break
      end
      count = count + 1
    end
    text = table.concat(chars, "", 1, count) .. "…"
  end
  return '"' .. text .. '"'
end

---Whether the entries of `value` are drawn below it.
---@param value mermaid_text.json.Value
---@param level integer of these entries, 1 for those of the document
---@param limits mermaid_text.json_tree.Limits
---@return boolean
local function is_open(value, level, limits)
  return #value.entries > 0 and not value.collapsed and not value.cyclic and level <= limits.depth
end

---What is drawn for a value on one line: a scalar, or an object or an array without its entries.
---@param value mermaid_text.json.Value
---@param limits mermaid_text.json_tree.Limits
---@param measure mermaid_text.Measure
---@return string
local function on_one_line(value, limits, measure)
  if value.kind == "string" then
    return quoted(value.text, limits.text, measure)
  elseif value.kind == "literal" then
    return value.text
  end
  local object, count = value.kind == "object", #value.entries
  if count == 0 then
    return object and "{}" or "[]"
  end
  local noun = object and "key" or "item"
  return ("%s %d %s%s"):format(object and "{…}" or "[…]", count, noun, count == 1 and "" or "s")
end

---The entries of a tree for a document.
---@param root mermaid_text.json.Value
---@param limits mermaid_text.json_tree.Limits
---@param measure mermaid_text.Measure
---@return mermaid_text.tree.Entry[]|nil
---@return mermaid_text.Error|nil err
function M.entries(root, limits, measure)
  if not is_open(root, 1, limits) then
    return { { depth = 1, name = on_one_line(root, limits, measure) } }
  end
  ---@type mermaid_text.tree.Entry[]
  local entries = {}
  local count, partial = 0, false
  ---@param value mermaid_text.json.Value
  ---@param level integer
  local function add(value, level)
    for index, entry in ipairs(value.entries) do
      count = count + 1
      local open = is_open(entry.value, level + 1, limits)
      -- Those over the limit are only counted.
      if count <= limits.nodes then
        local name = entry.key and quoted(entry.key, limits.text, measure) or ("[%d]"):format(index - 1)
        entries[count] = {
          depth = level,
          name = open and name or name .. ":",
          value = not open and on_one_line(entry.value, limits, measure) or nil,
        }
      end
      if open and entry.value.alias and count > limits.nodes then
        -- Aliases of values that have aliases can stand for more entries than there is time to count.
        partial = true
      elseif open then
        add(entry.value, level + 1)
      end
    end
  end
  add(root, 1)
  if count > limits.nodes then
    local nodes = partial and ("more than %d"):format(limits.nodes) or ("%d"):format(count)
    return nil, errors.too_large(("too large to draw (%s nodes)"):format(nodes))
  end
  return entries
end

---Draw a document.
---@param root mermaid_text.json.Value
---@param title string|nil
---@param measure mermaid_text.Measure
---@param limits mermaid_text.json_tree.Limits
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(root, title, measure, limits)
  local title_width = title and measure.width(title) or 0
  if title_width > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(title_width))
  end
  local entries, err = M.entries(root, limits, measure)
  if not entries then
    return nil, err
  end
  local canvas, draw_err = require("mermaid_text.tree").draw(entries, measure, limits.columns)
  if canvas and title then
    canvas:title(title)
  end
  return canvas, draw_err
end

return M
