---@brief When the tasks of a gantt chart start and end, as Mermaid computes it: from their dates and durations, from the
--- tasks that `after` and `until` name, which may come later in the source, and with a day more for each excluded one.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Dates = require("mermaid_text.dates")
local Text = require("mermaid_text.text")
local WEEKDAYS = require("mermaid_text.gantt").WEEKDAYS
local errors = require("mermaid_text.errors")

local M = {}

local DAY = Dates.DAY
-- The most excluded days that move the end of one task, as in Mermaid: there may be no other days.
local MAX_MOVED = 10000
---@type mermaid_text.dates.Format
local ISO = assert(Dates.format("YYYY-MM-DD"))

---When a task starts and ends, as milliseconds since 1970.
---@class mermaid_text.gantt.Span
---@field start number
---@field finish number where a task after this one starts; may be before `start`
---@field drawn_finish number where its bar ends: before the excluded days that `finish` was moved over at last

---A start or an end as it is written: an instant, a duration, or the tasks it is taken from.
---@class mermaid_text.gantt.Term
---@field time? number
---@field duration? mermaid_text.dates.Duration
---@field tasks? integer[]

---@class mermaid_text.gantt.Exclusions
---@field weekdays table<integer, boolean> from 0 for a Sunday
---@field days table<integer, boolean> counted from 1970-01-01
---@field included table<integer, boolean> days that are not excluded in any case
---@field any boolean whether there is something in the first two

---@param message string
---@param lnum integer
---@return mermaid_text.Error
local function mistake(message, lnum)
  return errors.at_line(errors.syntax(message), lnum)
end

---Add the day that a word of `excludes` or `includes` is to `days`. As in Mermaid, a word that is an ISO date and one in
---the format of the chart too (`YYYY-DD-MM`) is both days. A time of day counts for nothing: it belongs to the date before
---it (`excludes 2024-01-01 00:00`).
---@param days table<integer, boolean> changed in place
---@param day mermaid_text.gantt.Day
---@param format mermaid_text.dates.Format
---@param measure mermaid_text.Measure
---@return mermaid_text.Error|nil err when it is none
local function add_day(days, day, format, measure)
  local known = day.word:find("^%d%d?:%d%d[:%d%.]*$") ~= nil
  local has = format.has
  for _, either in ipairs({ ISO, format }) do
    local time = Dates.read(day.word, either)
    if time and either == format and not known and not (has.year and has.month and has.day) then
      -- To Mermaid it is each day that the format writes so, such as all of a month.
      return errors.not_supported("excluded dates without a year, a month and a day in `dateFormat` are", day.lnum)
    elseif time then
      days[math.floor(time / DAY)] = true
      known = true
    end
  end
  if known then
    return nil
  end
  local message = '"%s" is no weekday, not `weekends` and does not match the `dateFormat` `%s`'
  return mistake(message:format(Text.clip(day.word, measure), Text.clip(format.source, measure)), day.lnum)
end

---What the chart excludes.
---@param chart mermaid_text.Gantt
---@param measure mermaid_text.Measure
---@return mermaid_text.gantt.Exclusions|nil
---@return mermaid_text.Error|nil err
local function read_exclusions(chart, measure)
  ---@type mermaid_text.gantt.Exclusions
  local found = { weekdays = {}, days = {}, included = {}, any = false }
  for _, day in ipairs(chart.excludes) do
    local word = day.word:lower()
    if word == "weekends" or WEEKDAYS[word] then
      if not chart.format.has.year then
        return nil, errors.not_supported("excluded weekdays without a year in `dateFormat` are", day.lnum)
      end
      found.any = true
      found.weekdays[WEEKDAYS[word] or chart.weekend_start] = true
      if word == "weekends" then
        found.weekdays[(chart.weekend_start + 1) % 7] = true
      end
    else
      local err = add_day(found.days, day, chart.format, measure)
      if err then
        return nil, err
      end
    end
  end
  for _, day in ipairs(chart.includes) do
    local word = day.word:lower()
    -- As in Mermaid, only dates are included again.
    if word ~= "weekends" and not WEEKDAYS[word] then
      local err = add_day(found.included, day, chart.format, measure)
      if err then
        return nil, err
      end
    end
  end
  found.any = found.any or next(found.days) ~= nil
  return found
end

---The tasks that the ids after the word `after` or `until` name.
---@param text string the ids
---@param ids table<string, integer>
---@param measure mermaid_text.Measure
---@param lnum integer
---@return mermaid_text.gantt.Term|nil
---@return mermaid_text.Error|nil err
local function read_ids(text, ids, measure, lnum)
  local tasks = {}
  for id in text:gmatch("%S+") do
    if not ids[id] then
      return nil, mistake(('no task has the id "%s"'):format(Text.clip(id, measure)), lnum)
    end
    tasks[#tasks + 1] = ids[id]
  end
  return { tasks = tasks }
end

---@param chart mermaid_text.Gantt
---@param text string
---@param ids table<string, integer>
---@param measure mermaid_text.Measure
---@param lnum integer
---@return mermaid_text.gantt.Term|nil
---@return mermaid_text.Error|nil err
local function read_start(chart, text, ids, measure, lnum)
  local named = text:match("^after%s+(.+)$")
  if named then
    return read_ids(named, ids, measure, lnum)
  end
  local time = Dates.read(text, chart.format)
  if time then
    return { time = time }
  end
  local message = 'the start "%s" does not match the `dateFormat` `%s`'
  return nil, mistake(message:format(Text.clip(text, measure), Text.clip(chart.format.source, measure)), lnum)
end

---@param chart mermaid_text.Gantt
---@param text string
---@param ids table<string, integer>
---@param measure mermaid_text.Measure
---@param lnum integer
---@return mermaid_text.gantt.Term|nil
---@return mermaid_text.Error|nil err
local function read_finish(chart, text, ids, measure, lnum)
  local named = text:match("^until%s+(.+)$")
  if named then
    return read_ids(named, ids, measure, lnum)
  end
  local time = Dates.read(text, chart.format)
  if time then
    return { time = time + (chart.inclusive and DAY or 0) }
  end
  local duration = Dates.duration(text)
  if duration then
    return { duration = duration }
  end
  local message = 'the end "%s" is no duration and does not match the `dateFormat` `%s`'
  return nil, mistake(message:format(Text.clip(text, measure), Text.clip(chart.format.source, measure)), lnum)
end

---Move the end of a task by a day for each excluded one in it. As in Mermaid, the days are counted from the one after the
---start on, up to the end itself, so that a task never ends in the middle of excluded days. Its bar may: it ends where the
---last day that is not excluded does.
---@param span mermaid_text.gantt.Span changed in place
---@param excluded mermaid_text.gantt.Exclusions
---@param walked integer the days that were looked at for the tasks before
---@param limit integer the most of them
---@return integer walked over the limit when the end was not found within it
---@return boolean found whether there is an end
local function move_finish(span, excluded, walked, limit)
  local time, finish = span.start + DAY, span.finish
  local last = finish + MAX_MOVED * DAY
  local was_excluded = false
  while time <= finish do
    walked = walked + 1
    if walked > limit then
      return walked, true
    elseif not was_excluded then
      span.drawn_finish = finish
    end
    local day = math.floor(time / DAY)
    was_excluded = not excluded.included[day]
      and (excluded.days[day] or excluded.weekdays[Dates.weekday(time)] or false)
    if was_excluded then
      finish = finish + DAY
      if finish > last then
        return walked, false
      end
    end
    time = time + DAY
  end
  span.finish = finish
  return walked, true
end

---The instant that `term` stands for, or nil when one of its tasks has none yet.
---@param term mermaid_text.gantt.Term with a time or tasks
---@param known table<integer, number> the starts or the ends that are known, by task
---@param choose fun(a: number, b: number): number
---@return number|nil
local function resolve(term, known, choose)
  if term.time then
    return term.time
  end
  local best
  for _, index in ipairs(term.tasks) do
    if not known[index] then
      return nil
    end
    best = best and choose(best, known[index]) or known[index]
  end
  return best
end

---Compute when each task of `chart` starts and ends.
---@param chart mermaid_text.Gantt
---@param measure mermaid_text.Measure what cuts the text an error quotes
---@param limits table<string, integer> `days`: those looked at for `excludes`, in all tasks
---@return mermaid_text.gantt.Span[]|nil spans by the number of the task
---@return mermaid_text.Error|nil err
function M.spans(chart, measure, limits)
  local excluded, err = read_exclusions(chart, measure)
  if not excluded then
    return nil, err
  end
  -- The last task with an id is the one it names.
  ---@type table<string, integer>
  local ids = {}
  for index, task in ipairs(chart.tasks) do
    ids[task.id] = index
  end
  ---@type mermaid_text.gantt.Term[], mermaid_text.gantt.Term[]
  local start_terms, finish_terms = {}, {}
  for index, task in ipairs(chart.tasks) do
    if task.start then
      start_terms[index], err = read_start(chart, task.start, ids, measure, task.lnum)
    elseif index > 1 then
      start_terms[index] = { tasks = { index - 1 } }
    else
      err = mistake("the first task has no start", task.lnum)
    end
    if not err then
      finish_terms[index], err = read_finish(chart, task.finish, ids, measure, task.lnum)
    end
    if err then
      return nil, err
    end
  end

  ---@type mermaid_text.gantt.Span[], table<integer, number>, table<integer, number>
  local spans, starts, finishes = {}, {}, {}
  local walked, left = 0, #chart.tasks
  while left > 0 do
    local before, first_waiting = left, nil
    local progress = false
    for index, task in ipairs(chart.tasks) do
      if not starts[index] then
        starts[index] = resolve(start_terms[index], finishes, math.max)
        progress = progress or starts[index] ~= nil
      end
      local start = starts[index]
      if start and not finishes[index] then
        local term = finish_terms[index]
        local finish
        if term.duration then
          finish = Dates.add(start, term.duration)
          if not finish then
            return nil, errors.not_supported("dates after the year 9999 are", task.lnum)
          end
        else
          finish = resolve(term, starts, math.min)
        end
        if finish then
          ---@type mermaid_text.gantt.Span
          local span = { start = start, finish = finish, drawn_finish = finish }
          -- An end written as a date is where it is.
          if excluded.any and not Dates.read(task.finish, ISO) then
            local found
            walked, found = move_finish(span, excluded, walked, limits.days)
            if walked > limits.days then
              return nil, errors.too_large(("too large to draw (%d days)"):format(walked))
            elseif not found then
              return nil, mistake(("the task has more than %d days that `excludes` names"):format(MAX_MOVED), task.lnum)
            end
          end
          spans[index], finishes[index] = span, span.finish
          left = left - 1
        end
      end
      first_waiting = first_waiting or not finishes[index] and task or nil
    end
    if left == before and not progress and first_waiting then
      return nil, mistake("the task waits for itself, by the tasks that it names", first_waiting.lnum)
    end
  end
  return spans
end

return M
