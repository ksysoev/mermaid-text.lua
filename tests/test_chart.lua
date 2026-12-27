-- What the chart types share: the bars and points of the canvas (`Canvas:meter()` of lua/mermaid_text/canvas.lua), and the
-- numbers, the ticks and the legend of lua/mermaid_text/chart.lua.

local MiniTest = require("mini.test")

local canvas = require("mermaid_text.canvas")
local chart = require("mermaid_text.chart")
local neovim = require("tests.neovim_measure")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- The row of a bar alone.
local function bar(length, series)
  local drawn = canvas.new(neovim)
  drawn:meter(0, 0, length, series)
  return drawn:lines(drawn:chunks())[1] or ""
end

-- Neovim's measure, but for `glyph`, which takes two cells.
local function widened(glyph)
  return {
    chars = neovim.chars,
    width = function(text)
      return neovim.width(text) + select(2, text:gsub(glyph, ""))
    end,
  }
end

T["a bar"] = MiniTest.new_set()

T["a bar"]["is exact to an eighth of a cell"] = function()
  for eighths, last in ipairs({ "▏", "▎", "▍", "▌", "▋", "▊", "▉", "█" }) do
    eq(bar(eighths / 8), last)
    eq(bar(3 + eighths / 8), "███" .. last)
  end
end

T["a bar"]["is rounded to the nearest eighth"] = function()
  eq(bar(2.06), "██")
  eq(bar(2.07), "██▏")
  eq(bar(2.93), "██▉")
  eq(bar(2.94), "███")
end

T["a bar"]["has at least the thinnest block, unless its length is 0"] = function()
  eq(bar(0.0001), "▏")
  eq(bar(0), "")
end

T["a bar"]["has the fill of its series, in the same order again after four"] = function()
  local bars = {}
  for series = 1, 6 do
    bars[series] = bar(3, series)
  end
  eq(bars, { "███", "▓▓▓", "▒▒▒", "░░░", "███", "▓▓▓" })
  eq(bar(2.5, 2), "▓▓▌")
end

T["a bar"]["is a node"] = function()
  local drawn = canvas.new(neovim)
  drawn:meter(1, 0, 1.5, 3)
  eq(drawn:chunks(), { { { " " }, { "▒▌", "node" } } })
end

T["a bar"]["does not fit when one of its glyphs is not one cell wide"] = function()
  -- { glyph, length, series, whether it fits }
  for _, case in ipairs({
    { "█", 2, 1, false },
    { "█", 0.5, 1, true },
    { "▌", 0.5, 1, false },
    { "▌", 2.5, 1, false },
    { "▌", 2, 1, true },
    { "▓", 2, 2, false },
    { "░", 2, 4, false },
    { "░", 2, 3, true },
  }) do
    local drawn = canvas.new(widened(case[1]))
    drawn:meter(0, 0, case[2], case[3])
    eq({ case, drawn:fits() }, { case, case[4] })
  end
end

T["a legend"] = MiniTest.new_set()

local function legend(names, width)
  local placed = chart.legend(names, width, neovim)
  local drawn = canvas.new(neovim)
  chart.draw_legend(drawn, 0, 0, placed)
  local lines = drawn:lines(drawn:chunks())
  eq({ placed.rows, placed.columns }, { #lines, drawn:width() })
  return lines
end

T["a legend"]["has the fill and the name of each series"] = function()
  eq(legend({ "a", "bc", "d", "e", "f", "g" }, 80), { "█ a   ▓ bc   ▒ d   ░ e   █ f   ▓ g" })
  eq(legend({}, 80), {})
end

T["a legend"]["goes on in another row when it is wider than its room"] = function()
  local names = { "a", "bc", "d", "e", "f", "g" }
  eq(legend(names, 16), { "█ a   ▓ bc   ▒ d", "░ e   █ f   ▓ g" })
  eq(legend(names, 15), { "█ a   ▓ bc", "▒ d   ░ e   █ f", "▓ g" })
end

T["a legend"]["cuts a name that is wider than its room"] = function()
  eq(legend({ "a", "bcdefgh", "名前名前" }, 8), { "█ a", "▓ bcdef…", "▒ 名前…" })
end

T["a legend"]["is drawn where it is told, its names as text"] = function()
  local drawn = canvas.new(neovim)
  chart.draw_legend(drawn, 1, 1, chart.legend({ "a", "b" }, 80, neovim))
  eq(drawn:chunks(), {
    {},
    { { " " }, { "█", "node" }, { " " }, { "a", "text" }, { "   " }, { "▓", "node" }, { " " }, { "b", "text" } },
  })
end

T["a bar in another direction"] = MiniTest.new_set()

-- The cells of a bar from its start on, and how many it says it takes.
local function grown(direction, length)
  local drawn = canvas.new(neovim)
  local cells = drawn:meter(5, 5, length, 1, direction)
  local steps = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 } }
  local found = {}
  for at = 0, 4 do
    found[at + 1] = drawn:get(5 + at * steps[direction][1], 5 + at * steps[direction][2]) or ""
  end
  return table.concat(found), cells
end

T["a bar in another direction"]["is exact to an eighth when it grows up"] = function()
  local glyphs = { "▁", "▂", "▃", "▄", "▅", "▆", "▇", "█" }
  for eighths, glyph in ipairs(glyphs) do
    eq({ grown("up", 2 + eighths / 8) }, { "██" .. glyph, 3 })
  end
  eq({ grown("up", 0) }, { "", 0 })
  eq({ grown("up", 0.001) }, { "▁", 1 })
end

T["a bar in another direction"]["is exact to a quarter when it grows down or to the left"] = function()
  for direction, glyphs in pairs({ down = { "▔", "▀" }, left = { "▕", "▐" } }) do
    eq({ grown(direction, 0.001) }, { glyphs[1], 1 })
    eq({ grown(direction, 1.25) }, { "█" .. glyphs[1], 2 })
    eq({ grown(direction, 1.375) }, { "█" .. glyphs[2], 2 })
    eq({ grown(direction, 1.75) }, { "█" .. glyphs[2], 2 })
    eq({ grown(direction, 1.875) }, { "██", 2 })
    eq({ grown(direction, 2) }, { "██", 2 })
  end
end

T["the ticks of an axis"] = MiniTest.new_set()

T["the ticks of an axis"]["are round numbers in its range"] = function()
  -- { low, high, count, the labels }
  for _, case in ipairs({
    { 4000, 11000, 8, "4000 5000 6000 7000 8000 9000 10000 11000" },
    { 4000, 11000, 4, "4000 6000 8000 10000" },
    { 0, 198.2, 8, "0 50 100 150" },
    { -0.34, 2.4, 6, "0 0.5 1 1.5 2" },
    { 0, 0.3, 3, "0 0.1 0.2 0.3" },
    { -10, 1000, 2, "0 1000" },
    { 0, 1000, 1, "0 1000" },
    { 0.001, 0.0035, 5, "0.001 0.0015 0.002 0.0025 0.003 0.0035" },
    { 0, 4e-7, 4, "0 1e-07 2e-07 3e-07 4e-07" },
    { 3, 9, 1, "" },
    { 1.0000001, 1.0000003, 2, "1.0000001 1.0000002 1.0000003" },
    { 1e15, 1.01e15, 2, "1e+15 1.005e+15 1.01e+15" },
  }) do
    local values, step = chart.ticks(case[1], case[2], case[3])
    local labels = {}
    for index, value in ipairs(values) do
      labels[index] = chart.tick_label(value, step)
    end
    eq(table.concat(labels, " "), case[4])
  end
end

T["the ticks of an axis"]["are few in a range of any size"] = function()
  eq(chart.ticks(1e17, 1e17 + 16, 9), {})
  for _, range in ipairs({ { -1e308, 1e308 }, { 1e17, 1e17 + 16 }, { 1e-300, 2e-300 }, { -1e-300, 1e300 } }) do
    eq(#chart.ticks(range[1], range[2], 8) <= 9, true)
  end
end

T["a number"] = MiniTest.new_set()

T["a number"]["has at most two decimals and no zeros at its end"] = function()
  local shown = {
    [0] = "0",
    [5] = "5",
    [100] = "100",
    [1.5] = "1.5",
    [10.01] = "10.01",
    [42.957] = "42.96",
    [2.999] = "3",
    [-3.25] = "-3.25",
    [123456789012] = "123456789012",
  }
  for value, text in pairs(shown) do
    eq(chart.number(value), text)
  end
  eq(chart.number(2.25, 1):sub(1, 2), "2.")
end

T["a number"]["that is not 0 is not shown as 0"] = function()
  eq(chart.number(0.001), "<0.01")
  eq(chart.number(-0.001), ">-0.01")
  eq(chart.number(0.006), "0.01")
  eq(chart.number(0.004), "<0.01")
end

T["a number"]["that is far smaller than the smallest one shown is less than it"] = function()
  -- The LuaJIT of Neovim 0.12 writes other digits for these.
  for _, value in ipairs({ 5e-324, 1e-300 }) do
    eq(chart.number(value), "<0.01")
    eq(chart.number(-value), ">-0.01")
    eq(chart.percent(value), "<0.1%")
    eq(chart.percent(-value), ">-0.1%")
  end
end

T["a number"]["has as many decimals as asked for"] = function()
  eq(chart.number(0.0000001, 7), "0.0000001")
  eq(chart.number(0.00000006, 7), "0.0000001")
  eq(chart.number(0.00000004, 7), "<0.0000001")
end

T["a number"]["that is very large has an exponent"] = function()
  eq(chart.number(1e15), "1e+15")
  eq(chart.number(-1.236e300), "-1.24e+300")
end

T["a number"]["as a percentage has at most one decimal"] = function()
  eq(chart.percent(386 / 486), "79.4%")
  eq(chart.percent(0.5), "50%")
  eq(chart.percent(1), "100%")
  eq(chart.percent(0.0004), "<0.1%")
end

return T
