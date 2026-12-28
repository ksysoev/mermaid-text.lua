---@brief The parser of Venn diagrams: the lines of a source to the regions of the diagram, each with its sets, its label,
--- its size and its texts. It follows the grammar of Mermaid 13 (packages/diagram-venn/grammar/venn.ebnf of its repository).
---
--- A statement is the title, a set (`set A["Alpha"]:20`), a union of sets that are declared above it (`union A,B["AB"]:3`),
--- a text (`text A,B id["React"]`) or a style. It ends where the next one starts, which may be on the same line. Only for a
--- text the line matters: on indented lines right below a set or a union, it names no sets, and is one of that region. The
--- source comes whole from lua/mermaid_text/source.lua, so comments, directives and the texts for screen readers are skipped
--- here. The styling that Mermaid does not have here is ignored as in the other types.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local line_end, skip = Text.line_end, Text.skip_comments

local M = {}

---@class mermaid_text.venn.Region
---@field title string its sets, its label and its size, on one line; may be empty
---@field texts string[] one line each, not empty

---@class mermaid_text.Venn
---@field regions mermaid_text.venn.Region[] the sets, then the unions, in the order of the source; at least one
---@field title? string one line, not empty

---The id of a set or a text.
---@class mermaid_text.venn.Id
---@field name string what tells it from others
---@field label string what is shown without a label; one line, may be empty

---A region before the labels of all sets are known.
---@class mermaid_text.venn.Area
---@field sets mermaid_text.venn.Id[] in the order of the source
---@field label? string not empty
---@field size? string
---@field texts string[]

---A text and the area it is in.
---@class mermaid_text.venn.Note
---@field sets mermaid_text.venn.Id[]
---@field text string may be empty

---What the reading of a source has found so far.
---@class mermaid_text.venn.Reader
---@field text string the lines of the source, joined by "\n"
---@field measure mermaid_text.Measure
---@field sets mermaid_text.venn.Area[]
---@field unions mermaid_text.venn.Area[]
---@field areas table<string, mermaid_text.venn.Area> the sets and the unions by their `key_of()`
---@field notes mermaid_text.venn.Note[]
---@field left_out table<integer, boolean> the lines that are no part of a text, by their number
---@field above? mermaid_text.venn.Id[] the sets that a text on an indented line is in
---@field title? string
---@field first integer where the statement being read starts
---@field last integer where the one before it, or the keyword of the diagram, ends

---The words that start a statement in any case (`Set`), and that are no ids.
---@type table<string, boolean>
local STATEMENTS = { set = true, union = true, text = true, style = true }

---The error for what is at `pos`, or for the statement being read when it is not complete.
---@param reader mermaid_text.venn.Reader
---@param pos integer
---@return mermaid_text.Error
local function cannot_parse(reader, pos)
  local text = reader.text
  local rest = Text.strip(text:sub(pos, line_end(text, pos) - 1))
  if rest == "" then
    pos = reader.first
    rest = Text.strip(text:sub(pos, line_end(text, pos) - 1))
  end
  return errors.cannot_parse(rest, reader.measure, Text.line_of(text, pos))
end

---The first word of a statement at `pos`, in lower case.
---@param text string
---@param pos integer
---@return string|nil
local function keyword_at(text, pos)
  local word = (text:match("^%a+%f[^%w_]", pos) or ""):lower()
  if STATEMENTS[word] or (word == "title" and text:find("^[%s\194\227]", pos + #word)) then
    return word
  end
end

---The position after the white space, the comments, the classes and the icons after a part of a statement, on its line.
---@param text string
---@param pos integer
---@return integer
local function skip_after(text, pos)
  while true do
    pos = skip(text, pos, false)
    local after = text:match("^:::[%w_%-]+()", pos) or text:match("^::icon%([^)\n]*%)()", pos)
    if not after then
      return pos
    end
    pos = after
  end
end

---`raw`, a label or an id, as it is shown.
---@param raw string
---@return string
local function shown(raw)
  return Text.quoted_line(Text.keep_nbsp(raw))
end

---Read an id: a word, or any text in double quotes.
---@param reader mermaid_text.venn.Reader
---@param pos integer
---@return mermaid_text.venn.Id|nil
---@return integer after the position after it and the white space there
---@return mermaid_text.Error|nil err
local function read_id(reader, pos)
  local text = reader.text
  pos = skip(text, pos, false)
  local quoted, after = text:match('^"([^"]*)"()', pos)
  if quoted then
    -- A directive in it may leave blank lines.
    return { name = (quoted:gsub("\n+", "\n")), label = shown(quoted) }, skip_after(text, after)
  end
  local word = text:match("^[%a_][%w_%-]*", pos)
  if not word or keyword_at(text, pos) or word:lower():find("^venn%-beta%f[^%w_]") then
    return nil, pos, cannot_parse(reader, pos)
  end
  return { name = word, label = word }, skip_after(text, pos + #word)
end

---Read a list of ids with commas between them.
---@param reader mermaid_text.venn.Reader
---@param pos integer
---@return mermaid_text.venn.Id[]|nil
---@return integer after
---@return mermaid_text.Error|nil err
local function read_ids(reader, pos)
  ---@type mermaid_text.venn.Id[]
  local ids = {}
  while true do
    local id, after, err = read_id(reader, pos)
    if not id then
      return nil, pos, err
    end
    ids[#ids + 1] = id
    if reader.text:sub(after, after) ~= "," then
      return ids, after
    end
    pos = after + 1
  end
end

---Read the label that may be at `pos`, in brackets, with or without quotes.
---@param reader mermaid_text.venn.Reader
---@param pos integer
---@return string|nil label nil without one, or when it is blank
---@return integer after
---@return mermaid_text.Error|nil err
local function read_label(reader, pos)
  local text = reader.text
  if text:sub(pos, pos) ~= "[" then
    return nil, pos
  end
  local raw, after = text:match('^%["([^"]*)"%]()', pos)
  if not raw then
    raw, after = text:match('^%[([^%]"]+)%]()', pos)
  end
  if not raw then
    return nil, pos, cannot_parse(reader, pos)
  end
  local label = shown(Text.strip(raw))
  return label ~= "" and label or nil, skip_after(text, after)
end

---The number at `pos`: digits, which may have a sign and a point.
---@param text string
---@param pos integer
---@return string|nil
local function number_at(text, pos)
  return text:match("^[+-]?%d+%.%d+", pos) or text:match("^[+-]?%d+", pos) or text:match("^[+-]?%.%d+", pos)
end

---Read the size that may be at `pos`, after a `:`.
---@param reader mermaid_text.venn.Reader
---@param pos integer
---@return string|nil size without a `+`, and with one digit before its point at least
---@return integer after
---@return mermaid_text.Error|nil err
local function read_size(reader, pos)
  local text = reader.text
  if text:sub(pos, pos) ~= ":" then
    return nil, pos
  end
  pos = skip(text, pos + 1, false)
  local number = number_at(text, pos)
  if not number then
    return nil, pos, cannot_parse(reader, pos)
  end
  local sign, digits = number:match("^([+-]?)0*(.*)$")
  if not digits:find("^%d") then
    digits = "0" .. digits
  end
  return (sign == "-" and "-" or "") .. digits, skip_after(text, pos + #number)
end

---What tells the area of `ids` from others, whatever their order.
---@param ids mermaid_text.venn.Id[]
---@return string
local function key_of(ids)
  ---@type string[]
  local names = {}
  for index, id in ipairs(ids) do
    names[index] = ("%d:%s"):format(#id.name, id.name)
  end
  table.sort(names)
  return table.concat(names, ",")
end

---Read what follows the ids of a set or a union, and add its area. One that is there already gets the label and the size,
---when they are given.
---@param reader mermaid_text.venn.Reader
---@param list mermaid_text.venn.Area[] gets the area
---@param ids mermaid_text.venn.Id[]
---@param pos integer
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_area(reader, list, ids, pos)
  local label, label_end, label_err = read_label(reader, pos)
  if label_err then
    return nil, label_err
  end
  local size, after, err = read_size(reader, label_end)
  if err then
    return nil, err
  end
  local key = key_of(ids)
  local area = reader.areas[key]
  if not area then
    area = { sets = ids, texts = {} }
    reader.areas[key], list[#list + 1] = area, area
  end
  area.label, area.size = label or area.label, size or area.size
  reader.above = ids
  return after
end

---Read a set.
---@param reader mermaid_text.venn.Reader
---@param pos integer after the keyword
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_set(reader, pos)
  local id, after, err = read_id(reader, pos)
  if not id then
    return nil, err
  end
  return read_area(reader, reader.sets, { id }, after)
end

---Read a union.
---@param reader mermaid_text.venn.Reader
---@param pos integer after the keyword
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_union(reader, pos)
  local ids, after, err = read_ids(reader, pos)
  if not ids then
    return nil, err
  end
  if #ids < 2 then
    return nil, errors.at_line(errors.syntax("a union needs two sets or more"), Text.line_of(reader.text, reader.first))
  end
  for _, id in ipairs(ids) do
    if not reader.areas[key_of({ id })] then
      local message = ('the union has an unknown set "%s"'):format(Text.clip(id.label, reader.measure))
      return nil, errors.at_line(errors.syntax(message), Text.line_of(reader.text, reader.first))
    end
  end
  return read_area(reader, reader.unions, ids, after)
end

---Read a text.
---@param reader mermaid_text.venn.Reader
---@param pos integer after the keyword
---@param sets? mermaid_text.venn.Id[] the sets it is in, when it does not name them
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_note(reader, pos, sets)
  local ids, start, err = sets, pos, nil
  if not ids then
    ids, start, err = read_ids(reader, pos)
    if not ids then
      return nil, err
    end
  end
  start = skip(reader.text, start, false)
  local number = number_at(reader.text, start)
  if number then
    reader.notes[#reader.notes + 1] = { sets = ids, text = number }
    return skip_after(reader.text, start + #number)
  end
  local id, id_end, id_err = read_id(reader, start)
  if not id then
    return nil, id_err
  end
  local label, after, label_err = read_label(reader, id_end)
  if label_err then
    return nil, label_err
  end
  reader.notes[#reader.notes + 1] = { sets = ids, text = label or id.label }
  return after
end

---Whether the last character of `text` is white space, no-break and wide spaces included.
---@param text string
---@return boolean
local function ends_in_space(text)
  return text:find("%s$") ~= nil or text:sub(-#Text.NBSP) == Text.NBSP or text:sub(-#Text.WIDE_SPACE) == Text.WIDE_SPACE
end

---Read the title: the rest of the line without its comment, or of the line below when there is nothing after the word. As
---in Mermaid, a `#` that starts no entity code or a `;` ends it.
---@param reader mermaid_text.venn.Reader
---@param pos integer after the keyword
---@return integer after
local function read_title(reader, pos)
  local text = reader.text
  local below = text:match("^\r?\n()", pos)
  if below then
    pos = below
    local lnum = Text.line_of(text, pos)
    while reader.left_out[lnum] do
      lnum, pos = lnum + 1, line_end(text, pos) + 1
    end
  end
  ---@type string[]
  local parts = {}
  while true do
    local found = text:find("[%%#;\n]", pos) or #text + 1
    parts[#parts + 1] = text:sub(pos, found - 1)
    pos = found
    local kept = text:match("^#%w+;", pos) or text:match("^%%%%?", pos)
    if kept == "%%" and (text:sub(pos + 2, pos + 2) == "{" or ends_in_space(text:sub(pos - 3, pos - 1))) then
      -- A comment, or a directive, after which the title goes on.
      pos = skip(text, pos, false)
      parts[#parts + 1] = text:match("^%s", pos - 1) and " " or nil
    elseif kept then
      parts[#parts + 1] = kept
      pos = pos + #kept
    else
      break
    end
  end
  local value = Text.strip(table.concat(parts))
  -- As in Mermaid, also when there are quotes between those at its ends.
  local title = shown(value:match('^"(.*)"$') or value)
  reader.title = title ~= "" and title or nil
  return pos
end

---Whether a statement starts at `pos`, among the values of a style: a keyword with something after it.
---@param text string
---@param pos integer
---@return boolean
local function starts_statement(text, pos)
  local keyword = keyword_at(text, pos)
  if not keyword then
    return false
  end
  local after = pos + #keyword
  local next_pos = skip(text, after, false)
  return next_pos > after and text:find(keyword == "title" and "^[^\n]" or '^[%w_"]', next_pos) ~= nil
end

---The position after the styling statement at `pos`: the end of its line, or of a `style` the next statement on it.
---@param text string
---@param pos integer
---@param style boolean whether it is a `style`, which another statement may follow
---@return integer
local function after_styling(text, pos, style)
  while true do
    -- The first bytes of no-break and wide spaces too.
    local found = text:find('[%s"%%\194\227]', pos)
    if not found or text:sub(found, found) == "\n" then
      return found or #text + 1
    end
    pos = skip(text, found, false)
    if pos == found then
      pos = text:match('^"[^"\n]*"()', found) or found + 1
    elseif style and starts_statement(text, pos) then
      return pos
    end
  end
end

---Where the statement at `reader.first` is on its line. As in Mermaid, a directive before it is not there.
---@param reader mermaid_text.venn.Reader
---@return boolean starts whether no other statement is before it
---@return boolean indented whether white space is
local function place_on_line(reader)
  local text, pos = reader.text, reader.last
  local starts, indented = false, false
  while pos < reader.first do
    if text:sub(pos, pos) == "\n" then
      starts, indented, pos = true, false, pos + 1
    else
      indented = indented or text:find("^[%s\194\227]", pos) ~= nil
      -- Past a directive one step at a time, to see the white space after it.
      local after = text:match("^%s()", pos) or skip_after(text, pos)
      indented = indented or text:find("^%s", after - 1) ~= nil
      pos = after > pos and after or reader.first
    end
  end
  return starts, indented
end

---Read the statement at `reader.first`.
---@param reader mermaid_text.venn.Reader
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_statement(reader)
  local text, pos = reader.text, reader.first
  local keyword = keyword_at(text, pos)
  local starts, indented = place_on_line(reader)
  local above = starts and indented and keyword == "text" and reader.above or nil
  if starts and keyword then
    -- Any other statement of Mermaid ends the texts below a set. What only this package ignores does not.
    reader.above = above
  end
  if keyword == "set" then
    return read_set(reader, pos + #keyword)
  elseif keyword == "union" then
    return read_union(reader, pos + #keyword)
  elseif keyword == "text" then
    return read_note(reader, pos + #keyword, above)
  elseif keyword == "title" then
    return read_title(reader, pos + #keyword)
  end
  local word = text:match("^%a+%f[%z%s\194\227]", pos)
  if keyword == "style" or Text.STYLING_WORDS[word] then
    return after_styling(text, pos, keyword == "style")
  end
  local after, unclosed = Text.after_accessibility(text, pos)
  if unclosed then
    return nil, errors.at_line(errors.syntax("`accDescr` is not closed"), Text.line_of(text, pos))
  elseif after then
    return after
  end
  return nil, cannot_parse(reader, pos)
end

---Read the keyword at the start.
---@param reader mermaid_text.venn.Reader
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_header(reader)
  local text = reader.text
  local pos = skip(text, 1, true)
  if pos > #text then
    return nil, errors.syntax("the diagram is empty")
  end
  reader.first = pos
  local word = text:match("^[%w_%-]+", pos)
  if not word or not Source.is_keyword(word, { "venn" }) then
    return nil, cannot_parse(reader, pos)
  end
  return pos + #word
end

---The regions of what is read, each text in its own. An area that only texts name comes last.
---@param reader mermaid_text.venn.Reader
---@return mermaid_text.venn.Region[]
local function regions_of(reader)
  ---@type mermaid_text.venn.Area[]
  local others = {}
  for _, note in ipairs(reader.notes) do
    local key = key_of(note.sets)
    local area = reader.areas[key]
    if not area then
      area = { sets = note.sets, texts = {} }
      reader.areas[key], others[#others + 1] = area, area
    end
    if note.text ~= "" then
      area.texts[#area.texts + 1] = note.text
    end
  end

  ---@type mermaid_text.venn.Region[]
  local regions = {}
  for _, areas in ipairs({ reader.sets, reader.unions, others }) do
    for _, area in ipairs(areas) do
      ---@type string[]
      local names = {}
      for index, id in ipairs(area.sets) do
        local set = reader.areas[key_of({ id })]
        names[index] = set and set.label or id.label
      end
      local title = table.concat(names, " ∩ ")
      if #names > 1 and area.label then
        title = title .. ": " .. area.label
      end
      if area.size then
        title = ("%s (%s)"):format(title, area.size)
      end
      regions[#regions + 1] = { title = title, texts = area.texts }
    end
  end
  return regions
end

---Read the source of a Venn diagram.
---@param lines string[] as `read()` of lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@param limits table<string, integer> `regions` and `texts`
---@param left_out? table<integer, boolean> the lines that are no part of a text, as `read()` gives them
---@return mermaid_text.Venn|nil
---@return mermaid_text.Error|nil err
function M.parse(lines, measure, limits, left_out)
  ---@type mermaid_text.venn.Reader
  local reader = {
    text = Text.quote_attributes(table.concat(lines, "\n")),
    measure = measure,
    sets = {},
    unions = {},
    areas = {},
    notes = {},
    left_out = left_out or {},
    first = 1,
    last = 1,
  }
  local pos, err = read_header(reader)
  while pos do
    reader.last, reader.first = pos, Text.next_statement(reader.text, pos)
    if reader.first > #reader.text then
      break
    end
    pos, err = read_statement(reader)
  end
  if err then
    return nil, err
  elseif #reader.sets == 0 then
    return nil, errors.syntax("the diagram has no sets")
  end
  local regions = regions_of(reader)
  if #regions > limits.regions then
    return nil, errors.too_large(("too large to draw (%d regions)"):format(#regions))
  elseif #reader.notes > limits.texts then
    return nil, errors.too_large(("too large to draw (%d texts)"):format(#reader.notes))
  end
  return { regions = regions, title = reader.title }
end

return M
