-- The examples of https://mermaid.js.org/syntax/swimlanes.html (MIT) that this package does not draw, for
-- tests/test_docs.lua, as they are on the page. The ones it draws are in tests/diagram_samples.lua. The numbers are
-- those of the page of Mermaid 13.

---@type mermaid_text.test.Unsupported[]
local unsupported = {
  -- The header alone: there is nothing to draw.
  { "2", { "swimlane" }, "the diagram has no nodes" },
  { "3", { "swimlane LR" }, "the diagram has no nodes" },
}

return unsupported
