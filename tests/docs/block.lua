-- The examples of https://mermaid.js.org/syntax/block.html (MIT) that this package does not draw yet, for
-- tests/test_docs.lua, as they are on the page. The ones it draws are in tests/diagram_samples.lua. The numbers are
-- those of the page of Mermaid 13. Example 28 is in neither: `A - B`, a mistake the page explains, which is an error
-- of the kind `syntax` (tests/test_block.lua).

local SHAPE = "line 2: block shapes of this kind are not supported yet"

---@type mermaid_text.test.Unsupported[]
local unsupported = {
  -- A flag.
  { "13", { "block", '  id1>"This is the text in the box"]' }, SHAPE },
  -- Parallelograms and trapezoids.
  {
    "16",
    {
      "block",
      '  id1[/"This is the text in the box"/]',
      '  id2[\\"This is the text in the box"\\]',
      '  A[/"Christmas"\\]',
      '  B[\\"Go shopping"/]',
    },
    SHAPE,
  },
  -- A double circle.
  { "17", { "block", '    id1((("This is the text in the circle")))' }, SHAPE },
}

return unsupported
