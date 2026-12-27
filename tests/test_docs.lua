-- The examples of Mermaid's documentation (https://mermaid.js.org, MIT), for each type of
-- lua/mermaid_text/init.lua. An example that uses only syntax this package draws is in tests/diagram_samples.lua,
-- with its expected drawing and its number on the page, in `docs`: it must be drawn. Any other is in the
-- list tests/docs/<type>.lua, with the reason: it must be `unsupported`, for that reason. For a type in TOTALS,
-- every example of the page must be in one of the two, once. The modules touch no buffer: the cases run in the
-- runner, without a child Neovim.

local MiniTest = require("mini.test")

local agentflow = require("mermaid_text.agentflow")
local c4 = require("mermaid_text.c4")
local architecture_check = require("tests.architecture_check")
local check = require("tests.check")
local class = require("mermaid_text.class")
local er = require("mermaid_text.er")
local flowchart = require("mermaid_text.flowchart")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read
local requirement = require("mermaid_text.requirement")
local samples = require("tests.diagram_samples")
local state = require("mermaid_text.state")
local treeview = require("mermaid_text.treeview")
local usecase = require("mermaid_text.usecase")

local eq = MiniTest.expect.equality

---An example that is not drawn, or several with one reason: their numbers on the page, the lines of one, or
---of what stops it, and the message of the error.
---@alias mermaid_text.test.Unsupported { [1]: string, [2]: string[], [3]: string }

---How many examples the page of a type has, in Mermaid 13. The types that are not here may leave some out.
---@type table<string, integer>
local TOTALS = {
  flowchart = 116,
}

---What is wrong with the numbers of a page's examples, each of which must be there once: nothing when the list is
---empty.
---@param total integer how many examples the page has
---@param entries string[] numbers, ranges and lists of both, such as "14", "23-71" and "5, 106"
---@return string[]
local function numbering_problems(total, entries)
  local problems = {}
  local counts = {}
  for _, entry in ipairs(entries) do
    for part in vim.gsplit(entry, ",", { plain = true }) do
      local number = vim.trim(part)
      local first, last = number:match("^(%d+)%-(%d+)$")
      if not first then
        first = number:match("^%d+$")
        last = first
      end
      first, last = tonumber(first), tonumber(last)
      if not first or not last or first > last then
        problems[#problems + 1] = ("cannot read %q"):format(entry)
      else
        for example = first, last do
          counts[example] = (counts[example] or 0) + 1
        end
      end
    end
  end
  for example = 1, total do
    if not counts[example] then
      problems[#problems + 1] = ("%d is missing"):format(example)
    end
  end
  local numbers = vim.tbl_keys(counts)
  table.sort(numbers)
  for _, example in ipairs(numbers) do
    if example < 1 or example > total then
      problems[#problems + 1] = ("%d is not on the page"):format(example)
    elseif counts[example] > 1 then
      problems[#problems + 1] = ("%d is there %d times"):format(example, counts[example])
    end
  end
  return problems
end

---What else must hold for a drawn example, by type.
---@type table<string, fun(source: string)>
local CHECKS = {
  agentflow = function(source)
    local graph = assert(agentflow.parse(assert(read(source, neovim)).lines, neovim))
    eq(check.problem(graph), nil)
  end,
  c4 = function(source)
    local graph = assert(c4.parse(assert(read(source, neovim)).lines, neovim))
    eq(check.problem(graph), nil)
  end,
  architecture = function(source)
    eq(architecture_check.problem(source), nil)
  end,
  -- The invariants of tests/check.lua.
  flowchart = function(source)
    local graph = assert(flowchart.parse(assert(read(source, neovim)).lines, neovim))
    eq(check.problem(graph), nil)
  end,
  state = function(source)
    local graph = assert(state.parse(assert(read(source, neovim)).lines, neovim))
    eq(check.problem(graph), nil)
  end,
  class = function(source)
    local graph = assert(class.parse(assert(read(source, neovim)).lines, neovim))
    eq(check.problem(graph), nil)
  end,
  er = function(source)
    local graph = assert(er.parse(assert(read(source, neovim)).lines, neovim))
    eq(check.problem(graph), nil)
  end,
  requirement = function(source)
    local graph = assert(requirement.parse(assert(read(source, neovim)).lines, neovim))
    eq(check.problem(graph), nil)
  end,
  -- The drawing, but for its descriptions, is a diagram of the same tree.
  treeview = function(source)
    local tree = assert(treeview.parse(assert(read(source, neovim)).lines, neovim))
    for _, entry in ipairs(tree.entries) do
      entry.description = nil
    end
    local drawing = assert(require("mermaid_text.tree").draw(tree.entries, neovim, 1000)):lines()
    eq(assert(treeview.parse({ "treeView", unpack(drawing) }, neovim)).entries, tree.entries)
  end,
  usecase = function(source)
    local graph = assert(usecase.parse(assert(read(source, neovim)).lines, neovim))
    eq(check.problem(graph), nil)
  end,
  swimlane = function(source)
    local lines = assert(read(source, neovim)).lines
    local graph = assert(flowchart.parse(lines, neovim, nil, { keywords = { "swimlane" }, lanes = true }))
    eq(check.problem(graph), nil)
  end,
}

local T = MiniTest.new_set()

-- render() with Neovim's measure.
local function render(source)
  return mermaid.render(source, { measure = neovim })
end

for _, kind in ipairs(mermaid.TYPES) do
  local name = kind.name
  T[name] = MiniTest.new_set()

  local drawn = 0
  local numbers = {}
  for _, sample in ipairs(samples) do
    if sample.docs and sample.docs.type == name then
      drawn = drawn + 1
      numbers[#numbers + 1] = tostring(sample.docs.example)
      T[name]["draws example " .. sample.docs.example] = function()
        local diagram, err = render(sample.source)
        eq(err, nil)
        eq(diagram ~= nil, true)
        if CHECKS[name] then
          CHECKS[name](sample.source)
        end
      end
    end
  end

  T[name]["has examples that are drawn"] = function()
    eq(drawn > 0, true)
  end

  ---@type mermaid_text.test.Unsupported[]
  local unsupported = require("tests.docs." .. name)
  for _, example in ipairs(unsupported) do
    numbers[#numbers + 1] = example[1]
    T[name]["does not draw example " .. example[1]] = function()
      local diagram, err = render(table.concat(example[2], "\n"))
      eq({ diagram, err }, { nil, { kind = "unsupported", message = example[3] } })
    end
  end

  if TOTALS[name] then
    T[name]["has every example of the page once"] = function()
      eq(numbering_problems(TOTALS[name], numbers), {})
    end
  end
end

T["numbering_problems()"] = MiniTest.new_set({
  parametrize = {
    { { "1", "2-4", "5, 6" }, {} },
    { { "5, 2-4", "6", "1" }, {} },
    { { "1", "3-4", "6" }, { "2 is missing", "5 is missing" } },
    { { "1-6", "2" }, { "2 is there 2 times" } },
    { { "1-4", "3-6" }, { "3 is there 2 times", "4 is there 2 times" } },
    { { "0-7" }, { "0 is not on the page", "7 is not on the page" } },
    { { "1-6", "9, 9" }, { "9 is not on the page" } },
    { { "1-5", "6a" }, { 'cannot read "6a"', "6 is missing" } },
    { { "1-4", "6-5" }, { 'cannot read "6-5"', "5 is missing", "6 is missing" } },
    { { "1-6," }, { 'cannot read "1-6,"' } },
  },
})

T["numbering_problems()"]["finds what is missing, repeated, not on the page or not a number"] = function(
  entries,
  expected
)
  eq(numbering_problems(6, entries), expected)
end

T["samples are of types that are drawn"] = function()
  local names = {}
  for _, kind in ipairs(mermaid.TYPES) do
    names[kind.name] = true
  end
  for _, sample in ipairs(samples) do
    eq({ sample.name, not sample.docs or names[sample.docs.type] }, { sample.name, true })
  end
end

return T
