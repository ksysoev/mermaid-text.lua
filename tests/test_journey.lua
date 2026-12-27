-- User journeys: what the parser (lua/mermaid_text/journey.lua) reads, and how a journey is laid out
-- (lua/mermaid_text/journey_layout.lua) in the width it is given. More drawings are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local journey = require("mermaid_text.journey")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- A journey in short: its title, then a list for each section: its name, or false, and "name = score: actors" for each
-- task. The lines of a text are joined by "|".
local function outline(source)
  local model, err = journey.parse(assert(read(source, neovim)).lines, neovim)
  assert(model, err and err.message)
  local found = { model.title and table.concat(model.title, "|") or false }
  for _, section in ipairs(model.sections) do
    local names = { section.name and table.concat(section.name, "|") or false }
    for _, task in ipairs(section.tasks) do
      table.insert(names, ("%s = %g: %s"):format(table.concat(task.name, "|"), task.score, task.actors))
    end
    table.insert(found, names)
  end
  return found
end

T["reads"] = MiniTest.new_set()

-- { name, lines after the keyword, outline }
local READS = {
  { "a task", "a b: 5: c, d e", { false, { false, "a b = 5: c, d e" } } },
  { "tasks without actors", "a: 1\nb: 2:\nc: 3: ,", { false, { false, "a = 1: ", "b = 2: ", "c = 3: " } } },
  { "blank names among the actors", "a: 1: b,, c ,", { false, { false, "a = 1: b, c" } } },
  { "no spaces", "a:4:b,c", { false, { false, "a = 4: b, c" } } },
  { "fractions", "a: 2.5: b\nc: 5.0", { false, { false, "a = 2.5: b", "c = 5: " } } },
  { "nothing after the actors", "a: 1: b: c: d", { false, { false, "a = 1: b" } } },
  {
    "sections, also empty and repeated ones",
    "a: 1\nsection b\nsection c d\ne: 2\nsection c d\nf: 3",
    { false, { false, "a = 1: " }, { "b" }, { "c d", "e = 2: " }, { "c d", "f = 3: " } },
  },
  { "the last title, with a colon", "title a\nb: 1\ntitle c: 5", { "c: 5", { false, "b = 1: " } } },
  {
    "keywords in any case",
    "Title a\nSECTION b\nc: 1",
    { "a", { "b", "c = 1: " } },
  },
  {
    "names that only start like a keyword",
    "titles: 1\nsections: 2\njourneys: 3",
    { false, { false, "titles = 1: ", "sections = 2: ", "journeys = 3: " } },
  },
  {
    "line breaks and entity codes",
    "title a<br>b\nsection c<br/>d\ne #quot;f#quot;<br>g: 1: h #59; i, j<br>k",
    { "a|b", { "c|d", 'e "f"|g = 1: h ; i, j k' } },
  },
  {
    "comments",
    "%% x: 1\na: 1: b %% c\n% d\n#e: 2\nf: 3 # g\ntitle h # i",
    { "h", { false, "a = 1: b", "f = 3: " } },
  },
  { "accessibility texts", "accTitle: a\naccDescr {\n b: 1\n}\nc: 2", { false, { false, "c = 2: " } } },
  {
    "no-break spaces and tabs",
    "\194\160section\194\160a\n\tb\194\160: 1\t:\194\160c",
    { false, { "a", "b = 1: c" } },
  },
  { "carriage returns", "section a\r\nb: 1: c\r", { false, { "a", "b = 1: c" } } },
  {
    "styling",
    "a: 1\nclassDef b fill:#f9f,stroke:#333;\nclassDef b stroke-width:2\nclass a b\nstyle a fill:#f9f\n"
      .. 'style a stroke-width:4\nlinkStyle 0 stroke:#f00\nclick a "https://b.c"\nclick a href "https://b.c"\n'
      .. 'style a opacity:1\nstyle a opacity:0;\nstyle a stroke-width:4 # b\nstyle a opacity:0 # b\nclick a b\nclick a b "c: d"\nclick a call b()\nlink a: b @ https://c.d\nlinks a: {"b": "https://c.d"}\n:::b\n::icon(fa:tea)',
    { false, { false, "a = 1: " } },
  },
  {
    "classes and icons after a text",
    "section a:::b\nc:::d: 1: e:::f\ng ::icon(fa:tea): 2\nh: 3:::i",
    { false, { "a", "c = 1: e", "g = 2: ", "h = 3: " } },
  },
  {
    "wide spaces",
    "title\227\128\128a\nsection\227\128\128b\nc:\227\128\1285\227\128\128: d",
    { "a", { "b", "c = 5: d" } },
  },
  {
    "wide spaces in a name",
    "a\227\128\128b: 1: c\227\128\128d",
    { false, { false, "a\227\128\128b = 1: c\227\128\128d" } },
  },
  { "line breaks around an actor", "a: 1: <br>b<br><br>c<br>", { false, { false, "a = 1: b c" } } },
  {
    "tasks that start like styling and have a comment",
    'style guide review: 4 # a\nclick a "b": 5 # c',
    { false, { false, "style guide review = 4: ", 'click a "b" = 5: ' } },
  },
  {
    "tasks that start like styling",
    "style guide review: 4: a\nclass notes: 3\nclick the button: 2\nlink a page: 1",
    {
      false,
      { false, "style guide review = 4: a", "class notes = 3: ", "click the button = 2: ", "link a page = 1: " },
    },
  },
}

for _, case in ipairs(READS) do
  T["reads"][case[1]] = function()
    eq(outline("journey\n" .. case[2]), case[3])
  end
end

T["reads"]["statements on the line of the keyword"] = function()
  eq(outline("journey title a\nb: 1"), { "a", { false, "b = 1: " } })
  eq(outline("journey-beta a: 1: b"), { false, { false, "a = 1: b" } })
end

T["refuses"] = MiniTest.new_set()

local MARKDOWN = "markdown strings are not supported yet"

-- { name, line 2 of the source, kind, message without the number of the line }
local REFUSED = {
  { "a score of 0", "a: 0: b", "syntax", 'the score "0" is not a number from 1 to 5' },
  { "a score over 5", "a: 6: b", "syntax", 'the score "6" is not a number from 1 to 5' },
  { "a score just over 5", "a: 5.1", "syntax", 'the score "5.1" is not a number from 1 to 5' },
  { "a score below 0", "a: -1", "syntax", 'the score "-1" is not a number from 1 to 5' },
  {
    "a bad score after a word of styling",
    "style guide review: 6: Me",
    "syntax",
    'the score "6" is not a number from 1 to 5',
  },
  {
    "a word after a word of styling",
    "style guide review: good: Me",
    "syntax",
    'the score "good" is not a number from 1 to 5',
  },
  { "a sentence that starts like styling", "click the big button", "syntax", 'cannot parse "click the big button"' },
  { "a score that is no number", "a: b", "syntax", 'the score "b" is not a number from 1 to 5' },
  { "a score in another notation", "a: nan", "syntax", 'the score "nan" is not a number from 1 to 5' },
  { "a task without a score", "a:", "syntax", "a task has no score" },
  { "actors without a score", "a: : b", "syntax", "a task has no score" },
  { "a task without a colon", "Make tea", "syntax", 'cannot parse "Make tea"' },
  { "a task whose colon is in a comment", "a #1: 5", "syntax", 'cannot parse "a #1: 5"' },
  { "a task without a name", ": 5: a", "syntax", "a task has no name before its `:`" },
  { "a `;`", "a: 5: b; c", "syntax", 'cannot parse "; c"' },
  { "a section with a colon", "section a: b", "syntax", "the name of a section cannot have a `:`" },
  { "a second keyword", "Journey home: 5", "syntax", "`journey` may only start the diagram" },
  { "a styling statement that is not complete", "style a", "syntax", 'cannot parse "style a"' },
  { "a markdown title", 'title "`a`"', "unsupported", MARKDOWN },
  { "a markdown section", 'section "`a`"', "unsupported", MARKDOWN },
  { "a markdown task", '"`a`": 5', "unsupported", MARKDOWN },
  { "a markdown actor", 'a: 5: b, "`c`"', "unsupported", MARKDOWN },
  { "a blank name", "<br>: 5", "unsupported", "blank names are not supported yet" },
  { "a blank section", "section <br>", "unsupported", "blank names are not supported yet" },
  { "a bare title", "title", "unsupported", "titles without a text on their line are not supported yet" },
  { "a bare section", "section", "unsupported", "sections without a name on their line are not supported yet" },
}

for _, case in ipairs(REFUSED) do
  T["refuses"][case[1]] = function()
    local result = { mermaid.render("journey\n" .. case[2] .. "\nz: 1") }
    eq(result, { nil, { kind = case[3], message = "line 2: " .. case[4] } })
  end
end

T["refuses"]["with the line of the whole source"] = function()
  local err = { kind = "syntax", message = "line 6: a task has no score" }
  eq({ mermaid.render("---\ntitle: A\n---\njourney\n%% b\nc:") }, { nil, err })
end

T["refuses"]["a journey without tasks"] = function()
  local err = { kind = "syntax", message = "the journey has no tasks" }
  eq({ mermaid.render("journey") }, { nil, err })
  eq({ mermaid.render("journey\ntitle a\nsection b") }, { nil, err })
end

T["draws"] = MiniTest.new_set()

local function lines(source, opts)
  return assert(mermaid.render(source, opts)).lines
end

T["draws"]["a bar for each score"] = function()
  eq(lines("journey\na: 1\nb: 2\nc: 3\nd: 4\ne: 5\nf: 2.4\ng: 2.5"), {
    "   a   █     1",
    "   b   ██    2",
    "   c   ███   3",
    "   d   ████  4",
    "   e   █████ 5",
    "   f   ██    2.4",
    "   g   ███   2.5",
  })
end

T["draws"]["the title of the front matter, unless there is another"] = function()
  eq(lines("---\ntitle: A\n---\njourney\nb: 1"), { " A", "   b   █     1" })
  eq(lines("---\ntitle: A\n---\njourney\ntitle C\nb: 1"), { " C", "   b   █     1" })
end

T["draws"]["the bars as nodes and the rest as text"] = function()
  local diagram = assert(mermaid.render("journey\nsection a\nb: 2: c"))
  eq(diagram.chunks, {
    { { " " }, { "a", "text" } },
    {
      { "   " },
      { "b", "text" },
      { "   " },
      { "██", "node" },
      { "    " },
      { "2", "text" },
      { "  " },
      { "c", "text" },
    },
  })
end

T["draws"]["no bar that is not one cell wide for each point"] = function()
  local measure = {
    chars = neovim.chars,
    width = function(text)
      return neovim.width(text) + select(2, text:gsub("█", ""))
    end,
  }
  local err = { kind = "glyph_width", message = "needs single-width box characters" }
  eq({ mermaid.render("journey\na: 1", { measure = measure }) }, { nil, err })
end

T["opts.width"] = MiniTest.new_set()

local LONG = table.concat({
  "journey",
  "title Ein ganz normaler Arbeitstag im Büro und danach",
  "section 朝早くから電車で仕事に行きます、毎日",
  "日本語のとても長いタスクの名前です: 3: 私, 猫, The whole department",
  "Go upstairs to the office: 2.5: Me, Cat",
}, "\n")

T["opts.width"]["is never exceeded, and the columns stay aligned"] = function()
  for _, measure in ipairs({ neovim, require("mermaid_text.measure") }) do
    for width = 25, 120 do
      local diagram = assert(mermaid.render(LONG, { width = width, measure = measure }))
      eq({ width, diagram.width <= width }, { width, true })
      local starts = {}
      for _, line in ipairs(diagram.lines) do
        eq({ width, measure.width(line) <= width }, { width, true })
        local before = line:match("^(.-)█")
        starts[#starts + 1] = before and measure.width(before)
      end
      eq({ width, #starts, starts[1] == starts[2] }, { width, 2, true })
    end
  end
end

T["opts.width"]["has to fit the columns"] = function()
  local message = "too large to draw (needs a width of 25)"
  for _, width in ipairs({ 1, 24 }) do
    eq({ mermaid.render(LONG, { width = width }) }, { nil, { kind = "too_large", message = message } })
  end
  -- Short texts need less.
  eq(lines("journey\na: 1: b", { width = 17 }), { "   a   █     1  b" })
  message = "too large to draw (needs a width of 17)"
  eq({ mermaid.render("journey\na: 1: b", { width = 16 }) }, { nil, { kind = "too_large", message = message } })
end

T["opts.width"]["leaves a drawing that fits as it is"] = function()
  local source = "journey\nsection a\nb: 1: c"
  for _, width in ipairs({ 17, 1000, 2 ^ 31, 2 ^ 53, 2 ^ 63, 1e300 }) do
    eq(mermaid.render(source, { width = width }), mermaid.render(source))
  end
end

T["opts.width"]["goes to the column that needs it"] = function()
  local long = "one two three four five six"
  eq(lines(("journey\na: 1: %s"):format(long), { width = 30 }), {
    "   a   █     1  one two three",
    "                four five six",
  })
  eq(lines(("journey\n%s: 1: b"):format(long), { width = 30 }), {
    "   one two three   █     1  b",
    "   four five six",
  })
  eq(lines(("journey\n%s: 1: %s"):format(long, long), { width = 42 }), {
    "   one two three   █     1  one two three",
    "   four five six            four five six",
  })
end

return T
