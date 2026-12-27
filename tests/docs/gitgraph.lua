-- The examples of https://mermaid.js.org/syntax/gitgraph.html (MIT) that this package does not draw yet, for
-- tests/test_docs.lua. The page of Mermaid 13 has 35. The others are in tests/diagram_samples.lua, but for those that
-- repeat the graph of another one with other colors or another layout of the ids: 13 (as 12), 22 (as 21), 23, 24, 26 and 27
-- (as 11), 29 and 31 to 35 (as 28).

---@type mermaid_text.test.Unsupported[]
local unsupported = {
  {
    "15",
    {
      "---",
      "config:",
      "  logLevel: 'debug'",
      "  theme: 'base'",
      "  gitGraph:",
      "    showBranches: true",
      "    showCommitLabel: true",
      "    mainBranchName: 'MetroLine1'",
      "---",
      "      gitGraph",
      '        commit id:"NewYork"',
      '        commit id:"Dallas"',
      "        branch MetroLine2",
      '        commit id:"LosAngeles"',
      '        commit id:"Chicago"',
      '        commit id:"Houston"',
      "        branch MetroLine3",
      '        commit id:"Phoenix"',
      '        commit type: HIGHLIGHT id:"Denver"',
      '        commit id:"Boston"',
      "        checkout MetroLine1",
      '        commit id:"Atlanta"',
      "        merge MetroLine3",
      '        commit id:"Miami"',
      '        commit id:"Washington"',
      '        merge MetroLine2 tag:"MY JUNCTION"',
      '        commit id:"Boston"',
      '        commit id:"Detroit"',
      '        commit type:REVERSE id:"SanFrancisco"',
    },
    "line 21: other names of the main branch (`mainBranchName`) are not supported yet",
  },
}

return unsupported
