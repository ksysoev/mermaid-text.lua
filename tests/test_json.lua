-- The JSON diagrams: the parser (lua/mermaid_text/json.lua), the entries of the tree (lua/mermaid_text/json_tree.lua) and
-- what render() draws. The examples of Mermaid's documentation are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local json = require("mermaid_text.json")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- `body` being the lines after the keyword.
local function render(body, limits)
  return mermaid.render("json\n" .. body, { measure = neovim, limits = limits and { json = limits } })
end

local function lines_of(body, limits)
  local diagram, err = render(body, limits)
  return assert(diagram, err and err.message).lines
end

-- A case for each { name, body, lines }.
local function draws(set, cases)
  T[set] = T[set] or MiniTest.new_set()
  for _, case in ipairs(cases) do
    T[set][case[1]] = function()
      eq(lines_of(case[2]), case[3])
    end
  end
end

-- A case for each { name, body, message }.
local function refuses(set, cases)
  T[set] = T[set] or MiniTest.new_set()
  for _, case in ipairs(cases) do
    T[set][case[1]] = function()
      eq({ render(case[2]) }, { nil, { kind = "syntax", message = case[3] } })
    end
  end
end

draws("value", {
  {
    "of objects in arrays in objects is drawn",
    '{"a": [{"b": [1, 2]}, {}], "c": {"d": []}}',
    {
      '├── "a"',
      "│   ├── [0]",
      '│   │   └── "b"',
      "│   │       ├── [0]: 1",
      "│   │       └── [1]: 2",
      "│   └── [1]: {}",
      '└── "c"',
      '    └── "d": []',
    },
  },
  { "may be an array", "[[1], 2]", { "├── [0]", "│   └── [0]: 1", "└── [1]: 2" } },
  { "may be an empty object", "{ }", { "{}" } },
  { "may be an empty array", "[\n]", { "[]" } },
  { "may be a string", '"a"', { '"a"' } },
  { "may be a number", "-12.50e+3", { "-12.50e+3" } },
  { "may be true", "true", { "true" } },
  { "may be null", " null ", { "null" } },
  {
    "keeps the order of its keys, and one that is there twice",
    '{"b":1,"a":2,"b":3}',
    {
      '├── "b": 1',
      '├── "a": 2',
      '└── "b": 3',
    },
  },
  {
    "keeps its numbers as written",
    "[0, -0, 1.0, 1E5, 0.1e-7, 12345678901234567890]",
    {
      "├── [0]: 0",
      "├── [1]: -0",
      "├── [2]: 1.0",
      "├── [3]: 1E5",
      "├── [4]: 0.1e-7",
      "└── [5]: 12345678901234567890",
    },
  },
  { "may have Windows line ends", '{\r\n"a":\t1\r\n}\r\n', { '"a": 1' } },
})

T["value"]["has the kinds edge, node and text"] = function()
  eq(assert(render('{"a": 1, "b": [2]}')).chunks, {
    { { "├──", "edge" }, { " " }, { '"a":', "node" }, { " " }, { "1", "text" } },
    { { "└──", "edge" }, { " " }, { '"b"', "node" } },
    { { "    " }, { "└──", "edge" }, { " " }, { "[0]:", "node" }, { " " }, { "2", "text" } },
  })
end

draws("string", {
  { "has its escapes decoded", [["\"\\\/\u0041\u00e9\u65E5"]], { '""\\/Aé日"' } },
  { "has a pair of halves decoded", [["\ud83d\uDE00"]], { '"😀"' } },
  {
    "has a replacement for a half alone",
    [=[["\ud83d", "\ude00", "\ud83dx", "\ud83d\u0041"]]=],
    { '├── [0]: "�"', '├── [1]: "�"', '├── [2]: "�x"', '└── [3]: "�A"' },
  },
  { "has a space for a control character", [["a\nb\tc\u0000d\u0085e"]], { '"a b c d e"' } },
  { "may be a key", [[{"a \"b\" \u00e9": "日本"}]], { '"a "b" é": "日本"' } },
  { "may be empty", '{"": ""}', { '"": ""' } },
  {
    "may have what is skipped outside the value",
    '{"a \\" %% b": "%%{init: {}}%%",\n"c": "; accTitle: d"}',
    { '├── "a " %% b": "%%{init: {}}%%"', '└── "c": "; accTitle: d"' },
  },
  { "has no entity codes and no line breaks", '"#35; <br>"', { '"#35; <br>"' } },
})

draws("directive", {
  { "before a value is skipped", '{"a": %%{init: {}}%% 1}', { '"a": 1' } },
  { "over several lines is skipped", '{"a": %%{init: {\n}}%% 1}', { '"a": 1' } },
  {
    "before and after each part is skipped",
    '%%{a}%%{%%{a}%%"a"%%{a\n}%%:%%{a}%%[%%{a}%%1%%{a}%%,%%{a}%% %%{a}%%2 %%{a}%%]%%{a}%%,\n%%{a}%%\n"b": {%%{a}%%}%%{a}%%}%%{a}%%',
    { '├── "a"', "│   ├── [0]: 1", "│   └── [1]: 2", '└── "b": {}' },
  },
  { "in a string or a key is text", '{"%%{a}%%": "b %%{c}%%"}', { '"%%{a}%%": "b %%{c}%%"' } },
})

refuses("directive", {
  { "keeps the lines of errors", '{"a": %%{init: {\n\n}}%% 1,\n"b" 2}', "line 5: expected `:` after the key, got `2`" },
  { "has its own line in an error after it", '{"a": %%{init: {\n}}%% x}', "line 3: expected a value, got `x`" },
  { "that nothing closes is an error", '{"a": %%{init: {} 1}', "line 2: expected a value, got `%`" },
  { "that the next one starts before is an error", "[%%{a %%{b}%% 1]", "line 2: expected a value, got `%`" },
})

T["directive"]["may follow another, many times"] = function()
  eq(lines_of("[" .. ("%%{a\n}%% "):rep(20000) .. "1]"), { "[0]: 1" })
end

T["string"]["is cut at the limit `text`"] = function()
  eq(lines_of('["abcde", "abcdef"]', { text = 5 }), { '├── [0]: "abcde"', '└── [1]: "abcd…"' })
  eq(lines_of('{"abcdef": 1234567}', { text = 5 }), { '"abcd…": 1234567' })
  -- A wide character is not cut in two.
  eq(lines_of('"日本語"', { text = 5 }), { '"日本…"' })
  eq(lines_of('"日本語"', { text = 4 }), { '"日…"' })
  eq(lines_of('"ab"', { text = 1 }), { '"…"' })
  eq(lines_of('"' .. ("a"):rep(80) .. '"'), { '"' .. ("a"):rep(80) .. '"' })
  eq(lines_of('"' .. ("a"):rep(81) .. '"'), { '"' .. ("a"):rep(79) .. '…"' })
end

refuses("mistake", {
  { "of no value", "", "line 1: expected a JSON value, got the end of the text" },
  { "of only statements", "direction LR\n\n", "line 2: expected a JSON value, got the end of the text" },
  { "of a comma after the last key", '{\n"a": 1,\n}', "line 4: expected a key in double quotes, got `}`" },
  { "of a comma after the last item", "[1,]", "line 2: expected a value, got `]`" },
  { "of a missing comma", '{"a": 1\n"b": 2}', "line 3: expected `,` or `}`, got a string" },
  { "of a missing colon", '{"a" 1}', "line 2: expected `:` after the key, got `1`" },
  { "of a missing value", '{"a":}', "line 2: expected a value, got `}`" },
  { "of a key without quotes", "{a: 1}", "line 2: expected a key in double quotes or `}`, got `a`" },
  { "of single quotes", "['a']", "line 2: expected a value, got `'`" },
  { "of an object that is not closed", '{\n"a": 1\n\n', "line 3: expected `,` or `}`, got the end of the text" },
  { "of an array closed as an object", "[1}", "line 2: expected `,` or `]`, got `}`" },
  { "of another word", "[\nTrue]", "line 3: expected a value, got `True`" },
  { "of a comment in the value", "[ // a\n1]", "line 2: expected a value, got `/`" },
  { "of a Mermaid comment in the value", "[1, %% a\n2]", "line 2: expected a value, got `%`" },
  { "of a no-break space in the value", "[\194\1601]", "line 2: expected a value, got `\194\160`" },
  { "of text after the value", "[1] 2", "line 2: expected the end of the line after the JSON value, got `2`" },
  { "of a second value", "[1]\n[2]", "line 3: expected nothing more after the JSON value, got `[`" },
  {
    "of a string that is not closed",
    '["a\n"]',
    'line 2: expected a `"` at the end of the string, got the end of the line',
  },
  {
    "of a string that nothing closes",
    '"a\\"',
    'line 2: expected a `"` at the end of the string, got the end of the text',
  },
  {
    "of a tab in a string",
    '"a\tb"',
    "line 2: expected an escape such as `\\t` in the string, got a control character",
  },
  {
    "of an unknown escape",
    [["\x"]],
    [[line 2: expected an escape of JSON (`\"`, `\\`, `\n`, `\u0041`, ...), got `\x`]],
  },
  {
    "of a short escape",
    [["\u12"]],
    [[line 2: expected an escape of JSON (`\"`, `\\`, `\n`, `\u0041`, ...), got `\u12`]],
  },
  { "of a long word", ("x"):rep(30), "line 2: expected a value, got `" .. ("x"):rep(20) .. "…`" },
})

for _, number in ipairs({ "01", "1.", "-01", "1e", "1.e2", "1-2", "0x1", "1.2.3" }) do
  refuses("mistake", {
    {
      "of the number " .. number,
      number,
      ("line 2: expected a number of JSON, such as `12`, `-0.5` or `1e3`, got `%s`"):format(number),
    },
  })
end

for _, number in ipairs({ "+1", ".5", "-", "NaN" }) do
  refuses("mistake", {
    { "of the number " .. number, number, ("line 2: expected a value, got `%s`"):format(number) },
  })
end

T["mistake"]["of a value on the line of the keyword"] = function()
  local expected = { kind = "syntax", message = "line 1: expected the end of the line after `json`, got `{`" }
  eq({ mermaid.render('json {"a": 1}') }, { nil, expected })
end

local DOCUMENT = '{"a": {"b": [1, {"c": 2}], "d e": [3]}, "f": 4}'

draws("collapsed", {
  {
    "object has the number of its keys",
    "a@{ view: collapsed }\n" .. DOCUMENT,
    {
      '├── "a": {…} 2 keys',
      '└── "f": 4',
    },
  },
  {
    "array has the number of its items",
    DOCUMENT .. '\na.b@{ view: collapsed }\n$.a["d e"]@{view: "collapsed"} %% x',
    {
      '├── "a"',
      '│   ├── "b": […] 2 items',
      '│   └── "d e": […] 1 item',
      '└── "f": 4',
    },
  },
  {
    "path may have an index",
    '["a"].b[1]@{ view: collapsed }\n' .. DOCUMENT,
    {
      '├── "a"',
      '│   ├── "b"',
      "│   │   ├── [0]: 1",
      "│   │   └── [1]: {…} 1 key",
      '│   └── "d e"',
      "│       └── [0]: 3",
      '└── "f": 4',
    },
  },
  { "path may start with an index", "$[0]@{ view: collapsed }\n[[1]]", { "[0]: […] 1 item" } },
  {
    "path is opened again by a later statement",
    'a@{ view: collapsed }\na@{ view: expanded }\n{"a": [1]}',
    { '"a"', "└── [0]: 1" },
  },
  {
    "path that leads to nothing to collapse is ignored",
    'b@{ view: collapsed }\na@{ view: collapsed }\nc@{ view: collapsed }\na.b[0]@{ view: collapsed }\n{"a": 1, "c": {}}',
    { '├── "a": 1', '└── "c": {}' },
  },
  { "document is drawn open, as in Mermaid", '$@{ view: collapsed }\n{"a": 1}', { '"a": 1' } },
  {
    "path is of the first of two equal keys",
    'a@{ view: collapsed }\n{"a": [1], "a": [2]}',
    { '├── "a": […] 1 item', '└── "a"', "    └── [0]: 2" },
  },
  {
    "path may be of a keyword",
    'class@{ view: collapsed }\n{"class": [1]}',
    { '"class": […] 1 item' },
  },
})

T["collapsed"]["is what is nested deeper than the limit `depth`"] = function()
  eq(lines_of(DOCUMENT, { depth = 1 }), { '├── "a": {…} 2 keys', '└── "f": 4' })
  eq(lines_of(DOCUMENT, { depth = 2 }), {
    '├── "a"',
    '│   ├── "b": […] 2 items',
    '│   └── "d e": […] 1 item',
    '└── "f": 4',
  })
  -- A statement does not open it.
  eq(lines_of("a@{ view: expanded }\n" .. DOCUMENT, { depth = 1 })[1], '├── "a": {…} 2 keys')
  -- By default 20 levels are drawn.
  local lines = lines_of(("["):rep(21) .. "1" .. ("]"):rep(21))
  eq({ #lines, vim.trim(lines[20]) }, { 20, "└── [0]: […] 1 item" })
end

refuses("collapsed", {
  {
    "in another view",
    "a@{ view: open }\n{}",
    "line 2: expected `@{ view: collapsed }` or `@{ view: expanded }`, got `@{ view: open }`",
  },
  {
    "without an end",
    "a@{ view: collapsed\n{}",
    "line 2: expected `@{ view: collapsed }` or `@{ view: expanded }`, got `@{ view: collapsed`",
  },
  {
    "without a key",
    'a.@{ view: collapsed }\n""',
    'line 2: expected a path such as `key[0].other` or `["a key"]`, got `a.`',
  },
  {
    "at a bad index",
    'a[01]@{ view: collapsed }\n""',
    'line 2: expected a path such as `key[0].other` or `["a key"]`, got `a[01]`',
  },
  {
    "with text after it",
    "a@{ view: collapsed } b\n1",
    "line 2: expected the end of the line after the statement, got `b`",
  },
})

draws("statement", {
  {
    "of styling is ignored",
    'classDef hot,warm fill:#f96\nclass a,["b c"][0] hot\nstyle a fill:#f00 %% x\nclick a "https://x.y"\na:::hot\n\n{"a": 1}\nclass a hot\nstyle a color:red',
    { '"a": 1' },
  },
  { "of a direction is ignored", "direction TB\n1\n  direction RL %% x", { "1" } },
  {
    "of a comment, a directive or a text for screen readers is skipped",
    "%% a\n%%{init: {\n}}%% %% b\naccTitle: c\naccDescr: {\naccDescr {\n[2]\n}\n1 %% d\n%%{e\n%% f",
    { "1" },
  },
  {
    "may have no-break spaces around it, as the value may",
    '\194\160\n\194\160direction\194\160LR\194\160\naccTitle\194\160: x\naccDescr\194\160{\n}\na@{\194\160view: collapsed }\194\160\n\194\160{"a": [1]}\194\160\n\194\160\n',
    { '"a": […] 1 item' },
  },
})

refuses("statement", {
  {
    "of no direction",
    "direction XY\n1",
    "line 2: expected `TB`, `TD`, `BT`, `LR` or `RL` after `direction`, got `XY`",
  },
  { "that is unknown", "link a b\n1", "line 2: expected a value, got `link`" },
  { "of a text that is not closed", "1\naccDescr {\n", "line 3: `accDescr` is not closed" },
})

T["title"] = function()
  eq(assert(mermaid.render('---\ntitle: T\n---\njson\n{"abc": 1}')).lines, { "   T", '"abc": 1' })
end

T["size"] = MiniTest.new_set()

T["size"]["over the nodes is an error"] = function()
  local function array(count)
    return "[1" .. (",1"):rep(count - 1) .. "]"
  end
  eq(#lines_of(array(500)), 500)
  eq({ render(array(501)) }, { nil, { kind = "too_large", message = "too large to draw (501 nodes)" } })
  -- What is collapsed does not count.
  eq(lines_of('a@{ view: collapsed }\n{"a": ' .. array(501) .. "}"), { '"a": […] 501 items' })
end

T["size"]["over 256 levels is an error"] = function()
  local function nested(count)
    return ("["):rep(count) .. "1" .. ("]"):rep(count)
  end
  eq(#lines_of(nested(256)), 20)
  eq({ render("\n" .. nested(257)) }, {
    nil,
    { kind = "too_large", message = "line 3: too large to draw (nested deeper than 256 levels)" },
  })
end

T["size"]["of the title is that of the columns too"] = function()
  local source = "---\ntitle: " .. ("x"):rep(701) .. "\n---\njson\n1"
  eq({ mermaid.render(source) }, { nil, { kind = "too_large", message = "too large to draw (701 columns)" } })
end

T["parse()"] = MiniTest.new_set()

T["parse()"]["gives the document"] = function()
  eq(json.parse({ "", "json", '{"a": ["b"]}' }, neovim), {
    kind = "object",
    text = "",
    entries = {
      {
        key = "a",
        value = { kind = "array", text = "", entries = { { value = { kind = "string", text = "b", entries = {} } } } },
      },
    },
  })
end

T["parse()"]["does not know another keyword"] = function()
  local _, err = json.parse({ "yaml", "a: 1" }, neovim)
  eq(err, { kind = "syntax", message = 'line 1: cannot parse "yaml"' })
end

return T
