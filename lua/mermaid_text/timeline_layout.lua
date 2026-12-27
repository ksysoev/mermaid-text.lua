---@brief The layout of a timeline: a list down a line, with a point for each time period and its events beside it. The
--- events of all periods are in one column. The name of a section is above its periods, which have a line of their own.
--- It is always vertical: periods with many events do not fit side by side in text. The texts wrap to the width the
--- timeline is given; it is narrower when they are short.
---
---     Early years
---     ●─ 2002 ── LinkedIn
---     │
---     ●─ 2004 ── Facebook
---     │          Google

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

-- What is before the name of a period: its point, the start of a line to the name, and a space.
local POINT = 3
-- The least line from a name to its events: `──` with a space on each side.
local LINK = 4
-- The least cells for a text: two of the widest characters.
local MIN_TEXT = 4
-- A width over any limit, and still one that every Lua counts with exactly: with a larger one the sums may overflow.
local MAX_WIDTH = 2 ^ 31

---A row of the drawing.
---@class mermaid_text.timeline.Row
---@field heading? string a line of the title or of a section's name
---@field point? boolean whether a period starts here
---@field line? boolean whether the line goes through it
---@field name? string a line of a period's name
---@field event? string a line of an event

---The cells of the widest of `lines`, or `widest` when that is more.
---@param widest integer
---@param lines string[]
---@param measure mermaid_text.Measure
---@return integer
local function widen(widest, lines, measure)
  for _, line in ipairs(lines) do
    widest = math.max(widest, measure.width(line))
  end
  return widest
end

---Share `width` among the names of the periods and the events. The names get up to half of it, and more when the
---events leave more.
---@param timeline mermaid_text.Timeline
---@param measure mermaid_text.Measure
---@param width integer
---@return integer|nil names nil when the width is too small
---@return integer events without a meaning when there are none; the width that is needed when it is too small
local function share(timeline, measure, width)
  local names, events = 0, 0
  -- What is beside the texts. Counted for each text that is there: one may take no cells.
  local point, link = 0, 0
  for _, section in ipairs(timeline.sections) do
    for _, period in ipairs(section.periods) do
      names, point = widen(names, period.name, measure), POINT
      for _, event in ipairs(period.events) do
        events, link = widen(events, event, measure), LINK
      end
    end
  end
  local taken = point + link
  local needed = math.max(taken + math.min(names, MIN_TEXT) + math.min(events, MIN_TEXT), MIN_TEXT)
  if width < needed then
    return nil, needed
  end
  local room = width - taken
  if events > 0 then
    names = math.min(names, math.max(math.floor(room / 2), room - events))
  else
    names = math.min(names, room)
  end
  return names, room - names
end

---Add the rows of a period.
---@param rows mermaid_text.timeline.Row[] changed in place
---@param name string[] its lines, wrapped
---@param events string[][] the lines of each event, wrapped
local function add_period(rows, name, events)
  -- Events of several lines have an empty row between them, to tell where each one starts.
  local spaced = false
  for _, event in ipairs(events) do
    spaced = spaced or #event > 1
  end
  ---@type string[]
  local texts = {}
  for index, event in ipairs(events) do
    if spaced and index > 1 then
      texts[#texts + 1] = ""
    end
    for _, line in ipairs(event) do
      texts[#texts + 1] = line
    end
  end
  for index = 1, math.max(#name, #texts) do
    rows[#rows + 1] = { point = index == 1, line = index > 1, name = name[index], event = texts[index] }
  end
end

---Draw a timeline.
---@param timeline mermaid_text.Timeline
---@param measure mermaid_text.Measure
---@param width integer the cells the drawing may take
---@param limits table<string, integer> `rows` and `columns` of the drawing
---@param title? string of the front matter, drawn when the timeline has none of its own
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(timeline, measure, width, limits, title)
  width = math.min(width, MAX_WIDTH)
  local names, events = share(timeline, measure, width)
  if not names then
    return nil, errors.too_large(("too large to draw (the timeline needs a width of %d)"):format(events))
  end

  ---@type mermaid_text.timeline.Row[]
  local rows = {}
  ---@param lines string[]
  local function add_heading(lines)
    for _, line in ipairs(Text.wrap(lines, width, measure)) do
      rows[#rows + 1] = { heading = line }
    end
  end
  add_heading(timeline.title or { title })
  -- The widest name as it is wrapped: the events start after it.
  local name_width = 0
  for number, section in ipairs(timeline.sections) do
    if #rows > 0 and (section.name or number > 1) then
      rows[#rows + 1] = {}
    end
    add_heading(section.name or {})
    for index, period in ipairs(section.periods) do
      if index > 1 then
        rows[#rows + 1] = { line = true }
      end
      local name, wrapped = Text.wrap(period.name, names, measure), {}
      for position, event in ipairs(period.events) do
        wrapped[position] = Text.wrap(event, events, measure)
      end
      name_width = widen(name_width, name, measure)
      add_period(rows, name, wrapped)
    end
  end
  if #rows > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(#rows))
  end
  -- Before anything is drawn: a line to an event is as long as the widest name.
  local event_x, columns = POINT + name_width + LINK, 0
  for _, row in ipairs(rows) do
    columns = math.max(
      columns,
      row.heading and measure.width(row.heading) or 0,
      row.name and POINT + measure.width(row.name) or 0,
      row.event and event_x + measure.width(row.event) or 0
    )
  end
  if columns > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(columns))
  end

  local canvas = require("mermaid_text.canvas").new(measure)
  for index, row in ipairs(rows) do
    local y = index - 1
    if row.heading then
      canvas:text(0, y, row.heading, "text")
    elseif row.point then
      canvas:box(0, y, 1, 1, "start")
      canvas:text(1, y, "─", "edge")
    elseif row.line then
      canvas:text(0, y, "│", "edge")
    end
    if row.name then
      canvas:text(POINT, y, row.name, "node")
    end
    if row.event then
      if row.point then
        local from = POINT + measure.width(row.name or "") + 1
        canvas:text(from, y, ("─"):rep(event_x - 1 - from), "edge")
      end
      canvas:text(event_x, y, row.event, "text")
    end
  end
  return canvas
end

return M
