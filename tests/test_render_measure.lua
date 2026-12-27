-- The measure of render() (lua/mermaid_text/init.lua): the default one, the one a host passes, and the
-- mistakes in it. What the default measures is in tests/test_measure.lua.

local MiniTest = require("mini.test")

local measure = require("mermaid_text.measure")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set({ hooks = { pre_case = mermaid.reset } })

-- Draw `source` with no options: its rows.
local function draw(source)
  local diagram, err = mermaid.render(source)
  return assert(diagram, err and err.message).lines
end

T["the default measure"] = MiniTest.new_set()

T["the default measure"]["lines up boxes of ASCII labels"] = function()
  eq(draw("graph TD\nA[Read a file] --> B[Ok]"), {
    "┌─────────────┐",
    "│ Read a file │",
    "└──────┬──────┘",
    "       │",
    "       ▼",
    "     ┌────┐",
    "     │ Ok │",
    "     └────┘",
  })
end

T["the default measure"]["lines up boxes of CJK labels"] = function()
  eq(draw("graph TD\nA[日本語] -->|はい| B[Ok]"), {
    "┌────────┐",
    "│ 日本語 │",
    "└───┬────┘",
    "    │",
    "    │",
    "   はい",
    "    │",
    "    ▼",
    "  ┌────┐",
    "  │ Ok │",
    "  └────┘",
  })
end

T["the default measure"]["lines up boxes of emoji labels, joined ones too"] = function()
  eq(draw("graph LR\nA[Ship 🚀] --> B[👩‍💻 ❤️ 👍🏽]"), {
    "┌─────────┐   ┌──────────┐",
    "│ Ship 🚀 ├──►│ 👩‍💻 ❤️ 👍🏽 │",
    "└─────────┘   └──────────┘",
  })
end

T["the default measure"]["lines up a sequence diagram"] = function()
  eq(draw("sequenceDiagram\nparticipant A as 日本\nA->>B: 👩‍💻 はい\nNote over B: ❤️ ok"), {
    "┌──────┐   ┌───┐",
    "│ 日本 │   │ B │",
    "└──┬───┘   └─┬─┘",
    "   │         │",
    "   │ 👩‍💻 はい │",
    "   │────────►│",
    "   │         │",
    "   │     ┌───┴───┐",
    "   │     │ ❤️ ok │",
    "   │     └───┬───┘",
    "   │         │",
  })
end

T["the default measure"]["makes the rows of a box equally wide"] = function()
  for _, label in ipairs({
    "plain",
    "日本語",
    "한국어",
    "ｱｲｳ",
    "🚀",
    "👩‍💻",
    "👍🏽",
    "❤️",
    "🇯🇵",
    "e\204\129",
  }) do
    local widths = vim.tbl_map(measure.width, draw(("graph TD\nA[%s]"):format(label)))
    local width = measure.width(label) + 4
    eq({ label, widths }, { label, { width, width, width } })
  end
end

T["the default measure"]["is used for options without one"] = function()
  local source = "graph TD\nA[👩‍💻]"
  eq(assert(mermaid.render(source, {})).lines, draw(source))
end

T["the default measure"]["keeps a combining mark that starts a label"] = function()
  local mark = "\204\129"
  eq(draw("graph TD\nA[" .. mark .. "x]"), { "┌───┐", "│ " .. mark .. "x │", "└───┘" })
end

T["the default measure"]["draws the largest text it accepts without a long pause"] = function()
  local lines = { "sequenceDiagram" }
  local line = ("日本語"):rep(110)
  for _ = 1, 190 do
    lines[#lines + 1] = "A->>B: " .. table.concat({ line, line, line, line }, "<br>")
  end
  local start = vim.uv.hrtime()
  eq(#draw(table.concat(lines, "\n")), 955)
  -- Some hundred milliseconds on a developer's machine; the bound leaves room for a slow CI runner.
  eq((vim.uv.hrtime() - start) / 1e6 < 5000, true)
end

T["opts.measure"] = MiniTest.new_set()

-- A measure that gives the letters a, b, h and i two cells, and anything else one.
local wide_letters = {
  chars = measure.chars,
  width = function(text)
    return #text:gsub("[\128-\191]", "") + select(2, text:gsub("[abhi]", ""))
  end,
}

-- The drawings of each source by the default measure and by `wide_letters`.
local DRAWINGS = {
  {
    "graph TD\nA[ab]",
    { "┌────┐", "│ ab │", "└────┘" },
    { "┌──────┐", "│ ab │", "└──────┘" },
  },
  {
    "sequenceDiagram\nA->>B: hi",
    {
      "┌───┐  ┌───┐",
      "│ A │  │ B │",
      "└─┬─┘  └─┬─┘",
      "  │      │",
      "  │  hi  │",
      "  │─────►│",
      "  │      │",
    },
    {
      "┌───┐  ┌───┐",
      "│ A │  │ B │",
      "└─┬─┘  └─┬─┘",
      "  │      │",
      "  │ hi │",
      "  │─────►│",
      "  │      │",
    },
  },
}

for _, case in ipairs(DRAWINGS) do
  local source, default, wide = case[1], case[2], case[3]
  T["opts.measure"]["is the one of its call only: " .. source:match("^%a+")] = function()
    -- The same text each time: a remembered drawing of the other measure must not come back.
    for _ = 1, 2 do
      eq(draw(source), default)
      eq(assert(mermaid.render(source, { measure = wide_letters })).lines, wide)
    end
    eq(mermaid.stats(), { hits = 0, misses = 4 })
  end
end

T["opts.measure"]["keeps a diagram for the same functions, in another table too"] = function()
  local source = "graph TD\nA[ab]"
  local first = mermaid.render(source, { measure = wide_letters })
  local again = mermaid.render(source, { measure = { chars = wide_letters.chars, width = wide_letters.width } })
  eq(rawequal(again, first), true)
  eq(mermaid.stats(), { hits = 1, misses = 1 })
end

T["opts.measure"]["draws nothing when box characters take two cells"] = function()
  local double = {
    chars = measure.chars,
    width = function(text)
      return 2 * measure.width(text)
    end,
  }
  for _, source in ipairs({ "graph TD\nA", "sequenceDiagram\nA->>B: x" }) do
    -- Drawn before with another measure: the refusal is not from the text alone.
    draw(source)
    eq({ mermaid.render(source, { measure = double }) }, {
      nil,
      { kind = "glyph_width", message = "needs single-width box characters" },
    })
    draw(source)
  end
end

T["opts.measure"]["cuts the source an error quotes, by its characters"] = function()
  local marked = "e" .. "\204\129"
  for _, header in ipairs({ "graph TD", "sequenceDiagram" }) do
    local source = header .. "\n? " .. marked:rep(30)
    -- `?`, the space and 18 letters, each with its mark.
    local reason = ('line 2: cannot parse "? %s…"'):format(marked:rep(18))
    eq({ mermaid.render(source) }, { nil, { kind = "syntax", message = reason } })
    eq({ mermaid.render(source, { measure = neovim }) }, { nil, { kind = "syntax", message = reason } })
    -- By bytes: a host's own characters.
    local bytes = {
      chars = function(text)
        return vim.split(text, "")
      end,
      width = measure.width,
    }
    eq({ mermaid.render(header .. "\n? " .. ("é"):rep(30), { measure = bytes }) }, {
      nil,
      { kind = "syntax", message = ('line 2: cannot parse "? %s…"'):format(("é"):rep(9)) },
    })
  end
end

T["opts.measure"]["that throws gives an internal error with what it threw"] = function()
  local broken = {
    chars = measure.chars,
    width = function(text)
      assert(text ~= "foo", "made to fail")
      return measure.width(text)
    end,
  }
  local diagram, err = mermaid.render("graph TD\nfoo", { measure = broken })
  assert(err, "no error")
  eq({ diagram, err.kind }, { nil, "internal" })
  eq(err.detail:match("made to fail") ~= nil, true)
end

T["opts.measure"]["without both functions is an error of the caller"] = function()
  local cases = {
    { { width = measure.width }, "opts.measure.chars must be a function" },
    { { chars = measure.chars }, "opts.measure.width must be a function" },
    { { chars = measure.chars, width = 1 }, "opts.measure.width must be a function" },
    { {}, "opts.measure.chars must be a function" },
    { "neovim", "opts.measure must be a table with the functions chars and width" },
    { false, "opts.measure must be a table with the functions chars and width" },
  }
  for _, case in ipairs(cases) do
    -- For a bad diagram too, and where the call is: in this file.
    for _, source in ipairs({ "graph TD\nA", "nonsense" }) do
      local ok, err = pcall(function()
        local diagram = mermaid.render(source, { measure = case[1] })
        return diagram
      end)
      eq(ok, false)
      eq(tostring(err):match("^.*test_render_measure%.lua:%d+: mermaid_text: (.*)$"), case[2])
    end
  end
end

return T
