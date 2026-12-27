-- The examples of https://mermaid.js.org/syntax/usecase.html (MIT) that this package does not draw, for
-- tests/test_docs.lua, each cut to what stops it. The ones it draws are in tests/diagram_samples.lua. The numbers are
-- those of the page of Mermaid 13.

---@type mermaid_text.test.Unsupported[]
local unsupported = {
  { "6", { "usecase", 'actor Reviewer("`*Reviewer*`")' }, "line 2: markdown strings are not supported yet" },
  {
    "14",
    { "usecase", 'note for Login "`Requires an **active session**`"' },
    "line 2: markdown strings are not supported yet",
  },
  {
    "15",
    { "usecase", 'Inspect("Inspect payload")', "json Payload@{", '  "2": "second in source"', "}:::data" },
    "line 3: json tables are not supported yet",
  },
  { "16", { "usecase", 'json Session@{ "active": true }:::data' }, "line 2: json tables are not supported yet" },
  -- Also the note with a markdown string.
  {
    "21",
    { "usecase", "json OrderData@{", '  "status": "pending",', '  "total": 29.95', "}:::data" },
    "line 2: json tables are not supported yet",
  },
  -- Over two lines: the way to break a label here is `<br>`.
  {
    "22",
    { "usecase", "actor Customer", 'Reset("`Reset', 'password`")' },
    "line 3: markdown strings are not supported yet",
  },
}

return unsupported
