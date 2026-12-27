-- Generate lua/mermaid_text/unicode.lua, the character ranges lua/mermaid_text/measure.lua reads, from the
-- data files of Unicode: `nvim --clean -l scripts/unicode.lua [file]`, or `mise run unicode`. It downloads
-- them with curl from unicode.org, at the version below. The same version always gives the same file. To move
-- to another version, change VERSION, run it, and commit the result.

local VERSION = "18.0.0"
local URL = "https://www.unicode.org/Public/" .. VERSION .. "/ucd/"

local script = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.normalize(vim.fn.fnamemodify(script, ":p:h:h"))
local out = arg and arg[1] or root .. "/lua/mermaid_text/unicode.lua"

local LAST = 0x10FFFF

---@param name string the path of a data file, from the version's folder
---@return string
local function download(name)
  local url = URL .. name
  local result = vim.system({ "curl", "-sSfL", "--retry", "2", "--max-time", "60", url }, { text = true }):wait()
  if result.code ~= 0 then
    error(("unicode: cannot download %s: %s"):format(url, vim.trim(result.stderr or "")), 0)
  end
  return result.stdout or ""
end

---The value of a property for each code point that a data file lists: lines of `first[..last] ; value`.
---@param name string
---@param wanted? string keep only the code points with this value
---@return table<integer, string>
local function property(name, wanted)
  local values = {}
  for line in vim.gsplit(download(name), "\n", { plain = true }) do
    local first, last, value = line:match("^(%x+)%.*(%x*)%s*;%s*([%w_]+)")
    if first and (not wanted or value == wanted) then
      for code = tonumber(first, 16), tonumber(last ~= "" and last or first, 16) do
        values[code] = value
      end
    end
  end
  assert(next(values), "unicode: nothing read from " .. name)
  return values
end

---The general category of every assigned code point.
---@return table<integer, string>
local function categories()
  local values = {}
  local range_start
  for line in vim.gsplit(download("UnicodeData.txt"), "\n", { plain = true }) do
    local hex, name, category = line:match("^(%x+);([^;]*);(%a+);")
    if hex then
      local code = tonumber(hex, 16)
      -- A large range is two lines, `<..., First>` and `<..., Last>`.
      for each = name:find(", Last>$") and range_start or code, code do
        values[each] = category
      end
      range_start = code
    end
  end
  assert(next(values), "unicode: nothing read from UnicodeData.txt")
  return values
end

local category = categories()
local east_asian = property("EastAsianWidth.txt")
local breaks = property("auxiliary/GraphemeBreakProperty.txt")
local emoji = property("emoji/emoji-data.txt", "Emoji")
local modifier_base = property("emoji/emoji-data.txt", "Emoji_Modifier_Base")
local emoji_presentation = property("emoji/emoji-data.txt", "Emoji_Presentation")

local MARKS = { Mn = true, Mc = true, Me = true }

---Whether a character is a vowel or a final consonant that Hangul syllables are composed with. The vowels of
---Kirat Rai break like them (V), but are letters with a cell of their own.
---@param code integer
---@return boolean
local function is_jamo(code)
  local hangul = (code >= 0x1160 and code <= 0x11FF) or (code >= 0xD7B0 and code <= 0xD7FF)
  return hangul and (breaks[code] == "V" or breaks[code] == "T")
end

---Whether a character is drawn in the cells of the one before it: the combining marks, the vowels and
---finals of decomposed Hangul, and the format characters that Unicode never parts from the character
---before them (the joiners, the tags of flags).
---@param code integer
---@return boolean
local function joins(code)
  local joined_format = category[code] == "Cf" and (breaks[code] == "Extend" or breaks[code] == "ZWJ")
  return MARKS[category[code]] or is_jamo(code) or joined_format or false
end

---Whether a character that stands alone shows nothing: the other format characters, but for the ones that
---are drawn, which are the soft hyphen and the signs that enclose the digits after them (Prepend).
---@param code integer
---@return boolean
local function invisible(code)
  return category[code] == "Cf" and code ~= 0xAD and breaks[code] ~= "Prepend" and not joins(code)
end

---@type { name: string, doc: string[], has: fun(code: integer): boolean }[]
local SETS = {
  {
    name = "wide",
    doc = { "Two cells: East Asian Width W or F, or shown as an emoji by default (Emoji_Presentation)." },
    has = function(code)
      local wide = east_asian[code] == "W" or east_asian[code] == "F" or emoji_presentation[code] ~= nil
      return wide and not joins(code)
    end,
  },
  {
    name = "joining",
    doc = {
      "No cells, and part of the character before: combining marks, the vowels and finals of decomposed",
      "Hangul, joiners, variation selectors and tags.",
    },
    has = joins,
  },
  {
    name = "invisible",
    doc = { "No cells, and a character of its own: the other format characters." },
    has = invisible,
  },
  {
    name = "emoji",
    doc = { "Characters that can be shown as an emoji (Emoji), the digits, `#` and `*` included." },
    has = function(code)
      return emoji[code] ~= nil
    end,
  },
  {
    name = "tone_bases",
    doc = { "Emoji that take a skin tone (Emoji_Modifier_Base)." },
    has = function(code)
      return modifier_base[code] ~= nil
    end,
  },
}

local lines = {
  "---@brief Ranges of Unicode " .. VERSION .. " characters, for lua/mermaid_text/measure.lua.",
  "--- Generated by scripts/unicode.lua (`mise run unicode`): do not edit.",
  "---",
  "--- Derived from the Unicode Character Database, © Unicode, Inc., under the Unicode License v3",
  "--- (https://www.unicode.org/license.txt).",
  "",
  "local M = {}",
}
for _, set in ipairs(SETS) do
  lines[#lines + 1] = ""
  for _, text in ipairs(set.doc) do
    lines[#lines + 1] = "---" .. text
  end
  vim.list_extend(lines, { "---@type integer[][] first and last code point, in order", ("M.%s = {"):format(set.name) })
  local first
  for code = 0, LAST + 1 do
    local member = code <= LAST and set.has(code)
    if member and not first then
      first = code
    elseif not member and first then
      lines[#lines + 1] = ("  { 0x%04X, 0x%04X },"):format(first, code - 1)
      first = nil
    end
  end
  lines[#lines + 1] = "}"
end
vim.list_extend(lines, { "", "return M", "" })

local file = assert(io.open(out, "wb"))
file:write(table.concat(lines, "\n"))
file:close()
print(("unicode: %s, Unicode %s"):format(out, VERSION))
