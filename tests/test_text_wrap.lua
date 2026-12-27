-- Wrapping text to a width: Text.wrap() (lua/mermaid_text/text.lua). A portable test wraps notes on a plain Lua too:
-- "state diagram with notes that wrap" of tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local Text = require("mermaid_text.text")
local measure = require("mermaid_text.measure")
local neovim = require("tests.neovim_measure")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local SENTENCE = "The quick brown fox jumps over the lazy dog"
local COUPLE = "👩‍💻"
local ACCENT = "e\204\129"

-- Each case: name, lines, width, the lines expected.
local CASES = {
  { "a sentence", { SENTENCE }, 10, { "The quick", "brown fox", "jumps over", "the lazy", "dog" } },
  { "a sentence that fits exactly", { SENTENCE }, #SENTENCE, { SENTENCE } },
  { "a sentence one cell too long", { SENTENCE }, #SENTENCE - 1, { "The quick brown fox jumps over the lazy", "dog" } },
  { "a word longer than the width", { "abcdefgh" }, 3, { "abc", "def", "gh" } },
  { "a long word between others", { "to abcdefgh it" }, 4, { "to", "abcd", "efgh", "it" } },
  { "a word after the rest of a long one", { "abcde f g" }, 3, { "abc", "de", "f g" } },
  { "Chinese and Japanese", { "日本語のテキスト" }, 6, { "日本語", "のテキ", "スト" } },
  { "Japanese, an odd width", { "日本語" }, 5, { "日本", "語" } },
  { "Japanese next to other words", { "see 日本語 here" }, 8, { "see 日本", "語 here" } },
  { "a word right after Japanese", { "日本word" }, 6, { "日本", "word" } },
  { "Korean at its spaces", { "한국어 문장 하나" }, 8, { "한국어", "문장", "하나" } },
  { "joined emoji", { COUPLE:rep(3) }, 5, { COUPLE:rep(2), COUPLE } },
  { "joined emoji at the width", { "abc" .. COUPLE .. "d" }, 4, { "abc", COUPLE .. "d" } },
  { "combining marks", { ACCENT:rep(3) }, 2, { ACCENT:rep(2), ACCENT } },
  { "each line on its own", { "one two", "", "three", "four five" }, 5, { "one", "two", "", "three", "four", "five" } },
  { "a width of 1", { "ab c" }, 1, { "a", "b", "c" } },
  { "characters wider than the width", { "a日本b" }, 1, { "a", "日", "本", "b" } },
  { "empty text", { "" }, 5, { "" } },
  { "no lines", {}, 5, {} },
  { "spaces only", { "     " }, 3, { "" } },
  { "spaces around a break", { "  ab   cd  " }, 4, { "ab", "cd" } },
  { "spaces within a line", { "a  b cdef" }, 4, { "a  b", "cdef" } },
  { "a line that fits, its spaces too", { " a  b " }, 6, { " a  b " } },
  { "a no-break space", { "a b\194\160c" }, 4, { "a", "b\194\160c" } },
  { "a no-break space next to Japanese", { "価格は\194\160km" }, 7, { "価格", "は\194\160km" } },
  { "bytes that are no UTF-8", { "\255\128a" }, 2, { "\255\128", "a" } },
}

for _, case in ipairs(CASES) do
  local name, lines, width, expected = case[1], case[2], case[3], case[4]
  T["wrap() wraps " .. name] = function()
    local given = vim.deepcopy(lines)
    eq(Text.wrap(lines, width, measure), expected)
    eq(lines, given)
  end
end

T["wrap() keeps the breaks of a label"] = function()
  local lines = assert(Text.label_lines("one two<br>three<br/><br>a #lt;br> b"))
  eq(Text.wrap(lines, 5, measure), { "one", "two", "three", "", "a", "<br>", "b" })
end

T["wrap() measures with the measure it is given"] = function()
  local double = {
    chars = measure.chars,
    width = function(text)
      return 2 * #measure.chars(text)
    end,
  }
  eq(Text.wrap({ "ab cd efg" }, 10, double), { "ab cd", "efg" })
  eq(Text.wrap({ "abcdef" }, 5, double), { "ab", "cd", "ef" })
end

T["wrap() gives no line wider than the width, and loses only spaces"] = function()
  local text = SENTENCE .. " 日本語、テキスト。 " .. COUPLE:rep(3) .. " 한국어 " .. ("x"):rep(30) .. ACCENT
  for _, each in ipairs({ measure, neovim }) do
    for width = 2, 60 do
      local lines = Text.wrap({ text }, width, each)
      for _, line in ipairs(lines) do
        eq({ width, line, each.width(line) <= width }, { width, line, true })
      end
      eq((table.concat(lines):gsub(" ", "")), (text:gsub(" ", "")))
    end
  end
end

T["wrap() takes a long text in one pass"] = function()
  local start = vim.uv.hrtime()
  for _, piece in ipairs({ "a", "a ", " ", "日", "a日", "\226\128\139" }) do
    Text.wrap({ piece:rep(50000) .. "end" }, 40, measure)
  end
  -- Well under a second; reading the text again for each line needs much longer.
  eq((vim.uv.hrtime() - start) / 1e6 < 5000, true)
end

return T
