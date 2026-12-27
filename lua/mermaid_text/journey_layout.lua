---@brief The layout of a user journey: a table with a row for each task, below the name of its section. The columns are
--- the name of the task, its score as a bar and as a number, and its actors. They are as wide as their texts; when that
--- is wider than the width the journey is given, the names and the actors wrap.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

-- Where the title and the names of the sections start, and those of the tasks.
local HEADING_X, NAME_X = 1, 3
-- The cells between the names and the bars, and between the numbers and the actors.
local NAME_GAP, ACTORS_GAP = 3, 2
-- The cells of the longest bar, one for each point, and the space after it.
local BAR, BAR_GAP = 5, 1
-- The least cells for the names and for the actors when they wrap: two of the widest characters.
local MIN_TEXT = 4

---A task with its texts wrapped.
---@class mermaid_text.journey.Placed
---@field name string[]
---@field score number
---@field number string the score as it is shown
---@field actors string[] empty when there are none

---The width of the widest of `lines`.
---@param lines string[]
---@param measure mermaid_text.Measure
---@return integer
local function widest(lines, measure)
  local width = 0
  for _, line in ipairs(lines) do
    width = math.max(width, measure.width(line))
  end
  return width
end

---The cells for the names and for the actors, which share `room`. Texts that need less than a half leave the rest to the
---others.
---@param names integer the cells they need
---@param actors integer the cells they need
---@param room integer
---@return integer names
---@return integer actors
local function share(names, actors, room)
  if names + actors <= room then
    return names, actors
  end
  local half = math.floor(room / 2)
  if names <= half then
    return names, room - names
  elseif actors <= room - half then
    return room - actors, actors
  end
  return room - half, half
end

---Draw a user journey.
---@param journey mermaid_text.Journey
---@param measure mermaid_text.Measure
---@param width integer the cells the drawing may take
---@param limits table<string, integer> `rows` and `columns` of the drawing
---@param title? string of the front matter, for a journey without one of its own
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(journey, measure, width, limits, title)
  local name_width, number_width, actors_width = 0, 0, 0
  for _, section in ipairs(journey.sections) do
    for _, task in ipairs(section.tasks) do
      name_width = math.max(name_width, widest(task.name, measure))
      number_width = math.max(number_width, #("%g"):format(task.score))
      actors_width = math.max(actors_width, measure.width(task.actors))
    end
  end
  local fixed = NAME_X + NAME_GAP + BAR + BAR_GAP + number_width + (actors_width > 0 and ACTORS_GAP or 0)
  local needed = fixed + math.min(name_width, MIN_TEXT) + math.min(actors_width, MIN_TEXT)
  if needed > width then
    return nil, errors.too_large(("too large to draw (needs a width of %d)"):format(needed))
  end
  local name_room, actors_room = share(name_width, actors_width, width - fixed)

  -- A heading, as its lines, or a task, in the order of the rows.
  ---@type { heading?: string[], task?: mermaid_text.journey.Placed }[]
  local blocks = {}
  local rows, columns = 0, 0
  ---@param lines string[]|nil
  local function add_heading(lines)
    if lines then
      lines = Text.wrap(lines, width - HEADING_X, measure)
      blocks[#blocks + 1] = { heading = lines }
      rows, columns = rows + #lines, math.max(columns, HEADING_X + widest(lines, measure))
    end
  end
  add_heading(journey.title or (title and { title }))
  -- As wide as the texts are once they are wrapped.
  name_width, actors_width = 0, 0
  for _, section in ipairs(journey.sections) do
    add_heading(section.name)
    for _, task in ipairs(section.tasks) do
      ---@type mermaid_text.journey.Placed
      local placed = {
        name = Text.wrap(task.name, name_room, measure),
        score = task.score,
        number = ("%g"):format(task.score),
        actors = task.actors ~= "" and Text.wrap({ task.actors }, actors_room, measure) or {},
      }
      blocks[#blocks + 1] = { task = placed }
      rows = rows + math.max(#placed.name, #placed.actors)
      name_width = math.max(name_width, widest(placed.name, measure))
      actors_width = math.max(actors_width, widest(placed.actors, measure))
    end
  end
  columns = math.max(columns, fixed + name_width + actors_width)
  if columns > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(columns))
  elseif rows > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(rows))
  end

  local canvas = require("mermaid_text.canvas").new(measure)
  ---@param x integer
  ---@param y integer
  ---@param lines string[]
  local function write(x, y, lines)
    for index, line in ipairs(lines) do
      canvas:text(x, y + index - 1, line, "text")
    end
  end
  local bar_x = NAME_X + name_width + NAME_GAP
  local number_x = bar_x + BAR + BAR_GAP
  local y = 0
  for _, block in ipairs(blocks) do
    local task = block.task
    if task then
      write(NAME_X, y, task.name)
      canvas:meter(bar_x, y, math.floor(task.score + 0.5))
      canvas:text(number_x, y, task.number, "text")
      write(number_x + number_width + ACTORS_GAP, y, task.actors)
      y = y + math.max(#task.name, #task.actors)
    else
      write(HEADING_X, y, block.heading)
      y = y + #block.heading
    end
  end
  return canvas
end

return M
