---@brief The default measuring of text: a string as the characters a terminal shows, and the cells they take.
--- Plain Lua, the same on Lua 5.1, LuaJIT and Lua 5.4. The widths are Unicode's (lua/mermaid_text/unicode.lua),
--- with characters of ambiguous width one cell wide. No two terminals agree on all of them: a host that knows
--- better measures itself (docs/design.md, Text measuring).
---
--- What makes one character of several code points:
--- - combining marks, and the vowels and finals of decomposed Hangul, join the character before them;
--- - an emoji of a person or a hand takes a skin tone, and any emoji joins the emoji after a zero-width joiner (ZWJ);
--- - two regional indicators are a flag.
---
--- A character has the width of its first code point, or two cells when it is an emoji with a skin tone, joined
--- by ZWJ, or followed by variation selector 16. A byte that is not UTF-8 is a character of one cell.

local unicode = require("mermaid_text.unicode")

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

---How text is measured: the module's own `chars()` and `width()`, or the ones a host gives `render()`.
---@class mermaid_text.Measure
---@field chars fun(text: string): string[] the characters of a text as the screen shows them; joined, they are the text
---@field width fun(text: string): integer the cells a text takes

local M = {}

local ZWJ = 0x200D
-- Shows the character before it as an emoji.
local EMOJI_STYLE = 0xFE0F

---The code point at byte `at` of `text`, and the byte after it. No code point when there is no valid UTF-8
---there: at the end, and for a stray or missing byte, an overlong form, a surrogate and a code over 0x10FFFF.
---@param text string
---@param at integer
---@return integer|nil code
---@return integer after one byte further when there is no code point
function M.decode(text, at)
  local lead, second, third, fourth = text:byte(at, at + 3)
  if not lead then
    return nil, at + 1
  elseif lead < 0x80 then
    return lead, at + 1
  elseif lead < 0xC2 or lead > 0xF4 or not second then
    return nil, at + 1
  end
  -- The second byte has a smaller range after some leads: that leaves out the overlong forms (E0, F0), the
  -- surrogates (ED) and the codes that are too high (F4).
  local low = lead == 0xE0 and 0xA0 or lead == 0xF0 and 0x90 or 0x80
  local high = lead == 0xED and 0x9F or lead == 0xF4 and 0x8F or 0xBF
  if second < low or second > high then
    return nil, at + 1
  end
  local code = second - 0x80
  if lead < 0xE0 then
    return (lead - 0xC0) * 0x40 + code, at + 2
  elseif not third or third < 0x80 or third > 0xBF then
    return nil, at + 1
  end
  code = code * 0x40 + third - 0x80
  if lead < 0xF0 then
    return (lead - 0xE0) * 0x1000 + code, at + 3
  elseif not fourth or fourth < 0x80 or fourth > 0xBF then
    return nil, at + 1
  end
  return (lead - 0xF0) * 0x40000 + code * 0x40 + fourth - 0x80, at + 4
end

---Whether `code` is in one of `ranges`.
---@param ranges integer[][] first and last code point, in order
---@param code integer
---@return boolean
local function within(ranges, code)
  local low, high = 1, #ranges
  while low <= high do
    local middle = math.floor((low + high) / 2)
    local range = ranges[middle]
    if code < range[1] then
      high = middle - 1
    elseif code > range[2] then
      low = middle + 1
    else
      return true
    end
  end
  return false
end

---@param code integer|nil
---@return boolean
local function is_regional(code)
  return code ~= nil and code >= 0x1F1E6 and code <= 0x1F1FF
end

---@param code integer
---@return boolean
local function is_skin_tone(code)
  return code >= 0x1F3FB and code <= 0x1F3FF
end

---Whether `code` is an emoji that a ZWJ joins with: not a digit, `#` or `*`, nor half a flag
---or a skin tone.
---@param code integer|nil
---@return boolean
local function is_pictograph(code)
  if code == nil or code < 0x80 or is_regional(code) or is_skin_tone(code) then
    return false
  end
  return within(unicode.emoji, code)
end

---The cells of a code point on its own.
---@param code integer
---@return integer
local function code_width(code)
  -- No wide, joining or invisible character comes before the combining marks.
  if code < 0x300 then
    return 1
  elseif within(unicode.wide, code) then
    return 2
  elseif within(unicode.joining, code) or within(unicode.invisible, code) then
    return 0
  end
  return 1
end

---The character that starts at byte `from` of `text`: the byte after it, and its cells.
---@param text string
---@param from integer at most `#text`
---@return integer after
---@return integer width
local function character(text, from)
  local first, after = M.decode(text, from)
  local width = first and code_width(first) or 1
  if is_regional(first) then
    local second, after_second = M.decode(text, after)
    if is_regional(second) then
      after = after_second
    end
  end

  local pictograph = is_pictograph(first)
  local previous = first
  -- The emoji a skin tone would color: one tone each.
  local toned = first
  while true do
    local code, after_code = M.decode(text, after)
    if not code or code < 0x300 then
      return after, width
    elseif is_skin_tone(code) then
      if not toned or not within(unicode.tone_bases, toned) then
        return after, width
      end
      toned, width = nil, 2
    elseif not within(unicode.joining, code) then
      return after, width
    elseif code == EMOJI_STYLE and previous and within(unicode.emoji, previous) then
      width = 2
    elseif code == ZWJ and pictograph and previous ~= ZWJ then
      local joined, after_joined = M.decode(text, after_code)
      if is_pictograph(joined) then
        code, after_code, width = joined, after_joined, 2
        toned = joined
      end
    end
    previous, after = code, after_code
  end
end

---`text` split into characters as a terminal shows them: an emoji joined from several code points is one.
---Together they are `text`, byte for byte.
---@param text string
---@return string[]
function M.chars(text)
  local chars = {}
  local from = 1
  while from <= #text do
    local after = character(text, from)
    chars[#chars + 1] = text:sub(from, after - 1)
    from = after
  end
  return chars
end

---The number of cells `text` takes: the sum of the widths of its characters. Each control character, a tab
---and a line break included, counts as one cell.
---@param text string one line
---@return integer
function M.width(text)
  if not text:find("[\128-\255]") then
    return #text
  end
  local width = 0
  local from = 1
  while from <= #text do
    local after, cells = character(text, from)
    width = width + cells
    from = after
  end
  return width
end

return M
