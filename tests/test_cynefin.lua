-- Cynefin diagrams: what the parser (lua/mermaid_text/cynefin.lua) reads, and how a diagram is laid out
-- (lua/mermaid_text/cynefin_layout.lua) in a width. More drawings are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local cynefin = require("mermaid_text.cynefin")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local DOMAINS = { "complex", "complicated", "chaotic", "clear", "confusion" }

-- The diagram of `source` in short: "domain: item | item" for each domain with items, "from > to: label" for each
-- transition, where "/" is a line break, and the title.
local function outline(source)
  local model, err = cynefin.parse(assert(read(source, neovim)).lines, neovim)
  assert(model, err and err.message)
  local found = {}
  for _, domain in ipairs(DOMAINS) do
    local items = vim.tbl_map(function(item)
      return table.concat(item, "/")
    end, model.items[domain])
    if #items > 0 then
      found[#found + 1] = domain .. ": " .. table.concat(items, " | ")
    end
  end
  for _, transition in ipairs(model.transitions) do
    local label = transition.label and ": " .. table.concat(transition.label, "/") or ""
    found[#found + 1] = transition.from .. " > " .. transition.to .. label
  end
  return found, model.title
end

local function render(source, width, limits)
  return mermaid.render(source, { measure = neovim, width = width, limits = limits })
end

local function draw(source, width)
  local diagram, err = render(source, width)
  return assert(diagram, err and err.message).lines
end

-- The rows below the grid.
local function list(source, width)
  local lines = draw(source, width)
  for index = #lines, 1, -1 do
    if lines[index] == "" then
      return vim.list_slice(lines, index + 1)
    end
  end
  return {}
end

T["reads"] = MiniTest.new_set()

-- { name, lines after the keyword, domains and transitions, title }
local READS = {
  {
    "items on the line of their domain and below",
    'complex "a" \'b\'\n  "c"\n\n\t"d"\nclear\n"e"',
    { "complex: a | b | c | d", "clear: e" },
  },
  {
    "several domains on a line",
    'complex "a" clear "b" chaotic confusion"c"',
    { "complex: a", "clear: b", "confusion: c" },
  },
  {
    "names without white space after them",
    'complex"a"\'b\'complicated"c"\nclear-->complex:""\ncomplicated-->chaotic:"d"',
    { "complex: a | b", "complicated: c", "clear > complex", "complicated > chaotic: d" },
  },
  { "domains without items", "complex\ncomplicated\nclear chaotic", {} },
  { "the last one of a domain", 'clear "a" "b"\ncomplex "c"\nclear "d"', { "complex: c", "clear: d" } },
  { "a repeated domain without items", 'clear "a"\nclear', {} },
  {
    "transitions",
    'complex --> clear\n clear  -->\tcomplex :"a" \nchaotic --> confusion: \'b\'\nchaotic --> confusion : " "',
    { "complex > clear", "clear > complex: a", "chaotic > confusion: b", "chaotic > confusion" },
  },
  { "no transition from a domain to itself", 'clear --> clear : "a"\nclear --> complex', { "clear > complex" } },
  { "a transition after items", 'clear "a" clear --> complex : "b"', { "clear: a", "clear > complex: b" } },
  {
    "comments, also right after a quote",
    '%% x\nclear%% a\n"b %% c"%% d\n%% "e"\n"f" %% it\'s\nclear --> complex%% g',
    { "clear: b %% c | f", "clear > complex" },
  },
  { "escapes", [[clear "a \"b\" \\" 'it\'s' "c\nd"]], { [[clear: a "b" \ | it's | c d]] } },
  {
    "texts over several lines",
    'clear "a\n  title b %% c\naccTitle: d"\n"e"\nclear --> complex : "f\ng"\ncomplex "h"',
    { "complex: h", "clear: a title b %% c accTitle: d | e", "clear > complex: f g" },
  },
  {
    "line breaks and entity codes",
    'clear "a<br>b<br/>#35;1 #amp; 2"\nclear --> complex : "c<br>d"',
    { "clear: a/b/#1 & 2", "clear > complex: c/d" },
  },
  { "a markdown string", 'clear "`**a** _b_`" "**c**"', { "clear: a b | **c**" } },
  { "a tag with an attribute in quotes", 'clear "<b class="c">d</b>"', { "clear: <b class='c'>d</b>" } },
  { "empty items", 'clear "" "a" " "', { "clear:  | a | " } },
  {
    "no-break and wide spaces",
    'clear\194\160"a"\227\128\128"b"\nclear\194\160-->\227\128\128complex\194\160:\194\160"c"\ntitle\194\160d',
    { "clear: a | b", "clear > complex: c" },
    "d",
  },
  { "line ends of Windows", 'clear\r\n"a"\r\nclear --> complex\r\ntitle b\r', { "clear: a", "clear > complex" }, "b" },
  { "a title", 'title It\'s "a" %% x\nclear "b"', { "clear: b" }, 'It\'s "a"' },
  { "the last title", "title a\n\ttitle\tb<br>c", {}, "b c" },
  { "a title after items", "clear 'a' title It's b", { "clear: a" }, "It's b" },
  { "a markdown title", 'title "`**a**`"', {}, "a" },
  { "a title without a text", "title", {} },
  {
    "texts for screen readers",
    'accTitle: it\'s\nclear "a"\naccDescr {\nclear "b"\n}\n"c" accDescr: d',
    { "clear: a | c" },
  },
  {
    "styling",
    'classDef a fill:#f00\nclear:::a "b":::a\nclass clear a\n"c" ::icon(fa:x) :::a\nstyle clear fill:\'#f00\nclear "d"\n'
      .. "click clear \"https://x.y\"\n:::a\n'e'\nclear:::a-->complex:::b : 'f' :::a\nchaotic --> clear ::icon(fa:x)\n"
      .. "linkStyle 0 stroke:red\nlink clear: c @ https://x.y",
    { "clear: d | e", "clear > complex: f", "chaotic > clear" },
  },
}

for _, case in ipairs(READS) do
  T["reads"][case[1]] = function()
    local found, title = outline("cynefin\n" .. case[2])
    eq({ found, title }, { case[3], case[4] })
  end
end

T["reads"]["a statement on the line of the keyword"] = function()
  for _, header in ipairs({
    "cynefin ",
    "cynefin-beta ",
    "cynefin:",
    "cynefin-beta:",
    "\n  cynefin ",
    "%%{init: {}}%% cynefin ",
    "cynefin %%{init: {}}%% ",
  }) do
    eq(outline(header .. "clear 'a %% b' %% c\n\"d\""), { "clear: a %% b | d" })
  end
  eq(select(2, outline("cynefin title It's a")), "It's a")
  eq(outline("cynefin%% a\nclear 'b'"), { "clear: b" })
  eq(outline("cynefin classDef a fill:#f00\nclear 'b'"), { "clear: b" })
end

T["refuses"] = MiniTest.new_set()

-- { name, lines after the keyword, message }
local REFUSES = {
  { "an item before any domain", '\n"a"', 'line 3: cannot parse ""a""' },
  { "an item after a transition", 'clear "a"\nclear --> complex\n"b"', 'line 4: cannot parse ""b""' },
  { "an item after a title", 'clear\ntitle a\n"b"', 'line 4: cannot parse ""b""' },
  { "a name in capitals", 'Clear "a"', 'line 2: cannot parse "Clear "a""' },
  { "a word that starts with a domain", "complexity", 'line 2: cannot parse "complexity"' },
  { "a word that starts like a title", "titles", 'line 2: cannot parse "titles"' },
  { "an item without quotes", "clear\na", 'line 3: cannot parse "a"' },
  { "a transition to no domain", "clear --> a", 'line 2: cannot parse "clear --> a"' },
  { "a transition to nothing", 'clear -->\ncomplex "a"', 'line 2: cannot parse "clear -->"' },
  { "an arrow on a line of its own", "clear\n--> complex", 'line 3: cannot parse "--> complex"' },
  { "a label without quotes", "clear --> complex : a", 'line 2: cannot parse "clear --> complex : …"' },
  { "a label on the next line", 'clear --> complex :\n"a"', 'line 2: cannot parse "clear --> complex :"' },
  { "a label without a colon", 'clear --> complex "a"', 'line 2: cannot parse "clear --> complex "a…"' },
  { "two transitions on a line", "clear --> complex clear", 'line 2: cannot parse "clear --> complex cl…"' },
  { "a shorter arrow", "clear -> complex", 'line 2: cannot parse "clear -> complex"' },
  { "a `;` after an item", 'clear "a";', 'line 2: cannot parse "clear "a";"' },
  { "a second keyword", "clear\ncynefin", 'line 3: cannot parse "cynefin"' },
  { "a colon after the keyword and a space", ": clear", 'line 2: cannot parse ": clear"' },
  { "an item that is not closed", 'clear\n"a"\n"b\nclear', 'line 4: cannot parse ""b"' },
  { "a label that is not closed", "clear --> complex : 'b\nclear", 'line 2: cannot parse "clear --> complex : …"' },
  { "a line that is not closed by another `---`", "clear\n---\ncomplex", 'line 3: cannot parse "---"' },
  -- It takes minutes when the start of the line is not looked for in linear time.
  { "a mistake below a very long line", 'clear "' .. ("a"):rep(300000) .. '"\nb', 'line 3: cannot parse "b"' },
  { "a mistake after a text of several lines", 'clear "a\nb"\nc', 'line 4: cannot parse "c"' },
}

for _, case in ipairs(REFUSES) do
  T["refuses"][case[1]] = function()
    local diagram, err = render("cynefin\n" .. case[2])
    eq({ diagram, err }, { nil, { kind = "syntax", message = case[3] } })
  end
end

T["refuses"]["a block between `---`, which Mermaid skips"] = function()
  for body, lnum in pairs({ ["---\na: it's\n---\nclear"] = 2, ['clear "a"\n--- \n---'] = 3, ["clear ---\n---\n"] = 2 }) do
    local message = ("line %d: blocks between `---` in a diagram are not supported yet"):format(lnum)
    eq({ render("cynefin\n" .. body) }, { nil, { kind = "unsupported", message = message } })
  end
end

T["draws"] = MiniTest.new_set()

T["draws"]["all five domains, whatever is declared, with corners of one size"] = function()
  local empty = {
    "┌─ Complex ─────┐  ┌─ Complicated ─┐",
    "│               │  │               │",
    "└───────────────┘  └───────────────┘",
    "          ┌─ Confusion ──┐",
    "          │              │",
    "          └──────────────┘",
    "┌─ Chaotic ─────┐  ┌─ Clear ───────┐",
    "│               │  │               │",
    "└───────────────┘  └───────────────┘",
  }
  eq(draw("cynefin", 36), empty)
  eq(draw("cynefin\nconfusion\nclear\nchaotic\ncomplicated\ncomplex", 36), empty)
  eq(draw('cynefin\nclear "a b c d e f g" "h"', 36), {
    "┌─ Complex ─────┐  ┌─ Complicated ─┐",
    "│               │  │               │",
    "│               │  │               │",
    "│               │  │               │",
    "└───────────────┘  └───────────────┘",
    "          ┌─ Confusion ──┐",
    "          │              │",
    "          └──────────────┘",
    "┌─ Chaotic ─────┐  ┌─ Clear ───────┐",
    "│               │  │ - a b c d e f │",
    "│               │  │   g           │",
    "│               │  │ - h           │",
    "└───────────────┘  └───────────────┘",
  })
end

-- The arrow of a transition without a label starts at the frame of its first domain (a junction) and ends with a head
-- next to the frame of the other one.
T["draws"]["each transition between neighbours from the one frame to the other"] = function()
  -- { transition, the row and what is on it }, in a width of 40
  for _, case in ipairs({
    { "complex --> complicated", 2, "│               ├─────►│               │" },
    { "complicated --> complex", 2, "│               │◄─────┤               │" },
    { "chaotic --> clear", 8, "│               ├─────►│               │" },
    { "clear --> chaotic", 8, "│               │◄─────┤               │" },
    {
      "complex --> chaotic",
      3,
      "└┬────────────────┘  └─────────────────┘",
    },
    { "complex --> chaotic", 6, " ▼         └────────────────┘" },
    { "chaotic --> complex", 4, " ▲         ┌── Confusion ───┐" },
    {
      "chaotic --> complex",
      7,
      "┌┴ Chaotic ───────┐  ┌─ Clear ─────────┐",
    },
    {
      "complicated --> clear",
      3,
      "└─────────────────┘  └────────────────┬┘",
    },
    { "complicated --> clear", 6, "           └────────────────┘         ▼" },
    { "clear --> complicated", 4, "           ┌── Confusion ───┐         ▲" },
    {
      "clear --> complicated",
      7,
      "┌─ Chaotic ───────┐  ┌─ Clear ────────┴┐",
    },
    { "confusion --> complex", 4, "            ▲" },
    { "confusion --> complex", 6, "           ┌┴─ Confusion ───┐" },
    {
      "complex --> confusion",
      3,
      "└───────────┬─────┘  └─────────────────┘",
    },
    { "complex --> confusion", 5, "            ▼" },
    { "confusion --> complicated", 4, "                           ▲" },
    { "confusion --> complicated", 6, "           ┌── Confusion ──┴┐" },
    {
      "complicated --> confusion",
      3,
      "└─────────────────┘  └─────┬───────────┘",
    },
    { "complicated --> confusion", 5, "                           ▼" },
    { "confusion --> chaotic", 6, "           └┬───────────────┘" },
    { "confusion --> chaotic", 8, "            ▼" },
    { "chaotic --> confusion", 7, "            ▲" },
    {
      "chaotic --> confusion",
      9,
      "┌─ Chaotic ─┴─────┐  ┌─ Clear ─────────┐",
    },
    { "confusion --> clear", 6, "           └───────────────┬┘" },
    { "confusion --> clear", 8, "                           ▼" },
    { "clear --> confusion", 7, "                           ▲" },
    { "clear --> confusion", 8, "                           │" },
  }) do
    local lines = draw("cynefin\n" .. case[1], 40)
    eq({ case[1], lines[case[2]] }, { case[1], case[3] })
    eq({ case[1], list("cynefin\n" .. case[1], 40) }, { case[1], {} })
  end
end

T["draws"]["transitions that are no arrows in a list, in their order"] = function()
  local source = [[cynefin
complex --> clear : "first"
clear --> complex
chaotic --> complicated : "second"
complex --> complicated : "third"
complex --> complicated : "a repeat"
complicated --> complex : "Supercalifragilistic"
confusion --> clear
clear --> confusion : "back"
complicated --> chaotic]]
  eq(list(source, 60), {
    "Complex ──► Clear: first",
    "Clear ──► Complex",
    "Chaotic ──► Complicated: second",
    "Complex ──► Complicated: a repeat",
    "Complicated ──► Complex: Supercalifragilistic",
    "Clear ──► Confusion: back",
    "Complicated ──► Chaotic",
  })
  -- The word fits in a wider drawing.
  eq(vim.tbl_contains(list(source, 100), "Complicated ──► Complex: Supercalifragilistic"), false)
end

T["draws"]["a label in the list wrapped below its start, with its line breaks"] = function()
  eq(list('cynefin\ncomplex --> clear : "one two three four five<br>six"', 40), {
    "Complex ──► Clear: one two three four",
    "                   five",
    "                   six",
  })
end

T["draws"]["a label of more than four lines in the list"] = function()
  local four, five = '"a<br>b<br>c<br>d"', '"a<br>b<br>c<br>d<br>e"'
  for _, arrow in ipairs({ "clear --> chaotic", "clear --> complicated", "clear --> confusion" }) do
    eq({ arrow, #list(("cynefin\n%s : %s"):format(arrow, four)) }, { arrow, 0 })
    eq({ arrow, #list(("cynefin\n%s : %s"):format(arrow, five)) }, { arrow, 5 })
  end
end

T["draws"]["one of two opposite arrows when there is no room for both labels"] = function()
  local source = 'cynefin\ncomplex --> chaotic : "Collapsed"\nchaotic --> complex : "Stabilized"'
  eq(list(source, 60), { "Chaotic ──► Complex: Stabilized" })
  eq(list(source, 80), {})
end

T["draws"]["two opposite arrows when a label leaves room for the shorter one"] = function()
  local both = "cynefin\ncomplex --> chaotic%s\nchaotic --> complex%s"
  eq(list(both:format(': "Disorganization"', ': "Fix"'), 80), {})
  eq(list(both:format(': "Fix"', ': "Disorganization"'), 80), {})
  eq(list(both:format(': "Disorganization"', ""), 80), {})
  eq(list(both:format(': "Disorganization"', ': "Disorganization"'), 80), {
    "Chaotic ──► Complex: Disorganization",
  })
end

T["draws"]["the title above, wrapped to the width"] = function()
  local lines = draw("---\ntitle: b\n---\ncynefin\ntitle " .. ("cc "):rep(20), 40)
  eq({ vim.trim(lines[1]), vim.trim(lines[2]) }, { ("cc "):rep(12) .. "cc", ("cc "):rep(6) .. "cc" })
  eq(#lines, 11)
  eq(vim.trim(draw("---\ntitle: b\n---\ncynefin")[1]), "b")
  eq(vim.trim(draw("---\ntitle: b\n---\ncynefin\ntitle a\ntitle")[1]), "b")
end

T["width"] = MiniTest.new_set()

-- How often each of the `pieces` that `pattern` finds is in `text`.
local function count(text, pattern)
  local counts = {}
  for piece in text:gmatch(pattern) do
    counts[piece] = (counts[piece] or 0) + 1
  end
  return counts
end

-- A label for each ordered pair of domains, those of `explore/e2e_every-transition.mmd` in Mermaid's repository, and
-- `items` in every domain.
local function every_transition(items)
  local source = { "cynefin" }
  for _, domain in ipairs(DOMAINS) do
    source[#source + 1] = domain .. items
  end
  for _, from in ipairs(DOMAINS) do
    for _, to in ipairs(DOMAINS) do
      if from ~= to then
        source[#source + 1] = ('%s --> %s : "%s to %s"'):format(from, to, from, to)
      end
    end
  end
  return table.concat(source, "\n")
end

T["width"]["is never exceeded, and every transition is there once, whole"] = function()
  local expected = { to = 20 }
  for _, domain in ipairs(DOMAINS) do
    expected[domain] = 8
  end
  for _, items in ipairs({ "", ' "ITEM" "東京の障害対応を確認する" "A LONGER ITEM THAT WRAPS"' }) do
    local source = every_transition(items)
    for width = 36, 240 do
      local diagram = assert(render(source, width))
      eq({ width, diagram.width }, { width, width })
      local text = table.concat(diagram.lines, "\n")
      -- The names of the frames and the list start with a capital.
      if width < 38 then
        -- The longest word is wider than what the longest names leave of the list, and breaks there.
        text = text:gsub("(complicate?)\n%s+(e?d)", "%1%2")
      end
      eq({ width, count(text, "%f[%a]%l+") }, { width, expected })
      local heads = 0
      for _, char in ipairs(neovim.chars(text)) do
        heads = heads + (("►◄▲▼"):find(char, 1, true) and 1 or 0)
      end
      eq({ width, heads }, { width, 20 })
    end
  end
end

T["width"]["leaves a blank cell between a label and a line beside it"] = function()
  local labels = { "aa bb cc", "東京 の障 害対", "aaaaaaaaaa" }
  for _, label in ipairs(labels) do
    local source = { "cynefin" }
    for _, from in ipairs(DOMAINS) do
      for _, to in ipairs(DOMAINS) do
        if from ~= to then
          source[#source + 1] = ('%s --> %s : "%s"'):format(from, to, label)
        end
      end
    end
    for width = 36, 160 do
      local diagram = assert(render(table.concat(source, "\n"), width))
      eq({ width, diagram.width }, { width, width })
      for _, line in ipairs(diagram.lines) do
        eq({ width, line, line:find("[%l\227-\231][\128-\191]*│") }, { width, line })
        eq({ width, line, line:find("│[%l\227-\231]") }, { width, line })
      end
    end
  end
end

T["width"]["leaves the start of an arrow on a border, beside the title there"] = function()
  local sources = {
    "cynefin\nclear --> confusion\nchaotic --> confusion",
    'cynefin\ncomplex --> complicated : "Pattern identified"\nclear --> confusion : "x"\nchaotic --> confusion',
  }
  for _, source in ipairs(sources) do
    for width = 36, 130 do
      local text = table.concat(draw(source, width), "\n")
      local _, starts = text:gsub("┴", "")
      eq({ width, starts, text:find(" Clear ", 1, true) ~= nil }, { width, 2, true })
    end
  end
end

T["width"]["is filled by corners of one width"] = function()
  for width = 36, 130 do
    for _, transition in ipairs({ "", "\nclear --> chaotic", '\nclear --> chaotic : "some longer label"' }) do
      local diagram = assert(render("cynefin" .. transition, width))
      local left, gap, right = diagram.lines[1]:match("^(┌.-┐)(%s+)(┌.-┐)$")
      eq({ width, neovim.width(left) }, { width, neovim.width(right) })
      eq({ width, 2 * neovim.width(left) + #gap }, { width, width })
    end
  end
end

T["width"]["below 36 cells is too small"] = function()
  local message = "too large to draw (the framework needs a width of 36)"
  for _, width in ipairs({ 1, 35 }) do
    eq({ render("cynefin", width) }, { nil, { kind = "too_large", message = message } })
  end
end

T["width"]["of any size is compared with the limit"] = function()
  for width, columns in pairs({ [701] = 701, [2 ^ 53] = 2 ^ 31, [1e300] = 2 ^ 31 }) do
    local message = ("too large to draw (%d columns)"):format(columns)
    eq({ render("cynefin", width) }, { nil, { kind = "too_large", message = message } })
  end
end

return T
