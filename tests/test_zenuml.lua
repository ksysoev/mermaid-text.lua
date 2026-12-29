-- ZenUML diagrams: their scanner (lua/mermaid_text/zenuml_scanner.lua), their parser (lua/mermaid_text/zenuml.lua),
-- which gives the model of a sequence diagram, and what the layout of those (lua/mermaid_text/sequence_layout.lua) draws
-- for them only. The examples of Mermaid's documentation are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read
local zenuml = require("mermaid_text.zenuml")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local ARROWS = { normal = { arrow = "->>", open = "-)" }, dotted = { arrow = "-->>" } }

-- The items of a model, a line each, in the way of a sequence diagram; `*` is the caller without a name.
local function shown(items, indent, lines)
  indent, lines = indent or "", lines or {}
  local function name(id)
    return id == "\n" and "*" or id
  end
  for _, item in ipairs(items) do
    if item.kind == "message" then
      local sign = item.activate and "+" or item.deactivate and "-" or ""
      local text = #item.text > 0 and ": " .. table.concat(item.text, "|") or ""
      table.insert(lines, indent .. name(item.from) .. ARROWS[item.style][item.head] .. sign .. name(item.to) .. text)
    elseif item.kind == "note" then
      local over = table.concat(vim.tbl_map(name, item.actors), ",")
      table.insert(lines, indent .. "note " .. over .. ": " .. table.concat(item.text, "|"))
    elseif item.kind == "block" then
      for position, section in ipairs(item.sections) do
        local word = position == 1 and item.type or section.word
        table.insert(lines, indent .. word .. (section.label == "" and "" or " [" .. section.label .. "]"))
        shown(section.items, indent .. "  ", lines)
      end
    else
      table.insert(lines, indent .. item.kind .. " " .. name(item.actor))
    end
  end
  return lines
end

-- Parse the statements `body`, which start on line 2: the model, or nil and the error.
local function try_parse(body)
  local source, err = read("zenuml\n" .. body, neovim)
  if not source then
    return nil, err
  end
  return zenuml.parse(source.lines, neovim, 20)
end

local function parse(body)
  local model, err = try_parse(body)
  eq(err, nil)
  assert(model, "no model")
  return model
end

local function items(body)
  return shown(parse(body).items)
end

-- The participants, with the lines of their texts.
local function participants(body)
  return vim.tbl_map(function(participant)
    return participant.start and "*" or table.concat(participant.label, "|")
  end, parse(body).participants)
end

local function err_of(body)
  local model, err = try_parse(body)
  eq(model, nil)
  assert(err, "no error")
  return err.kind .. ": " .. err.message
end

local function draw(source)
  local diagram, err = mermaid.render(source, { measure = neovim })
  eq(err, nil)
  assert(diagram, "no diagram")
  return diagram.lines
end

T["participants"] = MiniTest.new_set()

T["participants"]["are in the order they are named in, several on a line"] = function()
  eq(participants("B A\nC\nA->D: x\nE.m()"), { "*", "B", "A", "C", "D", "E" })
end

T["participants"]["show their annotators, stereotypes and aliases"] = function()
  local body = '@Actor A as Alice\n@Database <<main>> B as "Orders DB" #ccc 120\n@EC2 C\n<<x y>> D\nA->B: x'
  eq(participants(body), { "«actor»|Alice", "«database»|«main»|Orders DB", "«ec2»|C", "«x y»|D" })
  eq(parse(body).participants[1].actor, true)
  eq(parse(body).participants[2].actor, false)
end

T["participants"]["take an alias and an annotator after the first message"] = function()
  eq(participants('A->B: x\nA as "Public Gateway"\n@Queue B'), { "Public Gateway", "«queue»|B" })
end

T["participants"]["have any name in quotes, with escapes"] = function()
  eq(participants([["Your API"->"a \"b\" ""c""": x]]), { "Your API", 'a "b" "c"' })
  eq(participants('Café->"x\\ny": x'), { "Café", "x|y" })
end

T["participants"]["have no column for the caller of `@Starter`"] = function()
  for _, starter in ipairs({ "@Starter(U)", "@Starter U", "@starter @Actor U" }) do
    eq({ starter, items(starter .. "\nA.m()") }, { starter, { "U->>A: m()" } })
  end
end

T["messages"] = MiniTest.new_set()

-- { what, statements, items }
local MESSAGES = {
  { "a call", "A.m()", { "*->>A: m()" } },
  { "a call without brackets", "A.m", { "*->>A: m" } },
  { "a call of a method named as a keyword", "A.new(x).if", { "*->>A: new(x).if" } },
  { "a call with a caller", "C->A.m(1, (2))", { "C->>A: m(1, (2))" } },
  { "arguments on several lines", 'A.m(a,\n  "b)")', { '*->>A: m(a, "b)")' } },
  { "a call with a block", "A.m() { B.n() }", { "*->>+A: m()", "A->>B: n()", "A-->>-*" } },
  { "a call with an empty block", "A.m() {}", { "*->>+A: m()", "A-->>-*" } },
  { "a block that returns", "A.m() { return x }", { "*->>+A: m()", "A-->>-*: x" } },
  {
    "a return with more after it",
    "A.m() { return x; B.n() }",
    { "*->>+A: m()", "A-->>*: x", "A->>B: n()", "A-->>-*" },
  },
  { "a block that returns a text", 'A.m() { return "x y" }', { "*->>+A: m()", "A-->>-*: x y" } },
  {
    "a block in which every branch returns",
    "A.m() { if(a) { return 1 } else { return 2 } }",
    { "*->>+A: m()", "alt [a]", "  A-->>*: 1", "else", "  A-->>*: 2", "deactivate A" },
  },
  {
    "a block in which a branch returns",
    "A.m() { if(a) { return 1 } }",
    { "*->>+A: m()", "alt [a]", "  A-->>*: 1", "A-->>-*" },
  },
  {
    "a `try` in which every part returns",
    "A.m() { try { return 1 } catch(e) { return 2 } finally { B.n() } }",
    { "*->>+A: m()", "try", "  A-->>*: 1", "catch [e]", "  A-->>*: 2", "finally", "  A->>B: n()", "deactivate A" },
  },
  {
    "a `try` in which a part does not return",
    "A.m() { try { return 1 } catch { B.n() } }",
    { "*->>+A: m()", "try", "  A-->>*: 1", "catch", "  A->>B: n()", "A-->>-*" },
  },
  {
    "a `finally` that returns",
    "A.m() { try { B.n() } finally { return 1 } }",
    { "*->>+A: m()", "try", "  A->>B: n()", "finally", "  A-->>*: 1", "deactivate A" },
  },
  {
    "a return of a value with brackets, also on several lines",
    "A.m() { return f({a: 1},\n  b); }",
    { "*->>+A: m()", "A-->>-*: f({a: 1}, b)" },
  },
  { "a return of a text after an icon", "A.m() { return [200] OK }", { "*->>+A: m()", "A-->>-*: [200] OK" } },
  {
    "a return of a text in quotes after an icon",
    'A.m() { return [a] "x" }',
    { "*->>+A: m()", "A-->>-*: [a] x" },
  },
  {
    "a section that returns",
    "A.m() { section x { return 1 } }",
    { "*->>+A: m()", "section [x]", "  A-->>*: 1", "deactivate A" },
  },
  {
    "a loop that returns",
    "A.m() { loop { return 1 } }",
    { "*->>+A: m()", "loop", "  A-->>*: 1", "A-->>-*" },
  },
  {
    "an assignment of a call that returns",
    "x = A.m() { return y }",
    { "*->>+A: m()", "A-->>*: y", "A-->>-*: x" },
  },
  { "an assignment", "x = A.m()", { "*->>+A: m()", "A-->>-*: x" } },
  { "an assignment with a type", "T x = A.m()", { "*->>+A: m()", "A-->>-*: x" } },
  { "an assignment with a modifier", "const x = await A.m()", { "*->>+A: m()", "A-->>-*: x" } },
  { "an assignment with a caller", "x = C->A.m()", { "C->>+A: m()", "A-->>-C: x" } },
  { "`await`", "await A.m()", { "*->>A: m()" } },
  {
    "calls of its own",
    "A.m() { n() o p() { B.q() } }",
    {
      "*->>+A: m()",
      "A->>A: n()",
      "A->>A: o",
      "A->>+A: p()",
      "A->>B: q()",
      "deactivate A",
      "A-->>-*",
    },
  },
  { "an assignment of a call of its own", "A.m() { x = n() }", { "*->>+A: m()", "A->>A: x = n()", "A-->>-*" } },
  { "an async message", "A->B: hi: there", { "A-)B: hi: there" } },
  { "an async message without a text", "A->B", { "A-)B" } },
  { "an async message to itself", "A->A: x", { "A-)A: x" } },
  { "an async message without a sender", "A.m() { C: hi }", { "*->>+A: m()", "A-)C: hi", "A-->>-*" } },
  { "the lines and the entity codes of a text", "A->B: a\\nb<br>#lt;", { "A-)B: a|b|<" } },
  { "a text with what is a comment elsewhere", "A->B: 50 %% off // http://x", { "A-)B: 50 %% off // http://x" } },
  { "a creation", "new A", { "*->>A: «create»" } },
  { "a creation without arguments", "new A()", { "*->>A: «create»" } },
  { "a creation with arguments", "new A(x, y)", { "*->>A: «create» (x, y)" } },
  { "a creation with a block", "new A() { B.m() }", { "*->>+A: «create»", "A->>B: m()", "A-->>-*" } },
  { "a creation with a caller", "C->new A()", { "C->>A: «create»" } },
  { "a creation that is assigned", "a = new A()", { "*->>+a:A: «create»", "a:A-->>-*: a" } },
  { "`@return`", "@return\nA->B: x", { "A-->>B: x" } },
  { "`@reply`", "@Reply A->B: x", { "A-->>B: x" } },
  { "a dashed arrow", "A-->B: x", { "A-->>B: x" } },
  { "a dashed arrow that ends a block", "C->A.m() { A-->C: x }", { "C->>+A: m()", "A-->>-C: x" } },
  { "statements on a line", "A.m() B.n(); C->D", { "*->>A: m()", "*->>B: n()", "C-)D" } },
  { "a name after the first message as a call", "@Starter(U)\ngo\nA.m()", { "U->>U: go", "U->>A: m()" } },
}

for _, case in ipairs(MESSAGES) do
  T["messages"]["reads " .. case[1]] = function()
    eq(items(case[2]), case[3])
  end
end

T["blocks"] = MiniTest.new_set()

T["blocks"]["reads each kind, with its text"] = function()
  local cases = {
    ["while(a < b)"] = "loop [a < b]",
    ["for(i = 0)"] = "loop [i = 0]",
    ["forEach(x)"] = "loop [x]",
    ["foreach(x)"] = "loop [x]",
    ["loop(3 times)"] = "loop [3 times]",
    ['loop "3 times"'] = "loop [3 times]",
    ["loop"] = "loop",
    ["opt"] = "opt",
    ["par"] = "par",
    ["if(x)"] = "alt [x]",
    ["critical(x)"] = "critical [x]",
    ["section Phase 1"] = "section [Phase 1]",
    ["frame x"] = "section [x]",
    ["frame [a] x"] = "section [[a] x]",
    ['opt [a] "x"'] = "opt [[a] x]",
    ["try"] = "try",
    [""] = "section",
  }
  for statement, title in pairs(cases) do
    eq({ statement, items(statement .. " {\nA->B: x\n}") }, { statement, { title, "  A-)B: x" } })
  end
end

T["blocks"]["reads the parts of an `if`, also with line breaks and comments between them"] = function()
  eq(items("if(a)\n{\nA->B: 1\n}\n// no\nelse if (b) { A->B: 2 }\nelse { A->B: 3 }\nA->B: 4"), {
    "alt [a]",
    "  A-)B: 1",
    "else if [b]",
    "  A-)B: 2",
    "else",
    "  A-)B: 3",
    "A-)B: 4",
  })
end

T["blocks"]["reads the parts of a `try`"] = function()
  eq(items("try { A->B: 1 } catch (E e) { A->B: 2 }\ncatch { A->B: 3 }\nfinally { A->B: 4 }"), {
    "try",
    "  A-)B: 1",
    "catch [E e]",
    "  A-)B: 2",
    "catch",
    "  A-)B: 3",
    "finally",
    "  A-)B: 4",
  })
end

T["blocks"]["reads blocks in blocks, whose calls have the caller of the block around them"] = function()
  local body = "A.m() { while(x) { if(y) { B.n() } } }"
  eq(items(body), { "*->>+A: m()", "loop [x]", "  alt [y]", "    A->>B: n()", "A-->>-*" })
  local counts = parse(body).counts
  eq({ counts.items, counts.blocks, counts.depth }, { 3, 2, 3 })
end

T["blocks"]["are empty without `{ … }`, as in Mermaid"] = function()
  eq(items("if(x)\nA.m()"), { "alt [x]", "*->>A: m()" })
end

T["comments"] = MiniTest.new_set()

T["comments"]["are notes over the participants of the message below them"] = function()
  eq(items("// one\n//\n// **two** `x`\nA->B: x\n// three\nA.m() {\n// four\nreturn\n}"), {
    "note A,B: one|two `x`",
    "A-)B: x",
    "note *,A: three",
    "*->>+A: m()",
    "note A,*: four",
    "A-->>-*",
  })
end

T["comments"]["are over the first message of the block below them"] = function()
  eq(items("// a\nif(x) {\n// b\nwhile(y) { A->B: x }\n}"), {
    "note A,B: a",
    "alt [x]",
    "  note A,B: b",
    "  loop [y]",
    "    A-)B: x",
  })
  eq(items("A\n// a\nopt {}"), { "note A: a", "opt" })
end

T["comments"]["are not drawn in other places"] = function()
  eq(
    items("// a\nA\n// b\ntitle x\nA->B: x\nopt {\n// c\n}\n/* d\ne */ A->B: y\n// f"),
    { "A-)B: x", "opt", "A-)B: y" }
  )
end

T["title"] = MiniTest.new_set()

T["title"]["is drawn above the diagram, and before the one of the front matter"] = function()
  eq(draw("---\ntitle: no\n---\nzenuml\ntitle A #amp; B %% C\nA->B")[1], " A & B %% C")
  eq(draw("---\ntitle: yes\n---\nzenuml\nA->B")[1], "    yes")
  eq(draw("---\ntitle: no\n---\nzenuml\ntitle\nA->B")[1], "┌───┐  ┌───┐")
end

T["title"]["is no title where it is a name"] = function()
  eq(items("title.set()\ntitle->A: x\ntitle: y"), { "*->>title: set()", "title-)A: x", "*-)title: y" })
end

T["what draws nothing"] = MiniTest.new_set()

T["what draws nothing"]["is styling, links and icons"] = function()
  for _, line in ipairs({
    "classDef hot fill:#f96,stroke:#333;",
    "class A hot",
    "class A,B hot;",
    "style A fill:#bbf",
    "linkStyle 0 stroke:red",
    "linkStyle default stroke:red,fill:none",
    'style "My A" fill:#fff // x',
    'class "My A" hot // x',
    'class A, "My A",B hot',
    'click "My A" callback',
    'link "My A": Docs @ https://example.com',
    'click A "https://example.com" "tip"',
    "click A call open()",
    'click A href "https://example.com"',
    "click A open",
    "link A: Docs @ https://example.com",
    'links A: {"Docs": "https://example.com"}',
    "accTitle: x",
    "accDescr: x",
    "accDescr {\nx\n}",
    "%% x",
    "%%{init: {\n}}%%",
    "@startuml",
  }) do
    eq({ line, items(line .. "\nA->B: x\n" .. line) }, { line, { "A-)B: x" } })
    eq({ line, participants(line .. "\nA->B: x") }, { line, { "A", "B" } })
  end
  eq(items("A:::hot->[rocket] B:::cold: x\n[lock]A.m() %% x"), { "A-)B: x", "*->>A: m()" })
end

T["what draws nothing"]["is a directive, up to the first `}%%`"] = function()
  local both = { "*->>A: x()", "*->>B: y()" }
  eq(items("%%{a}%%%%{b}%% A.x()\nB.y()"), both)
  eq(items("%%{a}%% %%{b}%% A.x()\nB.y()"), both)
  -- One that another starts in is a comment.
  eq(items("%%{a %%{b}%% A.x()\nB.y()"), { "*->>B: y()" })
  -- The `%%` that ends one starts no other: `{b}` is a block, and what is after it a comment.
  eq(items("%%{a}%%{b}%% A.x()\nB.y()"), items("{b}\nB.y()"))
end

T["what draws nothing"]["is none of the statements that start alike"] = function()
  eq(items("style.apply()\nclick->A: x\nlink->A: y\nclass = A.m()"), {
    "*->>style: apply()",
    "click-)A: x",
    "link-)A: y",
    "*->>+A: m()",
    "A-->>-*: class",
  })
  eq(participants("class as Lesson\nclick B as Bob\nstyle\nA->B"), { "Lesson", "click", "Bob", "style", "A" })
end

T["what draws nothing"]["is white space, also no-break and wide spaces"] = function()
  eq(items("\194\160A\194\160->\227\128\128B: x\n\194\160B.m()"), { "A-)B: x", "*->>B: m()" })
end

T["what draws nothing"]["reads many directives that nothing closes in linear time"] = function()
  local start = vim.uv.hrtime()
  local drawing = draw("zenuml\n" .. ("%%{ a\n"):rep(50000) .. "A->B: x")
  eq((vim.uv.hrtime() - start) / 1e9 < 5, true)
  eq(drawing, draw("zenuml\nA->B: x"))
end

T["errors"] = MiniTest.new_set()

-- { statements, error }
local ERRORS = {
  { 'A->B\nref("x", A)', "unsupported: line 3: references (`ref`) are not supported yet" },
  { "A->B\n== x ==", "unsupported: line 3: dividers (`==`) are not supported yet" },
  { "group G { A }", "unsupported: line 2: participant groups are not supported yet" },
  { "", "syntax: the diagram is empty" },
  { "title x\nif(x) {}", "syntax: the diagram is empty" },
  { "A.m() {\nreturn (x\n}\nA->B: x", "syntax: line 3: a bracket is not closed" },
  { "A.m() {\nB.n()", "syntax: line 2: a block is not closed" },
  { "A->B\n}", "syntax: line 3: `}` without a block" },
  { "A.m(x\nA->B", "syntax: line 2: a bracket is not closed" },
  { '"A->B', "syntax: line 2: a text in quotes is not closed" },
  { 'A.m("x)', "syntax: line 2: a text in quotes is not closed" },
  { 'A.m() { return "x }', "syntax: line 2: a text in quotes is not closed" },
  { "A->B\n/* x\nA->B", "syntax: line 3: a comment is not closed" },
  { "A.m() /* x", "syntax: line 2: a comment is not closed" },
  { "accDescr {\nx", "syntax: line 2: `accDescr` is not closed" },
  { "A->\n\nB->A: x", 'syntax: line 2: cannot parse "A->"' },
  { "A.\n\n", 'syntax: line 2: cannot parse "A."' },
  { "A ) B", 'syntax: line 2: cannot parse "A ) B"' },
  { "x = 5", 'syntax: line 2: cannot parse "x = 5"' },
  { "x =", 'syntax: line 2: cannot parse "x ="' },
  { "const x", 'syntax: line 2: cannot parse "const x"' },
  { "new", 'syntax: line 2: cannot parse "new"' },
  { "@Actor", 'syntax: line 2: cannot parse "@Actor"' },
  { "@Starter(A", 'syntax: line 2: cannot parse "@Starter(A"' },
  { "@return A", 'syntax: line 2: cannot parse "@return A"' },
  { "A as", 'syntax: line 2: cannot parse "A as"' },
  { "if x { A->B }", 'syntax: line 2: cannot parse "if x { A->B }"' },
  { "else { A->B }", 'syntax: line 2: cannot parse "else { A->B }"' },
  { "try\nA->B", 'syntax: line 2: cannot parse "try"' },
  { ("A.m(){"):rep(21), "too_large: too large to draw (blocks nested 21 deep)" },
}

for _, case in ipairs(ERRORS) do
  T["errors"]["has one for " .. vim.inspect(case[1]:sub(1, 30))] = function()
    eq(err_of(case[1]), case[2])
  end
end

T["errors"]["has one for text after the keyword"] = function()
  local _, err = mermaid.render("zenuml A->B: x")
  eq(err, { kind = "syntax", message = 'line 1: cannot parse "zenuml A->B: x"' })
  eq(#draw("zenuml-beta // x\nA->B") > 0, true)
  eq(#draw("%%{init: {}}%% zenuml; A->B: 5 %% x") > 0, true)
end

T["errors"]["returns one for any text, and throws for none"] = function()
  local pieces = vim.split(
    'A|B|->|-->|:|.|(|)|{|}|\n|\n|=|new |return |if(x)|else |try|"|//c|%%|%%{|title|as |[r]|<<|@Starter(|@return ',
    "|"
  )
  -- The same texts on every run: a generator of random numbers of its own.
  local seed = 1
  for _ = 1, 3000 do
    local text = { "zenuml\n" }
    for _ = 1, 12 do
      seed = (seed * 16807) % 2147483647
      text[#text + 1] = pieces[seed % #pieces + 1]
    end
    local _, err = mermaid.render(table.concat(text), { measure = neovim })
    eq({ text, err ~= nil and err.kind == "internal" }, { text, false })
  end
end

T["errors"]["take no longer for a brace that is far below"] = function()
  -- As many messages take a fraction of this; when each looked for the brace, they took half a minute.
  local started = os.clock()
  eq(err_of("A.m() {" .. ("\nA->B: x"):rep(20000)), "syntax: line 2: a block is not closed")
  eq(os.clock() - started < 10, true)
end

T["render()"] = MiniTest.new_set()

T["render()"]["draws the caller without a name as a mark beside the boxes"] = function()
  eq(draw("zenuml\nA.m() {\nn()\n}"), {
    "    ┌───┐",
    "    │ A │",
    "●   └─┬─┘",
    "│     │",
    "│ m() │",
    "│────►┃",
    "│     ┃ n()",
    "│     ┃───┐",
    "│     ┃◄──┘",
    "│     ┃",
    "│◄┄┄┄┄┃",
    "│     │",
  })
end

return T
