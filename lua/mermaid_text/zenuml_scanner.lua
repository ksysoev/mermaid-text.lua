---@brief The words of ZenUML diagrams: the lines of a `zenuml` diagram in, a list of tokens out, for the parser
--- (lua/mermaid_text/zenuml.lua). The rules are those of Mermaid's own reader:
---
--- - after a `:` the rest of the line is text, up to the `}` that closes a block opened before it;
--- - `// comment` is a token, as comments are drawn; `/* … */` and `%% …` are skipped;
--- - the text of `title`, which starts a line, goes to the end of the line;
--- - a name has letters, digits, `_`, `$` and `-` between them, and any other name is in double quotes.
---
--- What draws nothing is skipped here: directives, `accTitle` and `accDescr`, icons (`[rocket]Name`), and the styling
--- of the other diagram types: `classDef`, `class`, `style`, `linkStyle`, `click`, `link`, `links` and `:::name`.
--- Mermaid has no such statements in ZenUML; only lines with all the parts of one are taken for it, so `style.apply()`
--- is a message.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Styling = require("mermaid_text.styling")
local Text = require("mermaid_text.text")
local util = require("mermaid_text.util")

local M = {}

---What a token is: `name`, `string`, `number`, `color`, `annotator`, `stereotype`, `text` (after a `:`), `title`,
---`comment`, `divider`, `newline`, `end` (of the source), `unclosed` (a text, a comment or a description that nothing
---closes), a keyword (see KEYWORDS), a mark (`->`, `-->`, `{`, `.`, …) or `other`.
---@alias mermaid_text.zenuml.Kind string

---@class mermaid_text.zenuml.Token
---@field kind mermaid_text.zenuml.Kind
---@field text string what it says: a string without its quotes, a comment without its `//`
---@field lnum integer the line it starts on
---@field first integer the position of its first character in the source
---@field last integer the position of its last one
---@field word? boolean whether it is a keyword, which may name a method
---@field icon? integer the position of the first of the icons before it, which are part of a text that it starts

---The kinds of the keywords. Those that do the same share one.
---@type table<string, mermaid_text.zenuml.Kind>
local KEYWORDS = {
  zenuml = "zenuml",
  as = "as",
  group = "group",
  new = "new",
  ["return"] = "return",
  ["if"] = "if",
  ["else"] = "else",
  ["while"] = "loop",
  ["for"] = "loop",
  forEach = "loop",
  foreach = "loop",
  loop = "loop",
  opt = "opt",
  par = "par",
  try = "try",
  catch = "catch",
  finally = "finally",
  critical = "critical",
  section = "section",
  frame = "section",
  ref = "ref",
  const = "modifier",
  readonly = "modifier",
  static = "modifier",
  await = "modifier",
  ["true"] = "literal",
  ["false"] = "literal",
  null = "literal",
  ["nil"] = "literal",
}

---The wrappers of other tools around a diagram, which draw nothing.
---@type table<string, boolean>
local WRAPPERS = { ["@startuml"] = true, ["@enduml"] = true, ["@startzenuml"] = true, ["@endzenuml"] = true }

---The escapes of a string that are not the character itself.
---@type table<string, string>
local ESCAPES = { n = "<br>", t = " ", r = " " }

---The first words of the styling statements.
---@type table<string, boolean>
local STYLING =
  { classDef = true, class = true, style = true, linkStyle = true, click = true, link = true, links = true }

---Reads the source from left to right.
---@class mermaid_text.zenuml.Scanner
---@field source string its lines, joined by "\n"
---@field pos integer
---@field lnum integer
---@field tokens mermaid_text.zenuml.Token[]
---@field icon? integer the position of the first icon after the last token
---@field parens integer how many `(` are open
---@field braces integer how many `{` are open
---@field searched integer the line that has no `>>` after the position it was last looked for at, 0 for none
---@field stop_lnum integer the line that `stop` is of
---@field stop integer the last position of that line
local Scanner = {}
Scanner.__index = Scanner

---The position after the characters of a name at `pos`: letters, digits, `_`, `$`, and any that are not ASCII but for
---blanks.
---@param source string
---@param pos integer
---@return integer
local function after_name_chars(source, pos)
  while true do
    local after = source:match("^[%w_$]+()", pos)
    if not after and Text.skip_blanks(source:sub(pos, pos + 2), 1) == 1 then
      after = source:match("^[\128-\255][\128-\191]*()", pos)
    end
    if not after then
      return pos
    end
    pos = after
  end
end

---The last position of the name at `pos`. A `-` is part of it between two of its characters.
---@param source string
---@param pos integer
---@return integer
local function name_end(source, pos)
  local after = after_name_chars(source, pos)
  while source:sub(after, after) == "-" do
    local further = after_name_chars(source, after + 1)
    if further == after + 1 then
      break
    end
    after = further
  end
  return after - 1
end

---Add a token that ends at `last`, and move past it.
---@param kind mermaid_text.zenuml.Kind
---@param last integer
---@param text? string default the characters of the token
---@return mermaid_text.zenuml.Token
function Scanner:add(kind, last, text)
  ---@type mermaid_text.zenuml.Token
  local token =
    { kind = kind, text = text or self.source:sub(self.pos, last), lnum = self.lnum, first = self.pos, last = last }
  token.icon = self.icon
  self.icon = nil
  self.tokens[#self.tokens + 1] = token
  self:skip(last)
  return token
end

---Move past `last`, which may be on a line below.
---@param last integer
function Scanner:skip(last)
  local _, breaks = self.source:sub(self.pos, last):gsub("\n", "")
  self.lnum = self.lnum + breaks
  self.pos = last + 1
end

---The last position of the line being read. Looked for once for each line, which may be long.
---@return integer
function Scanner:line_end()
  if self.stop_lnum ~= self.lnum then
    self.stop_lnum = self.lnum
    self.stop = (self.source:find("\n", self.pos, true) or #self.source + 1) - 1
  end
  return self.stop
end

---Where the text at `pos` ends: at the end of the line, or before the `}` that closes a block opened before it.
---@param pos integer
---@return integer
function Scanner:text_end(pos)
  local last = self:line_end()
  if self.braces == 0 then
    return last
  end
  -- Only this line is looked through: the next brace may be far below it.
  local text = self.source:sub(pos, last)
  local open = 0
  for at, brace in text:gmatch("()([{}])") do
    if brace == "{" then
      open = open + 1
    elseif open == 0 then
      return pos + at - 2
    else
      open = open - 1
    end
  end
  return last
end

---Whether nothing but what is skipped is before the word being read on its line. Styling and titles are looked for there
---only, so each line is looked through once.
---@return boolean
function Scanner:starts_line()
  local before = self.tokens[#self.tokens]
  return self.parens == 0 and (not before or before.kind == "newline")
end

---Whether `text`, from the start of a statement to its end, is a styling statement of the other diagram types.
---@param text string
---@return boolean
local function is_styling(text)
  -- A name in quotes stands for any other, and a comment may follow.
  text = Text.trim(text):gsub('^(%a+%s+)"[^"]*"', "%1x"):gsub("%s+//.*$", "")
  if text:find("^class%s") then
    text = text:gsub('"[^"]*"', "x"):gsub("%s*,%s*", ",")
  end
  if
    Styling.is_statement(text, {})
    or text:find("^linkStyle%s+[%d,]+%s")
    or text:find("^linkStyle%s+default%s")
    or text:find("^links?%s+[%w_]+%s*:")
  then
    return true
  end
  local target, after = text:match("^class%s+([^%s\"'=]+)%s+([%w_%-]+)%s*;?$")
  if not target then
    target, after = text:match("^click%s+([%w_%-]+)%s+([%w_]+)")
  end
  -- `class as Lesson` and `click A as Alice` declare participants.
  return target ~= nil and target ~= "as" and after ~= "as"
end

---Skip what draws nothing at a word that ends at `last`: a text for screen readers, or a styling statement.
---@param word string
---@param last integer
---@return boolean skipped
function Scanner:skip_word(word, last)
  if self.parens > 0 then
    return false
  end
  if word == "accTitle" or word == "accDescr" then
    local sign, after = self.source:match("^[^%S\n]*([:{])()", last + 1)
    if sign == ":" then
      local stop = self:line_end()
      local comment = self.source:find("%%", after, true)
      self:skip(comment and comment <= stop and comment - 1 or stop)
      return true
    elseif sign == "{" and word == "accDescr" then
      local closer = self.source:find("}", after, true)
      if closer then
        self:skip(closer)
      else
        self:add("unclosed", #self.source)
      end
      return true
    end
  end
  if STYLING[word] and self:starts_line() then
    local stop = self:text_end(last)
    if is_styling(self.source:sub(self.pos, stop)) then
      self:skip(stop)
      return true
    end
  end
  return false
end

---Whether `title`, which ends at `last`, starts the title of the diagram: not `title.set()`, `title->A` or `title = x`.
---@param last integer
---@return boolean
function Scanner:is_title(last)
  if not self:starts_line() then
    return false
  end
  local rest = self.source:sub(last + 1, self:line_end())
  local after = rest:sub((Text.skip_blanks(rest, 1)))
  if after == "" then
    return true
  end
  return after ~= rest and not after:find("^[=.(:]") and not after:find("^%-[%->]")
end

---Read a word: a keyword, a name, or the start of what draws nothing.
function Scanner:read_word()
  local last = name_end(self.source, self.pos)
  local word = self.source:sub(self.pos, last)
  if self:skip_word(word, last) then
    return
  end
  if word == "title" and self:is_title(last) then
    local stop = self:line_end()
    self:add("title", stop, Text.trim(self.source:sub(last + 1, stop)))
    return
  end
  if word:find("^%d+$") then
    self:add("number", select(2, self.source:find("^%.%d+", last + 1)) or last)
    return
  end
  local kind = KEYWORDS[word]
  self:add(kind or "name", last).word = kind ~= nil
end

---Read a string: `\` escapes a character in it, and so does `"` a `"`.
function Scanner:read_string()
  local stop = self:line_end()
  ---@type string[]
  local parts = {}
  local pos = self.pos + 1
  while true do
    local found = self.source:find('["\\]', pos)
    if not found or found > stop then
      self:add("unclosed", stop)
      return
    end
    parts[#parts + 1] = self.source:sub(pos, found - 1)
    local following = found < stop and self.source:sub(found + 1, found + 1) or ""
    if self.source:sub(found, found) == "\\" then
      parts[#parts + 1] = ESCAPES[following] or following
    elseif following == '"' and found > self.pos + 1 then
      parts[#parts + 1] = '"'
    else
      self:add("string", found, table.concat(parts))
      return
    end
    pos = found + 2
  end
end

---Skip a `%%` comment, or a directive, which may go on over the next lines.
function Scanner:skip_comment()
  local closer
  if self.source:find("^{", self.pos + 2) then
    closer = select(2, self.source:find("}%%", self.pos, true))
    local another = self.source:find("%%{", self.pos + 3, true)
    if closer and another and another < closer then
      closer = nil
    end
  end
  self:skip(closer or self:line_end())
end

---Read the text after a `:`, unless it is that of a class (`A:::hot`) or in brackets.
function Scanner:read_colon()
  if self.source:find("^:::[%w_]", self.pos) then
    self:skip(name_end(self.source, self.pos + 3))
    return
  end
  self:add(":", self.pos)
  if self.parens == 0 then
    local stop = self:text_end(self.pos)
    local text = Text.trim(self.source:sub(self.pos, stop))
    if text ~= "" then
      self:add("text", stop, text)
    end
  end
end

---Read `<<stereotype>>`, or the `<` of an expression.
function Scanner:read_less()
  if self.searched ~= self.lnum and self.source:find("^<<", self.pos) then
    local first, last = self.source:find(">>", self.pos + 2, true)
    if not first or first > self:line_end() then
      -- Looked for once: a line may have thousands of `<`.
      self.searched = self.lnum
    elseif first > self.pos + 2 then
      ---@cast last integer
      self:add("stereotype", last, util.trim(self.source:sub(self.pos + 2, first - 1)))
      return
    end
  end
  self:add("other", self.pos)
end

---What reads a token, by its first character. Any other character is a word, or a token of the kind `other`.
---@type table<string, fun(self: mermaid_text.zenuml.Scanner)>
local READERS = {
  ["\n"] = function(self)
    self:add("newline", self.pos)
  end,
  ['"'] = Scanner.read_string,
  [":"] = Scanner.read_colon,
  ["<"] = Scanner.read_less,
  ["{"] = function(self)
    self.braces = self.braces + 1
    self:add("{", self.pos)
  end,
  ["}"] = function(self)
    self.braces = math.max(self.braces - 1, 0)
    self:add("}", self.pos)
  end,
  ["("] = function(self)
    self.parens = self.parens + 1
    self:add("(", self.pos)
  end,
  [")"] = function(self)
    self.parens = math.max(self.parens - 1, 0)
    self:add(")", self.pos)
  end,
  ["%"] = function(self)
    if self.source:find("^%%%%", self.pos) then
      self:skip_comment()
    else
      self:add("other", self.pos)
    end
  end,
  ["/"] = function(self)
    if self.source:find("^//", self.pos) then
      local stop = self:line_end()
      self:add("comment", stop, self.source:sub(self.pos + 2, stop))
    elseif self.source:find("^/%*", self.pos) then
      local closer = select(2, self.source:find("*/", self.pos + 2, true))
      if closer then
        self:skip(closer)
      else
        self:add("unclosed", #self.source)
      end
    else
      self:add("other", self.pos)
    end
  end,
  ["-"] = function(self)
    local arrow = self.source:match("^%-%-?>", self.pos)
    self:add(arrow or "other", self.pos + #(arrow or "-") - 1)
  end,
  ["="] = function(self)
    if not self.source:find("^==", self.pos) then
      self:add("=", self.pos)
      return
    end
    if self:starts_line() then
      self:add("divider", self:line_end())
    else
      self:add("other", self.pos + 1)
    end
  end,
  ["@"] = function(self)
    local last = select(2, self.source:find("^@[%a_][%w_%-]*", self.pos))
    if not last then
      self:add("other", self.pos)
    elseif WRAPPERS[self.source:sub(self.pos, last):lower()] then
      self:skip(last)
    else
      self:add("annotator", last, self.source:sub(self.pos + 1, last))
    end
  end,
  ["#"] = function(self)
    local last = select(2, self.source:find("^#%w+", self.pos))
    self:add(last and "color" or "other", last or self.pos)
  end,
  ["["] = function(self)
    local last = select(2, self.source:find("^%[[^%[%]\n]+%]", self.pos))
    -- An icon is before a name.
    if last and self.source:find('^[^%S\n]*["%a_$\128-\255]', last + 1) then
      self.icon = self.icon or self.pos
      self:skip(last)
    else
      self:add("other", self.pos)
    end
  end,
}
for _, mark in ipairs({ ".", ",", ";" }) do
  READERS[mark] = function(self)
    self:add(mark, self.pos)
  end
end

---The position of the first character at `pos` or after it that is no blank; a line break is none.
---@param source string
---@param pos integer
---@return integer
local function skip_blanks(source, pos)
  while true do
    local after = source:match("^[^%S\n]+()", pos)
    if after then
      pos = after
    elseif source:sub(pos, pos + #Text.NBSP - 1) == Text.NBSP then
      pos = pos + #Text.NBSP
    elseif source:sub(pos, pos + #Text.WIDE_SPACE - 1) == Text.WIDE_SPACE then
      pos = pos + #Text.WIDE_SPACE
    else
      return pos
    end
  end
end

---The tokens of a diagram. The last one is of the kind `end`.
---@param source string its lines, joined by "\n"
---@return mermaid_text.zenuml.Token[]
function M.scan(source)
  ---@type mermaid_text.zenuml.Scanner
  local scanner = setmetatable({
    source = source,
    pos = 1,
    lnum = 1,
    tokens = {},
    parens = 0,
    braces = 0,
    searched = 0,
    stop_lnum = 0,
    stop = 0,
  }, Scanner)
  while true do
    scanner.pos = skip_blanks(source, scanner.pos)
    if scanner.pos > #source then
      break
    end
    local reader = READERS[source:sub(scanner.pos, scanner.pos)]
    if reader then
      reader(scanner)
    elseif source:find("^[%w_$\128-\255]", scanner.pos) then
      scanner:read_word()
    else
      scanner:add("other", scanner.pos)
    end
  end
  scanner:add("end", #source)
  return scanner.tokens
end

return M
