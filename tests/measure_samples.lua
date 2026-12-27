-- Samples for lua/mermaid_text/measure.lua, in plain Lua: read by tests/test_measure.lua, which also compares
-- them with Neovim, and by tests/measure_portable.lua, which runs on any Lua.

local char = require("mermaid_text.util").utf8_char

local ACUTE = char(0x301)
local ZWJ = char(0x200D)
local TEXT_STYLE, EMOJI_STYLE = char(0xFE0E), char(0xFE0F)
local LIGHT, DARK = char(0x1F3FB), char(0x1F3FF)
local WOMAN, MAN, GIRL, BOY = char(0x1F469), char(0x1F468), char(0x1F467), char(0x1F466)
local HEART, FIRE = char(0x2764), char(0x1F525)
local U, A = char(0x1F1FA), char(0x1F1E6)

---@param ... integer
---@return string
local function join(...)
  local parts = {}
  for index, code in ipairs({ ... }) do
    parts[index] = char(code)
  end
  return table.concat(parts)
end

local FAMILY = table.concat({ WOMAN, MAN, GIRL, BOY }, ZWJ)
local SCOTLAND = join(0x1F3F4, 0xE0067, 0xE0062, 0xE0073, 0xE0063, 0xE0074, 0xE007F)

-- The reasons for the differences from Neovim.
local BYTE = "Neovim shows an invalid byte as `<xx>`, four cells"
local FORMAT = "Neovim shows an invisible format character as its code, `<200b>`; a terminal shows nothing"
local LONE_MARK = "Neovim gives a mark with nothing before it one cell; a terminal adds it to whatever is there"
local FIRST_ONLY = "Neovim takes the width of the first code point; the rule here is two cells for the whole emoji"
local TONE = "Neovim joins a skin tone to any character and hides it; a terminal shows it as a swatch of two cells"
local JAMO = "Neovim gives a vowel without its consonant a cell; here, as in most terminals, it never takes one"
local PICTOGRAPH = "Neovim makes every emoji from U+1F000 on wide; Unicode makes this one narrow (text by default)"
local UNASSIGNED = "Unicode reserves the code point as wide; Neovim gives an unassigned one one cell"

---@class mermaid_text.test.MeasureSample
---@field name string
---@field chars string[] the characters expected; the sample's text is all of them together
---@field width integer
---@field neovim? { width?: integer, chars?: string[], reason: string } what Neovim answers instead, and why

---@type mermaid_text.test.MeasureSample[]
return {
  { name = "nothing", chars = {}, width = 0 },
  { name = "ASCII", chars = { "a", " ", "[", "9", "~" }, width = 5 },
  { name = "control characters", chars = { "a", "\t", "\1", "\127", "\n" }, width = 5 },
  { name = "Latin letters", chars = { "é", "ß", "ł", "Ω" }, width = 4 },
  { name = "a combining mark", chars = { "e" .. ACUTE, "x" }, width = 2 },
  { name = "several combining marks", chars = { "a" .. ACUTE .. char(0x323), "b" }, width = 2 },
  { name = "a soft hyphen", chars = { "a", char(0xAD), "b" }, width = 3 },
  { name = "a mark alone", chars = { ACUTE }, width = 0, neovim = { width = 1, reason = LONE_MARK } },
  { name = "a spacing mark", chars = { join(0x915, 0x93E) }, width = 1 },
  { name = "CJK", chars = { "漢", "字", "か", "ハ", "한", "。" }, width = 12 },
  { name = "full and half width forms", chars = { "Ａ", char(0xFF76) }, width = 3 },
  {
    name = "a half width voiced sound mark",
    chars = { char(0xFF76), char(0xFF9E) },
    width = 2,
    neovim = {
      width = 1,
      chars = { join(0xFF76, 0xFF9E) },
      reason = "Neovim joins the sign to the letter; it is a letter of one cell to Unicode, not a mark",
    },
  },
  { name = "a CJK mark", chars = { join(0x304B, 0x3099) }, width = 2 },
  { name = "an ideograph with a variation selector", chars = { join(0x845B, 0xE0100) }, width = 2 },
  { name = "decomposed Hangul", chars = { join(0x1112, 0x1161, 0x11AB), "x" }, width = 3 },
  {
    name = "a Hangul vowel after a letter",
    chars = { "a" .. char(0x1161), "b" },
    width = 2,
    neovim = { width = 3, chars = { "a", char(0x1161), "b" }, reason = JAMO },
  },
  { name = "a Hangul vowel alone", chars = { char(0x1161) }, width = 0, neovim = { width = 1, reason = JAMO } },
  { name = "a Kirat Rai vowel", chars = { char(0x16D43), char(0x16D67), "x" }, width = 3 },
  {
    name = "an unassigned ideograph",
    chars = { char(0x3FFFD) },
    width = 2,
    neovim = { width = 1, reason = UNASSIGNED },
  },
  { name = "characters of ambiguous width", chars = { "°", "→", "…", "①", "■" }, width = 5 },
  { name = "box drawing", chars = { "┌", "─", "┃", "╋", "╯", "╲" }, width = 6 },
  { name = "blocks", chars = { "█", "▓", "▒", "░", "▁", "▟" }, width = 6 },
  { name = "an emoji", chars = { FIRE, "x" }, width = 3 },
  { name = "a ZWJ family", chars = { FAMILY, "x" }, width = 3 },
  { name = "a ZWJ sequence with skin tones", chars = { WOMAN .. LIGHT .. ZWJ .. MAN .. DARK }, width = 2 },
  { name = "a ZWJ sequence with an emoji style", chars = { HEART .. EMOJI_STYLE .. ZWJ .. FIRE }, width = 2 },
  {
    name = "a ZWJ sequence that starts narrow",
    chars = { HEART .. ZWJ .. FIRE },
    width = 2,
    neovim = { width = 1, reason = FIRST_ONLY },
  },
  { name = "a ZWJ after a skin tone alone", chars = { LIGHT .. ZWJ, FIRE }, width = 4 },
  { name = "two ZWJ in a row", chars = { WOMAN .. ZWJ .. ZWJ, MAN }, width = 4 },
  { name = "a ZWJ between letters", chars = { "a" .. ZWJ, "b" }, width = 2 },
  { name = "a ZWJ at the end", chars = { FIRE .. ZWJ }, width = 2 },
  { name = "a flag", chars = { U .. A, "x" }, width = 3 },
  { name = "a flag and a half", chars = { U .. A, U }, width = 4 },
  { name = "a flag of tags", chars = { SCOTLAND }, width = 2 },
  { name = "a skin tone", chars = { char(0x1F44B) .. DARK, "x" }, width = 3 },
  {
    name = "a skin tone on a narrow emoji",
    chars = { char(0x261D) .. LIGHT },
    width = 2,
    neovim = { width = 1, reason = FIRST_ONLY },
  },
  { name = "a skin tone alone", chars = { LIGHT }, width = 2 },
  {
    name = "a skin tone after a letter",
    chars = { "a", LIGHT },
    width = 3,
    neovim = { width = 1, chars = { "a" .. LIGHT }, reason = TONE },
  },
  {
    name = "a skin tone on an emoji that takes none",
    chars = { FIRE, LIGHT, "©", LIGHT },
    width = 7,
    neovim = { width = 3, chars = { FIRE .. LIGHT, "©" .. LIGHT }, reason = TONE },
  },
  {
    name = "two skin tones",
    chars = { char(0x1F44B) .. LIGHT, DARK },
    width = 4,
    neovim = { width = 2, chars = { char(0x1F44B) .. LIGHT .. DARK }, reason = TONE },
  },
  { name = "a narrow emoji", chars = { HEART, "©" }, width = 2 },
  {
    name = "a narrow emoji of the higher planes",
    chars = { char(0x1F321) },
    width = 1,
    neovim = { width = 2, reason = PICTOGRAPH },
  },
  { name = "an emoji in emoji style", chars = { HEART .. EMOJI_STYLE, "x" }, width = 3 },
  { name = "an emoji in text style", chars = { HEART .. TEXT_STYLE, "x" }, width = 2 },
  { name = "a wide emoji in text style", chars = { char(0x231A) .. TEXT_STYLE }, width = 2 },
  {
    name = "a keycap",
    chars = { "1" .. EMOJI_STYLE .. char(0x20E3) },
    width = 2,
    neovim = { width = 1, reason = FIRST_ONLY },
  },
  { name = "a letter in emoji style", chars = { "a" .. EMOJI_STYLE, "b" }, width = 2 },
  {
    name = "invisible format characters",
    chars = { "a", char(0x200B), "b", char(0x2060), char(0xFEFF) },
    width = 2,
    neovim = { width = 20, reason = FORMAT },
  },
  {
    name = "a C1 control character",
    chars = { char(0x85) },
    width = 1,
    neovim = { width = 4, reason = "Neovim shows it as `<85>`; every control character is one cell here" },
  },
  { name = "a stray byte", chars = { "a", "\255", "b" }, width = 3, neovim = { width = 6, reason = BYTE } },
  { name = "a continuation byte", chars = { "\128" }, width = 1, neovim = { width = 4, reason = BYTE } },
  { name = "a cut character", chars = { "\227", "\129" }, width = 2, neovim = { width = 8, reason = BYTE } },
  { name = "a cut emoji", chars = { "\240", "\159", "\148", "x" }, width = 4, neovim = { width = 13, reason = BYTE } },
  {
    name = "an overlong form",
    chars = { "\192", "\175" },
    width = 2,
    neovim = {
      width = 1,
      chars = { "\192\175" },
      reason = "Neovim decodes an overlong form, as `/`; it is not valid UTF-8",
    },
  },
  {
    name = "a surrogate",
    chars = { "\237", "\160", "\128" },
    width = 3,
    neovim = {
      width = 6,
      chars = { "\237\160\128" },
      reason = "Neovim decodes a surrogate, as `<d800>`; it is not valid UTF-8",
    },
  },
  {
    name = "a code over U+10FFFF",
    chars = { "\244", "\144", "\128", "\128" },
    width = 4,
    neovim = {
      width = 1,
      chars = { "\244\144\128\128" },
      reason = "Neovim decodes codes over U+10FFFF; they are not valid UTF-8",
    },
  },
  {
    name = "a mark after a stray byte",
    chars = { "\255" .. ACUTE },
    width = 1,
    neovim = { width = 5, reason = BYTE .. ", and the mark after it one more" },
  },
}
