-- What the chart types share: the bars of the canvas (`Canvas:meter()` of lua/mermaid_text/canvas.lua), and the numbers and
-- the legend of lua/mermaid_text/chart.lua.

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

T["a legend"]["has the series and the marks it is given"] = function()
  local drawn = canvas.new(neovim)
  chart.draw_legend(drawn, 0, 0, chart.legend({ "a", "b" }, 80, neovim, { 4, "milestone" }))
  eq(drawn:lines(drawn:chunks()), { "░ a   ◆ b" })
end

T["a legend"]["is drawn where it is told, its names as text"] = function()
  local drawn = canvas.new(neovim)
  chart.draw_legend(drawn, 1, 1, chart.legend({ "a", "b" }, 80, neovim))
  eq(drawn:chunks(), {
    {},
    { { " " }, { "█", "node" }, { " " }, { "a", "text" }, { "   " }, { "▓", "node" }, { " " }, { "b", "text" } },
  })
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
