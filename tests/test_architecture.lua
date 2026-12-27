-- The architecture diagrams: the parser (lua/mermaid_text/architecture.lua), the places of the nodes
-- (lua/mermaid_text/architecture_grid.lua) and what render() draws. The examples of Mermaid's documentation are in
-- tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local architecture = require("mermaid_text.architecture")
local architecture_check = require("tests.architecture_check")
local architecture_grid = require("mermaid_text.architecture_grid")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

-- The random diagrams of a run of the specs. More were drawn when the layout was made.
local RANDOM_DIAGRAMS = 500

local T = MiniTest.new_set()

-- The model of a diagram, `body` being its lines after the keyword.
local function parse(body)
  local source = assert(read("architecture\n" .. body, neovim))
  local model, err = architecture.parse(source.lines, neovim)
  return assert(model, err and err.message)
end

local function render(body)
  return mermaid.render("architecture\n" .. body, { measure = neovim })
end

local function lines_of(body)
  local diagram, err = render(body)
  return assert(diagram, err and err.message).lines
end

-- The drawing of a diagram whose lines join what its edges say.
local function checked_lines(body)
  eq(architecture_check.problem("architecture\n" .. body), nil)
  return lines_of(body)
end

-- The kind and the message of the error of a diagram.
local function error_of(body)
  local diagram, err = render(body)
  assert(err, "no error")
  eq(diagram, nil)
  return { err.kind, err.message }
end

-- The edges of a model as "from:side<label>side:to", with a `*` for a head and a `^` for `{group}`.
local function edges(body)
  return vim.tbl_map(function(edge)
    local function mark(item)
      return (item.group and "^" or "") .. (item.head and "*" or "")
    end
    local label = edge.label and table.concat(edge.label, "|") or ""
    local from, to = edge.from, edge.to
    return ("%s%s:%s<%s>%s:%s%s"):format(from.node, mark(from), from.side, label, to.side, to.node, mark(to))
  end, parse(body).edges)
end

-- The cell of each node, as { column, row }.
local function cells(body)
  local places = {}
  for _, cell in ipairs(architecture_grid.place(parse(body)).cells) do
    if cell.node then
      places[cell.node.id] = { cell.x, cell.y }
    end
  end
  return places
end

-- Declarations of services with the ids in `ids`.
local function services(ids)
  return (ids:gsub("%S+%s*", "service %0\n"))
end

T["declaration"] = MiniTest.new_set()

T["declaration"]["of a service has a title, an icon and a group"] = function()
  -- { statement, the lines in the box, shape }
  for _, case in ipairs({
    { "service a", { "a" }, "rect" },
    { "service database1(database)[My Database]", { "My Database", "(database)" }, "cylinder" },
    { "service database1(database)[My Database] in api", { "My Database", "(database)" }, "cylinder" },
    { "service a(cloud)", { "a", "(cloud)" }, "rect" },
    { "service a(disk)", { "a", "(disk)" }, "rect" },
    { "service a(internet)", { "a", "(internet)" }, "rect" },
    { "service a ( server )", nil },
    { "service a (server) [A]in api", { "A", "(server)" }, "rect" },
    { "service a(logos:aws-lambda)[A]", { "A" }, "rect" },
    { "service a(mdi:a_b-c)", { "a" }, "rect" },
    { "service a[One<br>two #amp; three]", { "One", "two & three" }, "rect" },
    { 'service a["a]b \\"c\\""]', { 'a]b "c"' }, "rect" },
    { "service a['it\\'s']", { "it's" }, "rect" },
    { 'service a["a" b]', { '"a" b' }, "rect" },
    { "service a[it's]", { "it's" }, "rect" },
    { "service a[ ]", { "a" }, "rect" },
    { 'service a[ "My title" ]', { "My title" }, "rect" },
    { 'service a["My title" ]', { "My title" }, "rect" },
    { "service a[ 'it\\'s' ]", { "it's" }, "rect" },
    { "service a '50 %% off' %% a comment", { "a", "50 %% off" }, "rect" },
    { "service a['x] %% y'] %% a comment", { "x] %% y" }, "rect" },
    { 'service a["x\\"] %% y"]', { 'x"] %% y' }, "rect" },
    { "service a[Bob's] %% it's a comment", { "Bob's" }, "rect" },
    { 'service a "text"[A]', { "A", "text" }, "rect" },
    { "service a 'x y'", { "a", "x y" }, "rect" },
    { "service a[50%% done] %% a comment", { "50%% done" }, "rect" },
    { "\194\160service\194\160a[A\194\160b]", { "A b" }, "rect" },
  }) do
    local body = "group api\n" .. case[1]
    if case[2] then
      local node = parse(body).nodes[1]
      eq({ case[1], node.label, node.shape }, case)
      eq(node.group, case[1]:find("in api$") and "api" or nil)
    else
      eq(error_of(body)[1], "syntax")
    end
  end
end

T["declaration"]["of a group has a title and a parent"] = function()
  local body = "group public_api(cloud)[Public API]\ngroup private_api(cloud)[Private API] in public_api\ngroup b"
  local groups = parse(body).groups
  eq(
    vim.tbl_map(function(group)
      return { group.id, group.title, group.parent }
    end, groups),
    { { "public_api", { "Public API" } }, { "private_api", { "Private API" }, "public_api" }, { "b", { "b" } } }
  )
end

T["declaration"]["may have any id of Mermaid's grammar"] = function()
  for _, id in ipairs({ "a", "a-b", "a--b", "1x", "_x", "20", "rows", "inx", "subtitle", "architecture", "xL" }) do
    eq(parse("service " .. id).nodes[1].id, id)
  end
  for _, id in ipairs({
    "Backend",
    "Left",
    "R",
    "Top",
    "Title",
    "title",
    "titlex",
    "row",
    "in",
    "group",
    "a.b",
    "héllo",
    "-a",
    "a-",
  }) do
    eq({ id, error_of("service " .. id)[1] }, { id, "syntax" })
  end
end

T["declaration"]["may share the line of the keyword, and a group may come after what is in it"] = function()
  local model = assert(architecture.parse({ "architecture-beta service a in g", "group g" }, neovim))
  eq({ model.nodes[1].id, model.nodes[1].group }, { "a", "g" })
end

T["edge"] = MiniTest.new_set()

T["edge"]["has the forms of Mermaid's grammar"] = function()
  local groups = "group g\ngroup h\nservice a in g\nservice b in h\n"
  -- { statement, edge }
  for _, case in ipairs({
    { "a:R -- L:b", "a:R<>L:b" },
    { "a:T -- L:b", "a:T<>L:b" },
    { "a:R --> L:b", "a:R<>L:b*" },
    { "a:R <-- L:b", "a*:R<>L:b" },
    { "a:R<-->L:b", "a*:R<>L:b*" },
    { "a:R > -- < L:b", "a*:R<>L:b*" },
    { "a : R--L : b", "a:R<>L:b" },
    { "a:B -[x]- T:b", "a:B<x>T:b" },
    { "a:B <- [ x<br>y ] -> T:b", "a*:B<x|y>T:b*" },
    { 'a:B -["x]"]- T:b', "a:B<x]>T:b" },
    { "a:B -[ ]- T:b", "a:B<>T:b" },
    { "a{group}:B --> T:b{group}", "a^:B<>T:b^*" },
    { "a {group} : B -- T : b {group}", "a^:B<>T:b^" },
    { "a:R -- L:b %% x -- y", "a:R<>L:b" },
  }) do
    eq({ case[1], edges(groups .. case[1])[1] }, case)
  end
end

T["edge"]["may be between ids that are words of a styling statement"] = function()
  eq(edges("service style\nservice class\nstyle:R -- L:class\nclass : B -- T:style"), {
    "style:R<>L:class",
    "class:B<>T:style",
  })
end

T["edge"]["drops the {group} of a service in no group"] = function()
  eq(edges("service a\nservice b\na{group}:R -- L:b"), { "a:R<>L:b" })
end

T["statement"] = MiniTest.new_set()

T["statement"]["that styles or links is left out"] = function()
  local plain = "group g\nservice a in g\nservice b\na:R -- L:b"
  local styled = {
    "title Not drawn",
    "classDef hot fill:#f96,stroke:#333;",
    "group g:::cool",
    "service a:::hot(logos:aws-s3) in g:::hot",
    "service b",
    "class a,b hot",
    "style a fill:#fff",
    "linkStyle 0 stroke:red",
    'click a "https://example.com" _blank',
    "a:::hot:R -- L:b:::hot",
    "---",
    "x: 1",
    "---",
    "accTitle: x",
  }
  eq(lines_of(table.concat(styled, "\n")), lines_of(plain))
end

T["statement"]["may have classes after each of its parts"] = function()
  local plain = 'group o\ngroup g[G] in o\nservice a(server)[A] in g\nservice b "50"[B] in g\njunction j in g'
  local styled = "group o:::x\ngroup g:::x(cloud):::x[G]:::hot in o:::x\nservice a:::x(server):::x,y[A]:::x in g:::x\n"
    .. 'service b:::x "50":::x[B]:::x in g\njunction j:::x in g:::x'
  eq(lines_of(styled), lines_of(plain))
end

T["statement"]["has the text of a label without the blanks and the quotes around it"] = function()
  eq(edges(services("a b") .. 'a:R -[ "calls" ]- L:b'), { "a:R<calls>L:b" })
  eq(parse('group g[ "My group" ]\nservice a in g').groups[1].title, { "My group" })
end

T["statement"]["with a mistake is an error with its line"] = function()
  -- { lines after the keyword, kind, message }
  for _, case in ipairs({
    { "service a\nservice a b", "syntax", 'line 3: cannot parse "b"' },
    { "service a; service b", "syntax", 'line 2: cannot parse "; service b"' },
    { "service a(server", "syntax", 'line 2: cannot parse "(server"' },
    { "service a[]", "syntax", 'line 2: cannot parse "[]"' },
    { "service a[abc", "syntax", 'line 2: cannot parse "[abc"' },
    { 'service a "abc', "syntax", 'line 2: cannot parse "\\"abc"' },
    { "service a in", "syntax", 'line 2: cannot parse "service a in"' },
    { "junction j(server)", "syntax", 'line 2: cannot parse "(server)"' },
    { "Service a", "syntax", 'line 2: cannot parse "a"' },
    { "a:r -- l:b", "syntax", 'line 2: cannot parse "r -- l:b"' },
    { "a:Right -- Left:b", "syntax", 'line 2: cannot parse "ight -- Left:b"' },
    { "a:R == L:b", "syntax", 'line 2: cannot parse "== L:b"' },
    { "a:R - L:b", "syntax", 'line 2: cannot parse "L:b"' },
    { "a:R -[x] L:b", "syntax", 'line 2: cannot parse "L:b"' },
    { "a:R -- b", "syntax", 'line 2: cannot parse "b"' },
    { "a{Group}:R -- L:b", "syntax", 'line 2: cannot parse "{Group}:R -- L:b"' },
    { "align grid a b", "syntax", 'line 2: cannot parse "grid a b"' },
    { "service a\nalign row a", "syntax", 'line 3: cannot parse "align row a"' },
    { "", "syntax", "the diagram has no services" },
    { "service a\n\nservice a", "syntax", 'line 4: "a" is declared twice' },
    { "junction a\ngroup a", "syntax", 'line 2: "a" is declared twice' },
    { "service a in a", "syntax", 'line 2: "a" cannot be in itself' },
    { "service a in g", "syntax", 'line 2: the group "g" is not declared' },
    { "group a in b\ngroup b", "syntax", 'line 2: the group "b" is not declared' },
    { "service b\nservice a in b", "syntax", 'line 3: "b" is not a group' },
    { "service a\na:R -- L:b", "syntax", 'line 3: "b" is not declared' },
    { "group g\nservice a in g\na:R -- L:g", "syntax", 'line 4: "g" is a group: add {group} to a service in it' },
    {
      "group g\nservice a in g\nservice b in g\na:R -- L:b{group}",
      "syntax",
      'line 5: both ends are in the group of "b", which has {group}',
    },
    { "service a\nservice b\nalign row a b c", "syntax", 'line 4: "c" is not a service or a junction' },
    { "service a\nservice b\nalign row a b a", "syntax", 'line 4: "a" is listed twice' },
    { 'service a["`b`"]', "unsupported", "line 2: markdown strings are not supported yet" },
    { 'service a[ "`b`" ]', "unsupported", "line 2: markdown strings are not supported yet" },
    { 'service a "`b`"', "unsupported", "line 2: markdown strings are not supported yet" },
    { 'service a["b\nc"]', "unsupported", "line 2: quoted texts of several lines are not supported yet" },
    { "service a 'b\nc'", "unsupported", "line 2: quoted texts of several lines are not supported yet" },
    {
      "group g\ngroup h in g\nservice a in g\nservice b in h\na{group}:R -- L:b",
      "unsupported",
      "line 6: edges from the frame of a group to what is in it are not supported yet",
    },
    { "service a\na:R -- R:a", "unsupported", "line 3: edges from a side to itself are not supported yet" },
  }) do
    local message = case[3]:gsub('\\"', '"')
    eq({ case[1], error_of(case[1]) }, { case[1], { case[2], message } })
  end
end

T["places"] = MiniTest.new_set()

T["places"]["are those the sides name"] = function()
  -- { edges, the cells of a, b and c }
  for _, case in ipairs({
    { "a:R -- L:b", { a = { 0, 0 }, b = { 1, 0 } } },
    { "a:L -- R:b", { a = { 1, 0 }, b = { 0, 0 } } },
    { "a:B -- T:b", { a = { 0, 0 }, b = { 0, 1 } } },
    { "a:T -- B:b", { a = { 0, 1 }, b = { 0, 0 } } },
    { "a:T -- L:b", { a = { 0, 1 }, b = { 1, 0 } } },
    { "a:B -- R:b", { a = { 1, 0 }, b = { 0, 1 } } },
    -- The label has a cell between them.
    { "a:R -[x]- L:b", { a = { 0, 0 }, b = { 2, 0 } } },
    { "a:B -[x]- T:b", { a = { 0, 0 }, b = { 0, 2 } } },
    { "a:R -- L:b\na:B -- T:c", { a = { 0, 0 }, b = { 1, 0 }, c = { 0, 1 } } },
  }) do
    eq({ case[1], cells(services(case[1]:find("c") and "a b c" or "a b") .. case[1]) }, case)
  end
end

T["places"]["of the first example of Mermaid's documentation"] = function()
  local body = "group api\n"
    .. services("db disk1 disk2 server"):gsub("\n", " in api\n")
    .. "db:L -- R:server\ndisk1:T -- B:server\ndisk2:T -- B:db"
  eq(cells(body), { server = { 0, 0 }, db = { 1, 0 }, disk1 = { 0, 1 }, disk2 = { 1, 1 } })
end

T["places"]["of nodes at one side of another are apart, the one in the middle in line with it"] = function()
  local edges_in = "a:R --> L:x\nb:R --> L:x\nc:R --> L:x"
  local expected = { a = { 0, 0 }, b = { 0, 1 }, c = { 0, 2 }, x = { 1, 1 } }
  eq(cells(services("a b c x") .. edges_in), expected)
  eq(cells(services("a b c x") .. edges_in .. "\nalign column a b c"), expected)
  local down = "a:B --> T:x\nb:B --> T:x\nc:B --> T:x"
  eq(cells(services("a b c x") .. down), { a = { 0, 0 }, b = { 1, 0 }, c = { 2, 0 }, x = { 1, 1 } })
end

T["places"]["follow the order of an alignment"] = function()
  eq(cells(services("a b c") .. "align row c a b"), { c = { 0, 0 }, a = { 1, 0 }, b = { 2, 0 } })
  eq(cells(services("a b c") .. "align column b c a"), { b = { 0, 0 }, c = { 0, 1 }, a = { 0, 2 } })
  -- Also across groups, whose columns are then in line.
  local body = "group g\ngroup h\nservice a in g\nservice b in g\nservice c in h\nservice d in h\n"
  local places = cells(body .. "align row a b\nalign row c d\nalign column a c\nalign column b d")
  eq(places, { a = { 0, 0 }, b = { 1, 0 }, c = { 0, 1 }, d = { 1, 1 } })
end

T["places"]["in a group follow what is said of them across its frame"] = function()
  local grid = { a = { 0, 0 }, c = { 1, 0 }, b = { 0, 1 }, d = { 1, 1 } }
  local body = "group g\ngroup h\nservice a in g\nservice b in g\nservice c in h\nservice d in h\n"
  eq(cells(body .. "align row a c\nalign row b d\nalign column a b"), grid)
  -- The same by edges.
  eq(cells(body .. "a:R -- L:c\nb:R -- L:d\nc:B -- T:d"), grid)
  -- And by way of a node in no group, which is between them but not in the group.
  body = "group g\nservice b in g\nservice a in g\nservice x\n"
  eq(cells(body .. "a:R -- L:x\nx:R -- L:b"), { a = { 0, 0 }, x = { 1, 1 }, b = { 2, 0 } })
end

T["places"]["may be beside a group, between two of its rows"] = function()
  local body = "group g\nservice a in g\nservice b in g\nservice c\na:B -- T:b\nc:T -- R:a\nb:T -- L:c"
  eq(cells(body), { a = { 0, 0 }, c = { 1, 1 }, b = { 0, 2 } })
  checked_lines(body)
end

T["places"]["keep the order of all edges that are true of one grid, with groups on it"] = function()
  local count = 0
  -- The last ones need groups that are wider than their nodes alone would make them.
  local seeds = { 6744, 18059, 35086, 37258, 45533, 50612, 51577 }
  for seed = 1, RANDOM_DIAGRAMS do
    table.insert(seeds, seed, seed)
  end
  for _, seed in ipairs(seeds) do
    local source, orders = architecture_check.consistent(seed)
    local places = #orders > 0 and cells((source:gsub("^architecture\n", ""))) or {}
    for _, order in ipairs(orders) do
      local a, b = places[order[1]], places[order[2]]
      for axis = 1, 2 do
        local wanted = order[axis + 2]
        -- Of the edges at one side of a node only one is straight, so nodes in line may be out of it.
        eq({ source, order, wanted == 0 or (a[axis] - b[axis]) * wanted > 0 }, { source, order, true })
        count = count + 1
      end
    end
  end
  eq(count > RANDOM_DIAGRAMS, true)
end

T["places"]["leave room in a group for the edges of others, when only that keeps them all"] = function()
  local declared = "group left\ngroup right\nservice hub\nservice a in left\nservice b in left\n"
    .. "service c in right\nservice d in right\n"
  local body = declared .. "d:L -- T:a\nhub:B -- T:b\nc:R -- L:hub"
  local places = cells(body)
  eq({ places.c[1] < places.hub[1], places.c[2] }, { true, places.hub[2] })
  eq({ places.hub[2] < places.b[2], places.hub[1] }, { true, places.b[1] })
  eq({ places.a[1] < places.d[1], places.d[2] < places.a[2] }, { true, true })
  checked_lines(body)
  -- Two columns through two groups that declare their nodes in different orders.
  places = cells(
    "group o\ngroup g in o\ngroup h in o\nservice b in g\nservice a in g\nservice c in h\nservice d in h\n"
      .. "align column a c\nalign column b d"
  )
  eq({ places.a[1], places.b[1] }, { places.c[1], places.d[1] })
end

T["places"]["leave out only the hints that put two nodes in one cell"] = function()
  local clash = "align row a c\nalign row b c\nalign column a d\nalign column b d\n"
  local places = cells(services("a b c d e f") .. clash .. "align row d e\nalign row e f")
  eq({ places.a[2], places.b[2] }, { places.c[2], places.c[2] })
  eq(places.a[1], places.d[1])
  eq({ places.e[2], places.f[2] }, { places.d[2], places.d[2] })
end

T["places"]["follow an alignment rather than an edge across a frame"] = function()
  local places =
    cells("group g\nservice a in g\nservice d in g\nservice b\nservice c\na:B -- T:d\nd:T -- B:c\nalign column a b c")
  eq({ places.b[1], places.c[1] }, { places.a[1], places.a[1] })
  eq({ places.a[2] < places.b[2], places.b[2] < places.c[2] }, { true, true })
end

T["places"]["that contradict each other leave the earlier ones"] = function()
  local triangle = cells(services("a b c") .. "a:R -- L:b\nb:R -- L:c\nc:R -- L:a")
  eq(triangle, { a = { 0, 0 }, b = { 1, 0 }, c = { 2, 0 } })
  eq(cells(services("a b") .. "a:R -- L:b\na:L -- R:b"), { a = { 0, 0 }, b = { 1, 0 } })
  eq(cells(services("a b") .. "a:R -- L:b\nalign row b a"), { b = { 0, 0 }, a = { 1, 0 } })
  -- On one row and in one column at once: apart all the same.
  local places = cells(services("a b") .. "align row a b\nalign column a b")
  eq(vim.deep_equal(places.a, places.b), false)
end

T["drawing"] = MiniTest.new_set()

T["drawing"]["of services on a row and in a column"] = function()
  eq(checked_lines(services("a b c") .. "a:R --> L:b\na:B -- T:c"), {
    "┌───┐   ┌───┐",
    "│ a ├──►│ b │",
    "└─┬─┘   └───┘",
    "  │",
    "  │",
    "┌─┴─┐",
    "│ c │",
    "└───┘",
  })
end

T["drawing"]["of a junction is where its lines meet, without a box"] = function()
  local around = services("a b c d") .. "junction j\n"
  eq(checked_lines(around .. "a:B -- T:j\nb:R -- L:j\nj:R -- L:c\nj:B -- T:d"), {
    "        ┌───┐",
    "        │ a │",
    "        └─┬─┘",
    "          │",
    "          │",
    "┌───┐     │     ┌───┐",
    "│ b ├─────┼─────┤ c │",
    "└───┘     │     └───┘",
    "          │",
    "          │",
    "        ┌─┴─┐",
    "        │ d │",
    "        └───┘",
  })
  local three = table.concat(checked_lines(around .. "b:R -- L:j\nj:R -- L:c\nj:B -- T:d"), "\n")
  eq({ three:find("┬", 1, true) ~= nil, three:find("┼", 1, true) }, { true })
  eq(lines_of("junction j"), { "┼" })
end

T["drawing"]["of lines that cross and do not meet has no junction"] = function()
  -- Also of one net: its lines meet at `j` only.
  local body = services("a b c d") .. "junction j\n"
  local lines = checked_lines(body .. "a:R -- L:b\nc:R -- L:d\na:B --> R:d\nc:T --> R:b\nj:T --> B:c\nj:L --> T:a")
  eq(table.concat(lines, "\n"):find("┼", 1, true), nil)
end

T["drawing"]["of an edge with {group} ends at the frame, at each side"] = function()
  local body = "group g\nservice a in g\nservice b\n"
  eq(checked_lines(body .. "a{group}:R <--> L:b"), {
    "┌─ g ───┐",
    "│       │",
    "│ ┌───┐ │   ┌───┐",
    "│ │ a │ │◄─►│ b │",
    "│ └───┘ │   └───┘",
    "│       │",
    "└───────┘",
  })
  eq(checked_lines(body .. "a{group}:L -- R:b"), {
    "        ┌─ g ───┐",
    "        │       │",
    "┌───┐   │ ┌───┐ │",
    "│ b ├───┤ │ a │ │",
    "└───┘   │ └───┘ │",
    "        │       │",
    "        └───────┘",
  })
  eq(checked_lines(body .. "a{group}:B --> T:b"), {
    "┌─ g ───┐",
    "│       │",
    "│ ┌───┐ │",
    "│ │ a │ │",
    "│ └───┘ │",
    "│       │",
    "└───┬───┘",
    "    │",
    "    ▼",
    "  ┌───┐",
    "  │ b │",
    "  └───┘",
  })
  local top = checked_lines(body .. "a{group}:T <-- B:b")
  eq({ top[5], top[6]:find("─ g ─") ~= nil }, { "    ▼", true })
end

T["drawing"]["of an edge between two frames"] = function()
  local body = "group g[One]\ngroup h[Two]\nservice a in g\nservice b in h\na{group}:R --> L:b{group}"
  eq(checked_lines(body), {
    "┌─ One ─┐   ┌─ Two ─┐",
    "│       │   │       │",
    "│ ┌───┐ │   │ ┌───┐ │",
    "│ │ a │ ├──►│ │ b │ │",
    "│ └───┘ │   │ └───┘ │",
    "│       │   │       │",
    "└───────┘   └───────┘",
  })
end

T["drawing"]["of labels is between the ends, in the line"] = function()
  eq(checked_lines(services("a b") .. "a:R -[calls]-> L:b"), {
    "┌───┐             ┌───┐",
    "│ a ├─── calls ──►│ b │",
    "└───┘             └───┘",
  })
  eq(checked_lines(services("a b") .. "a:B -[one<br>two]-> T:b"), {
    "┌───┐",
    "│ a │",
    "└─┬─┘",
    "  │",
    "  │",
    " one",
    " two",
    "  │",
    "  ▼",
    "┌───┐",
    "│ b │",
    "└───┘",
  })
end

T["drawing"]["of several edges at one side of a service has a line for each"] = function()
  local lines = checked_lines(services("a b") .. "a:R --> L:b\na:R --> L:b\na:R --> L:b")
  eq(lines, {
    "┌───┐   ┌───┐",
    "│   ├──►│   │",
    "│ a ├──►│ b │",
    "│   ├──►│   │",
    "└───┘   └───┘",
  })
end

T["drawing"]["of an edge from a service to itself goes around it"] = function()
  eq(checked_lines("service a\na:R --> B:a"), {
    "┌───┐",
    "│ a ├──┐",
    "└───┘  │",
    "  ▲    │",
    "  └────┘",
  })
end

T["drawing"]["of groups in groups, also empty ones, has a frame for each"] = function()
  eq(checked_lines("group g\ngroup h in g\nservice a in h"), {
    "┌─ g ───────┐",
    "│           │",
    "│ ┌─ h ───┐ │",
    "│ │       │ │",
    "│ │ ┌───┐ │ │",
    "│ │ │ a │ │ │",
    "│ │ └───┘ │ │",
    "│ │       │ │",
    "│ └───────┘ │",
    "│           │",
    "└───────────┘",
  })
  eq(checked_lines("group g[An empty group]"), {
    "┌─ An empty group ─┐",
    "│                  │",
    "│                  │",
    "│                  │",
    "└──────────────────┘",
  })
end

T["drawing"]["of a junction has the end at a frame apart from the line that goes on into it"] = function()
  local body = "group g\nservice a in g\nservice c in g\nservice z\njunction j\n"
  eq(checked_lines(body .. "z:R -- L:j\nj:R --> L:a{group}\nj:R --> L:c\nc:R -- L:a"), {
    "              ┌─ g ───────────┐",
    "              │               │",
    "┌───┐         │ ┌───┐   ┌───┐ │",
    "│ z ├──────┬───►│ c ├───┤ a │ │",
    "└───┘      └─►│ └───┘   └───┘ │",
    "              │               │",
    "              └───────────────┘",
  })
  -- From above, and with the frame's end first.
  checked_lines(body .. "z:B -- T:j\na{group}:T <-- B:j\nj:B --> T:c\nc:B -- T:a")
  -- Two ends at one frame.
  checked_lines(body .. "z:R -- L:j\nj:R -- L:a{group}\nj:R -- L:c{group}\nc:R -- L:a")
end

T["drawing"]["of a frame keeps its title whole when a line crosses there"] = function()
  local lines = checked_lines("group g[A long title]\nservice a in g\nservice b\nb:B --> T:a")
  eq(#vim.tbl_filter(function(line)
    return line:find("│─ A long title ─", 1, true) ~= nil
  end, lines), 1)
end

T["drawing"]["of wide characters and of a title in the front matter"] = function()
  local diagram = mermaid.render(
    "---\ntitle: 図\n---\narchitecture\ngroup g[クラウド]\nservice a(server)[名前] in g",
    { measure = neovim }
  )
  eq(assert(diagram).lines, {
    "       図",
    "┌─ クラウド ───┐",
    "│              │",
    "│ ┌──────────┐ │",
    "│ │   名前   │ │",
    "│ │ (server) │ │",
    "│ └──────────┘ │",
    "│              │",
    "└──────────────┘",
  })
end

T["drawing"]["of any diagram has its frames and boxes apart, and a line for each edge"] = function()
  for seed = 1, RANDOM_DIAGRAMS do
    local source = architecture_check.random(seed)
    eq({ source, architecture_check.problem(source) }, { source, nil })
  end
end

T["drawing"]["of the largest diagram allowed takes no time to speak of"] = function()
  -- Edges from each side to any other, all over the grid, with labels and in groups.
  local lines = {}
  for index = 1, 50 do
    lines[#lines + 1] = ("group g%d%s"):format(index, index > 1 and " in g" .. math.floor(index / 2) or "")
  end
  for index = 1, 100 do
    lines[#lines + 1] = ("service n%d in g%d"):format(index, index % 50 + 1)
  end
  local sides = { "L", "R", "T", "B" }
  for index = 1, 100 do
    local from, to = sides[index % 4 + 1], sides[math.floor(index / 4) % 4 + 1]
    lines[#lines + 1] = ("n%d:%s -[x]-> %s:n%d"):format(index, from, to, index * 37 % 100 + 1)
  end
  local start = os.clock()
  lines_of(table.concat(lines, "\n"))
  -- Under a second on any machine at hand; the rest is for a slow one.
  eq(os.clock() - start < 10, true)
end

T["drawing"]["of a lot of nodes in few groups, with alignments that contradict each other, is no more work"] = function()
  local state = 1
  local function random(count)
    state = state * 16807 % 2147483647
    return state % count + 1
  end
  local lines = { "group g1", "group g2" }
  for index = 1, 100 do
    lines[#lines + 1] = ("service n%d in g%d"):format(index, random(2))
  end
  local sides = { "L", "R", "T", "B" }
  for index = 1, 100 do
    local from, to = sides[random(4)], sides[random(4)]
    lines[#lines + 1] = ("n%d:%s -[x]-> %s:n%d"):format(index, from, to, (index + random(98)) % 100 + 1)
  end
  for index = 1, 20 do
    local ids, id = {}, random(100)
    for step = 1, 10 do
      id = id + random(9)
      ids[step] = "n" .. id % 100 + 1
    end
    lines[#lines + 1] = ("align %s %s"):format(index % 2 == 0 and "row" or "column", table.concat(ids, " "))
  end
  -- Counted in steps of the interpreter, the same on every machine: compiled code runs no hook.
  local model = parse(table.concat(lines, "\n"))
  local steps = 0
  jit.off()
  debug.sethook(function()
    steps = steps + 1
  end, "", 100000)
  architecture_grid.place(model)
  debug.sethook(function() end, "")
  jit.on()
  -- About 75 when this was written, and 1876 before the hints that follow from others were left out.
  eq({ steps, steps < 300 }, { steps, true })
end

return T
