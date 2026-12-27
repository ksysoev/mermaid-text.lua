-- The examples of https://mermaid.js.org/syntax/gantt.html (MIT) that this package does not draw. The others of the page of
-- Mermaid 13 are in tests/diagram_samples.lua; example 8, in compact mode, is drawn with a row for each task. The page's
-- pieces of a chart, without a task, are no diagrams.

---@type mermaid_text.test.Unsupported[]
local unsupported = {
  -- Vertical lines through all rows would be told from bars and ticks by their color only.
  {
    "6",
    {
      "gantt",
      "    dateFormat HH:mm",
      "    axisFormat %H:%M",
      "    Initial vert : vert, v1, 17:30, 2m",
      "    Task A : 3m",
      "    Task B : 8m",
      "    Final vert : vert, v2, 17:58, 4m",
    },
    "line 4: vertical markers (`vert`) are not supported yet",
  },
  -- Numbers of seconds, not dates.
  {
    "10",
    {
      "gantt",
      "    title Git Issues - days since last update",
      "    dateFormat X",
      "    axisFormat %s",
      "    section Issue19062",
      "    71   : 0, 71",
      "    section Issue19401",
      "    36   : 0, 36",
      "    section Issue193",
      "    34   : 0, 34",
      "    section Issue7441",
      "    9    : 0, 9",
      "    section Issue1300",
      "    5    : 0, 5",
    },
    "line 3: the token `X` of `dateFormat` is not supported yet",
  },
  {
    "11",
    {
      "---",
      "# Frontmatter config, YAML comments",
      "title: Ignored if specified in chart",
      "displayMode: compact # gantt specific setting but works at this level too",
      "config:",
      "  # theme: forest",
      "  themeVariables:",
      "    activeTaskBkgColor: CadetBlue # the `active` task (item36)",
      "    activeTaskBorderColor: CadetBlue",
      "    vertLineColor: red # the `vert` markers",
      "  gantt:",
      "    useWidth: 400",
      "    rightPadding: 0",
      "    topAxis: true # false",
      "    numberSectionStyles: 2",
      "---",
      "gantt",
      "    title Timeline - Gantt Sampler",
      "    dateFormat YYYY",
      "    axisFormat %y",
      "    %% this next line doesn't recognise 'decade' or 'year', but will silently ignore",
      "    tickInterval 1decade",
      "",
      "    section Issue19062",
      "    71   :            item71, 1900, 1930",
      "    section Issue19401",
      "    36   : active,    item36, 1913, 1935",
      "    section Issue1300",
      "    94   :            item94, 1910, 1915",
      "    5    :            item5,  1920, 1925",
      "    0    : milestone, item0,  1918, 1s",
      "    9    : vert,              1906, 1s",
      "    64   : vert,              1923, 1s",
    },
    "line 32: vertical markers (`vert`) are not supported yet",
  },
}

return unsupported
