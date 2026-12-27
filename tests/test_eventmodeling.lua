-- Event modeling diagrams: what the parser (lua/mermaid_text/eventmodeling.lua) reads, and how the frames and their
-- links are laid out (lua/mermaid_text/eventmodeling_layout.lua) in the width they are given. More drawings are in
-- tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local eventmodeling = require("mermaid_text.eventmodeling")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

---@param source string
---@return mermaid_text.EventModel
local function parse(source)
  local text = assert(read(source, neovim))
  local model, err = eventmodeling.parse(text.lines, neovim)
  return assert(model, err and err.message)
end

-- A model in short: "id kind lane/name <sources: data|data" for each frame.
local function outline(source)
  local model = parse(source)
  local found = {}
  for index, frame in ipairs(model.frames) do
    local sources = {}
    for at, from in ipairs(frame.sources) do
      sources[at] = model.frames[from].id
    end
    local text = ("%s %s %s/%s"):format(frame.id, frame.kind, model.lanes[frame.lane], frame.name)
    text = text .. (#sources > 0 and " <" .. table.concat(sources, ",") or "")
    found[index] = text .. (#frame.data > 0 and ": " .. table.concat(frame.data, "|") or "")
  end
  return found
end

local function lines(source, opts)
  local diagram, err = mermaid.render(source, opts)
  return assert(diagram, err and err.message).lines
end

T["reads"] = MiniTest.new_set()

local UI, STATE, EVENTS = "UI/Automation", "Command/Read Model", "Events"

-- { name, lines after the keyword, outline }
local READS = {
  {
    "every kind, short and long",
    "tf 1 ui A\ntf 2 pcr B\ntf 3 processor C\ntf 4 cmd D\ntf 5 command E\ntf 6 rmo F\ntf 7 readmodel G\ntf 8 evt H\ntf 9 event I",
    {
      "1 ui " .. UI .. "/A",
      "2 pcr " .. UI .. "/B",
      "3 pcr " .. UI .. "/C",
      "4 cmd " .. STATE .. "/D <3",
      "5 cmd " .. STATE .. "/E <3",
      "6 rmo " .. STATE .. "/F <3",
      "7 rmo " .. STATE .. "/G <3",
      "8 evt " .. EVENTS .. "/H <7",
      "9 evt " .. EVENTS .. "/I <7",
    },
  },
  {
    "long words of frames, and reset frames",
    "timeframe 01 ui A\nresetframe 02 cmd B\nrf 03 evt C\ntf 04 rmo D",
    { "01 ui " .. UI .. "/A", "02 cmd " .. STATE .. "/B", "03 evt " .. EVENTS .. "/C", "04 rmo " .. STATE .. "/D <03" },
  },
  {
    "sources, each once and in the order of the frames",
    "tf 1 ui A\ntf 2 cmd B\nrf 3 evt C ->> 2 ->>1 ->> 2",
    { "1 ui " .. UI .. "/A", "2 cmd " .. STATE .. "/B <1", "3 evt " .. EVENTS .. "/C <1,2" },
  },
  {
    "sources that are not there or come later, which draw nothing",
    "tf 1 ui A\ntf 2 cmd B ->> 3 ->> 9\ntf 3 evt C",
    { "1 ui " .. UI .. "/A", "2 cmd " .. STATE .. "/B", "3 evt " .. EVENTS .. "/C <2" },
  },
  {
    "numbers as text",
    "tf 0 ui A\ntf 00 ui B\ntf 000 cmd C ->> 0",
    { "0 ui " .. UI .. "/A", "00 ui " .. UI .. "/B", "000 cmd " .. STATE .. "/C <0" },
  },
  {
    "namespaces, one lane for each and group",
    "tf 1 evt B.X\ntf 2 evt Y\ntf 3 evt A.X\ntf 4 cmd B.Z\ntf 5 evt B.W\ntf 6 pcr a.b.c\ntf 7 ui A.V",
    {
      "1 evt Stream: B/X",
      "2 evt Events/Y <1",
      "3 evt Stream: A/X <2",
      "4 cmd C/RM: B/Z <3",
      "5 evt Stream: B/W <4",
      "6 pcr UI/Automation/a.b.c <5",
      "7 ui UI/A: A/V <6",
    },
  },
  {
    "inline data, to the last closer",
    "tf 1 ui A { a: {} } \ntf 2 ui B \"it's\"\ntf 3 ui C '#quot;c#quot;'\ntf 4 ui D {}\ntf 5 ui E `json`{ e }",
    {
      "1 ui " .. UI .. "/A: a: {}",
      "2 ui " .. UI .. "/B: it's",
      "3 ui " .. UI .. '/C: "c"',
      "4 ui " .. UI .. "/D",
      "5 ui " .. UI .. "/E: e",
    },
  },
  {
    "data blocks, before and after their frames",
    "data A `json` {\n\n    x:\n      y\n\n    z\n\n}\ntf 1 ui F [[A]] { inline }\ntf 2 ui G [[B]]\ntf 3 ui H [[C]] { inline }\ndata B {\n\ta\n\t\tb\n}\ndata B {\n  other\n}",
    { "1 ui " .. UI .. "/F: x:|  y||z", "2 ui " .. UI .. "/G: a|    b", "3 ui " .. UI .. "/H: inline" },
  },
  {
    "all lines of a data block as data",
    "tf 1 ui F [[A]]\ndata A {\n  %% a\n  accTitle: b\n  c // d\n  }\n  style e fill:#fff\n}",
    { "1 ui " .. UI .. "/F: %% a|accTitle: b|c // d|}|style e fill:#fff" },
  },
  {
    "comments",
    "tf 1 ui A // a\n/* tf 2 ui B\n*/ tf 3 ui C /* c */ { d } %% e\n%% f",
    { "1 ui " .. UI .. "/A", "3 ui " .. UI .. "/C: d" },
  },
  {
    "statements without lines of their own",
    "tf 1 ui A tf 2\ncmd\n\tB\n->>\n1 tf 3 evt N . C",
    { "1 ui " .. UI .. "/A", "2 cmd " .. STATE .. "/B <1", "3 evt Stream: N/C <2" },
  },
  {
    "what Mermaid does not draw either",
    "entity A\nentity N.A\ntf 1 ui A\nnote 1 `md` {\n  text\n}\ngwt 1 given evt B cmd C when ui D then evt E rmo F\ngwt 1 given evt B\nthen evt E",
    { "1 ui " .. UI .. "/A" },
  },
  {
    "styling, which is ignored",
    'classDef a fill:#f00\ntf 1 ui A:::a\nclass A a\nstyle A fill:#f00\nlinkStyle 0 stroke:red\nclick A "https://a.b"\n'
      .. 'link A: B @ https://a.b\nlinks A: {"a": "b"}\ntf 2 ui B::icon(fa:fa-user) { b }:::a',
    { "1 ui " .. UI .. "/A", "2 ui " .. UI .. "/B: b" },
  },
}

for _, case in ipairs(READS) do
  T["reads"][case[1]] = function()
    eq(outline("eventmodeling\n" .. case[2]), case[3])
  end
end

T["reads"]["`%%` in inline data and in a comment as text"] = function()
  eq(outline("eventmodeling\n/* 5 %% a */ tf 1 ui A 'x %% y' %% b\ntf 2 ui B {x %% y}\n %% c\naccDescr {\n d\n}"), {
    "1 ui " .. UI .. "/A: x %% y",
    "2 ui " .. UI .. "/B: x %% y",
  })
end

T["reads"]["comments with what is skipped in other places"] = function()
  local one = { "1 ui " .. UI .. "/A" }
  eq(outline("eventmodeling /* 5 %% a */ tf 1 ui A"), one)
  eq(outline("eventmodeling tf 1 ui A 'x %% y'"), { one[1] .. ": x %% y" })
  eq(outline("eventmodeling\n/*\ntf 2 cmd B\n%% old one */\ntf 1 ui A"), one)
  eq(outline("eventmodeling\n/*\naccDescr { x\n*/\ntf 1 ui A"), one)
  eq(outline("eventmodeling\n%%{init: {\n 'a': 1}\n}%% tf 1 ui A\n  AccTitle: b\n%%{c"), one)
  eq(outline("%%{init: {}}%% eventmodeling %%{a}%%\ntf 1 ui A"), one)
end

T["reads"]["directives anywhere, and blocks of YAML, as nothing"] = function()
  local source = "eventmodeling\ntf 1 ui A { a %%{init: {}}%% b } %%{x}%%\n---\ntf 3 ui C\n--- tf 2 ui B [[D]]\n"
    .. "data D {\nc%%{\n}\n}%%d\n%% e\n}"
  eq(outline(source), { "1 ui " .. UI .. "/A: a  b", "2 ui " .. UI .. "/B: c||d|%% e" })
  local start = os.clock()
  parse("eventmodeling\n" .. ("%%{\n"):rep(20000) .. "tf 1 ui A")
  -- It took 4 seconds.
  eq(os.clock() - start < 2, true)
end

T["reads"]["a diagram that is indented as a whole"] = function()
  local spaces = "\194\160\194\160"
  local wide = ("%seventmodeling\n%stf 1 ui A [[D]]\n%sdata D {\na\n%s}"):format(spaces, spaces, spaces, spaces)
  eq(outline(wide), { "1 ui " .. UI .. "/A: a" })
  local source = "  eventmodeling\n  tf 1 ui A [[D]]\n  data D {\n    a: {\n    }\n  }\n  tf 2 ui B"
  eq(outline(source), { "1 ui " .. UI .. "/A: a: {|}", "2 ui " .. UI .. "/B" })
end

T["reads"]["tabs after wide characters"] = function()
  eq(
    parse("eventmodeling tf 1 ui A [[D]]\ndata D {\néé\tx\n語\tx\nab\tx\n}").frames[1].data,
    { "éé  x", "語  x", "ab  x" }
  )
end

T["reads"]["many statements after many blanks in linear time"] = function()
  local start = os.clock()
  parse("eventmodeling\n" .. (" "):rep(20000) .. ("entity A "):rep(20000) .. "tf 1 ui A")
  -- It took 14 seconds.
  eq(os.clock() - start < 4, true)
end

T["reads"]["long lines of data in linear time"] = function()
  local count = 100000
  for _, text in ipairs({ ("a"):rep(count), "x" .. (" "):rep(count) .. "y", ("\t"):rep(count) .. "y" }) do
    local start = os.clock()
    parse("eventmodeling\ntf 1 ui A [[D]] \ndata D {\n" .. text .. "\n}")
    -- It took a minute.
    eq(os.clock() - start < 5, true)
  end
end

T["reads"]["a title after something else on its line"] = function()
  eq(parse("eventmodeling title My #35;1 %% c\ntf 1 ui A").title, "My #1")
  eq(parse("eventmodeling title a\ntf 1 ui A title b").title, "b")
  eq(parse("eventmodeling\n/* c */ title a\ntf 1 ui A title").title, "a")
  eq(parse("eventmodeling title\ntf 1 ui A").title, nil)
  eq(parse("eventmodeling accTitle: a\ntf 1 ui A accDescr: b\ntf 2 ui B accDescr { c\n d } tf 3 ui C").title, nil)
end

T["reads"]["the lanes from the top"] = function()
  local model = parse("eventmodeling\ntf 1 evt B.X\ntf 2 evt Y\ntf 3 evt A.X\ntf 4 cmd B.Z\ntf 5 ui U")
  eq(model.lanes, { "UI/Automation", "C/RM: B", "Events", "Stream: B", "Stream: A" })
end

T["errors"] = MiniTest.new_set()

-- { name, lines after the keyword, message }
local ERRORS = {
  { "an unknown statement", "tf 1 ui A\nfoo bar", 'line 3: cannot parse "foo bar"' },
  { "a frame without a kind", "tf 1 A", 'line 2: cannot parse "tf 1 A"' },
  { "a frame without a name", "tf 1 ui\ntf 2 cmd B", 'line 2: cannot parse "tf 1 ui"' },
  { "a word of the syntax as a name", "tf 1 ui data", 'line 2: cannot parse "tf 1 ui data"' },
  { "a number of four digits", "tf 0001 ui A", 'line 2: cannot parse "tf 0001 ui A"' },
  { "a name that ends with a dot", "tf 1 ui A.", 'line 2: cannot parse "tf 1 ui A."' },
  { "a source without a number", "tf 1 ui A ->> B", 'line 2: cannot parse "tf 1 ui A ->> B"' },
  { "a reference that is not closed", "tf 1 ui A [[B]", 'line 2: cannot parse "tf 1 ui A [[B]"' },
  { "an unknown type of data", "tf 1 ui A `xml`{ a }", 'line 2: cannot parse "tf 1 ui A `xml`{ a }"' },
  { "a type without data", "tf 1 ui A `json`", 'line 2: cannot parse "tf 1 ui A `json`"' },
  { "inline data of several lines", "tf 1 ui A {\n  a\n}", 'line 2: cannot parse "{"' },
  { "a data block that is not closed", "data A {\n  a\n  }", 'line 2: cannot parse "data A {"' },
  { "a data block on one line", "data A { a }", 'line 2: cannot parse "data A { a }"' },
  { "a comment that is not closed", "tf 1 ui A\n/* a", 'line 3: cannot parse "/* a"' },
  { "a title on a line of its own", "title a\ntf 1 ui A", 'line 2: cannot parse "title a"' },
  { "a specification without its end", "gwt 1 given ui A", 'line 2: cannot parse "gwt 1 given ui A"' },
  { "two frames of one number", "tf 1 ui A\nrf 1 ui B", "line 3: there are two frames 1" },
  { "no frames", "entity A", "the diagram has no frames" },
}

for _, case in ipairs(ERRORS) do
  T["errors"][case[1]] = function()
    eq({ mermaid.render("eventmodeling\n" .. case[2]) }, { nil, { kind = "syntax", message = case[3] } })
  end
end

T["errors"]["a frame that comes from itself, which Mermaid draws"] = function()
  local message = "line 3: frames that come from themselves are not supported yet"
  eq(
    { mermaid.render("eventmodeling\ntf 1 ui A\ntf 2 ui B ->> 1 ->> 2") },
    { nil, { kind = "unsupported", message = message } }
  )
end

T["draws"] = MiniTest.new_set()

T["draws"]["links past other boxes of the lane, which pass over other links"] = function()
  eq(lines("eventmodeling tf 1 ui A tf 2 cmd B tf 3 cmd C rf 4 ui D ->> 1 ->> 3"), {
    "              │ ┌───────────┐                            ┌─────────┐",
    "UI/Automation │ │ 1 ui      ├─────────────────────┬─────►│ 4 ui    │",
    "              │ │ A         │                     │      │ D       │",
    "              │ └────┬─┬────┘                     │      └─────────┘",
    "┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄│┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄",
    "              │      │ └────────────────────────┐ │",
    "              │      │                          ▼ │",
    "              │      │         ┌─────────┐  ┌─────┴───┐",
    "Command/Read  │      └────────►│ 2 cmd   │  │ 3 cmd   │",
    "Model         │                │ B       │  │ C       │",
    "              │                └─────────┘  └─────────┘",
  })
end

T["draws"]["the numbers of frames in another band whole"] = function()
  local found = {}
  local source = "eventmodeling tf 001 ui A tf 002 cmd B ->> 001 tf 003 cmd C ->> 001 tf 004 cmd D ->> 001"
  for _, line in ipairs(lines(source, { width = 30 })) do
    found[#found + 1] = line:match("► (.*)$")
  end
  eq(found, { "002", "003", "004" })
end

T["draws"]["data as deep as it is written, when it fits"] = function()
  local source = ("eventmodeling tf 1 evt A [[D]]\ndata D {\na\n%sb\n%sc\n%sd e\n}"):format(
    (" "):rep(16),
    (" "):rep(20),
    (" "):rep(28)
  )
  local found = {}
  for index, line in ipairs(lines(source)) do
    found[index] = line:match("│ │ (.-)%s*│$") or ""
  end
  eq({ unpack(found, 5, 9) }, { "a", (" "):rep(16) .. "b", (" "):rep(20) .. "c", (" "):rep(15) .. "d e", "" })
end

T["draws"]["a data block that many frames share only up to the limit"] = function()
  local source = { "eventmodeling\ndata D {\n" .. ("some data\n"):rep(3000) .. "}" }
  for index = 1, 200 do
    source[index + 1] = ("tf %d evt A [[D]]"):format(index)
  end
  local start = os.clock()
  local message = "too large to draw (3005 rows)"
  eq({ mermaid.render(table.concat(source, "\n")) }, { nil, { kind = "too_large", message = message } })
  eq(os.clock() - start < 3, true)
end

T["draws"]["the title of the diagram, or that of the front matter"] = function()
  eq(lines("---\ntitle: a\n---\neventmodeling title b\ntf 1 evt A")[1]:match("%S+"), "b")
  eq(lines("---\ntitle: a\n---\neventmodeling\ntf 1 evt A")[1]:match("%S+"), "a")
  eq(#lines("eventmodeling title one two three four five six\ntf 1 evt A", { width = 21 }), 2 + 4)
end

T["draws"]["a long title without a long pause"] = function()
  -- Moving the drawing once for each line would take far longer than the 3 seconds.
  local source = "---\ntitle: " .. ("word "):rep(80000) .. "\n---\neventmodeling\ntf 1 evt A"
  local start = vim.uv.hrtime()
  local diagram = assert(mermaid.render(source, { width = 80, limits = { eventmodeling = { rows = 6000 } } }))
  local elapsed = (vim.uv.hrtime() - start) / 1e6
  eq(diagram.height, 5000 + 4)
  if elapsed > 3000 then
    error(("rendering took %.0f ms"):format(elapsed), 0)
  end
end

T["opts.width"] = MiniTest.new_set()

T["opts.width"]["has to fit the lanes and a frame"] = function()
  local source = "eventmodeling\ntf 1 cmd A_long_name_that_wraps { and data: too }"
  local message = "too large to draw (the event model needs a width of 26)"
  eq({ mermaid.render(source, { width = 25 }) }, { nil, { kind = "too_large", message = message } })
  eq(lines(source, { width = 26 }), {
    "             │ ┌─────────┐",
    "Command/Read │ │ 1 cmd   │",
    "Model        │ │ A_long_ │",
    "             │ │ name_th │",
    "             │ │ at_wrap │",
    "             │ │ s       │",
    "             │ ├─────────┤",
    "             │ │ and     │",
    "             │ │ data:   │",
    "             │ │ too     │",
    "             │ └─────────┘",
  })
end

T["opts.width"]["leaves a drawing that fits as it is"] = function()
  local source = "eventmodeling\ntf 1 ui A\ntf 2 cmd B"
  for _, width in ipairs({ 1000, 2 ^ 31, 2 ^ 53, 2 ^ 63, 1e300 }) do
    eq(mermaid.render(source, { width = width }), mermaid.render(source))
  end
end

T["opts.width"]["continues twelve frames in bands with all lanes"] = function()
  local names = { "Cart", "AddItem", "Added", "Items" }
  local kinds = { "ui", "cmd", "evt", "rmo" }
  local source = { "eventmodeling" }
  for index = 1, 12 do
    local at = (index - 1) % 4 + 1
    source[index + 1] = ("tf %02d %s %s"):format(index, kinds[at], names[at])
  end
  local rows = lines(table.concat(source, "\n"), { width = 80 })
  local bands = {}
  for _, line in ipairs(rows) do
    for _, lane in ipairs({ "UI/Automation", "Command/Read", "Events" }) do
      if line:sub(1, #lane) == lane then
        bands[lane] = (bands[lane] or 0) + 1
      end
    end
  end
  eq(bands, { ["UI/Automation"] = 3, ["Command/Read"] = 3, Events = 3 })
end

-- What the arrows of a drawing say, read from its cells: "from>to" for each link, in the order of the text. A line passes
-- over another where their glyphs do not join.
local SIDES = {
  ["│"] = "ud",
  ["─"] = "lr",
  ["┌"] = "dr",
  ["┐"] = "dl",
  ["└"] = "ur",
  ["┘"] = "ul",
  ["├"] = "udr",
  ["┤"] = "udl",
  ["┬"] = "dlr",
  ["┴"] = "ulr",
  ["┼"] = "udlr",
  ["►"] = "lr",
  ["▼"] = "ud",
  ["▲"] = "ud",
}
local STEPS = { u = { 0, -1 }, d = { 0, 1 }, l = { -1, 0 }, r = { 1, 0 } }
local BACK = { u = "d", d = "u", l = "r", r = "l" }

local function links_drawn(rows)
  local cells = {}
  for y, row in ipairs(rows) do
    cells[y] = neovim.chars(row)
  end
  local function at(x, y)
    return cells[y] and cells[y][x] or " "
  end
  -- The boxes, and the frame each cell of their borders belongs to.
  local border = {}
  for y in ipairs(cells) do
    for x in ipairs(cells[y]) do
      local id = at(x, y) == "┌" and table.concat(cells[y + 1] or {}, "", x, math.min(x + 9, #(cells[y + 1] or {})))
      id = id and (id:match("^│ (%d+) %l%l%l? ") or id:match("^├ (%d+) %l%l%l? "))
      if id then
        local right, bottom = x, y
        while at(right, y) ~= "┐" do
          right = right + 1
        end
        while at(x, bottom) ~= "└" do
          bottom = bottom + 1
        end
        for step = x, right do
          border[y * 1000 + step], border[bottom * 1000 + step] = id, id
        end
        for step = y, bottom do
          border[step * 1000 + x], border[step * 1000 + right] = id, id
        end
      end
    end
  end
  local function number_from(x, y, step)
    local digits = {}
    x = x + 2 * step
    while at(x, y):match("[%d, ]") and not (at(x, y) == " " and at(x + step, y) == " ") do
      table.insert(digits, step < 0 and 1 or #digits + 1, at(x, y))
      x = x + step
    end
    return vim.trim(table.concat(digits))
  end
  local found = {}
  local function trace(x, y, way, to, seen)
    x, y = x + STEPS[way][1], y + STEPS[way][2]
    if border[y * 1000 + x] then
      found[border[y * 1000 + x] .. ">" .. to] = true
      return
    end
    local sides = SIDES[at(x, y)] or ""
    if not sides:find(BACK[way]) then
      -- Another line passes over this one, or the drawing is torn.
      assert(sides ~= "" or at(x, y) == "┄", ("torn at %d, %d"):format(x, y))
      return trace(x, y, way, to, seen)
    end
    if seen[y * 1000 + x] then
      return
    end
    seen[y * 1000 + x] = true
    if (at(x, y) == "┐" or at(x, y) == "┤") and way == "u" and at(x - 1, y) == " " then
      found[number_from(x, y, -1) .. ">" .. to] = true
      sides = sides:gsub("l", "")
    end
    for side in sides:gmatch(".") do
      if side ~= BACK[way] then
        trace(x, y, side, to, seen)
      end
    end
  end
  for y in ipairs(cells) do
    for x in ipairs(cells[y]) do
      local head = at(x, y)
      local way = head == "►" and "l" or head == "▼" and "u" or head == "▲" and "d"
      local box = way and border[(y - STEPS[way][2]) * 1000 + x - STEPS[way][1]]
      if box then
        trace(x, y, way, box, {})
      elseif way then
        -- The end of a link to another band: up along its line to the box.
        local up = y
        while not border[up * 1000 + x - 1] do
          up = up - 1
        end
        for id in number_from(x, y, 1):gmatch("%d+") do
          found[border[up * 1000 + x - 1] .. ">" .. id .. " out"] = true
        end
      end
    end
  end
  return found
end

T["opts.width"]["is never exceeded, and every link joins its two frames"] = function()
  -- The same numbers in every run.
  local seed = 39
  local function random(most)
    seed = (seed * 16807) % 2147483647
    return seed % most + 1
  end
  local kinds = { "ui", "pcr", "cmd", "rmo", "evt", "evt" }
  local spaces = { "", "", "", "N.", "Space." }
  local data = { "", "", "", " { a: b }", " { some longer data that has to wrap somewhere }" }
  for run = 1, 300 do
    local source = { "eventmodeling" }
    local count = random(run % 10 == 0 and 40 or 9)
    local base = run % 2 == 0 and 100 or 0
    for index = 1, count do
      local text = {
        ("%s %d %s %s%s"):format(
          random(6) == 1 and "rf" or "tf",
          base + index,
          kinds[random(#kinds)],
          spaces[random(#spaces)],
          ("Name"):rep(random(4))
        ),
      }
      if index > 1 and random(3) == 1 then
        for _ = 1, random(4) do
          text[#text + 1] = (" ->> %d"):format(base + random(index - 1))
        end
      end
      source[index + 1] = table.concat(text) .. data[random(#data)]
    end
    local text = table.concat(source, "\n")
    local width = 30 + random(120)
    local diagram = assert(mermaid.render(text, { width = width }))
    eq({ text, width, diagram.width <= width }, { text, width, true })
    local found = links_drawn(diagram.lines)
    -- An end in another band has one of its own at the other side.
    for link in pairs(vim.deepcopy(found)) do
      local plain = link:match("^(.*) out$")
      if plain then
        eq({ text, width, link, found[plain] }, { text, width, link, true })
        found[link] = nil
      end
    end
    local expected = {}
    local model = parse(text)
    for _, frame in ipairs(model.frames) do
      for _, from in ipairs(frame.sources) do
        expected[model.frames[from].id .. ">" .. frame.id] = true
      end
    end
    eq({ text, width, found }, { text, width, expected })
  end
end

return T
