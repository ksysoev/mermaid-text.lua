---@brief The parser of git graphs (`gitGraph`): the lines of a diagram in, its branches and commits out. It follows the
--- grammar and the checks of Mermaid 13: a statement for each line, which commits, makes a branch, goes to one, merges
--- one or copies a commit. What Mermaid reports as a mistake is an error here too.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

---The words a git graph starts with. The colon is part of the word when no direction comes before it.
M.KEYWORDS = { "gitGraph", "gitGraph:" }

---The name of the branch that every graph has. Another one is chosen by `mainBranchName` in Mermaid's configuration,
---which is not read.
local MAIN = "main"

---Where the time goes: to the right, down or up.
---@alias mermaid_text.gitgraph.Direction "LR"|"TB"|"BT"

---@alias mermaid_text.gitgraph.CommitType "NORMAL"|"REVERSE"|"HIGHLIGHT"

---@class mermaid_text.gitgraph.Branch
---@field name string as the source writes it
---@field label string its name to show, on one line
---@field order integer
---@field index integer its place among the branches, once sorted, from 1
---@field head? mermaid_text.gitgraph.Commit the last commit, of another branch while this one has none

---@class mermaid_text.gitgraph.Commit
---@field branch mermaid_text.gitgraph.Branch
---@field type mermaid_text.gitgraph.CommitType
---@field id? string as the source gives it
---@field label string[] the lines of the id to show, none for an id Mermaid would generate
---@field tags string[] to show, each on one line
---@field parent? mermaid_text.gitgraph.Commit the commit before it, maybe of another branch
---@field merged? mermaid_text.gitgraph.Commit of a merge: the head of the branch that it merges
---@field picked? mermaid_text.gitgraph.Commit of a cherry-pick: the commit it copies

---@class mermaid_text.gitgraph.Diagram
---@field direction mermaid_text.gitgraph.Direction
---@field branches mermaid_text.gitgraph.Branch[] in the order of their lanes
---@field commits mermaid_text.gitgraph.Commit[] in the order of the source
---@field title? string of a `title` statement, on one line

---Lines that style a diagram or make it clickable. Mermaid has none of them in git graphs.
---@type table<string, boolean>
local STYLING = {
  classDef = true,
  class = true,
  style = true,
  linkStyle = true,
  click = true,
  link = true,
  links = true,
}

---The words that are a branch's name only in quotes.
---@type table<string, boolean>
local RESERVED = {
  gitGraph = true,
  commit = true,
  branch = true,
  checkout = true,
  switch = true,
  merge = true,
  ["cherry-pick"] = true,
  NORMAL = true,
  REVERSE = true,
  HIGHLIGHT = true,
  LR = true,
  TB = true,
  BT = true,
}

---@type table<string, mermaid_text.gitgraph.CommitType>
local TYPES = { NORMAL = "NORMAL", REVERSE = "REVERSE", HIGHLIGHT = "HIGHLIGHT" }

---What the escapes of a quoted text stand for. Any other escaped character stands for itself.
---@type table<string, string>
local ESCAPES = { b = "", f = "", v = "", ["0"] = "", n = "\n", r = "\n", t = "\t" }

---The options of a statement.
---@class mermaid_text.gitgraph.Options
---@field id? string
---@field parent? string
---@field type? mermaid_text.gitgraph.CommitType
---@field tags string[]

---@class mermaid_text.gitgraph.Parser
---@field text string the lines, joined by "\n"
---@field pos integer where the next token is looked for
---@field lnum integer the line of `pos`
---@field start integer where the statement being read starts
---@field first integer the line of `start`
---@field measure mermaid_text.Measure
---@field main_renamed boolean
---@field branches mermaid_text.gitgraph.Branch[] in the order of the source
---@field by_name table<string, mermaid_text.gitgraph.Branch>
---@field commits mermaid_text.gitgraph.Commit[]
---@field by_id table<string, mermaid_text.gitgraph.Commit> the last commit of each id
---@field current mermaid_text.gitgraph.Branch
---@field title? string
local Parser = {}
Parser.__index = Parser

---`raw`, a text of the source, as lines to show.
---@param raw string
---@return string[] lines none for a blank text
local function shown_lines(raw)
  return Text.label_lines((raw:gsub("\n", "<br>"))) or {}
end

---`raw`, a text of the source, as one line to show.
---@param raw string
---@return string
local function shown(raw)
  return Text.trim(table.concat(shown_lines(raw), " "))
end

---The error for a statement that Mermaid's grammar does not have.
---@return mermaid_text.Error
function Parser:unknown()
  local line = Text.trim(self.text:match("^[^\n]*", self.start))
  return errors.cannot_parse(line, self.measure, self.first)
end

---The error for a statement that Mermaid refuses.
---@param message string
---@return mermaid_text.Error
function Parser:refuse(message)
  return errors.at_line(errors.syntax(message), self.first)
end

---`name` in quotes, for a message.
---@param name string
---@return string
function Parser:quote(name)
  return ('"%s"'):format(Text.clip((name:gsub("%s+", " ")), self.measure))
end

---Go past the blanks at the current position, no-break spaces included, but not past the end of the line.
function Parser:skip_blanks()
  local pos = self.text:match("^[ \t\r]*()", self.pos)
  while self.text:sub(pos, pos + #Text.NBSP - 1) == Text.NBSP do
    pos = self.text:match("^[ \t\r]*()", pos + #Text.NBSP)
  end
  self.pos = pos --[[@as integer]]
end

---Read `pattern`, which matches no line break, after the blanks at the current position.
---@param pattern string anchored
---@return string|nil
function Parser:take(pattern)
  self:skip_blanks()
  local first, last = self.text:find(pattern, self.pos)
  if not first then
    return nil
  end
  self.pos = last + 1
  return self.text:sub(first, last)
end

---Read a word: letters, digits and `_`, with `-`, `.` and `/` inside and `-` also at the end.
---@return string|nil
function Parser:take_word()
  local word = self:take("^[%w_][%w_%-%./]*")
  if not word then
    return nil
  end
  local kept = word:match("^.*[%w_%-]")
  self.pos = self.pos - (#word - #kept)
  return kept
end

---Read a text in double or single quotes, which may be on several lines.
---@return string|nil
function Parser:take_string()
  self:skip_blanks()
  local quote = self.text:match("^[\"']", self.pos)
  if not quote then
    return nil
  end
  local stop = quote == '"' and '["\\\n]' or "['\\\n]"
  ---@type string[]
  local parts = {}
  local from, lnum = self.pos + 1, self.lnum
  local at = from
  while true do
    local found = self.text:find(stop, at)
    if not found then
      return nil
    end
    local char = self.text:sub(found, found)
    if char == "\n" then
      lnum, at = lnum + 1, found + 1
    elseif char == "\\" then
      local escaped = self.text:sub(found + 1, found + 1)
      parts[#parts + 1] = self.text:sub(from, found - 1)
      parts[#parts + 1] = ESCAPES[escaped] or escaped
      lnum = escaped == "\n" and lnum + 1 or lnum
      from, at = found + 2, found + 2
    else
      parts[#parts + 1] = self.text:sub(from, found - 1)
      self.pos, self.lnum = found + 1, lnum
      return table.concat(parts)
    end
  end
end

---Read the end of a statement: classes and icons, which are ignored, and the end of the line.
---@return boolean ended whether nothing else is on the line
function Parser:take_end()
  local ignored
  repeat
    ignored = self:take("^:::[%w_%-]+") or self:take("^::icon%([^\n)]*%)")
  until not ignored
  return self.text:find("^\n", self.pos) ~= nil or self.pos > #self.text
end

---Read the name of a branch.
---@return string|nil
function Parser:take_name()
  local quoted = self:take_string()
  if quoted then
    return quoted
  end
  -- A number is no name to Mermaid, nor is a word that starts with one, but `1.0` is.
  self:skip_blanks()
  if self.text:find("^0", self.pos) or self.text:find("^%d+%f[^%d%.]", self.pos) then
    return nil
  end
  if self.text:find("^%d%d+%.", self.pos) then
    return nil
  end
  local word = self:take_word()
  -- `title` starts a title wherever it is.
  if not word or RESERVED[word] or word:find("^title") then
    return nil
  end
  return word
end

---Read the options after a statement, in any order, and the end of the line.
---@param known table<string, boolean> the options it may have; `msg` stands for a text without a name too
---@return mermaid_text.gitgraph.Options|nil options nil when something else is there
function Parser:take_options(known)
  ---@type mermaid_text.gitgraph.Options
  local options = { tags = {} }
  while not self:take_end() do
    local name = self:take("^%a+:")
    name = name and name:sub(1, -2)
    if name and not known[name] then
      return nil
    end
    if name == "type" then
      options.type = TYPES[self:take_word() or ""]
      if not options.type then
        return nil
      end
    else
      local value = (name or known.msg) and self:take_string()
      if not value then
        return nil
      end
      if name == "tag" then
        options.tags[#options.tags + 1] = value
      elseif name == "id" then
        options.id = value
      elseif name == "parent" then
        options.parent = value
      end
      -- A message is not drawn, as in Mermaid.
    end
  end
  return options
end

---The error for a graph that depends on the name its configuration gives to the main branch.
---@return mermaid_text.Error
function Parser:other_main()
  return errors.not_supported("other names of the main branch (`mainBranchName`) are", self.first)
end

---The error for a branch that the graph does not have.
---@param name string
---@return mermaid_text.Error
function Parser:no_branch(name)
  if self.main_renamed then
    return self:other_main()
  end
  return self:refuse(("there is no branch %s"):format(self:quote(name)))
end

---Add a commit to the current branch.
---@param options mermaid_text.gitgraph.Options
---@return mermaid_text.gitgraph.Commit
function Parser:add(options)
  local id = options.id ~= "" and options.id or nil
  ---@type string[]
  local tags = {}
  for _, tag in ipairs(options.tags) do
    local text = shown(tag)
    if text ~= "" then
      tags[#tags + 1] = text
    end
  end
  ---@type mermaid_text.gitgraph.Commit
  local commit = {
    branch = self.current,
    type = options.type or "NORMAL",
    id = id,
    label = id and shown_lines(id) or {},
    tags = tags,
    parent = self.current.head,
  }
  self.commits[#self.commits + 1] = commit
  self.current.head = commit
  if id then
    self.by_id[id] = commit
  end
  return commit
end

---Make the branch `name` at the head of the current one, if there is one.
---@param name string
---@param order integer
function Parser:add_branch(name, order)
  ---@type mermaid_text.gitgraph.Branch
  local branch = { name = name, label = shown(name), order = order, index = #self.branches + 1 }
  branch.head = self.current and self.current.head
  self.branches[#self.branches + 1] = branch
  self.by_name[name] = branch
  self.current = branch
end

---Read what follows the word of `commit` with its options.
---@return mermaid_text.Error|nil err
function Parser:read_commit()
  local options = self:take_options({ id = true, msg = true, tag = true, type = true })
  if not options then
    return self:unknown()
  end
  self:add(options)
end

---Read what follows the word of `branch` with a name and an order.
---@return mermaid_text.Error|nil err
function Parser:read_branch()
  local name = self:take_name()
  if not name then
    return self:unknown()
  end
  local order = 0
  if self:take("^order:") then
    local digits = self:take("^%d+")
    if not digits or digits:find("^0%d") then
      return self:unknown()
    end
    order = tonumber(digits) --[[@as integer]]
  end
  if not self:take_end() then
    return self:unknown()
  end
  if name == MAIN and self.main_renamed then
    return self:other_main()
  elseif self.by_name[name] then
    return self:refuse(("the branch %s exists already"):format(self:quote(name)))
  end
  self:add_branch(name, order)
end

---Read what follows the word of `checkout` or `switch` with a name.
---@return mermaid_text.Error|nil err
function Parser:read_checkout()
  local name = self:take_name()
  if not name or not self:take_end() then
    return self:unknown()
  end
  if not self.by_name[name] then
    return self:no_branch(name)
  end
  self.current = self.by_name[name]
end

---Read what follows the word of `merge` with a name and options.
---@return mermaid_text.Error|nil err
function Parser:read_merge()
  local name = self:take_name()
  local options = name and self:take_options({ id = true, tag = true, type = true })
  if not name or not options then
    return self:unknown()
  end
  local other, current = self.by_name[name], self.current
  if other == current then
    return self:refuse(("cannot merge the branch %s into itself"):format(self:quote(name)))
  elseif not other then
    return self:no_branch(name)
  elseif not current.head then
    return self:refuse(("cannot merge into the branch %s, which has no commits"):format(self:quote(current.name)))
  elseif not other.head then
    return self:refuse(("cannot merge the branch %s, which has no commits"):format(self:quote(name)))
  elseif current.head == other.head or current.head.branch == other then
    return self:refuse(("the branch %s has nothing to merge"):format(self:quote(name)))
  elseif options.id and self.by_id[options.id] then
    return self:refuse(("the commit id %s is used already"):format(self:quote(options.id)))
  end
  local merged = other.head
  self:add(options).merged = merged
end

---Read what follows the word of `cherry-pick` with its options.
---@return mermaid_text.Error|nil err
function Parser:read_cherry_pick()
  local options = self:take_options({ id = true, tag = true, parent = true })
  if not options then
    return self:unknown()
  end
  local id, parent = options.id or "", options.parent or ""
  local picked = self.by_id[id]
  if id == "" then
    return self:refuse("a cherry-pick needs the id of a commit")
  elseif not picked then
    return self:refuse(("there is no commit %s"):format(self:quote(id)))
  end
  local first, second = picked.parent, picked.merged or picked.picked
  if parent ~= "" and not (first and first.id == parent) and not (second and second.id == parent) then
    return self:refuse(("%s is no parent of the commit %s"):format(self:quote(parent), self:quote(id)))
  elseif picked.merged and parent == "" then
    return self:refuse(("a cherry-pick of the merge %s needs a parent"):format(self:quote(id)))
  elseif picked.branch == self.current then
    return self:refuse(("the commit %s is on the branch already"):format(self:quote(id)))
  elseif not self.current.head then
    return self:refuse(
      ("cannot cherry-pick to the branch %s, which has no commits"):format(self:quote(self.current.name))
    )
  end
  local tags = options.tags
  if #tags == 0 then
    tags = { "cherry-pick:" .. id .. (picked.merged and "|parent:" .. parent or "") }
  end
  self:add({ tags = tags }).picked = picked
end

---Read what follows the word of `title` with the rest of the line.
---@return mermaid_text.Error|nil err
function Parser:read_title()
  if not self.text:find("^%s", self.pos) and self.pos <= #self.text then
    return self:unknown()
  end
  local title = shown(self:take("^[^\n]*") or "")
  self.title = title ~= "" and title or nil
end

---The statements by their first word.
---@type table<string, fun(self: mermaid_text.gitgraph.Parser): mermaid_text.Error|nil>
local STATEMENTS = {
  commit = Parser.read_commit,
  branch = Parser.read_branch,
  checkout = Parser.read_checkout,
  switch = Parser.read_checkout,
  merge = Parser.read_merge,
  ["cherry-pick"] = Parser.read_cherry_pick,
  title = Parser.read_title,
}

---Read the keyword of the diagram and its direction: `gitGraph`, `gitGraph:` or `gitGraph TB:`.
---@return mermaid_text.gitgraph.Direction|nil
---@return mermaid_text.Error|nil err
function Parser:take_header()
  local word = self:take("^[^%s;]+")
  if not word or not Source.is_keyword(word, M.KEYWORDS) then
    return nil, errors.unknown_type(word or "", self.measure)
  end
  if word:sub(-1) == ":" or self:take("^:%f[^:]") then
    return "LR"
  end
  local start = self.pos
  local direction = self:take_word()
  if direction == "LR" or direction == "TB" or direction == "BT" then
    if not self:take("^:") then
      return nil, self:refuse(("the direction needs a colon after it: `%s:`"):format(direction))
    end
    return direction --[[@as mermaid_text.gitgraph.Direction]]
  end
  -- A statement on the line of the keyword.
  self.pos = start
  return "LR"
end

---Read the statement at the current position, up to the end of its line.
---@return mermaid_text.Error|nil err
function Parser:take_statement()
  self:skip_blanks()
  self.start, self.first = self.pos, self.lnum
  if self:take_end() then
    return nil
  end
  local word = self:take_word()
  if word and STYLING[word] then
    self:take("^[^\n]*")
    return nil
  end
  local statement = word and STATEMENTS[word]
  if not statement then
    return self:unknown()
  end
  return statement(self)
end

---Sort the branches by their `order:`, those of one order as the source has them.
---@param branches mermaid_text.gitgraph.Branch[] changed in place
local function sort_branches(branches)
  table.sort(branches, function(a, b)
    if a.order ~= b.order then
      return a.order < b.order
    end
    return a.index < b.index
  end)
  for index, branch in ipairs(branches) do
    branch.index = index
  end
end

---Read the lines of a git graph.
---@param lines string[] as `Source.read()` gives them
---@param measure mermaid_text.Measure what cuts the text an error quotes
---@param main_renamed? boolean whether the configuration names the main branch: an unknown branch may be that one
---@return mermaid_text.gitgraph.Diagram|nil
---@return mermaid_text.Error|nil err
function M.parse(lines, measure, main_renamed)
  ---@type mermaid_text.gitgraph.Parser
  local self = setmetatable({
    text = table.concat(lines, "\n"),
    pos = 1,
    lnum = 1,
    start = 1,
    first = 1,
    measure = measure,
    main_renamed = main_renamed or false,
    branches = {},
    by_name = {},
    commits = {},
    by_id = {},
  }, Parser)
  self:add_branch(MAIN, 0)
  self:skip_blanks()
  while self.text:find("^\n", self.pos) do
    self.pos, self.lnum = self.pos + 1, self.lnum + 1
    self:skip_blanks()
  end
  self.start, self.first = self.pos, self.lnum
  local direction, header_err = self:take_header()
  if not direction then
    return nil, header_err
  end
  while true do
    local err = self:take_statement()
    if err then
      return nil, err
    end
    if self.pos > #self.text then
      break
    end
    -- The line break that ends the statement.
    self.pos, self.lnum = self.pos + 1, self.lnum + 1
  end
  sort_branches(self.branches)
  return { direction = direction, branches = self.branches, commits = self.commits, title = self.title }
end

return M
