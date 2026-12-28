---@brief What the parsers of Mermaid's railroad diagrams share: a scanner of the source, and the reading of all but the
--- expressions. Every form of the diagram, one for each notation of a grammar, is the keyword, statements such as
--- `title`, and rules, `name = expression ;`. Its parser (lua/mermaid_text/railroad.lua, lua/mermaid_text/railroad_ebnf.lua,
--- lua/mermaid_text/railroad_abnf.lua, lua/mermaid_text/railroad_peg.lua) says how a rule and a comment are written and reads
--- the expressions.
---
--- As in Mermaid, white space only separates words, so a rule may be on several lines and a line may have several rules.
--- Mermaid has no styling here; this package ignores it. Errors are returned, not thrown.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Styling = require("mermaid_text.styling")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

---How a form is written.
---@class mermaid_text.railroad.Form
---@field comments table<string, string> what closes a comment, by the two characters that open it
---@field line_comment? fun(text: string, pos: integer, in_rule: boolean): boolean whether a comment to the end of the line is at `pos`
---@field name? string the pattern of a name, anchored with `^`; default NAME
---@field plain_quotes? boolean whether a `\` in quotes is a character like any other
---@field defines string[] the patterns of what may be between the name of a rule and its expression
---@field ending? string where the `;` of a rule must be, when not just after it
---@field expression fun(scanner: mermaid_text.railroad.Scanner): mermaid_text.railroad.Node|nil reads one; nil after an error

-- The names of rules, in most forms.
local NAME = "^[%a_][%w_%-]*"

-- What defines more alternatives of a rule that is above.
local EXTENDS = "=/"

-- A line that is no part of a text, with its line break. No other `\r` is in the text of a scanner.
local LEFT_OUT = "\r\n"

---What a sign after an element makes of it.
---@type table<string, mermaid_text.railroad.GroupKind>
M.POSTFIXES = { ["?"] = "optional", ["*"] = "zero_or_more", ["+"] = "one_or_more" }

-- The statements of the other diagram types that style: each takes its line.
---@type table<string, boolean>
local STYLING =
  { classDef = true, class = true, style = true, linkStyle = true, click = true, link = true, links = true }

---What the escapes of a text in quotes stand for here. Any other escaped character stands for itself.
---@type table<string, string>
local ESCAPES = { n = "\n", r = "\r", t = "\t" }

---Reads the source from left to right.
---@class mermaid_text.railroad.Scanner
---@field text string all lines, the one of the keyword included; see LEFT_OUT
---@field classes table<string, boolean> the classes that styling statements define
---@field pos integer
---@field last integer the position after the last thing that was read
---@field measure mermaid_text.Measure
---@field form mermaid_text.railroad.Form
---@field max_depth integer
---@field depth integer the brackets that are open
---@field items integer the terminals, names and special sequences read
---@field rule? string the name of the rule being read
---@field err? mermaid_text.Error the first error
---@field no_directive? boolean whether nothing closes a directive from here on
local Scanner = {}
Scanner.__index = Scanner

---Keep `err`, of the line that `pos` is on, unless there is one already.
---@param err mermaid_text.Error
---@param pos integer
---@return nil
function Scanner:stop(err, pos)
  local _, breaks = self.text:sub(1, pos - 1):gsub("\n", "")
  self.err = self.err or errors.at_line(err, breaks + 1)
  return nil
end

---Stop at what is next, which is not what the syntax has there. In a rule, the end of the text or the start of
---another rule or of a styling statement means that its `;` is missing.
---@return nil
function Scanner:fail()
  if self.err then
    return nil
  end
  local more = self:skip()
  if self.rule and (not more or self:rule_name() or self:at_styling()) then
    local message = ('the rule "%s" does not end with `;`%s'):format(
      Text.clip(self.rule, self.measure),
      self.form.ending and " " .. self.form.ending or ""
    )
    return self:stop(errors.syntax(message), self.last)
  end
  local rest = Text.strip(self.text:match("^[^\n]*", self.pos))
  return self:stop(errors.syntax(('cannot parse "%s"'):format(Text.clip(rest, self.measure))), self.pos)
end

---Move to the next character that is neither white space nor in a comment.
---@return boolean more whether there is one
function Scanner:skip()
  local text = self.text
  while true do
    self.pos = Text.skip_blanks(text, self.pos)
    local two = text:sub(self.pos, self.pos + 1)
    local closer = self.form.comments[two]
    if two == "%%" then
      local last
      if text:find("^{", self.pos + 2) and not self.no_directive then
        last = select(2, text:find("}%%", self.pos + 3, true))
        self.no_directive = not last
        -- As in the other types, one that another starts in is a comment.
        local other = text:find("%%{", self.pos + 3, true)
        last = last and not (other and other < last) and last or nil
      end
      self.pos = last and last + 1 or text:find("\n", self.pos, true) or #text + 1
    elseif closer then
      local _, last = text:find(closer, self.pos + 2, true)
      if not last then
        return true
      end
      self.pos = last + 1
    elseif self.form.line_comment and self.form.line_comment(text, self.pos, self.rule ~= nil) then
      self.pos = text:find("\n", self.pos, true) or #text + 1
    else
      return self.pos <= #text
    end
  end
end

---The next text when it matches `pattern`, which is then read.
---@param pattern string anchored with `^`
---@return string|nil
function Scanner:take(pattern)
  self:skip()
  local first, last = self.text:find(pattern, self.pos)
  if not first or not last then
    return nil
  end
  self.pos, self.last = last + 1, last + 1
  return self.text:sub(first, last)
end

---The next text when it is a name.
---@return string|nil
function Scanner:name()
  return self:take(self.form.name or NAME)
end

---Read past the classes and icons of a rule or an element. A `,` is no part of a class: it is before the next element.
function Scanner:skip_classes()
  local found
  repeat
    found = self:take("^:::[%w_%-]+") or self:take("^::icon%b()")
  until not found
end

---The name of the rule that starts here, or nil when none does. It is read only with `read`.
---@param read? boolean whether to read it, and what is between it and its expression
---@return string|nil name
---@return string|nil define what is between them
function Scanner:rule_name(read)
  local pos, last = self.pos, self.last
  local name = self:name()
  if name then
    self:skip_classes()
    for _, define in ipairs(self.form.defines) do
      local found = self:take("^" .. define)
      if found then
        if not read then
          self.pos, self.last = pos, last
        end
        return name, found
      end
    end
  end
  self.pos, self.last = pos, last
  return nil
end

---Whether a styling statement starts here, in a rule that is not closed. Its words may be names of rules too, so it must be
---a line with all the parts of one.
---@return boolean
function Scanner:at_styling()
  local text = self.text
  if not STYLING[text:match("^%a+", self.pos)] or not text:sub(self.last, self.pos - 1):find("\n", 1, true) then
    return false
  end
  local line = Text.strip(text:match("^[^\n]*", self.pos))
  local action = line:match("^click%s+%S+%s+()")
  if action then
    return Styling.is_action(line, action)
  end
  return Styling.is_statement(line, self.classes)
end

---The next text when it is the name of a rule in an expression, not the start of another rule or of a styling statement.
---@return string|nil
function Scanner:reference()
  self:skip()
  if self:rule_name() or self:at_styling() then
    return nil
  end
  return self:name()
end

---`raw`, a text that may be on several lines, without the lines that are no part of it.
---@param raw string as it is in the text of a scanner
---@return string
function M.without_left_out(raw)
  return (raw:gsub(LEFT_OUT, ""))
end

---A text in double or single quotes, which may be on several lines.
---@return string|nil
function Scanner:quoted()
  self:skip()
  local quoted, after = Text.read_quoted(self.text, self.pos, ESCAPES)
  if not quoted then
    return nil
  end
  local raw = self.text:sub(self.pos, after - 1)
  if raw:find(LEFT_OUT, 1, true) then
    quoted = Text.read_quoted(M.without_left_out(raw), 1, ESCAPES) or quoted
  end
  self.pos, self.last = after, after
  return (quoted:gsub("#(%w+);", Text.entity))
end

---Stop when something is nested deeper than the limit.
---@param depth integer
---@return boolean ok
function Scanner:check_depth(depth)
  if depth > self.max_depth and not self.err then
    self.err = errors.too_large(("too large to draw (nested %d deep)"):format(depth))
  end
  return not self.err
end

---What `read` gives between two brackets.
---@generic T
---@param closer string the pattern of the closing bracket; the opening one has been read
---@param read fun(scanner: mermaid_text.railroad.Scanner): T|nil
---@return T|nil
function Scanner:enclosed(closer, read)
  self.depth = self.depth + 1
  local result = self:check_depth(self.depth) and read(self) or nil
  self.depth = self.depth - 1
  if result == nil or not self:take(closer) then
    return self:fail()
  end
  return result
end

---@param kind mermaid_text.railroad.LeafKind
---@param text string
---@return mermaid_text.railroad.Node
function Scanner:leaf(kind, text)
  self.items = self.items + 1
  return { kind = kind, text = text, items = {}, height = 0 }
end

---An expression made of others. A sequence or a choice of one is that one.
---@param kind mermaid_text.railroad.GroupKind
---@param items mermaid_text.railroad.Node[]
---@param count? string how often what is repeated comes, when that is limited
---@return mermaid_text.railroad.Node|nil
function Scanner:group(kind, items, count)
  if #items == 1 and (kind == "sequence" or kind == "choice") then
    return items[1]
  end
  local height = 0
  for _, item in ipairs(items) do
    height = math.max(height, item.height)
  end
  if not self:check_depth(height + 1) then
    return nil
  end
  return { kind = kind, items = items, height = height + 1, count = count }
end

---One or more of what `read` gives, one after another, as a sequence.
---@param read fun(scanner: mermaid_text.railroad.Scanner): mermaid_text.railroad.Node|nil nil without an error at the end
---@param separator? string the pattern of what may be between two of them
---@return mermaid_text.railroad.Node|nil
function Scanner:sequence(read, separator)
  local items = {}
  local separated
  repeat
    local item = read(self)
    if not item then
      if self.err or separated or #items == 0 then
        return self:fail()
      end
      break
    end
    items[#items + 1] = item
    separated = separator and self:take(separator)
  until false
  return self:group("sequence", items)
end

---One or more of what `read` gives, as the branches of a choice.
---@param read fun(scanner: mermaid_text.railroad.Scanner): mermaid_text.railroad.Node|nil nil after an error
---@param separator string the pattern of what is between two of them
---@return mermaid_text.railroad.Node|nil
function Scanner:choice(read, separator)
  local items = {}
  repeat
    local item = read(self)
    if not item then
      return nil
    end
    items[#items + 1] = item
  until not self:take(separator)
  return self:group("choice", items)
end

---Add the alternatives of `expression` to a rule. Its choice grows in place, so that many additions take linear time.
---@param rule mermaid_text.railroad.Rule
---@param expression mermaid_text.railroad.Node
function Scanner:extend(rule, expression)
  local choice = rule.expression
  if choice.kind ~= "choice" then
    choice = { kind = "choice", items = { choice }, height = choice.height + 1 }
    rule.expression = choice
  end
  for _, item in ipairs(expression.kind == "choice" and expression.items or { expression }) do
    choice.items[#choice.items + 1] = item
    choice.height = math.max(choice.height, item.height + 1)
  end
  self:check_depth(choice.height)
end

---The text of a `title` line, or nil when it has none. A comment may follow it; in quotes, `%%` is text. Directives are
---skipped anywhere else.
---@param line string what follows the word
---@param form mermaid_text.railroad.Form
---@return string|nil
local function read_title(line, form)
  -- Quotes may come after a directive.
  local title = Text.strip(line:sub((Text.skip_comments(line, 1, false))))
  ---@type string|nil, integer
  local quoted, after
  if form.plain_quotes then
    local _
    _, quoted, after = title:match("^([\"'])(.-)%1()")
  else
    quoted, after = Text.read_quoted(title, 1, ESCAPES)
  end
  local rest = quoted and Text.strip(Text.without_directives(title:sub(after))) or ""
  local comment = rest:find("^%%%%") or (form.line_comment and form.line_comment(rest, 1, false))
  if quoted and (rest == "" or comment) then
    title = quoted
  else
    title = Text.without_directives(title, true)
    title = title:sub(1, (title:find("%%", 1, true) or #title + 1) - 1)
  end
  title = Text.strip((title:gsub("%s+", " "):gsub("#(%w+);", Text.entity)))
  return title ~= "" and title or nil
end

---Read a statement that is no rule, when one is here.
---@param model mermaid_text.Railroad gets the title
---@return boolean found
function Scanner:statement(model)
  local text, word = self.text, self.text:match("^%a+", self.pos)
  if not word or self:rule_name() then
    return false
  end
  local after = self.pos + #word
  local ends = after > #text or Text.skip_blanks(text, after) > after
  local line_end = text:find("\n", after, true) or #text + 1
  if STYLING[word] and ends then
    self.pos = line_end
    return true
  elseif word == "title" and ends and #model.rules == 0 then
    model.title, self.pos = read_title(text:sub(after, line_end - 1), self.form), line_end
    return true
  end
  -- As in the other types, these are read in any case and anywhere.
  word = word:lower()
  if word == "acctitle" or word == "accdescr" then
    local sign = Text.skip_blanks(text, after)
    if text:find("^:", sign) and sign < line_end then
      self.pos = line_end
      return true
    elseif word == "accdescr" and text:find("^{", sign) then
      local close = text:find("}", sign, true)
      if close then
        self.pos = close + 1
      else
        self:stop(errors.syntax("`accDescr` is not closed"), self.pos)
      end
      return true
    end
  end
  return false
end

---Read a diagram.
---@param lines string[] the lines of a mermaid_text.Source
---@param measure mermaid_text.Measure what cuts the text an error quotes
---@param form mermaid_text.railroad.Form
---@param max_depth? integer how deep expressions may be nested; default no limit
---@param left_out? table<integer, boolean> the lines that are no part of a text, as `read()` gives them
---@return mermaid_text.Railroad|nil
---@return mermaid_text.Error|nil err
function M.parse(lines, measure, form, max_depth, left_out)
  ---@type string[]
  local kept = {}
  for lnum, line in ipairs(lines) do
    kept[lnum] = left_out and left_out[lnum] and "\r" or line:gsub("\r", "")
  end
  local text = table.concat(kept, "\n")
  local start = Text.skip_blanks(text, 1)
  local scanner = setmetatable({
    text = text,
    classes = Styling.classes(lines),
    pos = text:match("^railroad[%w%-]*()", start) or start,
    last = 1,
    measure = measure,
    form = form,
    max_depth = max_depth or math.huge,
    depth = 0,
    items = 0,
  }, Scanner)
  ---@type mermaid_text.Railroad
  local model = { rules = {}, items = 0 }
  -- The last rule of each name, in lower case: only ABNF looks for one, and its names are the same in any case.
  ---@type table<string, mermaid_text.railroad.Rule>
  local rules = {}
  while not scanner.err and scanner:skip() do
    if not scanner:statement(model) then
      local at = scanner.pos
      local name, define = scanner:rule_name(true)
      local extended = name and define == EXTENDS and rules[name:lower()] or nil
      if name and define == EXTENDS and not extended then
        local message = ('the rule "%s" is not defined before `=/`'):format(Text.clip(name, measure))
        scanner:stop(errors.syntax(message), at)
        break
      end
      scanner.rule = name
      local expression = name and form.expression(scanner)
      if name and expression and scanner:take("^;") then
        if extended then
          scanner:extend(extended, expression)
        else
          local rule = { name = name, expression = expression }
          model.rules[#model.rules + 1] = rule
          rules[name:lower()] = rule
        end
        scanner.rule = nil
      else
        scanner:fail()
      end
    end
  end
  if scanner.err then
    return nil, scanner.err
  elseif #model.rules == 0 then
    return nil, errors.syntax("the diagram has no rules")
  end
  model.items = scanner.items
  return model
end

return M
