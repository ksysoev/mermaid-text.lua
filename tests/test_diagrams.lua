-- The diagrams of tests/diagram_samples.lua in Neovim. tests/diagrams_portable.lua draws the same ones on a
-- plain Lua, against the same expected drawings.

local MiniTest = require("mini.test")

local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local samples = require("tests.diagram_samples")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

T["draws"] = MiniTest.new_set()

for _, sample in ipairs(samples) do
  T["draws"][sample.name] = function()
    local expected = vim.split(sample.drawing, "\n")
    for _, opts in ipairs({ { width = sample.width }, { width = sample.width, measure = neovim } }) do
      local diagram, err = mermaid.render(sample.source, opts)
      eq(err, nil)
      eq(assert(diagram).lines, expected)
    end
  end
end

return T
