---@brief The few helpers on strings and lists that the other modules share, in plain Lua: they run the same
--- on Lua 5.1, LuaJIT and Lua 5.4, inside Neovim or not. Only what the package uses is here.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local M = {}

---`text` without the white space (`%s`) around it. No-break spaces stay: `trim()` of
---lua/mermaid_text/text.lua takes them too.
---@param text string
---@return string
function M.trim(text)
  -- In two steps: the one pattern `^%s*(.*%S)` takes quadratic time on a long blank text.
  local first = text:find("%S")
  return first and text:match("^.*%S", first) or ""
end

---The pieces of `text` between the separators, the empty ones included: one more than there are
---separators.
---@param text string
---@param separator string plain text, not a pattern; not empty
---@return string[]
function M.split(text, separator)
  local pieces = {}
  local from = 1
  while true do
    local first, last = text:find(separator, from, true)
    if not first then
      break
    end
    pieces[#pieces + 1] = text:sub(from, first - 1)
    from = last + 1
  end
  pieces[#pieces + 1] = text:sub(from)
  return pieces
end

---@param text string
---@param prefix string plain text, not a pattern
---@return boolean
function M.starts_with(text, prefix)
  return text:sub(1, #prefix) == prefix
end

---The character `code` in UTF-8.
---@param code integer a Unicode code point, at most 0x10FFFF
---@return string
function M.utf8_char(code)
  if code < 0x80 then
    return string.char(code)
  end
  -- The last byte holds the lowest 6 bits, the one before it the next 6, and so on.
  local last = 0x80 + code % 0x40
  local rest = math.floor(code / 0x40)
  if code < 0x800 then
    return string.char(0xC0 + rest, last)
  end
  local third = 0x80 + rest % 0x40
  rest = math.floor(rest / 0x40)
  if code < 0x10000 then
    return string.char(0xE0 + rest, third, last)
  end
  return string.char(0xF0 + math.floor(rest / 0x40), 0x80 + rest % 0x40, third, last)
end

---Whether `value` is an item of `list`.
---@param list any[]
---@param value any
---@return boolean
function M.contains(list, value)
  for _, item in ipairs(list) do
    if item == value then
      return true
    end
  end
  return false
end

---The items of `list` that `keep` returns true for, in their order, as a new list.
---@generic T
---@param list T[]
---@param keep fun(item: T): boolean
---@return T[]
function M.filter(list, keep)
  local kept = {}
  for _, item in ipairs(list) do
    if keep(item) then
      kept[#kept + 1] = item
    end
  end
  return kept
end

---Add the items of `more` to the end of `list`.
---@generic T
---@param list T[] changed in place
---@param more T[]
---@return T[] list
function M.extend(list, more)
  for _, item in ipairs(more) do
    list[#list + 1] = item
  end
  return list
end

---A new list of the items of `list`, the items themselves not copied.
---@generic T
---@param list T[]
---@return T[]
function M.copy(list)
  return M.extend({}, list)
end

---Whether two lists have equal items in the same order. Either may be nil, which equals only nil.
---@param a any[]|nil
---@param b any[]|nil
---@return boolean
function M.same_list(a, b)
  if a == nil or b == nil then
    return a == b
  end
  if #a ~= #b then
    return false
  end
  for index, item in ipairs(a) do
    if item ~= b[index] then
      return false
    end
  end
  return true
end

return M
