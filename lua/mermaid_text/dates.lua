---@brief Dates in plain Lua: the proleptic Gregorian calendar without time zones, so that a source gives the same drawing
--- everywhere. An instant is a number of milliseconds since 1970-01-01 00:00. A date is read by a format of tokens
--- (`YYYY-MM-DD HH:mm`), as strictly as Mermaid does it: `2024-1-5` and `2024-02-30` do not match that format.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local M = {}

M.SECOND = 1000
M.MINUTE = 60 * M.SECOND
M.HOUR = 60 * M.MINUTE
M.DAY = 24 * M.HOUR

---A part of a date a format reads.
---@alias mermaid_text.dates.Field "year"|"month"|"day"|"hour"|"minute"|"second"

---A piece of a format: a text that stands for itself, or a field with the digits it takes.
---@class mermaid_text.dates.Piece
---@field text? string
---@field field? mermaid_text.dates.Field
---@field digits integer 0 for a text

---@class mermaid_text.dates.Format
---@field source string as it is written
---@field pieces mermaid_text.dates.Piece[]
---@field has table<mermaid_text.dates.Field, boolean> the fields it reads

---@alias mermaid_text.dates.Unit "ms"|"s"|"m"|"h"|"d"|"w"|"M"|"y"

---@class mermaid_text.dates.Duration
---@field amount number
---@field unit mermaid_text.dates.Unit

---@type table<string, mermaid_text.dates.Field>
local TOKENS = {
  YYYY = "year",
  YY = "year",
  MM = "month",
  DD = "day",
  HH = "hour",
  mm = "minute",
  ss = "second",
}

-- What a date has where its format does not say it. 2000 is a leap year: every day of a month is one of it.
---@type table<mermaid_text.dates.Field, integer>
local DEFAULTS = { year = 2000, month = 1, day = 1, hour = 0, minute = 0, second = 0 }
-- Mermaid reads a year below 100 as one of the 20th century, and then refuses it. A `YY` from 69 on is one too.
local MIN_YEAR, LAST_SHORT_YEAR = 100, 68

-- About as long as each unit, to tell a date after the last one before it is computed.
---@type table<mermaid_text.dates.Unit, integer>
local LENGTHS = {
  ms = 1,
  s = M.SECOND,
  m = M.MINUTE,
  h = M.HOUR,
  d = M.DAY,
  w = 7 * M.DAY,
  M = 28 * M.DAY,
  y = 365 * M.DAY,
}

local MONTH_DAYS = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

---@param year integer
---@param month integer from 1
---@return integer
local function days_in_month(year, month)
  local leap = year % 4 == 0 and (year % 100 ~= 0 or year % 400 == 0)
  return month == 2 and leap and 29 or MONTH_DAYS[month]
end

---The day of a date, counted from 1970-01-01. The year is counted from March, so that a leap day is its last one, in
---eras of 400 years, which are all equally long.
---@param year integer
---@param month integer from 1
---@param day integer from 1
---@return integer
function M.day_of(year, month, day)
  if month <= 2 then
    year = year - 1
  end
  local era = math.floor(year / 400)
  local year_of_era = year - era * 400
  local day_of_year = math.floor((153 * ((month + 9) % 12) + 2) / 5) + day - 1
  local day_of_era = year_of_era * 365 + math.floor(year_of_era / 4) - math.floor(year_of_era / 100) + day_of_year
  return era * 146097 + day_of_era - 719468
end

---The date of the instant `time`.
---@param time number
---@return integer year
---@return integer month from 1
---@return integer day from 1
function M.date(time)
  local days = math.floor(time / M.DAY) + 719468
  local era = math.floor(days / 146097)
  local day_of_era = days - era * 146097
  local leaps = math.floor(day_of_era / 1460) - math.floor(day_of_era / 36524) + math.floor(day_of_era / 146096)
  local year_of_era = math.floor((day_of_era - leaps) / 365)
  local day_of_year = day_of_era - (365 * year_of_era + math.floor(year_of_era / 4) - math.floor(year_of_era / 100))
  local shifted = math.floor((5 * day_of_year + 2) / 153)
  local month = shifted < 10 and shifted + 3 or shifted - 9
  local day = day_of_year - math.floor((153 * shifted + 2) / 5) + 1
  return year_of_era + era * 400 + (month <= 2 and 1 or 0), month, day
end

---The day of the week of the instant `time`, from 0 for a Sunday.
---@param time number
---@return integer
function M.weekday(time)
  return (math.floor(time / M.DAY) + 4) % 7
end

---The last instant that is computed with: from the year 10000 on a date has another width.
M.LAST = M.day_of(10000, 1, 1) * M.DAY - 1

---Read a format. Besides the tokens it has signs, `T`, and texts in square brackets, which all stand for themselves.
---@param source string
---@return mermaid_text.dates.Format|nil
---@return string|nil token the first one that is not known
function M.format(source)
  ---@type mermaid_text.dates.Format
  local format = { source = source, pieces = {}, has = {} }
  local pieces = format.pieces
  local pos = 1
  while pos <= #source do
    local quoted, after = source:match("^%[([^%[%]]+)%]()", pos)
    local letter = source:match("^%a", pos)
    if quoted then
      pieces[#pieces + 1] = { text = quoted, digits = 0 }
      pos = after
    elseif letter and letter ~= "T" then
      local token = source:match("^" .. letter .. "+", pos)
      local field = TOKENS[token]
      if not field then
        return nil, token
      end
      pieces[#pieces + 1] = { field = field, digits = #token }
      format.has[field] = true
      pos = pos + #token
    else
      pieces[#pieces + 1] = { text = source:sub(pos, pos), digits = 0 }
      pos = pos + 1
    end
  end
  return format
end

---The instant that `text` is in `format`, or nil when it is none.
---@param text string
---@param format mermaid_text.dates.Format
---@return number|nil
function M.read(text, format)
  ---@type table<mermaid_text.dates.Field, integer>
  local date = {}
  local pos = 1
  for _, piece in ipairs(format.pieces) do
    if piece.text then
      if text:sub(pos, pos + #piece.text - 1) ~= piece.text then
        return nil
      end
      pos = pos + #piece.text
    else
      local digits = text:sub(pos, pos + piece.digits - 1)
      if #digits < piece.digits or digits:find("%D") then
        return nil
      end
      local value = math.floor(tonumber(digits) or 0)
      if piece.field == "year" and piece.digits == 2 then
        value = value + (value > LAST_SHORT_YEAR and 1900 or 2000)
      end
      if date[piece.field] and date[piece.field] ~= value then
        return nil
      end
      date[piece.field] = value
      pos = pos + piece.digits
    end
  end
  if pos <= #text then
    return nil
  end
  for field, value in pairs(DEFAULTS) do
    date[field] = date[field] or value
  end
  if
    date.year < MIN_YEAR
    or date.month < 1
    or date.month > 12
    or date.day < 1
    or date.day > days_in_month(date.year, date.month)
    or date.hour > 23
    or date.minute > 59
    or date.second > 59
  then
    return nil
  end
  local time = date.hour * M.HOUR + date.minute * M.MINUTE + date.second * M.SECOND
  return M.day_of(date.year, date.month, date.day) * M.DAY + time
end

---The duration that `text` is (`1.5d`), or nil when it is none.
---@param text string
---@return mermaid_text.dates.Duration|nil
function M.duration(text)
  -- The number is checked on its own: in one pattern, `%d+%.?%d*` would try every way to split its digits.
  local digits, unit = text:match("^([%d%.]+)(%a+)$")
  if not digits or not LENGTHS[unit] or not (digits:find("^%d+$") or digits:find("^%d+%.%d+$")) then
    return nil
  end
  return { amount = tonumber(digits) or 0, unit = unit }
end

---The instant `duration` after `time`, or nil when that is after the last one. As in Mermaid, days and weeks are rounded to
---whole days, of months and years only the whole ones count, and a day that the month does not have is its last one.
---@param time number
---@param duration mermaid_text.dates.Duration
---@return number|nil
function M.add(time, duration)
  local amount, unit = duration.amount, duration.unit
  -- Not a product, which may be too large for the integers of Lua 5.4.
  if amount > (M.LAST + M.DAY - time) / LENGTHS[unit] then
    return nil
  end
  local result
  if unit == "M" or unit == "y" then
    local year, month, day = M.date(time)
    local months = year * 12 + month - 1 + math.floor(amount) * (unit == "y" and 12 or 1)
    year, month = math.floor(months / 12), months % 12 + 1
    result = M.day_of(year, month, math.min(day, days_in_month(year, month))) * M.DAY + time % M.DAY
  elseif unit == "d" or unit == "w" then
    result = time + math.floor(amount * (unit == "w" and 7 or 1) + 0.5) * M.DAY
  else
    -- Rounded down as a sum, where the fraction that `2.26 * HOUR` is short of a whole number is lost.
    result = math.floor(time + amount * LENGTHS[unit])
  end
  return result <= M.LAST and result or nil
end

return M
