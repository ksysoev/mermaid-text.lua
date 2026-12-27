-- The documentation site, as files in memory: README.md is the landing page (index.html) and each
-- docs/*.md a page of its own (docs/design.md is design.html), with a navigation between them. The
-- build either gives every file or only the errors, so a failure writes nothing. scripts/site.lua
-- writes the files.

local markdown = require("scripts.site.markdown")

local M = {}

M.REPO = "https://github.com/ksysoev/mermaid-text.lua"
M.NAME = "mermaid-text.lua"

---@param path string
---@return string|nil
local function read(path)
  local file = io.open(path, "rb")
  if not file then
    return nil
  end
  local text = file:read("*a")
  file:close()
  return text
end

---Where a link of a page points, as a path from the repository root, without `.` and `..` parts.
---@param dir string the folder of the page's source, "" for the root
---@param target string
---@return string
local function join(dir, target)
  local parts = {}
  for part in (dir .. "/" .. target):gmatch("[^/]+") do
    if part == ".." then
      table.remove(parts)
    elseif part ~= "." then
      table.insert(parts, part)
    end
  end
  return table.concat(parts, "/")
end

---@class site.Page
---@field src string path of the Markdown, from the root
---@field out string file name of the page
---@field title string
---@field html string
---@field ids table<string, integer>

---The pages, in the order of the navigation: the landing page, then docs/*.md by name.
---@param root string
---@return { src: string, out: string }[]
local function sources(root)
  local pages = { { src = "README.md", out = "index.html" } }
  local names = {}
  for name, kind in vim.fs.dir(root .. "/docs") do
    if kind == "file" and name:match("%.md$") then
      table.insert(names, name)
    end
  end
  table.sort(names)
  for _, name in ipairs(names) do
    table.insert(pages, { src = "docs/" .. name, out = name:gsub("%.md$", ".html") })
  end
  return pages
end

---@param page site.Page
---@param pages site.Page[]
---@return string
local function layout(page, pages)
  local nav = {}
  for _, p in ipairs(pages) do
    local label = p.out == "index.html" and "Home" or p.title
    local current = p == page and ' aria-current="page"' or ""
    table.insert(nav, ('<a href="%s"%s>%s</a>'):format(p.out, current, markdown.escape(label)))
  end
  local title = page.out == "index.html" and M.NAME or (page.title .. " · " .. M.NAME)
  return table.concat({
    "<!DOCTYPE html>",
    '<html lang="en">',
    "<head>",
    '<meta charset="utf-8">',
    '<meta name="viewport" content="width=device-width, initial-scale=1">',
    "<title>" .. markdown.escape(title) .. "</title>",
    '<link rel="stylesheet" href="style.css">',
    "</head>",
    "<body>",
    '<header><nav><a class="brand" href="index.html">'
      .. M.NAME
      .. "</a>"
      .. table.concat(nav, "")
      .. ('<a href="%s">GitHub</a>'):format(M.REPO)
      .. "</nav></header>",
    "<main>",
    page.html,
    "</main>",
    "</body>",
    "</html>",
    "",
  }, "\n")
end

---The HTML of a diagram: its drawing, with its source folded under it.
---@param source string
---@return string|nil
---@return string|nil err
local function draw(source)
  local diagram, err = require("mermaid_text").render(source)
  if not diagram then
    return nil, "the diagram cannot be drawn: " .. (err and err.message or "unknown reason")
  end
  return (
    '<figure class="diagram"><pre class="drawing">%s</pre>\n<details><summary>Mermaid source</summary>'
    .. "<pre><code>%s</code></pre></details></figure>"
  ):format(markdown.escape(table.concat(diagram.lines, "\n")), markdown.escape(source))
end

---Build the site of the repository at `root`.
---@param root string
---@return table<string, string>|nil files file name -> content
---@return string[]|nil errors "file:line: message"
function M.build(root)
  local errors = {}
  local list = sources(root)
  local by_src = {}
  for _, p in ipairs(list) do
    by_src[p.src] = p
  end

  ---@type site.Page[]
  local pages = {}
  ---@type { src: string, line: integer, dest: string, anchor: string }[]
  local anchors = {}
  ---@type table<string, site.Page>
  local rendered = {}

  for _, entry in ipairs(list) do
    local text = read(root .. "/" .. entry.src)
    if not text then
      table.insert(errors, entry.src .. ":1: cannot read the file")
    else
      local dir = entry.src:match("^(.*)/[^/]*$") or ""
      local page = { src = entry.src, out = entry.out, title = M.NAME, html = "", ids = {} }
      local doc = markdown.render(text, {
        file = entry.src,
        mermaid = draw,
        resolve = function(target, line)
          if target:match("^%a[%w+.-]*:") then
            return target
          end
          local path, anchor = target:match("^([^#]*)#?(.*)$")
          local dest = entry
          if path ~= "" then
            local full = join(dir, path)
            dest = by_src[full]
            if not dest then
              if not vim.uv.fs_stat(root .. "/" .. full) then
                return nil, ("link to %s, which does not exist"):format(full)
              end
              return M.REPO .. (vim.fn.isdirectory(root .. "/" .. full) == 1 and "/tree/main/" or "/blob/main/") .. full
            end
          end
          if anchor ~= "" then
            table.insert(anchors, { src = entry.src, line = line, dest = dest.src, anchor = anchor })
          end
          return (dest == entry and "" or dest.out) .. (anchor ~= "" and "#" .. anchor or "")
        end,
      })
      vim.list_extend(errors, doc.errors)
      page.html = doc.html
      page.ids = doc.ids
      for _, h in ipairs(doc.headings) do
        if h.level == 1 then
          page.title = h.text
          break
        end
      end
      table.insert(pages, page)
      rendered[page.src] = page
    end
  end

  for _, link in ipairs(anchors) do
    local dest = rendered[link.dest]
    if dest and not dest.ids[link.anchor] then
      table.insert(
        errors,
        ("%s:%d: link to #%s, which %s has no heading for"):format(link.src, link.line, link.anchor, link.dest)
      )
    end
  end

  if #errors > 0 then
    return nil, errors
  end

  local files = { ["style.css"] = read(root .. "/scripts/site/style.css") or "" }
  for _, page in ipairs(pages) do
    files[page.out] = layout(page, pages)
  end
  return files
end

return M
