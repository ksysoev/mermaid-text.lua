---@brief The source of a Mermaid diagram as every diagram type gets it: without what is the same in all of
--- them and draws nothing. `read()` takes out, before a parser sees a line:
---
--- - front matter, `---` … `---` at the top; only its `title` is kept;
--- - directives, `%%{init: …}%%`, on one line or several;
--- - comments, from `%%` to the end of the line, on a line of their own or after a statement;
--- - the texts for screen readers: `accTitle: …`, `accDescr: …` and `accDescr { … }`.
---
--- What is taken out leaves a blank, so a line keeps its number for the errors. As in Mermaid, the line breaks of a
--- directive go with it, before anything else is read: what is around one of several lines is one statement, on the last
--- of them. In a text over several lines a blank line would be drawn, so the blanks that were none in it are listed too.
--- It also finds the word a diagram starts with, which tells its type.
---
--- White space before that word is all of lua/mermaid_text/blanks.lua in every type, and after it in the types of
--- `BLANK_WORDS`. The others have no-break spaces and U+3000 at most (lua/mermaid_text/text.lua). A byte order mark that
--- starts the source is dropped in every type: it is no indentation.
---
--- `%%` may be text too. It starts a comment only at the start of a statement or after white space, and
--- not in quotes, brackets, bars or the text of a link (`A -- 50 %% off --> B`) that are closed after it:
--- `100%%` and `A[50 %% off]` stay whole. In a state diagram, whose `{` and `--` are statements and open no text,
--- it starts one anywhere but in quotes and in the text after a `:`; in a note of several lines, whose lines are
--- all text, only at the start of a line. In ER and class diagrams only quotes hold text:
--- their brackets, bars and dashes are those of the relations (`A ||--o{ B`, `A <|-- B`), which nothing closes.
--- In a C4 diagram the brackets of a macro hold text too, but not the braces of a boundary.
--- In an architecture diagram quotes, `'` too, and brackets hold text, but not its lines (`a:R -- L:b`).
--- In a use case and a sankey diagram only comments on a line of their own are taken out: their parsers, which know
--- where a statement ends and what is a label, a stereotype or a name, skip those after a statement.
--- In a kanban board only directives are taken out: its parser knows which lines are in the text of an item.
--- In a git graph, a packet or a cynefin diagram and a pie chart only quotes hold text, `'` too, with escapes and over
--- several lines.
--- In a quadrant chart only double quotes hold text, over several lines, and none do in a title.
--- In a treemap quotes of both kinds do, over several lines and without escapes.
--- In an Ishikawa diagram, whose lines are all text, only comments on a line of their own are taken out, or right after
--- the first word, and `accTitle` and `accDescr` are text too.
--- In a JSON or a YAML diagram nothing is taken out below the line of the keyword: its parser, which knows where the
--- strings are, skips what is around the value. In an event modeling, a railroad and a ZenUML diagram, an XY and a radar
--- chart, a wardley map, a Venn and a `c4-beta` diagram only directives of several lines are taken out after the keyword,
--- in quotes too: their parsers skip comments and the directives of one line.
--- In a treeView diagram single quotes hold text too, where a word may start.
--- In an agentflow all in metadata, `@{ … }`, is text, and in a mindmap all in the brackets of a node, quoted or not, but
--- a line that starts with `%%`: both may go on over several lines. Directives are taken out there too.
--- In a class diagram backticks hold text too, as do the braces of a class: closed on their line, all of it, and
--- otherwise the lines below the `{`, where a comment is only at the start of a line and `accTitle` is a member.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Blanks = require("mermaid_text.blanks")
local Styling = require("mermaid_text.styling")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local M = {}

---The source of a diagram, read.
---@class mermaid_text.Source
---@field lines string[] its lines, as many as were given; what every type skips is blank
---@field raw string[] its lines as they were given, without a byte order mark at their start
---@field left_out table<integer, boolean> those of its blank lines that are no part of the text they are in, by their
---number: all but one of the lines that a directive goes on over, and in a mindmap's node or a note of a state diagram a
---comment, with the blank lines right above it
---@field title? string the `title` of its front matter, on one line
---@field word string the word it starts with, as it is written
---@field lnum integer the line of that word

---What `find_skipped()` finds: a directive, a comment (or a text for screen readers) that ends with its
---line, or the start of an `accDescr` block. Not skipped, but read in another way: a text that may go on over lines.
---@alias mermaid_text.source.Skipped "directive"|"line"|"block"|"text"

---The texts that may go on over lines in which `%%` is text: the metadata of an agentflow, `@{ … }`, and what is in the
---brackets of a node of a mindmap.
---@alias mermaid_text.source.Texts "metadata"|"shape"

---What closes the text that a character, or the first part of a link, opens.
---@type table<string, string>
local CLOSERS = {
  ['"'] = '"',
  ["'"] = "'",
  ["`"] = "`",
  ["|"] = "|",
  ["["] = "]",
  ["("] = ")",
  ["{"] = "}",
  ["--"] = "--",
  ["-."] = ".-",
  ["=="] = "==",
}

---Where a line is: before the first word of the diagram or on its line, among the statements of a diagram, among those
---of an ER diagram, among those of a C4 diagram, among those of a use case or a sankey diagram, among the
---items of a kanban board, among the statements of an architecture diagram, among the names of a treeView diagram, among those of a class diagram, on a line that starts in
---the braces of a class, among those of a state diagram, in a note of several lines of one, among the statements of a git
---graph, among those of a packet diagram, among those of a cynefin diagram, among those of a pie chart, among those
---of a quadrant chart, among those of a treemap, among the lines of an Ishikawa diagram, or among those of a JSON, a YAML,
---an event modeling, a railroad or a ZenUML diagram, an XY or a radar chart, a wardley map, a Venn or a `c4-beta` diagram.
---@alias mermaid_text.source.Place "header"|"body"|"quotes"|"macros"|"services"|"usecases"|"cards"|"names"|"classes"|"members"|"states"|"note"|"commits"|"fields"|"domains"|"slices"|"points"|"tiles"|"causes"|"values"

---The first words of the diagrams whose lines are not read as those of a "body", by their place.
---@type table<mermaid_text.source.Place, string[]>
local PLACE_WORDS = {
  quotes = { "erDiagram" },
  macros = { "C4Context", "C4Container", "C4Component", "C4Dynamic", "C4Deployment" },
  services = { "architecture" },
  usecases = { "usecase", "sankey" },
  cards = { "kanban" },
  names = { "treeView" },
  classes = { "classDiagram", "classDiagram-v2" },
  states = { "stateDiagram", "stateDiagram-v2" },
  commits = { "gitGraph", "gitGraph:" },
  fields = { "packet" },
  domains = { "cynefin", "cynefin:", "cynefin-beta:" },
  slices = { "pie" },
  points = { "quadrantChart" },
  tiles = { "treemap" },
  causes = { "ishikawa" },
  values = {
    "json",
    "yaml",
    "eventmodeling",
    "railroad",
    "railroad-ebnf",
    "railroad-abnf",
    "railroad-peg",
    "zenuml",
    "xychart",
    "radar",
    "wardley",
    "venn",
    "c4-beta",
  },
}

---The first words of the diagrams that have texts in which `%%` is text, by the kind of the texts.
---@type table<mermaid_text.source.Texts, string[]>
local TEXT_WORDS = { metadata = { "agentflow" }, shape = { "mindmap" } }

---Those of the diagrams whose first statement may be on the line of the word, which their parsers read whole.
---@type string[]
local WHOLE_LINE_WORDS = {
  "eventmodeling",
  "railroad",
  "railroad-ebnf",
  "railroad-abnf",
  "railroad-peg",
  "zenuml",
  "xychart",
  "radar",
  "wardley",
  "venn",
  "c4-beta",
}

-- U+FEFF in UTF-8.
local BYTE_ORDER_MARK = "\239\187\191"

---Those of the types whose grammar has all the white space of lua/mermaid_text/blanks.lua between words. The others have
---less of it, which their parsers know.
---@type string[]
local BLANK_WORDS = {
  "flowchart",
  "graph",
  "swimlane",
  "sequenceDiagram",
  "stateDiagram",
  "stateDiagram-v2",
  "classDiagram",
  "classDiagram-v2",
  "requirementDiagram",
  "block",
  "C4Context",
  "C4Container",
  "C4Component",
  "C4Dynamic",
  "C4Deployment",
  "agentflow",
  "mindmap",
  "kanban",
  "timeline",
  "journey",
  "ishikawa",
  "eventmodeling",
  "xychart",
  "gantt",
  "quadrantChart",
}

---The words of the statements of a git graph that have texts in quotes. In a title, an apostrophe opens none.
---@type table<string, boolean>
local COMMIT_WORDS =
  { commit = true, branch = true, checkout = true, switch = true, merge = true, ["cherry-pick"] = true }

---The places where only quotes hold text, which may be on several lines, and where a statement may be on the line of the
---first word.
---@type mermaid_text.source.Place[]
local QUOTED_PLACES = { "commits", "fields", "domains", "slices" }

---The places whose rules hold on the line of the first word too.
---@type mermaid_text.source.Place[]
local WHOLE_PLACES = { "commits", "fields", "domains", "slices", "cards", "points", "tiles" }

---Those whose parsers read the quotes of attributes in the whole text, as a tag may be on several lines.
---As in Mermaid, that is before the comments are taken out: a tag may start in one.
---@type mermaid_text.source.Place[]
local TAGGED_PLACES = { "fields", "domains", "slices", "points", "tiles" }

---Where the reading of a git graph, a packet or a cynefin diagram, a pie or a quadrant chart or a treemap is, whose quoted
---texts may be on several lines.
---@class mermaid_text.source.Quotes
---@field wide boolean whether the source may have a blank that Lua's `%s` does not find: without one, all types read it alike
---@field blanks boolean whether it has, and its type has all the white space of lua/mermaid_text/blanks.lua
---@field allowed boolean whether a quote opens a text in what is being read: a statement, or in a cynefin diagram a line
---@field open? string the quote that opened the text being read, or in a treemap the `;` that ends it, or in a kanban
---board what closes it, or where in metadata the reading is
---@field texts? mermaid_text.source.Texts in an agentflow and a mindmap, until a text that nothing closes
---@field root? integer the characters of white space before the root of a mindmap, when it is read
---@field inside table<integer, boolean> the lines that start in a text, of which a blank line above them would be part;
---false for those in metadata
---@field comments table<integer, boolean> the lines in a mindmap's node or a note of a state diagram that were comments

-- The characters `find_skipped()` stops at.
local STOPS = '["%%;#|%[%({%-=]'
-- The ones of a place that has its own.
---@type table<mermaid_text.source.Place, string>
local PLACE_STOPS = {
  classes = '["`%%;#{]',
  macros = '["%%;#%(]',
  services = "[\"'%%;#%[%({]",
  names = "[\"'%%;#|%[%({%-=]",
}
-- Those before the text of a statement in a state diagram.
local STATE_STOPS = '["%%;#:]'

---YAML's ways to write no value: no title.
---@type table<string, boolean>
local NO_TITLE = { ["~"] = true, null = true, ["false"] = true }

---Whether `word`, the first of a diagram, is one of `keywords`. A keyword with `-beta` after it is
---another name of it, for every type.
---@param word string
---@param keywords string[]
---@return boolean
function M.is_keyword(word, keywords)
  return util.contains(keywords, word) or util.contains(keywords, (word:gsub("%-beta$", "")))
end

-- More bytes than any first word of a diagram has with the blank after it. No more are looked at for it: many directives
-- without a plain space between them are one word, looked at for each of them.
local WORD_LENGTH = 40

---The word that `text` starts with, to a plain space or a `;`. The keyword of a cynefin diagram ends with its `:`, and
---before a comment, as those of a pie chart, a quadrant, an XY and a radar chart, a wardley map and a Venn diagram do. A
---`:` may follow the one of a radar chart, and is not part of it. That of a treemap also ends before a name.
---@param text string without white space before it
---@return string|nil
local function plain_word(text)
  return text:match("^cynefin[%w%-]*:")
    or text:match("^(cynefin[%w%-]*)%%%%")
    or text:match("^(pie[%w%-]*)%%%%")
    or text:match("^(quadrantChart[%w%-]*)%%%%")
    or text:match("^(xychart[%w%-]*)%%%%")
    or text:match("^(c4%-beta[%w%-]*)%%%%")
    or text:match("^(radar[%w%-]*)%%%%")
    or text:match("^(radar[%w%-]*)[:\194\227]")
    or text:match("^(wardley[%w%-]*)%%%%")
    or text:match("^(treemap[%w%-]*)[\"'%%]")
    or text:match("^(venn[%w%-]*)%%%%")
    or text:match("^(venn[%w%-]*)[\194\227]")
    or text:match("^[^%s;]+")
end

---The first word in `text`. Any blank ends the keyword of a type that has all of them between its words.
---@param text string without white space before it
---@return string|nil
local function first_word(text)
  local word = plain_word(text)
  local cut = word and Blanks.mask(word):match("^%S+")
  return cut and M.is_keyword(cut, BLANK_WORDS) and cut or word
end

---Whether the lines of a diagram of `word` are read with all the white space of lua/mermaid_text/blanks.lua.
---@param word string|nil
---@param wide boolean see mermaid_text.source.Quotes
---@return boolean
local function has_blanks(word, wide)
  return wide and word ~= nil and M.is_keyword(word, BLANK_WORDS)
end

---`text` with plain spaces for the blanks at `pos` and after each directive that follows them, one for each. Before the
---first word of a diagram they are white space in every type, whose parser reads that line again. All at once, as a line
---may start with many directives.
---@param text string
---@param pos integer
---@return string
local function plain_start(text, pos)
  local pieces = { text:sub(1, pos - 1) }
  while true do
    local start = Blanks.skip(text, pos)
    pieces[#pieces + 1] = Blanks.spaced(text:sub(pos, start - 1))
    local after = Text.after_directive(text, start)
    if not after then
      pieces[#pieces + 1] = text:sub(start)
      return table.concat(pieces)
    end
    pieces[#pieces + 1] = text:sub(start, after - 1)
    pos = after
  end
end

---The position of the first character at `pos` or after it that is no white space, no-break spaces
---included; after the end of `line` when there is none.
---@param line string
---@param pos integer
---@return integer
local function skip_spaces(line, pos)
  -- Most often none is there: told by one byte.
  local byte = line:byte(pos)
  if byte and byte > 32 and byte < 128 then
    return pos
  end
  while true do
    pos = line:match("^%s*()", pos)
    if line:sub(pos, pos + #Text.NBSP - 1) ~= Text.NBSP then
      return pos
    end
    pos = pos + #Text.NBSP
  end
end

---`text` without the white space at its end, no-break spaces included. The white space at its start stays:
---it is the structure of some types.
---@param text string
---@param blanks? boolean whether the type has all the white space of lua/mermaid_text/blanks.lua
---@return string
local function trim_end(text, blanks)
  if blanks then
    local start = Blanks.skip(text, 1)
    return start > #text and "" or text:sub(1, start - 1) .. Blanks.strip(text)
  end
  local kept = Text.trim(text)
  if kept == "" then
    return ""
  end
  return text:sub(1, skip_spaces(text, 1) - 1) .. kept
end

---The position after the text that `opener` at `pos` opens, or nil when nothing closes it. In
---brackets and links, and in bars around a quoted text, what is quoted closes nothing.
---@param line string
---@param pos integer
---@param opener string a key of CLOSERS
---@return integer|nil
local function after_closed(line, pos, opener)
  local closer = CLOSERS[opener]
  local from = pos + #opener
  local found = line:find(closer, from, true)
  if opener == '"' or opener == "'" or opener == "`" or (opener == "|" and line:sub(from, from) ~= '"') then
    return found and found + 1
  end
  while found do
    local quote = line:find('"', from, true)
    local close = quote and quote < found and line:find('"', quote + 1, true)
    if not close then
      -- The last part of a link may be longer: `-- text ---->`.
      return #opener > 1 and line:match("^[%-=]*()", found + #closer) or found + #closer
    end
    from = close + 1
    if found < from then
      found = line:find(closer, from, true)
    end
  end
end

---The position after the text at `pos` in an architecture diagram, or nil when none that is closed starts there:
---`'text'` and `"text"`, in which `\` escapes a quote, and which may be all there is between brackets.
---@param line string
---@param pos integer
---@return integer|nil
local function after_label(line, pos)
  local bracket = line:sub(pos, pos) == "["
  local first = bracket and pos + 1 or pos
  local quote = line:match("^[\"']", first)
  local found = quote and line:find("[" .. quote .. "\\]", first + 1)
  while found and line:sub(found, found) == "\\" do
    found = line:find("[" .. quote .. "\\]", found + 2)
  end
  if found and (not bracket or line:sub(found + 1, found + 1) == "]") then
    return found + (bracket and 2 or 1)
  end
  -- Without a quote right before its end, the text in brackets ends at the first one.
  return bracket and line:match("^%[[^%[%]]*%]()", pos) or nil
end

---The position after the text that `opener` at `pos` opens, or nil when nothing closes it.
---@param line string
---@param pos integer
---@param opener string
---@param place mermaid_text.source.Place
---@return integer|nil
local function after_text(line, pos, opener, place)
  if place == "services" and opener:find("^[%[\"']$") then
    return after_label(line, pos)
  end
  return after_closed(line, pos, opener)
end

---Where a line is that starts at `start`: in an architecture and an Ishikawa diagram the first statement or text may be
---on the line of the first word.
---@param line string
---@param start integer
---@param place mermaid_text.source.Place
---@return mermaid_text.source.Place
local function place_on_line(line, start, place)
  if place == "header" then
    local word = line:sub(start, start + WORD_LENGTH - 1):match("^[^%s;]*")
    for _, name in ipairs({ "services", "causes" }) do
      if M.is_keyword(word, PLACE_WORDS[name]) then
        return name
      end
    end
  end
  return place
end

---Whether the `'` at `pos` is an apostrophe: not at the start of a line or a word, nor after a connector (`├──`).
---@param line string
---@param pos integer
---@param start integer where the text of the line starts
---@return boolean
local function is_apostrophe(line, pos, start)
  return pos > start and not line:find("^[%s;]", pos - 1) and not line:find("^\226\148[\128-\191]", pos - 3)
end

---Whether `char` at `pos` opens no text though it is one that may: a bracket, bar or dash of a relation in an ER
---diagram, or an apostrophe in a treeView or an architecture diagram.
---@param line string
---@param char string
---@param pos integer
---@param start integer where the text of the line starts
---@param place mermaid_text.source.Place
---@param icon? integer|false see icon_place()
---@return boolean
local function opens_nothing(line, char, pos, start, place, icon)
  if char ~= "'" then
    return place == "quotes" and char ~= '"'
  elseif place == "names" then
    return is_apostrophe(line, pos, start)
  end
  return pos ~= icon
end

---Where the text in place of an icon may start in a statement of an architecture diagram: `service a 'text'`. Only
---there and after a `[` does a `'` quote, as an apostrophe may be in any other text.
---@param line string
---@param start integer where the statement starts, or the word of the diagram before it
---@param place mermaid_text.source.Place
---@return integer|nil
local function icon_place(line, start, place)
  if place ~= "services" then
    return nil
  end
  -- No copy is made without the no-break spaces, as this is asked after each directive of a line.
  local word = line:match("^architecture%S*", start) or ""
  local pos = skip_spaces(line, start + (word:find(Text.NBSP, 1, true) or #word + 1) - 1)
  local after = line:match("^service()", pos)
  local name = after and skip_spaces(line, after)
  if not name or name == after then
    return nil
  end
  after = line:match("^[%w_][%w_%-]*()", name)
  if not after then
    return nil
  end
  local class = line:match("^:::()", skip_spaces(line, after))
  return skip_spaces(line, class and line:match("^[%w_%-,]+()", skip_spaces(line, class)) or after)
end

---Whether the `;` at `pos` ends an entity code (`#59;`), not a statement. Three or six hex digits after a
---`:` are a color (`fill:#bbf;`).
---@param line string
---@param pos integer
---@return boolean
local function ends_entity(line, pos)
  local start = pos - 1
  while line:find("^%w", start) and start > 0 do
    start = start - 1
  end
  if start < 1 or start == pos - 1 or line:sub(start, start) ~= "#" then
    return false
  end
  local digits = pos - start - 1
  local color = line:find("^:#%x+;", start - 1) and (digits == 3 or digits == 6)
  return not color
end

---The text for screen readers that starts at `pos`, if there is one. Its word is read in any case, as in
---sequence diagrams.
---@param line string
---@param pos integer
---@return "line"|"block"|nil what
---@return integer|nil after the position after the `{` of a block
local function accessibility(line, pos)
  local word, sign_pos = line:match("^(%a+)()", pos)
  word = word and word:lower()
  if word ~= "acctitle" and word ~= "accdescr" then
    return nil
  end
  sign_pos = skip_spaces(line, sign_pos)
  local sign = line:sub(sign_pos, sign_pos)
  if sign == ":" then
    return "line"
  elseif sign == "{" and word == "accdescr" then
    return "block", sign_pos + 1
  end
end

M.accessibility = accessibility

---The first comment or directive in `line` of a note, or of the members of a class. Only at the start of its line is a
---`%%` a comment, not after a directive that has text before it.
---@param line string
---@param from integer where what is left of the line starts
---@param at_start boolean whether nothing is kept of what was before `from`
---@return mermaid_text.source.Skipped|nil what
---@return integer|nil first
---@return integer|nil after for a directive: the position after its opening part
local function find_skipped_in_note(line, from, at_start)
  local start = skip_spaces(line, from)
  if at_start and line:find("^%%%%", start) and line:sub(start + 2, start + 2) ~= "{" then
    return "line", start
  end
  local pos, last = line:find("%%{", start, true)
  if pos and last then
    return "directive", pos, last + 1
  end
end

---Whether a line of a state diagram, without its comment, starts a note that goes on over the lines below: one
---without a text after a `:` on the line.
---@param line string
---@return boolean
local function opens_note(line)
  local text = Blanks.mask(line):lower()
  local from = 1
  while from do
    local after = text:match('^%s*note%s+left%s+of%s+[^%s:%-{};"]+()', from)
      or text:match('^%s*note%s+right%s+of%s+[^%s:%-{};"]+()', from)
    if after then
      return not text:find("^%s*:%s*%S", after)
    end
    from = text:match("[;{}]()", from)
  end
  return false
end

-- The name of a class or a namespace, and what may be between it and the `{`, in this order: a type parameter, a class
-- of styles, a label, a class of styles again and an annotation. What lua/mermaid_text/class.lua reads.
local CLASS_NAME = "^[%w_\128-\255][%w_%.%-\128-\255]*()"
local CLASS_PARTS = {
  "^%s*~[^~]*~()",
  "^%s*:::%s*[%w_\128-\255][%w_%.%-\128-\255]*()",
  '^%s*%[%s*"[^"]*"%s*%]()',
  "^%s*:::%s*[%w_\128-\255][%w_%.%-\128-\255]*()",
  "^%s*<<[^<>]*>>()",
}

---The position after the `{` of the statement `keyword` at `pos`, or nil when there is no such statement.
---@param text string
---@param pos integer
---@param keyword "class"|"namespace"
---@return integer|nil
local function after_brace(text, pos, keyword)
  local name = text:match("^%s*" .. keyword .. "%f[^%w_\128-\255]%s*()", pos)
  local after = name and (text:match("^`[^`]+`()", name) or text:match(CLASS_NAME, name))
  if not after then
    return nil
  end
  for _, part in ipairs(CLASS_PARTS) do
    after = text:match(part, after) or after
  end
  return text:match("^%s*{()", after)
end

---The braces of classes on a line of a class diagram, also after the `{` of a namespace.
---@param line string with plain spaces for its blanks, see `mask()` of lua/mermaid_text/blanks.lua
---@param from integer where to look from
---@return table<integer, integer> closed the position of the `}`, by the one of the `{`, of those closed on the line
---@return boolean open whether the line ends in the braces of a class
local function find_members(line, from)
  local closed = {}
  local pos = from
  while true do
    local after = after_brace(line, pos, "class")
    if after then
      local brace = line:find("[{}]", after)
      if not brace or line:sub(brace, brace) == "{" then
        return closed, true
      end
      closed[after - 1] = brace
      after = brace + 1
    else
      after = after_brace(line, pos, "namespace")
      if not after then
        return closed, false
      end
    end
    pos = after
  end
end

---Whether white space or a `;` is before `pos`, where a `%%` then starts a comment, or one of the characters that end a
---statement in a C4 diagram, or the quote that ends a name in a treeView diagram.
---@param line string
---@param pos integer
---@param place mermaid_text.source.Place
---@return boolean
local function after_statement(line, pos, place)
  if place == "macros" and line:find("^[%){}]", pos - 1) then
    return true
  end
  if place == "names" and line:find("^[\"']", pos - 1) then
    return true
  end
  return line:find("^[%s;]", pos - 1) ~= nil or line:sub(pos - #Text.NBSP, pos - 1) == Text.NBSP
end

---The position after the bracket of a mindmap's node at `pos`, or nil when there is none. `[` and `{{` only open a text,
---`]` and `}}` only close one, and the others do both.
---@param text string
---@param pos integer
---@return integer|nil
local function after_bracket(text, pos)
  return text:match("^[%[%]]()", pos)
    or text:match("^{{()", pos)
    or text:match("^}}()", pos)
    or text:match("^%)%)?()", pos)
    or text:match("^%([%(%-]?()", pos)
    or text:match("^%-%)()", pos)
end

---Where the text of a node starts in `line` of a mindmap: after its first bracket. An icon, a class and a line of
---styling have none.
---@param line string
---@param masked string `line` with plain spaces for its blanks, see `mask()` of lua/mermaid_text/blanks.lua
---@param from integer where what is left of the line starts
---@param root? integer the indentation of the root, when it is above the line
---@return integer|nil
local function shape_text(line, masked, from, root)
  -- The indentation counts in characters.
  local start, indent = Blanks.skip(line, from)
  local pos = masked:find("[%[%]%(%){}]", start)
  if
    not pos
    or masked:find("^[%]}]", pos)
    or masked:find("^:::", start)
    or masked:find("^::[iI][cC][oO][nN]%(", start)
    or Styling.is_mindmap_statement(masked, start, root ~= nil and indent <= root)
  then
    return nil
  end
  return after_bracket(masked, pos)
end

---The indentation of the root of a mindmap, when it starts on `line`.
---@param line string as it is read
---@param has_word boolean whether the word of the diagram is on it
---@return integer|nil
local function root_indent(line, has_word)
  local after = has_word and Blanks.mask(line):match("^%s*[^%s;]+;?()") or 1
  local text, indent = Blanks.strip(line:sub(after))
  if text ~= "" and not text:find("^:::") and not Styling.is_mindmap_statement(Blanks.mask(text), 1, false) then
    return indent
  end
end

---Where the reading of a text that may go on over lines is: at its start, in what no quotes are around, in quotes, in a
---markdown string, in an HTML tag in quotes, after the quotes and before the bracket that closes a shape, after them where
---something else is, such as a comment, or where no text of a shape can go on.
---@alias mermaid_text.source.TextState "start"|"plain"|"quoted"|"markdown"|"tag"|"closing"|"unbracketed"|"wrong"

---Whether an HTML tag starts at `pos` of `line`, in a text in double quotes in metadata, whose attributes do not end that
---text: the same tags as in lua/mermaid_text/metadata.lua.
---@param line string line `lnum`, or what is kept of it
---@param pos integer
---@param lines string[]
---@param lnum integer
---@param left_out? fun(lnum: integer): boolean whether a line below is no part of the text
---@return boolean
local function is_quoted_tag(line, pos, lines, lnum, left_out)
  local tag = Text.open_tag(line, pos, lines, lnum, left_out)
  return tag ~= nil and Text.mark_attributes(Text.without_directives(tag)) ~= nil
end

---Look for the `}` that ends metadata. As in Mermaid, only double quotes hide one, and those around the attributes of a
---tag in quotes are none.
---@param text string
---@param state mermaid_text.source.TextState
---@param pos integer
---@param is_tag fun(pos: integer): boolean whether the `<` at `pos` of `text`, in quotes, starts a tag
---@return integer|nil after the position after it
---@return mermaid_text.source.TextState state at the end of `text`, when it has none
local function after_metadata(text, state, pos, is_tag)
  while true do
    local found = text:find(state == "tag" and ">" or state == "quoted" and '["<]' or '["}]', pos)
    if not found then
      return nil, state
    end
    pos = found + 1
    local char = text:sub(found, found)
    if char == "}" then
      return pos, state
    elseif char == "<" then
      state = is_tag(found) and "tag" or state
    elseif char == ">" then
      state = "quoted"
    else
      state = state == "quoted" and "plain" or "quoted"
    end
  end
end

---The position after the metadata of a node when it ends on its line and has no directive in it.
---@param line string
---@param pos integer after its `@{`
---@return integer|nil
local function after_whole_metadata(line, pos)
  local after = after_metadata(line, "start", pos, function(found)
    -- One that may go on over lines does not end here: read_open_text() has the lines.
    return not line:find("[<>]", found + 1) or is_quoted_tag(line, found, {}, 1)
  end)
  return after and not line:sub(pos, after - 1):find("%%{", 1, true) and after or nil
end

---Look for the end of the text of a mindmap's node, after the bracket that closes it. Any one closes any other.
---@param text string
---@param state mermaid_text.source.TextState
---@param pos integer
---@return integer|nil after the position after it
---@return mermaid_text.source.TextState state at the end of `text`, when it has none
local function after_shape(text, state, pos)
  if state == "start" and pos <= #text then
    local after = text:match('^"`?()', pos)
    state = not after and "plain" or after == pos + 1 and "quoted" or "markdown"
    pos = after or pos
  end
  if state == "quoted" or state == "markdown" then
    local closer = state == "markdown" and '`"' or '"'
    local found = text:find(state == "markdown" and '["`]' or '"', pos)
    if not found then
      return nil, state
    elseif text:sub(found, found + #closer - 1) ~= closer then
      return nil, "wrong"
    end
    state, pos = "closing", found + #closer
  end
  if state == "closing" then
    pos = Blanks.skip(text, pos)
  else
    pos = text:find("[%)%]%(}]", pos) or #text + 1
  end
  if pos > #text then
    return nil, state
  end
  local after = not text:find("^[%[{]", pos) and after_bracket(text, pos) or nil
  return after, after and state or state == "closing" and "unbracketed" or "wrong"
end

---@type table<mermaid_text.source.Texts, fun(text: string, state: mermaid_text.source.TextState, pos: integer, is_tag: fun(pos: integer): boolean): integer|nil, mermaid_text.source.TextState>
local AFTER_TEXT = { metadata = after_metadata, shape = after_shape }

---The first thing in what is left of `line`, one of statements, that draws nothing in any type.
---@param line string
---@param from integer where what is left of the line starts
---@param place mermaid_text.source.Place a text for screen readers comes after the first word
---@param metadata? boolean whether an `@{` opens a text: one that does not end on the line is found too
---@param inside? boolean whether `from` is after a text, in a statement
---@return mermaid_text.source.Skipped|nil what
---@return integer|nil first where it starts; for a text, after its opening part
---@return integer|nil after for a directive and a block: the position after its opening part
local function find_skipped(line, from, place, metadata, inside)
  local start = skip_spaces(line, from)
  if place ~= "header" and not inside then
    local what, after = accessibility(line, start)
    if what then
      return what, start, after
    end
  end
  place = place_on_line(line, start, place)
  -- Looked for at the first `'`, as a line of many directives is searched once for each.
  ---@type integer|false|nil
  local icon
  -- The characters that nothing closes from here on: not looked for again, so that a long line of them
  -- does not take quadratic time.
  ---@type table<string, boolean>
  local unclosed = {}
  -- Whether a `#` that starts no entity code and no color was seen: in sequence diagrams it starts a comment,
  -- in which no statement does.
  local hashed = false
  -- Whether this is before the text of a statement in a state diagram, where any `%%` starts a comment.
  local bare = place == "states"
  -- The braces of classes, whose members are text: looked for at the first `{`, as a line of many directives is
  -- searched once for each.
  ---@type table<integer, integer>|nil
  local members
  local stops = PLACE_STOPS[place] or STOPS
  local pos = line:find(bare and STATE_STOPS or stops, start)
  while pos do
    local char = line:sub(pos, pos)
    local next_pos = pos + 1
    if char == "%" then
      if line:sub(pos + 1, pos + 1) == "%" then
        if (pos == start and not inside) or bare or after_statement(line, pos, place) then
          if line:sub(pos + 2, pos + 2) == "{" then
            return "directive", pos, pos + 3
          end
          return "line", pos
        end
        next_pos = pos + 2
      end
    elseif char == "#" then
      hashed = hashed or not (line:find("^#%w+;", pos) or line:find("^[:,]#%x", pos - 1))
    elseif char == ":" then
      -- `:::` gives a class, a `:` a text.
      local class = line:sub(pos, pos + 2) == ":::"
      bare, next_pos = class, class and pos + 3 or next_pos
    elseif metadata and line:find("^@{", pos - 1) then
      local after = after_whole_metadata(line, pos + 1)
      if not after then
        return "text", pos + 1
      end
      next_pos = after
    elseif char == "{" and place == "classes" then
      members = members or find_members(line, from)
      next_pos = members[pos] or next_pos
    elseif char == ";" then
      bare = place == "states" and (bare or not ends_entity(line, pos))
      local statement = skip_spaces(line, pos + 1)
      local what, after = accessibility(line, statement)
      if what and not hashed and not ends_entity(line, pos) then
        return what, statement, after
      end
    else
      ---@type string|nil
      local opener = char
      if char == "-" or char == "=" then
        -- The dashes or equals signs of a line are read together: `---` opens nothing. Nor does a line with
        -- a head after it (`-->`, `--x`, `--)`).
        local run = line:match("^%" .. char .. "+%.?", pos)
        next_pos = pos + #run
        opener = CLOSERS[run] and line:find("^[^>)ox%.%-=]", next_pos) and run or nil
      end
      if char == "'" and icon == nil then
        icon = icon_place(line, start, place) or false
      end
      if opens_nothing(line, char, pos, start, place, icon) then
        opener = nil
      end
      if opener and not unclosed[opener] then
        local after = after_text(line, pos, opener, place)
        unclosed[opener] = not after
        next_pos = after or next_pos
      end
    end
    pos = line:find(bare and STATE_STOPS or stops, next_pos)
  end
end

---The first thing in what is left of `line` that draws nothing in any type, or before it a text that may go on over lines.
---@param line string
---@param masked string `line` as its syntax is matched, see shape_text(); `line` itself in a type with fewer blanks
---@param from integer where what is left of the line starts
---@param place mermaid_text.source.Place
---@param texts mermaid_text.source.Texts|nil
---@param inside boolean whether `from` is after a text, in a statement
---@param at_start boolean whether nothing is kept of what was before `from`
---@param root? integer see shape_text()
---@return mermaid_text.source.Skipped|nil what
---@return integer|nil first
---@return integer|nil after
local function find_skipped_or_text(line, masked, from, place, texts, inside, at_start, root)
  if place == "note" or place == "members" then
    local what, first, after = find_skipped_in_note(masked, from, at_start)
    local close = place == "members" and what ~= "line" and masked:find("}", from, true)
    if not close or (first and first < close) then
      return what, first, after
    end
    -- Statements again after the brace.
    return find_skipped(masked, close + 1, "classes")
  end
  local what, first, after = find_skipped(masked, from, place, texts == "metadata", inside)
  local text = texts == "shape" and shape_text(line, masked, from, root)
  if text and (not first or first >= text) then
    return "text", text
  end
  return what, first, after
end

---The first thing in what is left of `line` of a use case or a sankey diagram that draws nothing in any type. Only a directive may be
---anywhere: a comment and a text for screen readers are lines of their own.
---@param line string
---@param from integer where what is left of the line starts
---@param at_start boolean whether nothing is kept of what was before `from`
---@return mermaid_text.source.Skipped|nil what
---@return integer|nil first
---@return integer|nil after for a directive and a block: the position after its opening part
local function find_skipped_in_use_cases(line, from, at_start)
  if at_start then
    local start = skip_spaces(line, from)
    local what, after = accessibility(line, start)
    if what then
      return what, start, after
    end
  end
  return find_skipped_in_note(line, from, at_start)
end

---The first thing in what is left of `line` of an Ishikawa diagram that draws nothing in any type: a comment on a line of its own, or a
---directive anywhere.
---@param line string
---@param from integer where what is left of the line starts, after the first word of the diagram
---@param at_start boolean whether only white space is kept of what was before `from`
---@return mermaid_text.source.Skipped|nil what
---@return integer|nil first
---@return integer|nil after for a directive: the position after its opening part
local function find_skipped_in_causes(line, from, at_start)
  local start = Blanks.skip(line, from)
  if at_start and line:find("^%%%%", start) and line:sub(start + 2, start + 2) ~= "{" then
    return "line", start
  end
  local pos, last = line:find("%%{", start, true)
  if pos and last then
    return "directive", pos, last + 1
  end
end

-- The most parts that what is before the first statement of a line has: `gitGraph`, `:`, `LR` and `:`.
local HEADER_PARTS = 4

---Where the first statement may be in `text` from `from` on, the start of a line of a git graph, a packet or a cynefin
---diagram: after its white space, and after the keyword and, in a git graph, the direction on the line that has them.
---@param text string
---@param from integer
---@param place mermaid_text.source.Place
---@return integer
local function after_header(text, from, place)
  if place == "fields" then
    local first = Text.skip_blanks(text, from)
    local after = text:match("^packet[%w%-]*%s*;()", first) or text:match("^packet[%w%-]*()", first)
    return (Text.skip_blanks(text, after or first))
  elseif place == "domains" then
    local first = Text.skip_blanks(text, from)
    return (Text.skip_blanks(text, text:match("^cynefin[%w%-]*:?()", first) or first))
  elseif place == "slices" then
    local first = Text.skip_blanks(text, from)
    first = Text.skip_blanks(text, text:match("^pie[%w%-]*()", first) or first)
    return (Text.skip_blanks(text, text:match("^showData()", first) or first))
  end
  local start = skip_spaces(text, from)
  start = text:match("^gitGraph[%w%-]*%s*:?%s*()", start) or start
  return text:match("^[LTB][RBT]%s*:%s*()", start) or start
end

---Where the first text in quotes or comment may be in a part of a line of a cynefin diagram that has no quotes before it, or
---the title or a text for screen readers, which go on to the end of the line. The names of classes and icons are left out:
---they may have an apostrophe or the word of a title in them.
---@param line string
---@param pos integer
---@return integer|nil found
---@return "title"|"accessibility"|nil what nil for a quote or a `%`
local function find_in_domains(line, pos)
  while true do
    local found = line:find("[\"'%%:at]", pos)
    if not found then
      return nil
    end
    local char = line:sub(found, found)
    pos = found + 1
    if char == ":" then
      pos = math.max(pos, (Text.skip_decorations(line, found)))
    elseif char == "t" then
      if line:find("^title%f[%z%s\194\227]", found) then
        return found, "title"
      end
    elseif char == "a" then
      if line:find("^acc[TD]%l%l%l%l%f[%A]", found) and accessibility(line, found) then
        return found, "accessibility"
      end
    else
      return found
    end
  end
end

---The first thing in what is left of `line` of a git graph, a packet or a cynefin diagram or a pie chart that draws nothing in any type. Only
---quotes hold text there, double or single ones, with a `\` before a quote that is part of it.
---@param line string as with_quoted_attributes() gives it, but in a git graph
---@param from integer where what is left of the line starts
---@param kept string[] what is kept of what was before `from`, in pieces
---@param quotes mermaid_text.source.Quotes changed in place
---@param place mermaid_text.source.Place
---@return mermaid_text.source.Skipped|nil what
---@return integer|nil first
---@return integer|nil after for a directive and a block: the position after its opening part
local function find_skipped_after_quotes(line, from, kept, quotes, place)
  local before = #kept <= HEADER_PARTS and table.concat(kept) or nil
  if not quotes.open and before and after_header(before, 1, place) > #before then
    local statement = after_header(line, from, place)
    local start = place ~= "commits" and statement or skip_spaces(line, from)
    local what, after = accessibility(line, start)
    if what then
      return what, start, after
    end
    if place == "fields" then
      -- Those that start with a number have a label. In a title, an apostrophe opens none.
      quotes.allowed = line:find("^[%d%+]", statement) ~= nil
    elseif place == "slices" then
      -- Those that start with their label.
      quotes.allowed = line:find("^[\"']", statement) ~= nil
    elseif place == "domains" then
      quotes.allowed = not Text.STYLING_WORDS[line:match("^%a*", (Text.skip_decorations(line, statement)))]
    else
      quotes.allowed = COMMIT_WORDS[line:match("^[%w_%-]+", statement)] or false
    end
  end
  local pos = from
  while true do
    ---@type integer|nil, string|nil
    local found, text
    if quotes.open then
      found = line:find(quotes.open == '"' and '["\\]' or "['\\]", pos)
    elseif place == "domains" and quotes.allowed then
      found, text = find_in_domains(line, pos)
      if found and text == "accessibility" then
        local what, after = accessibility(line, found)
        return what, found, after
      elseif found and text == "title" then
        -- An apostrophe in a title opens nothing.
        quotes.allowed = false
        found = line:find("%", found, true)
      end
    else
      found = line:find(quotes.allowed and "[\"'%%]" or "%%", pos)
    end
    if not found then
      return nil
    end
    local char = line:sub(found, found)
    pos = found + 1
    if char == "\\" then
      pos = found + 2
    elseif quotes.open then
      quotes.open = nil
    elseif char ~= "%" then
      quotes.open = char
    elseif line:sub(found + 1, found + 1) == "%" then
      if line:sub(found + 2, found + 2) == "{" then
        return "directive", found, found + 3
      end
      return "line", found
    end
  end
end

---Whether the `;` at `pos` ends an entity code (`#35;`) in a text of a quadrant chart.
---@param line string
---@param pos integer
---@return boolean
local function ends_code(line, pos)
  local before = pos - 1
  while before > 0 and line:find("^[%w_]", before) do
    before = before - 1
  end
  return before > 0 and before < pos - 1 and line:sub(before, before) == "#"
end

---Where a statement starts in what is left of `line` of a quadrant chart, when what is kept of what was before it is no part of one.
---@param line string
---@param from integer
---@param kept string[] in pieces, with white space between them
---@return integer|nil
local function first_statement(line, from, kept)
  local last = Blanks.strip(kept[#kept] or "")
  if last == "" then
    return line:match("^quadrantChart[%w%-]*()", (Text.skip_blanks(line, from))) or from
  elseif
    (#kept == 1 and last:find("^quadrantChart[%w%-]*$")) or (last:sub(-1) == ";" and not ends_code(last, #last))
  then
    return from
  end
end

---The first thing in what is left of `line` of a quadrant chart that draws nothing in any type.
---@param line string as with_quoted_attributes() gives it
---@param from integer where what is left of the line starts
---@param kept string[] what is kept of what was before `from`, in pieces
---@param quotes mermaid_text.source.Quotes changed in place
---@return mermaid_text.source.Skipped|nil what
---@return integer|nil first
---@return integer|nil after for a directive and a block: the position after its opening part
local function find_skipped_in_points(line, from, kept, quotes)
  local pos = from
  ---@type integer|nil
  local start
  if quotes.open then
    local close = line:find('"', from, true)
    if not close then
      return nil
    end
    quotes.open, pos = nil, close + 1
  else
    start = first_statement(line, from, kept)
  end
  -- Whether this is a `classDef`, in which quotes hold no text, and whether it is among styles, which have colors
  -- (`#ff0000;`) and no entity codes.
  local class, styles = false, false
  while true do
    -- Where the statement starts, when nothing of it is read.
    ---@type integer|nil
    local first
    if start then
      first = Text.skip_blanks(line, start)
      local what, after = accessibility(line, first)
      if what then
        return what, first, after
      end
      local head = line:sub(first, first + 8):lower()
      class = head:find("^classdef%f[^%w_]") ~= nil
      styles = class
      -- The parser takes the rest of the line for a title, and for styling that is no point.
      local styling = not class and Text.STYLING_WORDS[line:match("^%a+%f[%s]", first)]
      quotes.allowed = not (head:find("^title%f[^%w_]") or (styling and not line:find(":%s*%[", first)))
      pos, start = first, nil
    end
    local found = line:find(quotes.allowed and '["%%;%]]' or "%%", pos)
    if not found then
      return nil
    end
    local char = line:sub(found, found)
    pos = found + 1
    if char == "]" then
      styles = true
    elseif char == '"' and not class then
      local close = line:find('"', pos, true)
      if not close then
        quotes.open = char
        return nil
      end
      pos = close + 1
    elseif char == ";" and (styles or not ends_code(line, found)) then
      start = pos
    elseif char == "%" and line:sub(pos, pos) == "%" then
      if
        found == first
        or (found == from and #kept > 0)
        or (quotes.allowed and line:find('^["%]]', found - 1))
        or after_statement(line, found, "points")
      then
        if line:sub(pos + 1, pos + 1) == "{" then
          return "directive", found, found + 3
        end
        return "line", found
      end
      pos = pos + 1
    end
  end
end

---The first thing in what is left of `line` of a treemap that draws nothing in any type. Rows, titles and styling may all
---be on one line.
---@param line string as with_quoted_attributes() gives it
---@param from integer where what is left of the line starts
---@param at_start boolean whether nothing is kept of what was before `from`
---@param quotes mermaid_text.source.Quotes changed in place; the text of a `classDef` is open to its `;`
---@return mermaid_text.source.Skipped|nil what
---@return integer|nil first
---@return integer|nil after for a directive and a block: the position after its opening part
local function find_skipped_in_tiles(line, from, at_start, quotes)
  if at_start then
    quotes.allowed = true
    quotes.open = quotes.open ~= ";" and quotes.open or nil
  end
  local pos = from
  while true do
    ---@type integer|nil
    local found
    local closer = quotes.open
    if closer then
      found = line:find(closer == ";" and "[;%%]" or closer, pos)
    else
      found = line:find(quotes.allowed and "[\"'%%:%a]" or "%%", pos)
    end
    if not found then
      return nil
    end
    local char = line:sub(found, found)
    pos = found + 1
    if char == "%" then
      if line:sub(pos, pos) == "%" then
        if line:sub(pos + 1, pos + 1) == "{" then
          return "directive", found, found + 3
        end
        return "line", found
      end
    elseif quotes.open then
      quotes.open = nil
    elseif char == ":" then
      -- The name of a class or an icon is no statement.
      pos = math.max(pos, (Text.skip_decorations(line, found)))
    elseif char == '"' or char == "'" then
      quotes.open = char
    else
      local what, after = accessibility(line, found)
      if what then
        return what, found, after
      end
      local word = line:match("^%a+", found)
      pos = found + #word
      if pos > #line or Text.skip_blanks(line, pos) > pos then
        -- In a title and in styling, an apostrophe opens no text.
        quotes.open = word == "classDef" and ";" or nil
        quotes.allowed = quotes.open ~= nil or not (word == "title" or Text.STYLING_WORDS[word])
      end
    end
  end
end

---Where `closer` is, from `pos` on line `lnum` on.
---@param lines string[]
---@param lnum integer
---@param pos integer
---@param closer string
---@param barrier string what ends the search when it comes before `closer`
---@return integer|nil lnum
---@return integer|nil after the position after it
local function find_closer(lines, lnum, pos, closer, barrier)
  for index = lnum, #lines do
    local from = index == lnum and pos or 1
    local stop = lines[index]:find(barrier, from, true)
    if stop then
      -- Not looked for after the barrier, so that a long line of them does not take quadratic time.
      local first = lines[index]:sub(from, stop + #closer - 2):find(closer, 1, true)
      return first and index, first and from + first - 1 + #closer
    end
    local _, last = lines[index]:find(closer, from, true)
    if last then
      return index, last + 1
    end
  end
end

---Where an `accDescr` block ends, from `pos` on line `lnum` on: at the first `}` that is in no directive. Those of several
---lines are taken out before.
---@param lines string[]
---@param lnum integer
---@param pos integer
---@return integer|nil lnum
---@return integer|nil after the position after the `}`
local function find_block_end(lines, lnum, pos)
  for index = lnum, #lines do
    local after = Text.after_brace(lines[index], index == lnum and pos or 1)
    if after then
      return index, after
    end
  end
end

---Read a text that may go on over lines, from after its opening part on. Only directives are taken out of it, and from the
---text of a mindmap's node a line that starts with `%%`.
---@param raw string[]
---@param lnum integer
---@param pos integer
---@param texts mermaid_text.source.Texts
---@param inside table<integer, boolean> see mermaid_text.source.Quotes, changed in place
---@param comments table<integer, boolean> see mermaid_text.source.Quotes, changed in place
---@return string[]|nil lines what is kept of each line it is on, with what ends it; nil when it does not end
---@return integer|nil after the position after its end, on the last of these lines
---@return boolean|nil unclosed whether nothing closes it, which is an error to the parser
local function read_open_text(raw, lnum, pos, texts, inside, comments)
  local lines = {}
  ---@type mermaid_text.source.TextState
  local state = "start"
  -- What is kept of the line being read, in pieces, and whether a comment may start: only white space is before `pos`
  -- on the line. What is around a directive of several lines is one line.
  local pieces, at_start = {}, false
  while raw[lnum] do
    local line = raw[lnum]
    local first = Blanks.skip(line, pos)
    ---@type integer|nil, integer|nil
    local closer, next_pos
    local directive = line:find("%%{", pos, true)
    if directive then
      closer, next_pos = find_closer(raw, lnum, directive + 3, "}%%", "%%{")
    end
    if texts == "shape" and at_start and line:find("^%%%%", first) and not (closer and first == directive) then
      line, pos, directive, closer = "", 1, nil, nil
      comments[lnum] = true
    end
    if #lines > 0 and #pieces == 0 then
      local in_quotes = state == "quoted" or state == "markdown" or state == "tag"
      inside[lnum] = in_quotes or (texts == "shape" and Blanks.skip(line, 1) <= #line)
    end
    -- One that nothing closes is text.
    local part = line:sub(pos, directive and (closer and directive - 1 or directive + 2))
    local after
    local before, number = pos - 1, lnum
    after, state = AFTER_TEXT[texts](part, state, 1, function(found)
      return is_quoted_tag(line, before + found, raw, number)
    end)
    if after then
      pieces[#pieces + 1] = part:sub(1, after - 1)
      lines[#lines + 1] = table.concat(pieces)
      return lines, pos + after - 1
    elseif state == "wrong" or state == "unbracketed" then
      return nil, nil, state == "wrong"
    end
    at_start = at_start and Blanks.skip(part, 1) > #part
    if closer and next_pos then
      part = trim_end(part, texts == "shape")
      pieces[#pieces + 1] = part ~= "" and part .. " " or ""
      for _ = lnum, closer - 1 do
        lines[#lines + 1] = table.concat(pieces)
        pieces = {}
      end
      lnum, pos = closer, next_pos
    elseif directive then
      pieces[#pieces + 1] = part
      pos = directive + 3
    else
      pieces[#pieces + 1] = part
      lines[#lines + 1] = table.concat(pieces)
      pieces, at_start = {}, true
      -- A quote opens nothing on a line below the bracket.
      state = state == "start" and "plain" or state
      lnum, pos = lnum + 1, 1
    end
  end
  return nil, nil, true
end

---Read line `lnum` of an Ishikawa diagram as `read_line()` does. As in Mermaid, only a directive itself goes: the white
---space on both sides of it stays, which may be the indentation of a cause. What is around a directive of several lines is
---one line, the last of them.
---@param raw string[]
---@param lines string[] gets a line for each line read
---@param lnum integer
---@param pos integer where the text of the line starts: after the first word of the diagram on its line
---@param word string that word, or nothing
---@return integer last the last line read
local function read_causes(raw, lines, lnum, pos, word)
  -- The pieces kept, and whether there is no text in them.
  local kept, at_start = { word }, true
  while true do
    local line = raw[lnum]
    local what, first, after = find_skipped_in_causes(line, pos, at_start)
    local before = line:sub(pos, what and first - 1 or #line)
    at_start = at_start and Blanks.skip(before, 1) > #before
    ---@type integer|nil, integer|nil
    local closer, next_pos
    if what == "directive" then
      closer, next_pos = find_closer(raw, lnum, after --[[@as integer]], "}%%", "%%{")
    end
    if not closer or not next_pos then
      -- A directive that nothing closes is a comment, or a part of the text before it.
      kept[#kept + 1] = line:sub(pos)
      lines[lnum] = at_start and word or table.concat(kept)
      return lnum
    end
    kept[#kept + 1] = before
    for index = lnum, closer - 1 do
      lines[index] = ""
    end
    lnum, pos = closer, next_pos
  end
end

---The title in `value`, what follows `title:` in the front matter: plain or quoted text. A text on the
---lines below (`title: |`) is not read.
---@param value string
---@return string|nil
local function read_title(value)
  value = Text.trim(value)
  local quote = value:sub(1, 1)
  ---@type string|nil
  local quoted
  -- "\1" and "\2" stand for the escaped characters while the closing quote is looked for.
  if quote == '"' then
    quoted = value:gsub("\\\\", "\1"):gsub('\\"', "\2"):match('^"([^"]*)"')
    quoted = quoted and quoted:gsub("\1", "\\"):gsub("\2", '"')
  elseif quote == "'" then
    quoted = value:sub(2):gsub("''", "\1"):match("^([^']*)'")
    quoted = quoted and quoted:gsub("\1", "'")
  end
  if not quoted then
    -- Without the YAML comment after it.
    value = util.trim((" " .. value):match("^(.-)%s#") or value)
    if NO_TITLE[value] or value:find("^[|>][%d%+%-]*$") then
      return nil
    end
  end
  local title = Text.trim(((quoted or value):gsub("%s+", " ")))
  return title ~= "" and title or nil
end

---Read the front matter that line `opener` starts. No YAML is parsed: the title is a line `title: …`
---that is indented like the first one, so no key of a mapping such as `config`.
---@param lines string[] the line `opener` with plain spaces for the blanks it starts with
---@param opener integer
---@return integer|nil closer the line that ends it, nil when none does
---@return string|nil title
local function read_front_matter(lines, opener)
  local fence = lines[opener]:match("^[^%-]*")
  ---@type string|nil
  local indent
  ---@type string|nil
  local title
  for lnum = opener + 1, #lines do
    local line = plain_start(lines[lnum], 1)
    local text = Blanks.strip(line)
    local before = line:match("^[^%-]*")
    -- A `---` indented in another way is part of a text of several lines.
    if text == "---" and (before == fence or before == "") then
      return lnum, title
    end
    if text ~= "" and text:sub(1, 1) ~= "#" then
      indent = indent or line:match("^%s*")
      local spaces, value = line:match("^(%s*)title%s*:%s(.*)$")
      if spaces == indent and not title then
        title = read_title(value)
      end
    end
  end
end

---Where what follows `word` on its line is, in a type whose first statement may be there.
---@param word string the first word of the diagram
---@return mermaid_text.source.Place|nil
local function place_after(word)
  for _, name in ipairs(WHOLE_PLACES) do
    if M.is_keyword(word, PLACE_WORDS[name]) then
      return name
    end
  end
end

---What texts may go on over lines in a type.
---@param word string the first word of the diagram
---@return mermaid_text.source.Texts|nil
local function texts_after(word)
  for name, words in pairs(TEXT_WORDS) do
    if M.is_keyword(word, words) then
      return name
    end
  end
end

---`raw` with the attributes of HTML tags in single quotes, where the parser of the type reads them so: a tag may be on
---several lines. Each line stays as long as it was. This is done once for the whole source, not for what is left of a line
---after each of its directives: many on one line would take quadratic time.
---@param raw string[]
---@param place mermaid_text.source.Place
---@param texts mermaid_text.source.Texts|nil
---@return string[]
local function with_quoted_attributes(raw, place, texts)
  if not util.contains(TAGGED_PLACES, place) and texts ~= "shape" then
    return raw
  end
  return util.split(Text.quote_attributes(table.concat(raw, "\n")), "\n")
end

---What is kept of a line, in pieces: a line may have many directives, and no copy is made of it for each.
---@class mermaid_text.source.Kept
---@field pieces string[] none is empty
---@field space string what is between the last piece and the next one: a space in place of a directive
---@field closed boolean whether a `}` is in them

---@return mermaid_text.source.Kept
local function new_kept()
  return { pieces = {}, space = "", closed = false }
end

---Add `piece` to `kept`. When it is empty, nothing is added, and there is no space for a directive before it.
---@param kept mermaid_text.source.Kept
---@param piece string
local function keep(kept, piece)
  if piece ~= "" then
    kept.pieces[#kept.pieces + 1] = kept.space .. piece
    kept.closed = kept.closed or piece:find("}", 1, true) ~= nil
  end
  kept.space = ""
end

---The text of `kept`, and `rest` after it.
---@param kept mermaid_text.source.Kept
---@param rest string
---@return string
local function with_kept(kept, rest)
  return table.concat(kept.pieces) .. kept.space .. rest
end

---The first word on a line, or nothing.
---@param line string
---@param from integer where what is left of the line starts
---@param kept mermaid_text.source.Kept what is kept of what was before `from`
---@return string
local function word_on_line(line, from, kept)
  local first = kept.pieces[1]
  if first then
    -- White space is where a directive was.
    return first_word(first .. " ") or ""
  end
  local start = skip_spaces(line, from)
  return first_word(Text.trim(line:sub(start, start + WORD_LENGTH - 1))) or ""
end

---The first thing in what is left of `line` that draws nothing in its place, or a text that may go on over lines.
---@param line string
---@param masked string see find_skipped_or_text()
---@param from integer where what is left of the line starts
---@param place mermaid_text.source.Place
---@param texts mermaid_text.source.Texts|nil
---@param kept mermaid_text.source.Kept what is kept of what was before `from`
---@param quotes mermaid_text.source.Quotes changed in place
---@return mermaid_text.source.Skipped|nil what
---@return integer|nil first
---@return integer|nil after
local function find_first(line, masked, from, place, texts, kept, quotes)
  local at_start = #kept.pieces == 0
  if place == "usecases" then
    return find_skipped_in_use_cases(masked, from, at_start)
  elseif place == "cards" then
    local what, first, after = find_skipped_in_note(masked, from, at_start)
    if what == "line" then
      -- Only a directive: the parser reads the comments.
      return nil
    end
    return what, first, after
  elseif place == "points" then
    return find_skipped_in_points(masked, from, kept.pieces, quotes)
  elseif place == "tiles" then
    return find_skipped_in_tiles(line, from, at_start, quotes)
  elseif util.contains(QUOTED_PLACES, place) then
    return find_skipped_after_quotes(line, from, kept.pieces, quotes, place)
  elseif place == "members" and kept.closed then
    -- Statements again after the brace.
    place = "classes"
  end
  return find_skipped_or_text(line, masked, from, place, texts, false, at_start, quotes.root)
end

---What is left of a line with a comment, or with a directive that nothing closes. That is text to the parsers of some types.
---@param kept mermaid_text.source.Kept changed in place
---@param before string what is between `kept` and the comment, without the white space at its end
---@param rest string all that is after `kept`
---@param place mermaid_text.source.Place
---@return string
local function with_unclosed(kept, before, rest, place)
  if place == "cards" or (place == "usecases" and (#kept.pieces > 0 or before ~= "")) then
    return with_kept(kept, rest)
  end
  keep(kept, before)
  return with_kept(kept, "")
end

---Read line `lnum` of `raw` into `lines`, and the lines below it that a directive or a block that starts
---on it goes on over.
---@param raw string[] before the first word of the diagram, plain spaces take the place of the blanks after a directive
---@param lines string[] gets a line for each line read
---@param lnum integer
---@param place mermaid_text.source.Place
---@param quotes mermaid_text.source.Quotes changed in place
---@return integer|nil last the last line read
---@return integer|nil unclosed the line of an `accDescr` that nothing closes
local function read_line(raw, lines, lnum, place, quotes)
  if place == "causes" then
    return read_causes(raw, lines, lnum, 1, "")
  end
  -- What is kept of the line, and where what is still to be read of it starts. Neither is copied for a directive, as a
  -- line may have many.
  ---@type mermaid_text.source.Kept, integer
  local kept, pos = new_kept(), 1
  -- The texts that may be after `pos`.
  local texts = quotes.texts
  -- Whether something is taken out before `pos`, and the first word of the diagram is before it.
  local cut, begun = false, false
  -- The line being read when its mask was made, and the mask: made once for all the directives on it.
  ---@type string|nil, string
  local line, masked = nil, ""
  ---The line with plain spaces for its blanks, as many as each has bytes, in a type that has all of them.
  ---@return string
  local function masked_line()
    if not quotes.blanks then
      return raw[lnum]
    elseif line ~= raw[lnum] then
      line = raw[lnum]
      masked = Blanks.mask(line)
    end
    return masked
  end
  while true do
    if place == "header" and #kept.pieces == 0 then
      local start = skip_spaces(raw[lnum], pos)
      local text = Blanks.mask(raw[lnum]:sub(start, start + WORD_LENGTH - 1))
      if place_on_line(text, 1, place) == "causes" then
        local word = text:match("^[^%s;]*;?")
        return read_causes(raw, lines, lnum, start + #word, word)
      end
    end
    ---@type mermaid_text.source.Skipped|nil, integer|nil, integer|nil
    local what, first, after
    -- The keyword of a type with quoted places may come after a directive, and a statement after the keyword.
    if place == "header" then
      local word = word_on_line(raw[lnum], pos, kept)
      if not begun then
        quotes.blanks = has_blanks(word, quotes.wide)
      end
      if M.is_keyword(word, WHOLE_LINE_WORDS) then
        lines[lnum] = with_kept(kept, raw[lnum]:sub(pos))
        return lnum
      end
      place = place_after(word) or place
      local kind = quotes.texts == nil and texts_after(word) or nil
      if kind then
        quotes.texts, texts = kind, kind
      end
      -- Each line stays as long as it was, and `pos` where it is.
      raw = with_quoted_attributes(raw, place, kind)
    end
    what, first, after = find_first(raw[lnum], masked_line(), pos, place, texts, kept, quotes)
    local inside = false
    while what == "text" do
      ---@cast first integer
      ---@cast texts mermaid_text.source.Texts
      local text, stop, unclosed = read_open_text(raw, lnum, first, texts, quotes.inside, quotes.comments)
      if text then
        keep(kept, raw[lnum]:sub(pos, first - 1) .. text[1])
        for index = 2, #text do
          lines[lnum] = with_kept(kept, "")
          lnum, kept = lnum + 1, new_kept()
          keep(kept, text[index])
        end
        ---@cast stop integer
        pos, inside = stop, true
      elseif unclosed then
        -- The parser stops there. Not looked for again, as each of many lines may go on to the same end.
        quotes.texts = nil
      end
      -- A line of a mindmap has one node.
      texts = text and texts == "metadata" and texts or nil
      what, first, after = find_skipped_or_text(raw[lnum], masked_line(), pos, place, texts, inside, #kept.pieces == 0)
    end
    if not what then
      local rest = raw[lnum]:sub(pos)
      lines[lnum] = with_kept(kept, cut and trim_end(rest, quotes.blanks) or rest)
      return lnum
    end
    -- No-break spaces are part of a name to a parser that does not know them: none stay before a cut.
    local before = trim_end(raw[lnum]:sub(pos, first - 1), quotes.blanks)
    ---@type integer|nil, integer|nil
    local closer, next_pos
    if what ~= "line" then
      ---@cast after integer
      if what == "block" then
        closer, next_pos = find_block_end(raw, lnum, after)
        if not closer then
          return nil, lnum
        end
      else
        closer, next_pos = find_closer(raw, lnum, after, "}%%", "%%{")
      end
    end
    if not closer then
      -- Also a directive that nothing closes.
      if place == "note" and #kept.pieces == 0 and before == "" then
        quotes.comments[lnum] = true
      end
      lines[lnum] = with_unclosed(kept, before, raw[lnum]:sub(pos), place)
      return lnum
    end
    keep(kept, before)
    if place == "header" and not begun and #kept.pieces > 0 then
      -- What is after the directive may be on another line, without the word.
      begun, quotes.blanks = true, has_blanks(first_word(kept.pieces[1]), quotes.wide)
    end
    ---@cast next_pos integer
    pos, cut = next_pos, true
    if closer > lnum then
      lines[lnum] = with_kept(kept, "")
      for index = lnum + 1, closer - 1 do
        lines[index] = ""
      end
      kept, lnum = new_kept(), closer
      if place == "header" and not begun then
        -- The start of the first line is so already.
        raw[lnum] = plain_start(raw[lnum], pos)
      end
    end
    -- The blanks that Text.trim() knows, not all of a type that has more.
    if #kept.pieces > 0 and skip_spaces(raw[lnum], pos) <= #raw[lnum] then
      kept.space = " "
    end
  end
end

---What a line of joined lines was.
---@class mermaid_text.source.Span
---@field count integer how many lines
---@field home integer which of them has the end of what is before the last directive
---@field ends boolean whether nothing is after that directive
---@field text? string what is before it, when a comment may be after it

---The directive on line `lnum` that goes on over the lines below: the last one that starts there.
---@param raw string[]
---@param lnum integer
---@param pos integer where to look from
---@return integer|nil start nil when there is none
---@return integer|nil closer the line it ends on
---@return integer|nil after the position after it
local function open_directive(raw, lnum, pos)
  local line = raw[lnum]
  ---@type integer|nil
  local start
  local found = line:find("%%{", pos, true)
  while found do
    -- Past those that end on the line, as the `%%` of one may have a brace after it: `%%{a}%%{`.
    local closed = Text.after_directive(line, found)
    start = not closed and found or nil
    found = line:find("%%{", closed or found + 3, true)
  end
  if not start then
    return nil
  end
  local closer, after = find_closer(raw, lnum + 1, 1, "}%%", "%%{")
  return closer and start, closer, after
end

---Join line `lnum` with those that directives of several lines go on over.
---@param raw string[]
---@param lnum integer
---@param blanks boolean whether the type has all the white space of lua/mermaid_text/blanks.lua
---@param exact boolean whether the white space around a directive stays as it is
---@return string line
---@return mermaid_text.source.Span span
local function join_line(raw, lnum, blanks, exact)
  local pieces, first, pos = {}, lnum, 1
  local home = lnum
  while true do
    local start, closer, after = open_directive(raw, lnum, pos)
    if not start or not closer or not after then
      local rest = raw[lnum]:sub(pos)
      local ends = lnum > first and trim_end(rest, blanks) == ""
      local comment = (blanks and Blanks.mask(rest) or rest):find("^%s*%%%%")
      local text = comment and trim_end(table.concat(pieces), blanks) or nil
      pieces[#pieces + 1] = rest
      return table.concat(pieces), { count = lnum - first + 1, home = home - first + 1, ends = ends, text = text }
    end
    local before, rest = raw[lnum]:sub(pos, start - 1), raw[closer]:sub(after)
    local kept = trim_end(before, blanks)
    if kept ~= "" then
      home = lnum
    end
    local in_word = kept == before and (blanks and Blanks.skip or skip_spaces)(rest, 1) == 1
    if exact or in_word or trim_end(rest, blanks) == "" then
      -- A directive in a word is no white space.
      pieces[#pieces + 1] = before
    else
      -- As around a directive on one line.
      pieces[#pieces + 1] = kept ~= "" and kept .. " " or ""
    end
    lnum, pos = closer, after
  end
end

---Join the lines around directives of several lines, from line `from` on.
---@param raw string[]
---@param from integer
---@param blanks boolean whether the type has all the white space of lua/mermaid_text/blanks.lua
---@param exact boolean see join_line()
---@return string[]|nil joined nil when there are no such directives
---@return mermaid_text.source.Span[] spans what each of its lines was
local function join_lines(raw, from, blanks, exact)
  local joined, spans = {}, {}
  local lnum = 1
  while lnum <= #raw do
    local line, span = raw[lnum], { count = 1, home = 1, ends = false }
    if lnum >= from then
      line, span = join_line(raw, lnum, blanks, exact)
    end
    joined[#joined + 1], spans[#spans + 1] = line, span
    lnum = lnum + span.count
  end
  return #joined < #raw and joined or nil, spans
end

---Give `lines`, read from joined lines, the blank lines that keep the numbers. They are above the joined line, and above
---the whole text when it starts in one. When nothing comes after the last directive, the line stays where its end was.
---@param lines string[]
---@param spans mermaid_text.source.Span[]
---@param inside table<integer, boolean> see mermaid_text.source.Quotes
---@param blanks boolean whether the type has all the white space of lua/mermaid_text/blanks.lua
---@param exact boolean see join_line()
---@return string[] placed
---@return integer[] numbers the new number of each line
---@return table<integer, boolean> added the numbers of the blank lines
local function place_lines(lines, spans, inside, blanks, exact)
  -- How many blank lines are above and below each line, and the line on which the text starts that a line is in.
  local above, below = {}, {}
  local start = 1
  for index, span in ipairs(spans) do
    start = inside[index] and start or index
    local stays = not inside[index + 1] and (span.ends or (span.text and trim_end(lines[index], blanks) == span.text))
    below[index] = stays and span.count - span.home or 0
    above[index] = 0
    above[start] = above[start] + span.count - 1 - below[index]
  end
  local placed, numbers, added = {}, {}, {}
  for index, line in ipairs(lines) do
    for _ = 1, above[index] do
      placed[#placed + 1] = ""
      added[#placed] = true
    end
    local trimmed = spans[index].ends and inside[index + 1] == nil and not exact
    placed[#placed + 1] = trimmed and trim_end(line, blanks) or line
    numbers[index] = #placed
    for _ = 1, below[index] do
      placed[#placed + 1] = ""
      added[#placed] = true
    end
  end
  return placed, numbers, added
end

---The lines of a text of a mindmap, a kanban board or a state diagram that are no part of it: comments, with the blank lines right above each as in Mermaid, and `added`.
---@param lines string[]
---@param comments table<integer, boolean> the numbers of those that are, or were, comments
---@param added? table<integer, boolean> see place_lines()
---@return table<integer, boolean> left_out by their numbers
function M.left_out(lines, comments, added)
  local left_out = {}
  local below = false
  for lnum = #lines, 1, -1 do
    below = comments[lnum] or (below and Blanks.skip(lines[lnum], 1) > #lines[lnum])
    if below or (added and added[lnum]) then
      left_out[lnum] = true
    end
  end
  return left_out
end

---What closes the text that is open at the end of `line` of a kanban board, if any: quotes or a bracket. For metadata it is
---where in it the line ends.
---@param line string line `lnum`, as it is kept
---@param open string|mermaid_text.source.TextState|nil what closes the one that is open at its start
---@param raw string[]
---@param lnum integer
---@return string|mermaid_text.source.TextState|nil
local function open_card(line, open, raw, lnum)
  local pos = 1
  local in_metadata = open == "plain" or open == "quoted" or open == "tag"
  if (not open or in_metadata) and line:find("^%%%%", (Blanks.skip(line, 1))) then
    return open
  end
  -- Where the next comment is that ends the line, if no text is around it.
  local masked = Blanks.mask(line)
  local comment = masked:find("%s%%%%")
  while true do
    if in_metadata then
      ---@cast open mermaid_text.source.TextState
      local after, state = after_metadata(line, open, pos, function(found)
        return is_quoted_tag(line, found, raw, lnum, function(number)
          -- A line that starts with a whole directive is no comment.
          local start = Blanks.skip(raw[number], 1)
          return raw[number]:find("^%%%%", start) ~= nil and not raw[number]:find("^%%%%{.-}%%%%", start)
        end)
      end)
      if not after then
        return state
      end
      open, pos, in_metadata = nil, after, false
    elseif open then
      local close = line:find(open == '"' and '"' or "[%])}]", pos)
      if not close then
        return open
      end
      open, pos = nil, close + 1
    else
      while comment and comment < pos do
        comment = masked:find("%s%%%%", comment + 1)
      end
      local first, quote, after = line:match('()[%[%({]+("?)()', pos)
      if not first or (comment and comment < first) or (pos > 1 and line:find("^%%%%", pos)) then
        return nil
      end
      in_metadata = line:find("^@{", first - 1) ~= nil
      if in_metadata then
        open, pos = "plain", first + 1
      else
        open, pos = quote == '"' and '"' or "]", after
      end
    end
  end
end

---The place of the lines of a diagram that starts with `word`.
---@param word string
---@return mermaid_text.source.Place
local function place_of(word)
  for name, words in pairs(PLACE_WORDS) do
    if M.is_keyword(word, words) then
      return name
    end
  end
  return "body"
end

---What is read of the lines of a diagram.
---@class mermaid_text.source.Reading
---@field lines string[]
---@field word? string
---@field lnum integer the line of the word
---@field title? string
---@field from integer the first line below the front matter
---@field inside table<integer, boolean> see mermaid_text.source.Quotes
---@field comments table<integer, boolean> see mermaid_text.source.Quotes

---Read the lines of a diagram.
---@param raw string[] before the first word, plain spaces take the place of its blanks
---@param from integer|nil the first line below the front matter, when that is read already
---@param head boolean whether to stop after the line of the first word
---@param number fun(lnum: integer): integer the number of a line, for an error
---@param wide boolean see mermaid_text.source.Quotes
---@param measure mermaid_text.Measure
---@return mermaid_text.source.Reading|nil
---@return mermaid_text.Error|nil err
local function read_lines(raw, from, head, number, wide, measure)
  ---@type string[]
  local lines = {}
  for index = 1, (from or 1) - 1 do
    lines[index] = ""
  end
  ---@type string|nil, string|nil
  local word, title
  local word_lnum, front_matter = 0, from ~= nil
  from = from or 1
  ---@type mermaid_text.source.Place
  local place = "header"
  ---@type mermaid_text.source.Quotes
  local quotes = { wide = wide, blanks = false, allowed = false, inside = {}, comments = {} }
  local lnum = from
  while lnum <= #raw and not (head and word) do
    ---@type integer|nil
    local last
    if not word then
      raw[lnum] = plain_start(raw[lnum], 1)
    end
    if not word and not front_matter and Blanks.strip(raw[lnum]) == "---" then
      front_matter = true
      last, title = read_front_matter(raw, lnum)
      if not last then
        return nil, errors.at_line(errors.syntax("the front matter is not closed"), number(lnum))
      end
      for index = lnum, last do
        lines[index] = ""
      end
      from = last + 1
    elseif place == "values" then
      lines[lnum], last = raw[lnum], lnum
    else
      ---@type integer|nil
      local unclosed
      if place == "note" and Blanks.mask(raw[lnum]):lower():find("^%s*end%s+note%f[^%w_]") then
        place = "states"
      end
      last, unclosed = read_line(raw, lines, lnum, place, quotes)
      if not last then
        ---@cast unclosed integer
        return nil, errors.at_line(errors.syntax("`accDescr` is not closed"), number(unclosed))
      end
      if place == "states" and opens_note(lines[last]) then
        place = "note"
      end
      for index = lnum, last do
        if place == "classes" and select(2, find_members(Blanks.mask(lines[index]), 1)) then
          place = "members"
        elseif place == "members" and lines[index]:find("}", 1, true) then
          place = "classes"
        end
      end
    end
    for index = lnum, last do
      local kept = word and "" or Text.trim(lines[index])
      if kept ~= "" then
        word, word_lnum = first_word(kept), index
        if not word then
          return nil, errors.cannot_parse(kept, measure, number(index))
        end
      end
    end
    if word and place == "header" then
      place = place_of(word)
      raw = with_quoted_attributes(raw, place, quotes.texts)
    end
    for index = lnum, last do
      if quotes.texts == "shape" and not quotes.root then
        quotes.root = root_indent(lines[index], index == word_lnum)
      end
      if place == "cards" then
        quotes.open = open_card(lines[index], quotes.open, raw, index)
      end
    end
    if quotes.open and quotes.open ~= ";" then
      quotes.inside[last + 1] = true
    end
    lnum = last + 1
  end
  return {
    lines = lines,
    word = word,
    lnum = word_lnum,
    title = title,
    from = from,
    inside = quotes.inside,
    comments = quotes.comments,
  }
end

---The lines of a diagram of `word`, with plain spaces for the blanks in their line breaks where the type has them. As one
---text, since a tag may go on over lines.
---@param lines string[]
---@param word string
---@param wide boolean see mermaid_text.source.Quotes
---@return string[]
local function with_plain_breaks(lines, word, wide)
  -- The data of an event modeling diagram is shown as it is written.
  if not has_blanks(word, wide) or M.is_keyword(word, { "eventmodeling" }) then
    return lines
  end
  local text = table.concat(lines, "\n")
  local plain = Blanks.breaks(text)
  return plain == text and lines or util.split(plain, "\n")
end

---Read the source of a diagram.
---@param text string its lines joined by "\n"
---@param measure mermaid_text.Measure what cuts the text an error quotes
---@return mermaid_text.Source|nil
---@return mermaid_text.Error|nil err
function M.read(text, measure)
  -- One that starts the text is no part of it. Anywhere else it is a blank.
  if text:sub(1, #BYTE_ORDER_MARK) == BYTE_ORDER_MARK then
    text = text:sub(#BYTE_ORDER_MARK + 1)
  end
  local given = util.split(text, "\n")
  -- A copy, as what is before the first word changes in it.
  local raw = util.copy(given)
  local wide = Blanks.may_have_wide(text)
  local function same(lnum)
    return lnum
  end
  local head, err = read_lines(raw, nil, true, same, wide, measure)
  if not head then
    return nil, err
  end
  if not head.word then
    return nil, errors.syntax("the diagram is empty")
  end
  local place, blanks = place_of(head.word), has_blanks(head.word, wide)
  ---@type string[]|nil, mermaid_text.source.Span[]|nil
  local joined, spans
  -- Some parsers read the lines as they are, and may show the white space in them.
  local exact = M.is_keyword(head.word, WHOLE_LINE_WORDS)
  -- The parsers of JSON and YAML diagrams read their directives, and read_causes() does.
  if exact or (place ~= "values" and place ~= "causes") then
    joined, spans = join_lines(raw, head.from, blanks, exact)
  end
  if not joined or not spans then
    local reading
    reading, err = read_lines(raw, nil, false, same, wide, measure)
    if not reading then
      return nil, err
    end
    return {
      lines = with_plain_breaks(reading.lines, head.word, wide),
      raw = given,
      left_out = M.left_out(reading.lines, reading.comments),
      title = head.title,
      word = head.word,
      lnum = head.lnum,
    }
  end
  local ends, last = {}, 0
  for index, span in ipairs(spans) do
    last = last + span.count
    ends[index] = last
  end
  local reading
  reading, err = read_lines(joined, head.from, false, function(lnum)
    return ends[lnum]
  end, wide, measure)
  if not reading then
    return nil, err
  elseif not reading.word then
    return nil, errors.syntax("the diagram is empty")
  end
  local lines, numbers, added = place_lines(reading.lines, spans, reading.inside, blanks, exact)
  local comments = {}
  for index in pairs(reading.comments) do
    comments[numbers[index]] = true
  end
  return {
    lines = with_plain_breaks(lines, reading.word, wide),
    raw = given,
    left_out = M.left_out(lines, comments, added),
    title = head.title,
    word = reading.word,
    lnum = numbers[reading.lnum],
  }
end

return M
