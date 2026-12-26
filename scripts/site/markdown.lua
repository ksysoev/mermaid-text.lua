-- The small Markdown dialect of README.md and docs/*.md, as HTML: ATX headings, paragraphs, bullet and
-- numbered lists (nested), tables, fenced code, block quotes (GitHub alerts too), and inline code,
-- links, strong and emphasis. Anything else is shown as the text it is. Used by scripts/site/build.lua.
--
-- `render()` never raises on a document: what is wrong in it (a fence never closed, a duplicate anchor,
-- a link or a diagram the context rejects) comes back as errors with the line.

local M = {}

---@class site.Context
---@field file string the document's path, for the errors
---@field resolve fun(target: string, line: integer): string|nil, string|nil the href of a link, or nil and why not
---@field mermaid fun(source: string): string|nil, string|nil the HTML of a diagram, or nil and why not

---@class site.Heading
---@field level integer
---@field text string
---@field id string
---@field line integer

---@class site.State
---@field ctx site.Context
---@field errors string[]
---@field headings site.Heading[]
---@field ids table<string, integer> anchor -> the line of its heading

local ALERTS = { NOTE = "Note", TIP = "Tip", IMPORTANT = "Important", WARNING = "Warning", CAUTION = "Caution" }

---@param s string
---@return string
local function escape(s)
  return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;"))
end
M.escape = escape

---@param state site.State
---@param line integer
---@param msg string
local function fail(state, line, msg)
  table.insert(state.errors, ("%s:%d: %s"):format(state.ctx.file, line, msg))
end

---The text of inline Markdown, without its marks: what a heading's anchor and a page's title are made of.
---@param s string
---@return string
local function plain(s)
  s = s:gsub("`([^`]*)`", "%1"):gsub("%[([^%]]*)%]%([^)]*%)", "%1"):gsub("%*%*([^*]+)%*%*", "%1")
  s = s:gsub("%*([^*]+)%*", "%1")
  return s
end

---The anchor GitHub gives a heading: lower case, spaces as hyphens, punctuation dropped.
---@param text string
---@return string
local function slug(text)
  local s = plain(text):lower():gsub("[^%w%s_%-\128-\255]", ""):gsub("%s", "-")
  return s
end

---Inline Markdown as HTML.
---@param s string
---@param state site.State
---@param line integer the line the text starts on
---@return string
local function inline(s, state, line)
  local held = {}
  local function hold(html)
    table.insert(held, html)
    return "\1" .. #held .. "\1"
  end
  s = s:gsub("(`+)(.-[^`])%1", function(_, code)
    return hold("<code>" .. escape((code:gsub("^ (.* )$", "%1"))) .. "</code>")
  end)
  s = escape(s):gsub("\\([\\`*_%[%]()#|])", function(c)
    return hold(c)
  end)
  -- Links, with their text taken as inline Markdown itself. A link's line is the one its `[` is on.
  local out, pos = {}, 1
  while true do
    local from, to, label, target = s:find("%[([^%]]+)%]%(([^)%s]+)%)", pos)
    if not from then
      break
    end
    table.insert(out, s:sub(pos, from - 1))
    local at = line + select(2, s:sub(1, from):gsub("\n", ""))
    local href, why = state.ctx.resolve((target:gsub("&amp;", "&")), at)
    if href then
      table.insert(out, hold('<a href="' .. escape(href) .. '">') .. label .. hold("</a>"))
    else
      fail(state, at, why or ("bad link " .. target))
      table.insert(out, label)
    end
    pos = to + 1
  end
  table.insert(out, s:sub(pos))
  s = table.concat(out)
  s = s:gsub("%*%*([^*\n]+)%*%*", "<strong>%1</strong>")
  s = s:gsub("%*([^*\n]+)%*", "<em>%1</em>")
  s = s:gsub("%f[%w_]_([^_\n]+)_%f[^%w_]", "<em>%1</em>")
  for _ = 1, 2 do
    s = s:gsub("\1(%d+)\1", function(n)
      return held[tonumber(n)]
    end)
  end
  return s
end

---@param s string
---@return boolean
local function blank(s)
  return s:match("^%s*$") ~= nil
end

---@param s string
---@return string|nil marker "-", "1." and so on
---@return integer|nil width the columns the marker and its space take, with the indent
local function list_marker(s)
  local indent, marker, space = s:match("^( *)([-*+])( +)%S")
  if not marker then
    indent, marker, space = s:match("^( *)(%d+[.)])( +)%S")
  end
  if not marker then
    return nil, nil
  end
  return marker, #indent + #marker + #space
end

---@param s string
---@return boolean
local function table_row(s)
  return s:match("^%s*|.*|%s*$") ~= nil
end

---@param s string
---@return boolean
local function table_rule(s)
  return table_row(s) and s:match("^[%s|:%-]+$") ~= nil and s:find("%-") ~= nil
end

---Whether a line can only start a block, so it ends a paragraph.
---@param lines string[]
---@param i integer
---@return boolean
local function starts_block(lines, i)
  local s = lines[i]
  return s:match("^ *#+%s") ~= nil
    or s:match("^ *```") ~= nil
    or s:match("^ *>") ~= nil
    or list_marker(s) ~= nil
    or (table_row(s) and lines[i + 1] ~= nil and table_rule(lines[i + 1]))
end

---@param row string
---@return string[]
local function split_cells(row)
  row = row:gsub("^%s*|", ""):gsub("|%s*$", "")
  local cells, cell, code = {}, {}, false
  local i = 1
  while i <= #row do
    local c = row:sub(i, i)
    if c == "\\" and row:sub(i + 1, i + 1) == "|" then
      table.insert(cell, "|")
      i = i + 1
    elseif c == "`" then
      code = not code
      table.insert(cell, c)
    elseif c == "|" and not code then
      table.insert(cells, vim.trim(table.concat(cell)))
      cell = {}
    else
      table.insert(cell, c)
    end
    i = i + 1
  end
  table.insert(cells, vim.trim(table.concat(cell)))
  return cells
end

---@param rule string
---@param n integer
---@return string[] aligns "left", "center", "right" or ""
local function aligns(rule, n)
  local out = {}
  for i, cell in ipairs(split_cells(rule)) do
    local left, right = cell:match("^:") ~= nil, cell:match(":$") ~= nil
    out[i] = (left and right and "center") or (right and "right") or (left and "left") or ""
  end
  for i = #out + 1, n do
    out[i] = ""
  end
  return out
end

local render_blocks

---@param lines string[]
---@param i integer the line of the opening fence
---@param first integer the document's line of lines[1]
---@param state site.State
---@return string html
---@return integer next the index after the fence
local function fence(lines, i, first, state)
  local ticks, info = lines[i]:match("^ *(```+)%s*(%S*)")
  local body = {}
  local j = i + 1
  while j <= #lines do
    local close = lines[j]:match("^ *(```+)%s*$")
    if close and #close >= #ticks then
      break
    end
    table.insert(body, lines[j])
    j = j + 1
  end
  if j > #lines then
    fail(state, first + i - 1, "code fence is never closed")
    return "", j
  end
  local source = table.concat(body, "\n")
  if info == "mermaid" then
    local html, why = state.ctx.mermaid(source)
    if not html then
      fail(state, first + i - 1, why or "the diagram cannot be drawn")
      return "", j + 1
    end
    return html, j + 1
  end
  local class = info ~= "" and (' class="language-' .. escape(info) .. '"') or ""
  return ("<pre><code%s>%s</code></pre>"):format(class, escape(source)), j + 1
end

---@param lines string[]
---@param i integer
---@param first integer
---@param state site.State
---@return string html
---@return integer next
local function table_block(lines, i, first, state)
  local head = split_cells(lines[i])
  local align = aligns(lines[i + 1], #head)
  local function row(cells, tag)
    local out = {}
    for c = 1, #head do
      local style = align[c] ~= "" and (' style="text-align:' .. align[c] .. '"') or ""
      out[c] = ("<%s%s>%s</%s>"):format(tag, style, inline(cells[c] or "", state, first + i - 1), tag)
    end
    return "<tr>" .. table.concat(out) .. "</tr>"
  end
  local html = { "<table>", "<thead>" .. row(head, "th") .. "</thead>", "<tbody>" }
  local j = i + 2
  while j <= #lines and table_row(lines[j]) do
    table.insert(html, row(split_cells(lines[j]), "td"))
    j = j + 1
  end
  table.insert(html, "</tbody>")
  table.insert(html, "</table>")
  return table.concat(html, "\n"), j
end

---@param lines string[]
---@param i integer
---@param first integer
---@param state site.State
---@return string html
---@return integer next
local function quote(lines, i, first, state)
  local body = {}
  local j = i
  while j <= #lines and lines[j]:match("^ *>") do
    table.insert(body, (lines[j]:gsub("^ *> ?", "")))
    j = j + 1
  end
  local kind = body[1]:match("^%[!(%u+)%]%s*$")
  local start = first + i - 1
  if kind and ALERTS[kind] then
    table.remove(body, 1)
    start = start + 1
    local html = render_blocks(body, start, state)
    return ('<div class="alert alert-%s">\n<p class="alert-title">%s</p>\n%s\n</div>'):format(
      kind:lower(),
      ALERTS[kind],
      html
    ),
      j
  end
  return "<blockquote>\n" .. render_blocks(body, start, state) .. "\n</blockquote>", j
end

---@param lines string[]
---@param i integer
---@param first integer
---@param state site.State
---@return string html
---@return integer next
local function list(lines, i, first, state)
  local ordered = lines[i]:match("^ *%d") ~= nil
  local base = #lines[i]:match("^ *")
  local items = {}
  local j = i
  while j <= #lines do
    local marker, width = list_marker(lines[j])
    if not marker or #lines[j]:match("^ *") ~= base or (lines[j]:match("^ *%d") ~= nil) ~= ordered then
      break
    end
    local body = { lines[j]:sub(width + 1) }
    local start = first + j - 1
    j = j + 1
    while j <= #lines do
      local s = lines[j]
      if blank(s) then
        -- A blank line stays in the item only when an indented line follows.
        local k = j
        while k <= #lines and blank(lines[k]) do
          k = k + 1
        end
        if k > #lines or #lines[k]:match("^ *") < width then
          break
        end
        for _ = j, k - 1 do
          table.insert(body, "")
        end
        j = k
      elseif #s:match("^ *") >= width then
        table.insert(body, s:sub(width + 1))
        j = j + 1
      elseif not starts_block(lines, j) then
        table.insert(body, (s:gsub("^%s+", "")))
        j = j + 1
      else
        break
      end
    end
    local html = render_blocks(body, start, state)
    -- A tight item is its text, not a paragraph.
    html = html:gsub("^<p>(.-)</p>", "%1", 1)
    table.insert(items, "<li>" .. html .. "</li>")
  end
  local tag = ordered and "ol" or "ul"
  return ("<%s>\n%s\n</%s>"):format(tag, table.concat(items, "\n"), tag), j
end

---@param lines string[]
---@param i integer
---@param first integer
---@param state site.State
---@return string html
---@return integer next
local function heading(lines, i, first, state)
  local marks, text = lines[i]:match("^ *(#+)%s+(.-)%s*$")
  text = text:gsub("%s+#+$", "")
  local level = math.min(#marks, 6)
  local line = first + i - 1
  local id = slug(text)
  if state.ids[id] then
    fail(state, line, ("duplicate anchor #%s (first on line %d)"):format(id, state.ids[id]))
  else
    state.ids[id] = line
  end
  table.insert(state.headings, { level = level, text = plain(text), id = id, line = line })
  return ('<h%d id="%s">%s</h%d>'):format(level, escape(id), inline(text, state, line), level), i + 1
end

---@param lines string[]
---@param i integer
---@param first integer
---@param state site.State
---@return string html
---@return integer next
local function paragraph(lines, i, first, state)
  local body = {}
  local j = i
  while j <= #lines and not blank(lines[j]) and (j == i or not starts_block(lines, j)) do
    table.insert(body, (lines[j]:gsub("^%s+", ""):gsub("%s+$", "")))
    j = j + 1
  end
  return "<p>" .. inline(table.concat(body, "\n"), state, first + i - 1) .. "</p>", j
end

---@param lines string[]
---@param first integer the document's line of lines[1]
---@param state site.State
---@return string
function render_blocks(lines, first, state)
  local out = {}
  local i = 1
  while i <= #lines do
    local s = lines[i]
    local html
    if blank(s) then
      i = i + 1
    elseif s:match("^ *```") then
      html, i = fence(lines, i, first, state)
    elseif s:match("^ *#+%s") then
      html, i = heading(lines, i, first, state)
    elseif table_row(s) and lines[i + 1] and table_rule(lines[i + 1]) then
      html, i = table_block(lines, i, first, state)
    elseif s:match("^ *>") then
      html, i = quote(lines, i, first, state)
    elseif list_marker(s) then
      html, i = list(lines, i, first, state)
    else
      html, i = paragraph(lines, i, first, state)
    end
    if html and html ~= "" then
      table.insert(out, html)
    end
  end
  return table.concat(out, "\n")
end

---@class site.Document
---@field html string
---@field headings site.Heading[]
---@field ids table<string, integer>
---@field errors string[] "file:line: message"

---@param text string
---@param ctx site.Context
---@return site.Document
function M.render(text, ctx)
  ---@type site.State
  local state = { ctx = ctx, errors = {}, headings = {}, ids = {} }
  local html = render_blocks(vim.split(text, "\n", { plain = true }), 1, state)
  return { html = html, headings = state.headings, ids = state.ids, errors = state.errors }
end

return M
