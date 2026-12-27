---@brief The parser of mindmaps: the lines of a source to a tree of nodes. It follows the grammar of Mermaid 13
--- (packages/diagram-mindmap/grammar/mindmap.ebnf of its repository).
---
--- A node has a line of its own, and its indentation, counted in characters, is its place in the tree: its parent is the
--- nearest node above it that is indented less. A node is a text (`Long history`), or a text in a shape with or without
--- an id before it (`id[text]`, `((text))`). The text of a shape may go on over several lines, so the parser reads the
--- source as one text, not line by line.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local M = {}

---`plain` is a text without a border.
---@alias mermaid_text.mindmap.Shape "plain"|"rect"|"round"|"circle"|"hexagon"

---@class mermaid_text.mindmap.Node
---@field label string[] its lines, at least one
---@field shape mermaid_text.mindmap.Shape
---@field depth integer 0 for the root
---@field parent? integer its index among the nodes; nil for the root

---A node comes after its parent, and after all that is below the siblings above it.
---@class mermaid_text.mindmap.Diagram
---@field nodes mermaid_text.mindmap.Node[] the root is the first

---@class mermaid_text.mindmap.Parser
---@field text string the source
---@field pos integer where the next character to read is
---@field lnum integer the line of that character
---@field measure mermaid_text.Measure
---@field nodes mermaid_text.mindmap.Node[]
---@field open { index: integer, indent: integer }[] the last node and those above it in the tree, the root first
local Parser = {}
Parser.__index = Parser

-- What opens a shape and what closes one, each in the order Mermaid looks for them. Any of the second closes any of
-- the first.
local OPENERS = { "-)", "(-", "))", ")", "((", "{{", "(", "[" }
local CLOSERS = { "))", ")", "]", "}}", "(-", "-)", "((", "(" }

-- The shapes by what opens them. A bang (`))`) and a cloud (`)`, or `(` that no `)` closes) are rounded boxes.
---@type table<string, mermaid_text.mindmap.Shape>
local SHAPES = {
  ["-)"] = "plain",
  ["(-"] = "plain",
  ["))"] = "round",
  [")"] = "round",
  ["(("] = "circle",
  ["{{"] = "hexagon",
  ["("] = "round",
  ["["] = "rect",
}

-- The first words of the properties a style sets (`stroke-width`).
-- stylua: ignore
local PROPERTIES = {
  "align", "animation", "background", "border", "box", "color", "cursor", "display", "fill", "filter", "font", "height",
  "letter", "line", "margin", "max", "min", "opacity", "outline", "overflow", "padding", "rx", "ry", "shadow", "stroke",
  "text", "transform", "transition", "visibility", "white", "width", "word",
}

-- White space of several bytes, which Lua's `%s` does not know: a no-break space, and the wide space of Chinese and
-- Japanese (U+3000).
local WIDE_BLANKS = { Text.NBSP, "\227\128\128" }

---The first of `marks` that is in `text` at `pos`.
---@param text string
---@param pos integer
---@param marks string[]
---@return string|nil
local function mark_at(text, pos, marks)
  for _, mark in ipairs(marks) do
    if text:sub(pos, pos + #mark - 1) == mark then
      return mark
    end
  end
end

---`text`, a markdown string, without the `*` and `_` around what is bold or italic. Those that surround nothing stay
---(`2 * 3`, `snake_case`), and so does one after a backslash, which goes.
---@param text string
---@return string
local function strip_markers(text)
  ---@type table<string, { last: integer, count: integer }[]> the runs that may open something, by their character
  local openers = { ["*"] = {}, ["_"] = {} }
  -- The pieces of the text between the characters that go, which are the keys of `removed`.
  ---@type table<integer, boolean>
  local removed = {}
  local pos = 1
  while true do
    local first = text:find("[\\*_]", pos)
    if not first then
      break
    end
    local char = text:sub(first, first)
    if char == "\\" then
      removed[first] = text:find("^[\\*_]", first + 1) and true or nil
      pos = first + 2
    else
      local last = first
      while text:sub(last + 1, last + 1) == char do
        last = last + 1
      end
      local opens = text:find("^%S", last + 1) ~= nil
      local closes = first > 1 and text:find("^%S", first - 1) ~= nil
      if char == "_" then
        -- Not inside a word.
        opens = opens and (first == 1 or not text:find("^[%w\128-\255]", first - 1))
        closes = closes and not text:find("^[%w\128-\255]", last + 1)
      end
      local stack, from = openers[char], first
      while closes and from <= last and #stack > 0 do
        local opener = stack[#stack]
        local count = math.min(opener.count, last - from + 1)
        for index = 0, count - 1 do
          removed[opener.last - index] = true
          removed[from + index] = true
        end
        opener.last, opener.count, from = opener.last - count, opener.count - count, from + count
        if opener.count == 0 then
          stack[#stack] = nil
        end
      end
      if opens and from <= last then
        stack[#stack + 1] = { last = last, count = last - from + 1 }
      end
      pos = last + 1
    end
  end
  local kept = {}
  for index = 1, #text do
    if not removed[index] then
      kept[#kept + 1] = text:sub(index, index)
    end
  end
  return table.concat(kept)
end

---The lines of a label, which breaks where its source does and at `<br>`.
---@param raw string
---@return string[] lines without the blank ones at its start and end; one blank line when all are
local function read_lines(raw)
  local lines = {}
  local last = 0
  for _, part in ipairs(util.split(raw, "\n")) do
    for _, line in ipairs(Text.label_lines(part) or { "" }) do
      if line ~= "" or last > 0 then
        lines[#lines + 1] = line
      end
      last = line ~= "" and #lines or last
    end
  end
  for index = #lines, last + 1, -1 do
    lines[index] = nil
  end
  return last > 0 and lines or { "" }
end

---What is left of the line from `pos` on.
---@param pos? integer default the next character
---@return string
function Parser:rest(pos)
  return self.text:match("^[^\n]*", pos or self.pos)
end

---Go on at `pos`, which is after the next character.
---@param pos integer
function Parser:move(pos)
  local _, breaks = self.text:sub(self.pos, pos - 1):gsub("\n", "")
  self.lnum = self.lnum + breaks
  self.pos = pos
end

---Go to the next character that is no white space, also on a line below.
---@return integer indent the characters of white space before it on its line, or since the last thing read there
function Parser:skip_blank()
  local indent = 0
  while true do
    local char = self.text:match("^%s", self.pos)
    if char then
      indent = char == "\n" and 0 or indent + 1
      self:move(self.pos + 1)
    else
      local blank = mark_at(self.text, self.pos, WIDE_BLANKS)
      if not blank then
        return indent
      end
      indent = indent + 1
      self:move(self.pos + #blank)
    end
  end
end

---Skip the icons and the class at the next character, and expect the end of the line after them.
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
function Parser:read_decorations()
  local text = self.text
  while true do
    local pos = text:match("^[^%S\n]*()", self.pos)
    local blank = mark_at(text, pos, WIDE_BLANKS)
    while blank do
      pos = text:match("^[^%S\n]*()", pos + #blank)
      blank = mark_at(text, pos, WIDE_BLANKS)
    end
    self:move(pos)
    if text:find("^:::", pos) then
      self:move(pos + #self:rest())
      return true
    elseif pos > #text or text:find("^\n", pos) then
      return true
    end
    local after_icon = text:match("^::[iI][cC][oO][nN]%([^)\n]*%)()", pos)
    if not after_icon then
      return nil, errors.cannot_parse(Text.trim(self:rest()), self.measure, self.lnum)
    end
    self:move(after_icon)
  end
end

---Read the text of a shape, up to what closes it.
---@param lnum integer the line of the node
---@return string|nil raw nil when it is empty
---@return boolean|nil markdown
---@return mermaid_text.Error|nil err
function Parser:read_text(lnum)
  local text, first = self.text, self.pos
  if text:sub(first, first) ~= '"' then
    local raw = not mark_at(text, first, CLOSERS) and text:match("^[^%)%]%(}]+", first) or ""
    self:move(first + #raw)
    return raw ~= "" and raw or nil, false
  end
  local markdown = text:sub(first + 1, first + 1) == "`"
  first = first + (markdown and 2 or 1)
  local last = text:find(markdown and '[`"]' or '"', first)
  local closer = markdown and '`"' or '"'
  if not last or text:sub(last, last + #closer - 1) ~= closer then
    local what = markdown and "a markdown string is not closed" or "a quoted text is not closed"
    return nil, nil, errors.at_line(errors.syntax(what), lnum)
  end
  self:move(last + #closer)
  self:skip_blank()
  return last > first and text:sub(first, last - 1) or nil, markdown
end

---Read the node at the next character.
---@return string[]|nil label
---@return mermaid_text.mindmap.Shape|nil shape
---@return mermaid_text.Error|nil err
function Parser:read_node()
  local rest, lnum = self:rest(), self.lnum
  local id = rest:sub(1, 2) ~= "-)" and rest:match("^[^%(%[%){}]+") or ""
  self:move(self.pos + #id)
  local opener = mark_at(self.text, self.pos, OPENERS)
  if not opener then
    if self:rest() ~= "" then
      return nil, nil, errors.cannot_parse(Text.trim(rest), self.measure, lnum)
    end
    return read_lines(id), "plain"
  end
  self:move(self.pos + #opener)
  local raw, markdown, err = self:read_text(lnum)
  if err then
    return nil, nil, err
  end
  local closer = mark_at(self.text, self.pos, CLOSERS)
  if self.pos > #self.text then
    return nil, nil, errors.at_line(errors.syntax("the shape of a node is not closed"), lnum)
  elseif not raw or not closer then
    return nil, nil, errors.cannot_parse(Text.trim(rest), self.measure, lnum)
  end
  self:move(self.pos + #closer)
  if markdown then
    local lines = read_lines(Text.keep_nbsp(strip_markers(raw)))
    return Text.wrap(lines, Text.NOTE_WIDTH, self.measure), SHAPES[opener]
  end
  return read_lines(raw), SHAPES[opener]
end

---Whether a line is styling. Mindmaps have no statements for it, and Mermaid reads such a line as the text of a node. So
---only what has the whole form of one is styling, and `style guide` is a node. What may as well be a text, such as
---`click the button`, is styling only where no node may be.
---@param line string
---@param outside boolean whether no node may be here: the line is not below the root
---@return boolean
local function is_styling(line, outside)
  local word, after = line:match("^(%a+)%s+[%w_,%-]+%s+()")
  if word == "classDef" or word == "style" or word == "linkStyle" then
    local property = line:match("^([%a%-]+)%s*:%s*%S", after)
    return property ~= nil and util.contains(PROPERTIES, property:match("^%a+"))
  elseif word == "click" then
    -- A link has a `/`, a `#` or a `:` in it, and only a tooltip (`"text"`) or a target (`_blank`) after it.
    local after_link = line:match('^"[^"%s/#:]*[/#:][^"%s]*"%s*()', after)
    return line:find('^href%s+"', after) ~= nil
      or after_link ~= nil and (after_link > #line or line:find('^[";_]', after_link) ~= nil)
      or line:find("^call%s+[%w_]+%(", after) ~= nil
      or outside
  end
  return outside and word == "class" and Text.trim(line):find("^[%w_,%-]+%s*;?$", after) ~= nil
end

---Add a node below the nearest one that is indented less.
---@param label string[]
---@param shape mermaid_text.mindmap.Shape
---@param indent integer
---@return boolean ok whether there is one, or the node is the first
function Parser:add(label, shape, indent)
  local open = self.open
  while #open > 0 and open[#open].indent >= indent do
    open[#open] = nil
  end
  local parent = open[#open]
  if not parent and #self.nodes > 0 then
    return false
  end
  self.nodes[#self.nodes + 1] = { label = label, shape = shape, depth = #open, parent = parent and parent.index }
  open[#open + 1] = { index = #self.nodes, indent = indent }
  return true
end

---Read a line, or the lines of a node.
---@param indent integer
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
function Parser:read_statement(indent)
  local line, lnum = self:rest(), self.lnum
  if line:find("^:::") or line:find("^::[iI][cC][oO][nN]%(") then
    if #self.nodes == 0 then
      return nil, errors.at_line(errors.syntax("an icon or a class without a node before it"), lnum)
    end
    return self:read_decorations()
  elseif is_styling(line, #self.nodes > 0 and indent <= self.open[1].indent) then
    self:move(self.pos + #line)
    return true
  end
  local label, shape, err = self:read_node()
  if not label or not shape then
    return nil, err
  end
  if not self:add(label, shape, indent) then
    local text = Text.clip(table.concat(label, " "), self.measure)
    return nil, errors.at_line(errors.syntax(('"%s" is a second root'):format(text)), lnum)
  end
  return self:read_decorations()
end

---Read the source of a mindmap.
---@param lines string[] as `read()` of lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@return mermaid_text.mindmap.Diagram|nil
---@return mermaid_text.Error|nil err
function M.parse(lines, measure)
  -- As in Mermaid, the attributes of an HTML tag have single quotes: double ones would end the text the tag is in.
  local text = table.concat(lines, "\n"):gsub("<%w[^<>]*>", function(tag)
    return (tag:gsub('="([^"]*)"', "='%1'"))
  end)
  local parser = setmetatable({ text = text, pos = 1, lnum = 1, measure = measure, nodes = {}, open = {} }, Parser)
  parser:skip_blank()
  -- The keyword. The root may be on its line.
  parser:move(text:match("^[^%s;]+;?()", parser.pos) or parser.pos)
  while true do
    local indent = parser:skip_blank()
    if parser.pos > #text then
      break
    end
    local ok, err = parser:read_statement(indent)
    if not ok then
      return nil, err
    end
  end
  if #parser.nodes == 0 then
    return nil, errors.syntax("the diagram has no nodes")
  end
  return { nodes = parser.nodes }
end

return M
