---@brief The layout of a packet diagram: rows of 32 bits, split into the fields, with the numbers of the first and the
--- last bit of a field above it. Every bit takes the same number of cells, the most that fit in the width the drawing
--- is given, so a bit is at the same place in every row. The border between two fields is the last cell of a bit.
---
--- A field that goes on in the next row has no border on that side, in both rows. A row in which no field starts has
--- no numbers, and shares its top border with the row above.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

-- The bits of a row.
local ROW_BITS = 32
-- A width over any limit, and still one that every Lua counts with exactly: with a larger one the sums may overflow.
local MAX_WIDTH = 2 ^ 31
local ELLIPSIS = "…"

---The part of a field that is in one row.
---@class mermaid_text.packet.Piece
---@field field mermaid_text.packet.Field
---@field first integer its first bit
---@field last integer its last bit

---The number of a bit that may be shown above a row.
---@class mermaid_text.packet.Number
---@field x integer
---@field text string

---`text`, cut with an ellipsis when it is wider than `room`; empty when not even that fits.
---@param text string one line
---@param room integer in cells
---@param measure mermaid_text.Measure
---@return string
local function cut(text, room, measure)
  if measure.width(text) <= room then
    return text
  end
  local left = room - measure.width(ELLIPSIS)
  if left < 0 then
    return ""
  end
  local kept = {}
  for _, char in ipairs(measure.chars(text)) do
    left = left - measure.width(char)
    if left < 0 then
      break
    end
    kept[#kept + 1] = char
  end
  return Text.trim(table.concat(kept)) .. ELLIPSIS
end

---The fields split at the ends of the rows.
---@param fields mermaid_text.packet.Field[]
---@return mermaid_text.packet.Piece[][] rows
local function split_rows(fields)
  local rows = {}
  for _, field in ipairs(fields) do
    local first = field.first
    while first <= field.last do
      local row = math.floor(first / ROW_BITS) + 1
      local last = math.min(field.last, row * ROW_BITS - 1)
      rows[row] = rows[row] or {}
      table.insert(rows[row], { field = field, first = first, last = last })
      first = last + 1
    end
  end
  return rows
end

---The numbers above a row: of the first and the last bit of each field that starts in it. Of those that would touch
---each other only one is shown, as in Mermaid: the first bit of a field of several bits rather than a field of one bit,
---and either rather than a last bit.
---@param pieces mermaid_text.packet.Piece[]
---@param bit_width integer in cells
---@param columns integer of the drawing
---@return mermaid_text.packet.Number[]
local function place_numbers(pieces, bit_width, columns)
  ---@type mermaid_text.packet.Number[], mermaid_text.packet.Number[], mermaid_text.packet.Number[]
  local starts, singles, ends = {}, {}, {}
  for _, piece in ipairs(pieces) do
    local field = piece.field
    if piece.first == field.first then
      local x = (piece.first % ROW_BITS) * bit_width
      local text = ("%d"):format(field.first)
      if field.first == field.last then
        -- In the middle of the bit.
        x = x + 1 + math.floor((bit_width - 1 - #text) / 2)
        singles[#singles + 1] = { x = x, text = text }
      else
        starts[#starts + 1] = { x = x + 1, text = text }
        text = ("%d"):format(field.last)
        ends[#ends + 1] = { x = (piece.last % ROW_BITS + 1) * bit_width - #text, text = text }
      end
    end
  end
  ---@type mermaid_text.packet.Number[]
  local placed = {}
  for _, numbers in ipairs({ starts, singles, ends }) do
    for _, number in ipairs(numbers) do
      number.x = math.max(0, math.min(number.x, columns - #number.text))
      local free = true
      for _, other in ipairs(placed) do
        -- With a blank cell between them.
        free = free and (number.x > other.x + #other.text or other.x > number.x + #number.text)
      end
      if free then
        placed[#placed + 1] = number
      end
    end
  end
  return placed
end

---Draw a piece of a field.
---@param canvas mermaid_text.Canvas
---@param piece mermaid_text.packet.Piece
---@param y integer of its top border
---@param bit_width integer in cells
---@param measure mermaid_text.Measure
---@param labels table<integer, string> the label of the field as it is cut to a number of cells, filled here
local function draw_piece(canvas, piece, y, bit_width, measure, labels)
  local left = (piece.first % ROW_BITS) * bit_width
  local right = (piece.last % ROW_BITS + 1) * bit_width
  canvas:line(left, y, right, y, "node")
  canvas:line(left, y + 2, right, y + 2, "node")
  if piece.first == piece.field.first then
    canvas:line(left, y, left, y + 2, "node")
  end
  if piece.last == piece.field.last then
    canvas:line(right, y, right, y + 2, "node")
  end
  local room = right - left - 1
  local label = labels[room] or cut(piece.field.label, room, measure)
  labels[room] = label
  canvas:text(left + 1 + math.floor((room - measure.width(label)) / 2), y + 1, label, "text")
end

---Draw a packet.
---@param packet mermaid_text.Packet
---@param measure mermaid_text.Measure
---@param width integer the cells the drawing may take
---@param limits table<string, integer> `rows` and `columns` of the drawing
---@param title? string drawn above it
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(packet, measure, width, limits, title)
  width = math.min(width, MAX_WIDTH)
  local bit_width = math.floor((width - 1) / ROW_BITS)
  if bit_width < 1 then
    local message = "too large to draw (%d bits in a row need a width of %d)"
    return nil, errors.too_large(message:format(ROW_BITS, ROW_BITS + 1))
  end
  local bits = packet.fields[#packet.fields].last + 1
  local body_columns = math.min(bits, ROW_BITS) * bit_width + 1
  local above = title and Text.wrap({ title }, width, measure) or {}
  local columns = body_columns
  for _, line in ipairs(above) do
    columns = math.max(columns, measure.width(line))
  end
  if columns > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(columns))
  end

  -- Counted before the fields are split, as one may have any number of bits. A row takes two lines, its label and its
  -- bottom border, and one with numbers those and its top border too.
  local height = #above + 2 * math.ceil(bits / ROW_BITS)
  ---@type integer|nil
  local numbered
  for _, field in ipairs(packet.fields) do
    local row = math.floor(field.first / ROW_BITS)
    height = height + (row ~= numbered and 2 or 0)
    numbered = row
  end
  if height > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(height))
  end

  local canvas = require("mermaid_text.canvas").new(measure)
  -- The labels as they are cut: a field may have many rows, and a long label takes time to cut.
  ---@type table<mermaid_text.packet.Field, table<integer, string>>
  local labels = {}
  for _, field in ipairs(packet.fields) do
    labels[field] = {}
  end
  -- The last line of the row above.
  local bottom = -1
  for _, pieces in ipairs(split_rows(packet.fields)) do
    local numbers = place_numbers(pieces, bit_width, body_columns)
    for _, number in ipairs(numbers) do
      canvas:text(number.x, bottom + 1, number.text, "text")
    end
    local top = #numbers > 0 and bottom + 2 or bottom
    for _, piece in ipairs(pieces) do
      draw_piece(canvas, piece, top, bit_width, measure, labels[piece.field])
    end
    bottom = top + 2
  end
  for index = #above, 1, -1 do
    canvas:title(above[index])
  end
  return canvas
end

return M
