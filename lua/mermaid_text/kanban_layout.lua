---@brief The layout of a kanban board: its columns side by side, each a frame of the same width and height with its
--- title on the top border and a box for each task below. The columns share the width the board is given, and the
--- texts wrap to them.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

-- The cells on each side of a text: the frame, the border of a box and a space. On the top border, the title has as
-- much around it.
local SIDE = 3
-- The least cells for the texts: two of the widest characters.
local MIN_TEXT = 4
-- A width over any limit, and still one that every Lua counts with exactly: with a larger one the sums may overflow.
local MAX_WIDTH = 2 ^ 31
-- The cells between two columns.
local GAP = 1

---A column with its texts wrapped.
---@class mermaid_text.kanban.Placed
---@field title string[] at least one line
---@field cards string[][] the lines of each task

---Draw a board.
---@param board mermaid_text.Kanban
---@param measure mermaid_text.Measure
---@param width integer the cells the drawing may take
---@param limits table<string, integer> `rows` and `columns` of the drawing
---@param title? string of the board, drawn above it
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(board, measure, width, limits, title)
  width = math.min(width, MAX_WIDTH)
  local count = #board.columns
  local needed = count * (2 * SIDE + MIN_TEXT + GAP) - GAP
  if needed > width then
    local message = "too large to draw (%d columns need a width of %d)"
    return nil, errors.too_large(message:format(count, needed))
  end
  local column_width = math.floor((width + GAP) / count) - GAP
  local columns = count * (column_width + GAP) - GAP
  local above = title and Text.wrap({ title }, width, measure) or {}
  for _, line in ipairs(above) do
    columns = math.max(columns, measure.width(line))
  end
  if columns > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(columns))
  end

  local room = column_width - 2 * SIDE
  ---@type mermaid_text.kanban.Placed[]
  local placed = {}
  -- The rows of the longest title, and of the most cards.
  local title_rows, card_rows = 1, 0
  for index, column in ipairs(board.columns) do
    local cards, rows = {}, 0
    for number, task in ipairs(column.tasks) do
      local lines = Text.wrap(task.text, room, measure)
      if task.details then
        for _, line in ipairs(Text.wrap({ task.details }, room, measure)) do
          lines[#lines + 1] = line
        end
      end
      cards[number], rows = lines, rows + #lines + 2
    end
    placed[index] = { title = Text.wrap(column.title, room, measure), cards = cards }
    title_rows, card_rows = math.max(title_rows, #placed[index].title), math.max(card_rows, rows)
  end
  -- The first line of the titles is on the top border.
  local height = title_rows + card_rows + 1
  if #above + height > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(#above + height))
  end

  local canvas = require("mermaid_text.canvas").new(measure)
  for index, column in ipairs(placed) do
    local x = (index - 1) * (column_width + GAP)
    canvas:frame(x, 0, column_width, height, column.title[1], index)
    for row = 2, #column.title do
      canvas:text(x + SIDE, row - 1, column.title[row], "text")
    end
    local y = title_rows
    for _, lines in ipairs(column.cards) do
      canvas:box(x + 1, y, column_width - 2, #lines + 2)
      for row, line in ipairs(lines) do
        canvas:text(x + SIDE, y + row, line, "text")
      end
      y = y + #lines + 2
    end
  end
  for index = #above, 1, -1 do
    canvas:title(above[index])
  end
  return canvas
end

return M
