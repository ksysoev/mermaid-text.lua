-- The helpers on strings and lists (lua/mermaid_text/util.lua), next to the ones of Neovim they
-- stand in for.

local MiniTest = require("mini.test")

local util = require("mermaid_text.util")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

T["trim()"] = function()
  local cases = {
    { "", "" },
    { " ", "" },
    { " \t\r\n\v\f", "" },
    { "a", "a" },
    { "  a", "a" },
    { "a  ", "a" },
    { "\t a  b\nc \n", "a  b\nc" },
    -- A no-break space is no white space to Lua: Text.trim() takes it.
    { " \194\160a\194\160 ", "\194\160a\194\160" },
  }
  for _, case in ipairs(cases) do
    eq(util.trim(case[1]), case[2])
    eq(util.trim(case[1]), vim.trim(case[1]))
  end
end

T["trim() takes a long blank text at once"] = function()
  local blank = (" "):rep(200000)
  local start = vim.uv.hrtime()
  eq(util.trim(blank), "")
  eq(util.trim(blank .. "a" .. blank), "a")
  -- Under a millisecond; a pattern that takes quadratic time needs many seconds.
  eq((vim.uv.hrtime() - start) / 1e6 < 1000, true)
end

T["split()"] = function()
  local cases = {
    { "", ",", { "" } },
    { "a", ",", { "a" } },
    { "a,b", ",", { "a", "b" } },
    { ",", ",", { "", "" } },
    { ",a,", ",", { "", "a", "" } },
    { "a,,b", ",", { "a", "", "b" } },
    { "\na\n\n", "\n", { "", "a", "", "" } },
    -- The separator is text, not a pattern, and may be longer than a character.
    { "a.b%c", ".", { "a", "b%c" } },
    { "a%%b%", "%%", { "a", "b%" } },
  }
  for _, case in ipairs(cases) do
    eq(util.split(case[1], case[2]), case[3])
    eq(util.split(case[1], case[2]), vim.split(case[1], case[2], { plain = true }))
  end
end

T["starts_with()"] = function()
  local cases = {
    { "", "", true },
    { "a", "", true },
    { "", "%%", false },
    { "%", "%%", false },
    { "%%", "%%", true },
    { "%% a", "%%", true },
    { " %%", "%%", false },
    -- The prefix is text, not a pattern.
    { "abc", "a.", false },
  }
  for _, case in ipairs(cases) do
    eq(util.starts_with(case[1], case[2]), case[3])
    eq(util.starts_with(case[1], case[2]), vim.startswith(case[1], case[2]))
  end
end

T["utf8_char()"] = function()
  -- The first and the last code of each length, and some between them.
  local cases = {
    { 0x20, " " },
    { 0x23, "#" },
    { 0x7F, "\127" },
    { 0x80, "\194\128" },
    { 0xA0, "\194\160" },
    { 0x7FF, "\223\191" },
    { 0x800, "\224\160\128" },
    { 9829, "♥" },
    { 0xFFFF, "\239\191\191" },
    { 0x10000, "\240\144\128\128" },
    { 0x1F600, "😀" },
    { 0x10FFFF, "\244\143\191\191" },
  }
  for _, case in ipairs(cases) do
    eq(util.utf8_char(case[1]), case[2])
  end
end

T["utf8_char() gives what Neovim does for every code"] = function()
  local different = {}
  for code = 1, 0x10FFFF do
    -- Not the surrogates, which are no characters.
    if (code < 0xD800 or code > 0xDFFF) and util.utf8_char(code) ~= vim.fn.nr2char(code, true) then
      different[#different + 1] = code
    end
  end
  eq(different, {})
end

T["contains()"] = function()
  eq(util.contains({}, "a"), false)
  eq(util.contains({ "a", "b" }, "a"), true)
  eq(util.contains({ "a", "b" }, "b"), true)
  eq(util.contains({ "a", "b" }, "c"), false)
  eq(util.contains({ "a" }, ""), false)
  eq(util.contains({ "" }, ""), true)
  -- The first word of a text that has none.
  eq(util.contains({ "a" }, nil), false)
end

T["filter()"] = function()
  local function odd(value)
    return value % 2 == 1
  end
  local list = { 1, 2, 3, 4, 5 }
  eq(util.filter(list, odd), { 1, 3, 5 })
  eq(list, { 1, 2, 3, 4, 5 })
  eq(util.filter({ 2, 4 }, odd), {})
  eq(util.filter({}, odd), {})
end

T["extend()"] = function()
  local list = { 1 }
  local more = { 2, 3 }
  eq(rawequal(util.extend(list, more), list), true)
  eq(list, { 1, 2, 3 })
  eq(more, { 2, 3 })
  eq(util.extend({}, { 1 }), { 1 })
  eq(util.extend({ 1 }, {}), { 1 })
  eq(util.extend({}, {}), {})
end

T["copy()"] = function()
  local item = {}
  local list = { item, 2 }
  local copy = util.copy(list)
  eq(copy, list)
  eq(rawequal(copy, list), false)
  eq(rawequal(copy[1], item), true)
  eq(util.copy({}), {})
end

T["same_list()"] = function()
  local cases = {
    { nil, nil, true },
    { nil, {}, false },
    { {}, nil, false },
    { {}, {}, true },
    { { "a", "b" }, { "a", "b" }, true },
    { { "a", "b" }, { "b", "a" }, false },
    { { "a" }, { "a", "b" }, false },
    { { "a", "b" }, { "a" }, false },
    { { "" }, {}, false },
  }
  for index = 1, #cases do
    local a, b, same = cases[index][1], cases[index][2], cases[index][3]
    eq(util.same_list(a, b), same)
    eq(util.same_list(a, b), vim.deep_equal(a, b))
  end
end

return T
