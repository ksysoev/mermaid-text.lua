-- The documentation site generator (scripts/site/): the Markdown it supports as HTML, the checks that
-- fail the build with a file and a line, and the real README and docs/ built into a site.

local MiniTest = require("mini.test")

local build = require("scripts.site.build")
local markdown = require("scripts.site.markdown")

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

---HTML of a Markdown text, with every link kept as it is and every diagram as `[diagram]`.
---@param text string
---@return site.Document
local function render(text)
  return markdown.render(text, {
    file = "t.md",
    resolve = function(target)
      return target
    end,
    mermaid = function()
      return "[diagram]"
    end,
  })
end

---Build a site from files (path -> content): its files, or its errors when the build fails.
---@param files table<string, string>
---@return table<string, string> built empty when the build failed
---@return string[] errors empty when it built
local function site(files)
  local root = vim.fn.tempname()
  vim.fn.mkdir(root .. "/docs", "p")
  for path, content in pairs(files) do
    vim.fn.mkdir(vim.fs.dirname(root .. "/" .. path), "p")
    vim.fn.writefile(vim.split(content, "\n", { plain = true }), root .. "/" .. path)
  end
  local built, errors = build.build(root)
  vim.fn.delete(root, "rf")
  return built or {}, errors or {}
end

T["markdown"] = MiniTest.new_set()

local CASES = {
  { "heading", "## Why not?", '<h2 id="why-not">Why not?</h2>' },
  { "paragraph", "one\ntwo\n\nthree", "<p>one\ntwo</p>\n<p>three</p>" },
  { "inline code", "a `x < y` b", "<p>a <code>x &lt; y</code> b</p>" },
  { "strong and emphasis", "**a** and *b* and _c_", "<p><strong>a</strong> and <em>b</em> and <em>c</em></p>" },
  { "snake case is not emphasis", "mermaid_text and a_b_c", "<p>mermaid_text and a_b_c</p>" },
  { "link", "[a *b*](x.md#y)", '<p><a href="x.md#y">a <em>b</em></a></p>' },
  { "escaped text", "a < b & c", "<p>a &lt; b &amp; c</p>" },
  { "bullet list", "- a\n- b", "<ul>\n<li>a</li>\n<li>b</li>\n</ul>" },
  { "list item continued", "- a\n  b\n- c", "<ul>\n<li>a\nb</li>\n<li>c</li>\n</ul>" },
  { "nested list", "- a\n  - b", "<ul>\n<li>a\n<ul>\n<li>b</li>\n</ul></li>\n</ul>" },
  { "numbered list", "1. a\n2. b", "<ol>\n<li>a</li>\n<li>b</li>\n</ol>" },
  {
    "fenced code",
    "```sh\nls <dir>\n```",
    '<pre><code class="language-sh">ls &lt;dir&gt;</code></pre>',
  },
  {
    "table",
    "| A | B |\n| --- | :-: |\n| `x\\|y` | 2 |",
    '<table>\n<thead><tr><th>A</th><th style="text-align:center">B</th></tr></thead>\n<tbody>\n'
      .. '<tr><td><code>x|y</code></td><td style="text-align:center">2</td></tr>\n</tbody>\n</table>',
  },
  { "block quote", "> a\n> b", "<blockquote>\n<p>a\nb</p>\n</blockquote>" },
  {
    "alert",
    "> [!NOTE]\n> Careful.",
    '<div class="alert alert-note">\n<p class="alert-title">Note</p>\n<p>Careful.</p>\n</div>',
  },
  { "diagram", "```mermaid\nflowchart LR\n  A --> B\n```", "[diagram]" },
}

for _, case in ipairs(CASES) do
  T["markdown"][case[1]] = function()
    local doc = render(case[2])
    eq(doc.errors, {})
    eq(doc.html, case[3])
  end
end

T["markdown"]["an unclosed fence names the line it opens on"] = function()
  eq(render("text\n\n```lua\nlocal x\n").errors, { "t.md:3: code fence is never closed" })
end

T["markdown"]["a duplicate anchor names the second heading"] = function()
  eq(render("# A\n\ntext\n\n## A\n").errors, { "t.md:5: duplicate anchor #a (first on line 1)" })
end

T["markdown"]["a link the context rejects names its line"] = function()
  local doc = markdown.render("a\n\nb [x](gone.md)", {
    file = "t.md",
    resolve = function()
      return nil, "gone"
    end,
    mermaid = function() end,
  })
  eq(doc.errors, { "t.md:3: gone" })
end

T["build"] = MiniTest.new_set()

T["build"]["makes the landing page and a page for each file of docs/"] = function()
  local files = site({ ["README.md"] = "# Home\n", ["docs/a.md"] = "# A\n", ["docs/b.md"] = "# B\n" })
  local names = vim.tbl_keys(files)
  table.sort(names)
  eq(names, { "a.html", "b.html", "index.html", "style.css" })
  eq((files["a.html"] or ""):find("<title>A · mermaid-text.lua</title>", 1, true) ~= nil, true)
  eq((files["index.html"] or ""):find('<a href="b.html">B</a>', 1, true) ~= nil, true)
end

T["build"]["draws a mermaid block with the package"] = function()
  local files = site({ ["README.md"] = "# H\n\n```mermaid\nflowchart LR\n  A[Draft] --> B[Publish]\n```\n" })
  eq((files["index.html"] or ""):find("│ Draft ├", 1, true) ~= nil, true)
  eq((files["index.html"] or ""):find("Publish", 1, true) ~= nil, true)
end

T["build"]["links between pages and to their anchors"] = function()
  local files = site({
    ["README.md"] = "# H\n\n[a](docs/a.md#part) [top](#h) [x](https://example.com)\n",
    ["docs/a.md"] = "# A\n\n## Part\n\n[home](../README.md) [me](#part)\n",
  })
  eq((files["index.html"] or ""):find('<a href="a.html#part">a</a> <a href="#h">top</a>', 1, true) ~= nil, true)
  eq((files["a.html"] or ""):find('<a href="index.html">home</a>', 1, true) ~= nil, true)
end

T["build"]["links to a file that is not a page go to the repository"] = function()
  local files = site({ ["README.md"] = "# H\n\n[l](LICENSE)\n", ["LICENSE"] = "MIT" })
  eq((files["index.html"] or ""):find('<a href="' .. build.REPO .. '/blob/main/LICENSE">l</a>', 1, true) ~= nil, true)
end

T["build"]["fails on a link to a page that does not exist"] = function()
  local files, errors = site({ ["README.md"] = "# H\n\ntext\n\n[x](docs/gone.md)\n" })
  eq(files, {})
  eq(errors, { "README.md:5: link to docs/gone.md, which does not exist" })
end

T["build"]["fails on a link to an anchor that does not exist"] = function()
  local files, errors = site({
    ["README.md"] = "# H\n\n[x](docs/a.md#nope)\n\n[y](#also-no)\n",
    ["docs/a.md"] = "# A\n",
  })
  eq(files, {})
  eq(errors, {
    "README.md:3: link to #nope, which docs/a.md has no heading for",
    "README.md:5: link to #also-no, which README.md has no heading for",
  })
end

T["build"]["fails on a duplicate anchor"] = function()
  local files, errors = site({ ["README.md"] = "# H\n", ["docs/a.md"] = "# A\n\n## Same\n\n## Same\n" })
  eq(files, {})
  eq(errors, { "docs/a.md:5: duplicate anchor #same (first on line 3)" })
end

T["build"]["fails on an unclosed fence"] = function()
  local files, errors = site({ ["README.md"] = "# H\n\n```sh\nmise run site\n" })
  eq(files, {})
  eq(errors, { "README.md:3: code fence is never closed" })
end

T["build"]["fails on a diagram that cannot be drawn"] = function()
  local files, errors = site({ ["README.md"] = '# H\n\n```mermaid\npie title Pets\n  "Dogs" : 3\n```\n' })
  eq(files, {})
  eq(#errors, 1)
  eq((errors[1] or ""):find("^README.md:3: the diagram cannot be drawn") ~= nil, true)
end

T["site"] = MiniTest.new_set()

T["site"]["builds this repository, with the README's flowchart drawn as text"] = function()
  local files, errors = build.build(vim.fn.getcwd())
  files = files or {}
  eq(errors, nil)
  eq(files["design.html"] ~= nil, true)
  eq((files["index.html"] or ""):find("│ Write a draft ├──►", 1, true) ~= nil, true)
end

T["site"]["script writes nothing when the build fails"] = function()
  local root = vim.fn.tempname()
  vim.fn.mkdir(root .. "/docs", "p")
  vim.fn.writefile({ "# H", "", "```" }, root .. "/README.md")
  local out = vim.fn.tempname()
  local result = vim
    .system({ vim.v.progpath, "--clean", "-l", vim.fn.getcwd() .. "/scripts/site.lua", out, root }, {
      text = true,
    })
    :wait()
  local wrote = vim.uv.fs_stat(out) ~= nil
  vim.fn.delete(root, "rf")
  vim.fn.delete(out, "rf")
  eq(result.code, 1)
  eq(result.stderr:find("README.md:3: code fence is never closed", 1, true) ~= nil, true)
  eq(wrote, false)
end

return T
