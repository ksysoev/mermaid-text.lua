---@brief The parser of packet diagrams: the lines of a source to fields, each with its bits and its label. It follows
--- the grammar of Mermaid 13 (packages/diagram-packet/grammar/packet.ebnf of its repository).
---
--- Every line is a statement: a field, given by its first and last bit (`0-15: "label"`), by its only bit
--- (`16: "label"`) or by the number of its bits (`+16: "label"`), or the title. Each field starts right after the one
--- before it, the first one at bit 0. Styling, which Mermaid does not have here, is ignored as in the other types.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

---@class mermaid_text.packet.Field
---@field first integer its first bit
---@field last integer its last bit
---@field label string one line; may be empty

---@class mermaid_text.Packet
---@field fields mermaid_text.packet.Field[] in the order of their bits, without gaps; at least one
---@field title? string one line, not empty

---The bits of a field as they are written, in digits: `first`, with or without `last`, or `count`.
---@class mermaid_text.packet.Bits
---@field first? string
---@field last? string
---@field count? string

---The first words of the statements that style a diagram.
---@type table<string, boolean>
local STYLING =
  { classDef = true, class = true, style = true, linkStyle = true, click = true, link = true, links = true }

-- The most digits of a number that every Lua counts with exactly.
local MAX_DIGITS = 15

---`raw`, a text of the source, as one line to show.
---@param raw string
---@return string
local function shown(raw)
  -- As in Mermaid, only a text that is a markdown string as a whole is read as one.
  local markdown = raw:match("^`(.*)`$")
  local lines = {}
  for _, line in ipairs(Text.label_lines(markdown and Text.strip_markers(markdown) or raw) or {}) do
    if line ~= "" then
      lines[#lines + 1] = line
    end
  end
  return table.concat(lines, " ")
end

---The position after the classes (`:::name`) and icons (`::icon(name)`) at `pos` of `line`, and the white space there.
---@param line string
---@param pos integer
---@return integer
local function skip_decorations(line, pos)
  while true do
    pos = Text.skip_blanks(line, pos)
    local after = line:match("^:::[%w_%-]+()", pos) or line:match("^::icon%([^)]*%)()", pos)
    if not after then
      return pos
    end
    pos = after
  end
end

---Read `pattern` after the white space at `pos` of `line`.
---@param line string
---@param pos integer
---@param pattern string anchored
---@return string|nil token
---@return integer after the position after it; `pos` without one
local function take(line, pos, pattern)
  local start = Text.skip_blanks(line, pos)
  local token = line:match(pattern, start)
  return token, token and start + #token or pos
end

---Read the bits of a field and the colon after them.
---@param line string
---@param pos integer
---@return mermaid_text.packet.Bits|nil bits
---@return integer after the position after the colon and the white space there
local function read_bits(line, pos)
  ---@type mermaid_text.packet.Bits
  local bits = {}
  local plus, dash, colon
  plus, pos = take(line, pos, "^%+")
  if plus then
    bits.count, pos = take(line, pos, "^%d+")
  else
    bits.first, pos = take(line, pos, "^%d+")
    dash, pos = take(line, pos, "^%-")
    if dash then
      bits.last, pos = take(line, pos, "^%d+")
    end
  end
  colon, pos = take(line, pos, "^:")
  if not colon or not (bits.count or bits.first) or (dash and not bits.last) then
    return nil, pos
  end
  for _, digits in pairs(bits) do
    if digits:find("^0%d") then
      return nil, pos
    end
  end
  return bits, (Text.skip_blanks(line, pos))
end

---The first and the last bit of a field.
---@param bits mermaid_text.packet.Bits
---@param start integer the bit after the field before it
---@param measure mermaid_text.Measure
---@return integer|nil first
---@return integer|nil last
---@return mermaid_text.Error|nil err
local function resolve(bits, start, measure)
  for _, digits in pairs(bits) do
    if #digits > MAX_DIGITS then
      return nil, nil, errors.too_large(("too large to draw (%s bits)"):format(Text.clip(digits, measure)))
    end
  end
  if bits.count then
    local count = tonumber(bits.count) --[[@as integer]]
    if count == 0 then
      return nil, nil, errors.syntax("a field needs at least one bit")
    end
    return start, start + count - 1
  end
  local first = tonumber(bits.first) --[[@as integer]]
  local last = tonumber(bits.last or bits.first) --[[@as integer]]
  if last < first then
    return nil, nil, errors.syntax(("the field %d-%d ends before it starts"):format(first, last))
  elseif first ~= start then
    local problem = first > start and "leaves a gap before it" or "overlaps the one before it"
    return nil, nil, errors.syntax(("the field at bit %d %s: it must start at bit %d"):format(first, problem, start))
  end
  return first, last
end

---The position after the keyword in `text`, and after a `;` that ends it.
---@param text string the lines of the source, joined by "\n"
---@param measure mermaid_text.Measure
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_header(text, measure)
  local start = Text.skip_blanks(text, 1)
  if start > #text then
    return nil, errors.syntax("the diagram is empty")
  end
  local word, after = text:match("^([%w%-]*)()", start)
  if not Source.is_keyword(word, { "packet" }) then
    local _, breaks = text:sub(1, start):gsub("\n", "")
    return nil, errors.cannot_parse(Text.strip(text:match("^[^\n]*", start)), measure, breaks + 1)
  end
  return text:match("^[ \t\r]*;()", after) or after
end

---Read the source of a packet diagram.
---@param lines string[] as `read()` of lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@return mermaid_text.Packet|nil
---@return mermaid_text.Error|nil err
function M.parse(lines, measure)
  -- In one text, as a label may be on several lines.
  local text = table.concat(lines, "\n"):gsub("<%w[^<>]*>", function(tag)
    -- As in Mermaid, the attributes of an HTML tag have single quotes: double ones would end the label the tag is in.
    return (tag:gsub('="([^"]*)"', "='%1'"))
  end)
  local pos, err = read_header(text, measure)
  if not pos then
    return nil, err
  end
  local _, breaks = text:sub(1, pos - 1):gsub("\n", "")
  local lnum = breaks + 1
  ---@type mermaid_text.packet.Field[]
  local fields = {}
  ---@type string|nil
  local title
  -- The bit the next field starts at.
  local start = 0
  while pos <= #text do
    local line = text:match("^[^\n]*", pos)
    local from = Text.skip_blanks(line, 1)
    local word, word_end = line:match("^(%a+)()", from)
    if word and word_end <= #line and Text.skip_blanks(line, word_end) == word_end then
      word = nil
    end
    local after = pos + #line
    if word == "title" then
      local value = Text.strip(line:sub(word_end))
      title = shown(value:match('^"(`.*`)"$') or value)
    elseif skip_decorations(line, from) <= #line and not STYLING[word] then
      local bits, label_pos = read_bits(line, from)
      ---@type string|nil
      local label
      if bits then
        label, after = Text.read_quoted(text, pos + label_pos - 1)
      end
      local rest = text:match("^[^\n]*", after)
      if not bits or not label or skip_decorations(rest, 1) <= #rest then
        return nil, errors.cannot_parse(Text.strip(line), measure, lnum)
      end
      local first, last, bits_err = resolve(bits, start, measure)
      if not first or not last then
        return nil, bits_err and errors.at_line(bits_err, lnum)
      end
      fields[#fields + 1] = { first = first, last = last, label = shown(label) }
      start, after = last + 1, after + #rest
    end
    _, breaks = text:sub(pos, after):gsub("\n", "")
    pos, lnum = after + 1, lnum + breaks
  end
  if #fields == 0 then
    return nil, errors.syntax("the diagram has no fields")
  end
  return { fields = fields, title = title ~= "" and title or nil }
end

return M
