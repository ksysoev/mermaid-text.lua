---@brief The parser of treemaps: the lines of a source to a tree of sections and leaves. It follows the grammar of
--- Mermaid 13 (packages/diagram-treemap/grammar/treemap.ebnf of its repository).
---
--- A row is a name in quotes, and for a leaf the value after it. As in Mermaid, the end of a line ends nothing: two rows
--- may be on one line, and one on several. The white space right before the name is the indentation of a row, which is in
--- the nearest section above it that is indented less. A leaf holds nothing.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

---A section or a leaf.
---@class mermaid_text.treemap.Node
---@field name string one line; may be empty
---@field value? number of a leaf: 0 or more, not infinite; nil for a section
---@field digits? string the value of a leaf as it is written
---@field children mermaid_text.treemap.Node[] in the order of the source; empty for a leaf

---@class mermaid_text.Treemap
---@field nodes mermaid_text.treemap.Node[] those in no section
---@field count integer how many sections and leaves there are, all levels together
---@field title? string one line, not empty

---What is being read.
---@class mermaid_text.treemap.Reader
---@field text string the lines of the source, joined by "\n"
---@field pos integer
---@field lnum integer the line of `pos`
---@field measure mermaid_text.Measure
local Reader = {}
Reader.__index = Reader

---Go on at `pos`, which is not before the current position.
---@param pos integer
function Reader:move(pos)
  local _, breaks = self.text:sub(self.pos, pos - 1):gsub("\n", "")
  self.pos, self.lnum = pos, self.lnum + breaks
end

---Go on after the white space here, the ends of lines included.
function Reader:skip_space()
  local pos = Text.skip_blanks(self.text, self.pos)
  while self.text:sub(pos, pos) == "\n" do
    pos = Text.skip_blanks(self.text, pos + 1)
  end
  self:move(pos)
end

---The error of a text that is no treemap, quoted from the current position to the end of the line.
---@return mermaid_text.Error
function Reader:cannot_parse()
  local rest = self.text:match("^[^\n]*", self.pos)
  return errors.cannot_parse(rest ~= "" and Text.strip(rest) or "the end of the line", self.measure, self.lnum)
end

---The indentation of what is at the current position: the characters of the white space right before it on its line.
---@return integer
function Reader:indent()
  local count, pos = 0, self.pos - 1
  while true do
    if self.text:find("^[^%S\n]", pos) and pos > 0 then
      pos = pos - 1
    elseif pos > 2 and self.text:sub(pos - 2, pos) == Text.WIDE_SPACE then
      pos = pos - 3
    elseif pos > 1 and self.text:sub(pos - 1, pos) == Text.NBSP then
      pos = pos - 2
    else
      return count
    end
    count = count + 1
  end
end

---Read the value of a leaf.
---@return number|nil
---@return string digits as they are written
---@return mermaid_text.Error|nil err
function Reader:value()
  local digits = self.text:match("^%-?[%d_%.,]+", self.pos)
  if not digits then
    return nil, "", self:cannot_parse()
  end
  local plain = digits:gsub(",", "")
  local quoted = Text.clip(digits, self.measure)
  if digits:sub(1, 1) == "-" then
    local message = "the value of a leaf must not be negative, as %s is"
    return nil, "", errors.at_line(errors.syntax(message:format(quoted)), self.lnum)
  elseif not plain:find("^%d+%.?%d*$") and not plain:find("^%.%d+$") then
    local message = "the value of a leaf must be a number, not %s"
    return nil, "", errors.at_line(errors.syntax(message:format(quoted)), self.lnum)
  end
  local value = tonumber(plain) --[[@as number]]
  if value == math.huge then
    local message = "too large to draw (a value of %s)"
    return nil, "", errors.at_line(errors.too_large(message:format(quoted)), self.lnum)
  end
  self:move(self.pos + #digits)
  return value, (digits:gsub("^,+", ""):gsub(",+$", ""))
end

---Read a section or a leaf.
---@return mermaid_text.treemap.Node|nil
---@return mermaid_text.Error|nil err
function Reader:node()
  local name, after = self.text:match('^"([^"]*)"()', self.pos)
  if not name then
    name, after = self.text:match("^'([^']*)'()", self.pos)
  end
  if not name then
    return nil, self:cannot_parse()
  end
  ---@type mermaid_text.treemap.Node
  local node = { name = Text.quoted_line(name), children = {} }
  self:move(after)
  -- Past the ends of lines only for a value.
  local pos, lnum = self.pos, self.lnum
  self:skip_space()
  local is_leaf = self.text:find("^,", self.pos)
    or (self.text:find("^:", self.pos) and self.text:sub(self.pos, self.pos + 1) ~= "::")
  if not is_leaf then
    self.pos, self.lnum = pos, lnum
    return node
  end
  self:move(self.pos + 1)
  self:skip_space()
  local value, digits, err = self:value()
  if not value then
    return nil, err
  end
  node.value, node.digits = value, digits
  return node
end

---Read the title or the styling at the current position, when one is there.
---@return boolean found
---@return string|nil title
function Reader:statement()
  local word = self.text:match("^%a+", self.pos)
  if word ~= "title" and not Text.STYLING_WORDS[word] then
    return false
  end
  local line = self.text:match("^[^\n]*", self.pos)
  if #line > #word and Text.skip_blanks(line, #word + 1) == #word + 1 then
    return false
  elseif word == "title" then
    self:move(self.pos + #line)
    local title = Text.strip(line:sub(#word + 1))
    return true, Text.quoted_line(title:match('^"(`.*`)"$') or title)
  end
  -- As in Mermaid, a row may come after the `;` of a `classDef`.
  self:move(self.pos + #(word == "classDef" and line:match("^[^;]*;") or line))
  return true
end

---Go on after the keyword.
---@return mermaid_text.Error|nil err
function Reader:header()
  self:skip_space()
  local word = self.text:match("^[%w%-]*", self.pos)
  if self.pos > #self.text then
    return errors.syntax("the diagram is empty")
  elseif not Source.is_keyword(word, { "treemap" }) then
    return self:cannot_parse()
  end
  self:move(self.pos + #word)
end

---Read the source of a treemap.
---@param lines string[] as `read()` of lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@return mermaid_text.Treemap|nil
---@return mermaid_text.Error|nil err
function M.parse(lines, measure)
  -- In one text, as a row may be on several lines.
  local text = Text.quote_attributes(table.concat(lines, "\n"))
  local reader = setmetatable({ text = text, pos = 1, lnum = 1, measure = measure }, Reader)
  local header_err = reader:header()
  if header_err then
    return nil, header_err
  end
  ---@type mermaid_text.Treemap
  local map = { nodes = {}, count = 0 }
  -- The sections that the next row may be in, from the outermost one.
  ---@type { indent: integer, node: mermaid_text.treemap.Node }[]
  local open = {}
  local has_value = false
  while true do
    -- Also classes and icons, which draw nothing.
    local after
    repeat
      after = reader.pos
      reader:skip_space()
      reader:move((Text.skip_decorations(text, reader.pos)))
    until reader.pos == after
    if reader.pos > #text then
      break
    end
    local found, title = reader:statement()
    if title then
      map.title = title ~= "" and title or nil
    elseif not found then
      local indent = reader:indent()
      local node, err = reader:node()
      if not node then
        return nil, err
      end
      while #open > 0 and open[#open].indent >= indent do
        open[#open] = nil
      end
      table.insert(#open > 0 and open[#open].node.children or map.nodes, node)
      map.count = map.count + 1
      if not node.value then
        open[#open + 1] = { indent = indent, node = node }
      end
      has_value = has_value or (node.value or 0) > 0
    end
  end
  if not has_value then
    return nil, errors.syntax("the diagram has no leaf with a value of more than 0")
  end
  return map
end

return M
