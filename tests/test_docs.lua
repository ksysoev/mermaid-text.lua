-- The flowchart examples of Mermaid's documentation (https://mermaid.js.org/syntax/flowchart.html,
-- MIT) that use only syntax this package draws: each must be drawn, not left as its source, and its
-- drawing must hold the invariants of tests/check.lua. The examples are in tests/diagram_samples.lua,
-- with their expected drawings. The modules touch no buffer: the cases run in the runner, without a child
-- Neovim.

local MiniTest = require("mini.test")

local check = require("tests.check")
local flowchart = require("mermaid_text.flowchart")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local samples = require("tests.diagram_samples")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- render() with Neovim's measure.
local function render(source)
  return mermaid.render(source, { measure = neovim })
end

for _, sample in ipairs(samples) do
  if sample.docs_flowchart then
    T["draws example " .. sample.docs_flowchart] = function()
      local diagram, err = render(sample.source)
      eq(err, nil)
      eq(diagram ~= nil, true)
      local graph = assert(flowchart.parse(vim.split(sample.source, "\n"), neovim))
      eq(check.problem(graph), nil)
    end
  end
end

-- Examples of the page this package does not draw yet, written after them, each with its reason: they
-- stay code blocks. { numbers on the page, lines, reason }
local FALLBACKS = {
  {
    "5, 102",
    { "flowchart LR", '    markdown["`This **is** _Markdown_`"]', "    markdown --> other" },
    "line 2: markdown strings are not supported yet",
  },
  { "14", { "flowchart LR", "    id1>This is the text in the box]" }, "line 2: node shapes are not supported yet" },
  { "17", { "flowchart TD", "    id1[/This is the text in the box/]" }, "line 2: node shapes are not supported yet" },
  { "18", { "flowchart TD", "    id1[\\This is the text in the box\\]" }, "line 2: node shapes are not supported yet" },
  { "19", { "flowchart TD", "    A[/Christmas\\]" }, "line 2: node shapes are not supported yet" },
  { "20", { "flowchart TD", "    B[\\Go shopping/]" }, "line 2: node shapes are not supported yet" },
  {
    "21",
    { "flowchart TD", "    id1(((This is the text in the circle)))" },
    "line 2: node shapes are not supported yet",
  },
  { "22", { "flowchart TD", "    id1(-This is the text in the box-)" }, "line 2: node shapes are not supported yet" },
  {
    "23-71",
    { "flowchart RL", '    A@{ shape: manual-file, label: "File Handling"}' },
    "line 2: node shapes are not supported yet",
  },
  { "82", { "flowchart LR", "    A ~~~ B" }, "line 2: invisible links are not supported yet" },
  { "86", { "flowchart LR", "    A e1@--> B" }, "line 2: edge ids are not supported yet" },
  {
    "87",
    { "---", "title: Node", "---", "flowchart LR", "    id" },
    "line 1: front matter is not supported yet",
  },
  {
    "99, 100",
    { "flowchart LR", "    subgraph TOP", "        direction TB", "        top1[top] --> top2[bottom]", "    end" },
    "line 3: direction statements are not supported yet",
  },
  { "101", { "flowchart LR", "    one@{ view: collapsed }" }, "line 2: node shapes are not supported yet" },
  { "123", { "flowchart LR", "    A --> B %% a comment" }, 'line 2: cannot parse "%% a comment"' },
}

for _, example in ipairs(FALLBACKS) do
  T["leaves example " .. example[1] .. " as its source"] = function()
    local diagram, err = render(table.concat(example[2], "\n"))
    eq({ diagram, err and err.message }, { nil, example[3] })
  end
end

return T
