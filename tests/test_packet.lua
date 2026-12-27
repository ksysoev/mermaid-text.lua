-- Packet diagrams: what the parser (lua/mermaid_text/packet.lua) reads, and how a packet is laid out
-- (lua/mermaid_text/packet_layout.lua) in a width. More drawings are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local packet = require("mermaid_text.packet")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- The packet of `source` in short: "first-last label" for each field, and the title.
local function outline(source)
  local model, err = packet.parse(assert(read(source, neovim)).lines, neovim)
  assert(model, err and err.message)
  local found = {}
  for index, field in ipairs(model.fields) do
    found[index] = ("%d-%d %s"):format(field.first, field.last, field.label)
  end
  return found, model.title
end

local function draw(source, width, limits)
  local diagram, err = mermaid.render(source, { measure = neovim, width = width, limits = limits })
  return diagram and diagram.lines, err
end

T["reads"] = MiniTest.new_set()

-- { name, lines after the keyword, fields, title }
local READS = {
  {
    "ranges, single bits and counts",
    '0-7: "a"\n8: "b"\n+3: "c"\n12-12: "d"',
    { "0-7 a", "8-8 b", "9-11 c", "12-12 d" },
  },
  { "white space between the tokens", '\t 0 - 7 :"a"\t\n+ 1:  "b"\r', { "0-7 a", "8-8 b" } },
  { "blank lines and comments", '\n%% x\n0: "a" %% b\n\n1: "c %% d"%% e\n', { "0-0 a", "1-1 c %% d" } },
  { "single quotes and escapes", [[0: 'a "b" \'c\''
1: "d \"%% e\" \\"]], { [[0-0 a "b" 'c']], [[1-1 d "%% e" \]] } },
  {
    "a label over several lines",
    '0: "a\n  b %% c\naccTitle: d"\n1: "e\\nf"',
    { "0-0 a b %% c accTitle: d", "1-1 e f" },
  },
  { "line breaks and entity codes", '0: "a<br><br/>b #35;1 #amp; 2"', { "0-0 a b #1 & 2" } },
  { "a markdown string", '0: "`**a** _b_`"\n1: "**a**"', { "0-0 a b", "1-1 **a**" } },
  {
    "tags with percent signs and apostrophes in their attributes",
    '0: "<b c="50 %% d">e</b>" %% f\n1: "<b c="it\'s">d</b>"\n%% e\n2: "f"',
    { "0-0 <b c='50 %% d'>e</b>", "1-1 <b c='it's'>d</b>", "2-2 f" },
  },
  {
    "a comment below a tag over several lines",
    '0-15: "<b\ntitle="it\'s">x</b>"\n%% note\n16-31: "50 %% off"',
    { "0-15 <b title='it's'>x</b>", "16-31 50 %% off" },
  },
  {
    "a text for screen readers below a tag over several lines",
    '0-15: "<b\ntitle="it\'s">x</b>"\naccTitle: z\n16-31: "y"',
    { "0-15 <b title='it's'>x</b>", "16-31 y" },
  },
  { "a tag with an attribute in quotes", '0: "<b class="c">d</b>"', { "0-0 <b class='c'>d</b>" } },
  {
    "no-break and wide spaces",
    '\227\128\1280\194\160-\194\1601\194\160:\194\160"50 %% a"\194\160%% b\n+\194\1601:\227\128\128"c"\ntitle\194\160d',
    { "0-1 50 %% a", "2-2 c" },
    "d",
  },
  { "an empty label", '0: ""\n1: " "', { "0-0 ", "1-1 " } },
  { "a title", 'title It\'s "a" %% x\n0: "b"', { "0-0 b" }, 'It\'s "a"' },
  { "the last title", 'title a\n0: "b"\n\ttitle\tc<br>d', { "0-0 b" }, "c d" },
  { "a markdown title", 'title "`**a**`"\n0: "b"', { "0-0 b" }, "a" },
  { "a title without a text", 'title\n0: "b"', { "0-0 b" } },
  { "texts for screen readers", 'accTitle: a\n0: "b"\naccDescr {\n1: "c"\n}\naccDescr: d', { "0-0 b" } },
  {
    "styling",
    'classDef a fill:#f00\n0: "b":::a\nclass b a\nstyle b fill:#f00\n1: "c" :::a ::icon(fa:x)\nclick b "https://x.y"\n'
      .. "linkStyle 0 stroke:red\nlink b: c @ https://x.y\n::icon(fa:x)\n:::a",
    { "0-0 b", "1-1 c" },
  },
}

for _, case in ipairs(READS) do
  T["reads"][case[1]] = function()
    local fields, title = outline("packet\n" .. case[2])
    eq({ fields, title }, { case[3], case[4] })
  end
end

T["reads"]["a statement on the line of the keyword"] = function()
  for _, header in ipairs({ "packet", "packet-beta", "\n  packet;", "%%{init: {}}%% packet", "packet %%{init: {}}%%" }) do
    eq(outline(header .. " 0-1: 'a %% b' %% c\n+1: \"d\""), { "0-1 a %% b", "2-2 d" })
  end
  eq(outline('packet\194\160\n0: "b"'), { "0-0 b" })
  eq(outline('packet accTitle: a\n0: "b"'), { "0-0 b" })
  eq(select(2, outline('packet title a\n0: "b"')), "a")
end

T["reads"]["an attribute over lines from the line of the keyword"] = function()
  local label = '0: "<b title="it\'s\na">x</b>"\n'
  eq(outline("packet " .. label .. '1: "y"'), { "0-0 <b title='it's a'>x</b>", "1-1 y" })
  eq(outline("packet " .. label .. '%% note\n1: "y"'), { "0-0 <b title='it's a'>x</b>", "1-1 y" })
end

T["refuses"] = MiniTest.new_set()

-- { name, lines after the keyword, message }
local REFUSES = {
  { "a gap", '0-15: "a"\n\n20-31: "b"', "line 4: the field at bit 20 leaves a gap before it: it must start at bit 16" },
  {
    "a gap before a single bit",
    '0: "a"\n2: "b"',
    "line 3: the field at bit 2 leaves a gap before it: it must start at bit 1",
  },
  {
    "a gap before the first field",
    '1: "a"',
    "line 2: the field at bit 1 leaves a gap before it: it must start at bit 0",
  },
  {
    "an overlap",
    '0-15: "a"\n8-31: "b"',
    "line 3: the field at bit 8 overlaps the one before it: it must start at bit 16",
  },
  {
    "an overlap after a count",
    '+8: "a"\n7: "b"',
    "line 3: the field at bit 7 overlaps the one before it: it must start at bit 8",
  },
  { "a field that ends before it starts", '7-0: "a"', "line 2: the field 7-0 ends before it starts" },
  { "a field of no bits", '+0: "a"', "line 2: a field needs at least one bit" },
  {
    "a mistake after a label of several lines",
    '0: "a\nb"\n0: "c"',
    "line 4: the field at bit 0 overlaps the one before it: it must start at bit 1",
  },
  {
    "a mistake below a tag over several lines and a comment",
    '0: "<b\ntitle="it\'s">x</b>"\n%% note\n0: "c"',
    "line 5: the field at bit 0 overlaps the one before it: it must start at bit 1",
  },
  { "a label without quotes", "0-15: a", 'line 2: cannot parse "0-15: a"' },
  { "a label that is not closed", '0: "a\n1: b', 'line 2: cannot parse "0: "a"' },
  { "a field without a colon", '0 "a"', 'line 2: cannot parse "0 "a""' },
  { "a class before a field", ':::x 0: "a"', 'line 2: cannot parse ":::x 0: "a""' },
  { "a range without its end", '0-: "a"', 'line 2: cannot parse "0-: "a""' },
  { "leading zeros", '00: "a"', 'line 2: cannot parse "00: "a""' },
  { "two fields on a line", '0: "a" 1: "b"', 'line 2: cannot parse "0: "a" 1: "b""' },
  { "a `;` after a field", '0: "a";', 'line 2: cannot parse "0: "a";"' },
  { "a second keyword", '0: "a"\npacket', 'line 3: cannot parse "packet"' },
  { "a word that starts like a title", 'titles\n0: "a"', 'line 2: cannot parse "titles"' },
  { "no fields", "title a", "the diagram has no fields" },
}

for _, case in ipairs(REFUSES) do
  T["refuses"][case[1]] = function()
    local lines, err = draw("packet\n" .. case[2])
    eq({ lines, err }, { nil, { kind = "syntax", message = case[3] } })
  end
end

T["refuses"]["any number of bits without counting them"] = function()
  for bits, message in pairs({
    ["999999999999999"] = "too large to draw (62500000000002 rows)",
    ["9999999999999999"] = "line 2: too large to draw (9999999999999999 bits)",
    [("9"):rep(400)] = "line 2: too large to draw (" .. ("9"):rep(20) .. "… bits)",
  }) do
    local lines, err = draw("packet\n+" .. bits .. ': "a"')
    eq({ lines, err }, { nil, { kind = "too_large", message = message } })
  end
end

T["draws"] = MiniTest.new_set()

T["draws"]["a field that crosses the ends of rows open there"] = function()
  eq(draw('packet\n0-29: "a"\n30-65: "b"\n66: "c"', 33), {
    " 0                          29 30",
    "┌─────────────────────────────┬──",
    "│              a              │b",
    "└─────────────────────────────┴──",
    "                b",
    "─────────────────────────────────",
    "  66",
    "──┬┐",
    " b││",
    "──┴┘",
  })
end

T["draws"]["a field that ends with its row closed, and the next one below numbers"] = function()
  eq(draw('packet\n0-31: "a"\n+1: "b"', 33), {
    " 0                            31",
    "┌───────────────────────────────┐",
    "│               a               │",
    "└───────────────────────────────┘",
    "32",
    "┌┐",
    "││",
    "└┘",
  })
end

T["draws"]["the last bit of a field above its first row"] = function()
  local lines = assert(draw('packet\n0-63: "a"', 33))
  eq(lines[1], " 0                            63")
  -- The rows share a border.
  eq(
    { #lines, lines[4] },
    { 6, "└───────────────────────────────┐" }
  )
end

T["draws"]["every field of a TCP header at its bits"] = function()
  local fields = {
    { 0, 15 },
    { 16, 31 },
    { 32, 63 },
    { 64, 95 },
    { 96, 99 },
    { 100, 105 },
    { 106, 106 },
    { 107, 107 },
    { 108, 108 },
    { 109, 109 },
    { 110, 110 },
    { 111, 111 },
    { 112, 127 },
    { 128, 143 },
    { 144, 159 },
    { 160, 191 },
  }
  local source = { "packet" }
  for index, field in ipairs(fields) do
    source[index + 1] = ('%d-%d: "%s"'):format(field[1], field[2], string.char(64 + index))
  end
  -- { opts.width, the cells of a bit }
  for _, case in ipairs({ { 33, 1 }, { 40, 1 }, { 80, 2 }, { 140, 4 } }) do
    local diagram = assert(mermaid.render(table.concat(source, "\n"), { measure = neovim, width = case[1] }))
    eq({ case[1], diagram.width }, { case[1], 32 * case[2] + 1 })
    for index, field in ipairs(fields) do
      -- Each row has its numbers, a border, the labels and a border.
      local chars = neovim.chars(diagram.lines[math.floor(field[1] / 32) * 4 + 3])
      local left, right = field[1] % 32 * case[2] + 1, (field[2] % 32 + 1) * case[2] + 1
      eq({ field, chars[left], chars[right] }, { field, "│", "│" })
      local inside = vim.trim(table.concat(chars, "", left + 1, right - 1))
      eq({ field, inside }, { field, right > left + 1 and string.char(64 + index) or "" })
    end
  end
end

T["draws"]["counts like ranges"] = function()
  local ranges = 'packet\n0-15: "a"\n16: "b"\n17-40: "c"\n41-41: "d"'
  local counts = 'packet\n+16: "a"\n+1: "b"\n+24: "c"\n+1: "d"'
  local mixed = 'packet\n+16: "a"\n16: "b"\n+24: "c"\n41: "d"'
  for _, width in ipairs({ 33, 80, 200 }) do
    local expected = assert(mermaid.render(ranges, { measure = neovim, width = width }))
    eq(mermaid.render(counts, { measure = neovim, width = width }), expected)
    eq(mermaid.render(mixed, { measure = neovim, width = width }), expected)
  end
end

T["draws"]["labels cut to their fields"] = function()
  local lines =
    assert(draw('packet\n+4: "abcd"\n+4: "abc"\n+4: "ab c"\n+4: "長さ"\n+3: "長さ"\n+2: "ab"\n+1: "a"', 33))
  eq(lines[3], "│ab…│abc│ab…│長…│… │…││")
end

T["draws"]["a long label on many rows without cutting it for each"] = function()
  local calls = 0
  local measure = {
    width = neovim.width,
    chars = function(text)
      calls = calls + (#text > 1000 and 1 or 0)
      return neovim.chars(text)
    end,
  }
  assert(mermaid.render('packet\n0-3199: "' .. ("word "):rep(1000) .. '"', { measure = measure }))
  eq(calls, 1)
end

T["draws"]["the numbers that do not touch another"] = function()
  local function numbers(fields, width)
    return assert(draw("packet\n" .. fields, width))[1]
  end
  local flags = '0-3: "a"' .. ('\n+1: "b"'):rep(8) .. '\n+4: "c"'
  eq(numbers(flags, 33), " 0  4 6 8 10 12")
  eq(numbers(flags, 65), " 0     3 4 5 6 7 8 9  11 12   15")
  eq(numbers(flags, 129), " 0             3  4   5   6   7   8   9  10  11  12           15")
end

T["draws"]["the title above, wrapped to the width"] = function()
  local body = '\n0-31: "a"'
  local lines = assert(draw("---\ntitle: b\n---\npacket\ntitle " .. ("cc "):rep(20) .. body, 40))
  eq({ lines[1], vim.trim(lines[2]) }, { ("cc "):rep(12) .. "cc", ("cc "):rep(6) .. "cc" })
  eq(#lines, 6)
  eq(vim.trim(assert(draw("---\ntitle: b\n---\npacket" .. body))[1]), "b")
  eq(vim.trim(assert(draw("---\ntitle: b\n---\npacket\ntitle" .. body))[1]), "b")
end

T["draws"]["a long title without a long pause"] = function()
  -- Moving the drawing once for each line would take far longer than the 3 seconds.
  local source = "---\ntitle: " .. ("word "):rep(80000) .. '\n---\npacket\n0: "a"'
  local start = vim.uv.hrtime()
  local diagram = assert(mermaid.render(source, { width = 80, limits = { packet = { rows = 6000 } } }))
  local elapsed = (vim.uv.hrtime() - start) / 1e6
  eq(diagram.height, 5000 + 4)
  if elapsed > 3000 then
    error(("rendering took %.0f ms"):format(elapsed), 0)
  end
end

T["width"] = MiniTest.new_set()

T["width"]["is never exceeded"] = function()
  local source = "packet\ntitle " .. ("word "):rep(30) .. '\n0-30: "a"\n31: "b"\n32-131: "c"\n+1: "d"'
  for width = 33, 140 do
    local diagram = assert(mermaid.render(source, { measure = neovim, width = width }))
    eq({ width, diagram.width <= width }, { width, true })
  end
end

T["width"]["below a cell for each bit is too small"] = function()
  local lines, err = draw('packet\n0: "a"', 32)
  local message = "too large to draw (32 bits in a row need a width of 33)"
  eq({ lines, err }, { nil, { kind = "too_large", message = message } })
end

return T
