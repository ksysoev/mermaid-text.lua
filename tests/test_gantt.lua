-- Gantt charts: what the parser (lua/mermaid_text/gantt.lua) reads, when the tasks start and end
-- (lua/mermaid_text/gantt_schedule.lua, lua/mermaid_text/dates.lua), the texts of the axis (lua/mermaid_text/gantt_axis.lua),
-- and how a chart is laid out (lua/mermaid_text/gantt_layout.lua) in a width. More drawings are in
-- tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local axis = require("mermaid_text.gantt_axis")
local dates = require("mermaid_text.dates")
local gantt = require("mermaid_text.gantt")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read
local schedule = require("mermaid_text.gantt_schedule")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local function parse(source)
  local chart, err = gantt.parse(assert(read(source, neovim)).lines, neovim)
  return assert(chart, err and err.message)
end

local function draw(source, width, limits)
  local diagram, err = mermaid.render(source, { measure = neovim, width = width, limits = limits })
  return diagram and diagram.lines, err
end

-- An instant as "2024-01-31 08:30:00.500", without the zeros at its end that a day starts with.
local function shown(time)
  return (axis.text("%Y-%m-%d %H:%M:%S.%L", time):gsub("%.000$", ""):gsub(" 00:00:00$", ""))
end

-- "name: start > end" for each task, with the end of its bar where that is another.
local function plan(source)
  local chart = parse(source)
  local spans, err = schedule.spans(chart, neovim, { days = 100000 })
  assert(spans, err and err.message)
  local found = {}
  for index, span in ipairs(spans) do
    local bar = span.drawn_finish ~= span.finish and " (" .. shown(span.drawn_finish) .. ")" or ""
    found[index] = ("%s: %s > %s%s"):format(chart.tasks[index].name[1], shown(span.start), shown(span.finish), bar)
  end
  return found
end

T["reads"] = MiniTest.new_set()

-- The chart of `source` in short: "name [tags] id start end" for each task, and the names of the sections as "# name".
local function outline(source)
  local found = {}
  for _, section in ipairs(parse(source).sections) do
    found[#found + 1] = section.name and "# " .. table.concat(section.name, "|")
    for _, task in ipairs(section.tasks) do
      local tags = vim.tbl_keys(task.tags)
      table.sort(tags)
      local name = table.concat(task.name, "|")
      local start = task.start or "-"
      found[#found + 1] = ("%s [%s] %s, %s, %s"):format(name, table.concat(tags, " "), task.id, start, task.finish)
    end
  end
  return found
end

-- { name, lines after the keyword, sections and tasks }
local READS = {
  {
    "a task with one, two and three fields",
    "a :1d\nb :x, 2d\nc: y , z,3d",
    {
      "a [] task1, -, 1d",
      "b [] task2, x, 2d",
      "c [] y, z, 3d",
    },
  },
  {
    "tags in any order",
    "a :crit, active, 1d\nb : done ,milestone,i, x, 1d\nc :done,done, 1d",
    {
      "a [active crit] task1, -, 1d",
      "b [done milestone] i, x, 1d",
      "c [done] task2, -, 1d",
    },
  },
  {
    "a tag in capitals or after a field as a field",
    "a :Done, x, 1d\nb :x, crit",
    {
      "a [] Done, x, 1d",
      "b [] task1, x, crit",
    },
  },
  {
    "sections",
    "a :1d\nsection B <br> c: d #e;f\nsection G\nh :1d",
    {
      "a [] task1, -, 1d",
      "# B|c: d #e;f",
      "# G",
      "h [] task2, -, 1d",
    },
  },
  { "keywords in any case", "SECTION a\nDATEFORMAT DD-MM-YYYY\nTitle t\nb :1d", { "# a", "b [] task1, -, 1d" } },
  {
    "comments",
    "a :1d # b\nc :2d #x, 3d\n% d\n%\ne :3d;\nf :4d %% g",
    {
      "a [] task1, -, 1d",
      "c [] task2, -, 2d",
      "e [] task3, -, 3d",
      "f [] task4, -, 4d",
    },
  },
  {
    "names with a `#`, a `;` and entity codes",
    "#a :1d\n;b :1d\nc #quot;d#58;e#quot; :1d",
    {
      "#a [] task1, -, 1d",
      ";b [] task2, -, 1d",
      'c "d:e" [] task3, -, 1d',
    },
  },
  {
    "names that start like a keyword",
    "titles :1d\nsections :1d\ntopAxisx :1d\nweekday mondays :1d\nweekend sunday :1d\ndates :1d",
    {
      "titles [] task1, -, 1d",
      "sections [] task2, -, 1d",
      "topAxisx [] task3, -, 1d",
      "weekday mondays [] task4, -, 1d",
      "weekend sunday [] task5, -, 1d",
      "dates [] task6, -, 1d",
    },
  },
  {
    "a statement after one that is only a word",
    "topAxis inclusiveEndDates weekend friday party :1d",
    {
      "party [] task1, -, 1d",
    },
  },
  {
    "settings that change nothing here",
    "topAxis\ntodayMarker off\ntodayMarker stroke:#f00;x\na :1d",
    {
      "a [] task1, -, 1d",
    },
  },
  { "texts for screen readers", "accTitle: b\naccDescr {\nc :1d\n}\na :1d", { "a [] task1, -, 1d" } },
  {
    "styling",
    "classDef x fill:#f9f,stroke:#333\nclassDef y animation:3s\na:::x :i, x, 1d\nclass i x\nstyle i fill:#fff,opacity:1\n"
      .. 'click i href "https://x.y"\nclick i call f(a, b)\nCLICK i HREF "u"\nclick i "https://x.y" "z"\n'
      .. "linkStyle 0 stroke:red\nlink i: b @ https://x.y\nlinks i: {}\nb ::icon(fa:x) :::x :2d\n:::x\n::icon(fa:x)",
    { "a [] i, x, 1d", "b [] task1, -, 2d" },
  },
  {
    "tasks that start like styling",
    "style guide :3d\nclass of 2024 :x, 2024-01-01\nclick dummy :until a\nlink x: 2d",
    {
      "style guide [] task1, -, 3d",
      "class of 2024 [] task2, x, 2024-01-01",
      "click dummy [] task3, -, until a",
      "link x [] task4, -, 2d",
    },
  },
  {
    "tasks that start like styling, with dates that are only digits or wrong, and with words of actions",
    "style guide draft :20240103, 20240105\nstyle guide draft :2024\nstyle a b :x, y\n"
      .. "Click the call button :1d\nclick the href link :1d",
    {
      "style guide draft [] task1, 20240103, 20240105",
      "style guide draft [] task2, -, 2024",
      "style a b [] task3, x, y",
      "Click the call button [] task4, -, 1d",
      "click the href link [] task5, -, 1d",
    },
  },
  {
    "tasks that end like one after what may be an action or an animation",
    "Click to call sales (EU) :3d\nstyle hero animation: 3d\nstyle hero transition: a1, 2024-01-02, 5d",
    {
      "Click to call sales (EU) [] task1, -, 3d",
      "style hero animation [] task2, -, 3d",
      "style hero transition [] a1, 2024-01-02, 5d",
    },
  },
  {
    "several settings on a line, and a task after them",
    "topAxis weekday monday inclusiveEndDates weekend friday a :1d\ntopAxis",
    { "a [] task1, -, 1d" },
  },
  {
    "styling with numbers",
    "classDef late stroke-width:1.5px\nstyle a opacity:0.5\nstyle a font-family:Arial, sans\n"
      .. "classDef x font:12/1.5 Arial\nclassDef x accent-color:rgb(1,2,3)\nstyle a font:12/1.5\n"
      .. 'style a accent-color:rgb(1,2,3)\nclick i "https://x.y" "Docs, API"\nclick i "https://x.y/?q=1,2"\na :1d',
    { "a [] task1, -, 1d" },
  },
  {
    "no-break spaces like any others",
    "section\194\160b\na :i,\194\1602024-01-01, 1d\nweekday\194\160monday\nstyle\194\160i\194\160fill:#fff\nc :after\194\160i, 1d",
    { "# b", "a [] i, 2024-01-01, 1d", "c [] task1, after i, 1d" },
  },
  {
    "entity codes, which start no comment",
    "a#35;b :x#45;1, 2024#45;01-01, 1d #c\nd :after x#45;1, 1d",
    { "a#b [] x-1, 2024-01-01, 1d", "d [] task1, after x-1, 1d" },
  },
}

for _, case in ipairs(READS) do
  T["reads"][case[1]] = function()
    eq(outline("gantt\n" .. case[2]), case[3])
  end
end

T["reads"]["a statement on the line of the keyword"] = function()
  eq(outline("\n gantt a :1d"), { "a [] task1, -, 1d" })
  eq(parse("gantt title b\na :1d").title, { "b" })
end

T["reads"]["the settings, of which the last ones count"] = function()
  local chart = parse(
    "gantt\ndateFormat X\naxisFormat %d;\ntickInterval 1day # x\nexcludes weekends, 2024-01-01\n"
      .. "weekday tuesday\nweekend friday\nexcludes Monday\nincludes 2024-01-02\na :1d\n"
      .. "dateFormat\t[on] DD/MM\ninclusiveEndDates\naxisFormat  %m \ntitle a\ntitle b"
  )
  eq({ chart.format.source, chart.axis_format, chart.tick_interval }, { "[on] DD/MM", "%m", "1day" })
  eq({ chart.week_start, chart.weekend_start, chart.inclusive, chart.title }, { 2, 5, true, { "b" } })
  eq(chart.excludes, {
    { word = "weekends", lnum = 5 },
    { word = "2024-01-01", lnum = 5 },
    { word = "Monday", lnum = 8 },
  })
  eq(chart.includes, { { word = "2024-01-02", lnum = 9 } })
  eq(parse("gantt\naxisFormat %d#47;%m # c\na :1d").axis_format, "%d/%m")
end

T["refuses"] = MiniTest.new_set()

-- { name, lines after the keyword, message, kind when it is not "syntax" }
local REFUSES = {
  { "a line that is no statement", "a", 'line 2: cannot parse "a"' },
  { "a task without data", "a :", "line 2: a task has no end and no duration" },
  { "a task with tags only", "a :done, crit", "line 2: a task has no end and no duration" },
  { "a task without a name", ":1d", "line 2: a task has no name before its `:`" },
  {
    "more fields than a task has",
    "a :i, 2024-01-01, 1d, 2d",
    "line 2: a task has more than an id, a start and an end",
  },
  { "a first task without a start", "section b\na :1d", "line 3: the first task has no start" },
  { "text after a `;`", "a :2024-01-01, 1d; b :1d", 'line 2: cannot parse "; b :1d"' },
  { "a line that starts with a date", "2024-01-01 a :1d", 'line 2: cannot parse "2024-01-01 a :1d"' },
  { "a setting without its value", "dateFormat #x", 'line 2: cannot parse "dateFormat #x"' },
  { "a second keyword", "a :2024-01-01, 1d\nGantt b :1d", "line 3: `gantt` may only start the diagram" },
  { "no tasks", "title a\nsection b", "the chart has no tasks" },
  {
    "a start that is no date of the format",
    "dateFormat DD-MM-YYYY\na :2024-01-01, 1d",
    'line 3: the start "2024-01-01" does not match the `dateFormat` `DD-MM-YYYY`',
  },
  {
    "a day that its month does not have",
    "a :2023-02-29, 1d",
    'line 2: the start "2023-02-29" does not match the `dateFormat` `YYYY-MM-DD`',
  },
  {
    "a date without its zeros",
    "a :2023-2-1, 1d",
    'line 2: the start "2023-2-1" does not match the `dateFormat` `YYYY-MM-DD`',
  },
  {
    "a duration with a unit that there is not",
    "a :2024-01-01, 3dX",
    'line 2: the end "3dX" is no duration and does not match the `dateFormat` `YYYY-MM-DD`',
  },
  {
    "a start after nothing",
    "a :after, 1d",
    'line 2: the start "after" does not match the `dateFormat` `YYYY-MM-DD`',
  },
  { "an unknown id after `after`", "a :i, 2024-01-01, 1d\nb :after i j, 1d", 'line 3: no task has the id "j"' },
  { "an unknown id after `until`", "a :i, 2024-01-01, until j", 'line 2: no task has the id "j"' },
  {
    "tasks that wait for each other",
    "a :2024-01-01, 1d\nb :i, after j, 1d\nc :j, after i, 1d",
    "line 3: the task waits for itself, by the tasks that it names",
  },
  {
    "a word that is no day in `excludes`",
    "excludes weekends\nexcludes 2024-01-01 weekdays\na :2024-01-01, 1d",
    'line 3: "weekdays" is no weekday, not `weekends` and does not match the `dateFormat` `YYYY-MM-DD`',
  },
  {
    "every day in `excludes`",
    "excludes weekends monday tuesday wednesday thursday friday\na :2024-01-01, 1d\nb :2d",
    "line 3: the task has more than 10000 days that `excludes` names",
  },
  { "vertical markers", "a :vert, 1d", "line 2: vertical markers (`vert`) are not supported yet", "unsupported" },
  {
    "another token of `dateFormat`",
    "dateFormat YYYY-MMM-DD\na :1d",
    "line 2: the token `MMM` of `dateFormat` is not supported yet",
    "unsupported",
  },
  {
    "weekdays in years that are not known",
    "dateFormat MM-DD\nexcludes sunday\na :01-01, 1d",
    "line 3: excluded weekdays without a year in `dateFormat` are not supported yet",
    "unsupported",
  },
  {
    "excluded dates that are more than a day",
    "dateFormat YYYY-MM\nexcludes 2024-07-01\nexcludes 2024-07\na :2024-06, 60d",
    "line 4: excluded dates without a year, a month and a day in `dateFormat` are not supported yet",
    "unsupported",
  },
  {
    "a duration too large for an integer in milliseconds",
    "a :2024-01-01, 200000000000d",
    "line 2: dates after the year 9999 are not supported yet",
    "unsupported",
  },
  {
    "dates of five-digit years",
    "a :2024-01-01, 1d\nb :" .. ("9"):rep(400) .. "y",
    "line 3: dates after the year 9999 are not supported yet",
    "unsupported",
  },
  { "a markdown name", '"`a`" :1d', "line 2: markdown strings are not supported yet", "unsupported" },
  { "a blank name", "<br> :1d", "line 2: blank names are not supported yet", "unsupported" },
  {
    "a title below its keyword",
    "title\na",
    "line 2: titles without a text on their line are not supported yet",
    "unsupported",
  },
}

for _, case in ipairs(REFUSES) do
  T["refuses"][case[1]] = function()
    local lines, err = draw("gantt\n" .. case[2])
    eq({ lines, err }, { nil, { kind = case[4] or "syntax", message = case[3] } })
  end
end

T["dates"] = MiniTest.new_set()

T["dates"]["are days counted from 1970 and back"] = function()
  -- { year, month, day, days since 1970, weekday from 0 for a Sunday }
  for _, case in ipairs({
    { 1970, 1, 1, 0, 4 },
    { 1969, 12, 31, -1, 3 },
    { 2000, 2, 29, 11016, 2 },
    { 2024, 12, 31, 20088, 2 },
    { 1900, 3, 1, -25508, 4 },
    { 100, 1, 1, -683003, 5 },
    { 9999, 12, 31, 2932896, 5 },
  }) do
    local time = dates.day_of(case[1], case[2], case[3]) * dates.DAY
    eq({ case, time }, { case, case[4] * dates.DAY })
    eq({ dates.date(time) }, { case[1], case[2], case[3] })
    eq({ dates.date(time + dates.DAY - 1) }, { case[1], case[2], case[3] })
    eq({ case, dates.weekday(time) }, { case, case[5] })
  end
  local day = dates.day_of(1896, 1, 1)
  local expected = { 1896, 1, 1 }
  for number = day, day + 3000 do
    local year, month, date = dates.date(number * dates.DAY)
    eq(dates.day_of(year, month, date), number)
    local follows = date == expected[3] or date == 1
    eq({ year, month, date, follows }, { year, month, date, true })
    expected = { year, month, date + 1 }
  end
end

T["reads"]["long lines in a time that grows with their length"] = function()
  local started = vim.uv.hrtime()
  local digits = ("9"):rep(100000)
  eq(select(2, draw("gantt\na :2024-01-01, " .. digits)).kind, "syntax")
  eq(select(2, draw("gantt\na :2024-01-01, " .. digits .. ".d")).kind, "syntax")
  eq(outline("gantt\n" .. ("topAxis "):rep(20000) .. "a :1d"), { "a [] task1, -, 1d" })
  -- It took minutes when every way to split the digits was tried.
  eq((vim.uv.hrtime() - started) / 1e9 < 10, true)
end

T["dates"]["are read by a format"] = function()
  -- { format, text, date }
  for _, case in ipairs({
    { "YYYY-MM-DD", "2024-02-29", "2024-02-29" },
    { "DD.MM.YY", "01.02.68", "2068-02-01" },
    { "DD.MM.YY", "01.02.69", "1969-02-01" },
    { "YYYYMMDDHHmmss", "20240102030405", "2024-01-02 03:04:05" },
    { "YYYY-MM-DDTHH:mm", "2024-01-02T03:04", "2024-01-02 03:04:00" },
    { "[Day] DD, MM", "Day 03, 04", "2000-04-03" },
    { "HH:mm", "23:59", "2000-01-01 23:59:00" },
    { "MM-DD", "02-29", "2000-02-29" },
    { "YYYY", "1900", "1900-01-01" },
  }) do
    local time = dates.read(case[2], assert(dates.format(case[1])))
    eq({ case, time and shown(time) }, { case, case[3] })
  end
  for format, texts in pairs({
    ["YYYY-MM-DD"] = {
      "",
      "2024-01-1",
      "2024-13-01",
      "2024-00-01",
      "2024-01-00",
      "2024-01-011",
      "0099-01-01",
      "2024/01/01",
    },
    ["HH:mm"] = { "24:00", "12:60", "9:00", "1x:00" },
    ["DD YYYY DD"] = { "01 2024 02" },
  }) do
    for _, text in ipairs(texts) do
      eq({ text, dates.read(text, assert(dates.format(format))) }, { text })
    end
  end
end

T["computes"] = MiniTest.new_set()

-- { name, lines after the keyword, tasks }. The dates are the output of the scheduler of Mermaid 13 (the package
-- @mermaid-js/diagram-gantt) for the same charts, in the time zone UTC.
local COMPUTES = {
  {
    "`after` with one and with two tasks, and `until`",
    "a :a, 2024-01-01, 10d\nb :b, 2024-01-05, 3d\nc :after b, 2d\nd :after a b, 2d\ne :2024-01-02, until b a\nf :1d",
    {
      "a: 2024-01-01 > 2024-01-11",
      "b: 2024-01-05 > 2024-01-08",
      "c: 2024-01-08 > 2024-01-10",
      "d: 2024-01-11 > 2024-01-13",
      "e: 2024-01-02 > 2024-01-01",
      "f: 2024-01-01 > 2024-01-02",
    },
  },
  {
    "a duration in each unit",
    "dateFormat YYYY-MM-DD HH:mm\nstart :a, 2024-01-31 08:30, 1M\nyear :b, 2024-02-29 00:00, 1y\n"
      .. "week :c, 2024-02-26 00:00, 1.5w\nday :d, after a c, 1.5d\nhour :after d, 1.5h\nminute :90m\nsecond :45s\n"
      .. "ms :500ms\npart of a month :2024-01-31 08:30, 1.9M\ntwo :after a b, 1d",
    {
      "start: 2024-01-31 08:30:00 > 2024-02-29 08:30:00",
      "year: 2024-02-29 > 2025-02-28",
      "week: 2024-02-26 > 2024-03-08",
      "day: 2024-03-08 > 2024-03-10",
      "hour: 2024-03-10 > 2024-03-10 01:30:00",
      "minute: 2024-03-10 01:30:00 > 2024-03-10 03:00:00",
      "second: 2024-03-10 03:00:00 > 2024-03-10 03:00:45",
      "ms: 2024-03-10 03:00:45 > 2024-03-10 03:00:45.500",
      "part of a month: 2024-01-31 08:30:00 > 2024-02-29 08:30:00",
      "two: 2025-02-28 > 2025-03-01",
    },
  },
  {
    "five days from a Friday and from a Monday without weekends",
    "excludes weekends\nfriday :a, 2024-01-05, 5d\nmonday :b, 2024-01-08, 5d\nnext :1d",
    -- An end is the start of the day after it: Thursday is the last day of the first one.
    {
      "friday: 2024-01-05 > 2024-01-12",
      "monday: 2024-01-08 > 2024-01-15 (2024-01-13)",
      "next: 2024-01-15 > 2024-01-16",
    },
  },
  {
    "tasks that come later in the source",
    "a :a, 2000-01-01, 1d\nb :b, after a c, 1d\nc :c, after a, 1d\nd :2000-01-01, until e c\ne :e, 2000-01-06, 1d",
    {
      "a: 2000-01-01 > 2000-01-02",
      "b: 2000-01-03 > 2000-01-04",
      "c: 2000-01-02 > 2000-01-03",
      "d: 2000-01-01 > 2000-01-02",
      "e: 2000-01-06 > 2000-01-07",
    },
  },
  {
    "excluded dates and weekdays, and an end that is a date",
    "excludes weekends 2019-02-06,friday\na :a, 2019-02-01, 1d\nb :b, after a, 2d\nc :c, after b, 7d\n"
      .. "d :d, 2019-02-01, 2019-02-20\ne :after d, 1d\nf :f, 2019-02-13, 2d\ng :after f, 1d",
    {
      "a: 2019-02-01 > 2019-02-04 (2019-02-02)",
      "b: 2019-02-04 > 2019-02-07 (2019-02-06)",
      "c: 2019-02-07 > 2019-02-20",
      "d: 2019-02-01 > 2019-02-20",
      "e: 2019-02-20 > 2019-02-21",
      "f: 2019-02-13 > 2019-02-18 (2019-02-15)",
      "g: 2019-02-18 > 2019-02-19",
    },
  },
  {
    "a weekend from Friday on, days that are included again, and ends that include their day",
    "dateFormat DD.MM.YYYY\nexcludes weekends\nweekend friday\nincludes 05.01.2024\ninclusiveEndDates\n"
      .. "a :03.01.2024, 4d\nb :07.01.2024, 5d\nc :03.01.2024, 08.01.2024",
    {
      "a: 2024-01-03 > 2024-01-08",
      "b: 2024-01-07 > 2024-01-14 (2024-01-12)",
      "c: 2024-01-03 > 2024-01-10",
    },
  },
  {
    "excluded days that are dates of the format and of ISO, as both",
    "dateFormat YYYY-DD-MM\nexcludes 2024-05-01\na :2024-03-01, 4d\nb :2024-30-04, 2d",
    { "a: 2024-01-03 > 2024-01-08", "b: 2024-04-30 > 2024-05-03" },
  },
  {
    "an id that is there again, and those of tasks without one",
    "a :x, 2024-01-01, 1d\nb :x, 2024-01-03, 1d\nc :after x, 1d\nd :after task1, 1d",
    {
      "a: 2024-01-01 > 2024-01-02",
      "b: 2024-01-03 > 2024-01-04",
      "c: 2024-01-04 > 2024-01-05",
      "d: 2024-01-05 > 2024-01-06",
    },
  },
}

for _, case in ipairs(COMPUTES) do
  T["computes"][case[1]] = function()
    eq(plan("gantt\n" .. case[2]), case[3])
  end
end

T["computes"]["no time of day in `excludes`"] = function()
  local source = "gantt\ndateFormat YYYY-MM-DD HH:mm\nexcludes 2024-01-02 00:00:00\na :2024-01-01 12:00, 2d"
  eq(plan(source), { "a: 2024-01-01 12:00:00 > 2024-01-04 12:00:00" })
end

T["axis"] = MiniTest.new_set()

T["axis"]["has the texts of its format"] = function()
  local time = dates.day_of(2024, 3, 5) * dates.DAY + 15 * dates.HOUR + 4 * dates.MINUTE + 6 * dates.SECOND + 7
  for format, text in pairs({
    ["%a %A %b %B"] = "Tue Tuesday Mar March",
    ["%Y/%y %m %d %e|%j"] = "2024/24 03 05  5|065",
    ["%H:%M:%S.%L %I %p"] = "15:04:06.007 03 PM",
    ["%-d %_d %0e %-m %-H %-I %%"] = "5  5 05 3 15 3 %",
    ["week"] = "week",
  }) do
    eq({ format, axis.text(format, time) }, { format, text })
  end
  local midnight = dates.day_of(2024, 3, 5) * dates.DAY
  eq(axis.text("%I %p %j", midnight), "12 AM 065")
  eq(axis.text("%I %p", midnight + 12 * dates.HOUR), "12 PM")
  for _, format in ipairs({ "%Q", "%U", "%s", "%d %", "%-", "%Z" }) do
    eq({ format, axis.text(format, time) }, { format })
  end
end

-- The texts of the ticks of a chart with one task, on an axis of `columns`.
local function ticks(settings, start, finish, columns)
  local chart = parse(("gantt\n%s\na :%s, %s"):format(settings, start, finish))
  local span = assert(schedule.spans(chart, neovim, { days = 100000 }))[1]
  local texts = {}
  for index, tick in ipairs(axis.ticks(chart, span.start, span.finish, columns, neovim)) do
    texts[index] = tick.text
  end
  return table.concat(texts, " ")
end

T["axis"]["has a tick for each `tickInterval`, counted as d3 does it"] = function()
  local function every(interval, start, finish, format, more)
    return ticks(
      ("dateFormat YYYY-MM-DDTHH:mm\ntickInterval %s\naxisFormat %s\n%s"):format(interval, format, more or ""),
      start .. "T00:00",
      finish .. "T00:00",
      60
    )
  end
  eq(every("1day", "2024-01-30", "2024-02-02", "%m-%d"), "01-30 01-31 02-01 02-02")
  -- Every other day of a month, from its first one on.
  eq(every("2day", "2024-01-28", "2024-02-04", "%m-%d"), "01-29 01-31 02-01 02-03")
  eq(every("1week", "2024-01-01", "2024-01-21", "%m-%d"), "01-07 01-14 01-21")
  eq(every("1week", "2024-01-01", "2024-01-21", "%m-%d", "weekday monday"), "01-01 01-08 01-15")
  eq(every("2week", "2024-01-01", "2024-02-20", "%m-%d", "weekday monday"), "01-01 01-15 01-29 02-12")
  eq(every("3month", "2023-12-31", "2024-12-31", "%Y-%m-%d"), "2024-01-01 2024-04-01 2024-07-01 2024-10-01")
  eq(every("6hour", "2024-01-01", "2024-01-02", "%H"), "00 06 12 18 00")
  eq(ticks("dateFormat HH:mm\ntickInterval 20minute\naxisFormat %M", "10:10", "1h", 60), "20 40 00")
  eq(ticks("dateFormat ss\ntickInterval 20second\naxisFormat %S", "10", "40s", 60), "20 40")
  eq(ticks("dateFormat ss\ntickInterval 250millisecond\naxisFormat %L", "10", "500ms", 60), "000 250 500")
end

T["axis"]["has ticks at round times without one it can use"] = function()
  local auto = "2024-02-01 2024-03-01 2024-04-01"
  eq(ticks("", "2024-01-02", "2024-04-02", 60), auto)
  -- No such interval, more ticks than cells, and none in the range.
  for _, interval in ipairs({ "1decade", "1year", "0day", "1day x", "1hour", "12month" }) do
    eq({ interval, ticks("tickInterval " .. interval, "2024-01-02", "2024-04-02", 60) }, { interval, auto })
  end
  eq(ticks("dateFormat YYYY\naxisFormat %Y", "1900", "1995", 40), "1900 1920 1940 1960 1980")
  eq(ticks("dateFormat HH:mm", "10:01", "20m", 40), "10:05 10:10 10:15 10:20")
  eq(ticks("dateFormat ss\naxisFormat %L", "10", "20ms", 40), "000 005 010 015 020")
end

T["axis"]["has a tick at each end when no two round times have room or another text"] = function()
  eq(ticks("", "2024-01-02", "5d", 22), "2024-01-02 2024-01-07")
  eq(ticks("dateFormat YYYY-MM-DD HH:mm", "2024-01-02 10:00", "5h", 60), "2024-01-02")
  eq(ticks("", "2024-01-02", "0d", 60), "2024-01-02")
end

T["axis"]["has ISO dates for a format it does not know"] = function()
  eq(ticks("axisFormat %d %U", "2024-01-01", "2d", 40), "2024-01-01 2024-01-02 2024-01-03")
  eq(ticks("dateFormat HH:mm\naxisFormat %s", "10:00", "1h", 30), "10:00 10:15 10:30 10:45 11:00")
end

T["draws"] = MiniTest.new_set()

local FIRST = [[
gantt
    title A Gantt Diagram
    dateFormat YYYY-MM-DD
    section Section
        A task          :a1, 2014-01-01, 30d
        Another task    :after a1, 20d
    section Another
        Task in Another :2014-01-12, 12d
        another task    :24d]]

-- The first and the last cell of the bar in `line`, from 0, and one after it.
local function bar(line)
  local first, last = line:find("█[█]*")
  if not first then
    return nil
  end
  local start = vim.api.nvim_strwidth(line:sub(1, first - 1))
  return start, start + vim.api.nvim_strwidth(line:sub(first, last))
end

T["draws"]["each bar of the first example at its dates, within a cell"] = function()
  -- By line of the drawing: the first and the last day of the task in Mermaid's output, from 2014-01-01, of 50.
  local expected = { [3] = { 0, 30 }, [4] = { 30, 50 }, [6] = { 11, 23 }, [7] = { 23, 47 } }
  for width = 60, 200, 7 do
    local lines = assert(draw(FIRST, width))
    local left = bar(lines[3])
    for index, days in pairs(expected) do
      local from, to = bar(lines[index])
      local cells = (width - left) / 50
      eq({ width, index, math.abs(from - left - days[1] * cells) <= 1 }, { width, index, true })
      eq({ width, index, math.abs(to - left - days[2] * cells) <= 1 }, { width, index, true })
    end
  end
end

T["draws"]["the kinds of tasks with a fill each, explained in a legend"] = function()
  local source = "gantt\naxisFormat %d\na :2024-01-01, 2d\nb :active, 2d\nc :crit, 2d\nd :done, 2d\ne :milestone, 0d"
  eq(draw(source, 44), {
    " a  ██████████",
    " b            ▓▓▓▓▓▓▓▓▓▓",
    " c                      ▒▒▒▒▒▒▒▒▒▒",
    " d                                ░░░░░░░░░░",
    " e                                         ◆",
    "    ┌────┬────┬────┬────┬────┬────┬────┬───┐",
    "    01   02   03   04   05   06   07   08 09",
    "",
    " █ task   ▓ active   ▒ critical   ░ done",
    " ◆ milestone",
  })
end

T["draws"]["the first of milestone, critical, active and done of a task with several tags"] = function()
  local source = "gantt\na :done, crit, active, 2024-01-01, 2d\nb :active, done, 2d\nc :done, milestone, crit, 0d"
  local lines = assert(draw(source, 40))
  eq(lines[1]:match("▒") and lines[2]:match("▓") and lines[3]:match("◆"), "◆")
  eq(lines[#lines], " ▓ active   ▒ critical   ◆ milestone")
end

T["draws"]["a milestone in the middle of its duration"] = function()
  local lines = assert(draw("gantt\na :2024-01-01, 10d\nb :milestone, 2024-01-03, 4d", 25))
  -- An axis of 21 cells, two for a day: it is after four days.
  eq(vim.api.nvim_strwidth(lines[2]:match("^(.-)◆")) - bar(lines[1]), 8)
end

T["draws"]["a milestone that ends before it starts within the axis"] = function()
  local lines = assert(draw("gantt\nab :2024-01-05, 20d\nb :milestone, 2024-01-06, 2023-01-02", 40))
  eq(lines[2], " b   ◆")
end

T["draws"]["a name without a width"] = function()
  local lines = assert(draw("gantt\n\226\128\139 :2024-01-01, 1d", 40))
  eq(#lines, 3)
end

T["draws"]["a cell at least for a task, and none for one that ends before it starts"] = function()
  local source = "gantt\na :2024-01-01, 100d\nb :1h\nc :2024-01-01, 0d\nd :2024-02-01, 2024-01-01"
  local lines = assert(draw(source, 40))
  eq({ bar(lines[2]) }, { 39, 40 })
  eq({ bar(lines[3]) }, { 4, 5 })
  eq(lines[4], " d")
end

T["draws"]["a chart of one instant"] = function()
  eq(
    draw("gantt\na :2024-01-01, 0d", 20),
    { " a  █", "    ┌───────────────", "    2024-01-01" }
  )
end

T["draws"]["no names of sections without tasks"] = function()
  local lines = assert(draw("gantt\nsection a\nsection b\nc :2024-01-01, 1d\nsection d", 40))
  eq({ lines[1], lines[2]:match("^ *%a"), #lines }, { " b", "   c", 4 })
end

T["draws"]["the names wrapped to two fifths of the width"] = function()
  local lines = assert(draw("gantt\nsection s\nA long name of a task<br>and more :2024-01-01, 1d", 40))
  eq({ lines[2]:match("^(.-)  █"), lines[3], lines[4] }, { "   A long name", "   of a task", "   and more" })
end

T["draws"]["the title above, wrapped to the width"] = function()
  local source = "gantt\ntitle " .. ("cc "):rep(10) .. "\na :2024-01-01, 1d"
  local lines = assert(draw("---\ntitle: b\n---\n" .. source, 20))
  eq({ lines[1], lines[2], #lines }, { " cc cc cc cc cc cc", " cc cc cc cc", 5 })
  eq(assert(draw("---\ntitle: b\n---\ngantt\na :2024-01-01, 1d"))[1], " b")
end

T["draws"]["bars and milestones as nodes, the axis as an edge, the rest as text"] = function()
  local diagram = assert(mermaid.render("gantt\na :milestone, 2024-01-01, 0d", { width = 14 }))
  eq(diagram.chunks, {
    { { " " }, { "a", "text" }, { "  " }, { "◆", "node" } },
    { { "    " }, { "┌─────────", "edge" } },
    { { "    " }, { "2024-01-01", "text" } },
    {},
    { { " " }, { "◆", "node" }, { " " }, { "milestone", "text" } },
  })
end

T["draws"]["no glyphs that are not one cell wide"] = function()
  local err = { kind = "glyph_width", message = "needs single-width box characters" }
  for _, glyph in ipairs({ "░", "◆" }) do
    local measure = {
      chars = neovim.chars,
      width = function(text)
        return neovim.width(text) + select(2, text:gsub(glyph, ""))
      end,
    }
    local source = "gantt\na :done, 2024-01-01, 1d\nb :milestone, 1d"
    eq({ mermaid.render(source, { measure = measure }) }, { nil, err })
  end
end

T["width"] = MiniTest.new_set()

T["width"]["is filled and never exceeded"] = function()
  local source = "gantt\ntitle "
    .. ("word "):rep(30)
    .. "\naxisFormat %A, %d %B %Y\nsection "
    .. ("part "):rep(30)
    .. "\nA long name of a task :crit, 2024-01-01, 30d\n名前の長いタスク :milestone, 9d\nb :active, 9w\nc :done, 1h"
  for width = 21, 140 do
    local diagram = assert(mermaid.render(source, { measure = neovim, width = width }))
    eq({ width, diagram.width }, { width, width })
  end
  eq(assert(mermaid.render(FIRST, { measure = neovim, width = 40 })).width, 40)
end

T["width"]["that leaves no room for the axis is too small"] = function()
  local source = "gantt\nsection s\nA long name :2024-01-01, 1d"
  local err = { kind = "too_large", message = "too large to draw (needs a width of 19)" }
  eq({ draw(source, 18) }, { nil, err })
  eq({ draw(source, 1) }, { nil, err })
  eq(assert(draw(source, 19))[2], "   A     ██████████")
end

return T
