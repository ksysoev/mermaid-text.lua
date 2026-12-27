-- The git graphs: the parser (lua/mermaid_text/gitgraph.lua) and the layout (lua/mermaid_text/gitgraph_layout.lua). The
-- examples of Mermaid's documentation are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local gitgraph = require("mermaid_text.gitgraph")
local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local function render(source, limits)
  return mermaid.render(source, { measure = neovim, limits = { gitgraph = limits } })
end

-- The drawing of a git graph.
local function draw(source)
  local diagram, err = render(source)
  return table.concat(assert(diagram, err and err.message).lines, "\n")
end

-- `lines` without the last line break, to compare with `draw()`.
local function drawing(lines)
  return (lines:gsub("\n$", ""))
end

local function parse(source)
  local diagram, err = gitgraph.parse(assert(read(source, neovim)).lines, neovim)
  return assert(diagram, err and err.message)
end

-- The commits of a source as text: "branch type id|line [tag] < parent + merged ~ picked", the last two of a merge and a
-- cherry-pick. A commit without an id is given its number.
local function outline(source)
  local commits = parse(source).commits
  local names = {}
  for index, commit in ipairs(commits) do
    names[commit] = commit.id and table.concat(commit.label, "|") or "#" .. index
  end
  return vim.tbl_map(function(commit)
    local parts = { commit.branch.name, commit.type:sub(1, 1), names[commit] }
    for _, tag in ipairs(commit.tags) do
      parts[#parts + 1] = "[" .. tag .. "]"
    end
    vim.list_extend(parts, commit.parent and { "<", names[commit.parent] } or {})
    vim.list_extend(parts, commit.merged and { "+", names[commit.merged] } or {})
    vim.list_extend(parts, commit.picked and { "~", names[commit.picked] } or {})
    return table.concat(parts, " ")
  end, commits)
end

T["the parser"] = MiniTest.new_set()

-- { name, the lines after the keyword, outline }
local GRAPHS = {
  { "commits", "commit\ncommit", { "main N #1", "main N #2 < #1" } },
  {
    "options in any order, the last of each",
    'commit tag:"a" type: REVERSE id:"x" type:NORMAL id: "y"',
    { "main N y [a]" },
  },
  {
    "options without spaces, and tags that add up",
    'commit tag:"a"type:REVERSE id:"x"tag:"b"id:"y" type:HIGHLIGHT',
    { "main H y [a] [b]" },
  },
  { "messages, which are not drawn", 'commit "one"\ncommit msg: "two"', { "main N #1", "main N #2 < #1" } },
  { "single quotes and escapes", [[commit id: 'a "b" \'c\' \\' tag: "\"x\""]], { 'main N a "b" \'c\' \\ ["x"]' } },
  { "a text over several lines", 'commit id: "a\n b" tag: "c\nd"\ncommit', { "main N a|b [c d]", "main N #2 < a|b" } },
  {
    "a `%%` in quotes, which starts no comment",
    [[commit id: '50 %% a' tag: "b %% c" %% d "e]]
      .. '\ncommit id: "\\"f %% g\\"" %% h\ncommit id: "i\nj %% k\naccTitle: l" %% m\ncommit%% n',
    {
      "main N 50 %% a [b %% c]",
      'main N "f %% g" < 50 %% a',
      'main N i|j %% k|accTitle: l < "f %% g"',
      "main N #4 < i|j %% k|accTitle: l",
    },
  },
  {
    "comments after dashes, brackets and an apostrophe in a title",
    "title Don't %% x\nbranch b--c %% x -- y\ncommit msg: 'fix (x' %% a )\ncommit %%{init: {}}%% id: 'a'\n"
      .. "style a 'b\naccTitle: 'c\ncommit",
    { "b--c N #1", "b--c N a < #1", "b--c N #3 < a" },
  },
  { "entity codes and breaks", 'commit id: "a#quot;<br>b" tag: "x<br/>y"', { 'main N a"|b [x y]' } },
  { "an empty id and an empty tag", 'commit id: "" tag: ""', { "main N #1" } },
  {
    "a branch and a merge",
    'commit\nbranch b\ncommit\ncheckout main\ncommit\nmerge b id: "m" tag: "t" type: REVERSE',
    { "main N #1", "b N #2 < #1", "main N #3 < #1", "main R m [t] < #3 + #2" },
  },
  {
    "`switch`, and names in quotes or with marks",
    'commit\nbranch "cherry-pick"\ncommit\nbranch feature/x-1.0_\ncommit\nswitch "cherry-pick"\ncommit',
    { "main N #1", "cherry-pick N #2 < #1", "feature/x-1.0_ N #3 < #2", "cherry-pick N #4 < #2" },
  },
  { "a name that is a version", "branch 1.0.1\ncommit", { "1.0.1 N #1" } },
  { "a branch made before any commit", "branch b\ncommit\nswitch main\ncommit", { "b N #1", "main N #2" } },
  {
    "a merge of a branch whose head is on another one",
    "commit\nbranch b\ncheckout main\ncommit\nmerge b",
    { "main N #1", "main N #2 < #1", "main N #3 < #2 + #1" },
  },
  {
    "a cherry-pick",
    'commit id:"a"\nbranch b\ncommit id:"b"\ncheckout main\ncherry-pick id:"b"',
    { "main N a", "b N b < a", "main N #3 [cherry-pick:b] < a ~ b" },
  },
  {
    "a cherry-pick with its own tags",
    'commit id:"a"\nbranch b\ncommit id:"b"\ncheckout main\ncherry-pick tag:"x" id:"b" tag:"y"',
    { "main N a", "b N b < a", "main N #3 [x] [y] < a ~ b" },
  },
  {
    "a cherry-pick without a tag",
    'commit id:"a"\nbranch b\ncommit id:"b"\ncheckout main\ncherry-pick id:"b" tag:"" parent:"a"',
    { "main N a", "b N b < a", "main N #3 < a ~ b" },
  },
  {
    "a cherry-pick of a merge",
    'commit\nbranch b\ncommit id:"b"\nbranch c\ncheckout main\ncommit\nmerge b id:"m"\ncheckout c\ncommit\n'
      .. 'cherry-pick id:"m" parent:"b"',
    {
      "main N #1",
      "b N b < #1",
      "main N #3 < #1",
      "main N m < #3 + b",
      "c N #5 < b",
      "c N #6 [cherry-pick:m|parent:b] < #5 ~ m",
    },
  },
  {
    "two commits of one id, of which a cherry-pick takes the last",
    'commit id:"a"\nbranch b\ncommit id:"a"\ncheckout main\ncherry-pick id:"a"',
    { "main N a", "b N a < a", "main N #3 [cherry-pick:a] < a ~ a" },
  },
  {
    "blank lines, comments and accessibility texts",
    "\n%% x\naccTitle: T\ncommit %% y\naccDescr {\ncommit\n}\n\194\160commit\194\160",
    { "main N #1", "main N #2 < #1" },
  },
  {
    "styling, which is ignored",
    "classDef a fill:#f00\ncommit:::a\nclass main a\nstyle main fill:#f00;\nlinkStyle 0 stroke:red\n"
      .. 'click main "https://x.y"\nlink a: b @ c\nlinks a: {"b": "c"}\ncommit id:"x" ::icon(fa fa-bug)\n'
      .. "branch b:::a\ncheckout main :::a\n:::a\n::icon(x)",
    { "main N #1", "main N x < #1" },
  },
}

for _, case in ipairs(GRAPHS) do
  T["the parser"]["reads " .. case[1]] = function()
    eq(outline("gitGraph\n" .. case[2]), case[3])
  end
end

T["the parser"]["reads the direction and a statement after the keyword"] = function()
  -- { header, direction, number of commits }
  for _, case in ipairs({
    { "gitGraph", "LR", 0 },
    { "gitGraph:", "LR", 0 },
    { "gitGraph :", "LR", 0 },
    { "\n\n  gitGraph LR:", "LR", 0 },
    { "gitGraph TB:", "TB", 0 },
    { "gitGraph   BT :", "BT", 0 },
    { "gitGraph-beta TB:", "TB", 0 },
    { "gitGraph commit", "LR", 1 },
    { "gitGraph: commit", "LR", 1 },
    { "gitGraph TB: commit", "TB", 1 },
  }) do
    local diagram = parse(case[1])
    eq({ case[1], diagram.direction, #diagram.commits }, case)
  end
end

T["the parser"]["reads quoted texts and comments on the line of the keyword"] = function()
  for _, header in ipairs({ "gitGraph", "gitGraph:", "gitGraph :", " gitGraph TB:", "gitGraph-beta BT :" }) do
    eq(
      outline(header .. ' commit id: "a \\" %% b\nc %% d" %% e\ncommit'),
      { 'main N a " %% b|c %% d', 'main N #2 < a " %% b|c %% d' }
    )
    eq(outline(header .. " title Don't %% x\ncommit %% y\n"), { "main N #1" })
  end
  eq(outline("gitGraph %% x\ncommit"), { "main N #1" })
  -- With directives around the keyword.
  for _, header in ipairs({
    "%%{init: {}}%% gitGraph",
    "%%{init: {\n}}%%gitGraph TB:",
    "gitGraph %%{init: {}}%%",
    "gitGraph BT: %%{a}%% %%{b}%%",
  }) do
    eq(outline(header .. " commit id: 'a %% b\nc %% d' %% e"), { "main N a %% b|c %% d" })
  end
end

T["the parser"]["sorts the branches by their order, then as they are made"] = function()
  local diagram = parse("gitGraph\nbranch a order: 2\nbranch b\nbranch c order:1\nbranch d order: 0\nbranch e order: 1")
  eq(
    vim.tbl_map(function(branch)
      return branch.name
    end, diagram.branches),
    { "main", "b", "d", "c", "e", "a" }
  )
end

-- { the lines after the keyword, message }: what Mermaid refuses.
local REFUSED = {
  { "commit\nmerge main", 'line 3: cannot merge the branch "main" into itself' },
  { "commit\nbranch b\nmerge main", 'line 4: the branch "main" has nothing to merge' },
  { "commit\nbranch b\ncheckout main\nmerge b", 'line 5: the branch "b" has nothing to merge' },
  {
    "commit\nbranch b\ncheckout main\ncommit\ncheckout b\nmerge main",
    'line 7: the branch "main" has nothing to merge',
  },
  { "commit\nmerge b", 'line 3: there is no branch "b"' },
  { "branch b\ncommit\ncheckout main\nmerge b", 'line 5: cannot merge into the branch "main", which has no commits' },
  { "branch b\ncommit\nmerge main", 'line 4: cannot merge the branch "main", which has no commits' },
  {
    'commit id:"a"\nbranch b\ncommit\ncheckout main\ncommit\nmerge b id:"a"',
    'line 7: the commit id "a" is used already',
  },
  { "commit\ncheckout b", 'line 3: there is no branch "b"' },
  { "commit\nswitch b", 'line 3: there is no branch "b"' },
  { "branch b\nbranch b", 'line 3: the branch "b" exists already' },
  { "branch main", 'line 2: the branch "main" exists already' },
  { "commit\ncherry-pick", "line 3: a cherry-pick needs the id of a commit" },
  { 'commit\ncherry-pick id:""', "line 3: a cherry-pick needs the id of a commit" },
  { 'commit\ncherry-pick id:"a"', 'line 3: there is no commit "a"' },
  { 'commit id:"a"\ncherry-pick id:"a"', 'line 3: the commit "a" is on the branch already' },
  {
    'branch b\ncommit id:"a"\ncheckout main\ncherry-pick id:"a"',
    'line 5: cannot cherry-pick to the branch "main", which has no commits',
  },
  {
    'commit id:"a"\nbranch b\ncommit id:"b"\ncheckout main\ncherry-pick id:"b" parent:"c"',
    'line 6: "c" is no parent of the commit "b"',
  },
  {
    'commit\nbranch c\ncommit\nbranch b\ncommit\ncheckout main\ncommit\nmerge b id:"m"\ncheckout c\ncherry-pick id:"m"',
    'line 11: a cherry-pick of the merge "m" needs a parent',
  },
  { 'commit id:"a\nb"\ncheckout x', 'line 4: there is no branch "x"' },
}

for _, case in ipairs(REFUSED) do
  T["the parser"]["refuses " .. vim.inspect(case[1])] = function()
    eq({ render("gitGraph\n" .. case[1]) }, { nil, { kind = "syntax", message = case[2] } })
  end
end

T["the parser"]["refuses a statement it cannot read"] = function()
  for _, line in ipairs({
    "foo",
    "commits",
    "Commit",
    "commit x",
    "commit;",
    "commit commit",
    "commit id:x",
    'commit id "x"',
    'commit id: "x',
    "commit type: BIG",
    "commit type:",
    'commit parent: "x"',
    "branch",
    "branch commit",
    "branch LR",
    "branch 12",
    "branch 12.5",
    "branch 0a",
    "branch titled",
    "branch a b",
    "branch a.",
    "branch a order: x",
    "branch a order: 01",
    "branch a order: 1.5",
    "branch é",
    "checkout",
    "checkout main x",
    'merge main msg: "x"',
    'cherry-pick type: "x"',
    "titled",
    "gitGraph",
  }) do
    local message = ('line 3: cannot parse "%s"'):format(#line > 20 and line:sub(1, 20) .. "…" or line)
    eq({ render("gitGraph\ncommit\n " .. line .. "\ncommit") }, { nil, { kind = "syntax", message = message } })
  end
end

T["the parser"]["asks for the colon after a direction"] = function()
  local message = "line 1: the direction needs a colon after it: `TB:`"
  eq({ render("gitGraph TB\ncommit") }, { nil, { kind = "syntax", message = message } })
  eq({ render("gitGraph RL:\ncommit") }, { nil, { kind = "syntax", message = 'line 1: cannot parse "RL:"' } })
end

T["the parser"]["tells an unknown branch from a main branch with another name"] = function()
  local body = "gitGraph\ncommit\ncheckout trunk"
  local message = "line 7: other names of the main branch (`mainBranchName`) are not supported yet"
  local err = { kind = "unsupported", message = message }
  eq(
    { render("---\nconfig:\n  gitGraph: { mainBranchName: trunk }\n---\n\n" .. body:gsub("\ncommit", "")) },
    { nil, err }
  )
  local directive = "%%{init: { 'gitGraph': {'mainBranchName': 'trunk'}}}%%\n"
  err = vim.tbl_extend("force", err, { message = message:gsub("7", "4") })
  eq({ render(directive .. body) }, { nil, err })
  eq({ render(directive .. "gitGraph\ncommit\nbranch main") }, { nil, err })
  eq({ render(body) }, { nil, { kind = "syntax", message = 'line 3: there is no branch "trunk"' } })
end

T["the drawing"] = MiniTest.new_set()

T["the drawing"]["has a mark for each type of commit, and none for the ids Mermaid makes up"] = function()
  eq(
    draw('gitGraph\ncommit\ncommit type: REVERSE\ncommit type: HIGHLIGHT id: "a"\ncommit tag: "v1"'),
    drawing([[
                  [v1]
main  ●───✖───■───●
              a
]])
  )
end

T["the drawing"]["has a merge and a cherry-pick with a type and tags"] = function()
  eq(
    draw([[
gitGraph
commit
branch b
commit id: "x"
checkout main
commit
cherry-pick id: "x" tag: "p"
merge b type: HIGHLIGHT tag: "one" tag: "two"]]),
    drawing([[
                        [one]
                  [p]   [two]
main  ●─┬─────●─┬─●───┬─■
        │   ╭┄┄┄╯     │
b       ╰─●─┴─────────╯
          x
]])
  )
end

T["the drawing"]["goes around the commits after the one that is merged"] = function()
  eq(
    draw("gitGraph\ncommit\nbranch b\ncheckout main\ncommit\nmerge b"),
    drawing([[
main  ●─┬─●─┬─●
        ╰───╯
b
]])
  )
  -- Above the last lane.
  eq(
    draw("gitGraph\nbranch b\ncommit\nbranch c\ncheckout b\ncommit\nmerge c\ncheckout c\ncommit"),
    drawing([[
main

b     ●─┬─●─┬─●
        ├───╯
c       ╰─────────●
]])
  )
end

T["the drawing"]["shows the names of branches without commits"] = function()
  eq(draw("gitGraph"), "main")
  eq(draw("gitGraph\nbranch a\nbranch b"), "main\n\na\n\nb")
  eq(draw("gitGraph TB:\nbranch a\nbranch b"), "main  a   b")
  eq(draw("gitGraph BT:\nbranch a\nbranch b"), "main  a   b")
end

T["the drawing"]["wraps a long id, but not a tag"] = function()
  eq(
    draw('gitGraph\ncommit id: "a commit with a message of some words" tag: "a tag that is longer than that"\ncommit'),
    drawing([[
      [a tag that is longer than that]
main  ●─────────────────────────────────●
      a commit with a message
      of some words
]])
  )
end

T["the drawing"]["has a title from the front matter or a statement, which wins"] = function()
  local front = "---\ntitle: Front\n---\n"
  eq(draw(front .. "gitGraph\ncommit"), " Front\nmain  ●")
  eq(draw(front .. "gitGraph\ntitle One\ncommit\ntitle  Two "), "  Two\nmain  ●")
  eq(draw(front .. "gitGraph\ntitle\ncommit"), " Front\nmain  ●")
end

T["the drawing"]["keeps wide characters apart"] = function()
  eq(
    draw('gitGraph\ncommit id: "計画" tag: "版"\nbranch "開発"\ncommit'),
    drawing([[
      [版]
main  ●────╮
      計画 │
           │
開発       ╰─●
]])
  )
end

T["the drawing"]["marks commits as nodes, lines as edges and the rest as text"] = function()
  local diagram = assert(render('gitGraph\ncommit id: "a"\ncommit'))
  eq(diagram.chunks, {
    { { "main", "text" }, { "  ", nil }, { "●", "node" }, { "───", "edge" }, { "●", "node" } },
    { { "      ", nil }, { "a", "text" } },
  })
end

T["the drawing"]["needs marks that take one cell"] = function()
  local function measure(wide)
    return {
      chars = neovim.chars,
      width = function(text)
        return text == wide and 2 or neovim.width(text)
      end,
    }
  end
  for mark, kind in pairs({ ["✖"] = "REVERSE", ["■"] = "HIGHLIGHT" }) do
    local source = "gitGraph\ncommit type: " .. kind
    local err = { kind = "glyph_width", message = "needs single-width box characters" }
    eq({ mermaid.render(source, { measure = measure(mark) }) }, { nil, err })
    eq(mermaid.render("gitGraph\ncommit", { measure = measure(mark) }) ~= nil, true)
  end
end

-- The sides that the glyph of a line connects to.
local SIDES = {
  ["─"] = "lr",
  ["┄"] = "lr",
  ["│"] = "ud",
  ["┆"] = "ud",
  ["╭"] = "dr",
  ["╮"] = "dl",
  ["╰"] = "ur",
  ["╯"] = "ul",
  ["├"] = "udr",
  ["┤"] = "udl",
  ["┬"] = "dlr",
  ["┴"] = "ulr",
  ["┼"] = "udlr",
}

-- What a side is called in a graph that goes to the right, when this one goes down or up.
local TURNED = { TB = { l = "u", r = "d", u = "l", d = "r" }, BT = { l = "d", r = "u", u = "l", d = "r" } }

-- The characters of a drawing by row and column, turned as if the graph went to the right.
local function grid(lines, direction)
  local rows = {}
  for y, line in ipairs(lines) do
    for x, char in ipairs(neovim.chars(line)) do
      local row, column = y, x
      if direction ~= "LR" then
        row, column = x, direction == "TB" and y or #lines + 1 - y
      end
      rows[row] = rows[row] or {}
      rows[row][column] = char
    end
  end
  return rows
end

-- The lines of a drawing, read back: the column of each commit, and by column, those of the commits that lines come
-- from.
local function read_back(lines, direction)
  local rows, at = grid(lines, direction), {}
  for _, row in pairs(rows) do
    for x, char in pairs(row) do
      if char == "●" then
        at[#at + 1] = x
      end
    end
  end
  table.sort(at)
  -- A line across is next to the commit when the graph goes down or up.
  local across = direction == "LR" and 2 or 1
  local function has(x, y, side)
    side = TURNED[direction] and TURNED[direction][side] or side
    return (SIDES[rows[y] and rows[y][x]] or ""):find(side, 1, true) ~= nil
  end
  local go_across

  -- Go left from a cell of a line, over the lines that cross it, to a commit or to where the line turns.
  local function go_left(x, y, found)
    if rows[y][x] == "●" then
      found[x] = true
    elseif has(x, y, "l") or (has(x, y, "u") and not has(x, y, "r")) then
      go_left(x - 1, y, found)
    else
      go_across(x, y, found)
    end
  end

  -- Go up and down from where a line turns, to where it comes from the left.
  function go_across(x, y, found)
    for side, step in pairs({ u = -1, d = 1 }) do
      local row = y
      while has(x, row, side) do
        row = row + step
        if has(x, row, "l") then
          go_left(x - 1, row, found)
        end
      end
    end
  end

  local sources = {}
  for y, row in pairs(rows) do
    for x, char in pairs(row) do
      if char == "●" then
        local found = {}
        -- The line across before the commit, then the lane. A line out of the commit before that one is there too: the
        -- lanes it goes to do not come from the left.
        if has(x - across, y, "r") then
          go_across(x - across, y, found)
        end
        go_left(x - 1, y, found)
        sources[x] = found
      end
    end
  end
  return at, sources
end

-- A source of `count` statements, by the numbers that `random(n)` gives, with names of commits that take no room.
local function random_source(random, count)
  local lines = { "gitGraph LR:", "commit" }
  local branches = { "main" }
  for index = 1, count do
    local other = branches[random(#branches)]
    local line = ({
      "commit",
      "commit",
      ('commit id: "%d"'):format(index),
      "checkout " .. other,
      "checkout " .. other,
      "merge " .. other,
      "merge " .. other,
      ('cherry-pick id: "%d"'):format(random(index)),
      ('cherry-pick id: "%d"'):format(random(index)),
      ("branch b%d order: %d"):format(index, random(4) - 1),
    })[random(10)]
    lines[#lines + 1] = line
    -- One that Mermaid refuses is left out.
    if not gitgraph.parse(lines, neovim) then
      lines[#lines] = nil
    elseif line:find("^branch") then
      branches[#branches + 1] = "b" .. index
    end
  end
  return table.concat(lines, "\n")
end

T["the drawing"]["leads from each commit to those it comes from, and to no other"] = function()
  local seed = 7
  local function random(n)
    seed = (seed * 16807) % 2147483647
    return seed % n + 1
  end
  for _ = 1, 150 do
    local to_the_right = random_source(random, 30)
    for _, direction in ipairs({ "LR", "TB", "BT" }) do
      local source = to_the_right:gsub("LR", direction)
      local at, sources = read_back(assert(render(source)).lines, direction)
      local columns = {}
      local commits = parse(source).commits
      eq(#at, #commits)
      for index, commit in ipairs(commits) do
        columns[commit] = at[index]
      end
      for index, commit in ipairs(commits) do
        local expected = {}
        for _, from in pairs({ parent = commit.parent, merged = commit.merged, picked = commit.picked }) do
          expected[columns[from]] = true
        end
        eq({ source, index, sources[at[index]] }, { source, index, expected })
      end
    end
  end
end

T["limits"] = MiniTest.new_set()

local function too_large(what)
  return { nil, { kind = "too_large", message = ("too large to draw (%s)"):format(what) } }
end

T["limits"]["are on the commits, the rows and the columns"] = function()
  eq(render("gitGraph TB:" .. ("\ncommit"):rep(500)) ~= nil, true)
  eq({ render("gitGraph TB:" .. ("\ncommit"):rep(501)) }, too_large("501 commits"))
  eq(render("gitGraph" .. ("\ncommit"):rep(174)) ~= nil, true)
  eq({ render("gitGraph" .. ("\ncommit"):rep(175)) }, too_large("703 columns"))
  local branches = {}
  for index = 1, 500 do
    branches[index] = "\nbranch b" .. index
  end
  eq({ render("gitGraph" .. table.concat(branches)) }, too_large("1001 rows"))
end

T["limits"]["count the title"] = function()
  eq({ render("gitGraph\ntitle T\ncommit", { rows = 1 }) }, too_large("2 rows"))
  eq({ render("---\ntitle: T\n---\ngitGraph TB:\ncommit", { rows = 2 }) }, too_large("3 rows"))
  eq({ render("gitGraph\ntitle " .. ("x"):rep(20) .. "\ncommit", { columns = 10 }) }, too_large("20 columns"))
end

T["limits"]["take little time to check"] = function()
  local started = vim.uv.hrtime()
  render('gitGraph\ncommit id: "' .. ("\\a "):rep(100000))
  render("gitGraph\nbranch " .. ("."):rep(100000))
  render("gitGraph\nbranch a" .. ("."):rep(100000))
  render("gitGraph\ncommit" .. (" "):rep(100000) .. "x")
  render("gitGraph" .. ("\ncommit"):rep(50000))
  eq((vim.uv.hrtime() - started) / 1e9 < 5, true)
end

return T
