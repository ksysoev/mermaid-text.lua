-- The README's Lua examples, run in Neovim as they are written: each prints what the README says.
-- tests/readme_portable.lua runs the ones that do not need Neovim on a plain Lua.

local MiniTest = require("mini.test")

local readme = require("tests.readme_examples")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local examples = readme.read()

T["has an example for plain Lua and one for Neovim"] = function()
  local found = {}
  for _, example in ipairs(examples) do
    found[example.neovim and "neovim" or "plain"] = true
  end
  eq(found, { neovim = true, plain = true })
end

for _, example in ipairs(examples) do
  T["runs " .. example.name] = function()
    eq(readme.run(example), example.output)
  end
end

return T
