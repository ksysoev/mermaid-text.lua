-- Sankey diagrams: what the parser (lua/mermaid_text/sankey.lua) reads, and how the flows and the totals are laid out
-- (lua/mermaid_text/sankey_layout.lua) in a width. More drawings are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read
local samples = require("tests.diagram_samples")
local sankey = require("mermaid_text.sankey")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- The diagram of `source` in short: "source>target=value" for each flow, by source.
local function outline(source)
  local model, err = sankey.parse(assert(read(source, neovim)).lines, neovim)
  assert(model, err and err.message)
  local found = {}
  for _, group in ipairs(model.groups) do
    for _, flow in ipairs(group.flows) do
      found[#found + 1] = ("%s>%s=%g"):format(group.source.label, flow.target.label, flow.value)
    end
  end
  eq(#found, model.flows)
  return found, model
end

local function draw(source, width, limits)
  local diagram, err = mermaid.render(source, { measure = neovim, width = width, limits = limits })
  return diagram and diagram.lines, err
end

T["reads"] = MiniTest.new_set()

-- { name, lines after the keyword, flows }
local READS = {
  {
    "flows by source, in the order of the first ones",
    "b,x,1\na,x,2\nb,y,3\nx,z,4",
    { "b>x=1", "b>y=3", "a>x=2", "x>z=4" },
  },
  { "a flow that is there twice", "a,b,1\na,b,2", { "a>b=1", "a>b=2" } },
  { "circular flows", "a,b,1\nb,a,2\nc,c,3", { "a>b=1", "b>a=2", "c>c=3" } },
  { "blank lines, also of white space", "\n  \na,b,1\n\n\t\nc,d,2\n", { "a>b=1", "c>d=2" } },
  { "white space around the fields", "  a b , c\t,  1 \r\n\194\160d,\227\128\128e,2", { "a b>c=1", "d>e=2" } },
  { "commas in quotes", 'a,"b, c",1\n"d,e",f,"2"', { "a>b, c=1", "d,e>f=2" } },
  { "doubled quotes", 'a,"b ""c""",1\n"""d""",e,2\n"""",f,3', { 'a>b "c"=1', '"d">e=2', '">f=3' } },
  { "white space around quotes", 'a, "b, c" , "1" \n "d" ,e,2', { "a>b, c=1", "d>e=2" } },
  { "a name over several lines", 'a,"b\n\n c, d",1\ne,f,2', { "a>b c, d=1", "e>f=2" } },
  { "the same name with and without quotes", 'a,b,1\n" a ","c",2', { "a>b=1", "a>c=2" } },
  { "a blank name", "a, ,1", { 'a>""=1' } },
  { "characters beyond ASCII", "café,日本,1", { "café>日本=1" } },
  { "line breaks and entity codes", 'a<br><br/>b,"c #35;1",1', { "a b>c #1=1" } },
  { "a markdown string, in quotes only", '"`**a**`",`b`,1', { "a>`b`=1" } },
  { "a tag with an attribute in quotes", 'a <b class="c">d</b>,e,1', { "a <b class='c'>d</b>>e=1" } },
  { "doubled quotes in a tag", '"<b class=""c"">d</b>",e,1', { '<b class="c">d</b>>e=1' } },
  { "a `<` and a `>` in two rows", 'a <b,"x=""1""",2\nc>d,e,3', { 'a <b>x="1"=2', "c>d>e=3" } },
  {
    "numbers of every form",
    "a,b,0\na,b,007\na,b,+1.50\na,b,.5\na,b,2.\na,b,1.5e2\na,b,5E-1",
    {
      "a>b=0",
      "a>b=7",
      "a>b=1.5",
      "a>b=0.5",
      "a>b=2",
      "a>b=150",
      "a>b=0.5",
    },
  },
  {
    "comments on lines of their own and after a value",
    '%% x,y,1\na,b,1 %% c, "d"\n  %% e\nc,d,2%% f',
    { "a>b=1", "c>d=2" },
  },
  { "percent signs in a name", "50%% off,b %% c,1", { "50%% off>b %% c=1" } },
  { "comments after wide spaces", "\227\128\128%% c,d,1\n\227\128\128%% e\na,b,1", { "a>b=1" } },
  { "directives", "%%{init: {\n}}%%\na,b,1\n%%{x}%%c,d,2", { "a>b=1", "c>d=2" } },
  { "texts for screen readers", "accTitle: a\na,b,1\naccDescr {\nc,d,2\n}\naccDescr: d", { "a>b=1" } },
  {
    "styling",
    "classDef hot fill:#f00,stroke:#333,color:#fff\na:::hot,b ::icon(fa:x),1\nclass a,b hot\nclass a cold\n"
      .. "style a fill:#f00,stroke:#333\nstyle a stroke-dasharray:5 5,fill:#f00\nstyle a fill:rgb(1,2,3),stroke-dasharray:5,5\nlinkStyle 0,1 stroke:red,color:blue\n"
      .. 'click a "https://x.y" "b, c"\nclick a callback "d"\nlink a: c @ https://x.y\nlinks a: {"b": "c", "d": "e"}\n'
      .. '::icon(fa:x)\n:::hot\na,"c":::hot,2 :::hot ::icon(fa:x)\n',
    { "a>b=1", "a>c=2" },
  },
  {
    "names that start with a word of styling",
    "class action,Fees,1\nstyle guide: a,b,2\nclick rate,c,3\nlink a: b,c,4\nclass,d,5\nstyle color: red,e,6\nclassDef a,f,7",
    {
      "class action>Fees=1",
      "style guide: a>b=2",
      "click rate>c=3",
      "link a: b>c=4",
      "class>d=5",
      "style color: red>e=6",
      "classDef a>f=7",
    },
  },
  { "colons in a name", "a::b,::c :: d,1", { "a::b>::c :: d=1" } },
}

for _, case in ipairs(READS) do
  T["reads"][case[1]] = function()
    eq((outline("sankey\n" .. case[2])), case[3])
  end
end

T["reads"]["the keyword"] = function()
  for _, header in ipairs({ "sankey", "sankey-beta", "\n  sankey\t", "%%{init: {}}%% sankey", "sankey %% a, b" }) do
    eq((outline(header .. "\na,b,1")), { "a>b=1" })
  end
end

T["reads"]["what flows in and out of the nodes"] = function()
  local _, model = outline("sankey\nb,x,1\na,x,2\nx,y,2.5")
  eq(model.nodes, {
    { label = "b", inflow = 0, outflow = 1 },
    { label = "x", inflow = 3, outflow = 2.5 },
    { label = "a", inflow = 0, outflow = 2 },
    { label = "y", inflow = 2.5, outflow = 0 },
  })
end

T["refuses"] = MiniTest.new_set()

-- { name, lines after the keyword, message }
local REFUSES = {
  { "a row without its value", "a,b,1\nc,d", 'line 3: cannot parse "c,d"' },
  { "a row with an empty value", "a,b,", 'line 2: cannot parse "a,b,"' },
  { "a row with a blank value", "a,b, %% c", 'line 2: cannot parse "a,b, %% c"' },
  { "a value that is no number", "a,b,x", 'line 2: the value of a flow must be a number, not "x"' },
  { "a value with text after it", "a,b,1 kg", 'line 2: the value of a flow must be a number, not "1 kg"' },
  { "a value with a comma in quotes", 'a,b,"1,000"', 'line 2: the value of a flow must be a number, not "1,000"' },
  { "a value that is infinite", "a,b,Infinity", 'line 2: the value of a flow must be a number, not "Infinity"' },
  { "a hexadecimal value", "a,b,0x10", 'line 2: the value of a flow must be a number, not "0x10"' },
  { "a bad value after a name of two lines", 'a,"b\nc",x', 'line 3: the value of a flow must be a number, not "x"' },
  { "a negative value", "a,b,-1.5", "line 2: the value of a flow must not be negative, not -1.5" },
  { "a fourth column", "a,b,1,2", 'line 2: cannot parse "a,b,1,2"' },
  { "an empty name", "a,,1", 'line 2: cannot parse "a,,1"' },
  { "an empty name in quotes", '"",a,1', 'line 2: cannot parse """,a,1"' },
  { "a quote in a name without quotes", 'a "b",c,1', 'line 2: cannot parse "a "b",c,1"' },
  { "text after a quoted name", '"a" b,c,1', 'line 2: cannot parse ""a" b,c,1"' },
  { "a quote that is not closed", 'a,b,1\na,"b,1\nc,d,2', 'line 3: cannot parse "a,"b,1"' },
  { "a title", "title a\na,b,1", 'line 2: cannot parse "title a"' },
  {
    "a name of styling without the rest",
    "a,b,1\nclass action,Power plant",
    'line 3: cannot parse "class action,Power p…"',
  },
  { "a flow without its commas", "a,b,1\nlink Power plant 5", 'line 3: cannot parse "link Power plant 5"' },
  { "a name of a style without the rest", "a,b,1\nstyle color: red,e", 'line 3: cannot parse "style color: red,e"' },
  { "a second keyword", "a,b,1\nsankey", 'line 3: cannot parse "sankey"' },
  { "no flows", "%% a,b,1\n", "the diagram has no flows" },
}

for _, case in ipairs(REFUSES) do
  T["refuses"][case[1]] = function()
    local lines, err = draw("sankey\n" .. case[2])
    eq({ lines, err }, { nil, { kind = "syntax", message = case[3] } })
  end
end

T["refuses"]["a row on the line of the keyword"] = function()
  eq({ draw("sankey a,b,1") }, { nil, { kind = "syntax", message = 'line 1: cannot parse "sankey a,b,1"' } })
end

T["refuses"]["a block between `---`, which Mermaid skips"] = function()
  local message = "line 3: blocks between `---` in a diagram are not supported yet"
  eq({ draw("sankey\na,b,1\n---\nx: y\n---") }, { nil, { kind = "unsupported", message = message } })
end

T["refuses"]["numbers too large"] = function()
  eq(
    { draw("sankey\na,b,1e999") },
    { nil, { kind = "too_large", message = "line 2: too large to draw (a value of 1e999)" } }
  )
  eq(
    { draw("sankey\na,b,1e308\na,c,1e308") },
    { nil, { kind = "too_large", message = "line 3: too large to draw (a total too large for a number)" } }
  )
end

T["draws"] = MiniTest.new_set()

T["draws"]["flows by source with bars on one scale, and the totals"] = function()
  eq(draw("sankey\nCoal,Electricity,127.9\nCoal,Industry,30.1\nGas,Electricity,51", 50), {
    " Coal ──► Electricity  █████████████████████ 127.9",
    "      ──► Industry     █████                  30.1",
    " Gas  ──► Electricity  ████████▍              51.0",
    " ─────────────────────────────────────────────────",
    " Totals          in    out",
    " Coal           0.0  158.0",
    " Electricity  178.9    0.0",
    " Industry      30.1    0.0",
    " Gas            0.0   51.0",
  })
end

T["draws"]["every flow of the first example of the documentation"] = function()
  local source = ""
  for _, sample in ipairs(samples) do
    if sample.docs and sample.docs.type == "sankey" and sample.docs.example == 1 then
      source = sample.source
    end
  end
  local values, inflow, outflow = {}, {}, {}
  for from, to, value in source:gmatch("\n([^\n,]+),([^\n,]+),([%d%.]+)") do
    values[#values + 1] = tonumber(value)
    outflow[from] = (outflow[from] or 0) + tonumber(value)
    inflow[to] = (inflow[to] or 0) + tonumber(value)
  end
  eq(#values, 68)
  local lines = assert(draw(source, 200))
  local widths = {}
  for index, value in ipairs(values) do
    local bar, shown = lines[index]:match("(%S+) +([%d%.]+)$")
    eq(tonumber(shown), value)
    local full = select(2, bar:gsub("█", ""))
    -- The last cell of a bar may be a part of one.
    widths[index] = { cells = neovim.width(bar), full = full }
  end
  -- The longest is of 839.978.
  local longest = 0
  for _, width in ipairs(widths) do
    longest = math.max(longest, width.full)
  end
  for index, value in ipairs(values) do
    local length = value / 839.978 * longest
    eq({ value, math.abs(widths[index].full - length) <= 1.07 }, { value, true })
    eq({ value, widths[index].cells >= 1 }, { value, true })
  end
  local count = 0
  for index = #values + 3, #lines do
    local name, into, out = lines[index]:match("^ (.-) +([%d%.]+) +([%d%.]+)$")
    eq({ name, into, out }, { name, ("%.3f"):format(inflow[name] or 0), ("%.3f"):format(outflow[name] or 0) })
    count = count + 1
  end
  eq(count, 48)
end

T["draws"]["the decimals of the most precise value, at most three"] = function()
  local function numbers(...)
    local lines, shown = { "sankey" }, {}
    for index, value in ipairs({ ... }) do
      lines[index + 1] = "a,b," .. value
    end
    local drawn = assert(draw(table.concat(lines, "\n")))
    for index = 1, #lines - 1 do
      shown[index] = drawn[index]:match("(%S+)$")
    end
    shown[#shown + 1] = drawn[#drawn]:match("(%S+) +%S+$")
    return shown
  end
  eq(numbers("1", "2.0"), { "1", "2", "3" })
  eq(numbers("0.1", "0.25", "3"), { "0.10", "0.25", "3.00", "3.35" })
  eq(numbers("0.12345", "0.0001", "0"), { "0.123", "<0.001", "0.000", "0.124" })
  eq(numbers("9007199254740991", "9007199254740991", "1"), { "9.01e+15", "9.01e+15", "1", "1.8e+16" })
  eq(numbers("9223372036854775807", "9223372036854775807"), { "9.22e+18", "9.22e+18", "1.84e+19" })
end

T["draws"]["no bar for zero, and the thinnest one for little"] = function()
  eq(vim.list_slice(assert(draw("sankey\na,b,1000\na,c,1\na,d,0", 24)), 1, 3), {
    " a ──► b  █████████ 1000",
    "   ──► c  ▏            1",
    "   ──► d               0",
  })
  eq(assert(draw("sankey\na,b,0", 24))[1], " a ──► b               0")
end

T["draws"]["less than the smallest number for one that is far smaller"] = function()
  -- The LuaJIT of Neovim 0.12 writes other digits for these.
  for _, value in ipairs({ "5e-324", "1e-300" }) do
    eq(assert(draw("sankey\na,b," .. value, 24))[1], " a ──► b  ███████ <0.001")
  end
end

T["draws"]["a blank name in quotes, so that its flows are not those of the source above"] = function()
  eq(vim.list_slice(assert(draw('sankey\na, ,1\n" ",c,2', 24)), 1, 2), {
    ' a  ──► ""  █████      1',
    ' "" ──► c   ██████████ 2',
  })
end

T["reads"]["many icons that are not closed in little time"] = function()
  local start = vim.uv.hrtime()
  outline("sankey\n" .. ("::icon(x"):rep(20000) .. ",b,1")
  eq((vim.uv.hrtime() - start) / 1e9 < 2, true)
end

T["draws"]["the title of the front matter above, wrapped to the width"] = function()
  local lines = assert(draw("---\ntitle: " .. ("cc "):rep(10) .. "\n---\nsankey\na,b,1", 24))
  eq({ lines[1], lines[2], #lines }, { " cc cc cc cc cc cc cc cc", " cc cc", 7 })
end

T["draws"]["the bars as nodes, the arrows and the line as edges and the rest as text"] = function()
  local chunks = assert(mermaid.render("sankey\na,b,1", { width = 17 })).chunks
  eq({ chunks[1], chunks[2] }, {
    {
      { " " },
      { "a", "text" },
      { " " },
      { "──►", "edge" },
      { " " },
      { "b", "text" },
      { "  " },
      { "█████", "node" },
      { " " },
      { "1", "text" },
    },
    { { " " }, { ("─"):rep(16), "edge" } },
  })
end

T["width"] = MiniTest.new_set()

local LONG =
  "sankey\nA source with a long name,Target,12.5\nb,A target with a longer name,3\nc,名前の長いノード,1"

T["width"]["is filled and never exceeded"] = function()
  for width = 23, 140 do
    local diagram = assert(mermaid.render("---\ntitle: " .. ("word "):rep(40) .. "\n---\n" .. LONG, { width = width }))
    eq({ width, diagram.width }, { width, width })
  end
end

T["width"]["cuts the names that do not fit"] = function()
  eq(draw(LONG, 40), {
    " A source…  ──► Target       ██████ 12.5",
    " b          ──► A target w…  █▌      3.0",
    " c          ──► 名前の長い…  ▌       1.0",
    " ───────────────────────────────────────",
    " Totals                         in   out",
    " A source with a long name     0.0  12.5",
    " Target                       12.5   0.0",
    " b                             0.0   3.0",
    " A target with a longer name   3.0   0.0",
    " c                             0.0   1.0",
    " 名前の長いノード              1.0   0.0",
  })
end

T["width"]["leaves to one column what the other does not need"] = function()
  eq(
    assert(draw("sankey\na,A target with a longer name,3", 40))[1],
    " a ──► A target with a longe…  ███████ 3"
  )
  eq(
    assert(draw("sankey\nA source with a longer name,b,3", 40))[1],
    " A source with a longe… ──► b  ███████ 3"
  )
end

T["width"]["that is too small"] = function()
  local function needs(source, width)
    local err = { kind = "too_large", message = ("too large to draw (needs a width of %d)"):format(width) }
    eq({ draw(source, width - 1) }, { nil, err })
    eq({ draw(source, 1) }, { nil, err })
    eq(assert(mermaid.render(source, { width = width })).width, width)
  end
  needs(LONG, 23)
  needs("sankey\na,b,1", 16)
  -- For the totals, which are longer than the values.
  needs("sankey\n" .. ("a,b,99999\nb,c,99999\n"):rep(11), 25)
end

return T
