-- The examples of https://mermaid.js.org/syntax/entityRelationshipDiagram.html (MIT) that this package does not draw
-- yet, for tests/test_docs.lua, each cut to what stops it. The page of Mermaid 13 has 23; the ones it draws are in
-- tests/diagram_samples.lua. The page's fragments, which are no diagrams of their own, are in tests/test_er.lua.

---@type mermaid_text.test.Unsupported[]
local unsupported = {
  {
    "18",
    {
      "erDiagram",
      "    direction LR",
      "    subgraph TOP",
      "        direction TB",
      "        I1 ||--|| F1 : links",
      "    end",
      "    A ||--|| TOP : links",
    },
    "line 4: a direction of its own in a subgraph is not supported yet",
  },
}

return unsupported
