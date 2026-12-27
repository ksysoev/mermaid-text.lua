---@brief The parser of Mermaid's timelines: source lines to sections with their time periods. A statement needs no
--- separator: a period runs up to the next `:` or `#`, which starts a comment there, an event starts at a `:` with
--- white space after it and runs up to the next one, and `title` takes the rest of its line. An event belongs to the
--- period before it, whatever is between them.
---
--- Almost any text is a period to Mermaid, so the styling of the other types is one too, or a mistake: it is read and
--- left out here. The direction (`LR`, `TD`) is read, and changes nothing. Errors are returned, not thrown.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Source = require("mermaid_text.source")
local Styling = require("mermaid_text.styling")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local M = {}

---@class mermaid_text.timeline.Period
---@field name string[] its lines
---@field events string[][] the lines of each

---@class mermaid_text.timeline.Section
---@field name? string[] its lines; nil for the periods before the first section
---@field periods mermaid_text.timeline.Period[]

---@class mermaid_text.Timeline
---@field title? string[] the lines of its `title` statement
---@field sections mermaid_text.timeline.Section[] at least one

-- U+3000, the space of Chinese and Japanese input methods, in UTF-8.
local IDEOGRAPHIC_SPACE = "\227\128\128"
-- White space to Mermaid, but not to Lua's `%s`.
local WIDE_BLANKS = { Text.NBSP, IDEOGRAPHIC_SPACE }

-- A class, which the other types read after a name.
local CLASS = ":::[%w_%-]+"

---The position after the white space character at `pos`, or nil when there is none. The end of a line is one.
---@param text string
---@param pos integer
---@return integer|nil
local function after_blank(text, pos)
  if pos > #text or text:find("^%s", pos) then
    return pos + 1
  end
  for _, blank in ipairs(WIDE_BLANKS) do
    if text:sub(pos, pos + #blank - 1) == blank then
      return pos + #blank
    end
  end
end

---The position of the first character at `pos` or after it that is no white space.
---@param text string
---@param pos integer
---@return integer pos after the end of `text` when there is none
local function skip_blanks(text, pos)
  while pos <= #text do
    local after = after_blank(text, pos)
    if not after then
      break
    end
    pos = after
  end
  return pos
end

---`text` without the white space around it.
---@param text string
---@return string
local function trim(text)
  text = text:sub(skip_blanks(text, 1))
  while true do
    local trimmed = Text.trim(text)
    if trimmed:sub(-#IDEOGRAPHIC_SPACE) == IDEOGRAPHIC_SPACE then
      trimmed = trimmed:sub(1, -#IDEOGRAPHIC_SPACE - 1)
    end
    if trimmed == text then
      return text
    end
    text = trimmed
  end
end

---Where the next `:` with white space after it is, at `pos` or after it.
---@param text string
---@param pos integer
---@return integer pos after the end of `text` when there is none
local function next_event(text, pos)
  while true do
    local colon = text:find(":", pos, true)
    if not colon then
      return #text + 1
    elseif after_blank(text, colon + 1) then
      return colon
    end
    pos = colon + 1
  end
end

---Where a period that starts at `pos` ends: before a `:` or a comment. The `#` of an entity code (`#quot;`) starts
---none.
---@param text string
---@param pos integer
---@return integer after the position after its end
local function period_end(text, pos)
  while true do
    local stop = text:find("[:#]", pos)
    if not stop then
      return #text + 1
    end
    local after = text:match("^#%w+;()", stop)
    if not after then
      return stop
    end
    pos = after
  end
end

---The position after the class or the icon (`::icon(name)`) at `pos`, or nil when there is none, or when more than an
---event or a comment is after it.
---@param text string
---@param pos integer
---@return integer|nil
local function after_decoration(text, pos)
  local after = text:match("^" .. CLASS .. "()", pos) or text:match("^::icon%([^)]*%)()", pos)
  after = after and skip_blanks(text, after)
  return after and (after > #text or text:find("^[:#]", after)) and after or nil
end

---The word that starts a statement at `pos`, in lower case: Mermaid reads it in any case.
---@param text string
---@param pos integer
---@return "title"|"section"|"timeline"|nil keyword
---@return integer after the position after it
local function keyword_at(text, pos)
  local word, after = text:match("^(%a+)()", pos)
  word = word and word:lower()
  local text_pos = word and after_blank(text, after)
  -- `section : a` is a period with that name.
  if text_pos and (word == "title" or (word == "section" and not text:find("^:", text_pos))) then
    return word, after
  elseif word == "timeline" and not text:find("^[%w_]", after) then
    return word, after
  end
  return nil, pos
end

---The state of a parser.
---@class mermaid_text.timeline.Reader
---@field measure mermaid_text.Measure what cuts the text an error quotes
---@field lines string[]
---@field lnum integer the line that is read
---@field title? string[]
---@field sections mermaid_text.timeline.Section[]
---@field period? mermaid_text.timeline.Period the last one, which the next event belongs to

---The lines of `raw`, one of the texts, without the class after it. A title has none: a `:::` is text there.
---@param reader mermaid_text.timeline.Reader
---@param raw string
---@param what string the text, for an error: "an event"
---@return string[]|nil
---@return mermaid_text.Error|nil err
local function read_text(reader, raw, what)
  raw = trim(raw)
  local class = what ~= "a title" and raw:match("()" .. CLASS .. "$")
  if class then
    raw = trim(raw:sub(1, class - 1))
  end
  if raw:find('^"`.*`"$') then
    return nil, errors.not_supported("markdown strings are", reader.lnum)
  end
  local lines = Text.label_lines(Text.keep_nbsp(raw))
  if not lines then
    return nil, errors.at_line(errors.unsupported(what .. " has no text"), reader.lnum)
  end
  return lines
end

---The error for a statement that ends with its line before its text. Mermaid takes the text from the line below.
---@param reader mermaid_text.timeline.Reader
---@param what string "an event"
---@return mermaid_text.Error
local function without_text(reader, what)
  if trim(reader.lines[reader.lnum + 1] or "") ~= "" then
    return errors.not_supported(what .. " with its text on the line below is", reader.lnum)
  end
  return errors.at_line(errors.syntax(what .. " has no text"), reader.lnum)
end

---Read the `title` or `section` statement whose text starts at `pos`.
---@param reader mermaid_text.timeline.Reader
---@param keyword "title"|"section"
---@param text string the line
---@param pos integer
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_heading(reader, keyword, text, pos)
  local what = "a " .. keyword
  if skip_blanks(text, pos) > #text then
    return nil, without_text(reader, what)
  end
  -- To Mermaid a title may have a `:`, and a section may not. The one of a `:::` belongs to a class.
  local after = keyword == "section" and text:find(":", pos, true) or #text + 1
  local lines, err = read_text(reader, text:sub(pos, after - 1), what)
  if not lines then
    return nil, err
  end
  if keyword == "title" then
    reader.title = lines
  else
    reader.sections[#reader.sections + 1] = { name = lines, periods = {} }
  end
  return after
end

---Read the event whose `:` is at `pos`.
---@param reader mermaid_text.timeline.Reader
---@param text string the line
---@param pos integer
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_event(reader, text, pos)
  local start = after_blank(text, pos + 1)
  if pos == #text then
    return nil, without_text(reader, "an event")
  end
  local after = start and next_event(text, start)
  if not start or after == start or start > #text then
    return nil, errors.cannot_parse(text:sub(pos), reader.measure, reader.lnum)
  end
  if not reader.period then
    return nil, errors.at_line(errors.syntax("an event has no time period before it"), reader.lnum)
  end
  local lines, err = read_text(reader, text:sub(start, after - 1), "an event")
  if not lines then
    return nil, err
  end
  reader.period.events[#reader.period.events + 1] = lines
  return after
end

---Read the period that starts at `pos`.
---@param reader mermaid_text.timeline.Reader
---@param text string the line
---@param pos integer
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_period(reader, text, pos)
  local after = period_end(text, pos)
  local lines, err = read_text(reader, text:sub(pos, after - 1), "a time period")
  if not lines then
    return nil, err
  end
  local sections = reader.sections
  if #sections == 0 then
    sections[1] = { periods = {} }
  end
  local periods = sections[#sections].periods
  reader.period = { name = lines, events = {} }
  periods[#periods + 1] = reader.period
  return after
end

---Read the statements of `text`, the reader's line, from `pos` on.
---@param reader mermaid_text.timeline.Reader
---@param text string
---@param pos integer
---@return mermaid_text.Error|nil err
local function read_statements(reader, text, pos)
  pos = skip_blanks(text, pos)
  while pos <= #text do
    local keyword, text_pos = keyword_at(text, pos)
    ---@type integer|nil, mermaid_text.Error|nil
    local after, err
    if text:find("^#", pos) and not text:find("^#%w+;", pos) then
      return nil
    elseif keyword == "timeline" then
      return errors.at_line(errors.syntax("`timeline` starts the diagram and comes only once"), reader.lnum)
    elseif keyword then
      ---@cast keyword "title"|"section"
      after, err = read_heading(reader, keyword, text, text_pos)
    elseif text:find("^:", pos) then
      after = after_decoration(text, pos)
      if not after then
        after, err = read_event(reader, text, pos)
      end
    else
      after, err = read_period(reader, text, pos)
    end
    if not after then
      return err
    end
    pos = skip_blanks(text, after)
  end
end

---The names of the periods that the lines may have.
---@param lines string[]
---@return table<string, boolean>
local function find_names(lines)
  local names = {}
  for _, line in ipairs(lines) do
    names[trim(line:sub(1, period_end(line, 1) - 1))] = true
  end
  return names
end

---Whether `text`, a line, is a styling statement: one for a period of the diagram, or for anything when Mermaid cannot
---read the line here, as its first `:` has no white space after it (`style a fill:#f00`, `click a "https://b.c"`).
---@param text string without white space around it
---@param classes table<string, boolean> the classes that are defined
---@param names table<string, boolean> of the periods
---@return boolean
local function is_styling(text, classes, names)
  local colon = text:find(":", 1, true)
  local readable = colon and after_blank(text, colon + 1)
  -- With a word that is no property, it is a period with an event: `classDef syntax added : in v9`.
  local property = text:match("^classDef%s+%S+%s+(%a+)")
  if readable and property and not util.contains(Styling.PROPERTIES, property) then
    return false
  elseif Styling.applies(text, classes, names) then
    return true
  end
  local target = text:match("^%a+%s+([^%s,]+)")
  return colon ~= nil and target ~= nil and not readable and Styling.applies(text, classes, { [target] = true })
end

---Read a timeline.
---@param source string[] its lines, as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure what cuts the text an error quotes
---@return mermaid_text.Timeline|nil
---@return mermaid_text.Error|nil err
function M.parse(source, measure)
  local lnum = 1
  while source[lnum] and Text.trim(source[lnum]) == "" do
    lnum = lnum + 1
  end
  local header = Text.trim(source[lnum] or "")
  local word = header:match("^[%w%-]*")
  if not Source.is_keyword(word, { "timeline" }) then
    return nil, errors.cannot_parse(header, measure, lnum)
  end
  local lines = util.copy(source)
  -- The first statement may be on the line of the keyword.
  local rest = header:sub(#word + 1)
  local direction, after = rest:match("^[ \t]+(%a%a)()")
  direction = direction and direction:lower()
  if (direction == "lr" or direction == "td") and not rest:find("^[%w_]", after) then
    rest = rest:sub(after)
  end
  lines[lnum] = rest

  local classes, names = Styling.classes(lines), find_names(lines)
  ---@type mermaid_text.timeline.Reader
  local reader = { measure = measure, lines = lines, lnum = lnum, sections = {} }
  for index = lnum, #lines do
    reader.lnum = index
    -- The end of the line stays: a `:` with only white space after it is no event.
    local text = lines[index]:gsub("\r$", "")
    if not is_styling(trim(text), classes, names) then
      local err = read_statements(reader, text, 1)
      if err then
        return nil, err
      end
    end
  end
  if #reader.sections == 0 then
    return nil, errors.syntax("the timeline has no time periods")
  end
  return { title = reader.title, sections = reader.sections }
end

return M
