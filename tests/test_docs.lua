-- The examples of Mermaid's documentation (https://mermaid.js.org, MIT), for each type of
-- lua/mermaid_text/init.lua. An example that uses only syntax this package draws is in tests/diagram_samples.lua,
-- with its expected drawing and its number on the page, in `docs`: it must be drawn. Any other is in the
-- list tests/docs/<type>.lua, with the reason: it must be `unsupported`, for that reason. The modules touch no
-- buffer: the cases run in the runner, without a child Neovim.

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
  for _, sample in ipairs(samples) do
    if sample.docs and sample.docs.type == name then
      drawn = drawn + 1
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
    T[name]["does not draw example " .. example[1]] = function()
      local diagram, err = render(table.concat(example[2], "\n"))
      eq({ diagram, err }, { nil, { kind = "unsupported", message = example[3] } })
    end
  end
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
