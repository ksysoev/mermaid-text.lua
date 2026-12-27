-- The support matrix (docs/support.md): every diagram type of Mermaid v13 has a row, and the rows marked as
-- drawn are the types render() draws (lua/mermaid_text/init.lua).

local MiniTest = require("mini.test")

local mermaid = require("mermaid_text")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

---@return { name: string, keywords: string[], drawn: string, shape: string }[]
local function rows()
  local found = {}
  for line in io.lines("docs/support.md") do
    local name, keywords, drawn, shape = line:match("^| %[([^%]]+)%]%b() | (.-) | (.-) | (.-) |$")
    if name then
      local words = {}
      for word in keywords:gmatch("`([^`]+)`") do
        words[#words + 1] = word
      end
      found[#found + 1] = { name = name, keywords = words, drawn = drawn, shape = shape }
    end
  end
  return found
end

T["lists the 34 types of Mermaid v13, JSON and YAML as two, each with a keyword and a shape"] = function()
  local names = {}
  for _, row in ipairs(rows()) do
    names[row.name] = true
    eq({ row.name, #row.keywords > 0, row.shape ~= "" }, { row.name, true, true })
  end
  eq(#rows(), 35)
  eq(vim.tbl_count(names), 35)
end

-- `words` in order, without the `-beta` form of one of them: every type reads that without declaring it.
local function declared(words)
  local bare = vim.tbl_filter(function(word)
    local base = word:match("^(.*)%-beta$")
    return not base or not vim.tbl_contains(words, base)
  end, words)
  table.sort(bare)
  return table.concat(bare, " ")
end

T["marks the types that are drawn, with their keywords"] = function()
  local marked, drawn = {}, {}
  for _, row in ipairs(rows()) do
    eq({ row.name, row.drawn == "yes" or row.drawn == "no" }, { row.name, true })
    if row.drawn == "yes" then
      marked[#marked + 1] = declared(row.keywords)
    end
  end
  for _, kind in ipairs(mermaid.TYPES) do
    drawn[#drawn + 1] = declared(kind.keywords)
  end
  table.sort(marked)
  table.sort(drawn)
  eq(marked, drawn)
end

T["gives keywords that render() does not know as unsupported"] = function()
  for _, row in ipairs(rows()) do
    if row.drawn == "no" then
      for _, word in ipairs(row.keywords) do
        local diagram, err = mermaid.render(word)
        eq({ word, diagram, err and err.kind }, { word, nil, "unsupported" })
      end
    end
  end
end

return T
