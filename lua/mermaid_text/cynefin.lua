---@brief The parser of cynefin diagrams: the lines of a source to the items of the five domains and the transitions between
--- them. It follows the grammar of Mermaid 13 (packages/diagram-cynefin/grammar/cynefin.ebnf of its repository).
---
--- A domain is its name and its items, texts in quotes on the same line or the lines below. A transition
--- (`complex --> clear : "label"`) and the title go to the end of their line, and no item may follow them. Styling, which
--- Mermaid does not have here, is ignored as in the other types.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

---@alias mermaid_text.cynefin.Domain "complex"|"complicated"|"clear"|"chaotic"|"confusion"

---@class mermaid_text.cynefin.Transition
---@field from mermaid_text.cynefin.Domain
---@field to mermaid_text.cynefin.Domain not the same one
---@field label? string[] its lines

---@class mermaid_text.Cynefin
---@field items table<mermaid_text.cynefin.Domain, string[][]> the lines of each item, of every domain; at least one line each
---@field transitions mermaid_text.cynefin.Transition[]
---@field title? string one line, not empty

---@type mermaid_text.cynefin.Domain[]
local DOMAINS = { "complex", "complicated", "clear", "chaotic", "confusion" }

---The error for what is at `pos` of `text`, which quotes its line.
---@param text string the lines of the source, joined by "\n"
---@param pos integer
---@param measure mermaid_text.Measure
---@return mermaid_text.Error
local function cannot_parse(text, pos, measure)
  local before = text:sub(1, pos - 1)
  local _, breaks = before:gsub("\n", "")
  local line = text:match("^[^\n]*", before:match("^.*\n()") or 1)
  return errors.cannot_parse(Text.strip(line), measure, breaks + 1)
end

---The position after the white space, classes and icons at `pos`, but not after the end of the line.
---@param text string
---@param pos integer
---@return integer
local function skip_in_line(text, pos)
  local after = Text.skip_decorations(text, pos)
  local newline = text:sub(pos, after - 1):find("\n", 1, true)
  return newline and pos + newline - 1 or after
end

---The domain whose name is at `pos`. As in Mermaid, anything may follow the name.
---@param text string
---@param pos integer
---@return mermaid_text.cynefin.Domain|nil
---@return integer after the position after the name; `pos` without one
local function read_domain(text, pos)
  for _, domain in ipairs(DOMAINS) do
    if text:sub(pos, pos + #domain - 1) == domain then
      return domain, pos + #domain
    end
  end
  return nil, pos
end

---Read the rest of a transition, up to the end of its line.
---@param text string
---@param pos integer after the arrow
---@param from mermaid_text.cynefin.Domain
---@return mermaid_text.cynefin.Transition|nil
---@return integer after the end of the line, or where the mistake is
local function read_transition(text, pos, from)
  local to
  to, pos = read_domain(text, skip_in_line(text, pos))
  if not to then
    return nil, pos
  end
  ---@type string[]|nil
  local label
  pos = skip_in_line(text, pos)
  if text:sub(pos, pos) == ":" then
    local quoted
    quoted, pos = Text.read_quoted(text, skip_in_line(text, pos + 1))
    if not quoted then
      return nil, pos
    end
    label = Text.quoted_lines(Text.keep_nbsp(quoted))
    pos = skip_in_line(text, pos)
  end
  if pos <= #text and text:sub(pos, pos) ~= "\n" then
    return nil, pos
  end
  return { from = from, to = to, label = label }, pos
end

---The position after the keyword in `text`, and after the colon that may end it.
---@param text string
---@param measure mermaid_text.Measure
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_header(text, measure)
  local start = Text.skip_blanks(text, 1)
  if start > #text then
    return nil, errors.syntax("the diagram is empty")
  end
  local word, after = text:match("^([%w%-]*)()", start)
  local colon = text:sub(after, after) == ":"
  if
    not Source.is_keyword(word, { "cynefin" }) or not (colon or Text.skip_blanks(text, after) > after or after > #text)
  then
    return nil, cannot_parse(text, start, measure)
  end
  return colon and after + 1 or after
end

---Read the source of a cynefin diagram.
---@param lines string[] as `read()` of lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@return mermaid_text.Cynefin|nil
---@return mermaid_text.Error|nil err
function M.parse(lines, measure)
  -- In one text, as an item may be on several lines.
  local text = Text.quote_attributes(table.concat(lines, "\n"))
  local pos, err = read_header(text, measure)
  if not pos then
    return nil, err
  end
  ---@type mermaid_text.Cynefin
  local model = { items = {}, transitions = {} }
  for _, domain in ipairs(DOMAINS) do
    model.items[domain] = {}
  end
  ---@type string|nil
  local title
  -- The items of the domain that a text in quotes belongs to.
  ---@type string[][]|nil
  local open
  -- Whether nothing but the keyword is before `pos` on its line.
  local at_start = true
  while true do
    local start = Text.skip_decorations(text, pos)
    if start > #text then
      break
    end
    at_start = at_start or text:sub(pos, start - 1):find("\n", 1, true) ~= nil
    -- One letter more than the longest word looked for, so that a long line of names is not read again for each.
    local word = text:sub(start, start + 9):match("^%a*")
    local word_end = start + #word
    local blank_after = word_end > #text or Text.skip_blanks(text, word_end) > word_end
    local domain, domain_end = read_domain(text, start)
    local opener_end = text:match("^%-%-%-[ \t\r]*()\n", start)
    if opener_end and text:find("\n---", opener_end, true) then
      local _, breaks = text:sub(1, start):gsub("\n", "")
      return nil, errors.not_supported("blocks between `---` in a diagram are", breaks + 1)
    end
    if at_start and blank_after and Text.STYLING_WORDS[word] then
      pos = text:find("\n", start, true) or #text + 1
    elseif blank_after and word == "title" then
      local value = Text.strip(text:match("^[^\n]*", word_end))
      title, open = Text.quoted_line(value:match('^"(`.*`)"$') or value), nil
      pos = text:find("\n", start, true) or #text + 1
    elseif domain then
      local arrow = skip_in_line(text, domain_end)
      if text:sub(arrow, arrow + 2) == "-->" then
        local transition, after = read_transition(text, arrow + 3, domain)
        if not transition then
          return nil, cannot_parse(text, after, measure)
        end
        -- As in Mermaid, one from a domain to itself is not drawn.
        if transition.from ~= transition.to then
          model.transitions[#model.transitions + 1] = transition
        end
        open, pos = nil, after
      else
        -- As in Mermaid, a domain that is there again replaces the one before.
        open = {}
        model.items[domain], pos = open, domain_end
      end
    else
      local quoted, after = Text.read_quoted(text, start)
      if not quoted or not open then
        return nil, cannot_parse(text, start, measure)
      end
      open[#open + 1] = Text.quoted_lines(Text.keep_nbsp(quoted)) or { "" }
      pos = after
    end
    at_start = false
  end
  model.title = title ~= "" and title or nil
  return model
end

return M
