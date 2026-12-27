-- The ER diagrams: the parser (lua/mermaid_text/er.lua) and what render() draws of it. The examples of Mermaid's
-- documentation are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local check = require("tests.check")
local er = require("mermaid_text.er")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- The graph of a diagram, `body` being its lines after the keyword.
local function parse(body)
  local source = assert(read("erDiagram\n" .. body, neovim))
  local graph, err = er.parse(source.lines, neovim)
  assert(graph, err and err.message)
  eq(check.problem(graph), nil)
  return graph
end

local function render(body)
  return mermaid.render("erDiagram\n" .. body, { measure = neovim })
end

local function lines_of(body)
  local diagram, err = render(body)
  return assert(diagram, err and err.message).lines
end

-- The nodes of a graph as { id, label lines }.
local function names(graph)
  return vim.tbl_map(function(node)
    return { node.id, node.label }
  end, graph.nodes)
end

-- The rows of the attributes in `block`, the text between the braces.
local function rows(block)
  local sections = parse("A {" .. block .. "}").nodes[1].sections
  return sections and sections[1].rows
end

-- The edges of a graph as "from tail line head to: label".
local function edges(graph)
  return vim.tbl_map(function(edge)
    local label = edge.label and table.concat(edge.label, "|") or ""
    return ("%s %s %s %s %s: %s"):format(edge.from, edge.tail, edge.line, edge.head, edge.to, label)
  end, graph.edges)
end

T["entity"] = MiniTest.new_set()

T["entity"]["without attributes is a plain box"] = function()
  local expected =
    { "┌──────────┐", "│ CUSTOMER │", "└──────────┘" }
  eq(lines_of("CUSTOMER"), expected)
  eq(lines_of("CUSTOMER {}"), expected)
  eq(lines_of("CUSTOMER{\n\n}"), expected)
end

T["entity"]["has the names of Mermaid's grammar"] = function()
  local body = 'LINE-ITEM\nDUCK-BILLED_PLATYPUS\n_foo\n"name with space"\n名前\n2024\n1.5\n*a.b\nA#35;1\n"x: {y} | z"'
  eq(names(parse(body)), {
    { "LINE-ITEM", { "LINE-ITEM" } },
    { "DUCK-BILLED_PLATYPUS", { "DUCK-BILLED_PLATYPUS" } },
    { "_foo", { "_foo" } },
    { "name with space", { "name with space" } },
    { "名前", { "名前" } },
    { "2024", { "2024" } },
    { "1.5", { "1.5" } },
    { "*a.b", { "*a.b" } },
    { "A#35;1", { "A#1" } },
    { "x: {y} | z", { "x: {y} | z" } },
  })
end

T["entity"]["may have a name that starts with or holds a keyword"] = function()
  local body = "classroom\nstyles\nendpoint\ntotal\nones\nmanyfold\nuser\norder\nzero\nonly\noptionally\ndirection"
  eq(#parse(body).nodes, 12)
  eq(#parse('"class"\n"one"\n"to"\n"end"\n"subgraph"').nodes, 5)
end

T["entity"]["is two, as in Mermaid, when an unquoted name starts with a digit"] = function()
  eq(names(parse('2FA\n"2FA"')), { { "2", { "2" } }, { "FA", { "FA" } }, { "2FA", { "2FA" } } })
end

T["entity"]["is one, quoted or not"] = function()
  eq(names(parse('"A"\nA')), { { "A", { "A" } } })
end

T["entity"]["may follow another on its line, also the keyword's"] = function()
  eq(#parse("A B {int x} C").nodes, 3)
  local graph = assert(er.parse({ "erDiagram A ||--|| B : x" }, neovim))
  eq(#graph.edges, 1)
end

T["entity"]["shows its first alias"] = function()
  eq(names(parse('p[Person]\na["Customer Account"] {\nint x\n}\nb')), {
    { "p", { "Person" } },
    { "a", { "Customer Account" } },
    { "b", { "b" } },
  })
  eq(names(parse("p ||--|| q : x\np[First]\np[Second]\np")), { { "p", { "First" } }, { "q", { "q" } } })
end

T["entity"]["is read the same with no-break spaces"] = function()
  local body = '  A ||--o{ B : "x y"\n  A {\n    int id PK "a b"\n  }'
  eq(lines_of((body:gsub(" ", "\194\160"))), lines_of(body))
end

T["attributes"] = MiniTest.new_set()

T["attributes"]["are aligned columns"] = function()
  eq(lines_of('PERSON {\nstring(99) name "the name"\nint id PK, FK "a key"\ndate born UK\n}'), {
    "┌────────────────────────────────────┐",
    "│               PERSON               │",
    "├────────────────────────────────────┤",
    "│ string(99)  name          the name │",
    "│ int         id    PK, FK  a key    │",
    "│ date        born  UK               │",
    "└────────────────────────────────────┘",
  })
end

T["attributes"]["have no column that all leave empty"] = function()
  eq(rows("int a\nint b"), { { "int", "a" }, { "int", "b" } })
  eq(rows('int a ""\nint b "x"'), { { "int", "a", "" }, { "int", "b", "x" } })
  eq(rows('int a ""\nint b PK " "'), { { "int", "a", "" }, { "int", "b", "PK" } })
end

T["attributes"]["take every form of Mermaid's grammar"] = function()
  -- { an attribute, its cells }
  for _, case in ipairs({
    { "string title", { "string", "title" } },
    { "string? alias", { "string?", "alias" } },
    { "string ? alias UK", { "string?", "alias", "UK" } },
    { "string[] parts", { "string[]", "parts" } },
    { "string author-ref[name](1)", { "string", "author-ref[name](1)" } },
    { "id *the_Primary_Key", { "id", "*the_Primary_Key" } },
    { "public.geometry(point,4326) location", { "public.geometry(point,4326)", "location" } },
    { "string `geo.accuracy` PK", { "string", "geo.accuracy", "PK" } },
    { "`my type` address", { "my type", "address" } },
    { "int fk_title FK", { "int", "fk_title", "FK" } },
    { "int a PK,UK , fk", { "int", "a", "PK, UK, fk" } },
    { "type~T~ x", { "type<T>", "x" } },
    { "map~string, list~int~~ x", { "map<string, list<int>>", "x" } },
    { "f~A~,g~B~ x", { "f<A>,g<B>", "x" } },
    { "list~T~[] x", { "list<T>[]", "x" } },
    { "list~BR~ x", { "list<BR>", "x" } },
    { "a~b~c~ x", { "a~b~c~", "x" } },
    { "a~b x", { "a~b", "x" }, "syntax" },
    { 'int x "it\'s 100%, #quot;so#quot;"', { "int", "x", 'it\'s 100%, "so"' } },
    { "文字 名前", { "文字", "名前" } },
  }) do
    if case[3] then
      eq({ case[1], select(2, render("A {\n" .. case[1] .. "\n}")).kind }, { case[1], case[3] })
    else
      eq({ case[1], rows("\n" .. case[1] .. "\n") }, { case[1], { case[2] } })
    end
  end
end

T["attributes"]["may share a line, and come in several blocks"] = function()
  local expected = { { "int", "a" }, { "int", "b" } }
  eq(rows("int a int b"), expected)
  eq(rows("int a}\nA ||--|| B : x\nA {int b"), expected)
end

T["attributes"]["with a comment of several lines take as many rows"] = function()
  eq(rows('int a "one<br>two"\nint b "three"'), { { "int", "a", "one" }, { "", "", "two" }, { "int", "b", "three" } })
end

T["relationship"] = MiniTest.new_set()

-- { the head, how it is written at the first entity, at the second, and in words }
local CARDINALITIES = {
  { "one", { "||" }, { "||" }, { "only one", "one", "1", "ONLY ONE" } },
  { "zero_or_one", { "|o" }, { "o|" }, { "one or zero", "zero or one" } },
  { "one_or_more", { "}|" }, { "|{" }, { "one or more", "one or many", "many(1)", "1+" } },
  { "zero_or_more", { "}o" }, { "o{" }, { "zero or more", "zero or many", "many(0)", "0+", "many" } },
}

for _, first in ipairs(CARDINALITIES) do
  for _, second in ipairs(CARDINALITIES) do
    T["relationship"]["from " .. first[1] .. " to " .. second[1]] = function()
      local solid = { ("A %s normal %s B: x"):format(first[1], second[1]) }
      local dashed = { ("A %s dotted %s B: x"):format(first[1], second[1]) }
      eq(edges(parse(("A %s--%s B : x"):format(first[2][1], second[3][1]))), solid)
      for _, line in ipairs({ "..", ".-", "-." }) do
        eq(edges(parse(("A %s%s%s B : x"):format(first[2][1], line, second[3][1]))), dashed)
      end
      for _, tail in ipairs(first[4]) do
        for _, head in ipairs(second[4]) do
          eq(edges(parse(("A %s to %s B : x"):format(tail, head))), solid)
          eq(edges(parse(("A %s optionally to %s B : x"):format(tail, head))), dashed)
        end
      end
    end
  end
end

T["relationship"]["draws each cardinality in its own way at both ends"] = function()
  for _, direction in ipairs({ "TB", "BT", "LR", "RL" }) do
    for _, line in ipairs({ "--", ".." }) do
      local seen = {}
      for _, first in ipairs(CARDINALITIES) do
        for _, second in ipairs(CARDINALITIES) do
          local body = ("direction %s\nA %s%s%s B : x"):format(direction, first[2][1], line, second[3][1])
          seen[table.concat(lines_of(body), "\n")] = true
        end
      end
      eq({ direction, line, vim.tbl_count(seen) }, { direction, line, 16 })
    end
  end
end

T["relationship"]["needs no spaces, and takes either form of a sign at either end"] = function()
  eq(edges(parse("id1||--||id2 : label")), { "id1 one normal one id2: label" })
  eq(edges(parse("A o{--|o B : has")), { "A zero_or_more normal zero_or_one B: has" })
  eq(edges(parse("A 1--1 B:x")), { "A one normal one B: x" })
end

T["relationship"]["has a quoted label, one word, or none"] = function()
  eq(edges(parse('A ||--|| B : "is 100% of<br>\\the #lt;b#gt;"')), { "A one normal one B: is 100% of|\\the <b>" })
  eq(edges(parse("A ||--|| B : 持つ")), { "A one normal one B: 持つ" })
  eq(edges(parse('A ||--|| B : ""\nB ||--|| C : " "')), { "A one normal one B: ", "B one normal one C: " })
  -- As in Mermaid, a second word is an entity.
  eq(#parse("A ||--|| B : belongs top").nodes, 3)
end

T["relationship"]["may join an entity with itself, and two entities several times"] = function()
  eq(edges(parse('A ||--o{ A : "leads to"\nA ||--o{ B : has\nA ||--o{ B : owns\nB }|..|| A : has')), {
    "A one normal zero_or_more A: leads to",
    "A one normal zero_or_more B: has",
    "A one normal zero_or_more B: owns",
    "B one_or_more dotted one A: has",
  })
end

T["direction"] = MiniTest.new_set()

T["direction"]["is top to bottom, or the last one written"] = function()
  eq(parse("A").direction, "TB")
  for _, name in ipairs({ "TB", "BT", "LR", "RL" }) do
    eq(parse("direction " .. name .. "\nA").direction, name)
    eq(parse("direction LR\nA\nDirection  " .. name:lower() .. ";").direction, name)
  end
end

T["ignored"] = MiniTest.new_set()

for _, line in ipairs({
  "style A fill:#f9f,stroke:#333,stroke-width:4px",
  "style A,B fill:#bbf,stroke-dasharray: 5 5",
  "classDef hot fill:#f96;",
  "classDef one,two font-size:12pt",
  "classDef default fill:#f9f,stroke-width:4px",
  "class A hot",
  "class A,B one, two",
  "CLASS A hot",
  "A:::hot",
  "A:::hot,cold",
  'click A "https://example.com/{a}" "A tip" _blank',
  'click A href "https://example.com"',
  "click A call open()",
  "link A: Docs @ https://example.com",
  "links A: {}",
  "linkStyle 0 stroke:#ff3",
  "%% a comment",
}) do
  T["ignored"][line] = function()
    local expected = lines_of("A ||--o{ B : x")
    eq(lines_of("A ||--o{ B : x\n" .. line), expected)
    if not line:find("^A") then
      eq(lines_of(line .. "\nA ||--o{ B : x"), expected)
    end
  end
end

T["ignored"]["are the classes of an entity in any statement"] = function()
  eq(lines_of("A:::x ||--o{ B:::y,z : has"), lines_of("A ||--o{ B : has"))
  eq(lines_of("A:::x {\nint a\n}"), lines_of("A {\nint a\n}"))
  eq(lines_of("A[b]:::x {\nint a\n}"), lines_of("A[b] {\nint a\n}"))
end

T["ignored"]["is no entity with the name of an action"] = function()
  eq(edges(parse("link ||--o{ click : has")), { "link one normal zero_or_more click: has" })
  eq(edges(parse("click one to many links : has")), { "click one normal zero_or_more links: has" })
  eq(#parse("LINK\nclick {\nint x\n}\nlinks[Links]").nodes, 3)
end

T["ignored"]["is no entity on the line of an action's name"] = function()
  local graph = parse("A\nlink B ||--o{ C : has\nclick D {\nint x\n}\nlinks E[F]\nlinks G:::h")
  eq(#graph.nodes, 9) -- `links` once
  eq(#graph.edges, 1)
end

T["ignored"]["are comments after a statement, also with signs of a relationship"] = function()
  for _, relationship in ipairs({ "A ||--o{ B : has", "A }o--|{ B : has", "A ||--|| B : has", "A ||-.|| B : has" }) do
    for _, comment in ipairs({ "plain", "see {note}", "a | b", "was a -- b", "a .- b", 'a "b' }) do
      eq(lines_of(relationship .. " %% " .. comment), lines_of(relationship))
    end
  end
  eq(edges(parse('A ||--|{ B : "x | y %% z"')), { "A one normal one_or_more B: x | y %% z" })
  eq(#parse("A ||--o{ B : x %%{init: {}}%% C ||--|| D : y").edges, 2)
  eq(rows('\nint a "50 %% off" %% {b}\n'), { { "int", "a", "50 %% off" } })
end

T["error"] = MiniTest.new_set()

local MARKDOWN = "line 2: markdown strings are not supported yet"
local ATTRIBUTE_LINES = "line 3: attributes of several lines are not supported yet"
-- { name, the lines after the keyword, kind, message }
for _, case in ipairs({
  { "nothing", "", "syntax", "the diagram has no entities" },
  { "styles alone", "classDef a fill:#fff", "syntax", "the diagram has no entities" },
  { "a subgraph", "subgraph s\nA\nend", "unsupported", "line 2: subgraphs are not supported yet" },
  { "a quoted subgraph", 'subgraph "a b"\nA\nend', "unsupported", "line 2: subgraphs are not supported yet" },
  { "an end alone", "A\nend", "syntax", 'line 3: cannot parse "end"' },
  { "a markdown name", '"`**a**`"', "unsupported", MARKDOWN },
  { "a markdown alias", 'a["`b`"]', "unsupported", MARKDOWN },
  { "a markdown label", 'A ||--|| B : "`b`"', "unsupported", MARKDOWN },
  { "a markdown comment", 'A {int a "`b`"}', "unsupported", MARKDOWN },
  { "a parent end", "A u--o{ B : x", "unsupported", "line 2: parent ends (`u`) are not supported yet" },
  { "a parent end at the second entity", "A ||--u B : x", "syntax", 'line 2: cannot parse "u B : x"' },
  { "a blank name", '" "', "unsupported", "line 2: a name is blank" },
  { "a blank alias", 'a[" "]', "unsupported", "line 2: a name is blank" },
  {
    "a label of several lines",
    'A ||--|| B : "one\ntwo"',
    "unsupported",
    "line 2: quoted texts of several lines are not supported yet",
  },
  {
    "a comment of several lines",
    'A {\nint a "one\ntwo"\n}',
    "unsupported",
    "line 3: quoted texts of several lines are not supported yet",
  },
  { "a name on the line below its type", "A {\nint\na\n}", "unsupported", ATTRIBUTE_LINES },
  { "a key on the line below a comma", "A {\nint a PK,\nFK\n}", "unsupported", ATTRIBUTE_LINES },
  { "a key on the line below", "A {int a\nPK\n}", "unsupported", ATTRIBUTE_LINES },
  { "a comment on the line below", 'A {int a\n"b"\n}', "unsupported", ATTRIBUTE_LINES },
  { "an open quote", 'A ||--|| B : "x', "syntax", "line 2: a quoted text is not closed" },
  { "an empty name", '""', "syntax", 'line 2: cannot parse """"' },
  { "a percent sign in a name", '"Blo%rf"', "syntax", 'line 2: cannot parse ""Blo%rf""' },
  { "a relationship without a label", "A ||--o{ B", "syntax", 'line 2: cannot parse "A ||--o{ B"' },
  { "a relationship without an end", "A ||--o{", "syntax", 'line 2: cannot parse "A ||--o{"' },
  { "a relationship without a cardinality", "A -- B : x", "syntax", 'line 2: cannot parse "-- B : x"' },
  { "half a relationship", "A ||-- B : x", "syntax", 'line 2: cannot parse "B : x"' },
  { "a keyword as a label", "A ||--|| B : to", "syntax", 'line 2: cannot parse "to"' },
  { "a number as a label", "A ||--|| B : 12", "syntax", 'line 2: cannot parse "12"' },
  { "a relationship of an alias", "A[b] ||--|| B : x", "syntax", 'line 2: cannot parse "||--|| B : x"' },
  { "a relationship of a keyword", "CLASS ||--o{ B : x", "syntax", 'line 2: cannot parse "CLASS ||--o{ B : x"' },
  { "words after a keyword", "class one to many B : x", "syntax", 'line 2: cannot parse "class one to many B …"' },
  { "an entity named by a keyword", "style {\n}", "syntax", 'line 2: cannot parse "style {"' },
  { "a cardinality alone", "many", "syntax", 'line 2: cannot parse "many"' },
  { "an open alias", "A[b", "syntax", 'line 2: cannot parse "A[b"' },
  { "a class without a name", "A:::", "syntax", 'line 2: cannot parse "A:::"' },
  { "a semicolon", "A;", "syntax", 'line 2: cannot parse ";"' },
  { "a brace on the line below", "A\n{\n}", "syntax", 'line 3: cannot parse "{"' },
  { "an attribute without a name", "A {int}", "syntax", 'line 2: cannot parse "}"' },
  { "a number as a type", "A {\n1 a\n}", "syntax", 'line 3: cannot parse "1 a"' },
  { "keys without a comma", "A {\nint a PK FK\n}", "syntax", 'line 3: cannot parse "FK"' },
  { "attributes that are not closed", "A\nB {\nint a", "syntax", "line 3: the attributes of an entity are not closed" },
}) do
  T["error"]["for " .. case[1]] = function()
    eq({ render(case[2]) }, { nil, { kind = case[3], message = case[4] } })
  end
end

return T
