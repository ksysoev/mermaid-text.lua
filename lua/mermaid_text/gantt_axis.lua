---@brief The axis of a gantt chart: at which instants it has a tick, and the texts there. The ticks are those of
--- `tickInterval`, or as many at round times as there is room for texts, or else the two ends of the axis. As in Mermaid, whose axis is that of d3, an interval
--- of `2day` is every other day of each month, from its first one on.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Dates = require("mermaid_text.dates")

local M = {}

local SECOND, MINUTE, HOUR, DAY = Dates.SECOND, Dates.MINUTE, Dates.HOUR, Dates.DAY

---@class mermaid_text.gantt.Tick
---@field time number
---@field text string

---@alias mermaid_text.gantt.TickUnit "millisecond"|"second"|"minute"|"hour"|"day"|"week"|"month"|"year"

---@type string[]
local WEEKDAYS = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
-- stylua: ignore
---@type string[]
local MONTHS = {
  "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November",
  "December",
}

-- About as long as each unit.
---@type table<mermaid_text.gantt.TickUnit, integer>
local LENGTHS = {
  millisecond = 1,
  second = SECOND,
  minute = MINUTE,
  hour = HOUR,
  day = DAY,
  week = 7 * DAY,
  month = 30 * DAY,
  year = 365 * DAY,
}

-- The units that are counted from the start of a longer one, with the most there are of them in it.
---@type table<mermaid_text.gantt.TickUnit, integer>
local CYCLES = { second = 60, minute = 60, hour = 24, day = 31, month = 12 }

-- The intervals between ticks without a `tickInterval`: the numbers of each unit.
---@type { [1]: mermaid_text.gantt.TickUnit, [2]: integer[] }[]
local ROUND = {
  { "millisecond", { 1, 2, 5, 10, 20, 50, 100, 200, 500 } },
  { "second", { 1, 5, 15, 30 } },
  { "minute", { 1, 5, 15, 30 } },
  { "hour", { 1, 3, 6, 12 } },
  { "day", { 1, 2 } },
  { "week", { 1 } },
  { "month", { 1, 3 } },
  { "year", { 1, 2, 5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000 } },
}

-- The cells between two texts, and the least between two ticks: a text of one cell and that gap.
local TEXT_GAP = 2
local MIN_SPACE = 1 + TEXT_GAP

---@param value integer
---@param fill string "" for none
---@param width integer
---@return string
local function pad(value, fill, width)
  local digits = ("%d"):format(value)
  return fill == "" and digits or fill:rep(width - #digits) .. digits
end

---What the directives of `axisFormat` stand for, by their letter: those of d3 that need no locale and no time zone.
---@type table<string, fun(time: number, fill: string): string>
local DIRECTIVES = {
  a = function(time)
    return WEEKDAYS[Dates.weekday(time) + 1]:sub(1, 3)
  end,
  A = function(time)
    return WEEKDAYS[Dates.weekday(time) + 1]
  end,
  b = function(time)
    return MONTHS[select(2, Dates.date(time))]:sub(1, 3)
  end,
  B = function(time)
    return MONTHS[select(2, Dates.date(time))]
  end,
  d = function(time, fill)
    return pad(select(3, Dates.date(time)), fill, 2)
  end,
  H = function(time, fill)
    return pad(math.floor(time / HOUR) % 24, fill, 2)
  end,
  I = function(time, fill)
    return pad((math.floor(time / HOUR) + 11) % 12 + 1, fill, 2)
  end,
  j = function(time, fill)
    return pad(math.floor(time / DAY) - Dates.day_of((Dates.date(time)), 1, 1) + 1, fill, 3)
  end,
  L = function(time, fill)
    return pad(math.floor(time) % 1000, fill, 3)
  end,
  m = function(time, fill)
    return pad(select(2, Dates.date(time)), fill, 2)
  end,
  M = function(time, fill)
    return pad(math.floor(time / MINUTE) % 60, fill, 2)
  end,
  p = function(time)
    return math.floor(time / HOUR) % 24 < 12 and "AM" or "PM"
  end,
  S = function(time, fill)
    return pad(math.floor(time / SECOND) % 60, fill, 2)
  end,
  y = function(time, fill)
    return pad((Dates.date(time)) % 100, fill, 2)
  end,
  Y = function(time, fill)
    return pad((Dates.date(time)), fill, 4)
  end,
  ["%"] = function()
    return "%"
  end,
}
DIRECTIVES.e = DIRECTIVES.d

-- What is between the `%` and the letter says what a number is filled up with.
---@type table<string, string>
local FILLS = { ["-"] = "", ["_"] = " ", ["0"] = "0" }

---`time` in the `format` of `axisFormat`.
---@param format string
---@param time number
---@return string|nil text nil when a directive in it is not one of those above
function M.text(format, time)
  local known = true
  local text = format:gsub("%%([%-_0]?)(.?)", function(flag, letter)
    local directive = DIRECTIVES[letter]
    if not directive then
      known = false
      return ""
    end
    return directive(time, FILLS[flag] or letter == "e" and " " or "0")
  end)
  return known and text or nil
end

---The format of the texts on the axis of `chart`: its own, when all of it is known, or that of ISO 8601.
---@param chart mermaid_text.Gantt
---@return string
local function text_format(chart)
  if chart.axis_format and M.text(chart.axis_format, 0) then
    return chart.axis_format
  end
  -- Times of a day that the source does not name have no date to show.
  local has = chart.format.has
  return (has.year or has.month or has.day) and "%Y-%m-%d" or "%H:%M"
end

---What a unit that is counted from the start of a longer one is at `time`, from 0.
---@param unit mermaid_text.gantt.TickUnit
---@param time number
---@return integer
local function place_in_cycle(unit, time)
  if unit == "month" or unit == "day" then
    local _, month, day = Dates.date(time)
    return (unit == "month" and month or day) - 1
  end
  return math.floor(time / LENGTHS[unit]) % CYCLES[unit]
end

---The start of the month `count` months after January of the year 0.
---@param count integer
---@return number
local function month_start(count)
  return Dates.day_of(math.floor(count / 12), count % 12 + 1, 1) * DAY
end

---The first start of a `unit` at `time` or after it.
---@param unit mermaid_text.gantt.TickUnit
---@param time number
---@return number
local function next_start(unit, time)
  if unit == "month" then
    local year, month = Dates.date(time)
    local count = year * 12 + month - 1
    local start = month_start(count)
    return start < time and month_start(count + 1) or start
  end
  return math.ceil(time / LENGTHS[unit]) * LENGTHS[unit]
end

---The starts of every `step`th `unit` from `first` to `last`.
---@param unit mermaid_text.gantt.TickUnit
---@param step integer
---@param first number
---@param last number
---@param week_start integer the first day of a week, from 0 for a Sunday
---@return number[]
local function starts(unit, step, first, last, week_start)
  ---@type number[]
  local times = {}
  if CYCLES[unit] then
    local time = next_start(unit, first)
    while time <= last do
      if place_in_cycle(unit, time) % step == 0 then
        times[#times + 1] = time
      end
      time = next_start(unit, time + 1)
    end
    return times
  end
  -- The others are counted on from the first one: the year 0, or for weeks and milliseconds the one of 1970-01-01.
  ---@param count integer
  ---@return number
  local function start_of(count)
    if unit == "year" then
      return Dates.day_of(count, 1, 1) * DAY
    end
    return count * LENGTHS[unit] - (unit == "week" and (Dates.weekday(0) - week_start) % 7 * DAY or 0)
  end
  local count = unit == "year" and (Dates.date(first)) or math.floor(first / LENGTHS[unit])
  count = math.floor(count / step) * step
  while start_of(count) <= last do
    if start_of(count) >= first then
      times[#times + 1] = start_of(count)
    end
    count = count + step
  end
  return times
end

---The cells between two ticks, about.
---@param unit mermaid_text.gantt.TickUnit
---@param step integer
---@param duration number of the axis, more than 0
---@param columns integer of the axis
---@return number
local function space(unit, step, duration, columns)
  return math.min(step, CYCLES[unit] or step) * LENGTHS[unit] / duration * columns
end

---The ticks of the axis from `first` to `last`, with their texts.
---@param chart mermaid_text.Gantt
---@param first number
---@param last number
---@param columns integer of the axis
---@param measure mermaid_text.Measure
---@return mermaid_text.gantt.Tick[] ticks at least one
function M.ticks(chart, first, last, columns, measure)
  local format = text_format(chart)
  ---@param times number[]
  ---@return mermaid_text.gantt.Tick[] ticks
  ---@return integer widest text
  ---@return boolean repeated whether a text is there twice in a row
  local function with_texts(times)
    ---@type mermaid_text.gantt.Tick[]
    local ticks = {}
    local widest, repeated = 0, false
    for index, time in ipairs(times) do
      local text = M.text(format, time) or ""
      repeated = repeated or index > 1 and ticks[index - 1].text == text
      ticks[index] = { time = time, text = text }
      widest = math.max(widest, measure.width(text))
    end
    return ticks, widest, repeated
  end
  local duration = last - first
  if duration <= 0 then
    return (with_texts({ first }))
  end

  local digits, unit = (chart.tick_interval or ""):match("^([1-9]%d*)(%l+)$")
  ---@cast unit mermaid_text.gantt.TickUnit
  if digits and LENGTHS[unit] and unit ~= "year" then
    -- More than the longest axis has is as good as any such number.
    local step = math.floor(math.min(tonumber(digits) or 1, Dates.LAST))
    if space(unit, step, duration, columns) >= 1 then
      local ticks = with_texts(starts(unit, step, first, last, chart.week_start))
      if #ticks > 0 then
        return ticks
      end
    end
  end
  for _, interval in ipairs(ROUND) do
    unit = interval[1]
    for _, step in ipairs(interval[2]) do
      local room = space(unit, step, duration, columns)
      if room >= MIN_SPACE then
        local ticks, widest, repeated = with_texts(starts(unit, step, first, last, chart.week_start))
        if #ticks > 1 and not repeated and room >= widest + TEXT_GAP then
          return ticks
        end
      end
    end
  end
  -- There are no two round times that have room, or none that the format tells apart.
  local ticks, _, repeated = with_texts({ first, last })
  return repeated and { ticks[1] } or ticks
end

return M
