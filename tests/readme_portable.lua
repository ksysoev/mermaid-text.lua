-- Run the README's Lua examples on a plain Lua, without Neovim or a test framework:
--
--   lua tests/readme_portable.lua       (from the repository root; Lua 5.1, LuaJIT or Lua 5.4)
--
-- It leaves out the ones that use `vim`, compares what the others print with what the README says, and exits with
-- 1 when one differs or fails. tests/test_readme.lua runs all of them in Neovim.

package.path = "./lua/?.lua;./lua/?/init.lua;./?.lua;" .. package.path

local readme = require("tests.readme_examples")

local ran, failed = 0, 0
for _, example in ipairs(readme.read()) do
  if not example.neovim then
    ran = ran + 1
    local ok, printed = pcall(readme.run, example)
    if not ok or printed ~= example.output then
      failed = failed + 1
      print(("FAIL %s\nexpected:\n%s\ngot:\n%s"):format(example.name, tostring(example.output), tostring(printed)))
    end
  end
end

print(("%s: %d examples of the README, %d failed"):format(jit and jit.version or _VERSION, ran, failed))
os.exit(ran > 0 and failed == 0 and 0 or 1)
