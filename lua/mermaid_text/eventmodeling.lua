---@brief The parser of Mermaid's event modeling diagrams: source lines to lanes, and frames with the lane, the data and
--- the sources of each. A frame is `tf 01 evt Name ->> 02 [[Data]] { inline data }`, where all after the name may be left
--- out.
---
--- As in Mermaid, white space only separates words, so statements need no line of their own, and `//` and `/* */` are
--- comments. A block between two `---` is skipped. A frame without sources comes from the nearest earlier one in another lane, unless it is a reset frame.
--- `entity`, `note` and `gwt` are read but draw nothing, as in Mermaid. Mermaid has no styling here; this package ignores
--- it. Errors are returned, not thrown.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Blanks = require("mermaid_text.blanks")
local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local M = {}

---The kind of a frame, in its short form.
---@alias mermaid_text.eventmodeling.Kind "ui"|"pcr"|"cmd"|"rmo"|"evt"

---@class mermaid_text.eventmodeling.Frame
---@field id string its number, as it is written
---@field kind mermaid_text.eventmodeling.Kind
---@field name string without the namespace
---@field lane integer an index in the lanes
---@field data string[] the lines of its data, their indentation kept; empty when there is none
---@field sources integer[] the frames it comes from: indices of earlier ones, in their order

---@class mermaid_text.EventModel
---@field title? string
---@field lanes string[] their names, from the top
---@field frames mermaid_text.eventmodeling.Frame[] in the order of the source, which is that of the time

---A frame as it is written.
---@class mermaid_text.eventmodeling.Written
---@field id string
---@field kind mermaid_text.eventmodeling.Kind
---@field name string
---@field reset boolean
---@field sources string[] ids
---@field ref? string the name of a data block
---@field data? string[]
---@field lnum integer

---The kinds by the words for them.
---@type table<string, mermaid_text.eventmodeling.Kind>
local KINDS = {
  ui = "ui",
  pcr = "pcr",
  processor = "pcr",
  cmd = "cmd",
  command = "cmd",
  rmo = "rmo",
  readmodel = "rmo",
  evt = "evt",
  event = "evt",
}

---The words that start a frame, and whether it is a reset frame.
---@type table<string, boolean>
local FRAME_WORDS = { tf = false, timeframe = false, rf = true, resetframe = true }

---The three groups of lanes, from the top: the name of the lane for names without a namespace, and what is before the
---namespace in the names of the others.
---@type { name: string, prefix: string }[]
local BANDS = {
  { name = "UI/Automation", prefix = "UI/A: " },
  { name = "Command/Read Model", prefix = "C/RM: " },
  { name = "Events", prefix = "Stream: " },
}

---The group of lanes of a kind, an index in BANDS.
---@type table<mermaid_text.eventmodeling.Kind, integer>
local BAND_OF = { ui = 1, pcr = 1, cmd = 2, rmo = 2, evt = 3 }

local DATA_TYPES = { "json", "jsobj", "figma", "salt", "uri", "md", "html", "text" }

---The words that cannot be names.
---@type table<string, boolean>
local RESERVED = {
  eventmodeling = true,
  entity = true,
  data = true,
  note = true,
  gwt = true,
  given = true,
  when = true,
  ["then"] = true,
}
for _, words in ipairs({ KINDS, FRAME_WORDS }) do
  for word in pairs(words) do
    RESERVED[word] = true
  end
end
for _, word in ipairs(DATA_TYPES) do
  RESERVED[word] = true
end

-- The statements of the other diagram types that style: each takes its line.
local STYLING = { "classDef", "class", "style", "linkStyle", "click", "link", "links" }

-- The columns between the tab stops in data.
local TAB = 4

---Reads the source from left to right and from line to line.
---@class mermaid_text.eventmodeling.Scanner
---@field lines string[]
---@field measure mermaid_text.Measure
---@field indent integer the characters before the keyword, which may be there on every line
---@field text_lnum integer the line that `text_pos` is of
---@field text_pos integer where the text of that line starts
---@field lnum integer
---@field pos integer
local Scanner = {}
Scanner.__index = Scanner

---Whether something is before the statement on its line, be it a comment.
---@return boolean
function Scanner:is_behind()
  -- Looked for once for each line, which may have many statements after many blanks.
  if self.text_lnum ~= self.lnum then
    self.text_lnum, self.text_pos = self.lnum, (Blanks.skip(self.lines[self.lnum], 1))
  end
  return self.text_pos < self.pos
end

---Move to the next line.
function Scanner:next_line()
  self.lnum, self.pos = self.lnum + 1, 1
end

---Move past the text from here to `closer`, which may be on a line below. Without one nothing changes.
---@param closer string
---@return boolean found
function Scanner:skip_to(closer)
  local from = self.pos
  for lnum = self.lnum, #self.lines do
    local _, last = self.lines[lnum]:find(closer, from, true)
    if last then
      self.lnum, self.pos = lnum, last + 1
      return true
    end
    from = 1
  end
  return false
end

---Move to the next character that is neither white space nor in a comment.
---@return boolean more whether there is one
function Scanner:skip()
  while self.lnum <= #self.lines do
    local line = self.lines[self.lnum]
    self.pos = Blanks.skip(line, self.pos)
    local two = line:sub(self.pos, self.pos + 1)
    local from = self.pos
    if two == "/*" then
      self.pos = from + 2
      if not self:skip_to("*/") then
        self.pos = from
        return true
      end
    elseif from > #line or two == "//" or two == "%%" then
      self:next_line()
    elseif not line:find("^%-%-%-", from) or Blanks.skip(line, from + 3) <= #line or not self:skip_yaml() then
      return true
    end
  end
  return false
end

---Move past a block of YAML, which is from a `---` to one at the start of a line below. Without one nothing changes.
---@return boolean found
function Scanner:skip_yaml()
  for lnum = self.lnum + 1, #self.lines do
    local line = self.lines[lnum]
    local after = line:match("^%-%-%-()", (Blanks.skip(line, 1)))
    if after and (after > #line or Blanks.after(line, after)) then
      self.lnum, self.pos = lnum, after
      return true
    end
  end
  return false
end

---The next text when it matches `pattern`, which is then read.
---@param pattern string anchored with `^`
---@return string|nil
function Scanner:take(pattern)
  if not self:skip() then
    return nil
  end
  local line = self.lines[self.lnum]
  local first, last = line:find(pattern, self.pos)
  if not first or not last then
    return nil
  end
  self.pos = last + 1
  return line:sub(first, last)
end

---The next word, not read yet.
---@return string|nil
function Scanner:peek()
  return self:skip() and self.lines[self.lnum]:match("^[%a_][%w_]*", self.pos) or nil
end

---The word that is next, when it is one of the keys of `words`, which is then read.
---@param words table<string, any>
---@return string|nil
function Scanner:keyword(words)
  local word = self:peek()
  if word and words[word] ~= nil then
    self.pos = self.pos + #word
    return word
  end
end

---A name, which no word of the syntax can be.
---@return string|nil
function Scanner:name()
  local word = self:peek()
  if word and not RESERVED[word] then
    self.pos = self.pos + #word
    return word
  end
end

---The number of a frame.
---@return string|nil
function Scanner:id()
  local digits = self:take("^%d+")
  return digits and #digits <= 3 and digits or nil
end

---A name with those before it: `Namespace.Name`.
---@return string[]|nil
function Scanner:names()
  local names = {}
  repeat
    names[#names + 1] = self:name()
    if #names == 0 then
      return nil
    end
    local dot = self:take("^%.")
    if dot and (not self:peek() or RESERVED[self:peek()]) then
      return nil
    end
  until not dot
  return names
end

---Read past the classes and icons of a frame.
function Scanner:skip_classes()
  local found
  repeat
    found = self:take("^:::[%w_%-,]+") or self:take("^::icon%b()")
  until not found
end

---The lines of `written`, a text of data: without the blank ones at its start and its end and without the indentation
---they share.
---@param written string[]
---@param measure mermaid_text.Measure
---@return string[]
local function data_lines(written, measure)
  ---@type string[]
  local lines = {}
  local indent = math.huge
  for _, line in ipairs(written) do
    local pieces = util.split(line, "\t")
    -- The cells before the tab.
    local at = 0
    for index = 1, #pieces - 1 do
      at = at + measure.width(pieces[index])
      local blanks = TAB - at % TAB
      at, pieces[index] = at + blanks, pieces[index] .. (" "):rep(blanks)
    end
    line = table.concat(pieces)
    -- Not with `%s*$`, which takes quadratic time on many blanks.
    line = line:match("^.*%S") or ""
    if line ~= "" or #lines > 0 then
      lines[#lines + 1] = line
      indent = line ~= "" and math.min(indent, #line:match("^%s*")) or indent
    end
  end
  while lines[#lines] == "" do
    lines[#lines] = nil
  end
  for index, line in ipairs(lines) do
    lines[index] = line:sub(indent + 1):gsub("#(%w+);", Text.entity)
  end
  return lines
end

---The type before some data, which draws nothing.
---@return boolean ok false for one there is not
function Scanner:skip_data_type()
  if not self:take("^`") then
    return true
  end
  return util.contains(DATA_TYPES, self:take("^%l+")) and self:take("^`") ~= nil
end

---A data block: `{` at the end of its line, and `}` at the start of a line below.
---@return string[]|nil
function Scanner:block()
  if not self:skip_data_type() or not self:take("^{") then
    return nil
  elseif Blanks.skip(self.lines[self.lnum], self.pos) <= #self.lines[self.lnum] then
    return nil
  end
  local lines = {}
  for lnum = self.lnum + 1, #self.lines do
    local line = self.lines[lnum]
    local brace, indent = Blanks.skip(line, 1)
    local closes = line:sub(brace, brace) == "}" and (brace == #line or Blanks.after(line, brace + 1) ~= nil)
    if indent <= self.indent and closes then
      self.lnum, self.pos = lnum, brace + 1
      return data_lines(lines, self.measure)
    end
    lines[#lines + 1] = line
  end
end

---@param scanner mermaid_text.eventmodeling.Scanner after the word of the frame
---@param reset boolean
---@return mermaid_text.eventmodeling.Written|nil
local function read_frame(scanner, reset)
  local lnum = scanner.lnum
  local id = scanner:id()
  local kind = id and scanner:keyword(KINDS)
  local names = kind and scanner:names()
  if not id or not kind or not names then
    return nil
  end
  ---@type mermaid_text.eventmodeling.Written
  local frame = {
    id = id,
    kind = KINDS[kind],
    name = table.concat(names, "."),
    reset = reset,
    sources = {},
    lnum = lnum,
  }
  scanner:skip_classes()
  while scanner:take("^%->>") do
    local from = scanner:id()
    if not from then
      return nil
    end
    frame.sources[#frame.sources + 1] = from
  end
  if scanner:take("^%[%[") then
    frame.ref = scanner:name()
    if not frame.ref or not scanner:take("^%]%]") then
      return nil
    end
  end
  local typed = scanner:skip() and scanner.lines[scanner.lnum]:find("^`", scanner.pos) ~= nil
  if not scanner:skip_data_type() then
    return nil
  end
  -- To the last closer of the line, as in Mermaid.
  local data = scanner:take("^{.*}") or scanner:take('^".*"') or scanner:take("^'.*'")
  if typed and not data then
    return nil
  end
  frame.data = data and data_lines({ data:sub(2, -2) }, scanner.measure)
  scanner:skip_classes()
  return frame
end

---Read past the steps of one part of a `gwt`.
---@param scanner mermaid_text.eventmodeling.Scanner after the word of the part
---@return boolean ok
local function skip_steps(scanner)
  local steps = 0
  while scanner:keyword(KINDS) do
    if not scanner:name() then
      return false
    end
    steps = steps + 1
  end
  return steps > 0
end

---Read past `gwt 01 given … when … then …`.
---@param scanner mermaid_text.eventmodeling.Scanner after its first word
---@return boolean ok
local function skip_gwt(scanner)
  if not scanner:id() or not scanner:keyword({ given = true }) or not skip_steps(scanner) then
    return false
  end
  if scanner:keyword({ when = true }) and not skip_steps(scanner) then
    return false
  end
  return scanner:keyword({ ["then"] = true }) ~= nil and skip_steps(scanner)
end

---What the statements say, before the names in them are looked up.
---@class mermaid_text.eventmodeling.Statements
---@field title? string
---@field frames mermaid_text.eventmodeling.Written[]
---@field blocks table<string, string[]> the data blocks by name, the first of each

---Read a title, which counts only after something else on its line, or a text for screen readers.
---@param scanner mermaid_text.eventmodeling.Scanner at the start of a statement
---@param statements mermaid_text.eventmodeling.Statements changed in place
---@return boolean found
local function read_text(scanner, statements)
  local line = scanner.lines[scanner.lnum]
  ---@type integer|nil
  local title_pos = scanner:is_behind() and line:match("^title()", scanner.pos) or nil
  if title_pos and (title_pos > #line or Blanks.after(line, title_pos)) then
    local title = line:sub(title_pos)
    title = Blanks.strip(title:match("^(.-)%%%%") or title)
    if title ~= "" then
      statements.title = table.concat(Text.label_lines(Blanks.breaks(title)) or {}, " ")
    end
  else
    -- In any case, as in the other types.
    local word, after = line:match("^(%a+)()", scanner.pos)
    local sign_pos = word and Blanks.skip(line, after)
    local sign = sign_pos and line:sub(sign_pos, sign_pos)
    word = word and word:lower()
    if word == "accdescr" and sign == "{" then
      return scanner:skip_to("}")
    elseif sign ~= ":" or (word ~= "acctitle" and word ~= "accdescr") then
      return false
    end
  end
  scanner:next_line()
  return true
end

---Read the statement that is next.
---@param scanner mermaid_text.eventmodeling.Scanner at its start
---@param statements mermaid_text.eventmodeling.Statements changed in place
---@return boolean ok
local function read_statement(scanner, statements)
  if read_text(scanner, statements) then
    return true
  end
  local behind = scanner:is_behind()
  local word = scanner:take("^[%a_][%w_]*")
  if not word then
    return false
  elseif FRAME_WORDS[word] ~= nil then
    local frame = read_frame(scanner, FRAME_WORDS[word])
    statements.frames[#statements.frames + 1] = frame
    return frame ~= nil
  elseif word == "data" then
    local name = scanner:name()
    local lines = name and scanner:block()
    if not name or not lines then
      return false
    end
    statements.blocks[name] = statements.blocks[name] or lines
    return true
  elseif word == "note" then
    return scanner:id() ~= nil and scanner:block() ~= nil
  elseif word == "entity" then
    return scanner:names() ~= nil
  elseif word == "gwt" then
    return skip_gwt(scanner)
  elseif util.contains(STYLING, word) and not behind then
    scanner:next_line()
    return true
  end
  return false
end

---The lanes of `frames`, and the index of the one of each. A namespace has a lane of its own in each group, below the
---one of the names without a namespace, in the order they appear in.
---@param frames mermaid_text.eventmodeling.Written[]
---@return string[] names
---@return integer[] lanes
---@return string[] shown the names of the frames without the namespace
local function find_lanes(frames)
  ---@type { name: string, frames: integer[] }[][]
  local bands = { {}, {}, {} }
  ---@type table<string, { name: string, frames: integer[] }>
  local by_name = {}
  local shown = {}
  for index, frame in ipairs(frames) do
    local band = BAND_OF[frame.kind]
    -- A name of three parts or more has no namespace.
    local namespace, rest = frame.name:match("^([^.]+)%.([^.]+)$")
    shown[index] = rest or frame.name
    local name = namespace and BANDS[band].prefix .. namespace or BANDS[band].name
    local lane = by_name[name]
    if not lane then
      lane = { name = name, frames = {} }
      by_name[name] = lane
      table.insert(bands[band], namespace and #bands[band] + 1 or 1, lane)
    end
    lane.frames[#lane.frames + 1] = index
  end
  local names, lanes = {}, {}
  for _, band in ipairs(bands) do
    for _, lane in ipairs(band) do
      names[#names + 1] = lane.name
      for _, index in ipairs(lane.frames) do
        lanes[index] = #names
      end
    end
  end
  return names, lanes, shown
end

---The model of what the statements say.
---@param statements mermaid_text.eventmodeling.Statements
---@return mermaid_text.EventModel|nil
---@return mermaid_text.Error|nil err
local function resolve(statements)
  local lane_names, lanes, shown = find_lanes(statements.frames)
  ---@type mermaid_text.EventModel
  local model = { title = statements.title, lanes = lane_names, frames = {} }
  ---@type table<string, integer>
  local by_id = {}
  -- For the frame before the one being read: the last frame in another lane than its own.
  ---@type integer|nil
  local other
  for index, written in ipairs(statements.frames) do
    if by_id[written.id] then
      return nil, errors.at_line(errors.syntax(("there are two frames %s"):format(written.id)), written.lnum)
    end
    if index > 1 and lanes[index - 1] ~= lanes[index] then
      other = index - 1
    end
    local sources = {}
    ---@type table<string, boolean>
    local seen = {}
    for _, id in ipairs(written.sources) do
      if id == written.id then
        return nil, errors.not_supported("frames that come from themselves are", written.lnum)
      end
      -- As in Mermaid, a frame that is not there or comes later is left out.
      if by_id[id] and not seen[id] then
        seen[id] = true
        sources[#sources + 1] = by_id[id]
      end
    end
    table.sort(sources)
    if #written.sources == 0 and not written.reset then
      sources[1] = other
    end
    by_id[written.id] = index
    model.frames[index] = {
      id = written.id,
      kind = written.kind,
      name = shown[index],
      lane = lanes[index],
      data = written.ref and statements.blocks[written.ref] or written.data or {},
      sources = sources,
    }
  end
  return model
end

---The lines without their directives, which are not even text in data. One that nothing closes is a comment.
---@param source string[]
---@return string[] lines as many as there were
local function strip_directives(source)
  local text = table.concat(source, "\n")
  local kept = {}
  local from = 1
  while true do
    local first = text:find("%%{", from, true)
    local _, last = text:find("}%%", first and first + 3 or #text + 1, true)
    if not first or not last then
      break
    end
    kept[#kept + 1] = text:sub(from, first - 1)
    kept[#kept + 1] = (text:sub(first, last):gsub("[^\n]+", ""))
    from = last + 1
  end
  kept[#kept + 1] = text:sub(from)
  return util.split(table.concat(kept), "\n")
end

---Read an event modeling diagram.
---@param source string[] its lines, as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure what cuts the text an error quotes
---@return mermaid_text.EventModel|nil
---@return mermaid_text.Error|nil err
function M.parse(source, measure)
  ---@type mermaid_text.eventmodeling.Scanner
  local scanner = setmetatable(
    { lines = strip_directives(source), measure = measure, lnum = 1, pos = 1, indent = 0, text_lnum = 0, text_pos = 1 },
    Scanner
  )
  local word = scanner:take("^[%w%-]+")
  if not word or not Source.is_keyword(word, { "eventmodeling" }) then
    local lnum = math.min(scanner.lnum, math.max(#source, 1))
    return nil, errors.cannot_parse(Blanks.strip(source[lnum] or ""), measure, lnum)
  end
  ---@type mermaid_text.eventmodeling.Statements
  local statements = { frames = {}, blocks = {} }
  scanner.indent = select(2, Blanks.skip(source[scanner.lnum], 1))
  while scanner:skip() do
    local lnum, pos = scanner.lnum, scanner.pos
    if not read_statement(scanner, statements) then
      return nil, errors.cannot_parse(Blanks.strip(scanner.lines[lnum]:sub(pos)), measure, lnum)
    end
  end
  if #statements.frames == 0 then
    return nil, errors.syntax("the diagram has no frames")
  end
  return resolve(statements)
end

return M
