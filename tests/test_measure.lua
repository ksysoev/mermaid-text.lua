-- The default measuring of text (lua/mermaid_text/measure.lua): the samples of tests/measure_samples.lua, and
-- the same samples in Neovim, whose answers differ only where a sample says so.

local MiniTest = require("mini.test")

local measure = require("mermaid_text.measure")
local samples = require("tests.measure_samples")
local unicode = require("mermaid_text.unicode")
local util = require("mermaid_text.util")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

T["measures"] = MiniTest.new_set()
T["agrees with Neovim, or says why not, on"] = MiniTest.new_set()

for _, sample in ipairs(samples) do
  local text = table.concat(sample.chars)

  T["measures"][sample.name] = function()
    eq(measure.chars(text), sample.chars)
    eq(measure.width(text), sample.width)
  end

  T["agrees with Neovim, or says why not, on"][sample.name] = function()
    eq({ vim.o.ambiwidth, vim.o.emoji }, { "single", true })
    local here = { chars = sample.chars, width = sample.width }
    local expected = vim.tbl_extend("force", here, sample.neovim or {})
    expected.reason = nil
    local neovim = { chars = vim.fn.split(text, [[\zs]]), width = vim.api.nvim_strwidth(text) }
    eq(neovim, expected)
    -- A reason stands only next to a difference.
    eq(vim.deep_equal(neovim, here), sample.neovim == nil)
  end
end

T["measures a text with a NUL byte"] = function()
  -- Not a sample: Vimscript's split() takes no NUL.
  eq(measure.chars("a\0é"), { "a", "\0", "é" })
  eq(measure.width("a\0é"), 3)
end

T["box drawing and blocks take one cell each"] = function()
  for code = 0x2500, 0x259F do
    eq({ code, measure.width(util.utf8_char(code)) }, { code, 1 })
  end
end

T["splits any bytes without an error or a loss"] = function()
  -- Bytes that start, continue and break sequences, in every order of three.
  local bytes = { "a", "\1", "\128", "\143", "\159", "\191", "\194", "\204", "\224", "\226", "\237", "\240", "\244" }
  for _, first in ipairs(bytes) do
    for _, second in ipairs(bytes) do
      for _, third in ipairs(bytes) do
        local text = first .. second .. third
        local chars = measure.chars(text)
        local width = 0
        for _, char in ipairs(chars) do
          width = width + measure.width(char)
        end
        eq(table.concat(chars), text)
        eq(measure.width(text), width)
      end
    end
  end
end

T["takes a long text in one pass"] = function()
  -- One character of many code points, and many characters.
  local marks = "e" .. util.utf8_char(0x301):rep(50000)
  local start = vim.uv.hrtime()
  eq(#measure.chars(marks), 1)
  eq(measure.width(("漢"):rep(50000)), 100000)
  -- Well under a second; reading the text again for each character needs minutes.
  eq((vim.uv.hrtime() - start) / 1e6 < 5000, true)
end

T["loads and measures with nothing but Lua's own library"] = function()
  -- Any other global, `vim` too, is an error. `jit` is asked for: it is nil on a plain Lua.
  local env = { math = math, string = string, table = table, ipairs = ipairs, jit = false }
  setmetatable(env, {
    __index = function(_, name)
      error("not in plain Lua: " .. name)
    end,
  })
  local loaded = {}
  env.require = function(name)
    if not loaded[name] then
      local chunk = assert(loadfile("lua/" .. name:gsub("%.", "/") .. ".lua"))
      loaded[name] = setfenv(chunk, env)()
    end
    return loaded[name]
  end
  local plain = env.require("mermaid_text.measure")
  for _, sample in ipairs(samples) do
    local text = table.concat(sample.chars)
    eq(plain.chars(text), sample.chars)
    eq(plain.width(text), sample.width)
  end
end

T["the ranges are in order and apart"] = function()
  for _, name in ipairs({ "wide", "joining", "invisible", "emoji", "tone_bases" }) do
    local last = -1
    for _, range in ipairs(unicode[name]) do
      -- A gap between two ranges: else they would be one.
      eq({ name, range[1], range[1] > last + 1 and range[1] <= range[2] }, { name, range[1], true })
      last = range[2]
    end
  end
end

return T
