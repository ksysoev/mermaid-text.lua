-- The examples of https://mermaid.js.org/syntax/json.html (MIT) that this package does not draw. The page of Mermaid 13
-- has 3, of JSON and of YAML diagrams: the JSON ones are in tests/diagram_samples.lua.

---@type mermaid_text.test.Unsupported[]
local unsupported = {
  {
    "2",
    {
      "yaml",
      "direction LR",
      "",
      "name: deploy-docs",
      "on:",
      "  push:",
      "    branches:",
      "      - develop",
      "jobs:",
      "  build:",
      "    runs-on: ubuntu-latest",
      "    steps:",
      "      - uses: actions/checkout@v4",
      "      - run: pnpm build",
    },
    '"yaml" is not supported',
  },
}

return unsupported
