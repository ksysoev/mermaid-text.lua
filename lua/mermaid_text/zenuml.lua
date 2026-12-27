---@brief The parser of ZenUML diagrams: the lines of a `zenuml` diagram in, a sequence diagram
--- (mermaid_text.Sequence, lua/mermaid_text/sequence.lua) out, which that type's layout draws. The words come from
--- lua/mermaid_text/zenuml_scanner.lua; the grammar is that of Mermaid's own parser. What each statement becomes:
---
--- - `A.method(x)`, a call, is a message with a filled arrowhead from the participant whose block it is in. At the
---   top that is the one of `@Starter`, or a column with a mark for a caller without a name. With a block (`{ … }`) it
---   activates `A`, and a reply ends that: the `return` that ends the block, or one without text;
--- - `x = A.method()` has a reply with the text `x`;
--- - `A->B: text` is a message with an open arrowhead;
--- - `new A(x)` is a message `«create» (x)`; the participant is at the top, as every other one;
--- - `return x`, `@return` and `A-->B: x` are dotted messages;
--- - `if`, `while`, `for`, `forEach`, `loop`, `opt`, `par`, `critical`, `section` and `try` are blocks;
--- - `// comment` is a note over the participants of the message below it, or of the first one in the block below it.
---
--- Anything else is an error that names the line and the construct. Errors are returned, not thrown.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Scanner = require("mermaid_text.zenuml_scanner")
local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local M = {}

---The word a ZenUML diagram starts with.
M.KEYWORD = "zenuml"

-- The id of the caller without a name. No name has a line break.
local STARTER = "\n"

---What is known of a participant, besides its id.
---@class mermaid_text.zenuml.Declared
---@field alias? string
---@field mark? string its annotator, in lower case
---@field stereotype? string

---Where a statement is: at the top, or in a block.
---@class mermaid_text.zenuml.Context
---@field caller? string the participant whose block it is, nil at the top
---@field parent? string the one that called it
---@field items mermaid_text.sequence.Item[] where what it draws goes
---@field depth integer how many blocks it is in
---@field reply? mermaid_text.sequence.Message the reply to `parent` that its last statement so far is
---@field replied? boolean whether each part of the block that is its last statement so far ends with such a reply

---What a call, a creation or a reply starts with: the variable that its value goes to.
---@class mermaid_text.zenuml.Assigned
---@field name? string

---Reads the tokens from the first to the last. A method that reads something returns whether it could; when it could
---not, `err` is why.
---@class mermaid_text.zenuml.Parser
---@field tokens mermaid_text.zenuml.Token[]
---@field pos integer the index of the token being read
---@field lines string[]
---@field source string the lines, joined
---@field sequence mermaid_text.Sequence
---@field declared table<string, mermaid_text.zenuml.Declared> by the id of a participant
---@field starter? string the participant of `@Starter`
---@field head_ended boolean whether a name alone is a call, not a participant, whatever is before it
---@field comments string[] those that were read since the last statement
---@field max_depth integer
---@field measure mermaid_text.Measure
---@field err? mermaid_text.Error
local Parser = {}
Parser.__index = Parser

---The kinds of tokens a statement ends at.
---@type table<mermaid_text.zenuml.Kind, boolean>
local ENDS = { newline = true, [";"] = true, ["}"] = true, comment = true, ["end"] = true }

---The kinds of tokens a participant may be declared with after another one on the same line.
---@type table<mermaid_text.zenuml.Kind, boolean>
local DECLARES = { name = true, string = true, annotator = true, stereotype = true }

---@return mermaid_text.zenuml.Token
function Parser:token()
  return self.tokens[self.pos]
end

---The kind of the token `offset` tokens after the one being read.
---@param offset? integer default 0
---@return mermaid_text.zenuml.Kind
function Parser:kind(offset)
  return (self.tokens[self.pos + (offset or 0)] or self.tokens[#self.tokens]).kind
end

---Move to the next token when this one is of `kind`.
---@param kind mermaid_text.zenuml.Kind
---@return boolean
function Parser:eat(kind)
  if self:kind() ~= kind then
    return false
  end
  self.pos = self.pos + 1
  return true
end

---Stop with an error on the line of `token`.
---@param message string
---@param token? mermaid_text.zenuml.Token default the one being read
---@return false
function Parser:fail(message, token)
  self.err = errors.at_line(errors.syntax(message), (token or self:token()).lnum)
  return false
end

---Stop at a construct that Mermaid draws and this package does not.
---@param what string the construct, with its verb
---@return false
function Parser:unsupported(what)
  self.err = errors.not_supported(what, self:token().lnum)
  return false
end

---Stop at a token that has no place where it is.
---@return false
function Parser:unexpected()
  local token = self:token()
  if token.kind == "unclosed" then
    local what = token.text:find("^accDescr") and "`accDescr`"
      or token.text:find("^/%*") and "a comment"
      or "a text in quotes"
    return self:fail(what .. " is not closed")
  end
  -- What a line break or the end of the source cuts short is the statement before it.
  local lnum = token.lnum
  while lnum > 1 and Text.trim(self.lines[lnum] or "") == "" do
    lnum = lnum - 1
  end
  self.err = errors.cannot_parse(Text.trim(self.lines[lnum]), self.measure, lnum)
  return false
end

---The participant `id`, added as the last one when nothing named it before.
---@param id string
---@return mermaid_text.zenuml.Declared
function Parser:participant(id)
  local declared = self.declared[id]
  if not declared then
    declared = {}
    self.declared[id] = declared
    table.insert(self.sequence.participants, { id = id, label = {}, actor = false })
  end
  return declared
end

---The participant that a statement of `context` is a message of, when it names none.
---@param context mermaid_text.zenuml.Context
---@return string
function Parser:caller(context)
  local caller = context.caller or self.starter
  if caller then
    return caller
  end
  if not self.declared[STARTER] then
    self.declared[STARTER] = {}
    table.insert(self.sequence.participants, 1, { id = STARTER, label = {}, actor = false, start = true })
  end
  return STARTER
end

---Skip line breaks, `;` and comments; the comments are kept for the next statement.
function Parser:skip_separators()
  while true do
    local token = self:token()
    if token.kind == "comment" then
      self.comments[#self.comments + 1] = token.text
    elseif token.kind ~= "newline" and token.kind ~= ";" then
      return
    end
    self.pos = self.pos + 1
  end
end

---Skip the tokens of `kind`, and those of `other`.
---@param kind mermaid_text.zenuml.Kind
---@param other? mermaid_text.zenuml.Kind
function Parser:skip(kind, other)
  while self:kind() == kind or self:kind() == other do
    self.pos = self.pos + 1
  end
end

---Move to the next part of a block, a token of `kind` after line breaks and comments, if there is one.
---@param kind mermaid_text.zenuml.Kind
---@return boolean
function Parser:next_part(kind)
  local pos = self.pos
  while self.tokens[pos].kind == "newline" or self.tokens[pos].kind == "comment" do
    pos = pos + 1
  end
  if self.tokens[pos].kind ~= kind then
    return false
  end
  self.pos = pos
  return true
end

---The comments above a statement, which takes them. Their markdown is drawn as plain text.
---@return string[]|nil lines nil when there is no text in them
function Parser:take_comments()
  ---@type string[]
  local lines = {}
  for _, comment in ipairs(self.comments) do
    util.extend(lines, Text.label_lines(Text.strip_markers(comment)) or {})
  end
  self.comments = {}
  return #lines > 0 and lines or nil
end

---Add a note with `lines`, those of comments, over one or two participants.
---@param items mermaid_text.sequence.Item[]
---@param at integer its place among `items`
---@param lines string[]|nil
---@param from string
---@param to string
function Parser:add_comment(items, at, lines, from, to)
  if not lines then
    return
  end
  local counts = self.sequence.counts
  counts.items = counts.items + 1
  table.insert(items, at, { kind = "note", place = "over", actors = { from, to ~= from and to or nil }, text = lines })
end

---Add a message, with the comments above it.
---@param context mermaid_text.zenuml.Context
---@param from string
---@param to string
---@param text string
---@param style mermaid_text.sequence.Style
---@param head mermaid_text.sequence.Head
---@return mermaid_text.sequence.Message
function Parser:add_message(context, from, to, text, style, head)
  self:add_comment(context.items, #context.items + 1, self:take_comments(), from, to)
  ---@type mermaid_text.sequence.Message
  local message = {
    kind = "message",
    from = from,
    to = to,
    text = Text.label_lines(text) or {},
    style = style,
    head = head,
    activate = false,
    deactivate = false,
  }
  table.insert(context.items, message)
  local counts = self.sequence.counts
  counts.items = counts.items + 1
  return message
end

---Add a reply. One from the participant whose block it is in to the one that called it may end the block.
---@param context mermaid_text.zenuml.Context
---@param from string
---@param to string
---@param text string
---@return mermaid_text.sequence.Message
function Parser:add_reply(context, from, to, text)
  local reply = self:add_message(context, from, to, text, "dotted", "arrow")
  if from == context.caller and to == context.parent then
    context.reply = reply
  end
  return reply
end

---Read a name, or a string that stands for one.
---@return string|nil
function Parser:read_name()
  local token = self:token()
  if token.kind ~= "name" and token.kind ~= "string" then
    self:unexpected()
    return nil
  end
  self.pos = self.pos + 1
  return token.text
end

---Read the name of a participant, which is one of the diagram from here on.
---@return string|nil
function Parser:read_participant()
  local id = self:read_name()
  if id then
    self:participant(id)
  end
  return id
end

---The icons before `token`, as they are written, with the blanks after them: "" for none.
---@param token mermaid_text.zenuml.Token
---@return string
function Parser:icons(token)
  return token.icon and self.source:sub(token.icon, token.first - 1) or ""
end

---Read what is in brackets, as it is written.
---@return string|nil
function Parser:read_brackets()
  local opener = self:token()
  local depth = 0
  while true do
    local token = self:token()
    if token.kind == "(" then
      depth = depth + 1
    elseif token.kind == ")" then
      depth = depth - 1
    elseif token.kind == "unclosed" then
      self:unexpected()
      return nil
    elseif token.kind == "end" then
      self:fail("a bracket is not closed", opener)
      return nil
    end
    self.pos = self.pos + 1
    if depth == 0 then
      return self.source:sub(opener.last + 1, token.first - 1)
    end
  end
end

---Read what is in brackets, with the brackets, if there are any.
---@return string|nil args "" for none, nil after an error
function Parser:read_arguments()
  if self:kind() ~= "(" then
    return ""
  end
  local args = self:read_brackets()
  return args and "(" .. util.trim(args) .. ")"
end

---The text of a message after its `:`, if there is one. A `\n` in it is a line break.
---@return string
function Parser:read_text()
  local token = self:eat(":") and self:token()
  if not token or not self:eat("text") then
    return ""
  end
  return (token.text:gsub("\\n", "<br>"))
end

---Read a block, `{ … }`.
---@param context mermaid_text.zenuml.Context of what is in it
---@return boolean
function Parser:read_block(context)
  local opener = self:token()
  if not self:eat("{") then
    return self:unexpected()
  end
  local counts = self.sequence.counts
  counts.depth = math.max(counts.depth, context.depth)
  -- Here, as reading goes as deep as the blocks.
  if context.depth > self.max_depth then
    self.err = errors.too_large(("too large to draw (blocks nested %d deep)"):format(context.depth))
    return false
  end
  return self:read_statements(context, opener)
end

---Read the statements of the diagram, or of a block with its `}`.
---@param context mermaid_text.zenuml.Context
---@param opener? mermaid_text.zenuml.Token the `{` of the block
---@return boolean
function Parser:read_statements(context, opener)
  while true do
    self:skip_separators()
    local kind = self:kind()
    if kind == "end" or kind == "}" then
      self.comments = {}
      if kind == "end" and opener then
        return self:fail("a block is not closed", opener)
      elseif kind == "}" and not opener then
        return self:fail("`}` without a block")
      end
      self:eat("}")
      return true
    end
    context.reply, context.replied = nil, nil
    if not self:read_statement(context) then
      return false
    end
  end
end

---Read a declaration: `@Database <<main>> A as "Orders DB" #ccc 120`. The color and the width are not drawn.
---@param context mermaid_text.zenuml.Context
---@return boolean
function Parser:read_declaration(context)
  self.comments = {}
  ---@type string|nil, string|nil
  local mark, stereotype
  local starts, bare = false, true
  while self:kind() == "annotator" or self:kind() == "stereotype" do
    local token = self:token()
    local text = token.text:lower()
    if token.kind == "stereotype" then
      stereotype = token.text
    elseif text == "starter" then
      starts = true
    else
      mark = text
    end
    bare = false
    self.pos = self.pos + 1
  end
  local id = self:read_participant()
  if not id then
    return false
  end
  local declared = self.declared[id]
  if self:eat("as") then
    local alias = self:read_name()
    if not alias then
      return false
    end
    declared.alias = alias
  end
  declared.mark = mark or declared.mark
  declared.stereotype = stereotype or declared.stereotype
  self.starter = starts and id or self.starter
  self:skip("color", "number")
  -- A block without a keyword may follow a name on its line.
  local block = bare and context.depth == 0 and self:kind() == "{"
  return ENDS[self:kind()] or DECLARES[self:kind()] or block or self:unexpected()
end

---Read `@Starter(A)`.
---@return boolean
function Parser:read_starter()
  self.comments = {}
  self.pos = self.pos + 2
  self:skip("newline")
  local id = self:read_participant()
  if not id then
    return false
  end
  self:skip("newline")
  self.starter, self.head_ended = id, true
  return self:eat(")") or self:unexpected()
end

---Add a call or a creation, and read its block, if there is one.
---@param context mermaid_text.zenuml.Context
---@param from string
---@param to string
---@param text string
---@param assigned mermaid_text.zenuml.Assigned
---@return boolean
function Parser:finish_call(context, from, to, text, assigned)
  local replies = from ~= to
  if assigned.name and not replies then
    -- A reply to itself would say no more.
    text = assigned.name .. " = " .. text
  end
  local message = self:add_message(context, from, to, text, "normal", "arrow")
  local has_block = self:kind() == "{"
  if not has_block and not (assigned.name and replies) then
    return true
  end
  message.activate = true
  ---@type mermaid_text.zenuml.Context
  local block = { caller = to, parent = from, items = context.items, depth = context.depth + 1 }
  if has_block and not self:read_block(block) then
    return false
  end
  if replies and (assigned.name or not (block.reply or block.replied)) then
    self:add_message(context, to, from, assigned.name or "", "dotted", "arrow").deactivate = true
  elseif block.reply then
    block.reply.deactivate = true
  else
    table.insert(context.items, { kind = "deactivate", actor = to })
    local counts = self.sequence.counts
    counts.activations = counts.activations + 1
  end
  return true
end

---Read the name of a method, which may be a keyword, or a chain of calls: `m1().m2(x)`.
---@return string|nil
function Parser:read_method()
  ---@type string[]
  local parts = {}
  repeat
    local token = self:token()
    if token.kind ~= "name" and token.kind ~= "string" and not token.word then
      self:unexpected()
      return nil
    end
    self.pos = self.pos + 1
    local args = self:read_arguments()
    if not args then
      return nil
    end
    parts[#parts + 1] = token.text .. args
  until not self:eat(".")
  return table.concat(parts, ".")
end

---Read `A.method(x)`.
---@param context mermaid_text.zenuml.Context
---@param from string|nil the caller, when it is written
---@param assigned mermaid_text.zenuml.Assigned
---@return boolean
function Parser:read_call(context, from, assigned)
  local to = self:read_participant()
  if not to then
    return false
  elseif not self:eat(".") then
    return self:unexpected()
  end
  local method = self:read_method()
  return method ~= nil and self:finish_call(context, from or self:caller(context), to, method, assigned)
end

---Read `method(x)` or `method`: a call of the caller's own.
---@param context mermaid_text.zenuml.Context
---@param assigned mermaid_text.zenuml.Assigned
---@return boolean
function Parser:read_self_call(context, assigned)
  local method = self:read_name()
  local args = method and self:read_arguments()
  if not method or not args then
    return false
  end
  local caller = self:caller(context)
  return self:finish_call(context, caller, caller, method .. args, assigned)
end

---Read `new A(x)`. The participant of `a = new A()` is `a:A`, as in Mermaid.
---@param context mermaid_text.zenuml.Context
---@param from string|nil the caller, when it is written
---@param assigned mermaid_text.zenuml.Assigned
---@return boolean
function Parser:read_creation(context, from, assigned)
  self.pos = self.pos + 1
  local type_name = self:read_name()
  if not type_name then
    return false
  end
  local id = assigned.name and assigned.name .. ":" .. type_name or type_name
  self:participant(id)
  local args = self:read_arguments()
  if not args then
    return false
  end
  local text = (args == "" or args == "()") and "«create»" or "«create» " .. args
  return self:finish_call(context, from or self:caller(context), id, text, assigned)
end

---Read the call or the creation of an assignment, after its `=`.
---@param context mermaid_text.zenuml.Context
---@param assigned mermaid_text.zenuml.Assigned
---@return boolean
function Parser:read_value(context, assigned)
  if self:kind() == "modifier" and self:token().text == "await" then
    self.pos = self.pos + 1
  end
  ---@type string|nil
  local from
  if self:kind(1) == "->" then
    from = self:read_participant()
    if not from then
      return false
    end
    self.pos = self.pos + 1
  end
  if self:kind() == "new" then
    return self:read_creation(context, from, assigned)
  elseif from or self:kind(1) == "." then
    return self:read_call(context, from, assigned)
  elseif self:kind(1) == "(" or ENDS[self:kind(1)] then
    return self:read_self_call(context, assigned)
  end
  return self:unexpected()
end

---Read `x = …` or `Type x = …`.
---@param context mermaid_text.zenuml.Context
---@return boolean
function Parser:read_assignment(context)
  local name = self:read_name()
  if name and self:kind() == "name" then
    name = self:read_name()
  end
  if not name then
    return false
  elseif not self:eat("=") then
    return self:unexpected()
  end
  return self:read_value(context, { name = name })
end

---Read a statement that starts with `const`, `readonly`, `static` or `await`.
---@param context mermaid_text.zenuml.Context
---@return boolean
function Parser:read_modified(context)
  if self:token().text == "await" then
    return self:read_value(context, {})
  end
  self.pos = self.pos + 1
  return self:read_assignment(context)
end

---Read `A->B: text`, `A->B.method()` or `A->new B()`.
---@param context mermaid_text.zenuml.Context
---@return boolean
function Parser:read_arrow(context)
  local from = self:read_participant()
  if not from then
    return false
  end
  self.pos = self.pos + 1
  if self:kind() == "new" then
    return self:read_creation(context, from, {})
  elseif self:kind(1) == "." then
    return self:read_call(context, from, {})
  end
  return self:read_target(context, from)
end

---Read `B: text`, the receiver and the text of a message.
---@param context mermaid_text.zenuml.Context
---@param from string
---@return boolean
function Parser:read_target(context, from)
  local to = self:read_participant()
  if not to then
    return false
  end
  self:add_message(context, from, to, self:read_text(), "normal", "open")
  return true
end

---Read `A-->B: text`, or `A->B: text` after `@return`.
---@param context mermaid_text.zenuml.Context
---@return boolean
function Parser:read_written_reply(context)
  local from = self:read_participant()
  if not from then
    return false
  elseif not self:eat("->") and not self:eat("-->") then
    return self:unexpected()
  end
  local to = self:read_participant()
  if not to then
    return false
  end
  self:add_reply(context, from, to, self:read_text())
  return true
end

---Read `return x`.
---@param context mermaid_text.zenuml.Context
---@return boolean
function Parser:read_return(context)
  self.pos = self.pos + 1
  local first = self:token()
  local last = first.first - 1
  while not ENDS[self:kind()] do
    if self:kind() == "unclosed" then
      return self:unexpected()
    elseif self:kind() == "(" then
      -- What ends a statement is part of the value in here.
      if not self:read_brackets() then
        return false
      end
    else
      self.pos = self.pos + 1
    end
    last = self.tokens[self.pos - 1].last
  end
  local value = self.source:sub(first.first, last)
  if first.kind == "string" and first.last == last then
    value = first.text
  end
  value = self:icons(first) .. value
  local from = self:caller(context)
  self:add_reply(context, from, context.parent or from, value)
  return true
end

---Read a statement that starts with a name.
---@param context mermaid_text.zenuml.Context
---@return boolean
function Parser:read_named(context)
  local following = self:kind(1)
  if following == "->" then
    return self:read_arrow(context)
  elseif following == "-->" then
    return self:read_written_reply(context)
  elseif following == ":" then
    return self:read_target(context, self:caller(context))
  elseif following == "." then
    return self:read_call(context, nil, {})
  elseif following == "(" then
    return self:read_self_call(context, {})
  elseif following == "=" or self:kind() == "name" and following == "name" and self:kind(2) == "=" then
    return self:read_assignment(context)
  end
  -- Names are participants up to the first message, and calls after it.
  local head = context.depth == 0 and #context.items == 0 and not self.head_ended
  if head or following == "as" or following == "color" or following == "number" then
    return self:read_declaration(context)
  end
  return self:read_self_call(context, {})
end

---Read an annotator: `@return`, `@Starter(A)`, or the one of a participant.
---@param context mermaid_text.zenuml.Context
---@return boolean
function Parser:read_annotator(context)
  local word = self:token().text:lower()
  if word == "return" or word == "reply" then
    self.pos = self.pos + 1
    self:skip_separators()
    return self:read_written_reply(context)
  elseif word == "starter" and self:kind(1) == "(" then
    return self:read_starter()
  end
  return self:read_declaration(context)
end

---The participants of the first message among `items`, those of the blocks among them included.
---@param items mermaid_text.sequence.Item[]
---@return string|nil from
---@return string|nil to
local function first_ends(items)
  for _, item in ipairs(items) do
    if item.kind == "message" then
      return item.from, item.to
    elseif item.kind == "block" then
      for _, section in ipairs(item.sections) do
        local from, to = first_ends(section.items)
        if from then
          return from, to
        end
      end
    end
  end
end

---Start a block, whose parts `read_part()` adds.
---@param context mermaid_text.zenuml.Context
---@param type mermaid_text.sequence.BlockType
---@return mermaid_text.sequence.Block
function Parser:open_block(context, type)
  ---@type mermaid_text.sequence.Block
  local block = { kind = "block", type = type, sections = {} }
  table.insert(context.items, block)
  local counts = self.sequence.counts
  counts.blocks = counts.blocks + 1
  return block
end

---Put the comments above a block over the participants of the first message in it.
---@param context mermaid_text.zenuml.Context
---@param block mermaid_text.sequence.Block the last item of `context`
---@param comments string[]|nil
function Parser:comment_block(context, block, comments)
  local from, to = first_ends({ block })
  from = from or context.caller or (self.sequence.participants[1] or {}).id
  if from then
    self:add_comment(context.items, #context.items, comments, from, to or from)
  end
end

---Read a part of a block: what is in brackets after its keyword, and its statements. Without `{ … }` it is empty, as in
---Mermaid.
---@param context mermaid_text.zenuml.Context
---@param block mermaid_text.sequence.Block
---@param word string|nil the word on the line that divides it from the part before it
---@param label string its text
---@param needs_block? boolean
---@return boolean ok
---@return boolean replied whether it ends with a reply to the caller
function Parser:read_part(context, block, word, label, needs_block)
  local lines = Text.label_lines(label)
  ---@type mermaid_text.sequence.Section
  local section = { label = lines and table.concat(lines, " ") or "", word = word, items = {} }
  table.insert(block.sections, section)
  self:next_part("{")
  if self:kind() ~= "{" and not needs_block then
    return true, false
  end
  ---@type mermaid_text.zenuml.Context
  local inner = { caller = context.caller, parent = context.parent, items = section.items, depth = context.depth + 1 }
  local ok = self:read_block(inner)
  return ok, inner.reply ~= nil or inner.replied == true
end

---The text in brackets, without them, or "" when there are none.
---@return string|nil
function Parser:read_condition()
  if self:kind() ~= "(" then
    return ""
  end
  return self:read_brackets()
end

---Read `if (x) { … } else if (y) { … } else { … }`.
---@param context mermaid_text.zenuml.Context
---@return boolean
function Parser:read_if(context)
  local comments = self:take_comments()
  self.pos = self.pos + 1
  if self:kind() ~= "(" and self:kind() ~= "{" then
    return self:unexpected()
  end
  local block = self:open_block(context, "alt")
  ---@type string|nil
  local word
  local replied, last = true, false
  repeat
    local label = self:read_condition()
    if not label then
      return false
    end
    local ok, part_replied = self:read_part(context, block, word, label)
    if not ok then
      return false
    end
    replied = replied and part_replied
    if last or not self:next_part("else") then
      break
    end
    self.pos = self.pos + 1
    last = not self:eat("if")
    word = last and "else" or "else if"
  until false
  context.replied = replied and last
  self:comment_block(context, block, comments)
  return true
end

---Read `try { … } catch (e) { … } finally { … }`.
---@param context mermaid_text.zenuml.Context
---@return boolean
function Parser:read_try(context)
  local comments = self:take_comments()
  self.pos = self.pos + 1
  local block = self:open_block(context, "try")
  local ok, replied = self:read_part(context, block, nil, "", true)
  if not ok then
    return false
  end
  while self:next_part("catch") do
    self.pos = self.pos + 1
    local label = self:read_condition()
    if not label then
      return false
    end
    local part_ok, part_replied = self:read_part(context, block, "catch", label, true)
    if not part_ok then
      return false
    end
    replied = replied and part_replied
  end
  if self:next_part("finally") then
    self.pos = self.pos + 1
    local part_ok, part_replied = self:read_part(context, block, "finally", "", true)
    if not part_ok then
      return false
    end
    -- It is run after each of the others.
    replied = replied or part_replied
  end
  context.replied = replied
  self:comment_block(context, block, comments)
  return true
end

---Read the text of a block of one part: in brackets, in quotes, or as words.
---@return string|nil
function Parser:read_label()
  local first = self:token()
  if first.kind == "(" then
    return self:read_brackets()
  elseif self:eat("string") then
    return self:icons(first) .. first.text
  elseif first.kind ~= "name" then
    return ""
  end
  self:skip("name", "number")
  return self:icons(first) .. self.source:sub(first.first, self.tokens[self.pos - 1].last)
end

---Read a block of one part: `while (x) { … }`, `opt { … }`, `section "Checkout" { … }`, or `{ … }` alone.
---@param type mermaid_text.sequence.BlockType
---@param always? boolean whether what is in it always happens, so that a reply that ends it ends the block around it
---@return fun(self: mermaid_text.zenuml.Parser, context: mermaid_text.zenuml.Context): boolean
local function single(type, always)
  return function(self, context)
    local comments = self:take_comments()
    if self:kind() ~= "{" then
      self.pos = self.pos + 1
    end
    local label = self:read_label()
    if not label then
      return false
    end
    local block = self:open_block(context, type)
    local ok, replied = self:read_part(context, block, nil, label)
    if not ok then
      return false
    end
    context.replied = always and replied
    self:comment_block(context, block, comments)
    return true
  end
end

---What reads a statement that this package does not draw.
---@param what string the construct, with its verb
---@return fun(self: mermaid_text.zenuml.Parser): boolean
local function not_drawn(what)
  return function(self)
    return self:unsupported(what)
  end
end

---What reads a statement, by the kind of its first token.
---@type table<mermaid_text.zenuml.Kind, fun(self: mermaid_text.zenuml.Parser, context: mermaid_text.zenuml.Context): boolean>
local READERS = {
  name = Parser.read_named,
  string = Parser.read_named,
  annotator = Parser.read_annotator,
  stereotype = Parser.read_declaration,
  modifier = Parser.read_modified,
  new = function(self, context)
    return self:read_creation(context, nil, {})
  end,
  ["return"] = Parser.read_return,
  title = function(self)
    self.comments = {}
    local lines = Text.label_lines(self:token().text)
    self.sequence.title = lines and table.concat(lines, " ") or ""
    self.pos = self.pos + 1
    return true
  end,
  ["if"] = Parser.read_if,
  try = Parser.read_try,
  loop = single("loop"),
  opt = single("opt"),
  par = single("par"),
  critical = single("critical", true),
  section = single("section", true),
  ["{"] = single("section", true),
  group = not_drawn("participant groups are"),
  ref = not_drawn("references (`ref`) are"),
  divider = not_drawn("dividers (`==`) are"),
}

---Read a statement.
---@param context mermaid_text.zenuml.Context
---@return boolean
function Parser:read_statement(context)
  local reader = READERS[self:kind()]
  if not reader then
    return self:unexpected()
  end
  return reader(self, context)
end

---Read the header, the first statement of a diagram: its keyword.
---@return boolean
function Parser:read_header()
  self:skip("newline", "comment")
  local token = self:token()
  local word = token.text:match("^%S+") or ""
  if not Source.is_keyword(word, { M.KEYWORD }) then
    self.err = errors.unknown_type(word, self.measure)
    return false
  end
  self.pos = self.pos + 1
  return ENDS[self:kind()] and self:kind() ~= "}" or self:unexpected()
end

---Give the participants their texts: the marks of each above its alias or its id.
function Parser:label_participants()
  for _, participant in ipairs(self.sequence.participants) do
    if not participant.start then
      local declared = self.declared[participant.id]
      for _, mark in ipairs({ declared.mark or false, declared.stereotype or false }) do
        if mark then
          util.extend(participant.label, Text.label_lines("«" .. mark .. "»") or {})
        end
      end
      local name = declared.alias or participant.id
      util.extend(participant.label, Text.label_lines(name) or { name })
      participant.actor = declared.mark == "actor"
    end
  end
end

---Parse a ZenUML diagram.
---@param lines string[] the lines of the diagram, as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@param max_depth integer the most blocks nested in each other
---@return mermaid_text.Sequence|nil sequence
---@return mermaid_text.Error|nil err
function M.parse(lines, measure, max_depth)
  local source = table.concat(lines, "\n")
  ---@type mermaid_text.Sequence
  local sequence = { participants = {}, items = {}, counts = { items = 0, activations = 0, blocks = 0, depth = 0 } }
  ---@type mermaid_text.zenuml.Parser
  local parser = setmetatable({
    tokens = Scanner.scan(source),
    pos = 1,
    lines = lines,
    source = source,
    sequence = sequence,
    declared = {},
    head_ended = false,
    comments = {},
    max_depth = max_depth,
    measure = measure,
  }, Parser)
  if not parser:read_header() or not parser:read_statements({ items = sequence.items, depth = 0 }) then
    return nil, parser.err
  end
  if #sequence.participants == 0 then
    return nil, errors.syntax("the diagram is empty")
  end
  parser:label_participants()
  return sequence
end

return M
