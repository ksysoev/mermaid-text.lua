-- The examples of https://mermaid.js.org/syntax/flowchart.html (MIT) that this package does not draw yet, for
-- tests/test_docs.lua, each cut to what stops it. The ones it draws are in tests/diagram_samples.lua. The numbers
-- are those of the page of Mermaid 11: the page has changed since.

---@type mermaid_text.test.Unsupported[]
local unsupported = {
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
    "99, 100",
    { "flowchart LR", "    subgraph TOP", "        direction TB", "        top1[top] --> top2[bottom]", "    end" },
    "line 3: direction statements are not supported yet",
  },
  { "101", { "flowchart LR", "    one@{ view: collapsed }" }, "line 2: node shapes are not supported yet" },
}

return unsupported
