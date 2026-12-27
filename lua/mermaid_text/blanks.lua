---@brief White space as JavaScript's `\s` has it, which the grammars of most of Mermaid's diagram types have between
--- words: ASCII white space, U+00A0, U+1680, U+2000 to U+200A, U+2028, U+2029, U+202F, U+205F, U+3000 and U+FEFF. This
--- is the only list of these characters. The parsers of those types take all their blanks from here; the other types
--- know fewer (lua/mermaid_text/text.lua).
---
--- A parser matches the syntax in `mask()` of a line, where Lua's `%s` finds every blank, and cuts a label out of the
--- line itself, at the same positions: there its characters stay as they are. An id is `spaced()`, so that it is the
--- same with any blank in it.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local util = require("mermaid_text.util")

local M = {}

---The code points of the blanks that Lua's `%s` does not find, as the first and last ones of ranges.
---@type integer[][]
local WIDE = {
  { 0x00A0, 0x00A0 },
  { 0x1680, 0x1680 },
  { 0x2000, 0x200A },
  { 0x2028, 0x2029 },
  { 0x202F, 0x202F },
  { 0x205F, 0x205F },
  { 0x3000, 0x3000 },
  { 0xFEFF, 0xFEFF },
}

-- What a blank of two bytes, U+00A0, and one of three may be. No lead byte is inside another character.
local TWO_BYTES = "\194[\128-\191]"
local THREE_BYTES = "[\225-\227\239][\128-\191][\128-\191]"
local LEAD_BYTES = "[\194\225-\227\239]"
local LEADS = { "\194", "\225", "\226", "\227", "\239" }

---Each of these blanks in UTF-8, with a plain space, and with as many as it has bytes.
---@type table<string, string>, table<string, string>
local SPACE, SPACES = {}, {}
for _, range in ipairs(WIDE) do
  for code = range[1], range[2] do
    local char = util.utf8_char(code)
    SPACE[char], SPACES[char] = " ", (" "):rep(#char)
  end
end

---`text` with each of its blanks replaced as `spaces` says.
---@param text string
---@param spaces table<string, string>
---@return string
local function replaced(text, spaces)
  if not text:find(LEAD_BYTES) then
    return text
  end
  return (text:gsub(TWO_BYTES, spaces):gsub(THREE_BYTES, spaces))
end

---Whether `text`, a whole source, may have a blank that `%s` does not find: a byte that starts one is in it. Looked for
---one after the other, as Lua finds a plain byte in a long text much faster than one of a set.
---@param text string
---@return boolean
function M.may_have_wide(text)
  for _, lead in ipairs(LEADS) do
    if text:find(lead, 1, true) then
      return true
    end
  end
  return false
end

---`text` with plain spaces for the blanks that `%s` does not find, as many as each has bytes: a position in it is the
---same one in `text`.
---@param text string
---@return string
function M.mask(text)
  return replaced(text, SPACES)
end

---`text`, which is on one line, with one plain space for each blank.
---@param text string
---@return string
function M.spaced(text)
  return (replaced(text, SPACE):gsub("%s", " "))
end

---`text` with plain spaces for the blanks in its line breaks, `<br />`, as many as each has bytes. What reads a label finds
---the break then, and its other blanks stay.
---@param text string
---@return string
function M.breaks(text)
  if not text:find(LEAD_BYTES) then
    return text
  end
  return (
    text:gsub("(<[bB][rR])([^<>]+>)", function(name, rest)
      local masked = M.mask(rest)
      return masked:find("^%s*/?>") and name .. masked or nil
    end)
  )
end

---The bytes of the blank at `pos`, or before it, that `%s` does not find.
---@param text string
---@param pos integer
---@param before? boolean whether `pos` is the last byte of the blank, not the first
---@return integer|nil
local function wide_at(text, pos, before)
  local byte = text:byte(pos)
  if not byte or byte < 128 then
    return nil
  end
  for size = 2, 3 do
    local first = before and pos - size + 1 or pos
    if first > 0 and SPACE[text:sub(first, first + size - 1)] then
      return size
    end
  end
end

---The position after the blank at `pos`, or nil when none is there.
---@param text string
---@param pos integer
---@return integer|nil
function M.after(text, pos)
  local size = text:find("^%s", pos) and 1 or wide_at(text, pos)
  return size and pos + size
end

---The position of the first character at `pos` or after it that is no blank; after the end of `text` when there is none.
---@param text string
---@param pos integer
---@param in_line? boolean whether a line break is no blank
---@return integer pos
---@return integer count the blanks before it, in characters
function M.skip(text, pos, in_line)
  -- Most often none is there: told by one byte, as this is asked for every part of a line.
  local byte = text:byte(pos)
  if not byte or (byte > 32 and byte < 128) then
    return pos, 0
  end
  local count = 0
  local ascii = in_line and "^[ \t\r\v\f]*()" or "^%s*()"
  while true do
    -- LuaJIT would start before a position after the end.
    local after = pos <= #text and text:match(ascii, pos) or pos
    local size = wide_at(text, after)
    count = count + after - pos + (size and 1 or 0)
    if not size then
      return after, count
    end
    pos = after + size
  end
end

---`text` without the blanks around it. Each byte is looked at once, however many there are.
---@param text string
---@return string stripped
---@return integer indent the blanks before it, in characters
function M.strip(text)
  local first, indent = M.skip(text, 1)
  local last = #text
  while last >= first do
    local size = text:find("^%s", last) and 1 or wide_at(text, last, true)
    if not size then
      break
    end
    last = last - size
  end
  return text:sub(first, last), indent
end

---The text of a label without the blanks around it. One that is nothing but blanks, and not all of ASCII, is a label
---too: it draws them.
---@param text string
---@return string
function M.label(text)
  local stripped = M.strip(text)
  return stripped ~= "" and stripped or util.trim(text)
end

return M
