-- The Lua examples of README.md, read and run as they are written there, in plain Lua: for tests/test_readme.lua,
-- which runs them in Neovim, and tests/readme_portable.lua, which runs them on any Lua. Not a spec itself.

local M = {}

---A `lua` block of the README.
---@class tests.ReadmeExample
---@field name string where it is
---@field code string
---@field output string|nil the `text` block that follows it: what it prints
---@field neovim boolean whether it uses `vim`

---The examples, and apart from them the `lua` blocks that are a table, such as a plugin spec. No Lua program starts
---with a `{`, so those cannot run.
---@return tests.ReadmeExample[] examples
---@return tests.ReadmeExample[] tables
function M.read()
  ---@type tests.ReadmeExample[], tests.ReadmeExample[]
  local examples, tables = {}, {}
  local info, first, body
  local lnum = 0
  for line in io.lines("README.md") do
    lnum = lnum + 1
    if not info then
      info = line:match("^```(%w*)$")
      first, body = lnum, {}
    elseif line == "```" then
      local text = table.concat(body, "\n")
      local last = examples[#examples]
      if info == "lua" then
        local list = text:find("^%s*{") and tables or examples
        list[#list + 1] = {
          name = "README.md:" .. first,
          code = text,
          neovim = text:find("vim.", 1, true) ~= nil,
        }
      elseif info == "text" and last and not last.output then
        last.output = text
      end
      info = nil
    else
      body[#body + 1] = line
    end
  end
  return examples, tables
end

---What the example prints. An error in it is thrown.
---@param example tests.ReadmeExample
---@return string
function M.run(example)
  local printed = {}
  local function capture(...)
    local values = {}
    for index = 1, select("#", ...) do
      values[index] = tostring((select(index, ...)))
    end
    printed[#printed + 1] = table.concat(values, "\t")
  end
  -- Its own `print`, on its first line. load() takes a function on every Lua, a string not on Lua 5.1.
  local pieces = { "local print = ... ", example.code }
  local index = 0
  local chunk = assert(load(function()
    index = index + 1
    return pieces[index]
  end, "=" .. example.name))
  chunk(capture)
  return table.concat(printed, "\n")
end

return M
