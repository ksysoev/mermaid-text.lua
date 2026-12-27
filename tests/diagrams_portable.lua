-- Draw the diagrams of tests/diagram_samples.lua on a plain Lua, without Neovim or a test framework:
--
--   lua tests/diagrams_portable.lua     (from the repository root; Lua 5.1, LuaJIT or Lua 5.4)
--
-- It prints the difference of each drawing that is not the expected one, and then exits with 1.
-- tests/test_diagrams.lua draws the same diagrams in Neovim.

-- Interpreted like the modules that draw: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

package.path = "./lua/?.lua;./lua/?/init.lua;./?.lua;" .. package.path

-- Lua's own library is all there is: any other global, read or set, is an error. `jit` is asked for: it is
-- nil on a plain Lua.
-- selene: allow(global_usage)
setmetatable(_G, {
  __index = function(_, name)
    if name ~= "jit" then
      error("not in plain Lua: " .. tostring(name), 2)
    end
  end,
  __newindex = function(_, name)
    error("sets a global: " .. tostring(name), 2)
  end,
})

local mermaid = require("mermaid_text")
local samples = require("tests.diagram_samples")
local util = require("mermaid_text.util")

---The lines of `expected` and `got` in one list: those of both after two spaces, those only in `expected`
---after "- ", those only in `got` after "+ ".
---@param expected string[]
---@param got string[]
---@return string[]
local function diff(expected, got)
  -- common[i][j]: the most lines that expected[i..] and got[j..] have in common, in order.
  local common = {}
  for i = #expected + 1, 1, -1 do
    common[i] = {}
    for j = #got + 1, 1, -1 do
      if i > #expected or j > #got then
        common[i][j] = 0
      elseif expected[i] == got[j] then
        common[i][j] = common[i + 1][j + 1] + 1
      else
        common[i][j] = math.max(common[i + 1][j], common[i][j + 1])
      end
    end
  end
  local lines = {}
  local i, j = 1, 1
  while i <= #expected or j <= #got do
    if i <= #expected and j <= #got and expected[i] == got[j] then
      lines[#lines + 1] = "  " .. expected[i]
      i, j = i + 1, j + 1
    elseif j > #got or (i <= #expected and common[i + 1][j] >= common[i][j + 1]) then
      lines[#lines + 1] = "- " .. expected[i]
      i = i + 1
    else
      lines[#lines + 1] = "+ " .. got[j]
      j = j + 1
    end
  end
  return lines
end

---The source of the README's example: its first Mermaid block.
---@return string
local function readme_example()
  local file = assert(io.open("README.md", "rb"))
  local text = file:read("*a")
  file:close()
  return assert(text:match("\n```mermaid\n(.-)\n```\n"), "README.md has no Mermaid block")
end

local failed = 0
---@param name string
---@param lines string[] what is wrong
local function fail(name, lines)
  failed = failed + 1
  print("FAIL " .. name .. "\n    " .. table.concat(lines, "\n    "))
end

local example, example_drawn = readme_example(), false
for _, sample in ipairs(samples) do
  example_drawn = example_drawn or sample.source == example
  local diagram, err = mermaid.render(sample.source, { width = sample.width })
  if not diagram then
    ---@cast err mermaid_text.Error
    fail(sample.name, { "not drawn: " .. err.message, err.detail })
  elseif table.concat(diagram.lines, "\n") ~= sample.drawing then
    local lines = diff(util.split(sample.drawing, "\n"), diagram.lines)
    table.insert(lines, 1, "(- expected, + drawn)")
    fail(sample.name, lines)
  end
end
if not example_drawn then
  fail("the README's example", { "it is not in tests/diagram_samples.lua" })
end

print(("%s: %d diagrams, %d failed"):format(jit and jit.version or _VERSION, #samples, failed))
os.exit(failed == 0 and 0 or 1)
