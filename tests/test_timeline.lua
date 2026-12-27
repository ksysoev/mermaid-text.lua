-- Timelines: what the parser (lua/mermaid_text/timeline.lua) reads, and how a timeline is laid out
-- (lua/mermaid_text/timeline_layout.lua). More drawings are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read
local timeline = require("mermaid_text.timeline")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- The sections of a timeline in short: { name or false, { period, event, ... }, ... }, the lines of a text joined
-- by "|".
local function sections(source)
  local parsed, err = timeline.parse(assert(read(source, neovim)).lines, neovim)
  assert(parsed, err and err.message)
  local found = {}
  for index, section in ipairs(parsed.sections) do
    found[index] = { section.name and table.concat(section.name, "|") or false }
    for _, period in ipairs(section.periods) do
      local texts = { table.concat(period.name, "|") }
      for _, event in ipairs(period.events) do
        table.insert(texts, table.concat(event, "|"))
      end
      table.insert(found[index], texts)
    end
  end
  return found
end

T["reads"] = MiniTest.new_set()

-- { name, lines after the keyword, sections }
local READS = {
  { "a period with events", "a : b : c", { { false, { "a", "b", "c" } } } },
  { "events on lines of their own", "a\n : b\n: c : d", { { false, { "a", "b", "c", "d" } } } },
  { "periods without events", "a\nb", { { false, { "a" }, { "b" } } } },
  { "a period that is there twice", "a : b\na : c", { { false, { "a", "b" }, { "a", "c" } } } },
  {
    "sections, also empty and repeated ones",
    "a\nsection b\nsection c d\ne : f\nsection b\ng",
    { { false, { "a" } }, { "b" }, { "c d", { "e", "f" } }, { "b", { "g" } } },
  },
  { "an event on the line of a section", "a\nsection b : c\n : d", { { false, { "a", "c", "d" } }, { "b" } } },
  { "colons in events", "a : b:c : d::e : https://f.g/h", { { false, { "a", "b:c", "d::e", "https://f.g/h" } } } },
  { "keywords in any case", "TITLE t\nSection a\nb", { { "a", { "b" } } } },
  {
    "words that start like keywords",
    "titles : a\nsections\ntimelines",
    {
      { false, { "titles", "a" }, { "sections" }, { "timelines" } },
    },
  },
  { "line breaks and entity codes", "a<br/>b #35;1 : c<BR>d #amp; e", { { false, { "a|b #1", "c|d & e" } } } },
  { "an entity code at the start", "#35;1 : a", { { false, { "#1", "a" } } } },
  { "comments", "%% x\na : b %% y\n\n # z\nc # d : e\nf : #g", { { false, { "a", "b" }, { "c" }, { "f", "#g" } } } },
  { "quotes and brackets", '"a" : [b](c) "d', { { false, { '"a"', '[b](c) "d' } } } },
  {
    "wide white space",
    "\194\160a\194\160:\194\160b\n\227\128\128c\227\128\128:\227\128\128d\227\128\128",
    { { false, { "a", "b" }, { "c", "d" } } },
  },
  { "carriage returns", "a : b\r\n : c\r", { { false, { "a", "b", "c" } } } },
  { "classes", "section s:::x\na:::x : b:::y : c :::z\n:::x\nd:::x", { { "s", { "a", "b", "c" }, { "d" } } } },
  { "a class before the `:` of an event", "a:::x: b\nc:::x:::y # d", { { false, { "a", "b" }, { "c" } } } },
  { "a period with the name of a keyword", "Section : a", { { false, { "Section", "a" } } } },
  { "icons", "a : fa:fa-car b\n::icon(mdi:c)", { { false, { "a", "fa:fa-car b" } } } },
  {
    "styling statements",
    'a : b\nclassDef x fill:#f00\nclass a x\nstyle a fill:#f00,color: red\nstyle c stroke-width:2px\nclick a "https://d.e" "f" _blank\nclick a call g()\nclick Another "https://d.e"',
    { { false, { "a", "b" } } },
  },
  {
    "periods that only start like a styling statement",
    'style guide : a\nclass notes\nclick the "Save" button : b\nstyle guide update: c\nclassDef syntax added : d',
    {
      {
        false,
        { "style guide", "a" },
        { "class notes" },
        { 'click the "Save" button', "b" },
        { "style guide update", "c" },
        { "classDef syntax added", "d" },
      },
    },
  },
}

for _, case in ipairs(READS) do
  T["reads"][case[1]] = function()
    eq(sections("timeline\n" .. case[2]), case[3])
  end
end

T["reads"]["the line of the keyword"] = function()
  local expected = { { false, { "a", "b" } } }
  for _, header in ipairs({
    "timeline",
    "timeline LR",
    "timeline TD",
    "timeline\ttd ",
    "timeline-beta lr",
    "\n  timeline",
  }) do
    eq({ header, sections(header .. "\na : b") }, { header, expected })
  end
  eq(sections("timeline a : b"), expected)
  eq(sections("timeline LR a : b"), expected)
  eq(sections("timeline LRx\na"), { { false, { "LRx" }, { "a" } } })
end

T["fails"] = MiniTest.new_set()

-- { name, lines after the keyword, kind, message }
local FAILS = {
  { "a `:` without white space", "a\nb :c", "syntax", 'line 3: cannot parse ":c"' },
  { "a `:` after a `:`", "a : : b", "syntax", 'line 2: cannot parse ": : b"' },
  { "text after a class", "a:::x b : c", "syntax", 'line 2: cannot parse ":::x b : c"' },
  { "an event of white space", "a : ", "syntax", 'line 2: cannot parse ": "' },
  { "an event without a text", "a :", "syntax", "line 2: an event has no text" },
  { "an event before the periods", "section a\n : b", "syntax", "line 3: an event has no time period before it" },
  { "a title without a text", "a\ntitle", "syntax", "line 3: a title has no text" },
  { "a section without a name", "section\n\na", "syntax", "line 2: a section has no text" },
  { "a second keyword", "a\ntimeline TD", "syntax", "line 3: `timeline` starts the diagram and comes only once" },
  { "nothing to draw", "title a", "syntax", "the timeline has no time periods" },
  {
    "a title on the line below",
    "title\na",
    "unsupported",
    "line 2: a title with its text on the line below is not supported yet",
  },
  {
    "a section on the line below",
    "section\na",
    "unsupported",
    "line 2: a section with its text on the line below is not supported yet",
  },
  {
    "an event on the line below",
    "a :\nb",
    "unsupported",
    "line 2: an event with its text on the line below is not supported yet",
  },
  { "markdown in an event", 'a : "`b`"', "unsupported", "line 2: markdown strings are not supported yet" },
  { "markdown in a period", '"`a`" : b', "unsupported", "line 2: markdown strings are not supported yet" },
  { "markdown in a title", 'title "`a`"\nb', "unsupported", "line 2: markdown strings are not supported yet" },
  { "a blank event", "a : <br>", "unsupported", "line 2: an event has no text" },
}

for _, case in ipairs(FAILS) do
  T["fails"][case[1]] = function()
    local diagram, err = mermaid.render("timeline\n" .. case[2], { measure = neovim })
    eq({ diagram, err }, { nil, { kind = case[3], message = case[4] } })
  end
end

T["draws"] = MiniTest.new_set()

-- { name, width, lines after the keyword, rows }
local DRAWINGS = {
  {
    "long events aligned under their first line",
    40,
    "2002 : The first of the events is a rather long one : A short one\n2004 : Another",
    {
      "●─ 2002 ── The first of the events is a",
      "│          rather long one",
      "│",
      "│          A short one",
      "│",
      "●─ 2004 ── Another",
    },
  },
  {
    "long names in half of the room",
    27,
    "A period with a long name : An event with a long text\nB : c",
    {
      "●─ A period ─── An event",
      "│  with a       with a",
      "│  long name    long text",
      "│",
      "●─ B ────────── c",
    },
  },
  {
    "long names in the room that short events leave",
    27,
    "A period with a long name : b",
    { "●─ A period with a ── b", "│  long name" },
  },
  { "names without events", 12, "A long name", { "●─ A long", "│  name" } },
  {
    "long headings",
    12,
    "title A long title\nsection A long name\na",
    { "A long title", "", "A long name", "●─ a" },
  },
  {
    "periods before the first section",
    80,
    "a\nsection b\nc\nsection d",
    { "●─ a", "", "b", "●─ c", "", "d" },
  },
  { "characters of two cells", 15, "日本語 : 日本語", { "●─ 日本 ── 日本", "│  語      語" } },
}

for _, case in ipairs(DRAWINGS) do
  T["draws"][case[1]] = function()
    local diagram = assert(mermaid.render("timeline\n" .. case[3], { measure = neovim, width = case[2] }))
    eq(diagram.lines, case[4])
    eq(diagram.width <= case[2], true)
  end
end

T["draws"]["the title of the timeline rather than that of the front matter"] = function()
  local front = "---\ntitle: a\n---\ntimeline\n"
  eq(assert(mermaid.render(front .. "b")).lines, { "a", "●─ b" })
  eq(assert(mermaid.render(front .. "title c\ntitle d<br>e\nb")).lines, { "d", "e", "●─ b" })
end

T["draws"]["a title with colons"] = function()
  eq(assert(mermaid.render("timeline\ntitle a: b:::c\nd")).lines, { "a: b:::c", "●─ d" })
end

T["draws"]["both directions alike"] = function()
  local rest = "\nsection a\nb : c : d"
  local expected = assert(mermaid.render("timeline" .. rest)).lines
  eq(assert(mermaid.render("timeline LR" .. rest)).lines, expected)
  eq(assert(mermaid.render("timeline TD" .. rest)).lines, expected)
end

T["draws"]["the kinds of its parts"] = function()
  local kinds = {}
  for _, chunk in ipairs(assert(mermaid.render("timeline\na : b")).chunks[1]) do
    if chunk[1]:find("%S") then
      table.insert(kinds, { vim.trim(chunk[1]), chunk[2] })
    end
  end
  eq(kinds, { { "●", "node" }, { "─", "edge" }, { "a", "node" }, { "──", "edge" }, { "b", "text" } })
end

T["the width"] = MiniTest.new_set()

T["the width"]["is never exceeded, down to the least"] = function()
  local source = "timeline\ntitle A long title\nsection A long section\nJanuary : A long event : 日本語\nMay"
  for width = 15, 60 do
    local diagram = assert(mermaid.render(source, { width = width }))
    eq({ width, diagram.width <= width }, { width, true })
  end
  local diagram, err = mermaid.render(source, { width = 14 })
  local message = "too large to draw (the timeline needs a width of 15)"
  eq({ diagram, err }, { nil, { kind = "too_large", message = message } })
end

T["the width"]["of short texts needs less"] = function()
  eq(assert(mermaid.render("timeline\na : b", { width = 9 })).lines, { "●─ a ── b" })
  eq(select(2, mermaid.render("timeline\na : b", { width = 8 })).kind, "too_large")
end

T["the width"]["is not exceeded by texts that take no cells"] = function()
  eq(select(2, mermaid.render("timeline\nLongname : #8203;", { width = 10 })).kind, "too_large")
  eq(assert(mermaid.render("timeline\nLongname : #8203;", { width = 11 })).width, 11)
end

T["the width"]["may be very large"] = function()
  eq(assert(mermaid.render("timeline\na : b", { width = 1e300 })).lines, { "●─ a ── b" })
end

T["is not drawn when a point is not one cell wide"] = function()
  local wide = {
    chars = neovim.chars,
    width = function(text)
      return neovim.width(text) + select(2, text:gsub("●", ""))
    end,
  }
  eq(select(2, mermaid.render("timeline\na", { measure = wide })).kind, "glyph_width")
end

return T
