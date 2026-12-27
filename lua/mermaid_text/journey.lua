---@brief The parser of Mermaid's user journeys: source lines to sections with their tasks. A line is a `title`, a
--- `section` or a task, `name: score: actor, actor`, where the actors may be left out.
---
--- As in Mermaid, the keywords are read in any case, a `#` that starts no entity code starts a comment, a `;` ends no
--- statement, and what comes after the actors and another `:` is left out. Unlike in Mermaid, a score must be a number
--- from 1 to 5. Mermaid has no styling statements here; this package ignores them, unless they are tasks. Errors are
--- returned, not thrown.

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

---@class mermaid_text.journey.Task
---@field name string[] its lines
---@field score number from 1 to 5
---@field actors string their names, on one line; empty when there are none

---@class mermaid_text.journey.Section
---@field name? string[] its lines; nil for the tasks before the first section
---@field tasks mermaid_text.journey.Task[]

---@class mermaid_text.Journey
---@field title? string[] the lines of its last `title` statement
---@field sections mermaid_text.journey.Section[] with at least one task in all of them

local MIN_SCORE, MAX_SCORE = 1, 5

-- An entity code (`#quot;`), and what stands for it while the `#` and the `;` of a statement are looked for.
local ENTITY, HIDDEN_ENTITY = "#([%w_]+);", "\1%1\2"
local HIDDEN, SHOWN_ENTITY = "\1([%w_]+)\2", "#%1;"

-- U+3000, the space of Chinese and Japanese input methods, in UTF-8: white space to Mermaid.
local IDEOGRAPHIC_SPACE = "\227\128\128"

---`text` without the white space around it, wide spaces included.
---@param text string
---@return string
local function trim(text)
  while true do
    text = Text.trim(text)
    if text:sub(1, #IDEOGRAPHIC_SPACE) == IDEOGRAPHIC_SPACE then
      text = text:sub(#IDEOGRAPHIC_SPACE + 1)
    elseif text:sub(-#IDEOGRAPHIC_SPACE) == IDEOGRAPHIC_SPACE then
      text = text:sub(1, -#IDEOGRAPHIC_SPACE - 1)
    else
      return text
    end
  end
end

---`text` without the comment that a `#` starts, and with its entity codes hidden.
---@param text string
---@return string
local function without_comment(text)
  return trim((text:gsub(ENTITY, HIDDEN_ENTITY):gsub("#.*$", "")))
end

---`text` as the source has it, with its entity codes.
---@param text string
---@return string
local function with_entities(text)
  return (text:gsub(HIDDEN, SHOWN_ENTITY))
end

---What follows the keyword `word` and a space in `text`, or nil when `text` does not start with it.
---@param text string
---@param word string in lower case
---@return string|nil
local function after_keyword(text, word)
  if text:sub(1, #word):lower() ~= word then
    return nil
  end
  local rest = text:sub(#word + 1)
  local value = trim(rest)
  -- White space, of any kind, is between the two.
  return (rest == "" or rest:sub(1, 1) ~= value:sub(1, 1)) and value or nil
end

---The score that `text` is, or nil when it is none.
---@param text string
---@return number|nil
local function read_score(text)
  local score = text:find("^%d+%.?%d*$") and tonumber(text)
  return score and score >= MIN_SCORE and score <= MAX_SCORE and score or nil
end

---The parts of a task: its name, its score and its actors, as they are written.
---@param text string
---@return string|nil name nil when `text` has no `:`
---@return string score
---@return string actors
local function split_task(text)
  local name, data = text:match("^([^:]*):(.*)$")
  if not name then
    return nil, "", ""
  end
  local score, rest = data:match("^([^:]*):?(.*)$")
  return trim(name), trim(score), rest:match("^[^:]*")
end

---Whether `text`, a line, is a statement that styles something or makes it clickable. To Mermaid a line with a number
---after its `:` is a task whatever it starts with: `style guide review: 4: Me`. Here it is none when it only sets a
---property: `style a stroke-width: 4`, `style a opacity:1`.
---@param text string without white space around it
---@return boolean
local function is_styling(text)
  if text:find("^classDef%s+%S+%s+%S") or text:find("^linkStyle%s+%S+%s+%S") then
    return true
  end
  local bare = without_comment(text)
  local property = text:match("^style%s+%S+%s+(%a+)")
  if property and not util.contains(Styling.PROPERTIES, property) then
    return false
  elseif bare:find("^style%s+%S+%s+%a+%-[%a%-]+%s*:%s*[%d%.]+;?$") or bare:find("^style%s+%S+%s+%a+:[%d%.]+;?$") then
    return true
  end
  local _, score = split_task(bare)
  if score:find("^%-?%d+%.?%d*$") then
    return false
  end
  return Styling.is_statement(text, {})
    or text:find("^class%s+%S+%s+[%w_%-]+;?$") ~= nil
    or bare:find("^click%s+%S+%s+[%w_%.]+;?$") ~= nil
    or bare:find('^click%s+%S+%s+[%w_%.]+%s+"[^"]*";?$') ~= nil
    or text:find('^link%s+%S+%s+"') ~= nil
    or text:find("^link%s+[^:]+:[^@]*@%s*%S") ~= nil
    or text:find("^links%s+[^:]+:%s*{") ~= nil
end

---The lines of `raw`, a name or a title.
---@param raw string
---@param lnum integer
---@return string[]|nil lines nil also when there is no text
---@return mermaid_text.Error|nil err
local function read_label(raw, lnum)
  raw = trim(with_entities(raw))
  if raw:find('^"`.*`"$') then
    return nil, errors.not_supported("markdown strings are", lnum)
  end
  return Text.label_lines(Text.keep_nbsp(raw))
end

---Read the names between the commas of `raw`.
---@param raw string
---@param lnum integer
---@return string|nil actors
---@return mermaid_text.Error|nil err
local function read_actors(raw, lnum)
  local names = {}
  for _, piece in ipairs(util.split(raw, ",")) do
    local lines, err = read_label(piece, lnum)
    if err then
      return nil, err
    end
    if lines then
      local filled = util.filter(lines, function(line)
        return line ~= ""
      end)
      names[#names + 1] = table.concat(filled, " ")
    end
  end
  return table.concat(names, ", ")
end

---Read a task.
---@param text string without white space around it, its entity codes hidden
---@param line string the whole line, for an error
---@param measure mermaid_text.Measure
---@param lnum integer
---@return mermaid_text.journey.Task|nil
---@return mermaid_text.Error|nil err
local function read_task(text, line, measure, lnum)
  local raw_name, raw_score, raw_actors = split_task(text)
  if not raw_name then
    return nil, errors.cannot_parse(line, measure, lnum)
  elseif raw_name == "" then
    return nil, errors.at_line(errors.syntax("a task has no name before its `:`"), lnum)
  elseif raw_score == "" then
    return nil, errors.at_line(errors.syntax("a task has no score"), lnum)
  end
  local score = read_score(raw_score)
  if not score then
    local shown = Text.clip(with_entities(raw_score), measure)
    local message = ('the score "%s" is not a number from %d to %d'):format(shown, MIN_SCORE, MAX_SCORE)
    return nil, errors.at_line(errors.syntax(message), lnum)
  end
  local name, err = read_label(raw_name, lnum)
  if not name then
    return nil, err or errors.not_supported("blank names are", lnum)
  end
  local actors
  actors, err = read_actors(raw_actors, lnum)
  if not actors then
    return nil, err
  end
  return { name = name, score = score, actors = actors }
end

---Read the statement `text` into `journey`.
---@param journey mermaid_text.Journey changed in place
---@param line string without white space around it
---@param measure mermaid_text.Measure
---@param lnum integer
---@return mermaid_text.Error|nil err
local function read_statement(journey, line, measure, lnum)
  -- A `%` alone starts a comment here too.
  if is_styling(line) or line:find("^%%[^{]") or line == "%" then
    return nil
  end
  local text = without_comment(line)
  local semicolon = text:find(";", 1, true)
  if semicolon then
    return errors.cannot_parse(with_entities(text:sub(semicolon)), measure, lnum)
  end

  local title = after_keyword(text, "title")
  if title == "" then
    return errors.not_supported("titles without a text on their line are", lnum)
  elseif title then
    local lines, err = read_label(title, lnum)
    journey.title = lines
    return err
  end

  -- Classes and icons.
  text = trim((text:gsub(":::[%a_][%w_%-]*", ""):gsub("::icon%b()", "")))
  if text == "" then
    return nil
  end
  local sections = journey.sections
  local name = after_keyword(text, "section")
  if name == "" then
    return errors.not_supported("sections without a name on their line are", lnum)
  elseif name then
    if name:find(":", 1, true) then
      return errors.at_line(errors.syntax("the name of a section cannot have a `:`"), lnum)
    end
    local lines, err = read_label(name, lnum)
    if not lines then
      return err or errors.not_supported("blank names are", lnum)
    end
    sections[#sections + 1] = { name = lines, tasks = {} }
    return nil
  elseif text:lower():find("^journey%f[^%w_]") then
    return errors.at_line(errors.syntax("`journey` may only start the diagram"), lnum)
  end

  local task, err = read_task(text, line, measure, lnum)
  if not task then
    return err
  end
  sections[1] = sections[1] or { tasks = {} }
  local tasks = sections[#sections].tasks
  tasks[#tasks + 1] = task
end

---Read a user journey.
---@param source string[] its lines, as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure what cuts the text an error quotes
---@return mermaid_text.Journey|nil
---@return mermaid_text.Error|nil err
function M.parse(source, measure)
  local first = 1
  while source[first] and trim(source[first]) == "" do
    first = first + 1
  end
  local header = trim(source[first] or "")
  local word = header:match("^%S*")
  if not Source.is_keyword(word, { "journey" }) then
    return nil, errors.cannot_parse(header, measure, first)
  end

  ---@type mermaid_text.Journey
  local journey = { sections = {} }
  for lnum = first, #source do
    -- The first statement may be on the line of the keyword.
    local line = lnum == first and header:sub(#word + 1) or source[lnum]
    line = trim(line)
    if line ~= "" then
      local err = read_statement(journey, line, measure, lnum)
      if err then
        return nil, err
      end
    end
  end
  for _, section in ipairs(journey.sections) do
    if #section.tasks > 0 then
      return journey
    end
  end
  return nil, errors.syntax("the journey has no tasks")
end

return M
