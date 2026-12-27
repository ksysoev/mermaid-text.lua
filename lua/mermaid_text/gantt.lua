---@brief The parser of Mermaid's gantt charts: source lines to a title, settings, and sections with their tasks. A line is
--- a setting (`dateFormat YYYY-MM-DD`), a `section` or a task, `name :tags, id, start, end`, where only the end must be
--- there. When a task starts and ends is computed by lua/mermaid_text/gantt_schedule.lua.
---
--- As in Mermaid, the keywords are read in any case, the last one of a setting counts, but for `excludes` and `includes`,
--- which add up, and a `#` after the data of a task starts a comment. Mermaid has no styling statements here but `click`;
--- this package ignores them, unless they are tasks. Errors are returned, not thrown.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Blanks = require("mermaid_text.blanks")
local Dates = require("mermaid_text.dates")
local Source = require("mermaid_text.source")
local Styling = require("mermaid_text.styling")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local M = {}

---@alias mermaid_text.gantt.Tag "active"|"done"|"crit"|"milestone"

---@class mermaid_text.gantt.Task
---@field name string[] its lines
---@field tags table<mermaid_text.gantt.Tag, boolean>
---@field id string
---@field start? string as it is written; nil for the end of the task before it
---@field finish string its end or its duration, as it is written
---@field lnum integer

---@class mermaid_text.gantt.Section
---@field name? string[] its lines; nil for the tasks before the first section
---@field tasks mermaid_text.gantt.Task[]

---A word of `excludes` or `includes`.
---@class mermaid_text.gantt.Day
---@field word string
---@field lnum integer

---@class mermaid_text.Gantt
---@field title? string[] the lines of its last `title` statement
---@field sections mermaid_text.gantt.Section[]
---@field tasks mermaid_text.gantt.Task[] those of all sections, in the order of the source; at least one
---@field format mermaid_text.dates.Format of the dates in it
---@field axis_format? string
---@field tick_interval? string
---@field week_start integer the first day of a week on the axis, from 0 for a Sunday
---@field weekend_start integer the first day of a weekend
---@field excludes mermaid_text.gantt.Day[]
---@field includes mermaid_text.gantt.Day[] the days that are not excluded after all
---@field inclusive boolean whether an end that is a date includes that day

---What of a chart is read before its dates are.
---@class mermaid_text.gantt.Draft: mermaid_text.Gantt
---@field date_format string
---@field format_lnum integer
---@field classes table<string, boolean> the classes that are defined
---@field unnamed integer the tasks without an id so far

local DEFAULT_DATE_FORMAT = "YYYY-MM-DD"

---The days of a week, by their names; a Sunday is 0.
---@type table<string, integer>
M.WEEKDAYS = { sunday = 0, monday = 1, tuesday = 2, wednesday = 3, thursday = 4, friday = 5, saturday = 6 }

---@type table<string, boolean>
local TAGS = { active = true, done = true, crit = true, milestone = true, vert = true }

-- An entity code (`#quot;`), and what stands for it while the `#` and the `;` of a statement are looked for.
local ENTITY, HIDDEN_ENTITY = "#([%w_]+);", "\1%1\2"
local HIDDEN, SHOWN_ENTITY = "\1([%w_]+)\2", "#%1;"

-- The most fields a task has after its tags.
local MAX_FIELDS = 3

---The error for a mistake that is not in the syntax itself.
---@param message string
---@param lnum integer
---@return mermaid_text.Error
local function mistake(message, lnum)
  return errors.at_line(errors.syntax(message), lnum)
end

---`text` as the source has it, with its entity codes.
---@param text string
---@return string
local function with_entities(text)
  return (text:gsub(HIDDEN, SHOWN_ENTITY))
end

---`text`, a value, with the characters of its entity codes.
---@param text string
---@return string
local function decode(text)
  return Blanks.spaced((with_entities(text):gsub("#(%w+);", Text.entity)))
end

---The error for what comes after the value of a statement, if it is one: a `#` starts a comment, and Mermaid reads nothing
---after a `;`.
---@param rest string from the `#` or the `;` on
---@param measure mermaid_text.Measure
---@param lnum integer
---@return mermaid_text.Error|nil
local function check_rest(rest, measure, lnum)
  if rest:sub(1, 1) == ";" and Blanks.strip(rest:sub(2)) ~= "" then
    return errors.cannot_parse(with_entities(rest), measure, lnum)
  end
  return nil
end

---The fields of the data of a task.
---@param data string
---@return string[]
local function split_fields(data)
  local fields = {}
  for index, field in ipairs(util.split(data, ",")) do
    fields[index] = Blanks.strip(decode(field))
  end
  return fields
end

---Whether `text`, a line that may style something, is a task all the same, as every line with a `:` is to Mermaid:
---`style guide :3d`. It is when its data ends as that of a task does, or has fields and no property of a style is before
---it. A `classDef` with a property is none.
---@param text string its entity codes hidden
---@return boolean
local function is_task(text)
  local name, data = text:match("^([^:]*):([^#;]*)")
  if not name then
    return false
  end
  local word, property = name:match("^(%a+)%s+%S+%s+([%a%-]+)%s*$")
  if word == "classDef" then
    return false
  end
  local fields = split_fields(data)
  local last = fields[#fields]
  -- What may have a duration in a style: `animation:3s`, `transition:1s`.
  if last:find("^[%d%.]+m?s$") and property and (property:find("^animation") or property:find("^transition")) then
    return false
  end
  -- A date has the same sign twice, a time a `:`. A style may have `1.5`, `16/9` and `12/1.5`.
  if Dates.duration(last) or last:find("^until%s") or last:find("^%d+([%-/%.])%d+%1%d") or last:find("^%d+:%d") then
    return true
  end
  local styles = property and (Styling.is_property(property) or property:find("%a%-%a") ~= nil)
  return not styles
      and (last:find("^%d+[%-/]%d") or last:find("^%d%d%d%d+$") or #fields > 1 and not data:find(":", 1, true))
      and true
    or false
end

---Whether `text`, a line, is a statement that styles something or makes it clickable.
---@param text string without white space around it
---@param classes table<string, boolean> the classes that are defined
---@return boolean
local function is_styling(text, classes)
  text = Blanks.spaced(text)
  local lower = text:lower()
  local action = lower:match("^click%s+%S+%s+()")
  if
    action
    and (
      Styling.is_action(text, action)
      or lower:find('^href%s+"', action)
      or lower:find("^call%s+[^%s%(]+%s*%(", action)
    )
  then
    -- What comes after the action may make it a task: `Click to call sales (EU) :3d`.
    return not is_task((text:gsub('"[^"]*"', ""):gsub("%([^()]*%)", "")))
  end
  return not is_task((text:gsub(ENTITY, HIDDEN_ENTITY)))
    and (
      Styling.is_statement(text, classes)
      or text:find("^class%s+%S+%s+[%w_%-]+;?$") ~= nil
      or text:find("^linkStyle%s+%S+%s+%S") ~= nil
      or text:find('^link%s+%S+%s+"') ~= nil
      or text:find("^link%s+[^:]+:[^@]*@%s*%S") ~= nil
      or text:find("^links%s+[^:]+:%s*{") ~= nil
    )
end

---The lines of `raw`, a name or a title.
---@param raw string
---@param lnum integer
---@return string[]|nil lines
---@return mermaid_text.Error|nil err
local function read_label(raw, lnum)
  raw = Blanks.strip(raw)
  if raw:find('^"`.*`"$') then
    return nil, errors.not_supported("markdown strings are", lnum)
  end
  local lines = Text.label_lines(Text.keep_nbsp(raw))
  if not lines then
    return nil, errors.not_supported("blank names are", lnum)
  end
  return lines
end

---Add the words of `value`, the days of `excludes` or `includes`, to `days`.
---@param days mermaid_text.gantt.Day[] changed in place
---@param value string
---@param lnum integer
local function add_days(days, value, lnum)
  for word in value:gmatch("[^%s,]+") do
    days[#days + 1] = { word = word, lnum = lnum }
  end
end

---The settings with a value, by their keyword in lower case.
---@type table<string, fun(chart: mermaid_text.gantt.Draft, value: string, lnum: integer)>
local SETTINGS = {
  dateformat = function(chart, value, lnum)
    chart.date_format, chart.format_lnum = value, lnum
  end,
  axisformat = function(chart, value)
    chart.axis_format = value
  end,
  tickinterval = function(chart, value)
    chart.tick_interval = value
  end,
  excludes = function(chart, value, lnum)
    add_days(chart.excludes, value, lnum)
  end,
  includes = function(chart, value, lnum)
    add_days(chart.includes, value, lnum)
  end,
}

---Read the setting without a value of its own, or with a word from a few, that is at `pos` of `text`.
---@param chart mermaid_text.gantt.Draft changed in place
---@param text string
---@param pos integer
---@return integer|nil after the position after it; nil when there is none
local function read_switch(chart, text, pos)
  local word, after = text:match("^(%a+)%f[^%w_]()", pos)
  word = word and word:lower()
  if word == "inclusiveenddates" then
    chart.inclusive = true
    return after
  elseif word == "topaxis" then
    -- The dates are below the bars in any case.
    return after
  elseif word ~= "weekday" and word ~= "weekend" then
    return nil
  end
  local name, last = text:match("^%s+(%a+)%f[^%w_]()", after)
  local day = name and M.WEEKDAYS[name:lower()]
  if not day then
    return nil
  elseif word == "weekday" then
    chart.week_start = day
  elseif day == M.WEEKDAYS.friday or day == M.WEEKDAYS.saturday then
    chart.weekend_start = day
  else
    return nil
  end
  return last
end

---Read all such settings that `text` starts with. As in Mermaid, another statement may follow on their line.
---@param chart mermaid_text.gantt.Draft changed in place
---@param text string with plain spaces for its other blanks
---@return integer|nil after where what comes after them starts; nil when there are none
local function read_switches(chart, text)
  local pos = 1
  local after = read_switch(chart, text, pos)
  while after do
    pos = Blanks.skip(text, after)
    after = read_switch(chart, text, pos)
  end
  return pos > 1 and pos or nil
end

---Read a task into the last section.
---@param chart mermaid_text.gantt.Draft changed in place
---@param text string without white space around it
---@param measure mermaid_text.Measure
---@param lnum integer
---@return mermaid_text.Error|nil err
local function read_task(chart, text, measure, lnum)
  local raw_name, data, rest = text:gsub(ENTITY, HIDDEN_ENTITY):match("^([^:]*):([^#;]*)(.*)$")
  if not raw_name then
    return errors.cannot_parse(text, measure, lnum)
  elseif Blanks.strip(raw_name) == "" then
    return mistake("a task has no name before its `:`", lnum)
  end
  local err = check_rest(rest, measure, lnum)
  if err then
    return err
  end
  local fields = split_fields(data)
  ---@type table<mermaid_text.gantt.Tag, boolean>
  local tags = {}
  while fields[1] and TAGS[fields[1]] do
    if fields[1] == "vert" then
      return errors.not_supported("vertical markers (`vert`) are", lnum)
    end
    tags[table.remove(fields, 1)] = true
  end
  if #fields == 0 or (#fields == 1 and fields[1] == "") then
    return mistake("a task has no end and no duration", lnum)
  elseif #fields > MAX_FIELDS then
    return mistake("a task has more than an id, a start and an end", lnum)
  end
  local name
  name, err = read_label(with_entities(raw_name), lnum)
  if not name then
    return err
  end
  -- Tasks without an id are numbered, in Mermaid too.
  local id = #fields == MAX_FIELDS and fields[1]
  if not id then
    chart.unnamed = chart.unnamed + 1
    id = "task" .. chart.unnamed
  end
  ---@type mermaid_text.gantt.Task
  local task = { name = name, tags = tags, id = id, start = fields[#fields - 1], finish = fields[#fields], lnum = lnum }
  local sections = chart.sections
  sections[1] = sections[1] or { tasks = {} }
  local tasks = sections[#sections].tasks
  tasks[#tasks + 1] = task
  chart.tasks[#chart.tasks + 1] = task
end

---Read the first statement of `text`.
---@param chart mermaid_text.gantt.Draft changed in place
---@param text string without white space around it, not empty
---@param measure mermaid_text.Measure
---@param lnum integer
---@return mermaid_text.Error|nil err
---@return string|nil rest where, as in Mermaid, another statement may follow on the line
local function read_statement(chart, text, measure, lnum)
  -- A `%` alone starts a comment here too.
  if text:find("^%%[^{]") or text == "%" or is_styling(text, chart.classes) then
    return nil
  end
  local word = text:match("^%a*")
  local from, blanks = Blanks.skip(text, #word + 1)
  local value = blanks > 0 and text:sub(from) or nil
  word = (value or word == text) and word:lower() or ""
  if word == "title" or word == "section" then
    if not value then
      return errors.not_supported(word .. "s without a text on their line are", lnum)
    end
    local lines, err = read_label(value, lnum)
    if not lines then
      return err
    elseif word == "title" then
      chart.title = lines
    else
      chart.sections[#chart.sections + 1] = { name = lines, tasks = {} }
    end
    return nil
  elseif word == "todaymarker" and value then
    return nil
  elseif SETTINGS[word] and value then
    local setting, rest = value:gsub(ENTITY, HIDDEN_ENTITY):match("^([^#;]*)(.*)$")
    setting = Blanks.strip(decode(setting))
    if setting == "" then
      return errors.cannot_parse(text, measure, lnum)
    end
    SETTINGS[word](chart, setting, lnum)
    return check_rest(rest, measure, lnum)
  elseif text:lower():find("^gantt%f[^%w_]") then
    return mistake("`gantt` may only start the diagram", lnum)
  end

  local after = read_switches(chart, Blanks.mask(text))
  if after then
    local rest = text:sub(after)
    if rest:find("^[#;]") then
      return check_rest(rest, measure, lnum)
    end
    return nil, rest
  elseif text:find("^%d%d%d%d%-%d%d%-%d%d%f[^%w_]") then
    return errors.cannot_parse(text, measure, lnum)
  end
  -- Classes and icons.
  text = Blanks.strip((text:gsub(":::[%a_][%w_%-]*", ""):gsub("::icon%b()", "")))
  return text ~= "" and read_task(chart, text, measure, lnum) or nil
end

---Read a gantt chart.
---@param source string[] its lines, as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure what cuts the text an error quotes
---@return mermaid_text.Gantt|nil
---@return mermaid_text.Error|nil err
function M.parse(source, measure)
  local first = 1
  while source[first] and Blanks.strip(source[first]) == "" do
    first = first + 1
  end
  local header = Blanks.strip(source[first] or "")
  local word = Blanks.mask(header):match("^%S*")
  if not Source.is_keyword(word, { "gantt" }) then
    return nil, errors.cannot_parse(header, measure, first)
  end

  ---@type string[]
  local masked = {}
  for lnum, line in ipairs(source) do
    masked[lnum] = Blanks.mask(line)
  end
  ---@type mermaid_text.gantt.Draft
  local chart = {
    sections = {},
    tasks = {},
    format = { source = "", pieces = {}, has = {} },
    week_start = M.WEEKDAYS.sunday,
    weekend_start = M.WEEKDAYS.saturday,
    excludes = {},
    includes = {},
    inclusive = false,
    date_format = DEFAULT_DATE_FORMAT,
    format_lnum = first,
    classes = Styling.classes(masked),
    unnamed = 0,
  }
  for lnum = first, #source do
    -- The first statement may be on the line of the keyword.
    ---@type string|nil
    local text = Blanks.strip(lnum == first and header:sub(#word + 1) or source[lnum])
    while text and text ~= "" do
      local err
      err, text = read_statement(chart, text, measure, lnum)
      if err then
        return nil, err
      end
    end
  end
  local format, token = Dates.format(chart.date_format)
  if not format then
    local what = ("the token `%s` of `dateFormat` is"):format(Text.clip(token or "", measure))
    return nil, errors.not_supported(what, chart.format_lnum)
  elseif #chart.tasks == 0 then
    return nil, errors.syntax("the chart has no tasks")
  end
  chart.format = format
  return chart
end

return M
