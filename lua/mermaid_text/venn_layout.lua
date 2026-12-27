---@brief The layout of a Venn diagram. Circles that overlap have no faithful shape in text, so it is a list of the regions:
--- a frame with a part for each one, whose title is on the border above its texts. Titles and texts wrap to the width the
--- diagram is given; the frame is narrower when they are short.
---
---     ┌ Frontend ───────────┐
---     │ React, CSS          │
---     ├ Frontend ∩ Backend ─┤
---     │ APIs                │
---     └─────────────────────┘

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

-- Where the title and the frame start.
local LEFT = 1
-- The cells from the frame's side to a text.
local TEXT_X = 2
-- The cells of the frame beside a text, and beside a title on the border, which has a piece of the line after it.
local TEXT_SIDES, TITLE_SIDES = 4, 5
-- The least cells for the texts: two of the widest characters.
local MIN_TEXT = 4
-- A width over any limit, and still one that every Lua counts with exactly.
local MAX_WIDTH = 2 ^ 31

---A region with its texts wrapped.
---@class mermaid_text.venn.Placed
---@field title string[] at least one line, the first of them on the border
---@field texts string[]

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

---Draw a Venn diagram.
---@param venn mermaid_text.Venn
---@param measure mermaid_text.Measure
---@param width integer the cells the drawing may take
---@param limits table<string, integer> `rows` and `columns` of the drawing
---@param title? string drawn above it
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(venn, measure, width, limits, title)
  width = math.min(width, MAX_WIDTH)
  local title_width, text_width = 0, 0
  ---@type string[]
  local texts = {}
  for index, region in ipairs(venn.regions) do
    texts[index] = table.concat(region.texts, ", ")
    title_width = widen(title_width, { region.title }, measure)
    text_width = widen(text_width, { texts[index] }, measure)
  end
  local needed = LEFT
    + math.max(math.min(title_width, MIN_TEXT) + TITLE_SIDES, math.min(text_width, MIN_TEXT) + TEXT_SIDES)
  if width < needed then
    return nil, errors.too_large(("too large to draw (needs a width of %d)"):format(needed))
  end

  local above = title and Text.wrap({ title }, width - LEFT, measure) or {}
  -- The last row is the bottom of the frame.
  local columns, rows = LEFT + widen(0, above, measure), #above + 1
  local frame_width = 0
  ---@type mermaid_text.venn.Placed[]
  local placed = {}
  for index, region in ipairs(venn.regions) do
    ---@type mermaid_text.venn.Placed
    local lines = {
      title = Text.wrap({ region.title }, width - LEFT - TITLE_SIDES, measure),
      texts = texts[index] ~= "" and Text.wrap({ texts[index] }, width - LEFT - TEXT_SIDES, measure) or {},
    }
    placed[index] = lines
    frame_width =
      math.max(frame_width, widen(0, lines.title, measure) + TITLE_SIDES, widen(0, lines.texts, measure) + TEXT_SIDES)
    rows = rows + #lines.title + #lines.texts
  end
  columns = math.max(columns, LEFT + frame_width)
  if columns > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(columns))
  elseif rows > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(rows))
  end

  local canvas = require("mermaid_text.canvas").new(measure)
  for index, line in ipairs(above) do
    canvas:text(LEFT, index - 1, line, "text")
  end
  local y = #above
  for _, lines in ipairs(placed) do
    local height = #lines.title + #lines.texts + 1
    -- All in one group, so that the borders join.
    canvas:frame(LEFT, y, frame_width, height, lines.title[1], 1, LEFT + 1)
    for row = 2, #lines.title do
      canvas:text(LEFT + TEXT_X, y + row - 1, lines.title[row], "text")
    end
    for row, line in ipairs(lines.texts) do
      canvas:text(LEFT + TEXT_X, y + #lines.title + row - 1, line, "text")
    end
    y = y + height - 1
  end
  return canvas
end

return M
