-- The examples of https://mermaid.js.org/syntax/xyChart.html (MIT) that this package does not draw. The page of Mermaid 13
-- has nine whole diagrams, numbered in its order; the others are in tests/diagram_samples.lua, drawn without their `config`:
-- 5 and 6 have no values on their bars. The blocks with `...` in them are templates of the syntax, which are no diagrams.

---@type mermaid_text.test.Unsupported[]
local unsupported = {
  {
    "7",
    {
      "xychart",
      '    title "Smallest AI models scoring above 60% on MMLU"',
      '    x-axis "Date" ["Apr 2022", "Feb 2023", "Jul 2023", "Sep 2023", "Apr 2024"]',
      '    y-axis "Parameters (B)" 0 --> 600',
      '    line [540 "PaLM", 65 "LLaMA-65B", 34 "Llama 2 34B", 7 "Mistral 7B", 3.8 "Phi-3-mini"]',
    },
    "line 5: labels of points are not supported yet",
  },
  {
    "8",
    {
      "xychart",
      '    title "Quarterly Performance"',
      "    x-axis [Q1, Q2, Q3, Q4]",
      '    y-axis "Revenue ($M)" 0 --> 100',
      '    line [25 "Launch", 45, 72, 90 "Target Hit"]',
    },
    "line 5: labels of points are not supported yet",
  },
}

return unsupported
