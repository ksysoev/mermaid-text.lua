-- The YAML diagrams: the parser (lua/mermaid_text/yaml.lua), the reader of the document (lua/mermaid_text/yaml_reader.lua)
-- and what render() draws. How values are drawn is in tests/test_json.lua, and the example of Mermaid's documentation in
-- tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local yaml = require("mermaid_text.yaml")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- `body` being the lines after the keyword.
local function render(body, limits)
  return mermaid.render("yaml\n" .. body, { measure = neovim, limits = limits and { yaml = limits } })
end

local function lines_of(body, limits)
  local diagram, err = render(body, limits)
  return assert(diagram, err and err.message).lines
end

-- A value of the parser on one line, close to JSON: strings in quotes, `*` before what an alias stands for.
local function show(value)
  local mark = value.alias and "*" or ""
  if value.kind == "string" then
    return mark .. '"' .. value.text .. '"'
  elseif value.kind == "literal" then
    return mark .. value.text
  elseif value.cyclic then
    return mark .. "cycle"
  end
  local entries = {}
  for index, entry in ipairs(value.entries) do
    entries[index] = (entry.key and entry.key .. ": " or "") .. show(entry.value)
  end
  local list = table.concat(entries, ", ")
  return mark .. (value.kind == "object" and "{" .. list .. "}" or "[" .. list .. "]")
end

-- A case for each { name, body, the value as show() writes it }.
local function reads(set, cases)
  T[set] = T[set] or MiniTest.new_set()
  for _, case in ipairs(cases) do
    T[set][case[1]] = function()
      local value, err = yaml.parse(vim.split("yaml\n" .. case[2], "\n"), neovim)
      eq(show(assert(value, err and err.message)), case[3])
    end
  end
end

-- A case for each { name, body, message, kind }.
local function refuses(set, cases)
  T[set] = T[set] or MiniTest.new_set()
  for _, case in ipairs(cases) do
    T[set][case[1]] = function()
      eq({ render(case[2]) }, { nil, { kind = case[4] or "syntax", message = case[3] } })
    end
  end
end

T["the example of the documentation"] = function()
  local body = "name: deploy-docs\non:\n  push:\n    branches:\n      - develop\njobs:\n  build:\n"
    .. "    runs-on: ubuntu-latest\n    steps:\n      - uses: actions/checkout@v4\n      - run: pnpm build"
  local json = '{"name": "deploy-docs", "on": {"push": {"branches": ["develop"]}}, "jobs": {"build": {'
    .. '"runs-on": "ubuntu-latest", "steps": [{"uses": "actions/checkout@v4"}, {"run": "pnpm build"}]}}}'
  eq(assert(render(body)).chunks, assert(mermaid.render("json\n" .. json, { measure = neovim })).chunks)
end

reads("block mapping", {
  { "has entries in the order of the source", "b: 1\na: x", '{b: 1, a: "x"}' },
  { "may be nested", "a:\n  b:\n      c: 1\n  d: 2\ne: 3", "{a: {b: {c: 1}, d: 2}, e: 3}" },
  { "keeps a key that is there twice", "a: 1\na: 2", "{a: 1, a: 2}" },
  { "has null for a value that is left out", "a:\nb: # x\nc:\n\n", "{a: null, b: null, c: null}" },
  { "may have quoted keys", "\"a: \\\"b\": 1\n'c''d' : 2", "{a: \"b: 1, c'd: 2}" },
  {
    "may have punctuation in its keys",
    "a b: 1\na#b: 2\na:b: 3\n-x: 4\n?y: 5\n<<: 6\n日本: 7",
    "{a b: 1, a#b: 2, a:b: 3, -x: 4, ?y: 5, <<: 6, 日本: 7}",
  },
  {
    "has numbers as keys, as written, and words that are no string",
    "1.0: a\n~: b\nTrue: c",
    '{1.0: "a", null: "b", true: "c"}',
  },
  { "may have Windows line ends", "a:\r\n  b: 1\r\nc: |\r\n  x\r\n  y\r\n", '{a: {b: 1}, c: "x\ny\n"}' },
  { "may be indented as a whole", "    a:\n      b: 1\n\n# x\n    c: 2", "{a: {b: 1}, c: 2}" },
})

reads("block sequence", {
  { "has items", "- a\n- 1\n-\n- # x\n-   b", '["a", 1, null, null, "b"]' },
  { "may be nested on a line", "- - a\n  - b\n-  - - c", '[["a", "b"], [["c"]]]' },
  { "may be nested on the next lines", "-\n  - a\n-\n  b: 1", '[["a"], {b: 1}]' },
  { "may have mappings", "- a: 1\n  b: 2\n-   c:\n      d: 3", "[{a: 1, b: 2}, {c: {d: 3}}]" },
  { "may be as far in as its key", "a:\n- 1\n- 2\nb:\n  - 3", "{a: [1, 2], b: [3]}" },
})

reads("flow collection", {
  { "may be a mapping", "{a: 1, 'b': [x, y], \"c\":2, d, e: }", '{a: 1, b: ["x", "y"], c: 2, d: null, e: null}' },
  { "may be a sequence", "a: [1, 'x, y', {b: c}, [], {}, ]", '{a: [1, "x, y", {b: "c"}, [], {}]}' },
  {
    "may be on several lines",
    "a: [1, # one\n  two\n  words,\n# x\n3\n]\nb: {\n  c: d\n}",
    '{a: [1, "two words", 3], b: {c: "d"}}',
  },
  { "has plain scalars with colons", "{a: http://x.y/z, b:c: 1}", '{a: "http://x.y/z", b:c: 1}' },
  { "may be indented with tabs", '\t{\n\t"a": 1\n\t}', "{a: 1}" },
  { "may have a question mark as a key", "{?: 1, ?a: 2}", "{?: 1, ?a: 2}" },
})

reads("plain scalar", {
  {
    "may have punctuation",
    "- a#b\n- it's\n- -x\n- ?x\n- :x\n- a, [b] {c}\n- x ! & *",
    '["a#b", "it\'s", "-x", "?x", ":x", "a, [b] {c}", "x ! & *"]',
  },
  { "may be on several lines", "a: b\n  c\n   d\n\n\n  e\nf: 1", '{a: "b c d\n\ne", f: 1}' },
  { "ends at a comment", "a: it's # b\nb: c #\nd: e#", '{a: "it\'s", b: "c", d: "e#"}' },
  { "may be the document", "just\ntext", '"just text"' },
  { "may have no-break spaces", "a: \194\160b", '{a: "\194\160b"}' },
})

reads("quoted scalar", {
  { "may be in single quotes", "'it''s \\n \"x\" # y'", '"it\'s \\n "x" # y"' },
  { "may be in double quotes", [["\"\\\/\t\x41\u00e9\U0001F600\_\e' # y"]], '""\\/\tAé😀\194\160\27\' # y"' },
  { "has a pair of halves decoded", [["\ud83d\uDE00"]], '"😀"' },
  { "may be on several lines", "a: 'b \n\n  c\n d'\ne: \"f \\\n   g\\\\\n   h\"", '{a: "b\nc d", e: "f g\\ h"}' },
  { "may be empty", "- ''\n- \"\"", '["", ""]' },
  { "is a string, whatever its text", "['1', \"true\", 'null', '']", '["1", "true", "null", ""]' },
})

reads("block scalar", {
  { "may be literal", "a: |\n  b\n   c\n\n  # d\ne: 1", '{a: "b\n c\n\n# d\n", e: 1}' },
  { "may be folded", "a: >\n  b\n  c\n\n  d\n   e\n  f\n", '{a: "b c\nd\n e\nf\n"}' },
  {
    "may lose or keep the line breaks at its end",
    "- |-\n  a\n\n- |+\n  b\n\n- >- # x\n  c\n- d",
    '["a", "b\n\n", "c", "d"]',
  },
  { "may say its indentation", "a: |2\n    b\n   c\nd: >-1\n  e", '{a: "  b\n c\n", d: " e"}' },
  { "may be empty", "a: |\nb: >-\n", '{a: "", b: ""}' },
  { "may be the document", "|\n  a\n  b: 1", '"a\nb: 1\n"' },
  { "may look like anything", "a: |\n  !x\n  ? y\n  ---\n  *z", '{a: "!x\n? y\n---\n*z\n"}' },
})

reads("scalar", {
  {
    "may be a number, as written",
    "[1.0, 0x1F, 0o17, 0b11, -1.5e-3, +2, .5, 1., 007]",
    "[1.0, 0x1F, 0o17, 0b11, -1.5e-3, +2, .5, 1., 007]",
  },
  { "may be no finite number", "[.inf, -.Inf, +.INF, .nan, .NaN]", "[.inf, -.Inf, +.INF, .nan, .NaN]" },
  { "may be true or false", "[true, True, TRUE, false, False, FALSE]", "[true, true, true, false, false, false]" },
  { "may be null", "[null, Null, NULL, ~]", "[null, null, null, null]" },
  {
    "is a string otherwise",
    "[1.2.3, 1_000, 0x, 1e, ., yes, nan, -.nan, tRue, +]",
    '["1.2.3", "1_000", "0x", "1e", ".", "yes", "nan", "-.nan", "tRue", "+"]',
  },
})

reads("comment", {
  { "is skipped", "# a\n\na: 1 # b\n  # c\n#d\nb: # e\n  # f\n  c: 2\n# g", "{a: 1, b: {c: 2}}" },
  { "of Mermaid is text", "a: 50%% off\nb%%: 1", '{a: "50%% off", b%%: 1}' },
})

reads("alias", {
  {
    "stands for a value of any kind",
    "a: &a x\nb: &b 'y'\nc: &c {d: 1}\ne: &e\n  - 2\nf: &f\ng: &g |\n  z\nh: [*a, *b, *c, *e, *f, *g]",
    '{a: "x", b: "y", c: {d: 1}, e: [2], f: null, g: "z\n", h: [*"x", *"y", *{d: 1}, *[2], *null, *"z\n"]}',
  },
  { "stands for a sequence as far in as its key", "a: &a\n- 1\nb: *a", "{a: [1], b: *[1]}" },
  { "stands for the item of a sequence", "- &a\n  b: 1\n- *a\n- &c\n- *c", "[{b: 1}, *{b: 1}, null, *null]" },
  { "stands for a value on the line after its anchor", "a:\n  &a\n  b: 1\nc: *a", "{a: {b: 1}, c: *{b: 1}}" },
  { "stands for the last value of its name", "a: &x 1\nb: *x\nc: &x 2\nd: *x", "{a: 1, b: *1, c: 2, d: *2}" },
  {
    "may be in brackets",
    "{a: &a [1], b: *a, &k c: 2, *k : 3, d: &e, f: *e}",
    "{a: [1], b: *[1], c: 2, c: 3, d: null, f: *null}",
  },
  {
    "may be a key of merging, which is an ordinary key",
    "a: &a {b: 1}\nc:\n  <<: *a",
    "{a: {b: 1}, c: {<<: *{b: 1}}}",
  },
  { "may be in the value it stands for", "&r\na: &a\n  b: *a\n  c: [*r]", "{a: {b: *cycle, c: [*cycle]}}" },
})

T["alias"]["draws the anchored value"] = function()
  eq(lines_of("db: &db\n  image: postgres\n  ports: [5432]\nreplica: *db"), {
    '├── "db"',
    '│   ├── "image": "postgres"',
    '│   └── "ports"',
    "│       └── [0]: 5432",
    '└── "replica"',
    '    ├── "image": "postgres"',
    '    └── "ports"',
    "        └── [0]: 5432",
  })
end

T["alias"]["in the value it stands for is collapsed, whatever a statement says"] = function()
  local expected = { '"a"', "├── [0]: 1", "└── [1]: […] 2 items" }
  eq(lines_of("a: &a [1, *a]"), expected)
  eq(lines_of("a[1]@{ view: expanded }\na: &a [1, *a]"), expected)
end

T["alias"]["of aliases of aliases is counted no further than the limit"] = function()
  local lines = { "a0: &a0 [1, 1]" }
  for index = 1, 60 do
    lines[#lines + 1] = ("a%d: &a%d [*a%d, *a%d]"):format(index, index, index - 1, index - 1)
  end
  local diagram, err = render(table.concat(lines, "\n"))
  eq(diagram, nil)
  eq(err and err.kind, "too_large")
  eq(err and err.message, "too large to draw (more than 500 nodes)")
end

refuses("alias", {
  { "without an anchor before it", "a: *b\nb: &b 1", "line 2: the alias `*b` has no anchor before it" },
  { "without a name", "a: * b", "line 2: expected a name after `*`, got ` `" },
  { "with an anchor", "a: &a 1\nb: &b *a", "line 3: expected a value after the anchor, got an alias" },
  { "with text after it", "a: &a 1\nb: *a b", "line 3: expected the end of the line after the value, got `b`" },
  { "for a value with two anchors", "a: &a\n  &b 1", "line 3: expected one anchor for a value, got a second one" },
})

refuses("indentation", {
  { "of an entry under a scalar", "a: 1\n  b: 2", "line 3: bad indentation" },
  { "of an entry that is too far in", "a:\n  b: 1\n   c: 2", "line 4: bad indentation" },
  { "of an entry between two levels", "a:\n    b: 1\n  c: 2", "line 4: bad indentation" },
  { "of an entry after brackets", "a: [1]\n  b: 2", "line 3: bad indentation" },
  { "less than that of the document", "  a: 1\nb: 2", "line 3: bad indentation" },
  { "of text after a comment", "a: b # c\n  d", "line 3: bad indentation" },
  { "with a tab", "a:\n\tb: 1", "line 3: expected spaces for the indentation, got a tab" },
  { "with a tab, of the first line", "\ta: 1", "line 2: expected spaces for the indentation, got a tab" },
  { "with a tab, of text", "a: b\n\tc", "line 3: expected spaces for the indentation, got a tab" },
  { "of a sequence after a mapping", "a: 1\n- b", "line 3: expected a key and `:`, got `-`" },
  { "of a mapping after a sequence", "- a\nb: 1", "line 3: expected nothing more after the YAML value, got `b`" },
})

refuses("mistake", {
  { "of a single quote that is not closed", "a: 1\nb: 'c\nd: 2", "line 3: the quote `'` is not closed" },
  { "of a double quote that is not closed", 'a: "b\\"\nc: 2', 'line 2: the quote `"` is not closed' },
  { "of a quoted key that is not closed", '"a: 1', 'line 2: the quote `"` is not closed' },
  { "of a bracket that is not closed", "a: 1\nb: [1,\n  2\n", "line 3: the bracket `[` is not closed" },
  { "of a brace that is not closed", "{a: ", "line 2: the bracket `{` is not closed" },
  { "of another bracket", "[1}", "line 2: expected `,` or `]`, got `}`" },
  { "of a missing comma", "[1\n{}]", "line 3: expected `,` or `]`, got `{`" },
  { "of a comma without a value", "[1,,2]", "line 2: expected a value or `]`, got `,`" },
  { "of a key without a colon", "a: 1\nb\nc: 2", "line 3: expected a key and `:`, got `b`" },
  { "of two keys on a line", "a: b: c", "line 2: a value with `: ` in it must be in quotes" },
  { "of text after a quoted scalar", "a: 'b' c", "line 2: expected the end of the line after the value, got `c`" },
  { "of a sequence on the line of its key", "a: - b", "line 2: expected a value, got `-`" },
  { "of a reserved character", "a: @b", "line 2: expected a value, got `@`" },
  { "of a backtick", "a: `b`", "line 2: expected a value, got a backtick" },
  { "of a dash in brackets", "[- a]", "line 2: expected a value, got `-`" },
  {
    "of an unknown escape",
    [[a: "\q"]],
    [[line 2: expected an escape of YAML (`\"`, `\\`, `\n`, `\u0041`, ...), got `\q`]],
  },
  {
    "of a character that does not exist",
    [["\U00110000"]],
    [[line 2: expected an escape of YAML (`\"`, `\\`, `\n`, `\u0041`, ...), got `\U00110000`]],
  },
  {
    "of the header of a block scalar",
    "a: |x\n  b",
    "line 2: expected the end of the line after the value, got `x`",
  },
  {
    "of the indentation of a block scalar",
    "a: |0\n  b",
    "line 2: expected an indentation from 1 to 9, `+` or `-` after `|`, got `0`",
  },
  { "of a control character", "a: 1\nb: \1", "line 3: expected text, got a control character" },
  { "of no value", "direction LR\n# a", "line 3: expected a YAML value, got the end of the text" },
  { "of an empty document", "---\n...", "line 3: expected a YAML value, got the end of the text" },
})

refuses("tag", {
  { "of a value", "a: 1\nb: !!str 2", "line 3: tags are not supported yet", "unsupported" },
  { "of a key", "!a b: 1", "line 2: tags are not supported yet", "unsupported" },
  { "of a mapping", "a: !b\n  c: 1", "line 2: tags are not supported yet", "unsupported" },
  { "of an item", "- !a b", "line 2: tags are not supported yet", "unsupported" },
  { "in brackets", "[1,\n!a 2]", "line 3: tags are not supported yet", "unsupported" },
  { "after an anchor", "a: &b !c d", "line 2: tags are not supported yet", "unsupported" },
})

refuses("complex key", {
  { "with a value", "a: 1\n? b\n: 2", "line 3: complex keys are not supported yet", "unsupported" },
  { "alone on a line", "?\n  a", "line 2: complex keys are not supported yet", "unsupported" },
  { "of an item", "- ? a", "line 2: complex keys are not supported yet", "unsupported" },
  { "in brackets", "{? a: 1}", "line 2: complex keys are not supported yet", "unsupported" },
  { "that is a collection", "{[1, 2]: 3}", "line 2: complex keys are not supported yet", "unsupported" },
})

reads("document", {
  { "may start with `---` and end with `...`", "\n--- # a\nb: 1\n... # c\n\n# d", "{b: 1}" },
  { "may be further in than the marker of its end", "  a: 1\n...", "{a: 1}" },
  { "may be further in than its markers", "---\n  a: 1\n...", "{a: 1}" },
  { "may have dashes and points at the start of a line", "---a: 1\n...b: 2", "{---a: 1, ...b: 2}" },
})

refuses("document", {
  { "after another one", "a: 1\n---\nb: 2", "line 3: several documents are not supported yet", "unsupported" },
  {
    "after the end of another one",
    "- 1\n...\n\n- 2",
    "line 5: several documents are not supported yet",
    "unsupported",
  },
  { "after an empty one", "---\n---\na: 1", "line 3: several documents are not supported yet", "unsupported" },
  { "on the line of its marker", "--- a: 1", "line 2: expected the end of the line after `---`" },
  { "after the marker of its end", "a: 1\n... b", "line 3: expected the end of the line after `...`" },
})

reads("statement", {
  {
    "of styling is ignored",
    'direction TB\nclassDef hot,warm fill: #f96\nclass a["b c"][0] hot %% x\nstyle a fill:#f00\n'
      .. 'click a "https://x.y" "b: c"\nclick a call b()\na.b:::hot\na: 1',
    "{a: 1}",
  },
  {
    "of a comment, a directive or a text for screen readers is skipped",
    "%% a\n%%{init: {\n}}%%\naccTitle: c\naccDescr {\nd: 2\n}\n\na: 1",
    "{a: 1}",
  },
  { "may be a key of the document", "class: 1\nstyle: 2\ndirection: 3", "{class: 1, style: 2, direction: 3}" },
  { "may be the start of a key", "class size: 1\nstyle-guide: 2", "{class size: 1, style-guide: 2}" },
  { "in a comment is none", "# a.b@{ view: collapsed }\na: 1", "{a: 1}" },
  { "of a class in a comment is none", "#a:::hot\na: 1", "{a: 1}" },
  { "in an item is none", "- a b@{ view: 1 }", '[{a b@{ view: "1 }"}]' },
  { "may end on the first line of the document", "%%{init: {}}%% a: 1\nb: 2", "{a: 1, b: 2}" },
  { "may be the start of the first key", "click rate in %: 1", "{click rate in %: 1}" },
  { "is part of the document below `---`", "---\naccTitle: 1\nclass a b: 2", "{accTitle: 1, class a b: 2}" },
  { "is part of the document after its first line", "a: 1\ndirection: LR", '{a: 1, direction: "LR"}' },
})

refuses("statement", {
  { "after the document", "a: 1\nclass a hot", "line 3: expected a key and `:`, got `class`" },
  {
    "of no direction",
    "direction XY\na: 1",
    "line 2: expected `TB`, `TD`, `BT`, `LR` or `RL` after `direction`, got `XY`",
  },
})

local KEYS = "anchors and aliases of keys are not supported yet"

refuses("complex key", {
  { "in a sequence in brackets", '["a": 1]', "line 2: keys in `[...]` are not supported yet", "unsupported" },
  { "that is a collection in a block", "a:\n  [1, 2]: 3", "line 3: complex keys are not supported yet", "unsupported" },
  {
    "that is a collection after a key",
    "a: 1\n{b: 2} :\n  3",
    "line 3: complex keys are not supported yet",
    "unsupported",
  },
  { "with an anchor", "&a b: 1", "line 2: " .. KEYS, "unsupported" },
  { "with an anchor, of an item", "- &a b: 1", "line 2: " .. KEYS, "unsupported" },
  { "with an anchor, after a key", "a: 1\n&a b: 1", "line 3: " .. KEYS, "unsupported" },
  { "that is an alias", "a: &a b\n*a : 1", "line 3: " .. KEYS, "unsupported" },
})

reads("block sequence", {
  { "may have tabs after its dashes", "-\ta\n- \t{b: 1}", '["a", {b: 1}]' },
})

reads("alias", {
  { "stands for a sequence below its anchor, as far in as its key", "a:\n  &a\n- 1\nb: *a", "{a: [1], b: *[1]}" },
})

reads("quoted scalar", {
  { "has a replacement for half of a character", [["\U0000D800"]], '"\239\191\189"' },
})

reads("block scalar", {
  { "may keep the line breaks at the end of the diagram", "a: |+\n  b\n\n", '{a: "b\n\n"}' },
  { "may end with the diagram", "a: |+\n  b", '{a: "b\n"}' },
})

refuses("indentation", {
  { "with a tab, after a dash", "-\ta: 1", "line 2: expected spaces for the indentation, got a tab" },
})

refuses("document", {
  {
    "after one that is further in",
    "  a: 1\n---\n  b: 2",
    "line 3: several documents are not supported yet",
    "unsupported",
  },
  { "with a directive", "%YAML 1.2\n---\na: 1", "line 2: directives of YAML are not supported yet", "unsupported" },
})

reads("statement", {
  { "may be the start of a first key of several words", "direction of travel: 1", "{direction of travel: 1}" },
})

refuses("statement", {
  {
    "with a key that needs quotes",
    "jobs.runs-on@{ view: collapsed }\na: 1",
    'line 2: expected a path such as `key[0].other` or `["a key"]`, got `jobs.runs-on`',
  },
  {
    "with a key of two words",
    "my key@{ view: collapsed }\na: 1",
    'line 2: expected a path such as `key[0].other` or `["a key"]`, got `my key`',
  },
  {
    "of a class for a key that needs quotes",
    "runs-on:::hot\na: 1",
    'line 2: expected a path such as `key[0].other` or `["a key"]`, got `runs-on`',
  },
})

T["collapsed"] = MiniTest.new_set()

T["collapsed"]["value has the number of its entries"] = function()
  eq(lines_of('a.b@{ view: collapsed }\n["c d"]@{ view: collapsed }\na:\n  b: {x: 1, y: 2}\nc d: [1]'), {
    '├── "a"',
    '│   └── "b": {…} 2 keys',
    '└── "c d": […] 1 item',
  })
end

T["collapsed"]["value may have a comment sign in its key"] = function()
  eq(
    lines_of('a["50%% off"]@{ view: collapsed }\na:\n  50%% off: [1]'),
    { '"a"', '└── "50%% off": […] 1 item' }
  )
end

T["collapsed"]["value may be that of an alias, but no path leads on from one"] = function()
  local body = "a: &a {b: [1]}\nc: *a"
  eq(
    lines_of("c@{ view: collapsed }\n" .. body),
    { '├── "a"', '│   └── "b"', "│       └── [0]: 1", '└── "c": {…} 1 key' }
  )
  eq(lines_of("c.b@{ view: collapsed }\n" .. body), lines_of(body))
end

T["collapsed"]["is what is nested deeper than the limit `depth`"] = function()
  eq(lines_of("a:\n  b:\n    - 1", { depth = 1 }), { '"a": {…} 1 key' })
end

T["text"] = function()
  -- Line breaks are spaces, and what is over the limit `text` is cut.
  eq(lines_of("a: |\n  b\n  c"), { '"a": "b c "' })
  eq(lines_of("abcdef: ghijkl", { text = 5 }), { '"abcd…": "ghij…"' })
end

T["the line of the keyword"] = MiniTest.new_set()

T["the line of the keyword"]["may be yaml-beta, with a comment"] = function()
  eq(assert(mermaid.render("yaml-beta %% a\nb: 1")).lines, { '"b": 1' })
end

T["the line of the keyword"]["has no value"] = function()
  local expected = { kind = "syntax", message = "line 1: expected the end of the line after `yaml`, got `a`" }
  eq({ mermaid.render("yaml a: 1") }, { nil, expected })
end

T["title"] = function()
  eq(assert(mermaid.render("---\ntitle: T\n---\nyaml\n---\nabc: 1")).lines, { "   T", '"abc": 1' })
end

T["size"] = MiniTest.new_set()

T["size"]["over the nodes is an error"] = function()
  eq(#lines_of(("- 1\n"):rep(500)), 500)
  eq({ render(("- 1\n"):rep(501)) }, { nil, { kind = "too_large", message = "too large to draw (501 nodes)" } })
end

T["size"]["over 64 levels is an error"] = function()
  local err = { kind = "too_large", message = "line 2: too large to draw (nested deeper than 64 levels)" }
  eq(#lines_of(("["):rep(64) .. ("]"):rep(64)), 20)
  eq({ render(("["):rep(65) .. ("]"):rep(65)) }, { nil, err })
  eq(#lines_of(("- "):rep(64) .. "a"), 20)
  eq({ render(("- "):rep(65) .. "a") }, { nil, err })
end

T["size"]["does not make the reading slow"] = function()
  local start = vim.uv.hrtime()
  render('"' .. ("\\\\"):rep(100000) .. '"')
  render("a: b" .. (" "):rep(200000) .. "c")
  render("a: b\n" .. ("  c\n"):rep(50000))
  render(("@{"):rep(50000) .. (":"):rep(50000))
  eq((vim.uv.hrtime() - start) / 1e9 < 5, true)
end

reads("directive", {
  { "before a value is skipped", "a: %%{init: {}}%% 1", "{a: 1}" },
  { "over several lines before a value is skipped", "a: %%{init: {\n}}%% 1\nb: 2", "{a: 1, b: 2}" },
  { "after a value is skipped", "a: 1 %%{init: {}}%%\nb: %%{a}%%\n- 2", "{a: 1, b: [2]}" },
  { "on lines of its own is skipped", "a: 1\n%%{init: {\n  b: 1\n}}%%\nc: 2", "{a: 1, c: 2}" },
  { "around a key is skipped", "a: 1\n%%{a}%%b%%{a}%%: 2", "{a: 1, b: 2}" },
  { "after a dash is skipped", "- %%{a}%% 1\n-%%{a}%% - 2", "[1, [2]]" },
  { "around the marker of the document is skipped", "---\n%%{a}%%\na: 1\n... %%{a}%%", "{a: 1}" },
  {
    "in brackets is skipped",
    "a: %%{a}%%[%%{a}%%1%%{a}%%,%%{a\n}%% {%%{a}%%b%%{a}%%: %%{a}%%2%%{a}%%}%%{a}%%]",
    "{a: [1, {b: 2}]}",
  },
  { "just before a brace is skipped", "a: %%{a}%%{b: %%{a}%%{c: 1}}", "{a: {b: {c: 1}}}" },
  { "in a plain scalar is taken out", "a: it's b%%{a}%%c, \"d %%{a}%%e", '{a: "it\'s bc, "d e"}' },
  { "in a comment is taken out", "a: 1 # don't \"b %%{a\n}%% c\nd: 2", "{a: 1, d: 2}" },
  { "in quotes is text", "a: \"%%{a}%%\"\n'%%{b}%%': 'it''s %%{c}%%'", '{a: "%%{a}%%", %%{b}%%: "it\'s %%{c}%%"}' },
  { "in quotes over lines is text", 'a: "b\n  %%{a}%%" %%{a}%%\nc: 1', '{a: "b %%{a}%%", c: 1}' },
  {
    "in quotes in brackets is text",
    [=[[{"a"%%{a}%%:"%%{b}%%", c: '%%{d}%%'}, "%%{e}%%"]]=],
    '[{a: "%%{b}%%", c: "%%{d}%%"}, "%%{e}%%"]',
  },
  {
    "in quotes after another one is text",
    'a:%%{a}%% "%%{b}%%"\nc: &d %%{a}%% "%%{e}%%"',
    '{a: "%%{b}%%", c: "%%{e}%%"}',
  },
  {
    "in a block scalar is text",
    '- a: |\n\n    "%%{a}%%\n   \n  b: >2-\n      %%{b}%%\n- |\n %%{c}%%\n- %%{d}%% 1',
    '[{a: "\n"%%{a}%%\n", b: "  %%{b}%%"}, "%%{c}%%\n", 1]',
  },
  { "before a block scalar at the end keeps its line breaks", "%%{a}%%a: %%{a}%% |+\n  b\n\n", '{a: "b\n\n"}' },
  { "before a block scalar at the end adds no line break", "a: %%{a}%% |+\n  b", '{a: "b\n"}' },
  {
    "after a block scalar on a line of its own is skipped",
    "a:\n  |\nb: %%{a}%% 1\nc:\n  |1\n  %%{b}%%\nd: %%{a}%% 2",
    '{a: "", b: 1, c: " %%{b}%%\n", d: 2}',
  },
  {
    "after a plain scalar that goes on with a quote is skipped",
    "a: rock\n  'n roll\nb: 1\nc: %%{a}%% 2\nd: '%%{b}%%'",
    [[{a: "rock 'n roll", b: 1, c: 2, d: "%%{b}%%"}]],
  },
  {
    "is text in what is below a plain scalar that goes on with a bracket or a `|`",
    "a: b\n  [1\nc: |\n  %%{a}%%\nd: e\n  |\nf: %%{b}%% 1",
    '{a: "b [1", c: "%%{a}%%\n", d: "e |", f: 1}',
  },
  { "in quotes after an anchor with a `%` is text", 'a: &b%c%%{d}%%e "%%{a}%%"', '{a: "%%{a}%%"}' },
  {
    "after a plain scalar of a dash and a quote is skipped",
    "a: -'tis\nb: %%{a}%% 1\nc: '%%{b}%%'",
    [[{a: "-'tis", b: 1, c: "%%{b}%%"}]],
  },
  { "in quotes below the marker is text", "%%{a}%%---\n'%%{b}%%'", '"%%{b}%%"' },
  {
    "is text below a marker with a blank, a comment or a directive after it",
    "--- %%{a}%% # b\na: |\n  %%{a}%%\nb:\n- '%%{b}%%'",
    '{a: "%%{a}%%\n", b: ["%%{b}%%"]}',
  },
  {
    "is skipped on a line that is less indented than the block scalar around it",
    "a: |\n  b\n%%{a\n}%%\n  'tis %%{b}%%\n%%{a}%%  c %%{c}%%\n%%{a}%%d: '%%{d}%%'",
    '{a: "b\n\n\'tis %%{b}%%\nc %%{c}%%\n", d: "%%{d}%%"}',
  },
  { "in quotes after an anchor with a `*` is text", 'a: &b%*c "%%{a}%%"', '{a: "%%{a}%%"}' },
  { "in quotes after an alias in braces is text", "- &a%b c\n- {*a%b :'%%{b}%%'}", '["c", {c: "%%{b}%%"}]' },
  { "that nothing closes is text", "a: 1 %%{b\nc: 2", '{a: "1 %%{b", c: 2}' },
})

refuses("directive", {
  { "keeps the lines of errors", "a: %%{init: {\n\n}}%% 1\nb: [", "line 5: the bracket `[` is not closed" },
  {
    "has its own line in an error after it",
    "b: 1\na: %%{init: {\n}}%% [}",
    "line 4: expected a value or `]`, got `}`",
  },
  {
    "keeps the line of an error before it",
    "b: 1\na: [} %%{init: {\n}}%% ]",
    "line 3: expected a value or `]`, got `}`",
  },
  {
    "keeps the line of a second document",
    "  a: 1\n%%{a\n}%%\n%%{a\n}%%---\nb: 2",
    "line 6: several documents are not supported yet",
    "unsupported",
  },
  { "keeps the lines below the marker", "--- %%{a\n}%%\n  a: 1\n  b: @", "line 5: expected a value, got `@`" },
})

T["directive"]["that nothing closes may be there many times"] = function()
  local value = assert(yaml.parse(vim.split("yaml\n" .. ("- 'a' # %%{\n"):rep(20000), "\n"), neovim))
  eq(#value.entries, 20000)
end

return T
