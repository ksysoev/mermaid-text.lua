---@brief The text of Mermaid diagrams, as every diagram type reads it: the lines of a label
--- (`<br>` starts a new one, entity codes such as `#quot;` and `#9829;` become their characters),
--- a line without the white space around it, no-break spaces included, the type parameters of a
--- line (`List~T~`), a quoted text with escapes, a markdown string without its marks, the styling after a statement,
--- lines wrapped or cut to a width, and a piece of the source cut short for an error message. The parsers of the diagram types
--- (lua/mermaid_text/flowchart.lua, lua/mermaid_text/sequence.lua) share it, so a label
--- reads the same in each of them.
---
--- White space here is that of the types with less of it than JavaScript's `\s`: ASCII, no-break spaces and, for some,
--- U+3000. The parsers of the other types take theirs from lua/mermaid_text/blanks.lua.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local decode = require("mermaid_text.measure").decode
local util = require("mermaid_text.util")

local M = {}

---The characters of entity codes with a name (`#quot;`).
---@type table<string, string>
local ENTITIES = { quot = '"', amp = "&", lt = "<", gt = ">", nbsp = " ", apos = "'" }

---What the escapes of a quoted text stand for. Any other escaped character stands for itself.
---@type table<string, string>
local ESCAPES = { b = "", f = "", v = "", ["0"] = "", n = "\n", r = "\n", t = "\t" }

-- The longest piece of source quoted in an error, in characters.
local QUOTE_LENGTH = 20

-- What stands for the end of a text that is cut.
local ELLIPSIS = "…"

---A no-break space (U+00A0) in UTF-8: white space to Mermaid, but not to Lua's `%s`.
M.NBSP = "\194\160"

---The wide space of Chinese and Japanese (U+3000) in UTF-8: the same.
M.WIDE_SPACE = "\227\128\128"

---The cells the text of a note wraps at, in state and class diagrams.
M.NOTE_WIDTH = 40

---The first words of the statements that style a diagram, in packet and cynefin diagrams: Mermaid has none there, and
---no other statement of theirs starts with these.
---@type table<string, boolean>
M.STYLING_WORDS =
  { classDef = true, class = true, style = true, linkStyle = true, click = true, link = true, links = true }

-- The characters of scripts written without spaces between words, as the first and last code points of ranges:
-- Chinese and Japanese, their punctuation and full-width forms, and Yi. Not Hangul: Korean has spaces.
---@type integer[][]
local UNSPACED = {
  { 0x2E80, 0x312F },
  { 0x3190, 0x31FF },
  { 0x3220, 0x325F },
  { 0x3280, 0x4DBF },
  { 0x4E00, 0xA4CF },
  { 0xF900, 0xFAFF },
  { 0xFE30, 0xFE4F },
  { 0xFF01, 0xFF9F },
  { 0xFFE0, 0xFFE6 },
  { 0x1AFF0, 0x1B2FF },
  { 0x20000, 0x3FFFF },
}

---The code points of `marks`, as a set.
---@param marks string in UTF-8, with spaces between them
---@return table<integer, boolean>
local function code_points(marks)
  local set = {}
  for mark in marks:gmatch("%S+") do
    set[decode(mark, 1)] = true
  end
  return set
end

-- The marks a line does not start with, and those it does not end with, beside a script without spaces.
local CLOSING = code_points(", . ; : ! ? ) ] } 、 。 ， ． ！ ？ ： ； ） ］ ｝ 」 』 】 〕 〉 》")
local OPENING = code_points("( [ { （ ［ ｛ 「 『 【 〔 〈 《")

-- The pattern of a no-break space at the position a search starts from.
local NBSP_HERE = "^" .. M.NBSP

---`text` without the white space around it, no-break spaces included: an editor or a paste may
---indent a line with them. Each byte is looked at once, however long the white space is.
---@param text string
---@return string
function M.trim(text)
  local first, last = 1, #text
  while first <= last do
    if text:find("^%s", first) then
      first = first + 1
    elseif text:find(NBSP_HERE, first) then
      first = first + #M.NBSP
    else
      break
    end
  end
  while last >= first do
    if text:find("^%s", last) then
      last = last - 1
    elseif last > first and text:find(NBSP_HERE, last - 1) then
      last = last - #M.NBSP
    else
      break
    end
  end
  return text:sub(first, last)
end

---The position of the first character at `pos` or after it that is no white space, no-break and wide spaces included;
---after the end of `text` when there is none.
---@param text string
---@param pos integer
---@return integer pos
---@return integer count the characters of white space before it
function M.skip_blanks(text, pos)
  local count = 0
  while pos <= #text do
    if text:find("^%s", pos) then
      pos = pos + 1
    elseif text:sub(pos, pos + #M.NBSP - 1) == M.NBSP then
      pos = pos + #M.NBSP
    elseif text:sub(pos, pos + #M.WIDE_SPACE - 1) == M.WIDE_SPACE then
      pos = pos + #M.WIDE_SPACE
    else
      break
    end
    count = count + 1
  end
  return pos, count
end

---`text` without the white space around it, no-break and wide spaces included.
---@param text string
---@return string stripped
---@return integer indent the characters of white space before it
function M.strip(text)
  local first, indent = M.skip_blanks(text, 1)
  local last = #text
  while last >= first do
    if text:find("^%s", last) then
      last = last - 1
    elseif text:sub(last - #M.NBSP + 1, last) == M.NBSP then
      last = last - #M.NBSP
    elseif text:sub(last - #M.WIDE_SPACE + 1, last) == M.WIDE_SPACE then
      last = last - #M.WIDE_SPACE
    else
      break
    end
  end
  return text:sub(first, last), indent
end

---The end of the line that `pos` is on.
---@param text string
---@param pos integer
---@return integer
function M.line_end(text, pos)
  return text:find("\n", pos, true) or #text + 1
end

---The positions in `lines`, joined by "\n", where those start that are no part of the text they are in.
---@param lines string[]
---@param left_out? table<integer, boolean> their numbers, as `read()` of lua/mermaid_text/source.lua gives them
---@return table<integer, boolean>
function M.left_out_starts(lines, left_out)
  ---@type table<integer, boolean>
  local starts = {}
  local pos = 1
  for lnum, line in ipairs(lines) do
    starts[pos] = left_out and left_out[lnum] or nil
    pos = pos + #line + 1
  end
  return starts
end

---The part of `text` from `first` to `last` without the lines that are no part of it, which are blank.
---@param text string
---@param first integer
---@param last integer
---@param starts table<integer, boolean> see `left_out_starts()`
---@return string
function M.without_left_out(text, first, last, starts)
  local part = text:sub(first, last)
  if not part:find("\n", 1, true) then
    return part
  end
  return (part:gsub("()\n", function(pos)
    return starts[first + pos - 1] and "" or nil
  end))
end

---The position after the directive at `pos`, which may be on several lines, or nil when none starts there or nothing
---closes it before the next one starts. For the callers that take no bare `%%` for a comment; `after_comment()` is for
---the others.
---@param text string
---@param pos integer
---@return integer|nil after
function M.after_directive(text, pos)
  if text:sub(pos, pos + 2) ~= "%%{" then
    return nil
  end
  -- What ends the search is looked for at once, so that many that are not closed take no longer.
  local from = pos + 3
  while true do
    local found = text:find("[}%%]%%[%%{]", from)
    local sign = found and text:sub(found, found + 2)
    if sign == "}%%" then
      return found + 3
    elseif not found or sign == "%%{" then
      return nil
    end
    from = found + 1
  end
end

---The position after the comment or the directive at `pos`, or nil when no `%%` starts there. A directive that is not
---closed is a comment, which ends before its line break.
---@param text string
---@param pos integer
---@return integer|nil after
function M.after_comment(text, pos)
  if text:sub(pos, pos + 1) ~= "%%" then
    return nil
  end
  return M.after_directive(text, pos) or M.line_end(text, pos)
end

---`text` without its directives. One that is not closed stays, as it is a comment or text.
---@param text string
---@param quoted? boolean whether those in double quotes stay too, as they are text
---@return string
function M.without_directives(text, quoted)
  ---@type string[]
  local kept = {}
  local from, pos = 1, 1
  local pattern = quoted and '["%%]' or "%%"
  while true do
    local found = text:find(pattern, pos)
    if not found then
      kept[#kept + 1] = text:sub(from)
      return table.concat(kept)
    end
    pos = found + 1
    if text:sub(found, found) == '"' then
      local close = text:find('"', pos, true)
      -- One that nothing closes opens no text.
      pattern = close and pattern or "%%"
      pos = close and close + 1 or pos
    else
      local after = M.after_directive(text, found)
      if after then
        kept[#kept + 1] = text:sub(from, found - 1)
        from, pos = after, after
      end
    end
  end
end

---The position after the white space, the comments and the directives at `pos`, which end where `after_comment()` says.
---@param text string
---@param pos integer
---@param over_lines boolean whether line breaks are white space
---@param skip? fun(text: string, pos: integer, in_line?: boolean): integer what skips white space, for a type that has
---more of it: `skip()` of lua/mermaid_text/blanks.lua
---@return integer
function M.skip_comments(text, pos, over_lines, skip)
  local blank = over_lines and "^%s+()" or "^[ \t\r\v\f]+()"
  while true do
    if skip then
      pos = skip(text, pos, not over_lines)
    end
    local after = text:match(blank, pos)
    if not after then
      if text:sub(pos, pos + 1) == "%%" then
        after = M.after_comment(text, pos)
      elseif text:sub(pos, pos + #M.NBSP - 1) == M.NBSP then
        after = pos + #M.NBSP
      elseif text:sub(pos, pos + #M.WIDE_SPACE - 1) == M.WIDE_SPACE then
        after = pos + #M.WIDE_SPACE
      else
        return pos
      end
    end
    pos = after
  end
end

---The number of the line that `pos` is on.
---@param text string
---@param pos integer
---@return integer
function M.line_of(text, pos)
  local _, breaks = text:sub(1, pos - 1):gsub("\n", "")
  return breaks + 1
end

---Whether a block between two lines `---` starts at `pos` of `text`. Mermaid skips it.
---@param text string
---@param pos integer
---@return boolean
function M.opens_block(text, pos)
  local after = text:match("^%-%-%-[ \t\r]*()\n", pos)
  return after ~= nil and text:find("\n%-%-%-%f[%z%s]", after) ~= nil
end

---The position after the first `}` at `pos` or after it that is in no directive: the end of a block `accDescr { ... }`.
---@param text string
---@param pos integer
---@return integer|nil
function M.after_brace(text, pos)
  while true do
    local found = text:find("[}%%]", pos)
    if not found then
      return nil
    elseif text:sub(found, found) == "}" then
      return found + 1
    end
    pos = M.after_directive(text, found) or found + 1
  end
end

---The position after the text for screen readers at `pos`: `accTitle: ...`, `accDescr: ...` or `accDescr { ... }`.
---@param text string
---@param pos integer
---@return integer|nil after nil when there is none
---@return boolean unclosed whether nothing closes the braces of the one that is there
function M.after_accessibility(text, pos)
  local word = (text:match("^[%a_][%w_%-]*", pos) or ""):lower()
  if word ~= "acctitle" and word ~= "accdescr" then
    return nil, false
  end
  local sign_pos = M.skip_comments(text, pos + #word, false)
  if text:sub(sign_pos, sign_pos) == ":" then
    return M.line_end(text, sign_pos), false
  end
  sign_pos = M.skip_comments(text, sign_pos, true)
  if word ~= "accdescr" or text:sub(sign_pos, sign_pos) ~= "{" then
    return nil, false
  end
  local after = M.after_brace(text, sign_pos)
  return after, not after
end

---The text in double or single quotes at `pos`, which may be on several lines, in the types where `\` escapes a
---character in it: git graphs, packet, cynefin and railroad diagrams and pie charts.
---@param text string
---@param pos integer
---@param escapes? table<string, string> what escaped characters stand for, when not for themselves; default ESCAPES
---@param left_out? table<integer, boolean> the lines that are no part of it: see `left_out_starts()`
---@return string|nil quoted nil when no text starts there, or nothing closes it
---@return integer after the position after the closing quote; `pos` without one
function M.read_quoted(text, pos, escapes, left_out)
  local quote = text:match("^[\"']", pos)
  if not quote then
    return nil, pos
  end
  local stop = quote == '"' and '["\\]' or "['\\]"
  ---@type string[]
  local parts = {}
  local from = pos + 1
  while true do
    local found = text:find(stop, from)
    if not found then
      return nil, pos
    end
    parts[#parts + 1] = left_out and M.without_left_out(text, from, found - 1, left_out) or text:sub(from, found - 1)
    if text:sub(found, found) == quote then
      return table.concat(parts), found + 1
    end
    local escaped = text:sub(found + 1, found + 1)
    parts[#parts + 1] = (escapes or ESCAPES)[escaped] or escaped
    from = found + 2
  end
end

---`text` with the attributes of its HTML tags in single quotes, as Mermaid reads it: double ones would end the label
---the tag is in. It stays as long as it was.
---@param text string
---@param quote? string one character to put there instead of a single quote, such as SINGLE_QUOTE
---@return string
function M.quote_attributes(text, quote)
  quote = quote or "'"
  return (
    text:gsub("<%w[^<>]*>", function(tag)
      return (tag:gsub('="([^"]*)"', "=" .. quote .. "%1" .. quote))
    end)
  )
end

---What stands for the double quotes around an attribute in metadata, see mark_attributes().
M.ATTRIBUTE_QUOTE = "\3"

---What stands for the single quotes around an attribute in the metadata of a kanban board: they do not end a text in
---single quotes that the tag is in.
M.SINGLE_QUOTE = "\4"

---The HTML tag that starts at `pos` of `line` and may go on over the lines below. It ends at the first `>`, and has no
---`<` in it.
---@param line string line `lnum`, or what is kept of it
---@param pos integer where a `<` is
---@param lines string[]
---@param lnum integer
---@param left_out? fun(lnum: integer): boolean whether a line below is no part of the text
---@return string|nil tag with its line breaks; nil when there is none
---@return integer lnum the line it ends on
---@return integer after the position after it there
function M.open_tag(line, pos, lines, lnum, left_out)
  local pieces = {}
  local from = pos + 1
  if not line:find("^%w", from) then
    return nil, lnum, pos
  end
  while line do
    local stop = line:find("[<>]", from)
    pieces[#pieces + 1] = line:sub(from, stop)
    if stop then
      if line:sub(stop, stop) == "<" then
        break
      end
      return "<" .. table.concat(pieces, "\n"), lnum, stop + 1
    end
    repeat
      lnum = lnum + 1
      line = lines[lnum]
    until not (left_out and line and left_out(lnum))
    from = 1
  end
  return nil, lnum, pos
end

---Whether `value`, what is between two double quotes in metadata, goes from the end of a text to the start of one in a
---later item: it has the `}` that ends the metadata, and after it a line, a bracket, or what opens a text at its end.
---@param value string
---@return boolean
local function leaves_metadata(value)
  local depth = 0
  for brace, after in value:gmatch("([{}])()") do
    depth = depth + (brace == "{" and 1 or -1)
    if depth < 0 then
      local below = value:find("\n", after, true)
      return (below and value:find("%S", below) ~= nil)
        or value:find("[%[%({]", after) ~= nil
        or (value:find("%S", after) ~= nil and value:find("[%s:,|%-]$") ~= nil)
    end
  end
  return false
end

---`tag`, one that starts in a text in double quotes in metadata, with ATTRIBUTE_QUOTE for the double quotes around its
---attributes: they do not end that text. It stays as long as it was.
---@param tag string as open_tag() gives it
---@return string|nil marked nil when a quote in it ends the text, so that it is no tag
function M.mark_attributes(tag)
  local whole = true
  local marked = tag:gsub('="([^"]*)"', function(value)
    whole = whole and not leaves_metadata(value)
    return "=" .. M.ATTRIBUTE_QUOTE .. value .. M.ATTRIBUTE_QUOTE
  end)
  if whole and not marked:gsub('\\"', ""):find('"', 1, true) then
    return marked
  end
end

---`text`, cut to the longest piece of source an error quotes.
---@param text string
---@param measure mermaid_text.Measure
---@return string
function M.clip(text, measure)
  local chars = measure.chars(text)
  if #chars <= QUOTE_LENGTH then
    return text
  end
  return table.concat(chars, "", 1, QUOTE_LENGTH) .. ELLIPSIS
end

---`text`, cut with an ellipsis when it is wider than `room`; empty when not even that fits.
---@param text string one line
---@param room integer in cells
---@param measure mermaid_text.Measure
---@return string
function M.cut(text, room, measure)
  if measure.width(text) <= room then
    return text
  end
  local left = room - measure.width(ELLIPSIS)
  if left < 0 then
    return ""
  end
  local kept = {}
  for _, char in ipairs(measure.chars(text)) do
    left = left - measure.width(char)
    if left < 0 then
      break
    end
    kept[#kept + 1] = char
  end
  return M.trim(table.concat(kept)) .. ELLIPSIS
end

---The character of the entity code `#name;`, or nil for a name Mermaid does not know or a number
---that is no printable character: the code is then kept as it is written.
---@param name string
---@return string|nil
function M.entity(name)
  if ENTITIES[name] then
    return ENTITIES[name]
  end
  local digits = name:match("^%d+$")
  local code = digits and tonumber(digits)
  if not code or code < 32 or (code >= 127 and code < 160) or code > 0x10FFFF then
    return nil
  end
  if code >= 0xD800 and code <= 0xDFFF then
    return nil
  end
  return util.utf8_char(code)
end

---The lines of a label: split at `<br>`, each trimmed and with single spaces, and their entity
---codes (`#quot;`, `#9829;`) turned into the characters they stand for. The codes are read last,
---so `#lt;br>` is text.
---@param raw string the text of the label as it is written
---@return string[]|nil lines nil when the label has no text
function M.label_lines(raw)
  local lines = {}
  local from = 1
  local empty = true
  while true do
    local first, last = raw:find("<[bB][rR]%s*/?>", from)
    local line = util.trim(raw:sub(from, first and first - 1 or -1)):gsub("%s+", " ")
    empty = empty and line == ""
    lines[#lines + 1] = (line:gsub("#(%w+);", M.entity))
    if not first then
      break
    end
    from = last + 1
  end
  return not empty and lines or nil
end

---`raw`, the text of a label, with nothing in the place of its lines that have only plain and no-break spaces. In types
---whose no-break spaces are white space, such a line is an empty one, and such a text is none.
---@param raw string
---@return string
function M.without_blank_lines(raw)
  if not raw:find(M.NBSP, 1, true) then
    return raw
  end
  local pieces = {}
  local from = 1
  while true do
    local first, last = raw:find("<[bB][rR]%s*/?>", from)
    local line = raw:sub(from, first and first - 1 or -1)
    pieces[#pieces + 1] = M.trim(line) ~= "" and line or ""
    if not first then
      return table.concat(pieces)
    end
    pieces[#pieces + 1] = raw:sub(first, last)
    from = last + 1
  end
end

---The lines of `raw`, a text that breaks where its source does and at `<br>`, without the blank ones at its start and
---end.
---@param raw string
---@return string[]|nil lines nil when the text is blank
function M.text_lines(raw)
  local lines = {}
  local last = 0
  for _, part in ipairs(util.split(raw, "\n")) do
    for _, line in ipairs(M.label_lines(part) or { "" }) do
      if line ~= "" or last > 0 then
        lines[#lines + 1] = line
      end
      last = line ~= "" and #lines or last
    end
  end
  for index = #lines, last + 1, -1 do
    lines[index] = nil
  end
  return last > 0 and lines or nil
end

---`raw`, a text that will be wrapped, with `#nbsp;` written as `#160;`. `label_lines()` reads the first as a plain
---space, at which a line may break, and the second as a no-break space.
---@param raw string
---@return string
function M.keep_nbsp(raw)
  return (raw:gsub("#nbsp;", "#160;"))
end

---`text`, a markdown string, without the `*` and `_` around what is bold or italic. Those that surround nothing stay
---(`2 * 3`, `snake_case`), and so does one after a backslash, which goes.
---@param text string
---@return string
function M.strip_markers(text)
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

---The lines of `raw`, what was in the quotes of a label. As in Mermaid, only a text that is a markdown string as a whole
---(in backticks) is read as one.
---@param raw string
---@return string[]|nil lines nil when the label has no text
function M.quoted_lines(raw)
  local markdown = raw:match("^`(.*)`$")
  return M.label_lines(markdown and M.strip_markers(markdown) or raw)
end

---The same as one line.
---@param raw string
---@return string line may be empty
function M.quoted_line(raw)
  local lines = {}
  for _, line in ipairs(M.quoted_lines(raw) or {}) do
    if line ~= "" then
      lines[#lines + 1] = line
    end
  end
  return table.concat(lines, " ")
end

---The position after the classes (`:::name`) and icons (`::icon(name)`) at `pos` of `text`, and the white space there.
---@param text string
---@param pos integer
---@param skip? fun(text: string, pos: integer): integer what skips white space: see `skip_comments()`
---@return integer
function M.skip_decorations(text, pos, skip)
  skip = skip or M.skip_blanks
  while true do
    pos = skip(text, pos)
    -- The dashes of an arrow are not part of the name before it.
    local after = text:match("^:::[%w_%-]-()%-%->", pos)
      or text:match("^:::[%w_%-]+()", pos)
      or text:match("^::icon%([^)\n]*%)()", pos)
    if not after then
      return pos
    end
    pos = after
  end
end

---The start of the next statement at `pos` or after it: past line breaks, comments, and classes and icons on lines of
---their own.
---@param text string
---@param pos integer
---@return integer
function M.next_statement(text, pos)
  while true do
    local after = M.skip_decorations(text, M.skip_comments(text, pos, true))
    if after == pos then
      return pos
    end
    pos = after
  end
end

---Whether `char` is of a script without spaces: a line may break before and after it.
---@param char string one character of a measure
---@return boolean
local function is_unspaced(char)
  local code = decode(char, 1)
  if not code or code < UNSPACED[1][1] then
    return false
  end
  for _, range in ipairs(UNSPACED) do
    if code <= range[2] then
      return code >= range[1]
    end
  end
  return false
end

---Whether a line may break between two characters that are no spaces.
---@param before string
---@param after string
---@return boolean
local function may_break(before, after)
  return before ~= M.NBSP and after ~= M.NBSP and (is_unspaced(before) or is_unspaced(after))
end

---Whether a break between two characters, or at the spaces between them, takes a mark from the text it belongs to: a
---closing one would start the next line, or an opening one end this one. Only beside a character of a script without
---spaces: other text breaks at any space.
---@param before string
---@param after string
---@return boolean
local function strands_mark(before, after)
  return (CLOSING[decode(after, 1)] or OPENING[decode(before, 1)] or false)
    and (is_unspaced(before) or is_unspaced(after))
end

---Add `line`, broken into lines of at most `width` cells, to `wrapped`.
---@param wrapped string[] changed in place
---@param line string
---@param width integer
---@param measure mermaid_text.Measure
local function wrap_line(wrapped, line, width, measure)
  local chars = measure.chars(line)
  -- The line being filled: its first character, its last one that is no space, and its cells up to `at`.
  local first, cells = 1, 0
  ---@type integer|nil
  local last
  -- The last place to break it: the character it would end with, and the one the next line would start with.
  ---@type integer|nil, integer|nil
  local stop, next_first
  -- The same for the last spaces where a break strands a mark, for a line with no other place. The line after a break at
  -- `stop` has no other place up to where this one was full, so it gets at least that far: no text is read again and
  -- again.
  ---@type integer|nil, integer|nil
  local poor_stop, poor_next
  local at = 1
  while at <= #chars do
    local char = chars[at]
    local after = cells + measure.width(char)
    if char == " " then
      if last then
        cells = after
      else
        first = at + 1
      end
      at = at + 1
    else
      if last and (last < at - 1 or may_break(chars[last], char)) then
        if not strands_mark(chars[last], char) then
          stop, next_first = last, at
        elseif last < at - 1 then
          poor_stop, poor_next = last, at
        end
      end
      if last and after > width then
        if not stop then
          stop, next_first = poor_stop, poor_next
        end
        -- With no place to break, the word is longer than the width: it breaks here.
        wrapped[#wrapped + 1] = table.concat(chars, "", first, stop or last)
        first = next_first or at
        at, cells = first, 0
        last, stop, next_first, poor_stop, poor_next = nil, nil, nil, nil, nil
      else
        cells, last = after, at
        at = at + 1
      end
    end
  end
  wrapped[#wrapped + 1] = last and table.concat(chars, "", first, last) or ""
end

---`lines` with each one wider than `width` broken into several. A line breaks at spaces, which are left out there,
---and beside a character of a script without spaces (Chinese, Japanese), but not at a no-break space. A word that
---is wider than `width` alone starts a line and breaks between its characters. The lines given stay apart, and one
---that fits stays as it is.
---
---Beside a character of a script without spaces, a line does not start with closing punctuation or a closing bracket
---(`,`, `。`, `」`) or end with an opening bracket (`(`, `「`): it breaks at the nearest other place before, and the
---character next to the mark goes along to the next line. A line with no such place breaks at a space beside the
---mark, or else at the width.
---
---No line of the result is wider than `width`, unless a single character is: that one has a line of its own.
---@param lines string[] as `label_lines()` gives them
---@param width integer in cells, at least 1
---@param measure mermaid_text.Measure
---@return string[] wrapped a new list
function M.wrap(lines, width, measure)
  local wrapped = {}
  for _, line in ipairs(lines) do
    if measure.width(line) <= width then
      wrapped[#wrapped + 1] = line
    else
      wrap_line(wrapped, line, width, measure)
    end
  end
  return wrapped
end

---The part of `text` that is on the lines of `wrapped` from the one at `index` on, with its spaces.
---@param text string one line
---@param wrapped string[] what `wrap({ text }, ...)` gave
---@param index integer
---@return string
function M.unwrapped(text, wrapped, index)
  local pos = 1
  for before = 1, index - 1 do
    pos = text:match("^ *()", pos) + #wrapped[before]
  end
  return text:match("^ *(.*)", pos)
end

---Whether the text after a tilde in a pair may start a type, though it starts with no letter or digit: `&str`, `[u8]`,
---`?` alone or `? extends T`. A `[]`, a `& ` and any other `?` belong to the type before the tilde.
---@param text string
---@param after integer the position after the tilde
---@return boolean
local function may_open(text, after)
  if text:find("^%?", after) then
    return text:find("^%?~", after) ~= nil
      or text:find("^%?%s+extends%s", after) ~= nil
      or text:find("^%?%s+super%s", after) ~= nil
  end
  return text:find("^[^%s~,%)%]>};:=]", after) ~= nil
    and not text:find("^%[%]", after)
    and not text:find("^[&*][%s,%)~]", after)
end

---Which of the tildes of `text` open a pair, or nil when that is not clear. A tilde before a letter or a digit opens
---one, any other closes one.
---@param text string
---@param positions integer[] of the tildes
---@param guess boolean whether to look for those that open one before another character too
---@return boolean[]|nil opens by the index of the tilde
local function match_tildes(text, positions, guess)
  local depth = 0
  local opens = {}
  -- The tildes read as closing ones that may open a pair instead.
  local doubtful = {}
  for index, pos in ipairs(positions) do
    opens[index] = text:find("^[%w_\128-\255]", pos + 1) ~= nil
    if guess and not opens[index] then
      if depth == 0 and #doubtful == 0 then
        opens[index] = text:find("^[^%s~,%)%]>};:=]", pos + 1) ~= nil
      elseif may_open(text, pos + 1) then
        if depth == 0 then
          return nil
        end
        doubtful[#doubtful + 1] = index
      elseif depth == 0 then
        -- Nothing is open for this one to close: the last doubtful one opened a pair.
        opens[table.remove(doubtful)] = true
        depth = 2
      end
    end
    depth = depth + (opens[index] and 1 or -1)
    if depth < 0 then
      return nil
    end
  end
  return depth == 0 and opens or nil
end

---`Type~T~` as `Type<T>`, also nested: `Map~string, List~int~~`. A tilde before a letter or a digit opens a pair, any
---other closes one. When that leaves one without a partner, a tilde before another character may open one too
---(`Vec~&str~`, `List~?~`), and two tildes are a pair whatever follows them (`List~int~items`). A text whose pairs are
---still not clear stays as it is.
---@param text string one line
---@param masked? string `text` with plain spaces for its other blanks, as long as it is
---@return string
function M.generics(text, masked)
  masked = masked or text
  ---@type integer[]
  local positions = {}
  for pos in text:gmatch("()~") do
    positions[#positions + 1] = pos --[[@as integer]]
  end
  local opens = match_tildes(masked, positions, false) or match_tildes(masked, positions, true)
  if not opens and #positions == 2 and masked:find("^[^%s~]", positions[1] + 1) then
    opens = { true, false }
  end
  if not opens then
    return text
  end
  local index = 0
  local shown = text:gsub("~", function()
    index = index + 1
    return opens[index] and "<" or ">"
  end)
  return shown
end

return M
