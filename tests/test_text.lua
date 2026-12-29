-- Where a comment and a directive end: Text.after_comment() and Text.after_directive() (lua/mermaid_text/text.lua),
-- which every parser that skips them in a text uses.

local MiniTest = require("mini.test")

local Text = require("mermaid_text.text")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- Each case: name, text, position, the position after the directive, the position after the comment.
---@type { [1]: string, [2]: string, [3]: integer, [4]: integer|nil, [5]: integer|nil }[]
local CASES = {
  { "a closed directive", "%%{a}%% b\nc", 1, 8, 8 },
  { "a directive after other text", "a %%{b}%% c", 3, 10, 10 },
  { "a directive over several lines", "%%{a\nb\n}%%c\nd", 1, 11, 11 },
  { "an empty directive", "%%{}%%", 1, 7, 7 },
  { "a directive with braces and percent signs", "%%{a}%b%%c}d}%%e", 1, 16, 16 },
  { "a directive and a brace that share their percent signs", "%%{a}%%{b}%%", 1, 8, 8 },
  { "a directive and a brace after one more percent sign", "%%{a}%%%{b}%%", 1, 8, 8 },
  { "a directive right after another", "%%{a}%%%%{b}%%", 8, 15, 15 },
  { "a directive that another starts in", "%%{a %%{b}%%\nc", 1, nil, 13 },
  { "a directive that another starts in on a later line", "%%{a\n%%{b}%%", 1, nil, 5 },
  { "a directive that nothing closes", "%%{a\nb", 1, nil, 5 },
  { "a directive that nothing closes on the last line", "%%{a", 1, nil, 5 },
  { "a comment", "%% a }%%\nb", 1, nil, 9 },
  { "a comment on the last line", "a %% b", 3, nil, 7 },
  { "an empty comment", "%%\na", 1, nil, 3 },
  { "a comment with a directive", "%% %%{a\n}%%", 1, nil, 8 },
  { "one percent sign", "%{a}%%", 1, nil, nil },
  { "no percent sign", "a %%{b}%%", 1, nil, nil },
  { "a line break", "%%\n%%{a}%%", 3, nil, nil },
  { "the end of the text", "%%{a}%%", 8, nil, nil },
  { "a position past the end", "%%{a}%%", 20, nil, nil },
  { "an empty text", "", 1, nil, nil },
}

T["the position after"] = MiniTest.new_set()

for _, case in ipairs(CASES) do
  local name, text, pos, directive, comment = case[1], case[2], case[3], case[4], case[5]
  T["the position after"][name] = function()
    eq({ directive = Text.after_directive(text, pos) }, { directive = directive })
    eq({ comment = Text.after_comment(text, pos) }, { comment = comment })
  end
end

return T
