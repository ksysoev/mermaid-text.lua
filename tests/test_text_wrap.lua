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
  { "Japanese before a comma", { "山田太郎, 佐藤花子" }, 8, { "山田太", "郎, 佐藤", "花子" } },
  { "Japanese before a full-width mark", { "日本語。テキスト" }, 6, { "日本", "語。テ", "キスト" } },
  { "Japanese before several marks", { "日本語」。テ" }, 8, { "日本", "語」。テ" } },
  { "Japanese in brackets", { "東京(日本)です" }, 5, { "東京", "(日", "本)で", "す" } },
  { "Japanese in full-width brackets", { "東京「日本」です" }, 6, { "東京", "「日", "本」で", "す" } },
  { "nested brackets", { "東京『「日本" }, 7, { "東京", "『「日", "本" } },
  { "a word before a full-width mark", { "see word、日本" }, 8, { "see", "word、日", "本" } },
  { "a mark after a space next to Japanese", { "東京 日本 , a" }, 9, { "東京 日", "本 , a" } },
  { "an opening bracket before a space and Japanese", { "a b ( 日本" }, 5, { "a b", "( 日", "本" } },
  { "marks between words with spaces", { "ab , cd ( ef" }, 4, { "ab ,", "cd (", "ef" } },
  { "a mark with a variation selector", { "日本語。\239\184\128" }, 6, { "日本", "語。\239\184\128" } },
  { "a long word after a mark", { "参照:https://example.com" }, 14, { "参", "照:https://exa", "mple.com" } },
  { "a long word after a bracket", { "詳細（https://example" }, 14, { "詳細", "（https://exam", "ple" } },
  { "a mark after a space with no other place", { "日 .NET" }, 5, { "日", ".NET" } },
  { "marks only", { "、。、。、" }, 4, { "、。", "、。", "、" } },
  { "marks with no other place to break", { "日、、、、" }, 4, { "日、", "、、", "、" } },
  { "opening brackets only", { "「「「日" }, 4, { "「「", "「日" } },
  { "marks at a width of 1", { "日、(本)" }, 1, { "日", "、", "(", "本", ")" } },
  { "marks at a width of 2", { "日、「本」" }, 2, { "日", "、", "「", "本", "」" } },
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

T["wrap() strands a mark only when a line has no other place to break"] = function()
  local closing = ", . ; : ! ? ) ] } 、 。 ， ． ！ ？ ： ； ） ］ ｝ 」 』 】 〕 〉 》"
  local opening = "( [ { （ ［ ｛ 「 『 【 〔 〈 《"
  local closes, opens, text = {}, {}, ""
  for mark in closing:gmatch("%S+") do
    closes[mark] = true
    text = text .. "日本" .. mark .. "語"
  end
  for mark in opening:gmatch("%S+") do
    opens[mark] = true
    text = text .. "日" .. mark .. "本語" .. mark .. mark .. "日"
  end
  local function strands(before, after)
    return closes[after] or opens[before] or false
  end
  for width = 1, 40 do
    local lines = Text.wrap({ text }, width, measure)
    eq(table.concat(lines), text)
    for index = 2, #lines do
      local before = measure.chars(lines[index - 1])
      if strands(before[#before], measure.chars(lines[index])[1]) then
        for at = 2, #before do
          eq({ width, lines[index - 1], strands(before[at - 1], before[at]) }, { width, lines[index - 1], true })
        end
      end
      -- Every line from 8 cells on has another place in this text.
      eq({ width, width >= 8 and strands(before[#before], measure.chars(lines[index])[1]) }, { width, false })
    end
  end
end

T["unwrapped() gives the text from a line on, with the spaces it had"] = function()
  local text = " ab  日本語」。 テ キ"
  local lines = Text.wrap({ text }, 7, measure)
  eq(lines, { "ab  日", "本", "語」。", "テ キ" })
  eq(Text.unwrapped(text, lines, 1), "ab  日本語」。 テ キ")
  eq(Text.unwrapped(text, lines, 2), "本語」。 テ キ")
  eq(Text.unwrapped(text, lines, 3), "語」。 テ キ")
  eq(Text.unwrapped(text, lines, 4), "テ キ")
end

T["wrap() takes a long text in one pass"] = function()
  local start = vim.uv.hrtime()
  for _, piece in ipairs({ "a", "a ", " ", "日", "a日", "\226\128\139" }) do
    Text.wrap({ piece:rep(50000) .. "end" }, 40, measure)
  end
  -- Well under a second; reading the text again for each line needs much longer.
  eq((vim.uv.hrtime() - start) / 1e6 < 5000, true)
end

T["wrap() takes a long run of marks in one pass"] = function()
  local start = vim.uv.hrtime()
  for _, piece in ipairs({ "、", "日," }) do
    -- Short lines, and long ones where the only place that strands no mark is at the start of the text.
    for _, width in ipairs({ 40, 20000 }) do
      Text.wrap({ "日日" .. piece:rep(20000) }, width, measure)
    end
  end
  -- About half a second; going back to the start of the run for each line needs much longer.
  eq((vim.uv.hrtime() - start) / 1e6 < 5000, true)
end

return T
