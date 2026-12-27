-- The examples of https://mermaid.js.org/syntax/entityRelationshipDiagram.html (MIT) that this package does not draw
-- yet, for tests/test_docs.lua, each cut to what stops it. The page of Mermaid 13 has 23; the ones it draws are in
-- tests/diagram_samples.lua. The page's fragments, which are no diagrams of their own, are in tests/test_er.lua.

local SUBGRAPHS = "line 2: subgraphs are not supported yet"

---@type mermaid_text.test.Unsupported[]
local unsupported = {
  { "13, 14", { "erDiagram", "    subgraph title1", "        CUSTOMER", "    end" }, SUBGRAPHS },
  { "15", { "erDiagram", '    subgraph "Customer Domain"', "        CUSTOMER", "    end" }, SUBGRAPHS },
  { "16", { "erDiagram", "    subgraph id1 [title 1]", "        CUSTOMER", "    end" }, SUBGRAPHS },
  {
    "17",
    {
      "erDiagram",
      "    subgraph title1",
      "        A1 ||--|| A2 : links",
      "    end",
      "",
      "    title1 ||--|| title2 : links",
    },
    SUBGRAPHS,
  },
  {
    "18",
    { "erDiagram", "    direction LR", "    subgraph TOP", "        direction TB", "    end" },
    "line 3: subgraphs are not supported yet",
  },
}

return unsupported
