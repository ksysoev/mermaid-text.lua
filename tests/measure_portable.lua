-- Check lua/mermaid_text/measure.lua on a plain Lua, without Neovim or a test framework:
--
--   lua tests/measure_portable.lua      (from the repository root; Lua 5.1, LuaJIT or Lua 5.4)
--
-- It measures the samples of tests/measure_samples.lua, prints the ones that fail and then exits with 1.
-- tests/test_measure.lua measures the same samples in Neovim, so passing here means the same results.

package.path = "./lua/?.lua;./?.lua;" .. package.path

local measure = require("mermaid_text.measure")
local samples = require("tests.measure_samples")

---@param chars string[]
---@return string
local function show(chars)
  local quoted = {}
  for index, char in ipairs(chars) do
    quoted[index] = ("%q"):format(char)
  end
  return "{ " .. table.concat(quoted, ", ") .. " }"
end

local failed = 0
for _, sample in ipairs(samples) do
  local text = table.concat(sample.chars)
  local chars, width = measure.chars(text), measure.width(text)
  if show(chars) ~= show(sample.chars) or width ~= sample.width then
    failed = failed + 1
    print(("FAIL %s\n  expected %s, %d cells"):format(sample.name, show(sample.chars), sample.width))
    print(("  got      %s, %d cells"):format(show(chars), width))
  end
end

print(("%s: %d samples, %d failed"):format(jit and jit.version or _VERSION, #samples, failed))
os.exit(failed == 0 and 0 or 1)
