---@brief The layout of railroad diagrams (lua/mermaid_text/railroad.lua): a model to a canvas. Each rule is a track from
--- left to right with its name before it:
---
---             ┌───────┐ ┌───────┐
---     sign ├──┴─ "-" ─┴─┤ digit ├──┤
---                       └───────┘
---
--- Every expression takes a rectangle with the track on one of its rows, where a line enters it on the left and leaves it
--- on the right. A choice has its first branch on that row and the others below. What may be left out has a line above it
--- to pass it by, and what may be repeated a line below it to go back, with an arrowhead, and with the count when that is
--- limited. The way is always to the right but on a line with an arrowhead.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Canvas = require("mermaid_text.canvas")
local errors = require("mermaid_text.errors")

local M = {}

-- The cells of the track before and after the expression of a rule, its ends included.
local LEAD = 3
-- The cells of line between two items of a sequence.
local GAP = 1
-- The cells around what has branches or lines past it: a vertical line and one cell of track.
local RAIL = 2

---The characters of a terminal that cannot be shown as they are, and the one that tells their escapes from text.
---@type table<string, string>
local ESCAPED = { ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t", ["\\"] = "\\\\" }

---The marks before the items of an expression, by their index.
---@type table<string, table<integer, string>>
local MARKS = { exception = { [2] = "-" }, followed_by = { "&" }, not_followed_by = { "!" } }

-- The cells of the line back around a count: an arrowhead, and line on both sides of it and behind the count.
local COUNT_LINE = 4

---An expression with the size of its drawing.
---@class mermaid_text.railroad_layout.Part
---@field kind mermaid_text.railroad.LeafKind|mermaid_text.railroad.GroupKind|"mark"
---@field text? string what is shown of a leaf
---@field count? string what is shown on the line back
---@field count_width? integer
---@field parts mermaid_text.railroad_layout.Part[]
---@field width integer
---@field up integer the rows above the track
---@field down integer the rows below it

---What is shown of a leaf.
---@param node mermaid_text.railroad.Node
---@return string
local function shown(node)
  local text = node.text or ""
  if node.kind == "terminal" then
    text = text:gsub("[\n\r\t\\]", ESCAPED)
    local quote = text:find('"', 1, true) and not text:find("'", 1, true) and "'" or '"'
    return quote .. text .. quote
  end
  if node.kind == "characters" then
    return (text:gsub("[\n\r\t]", ESCAPED))
  end
  text = text:gsub("%s+", " ")
  return node.kind == "special" and "? " .. text .. " ?" or text
end

---A sign before an item, or a bracket around it.
---@param text string one character
---@return mermaid_text.railroad_layout.Part
local function mark(text)
  return { kind = "mark", text = text, parts = {}, width = 3, up = 0, down = 0 }
end

---Whether `item` needs brackets among the items of `node`, to show what a mark is for: the `-` of an exception is between
---two items, and the `&` or `!` of a predicate before one.
---@param node mermaid_text.railroad.Node
---@param item mermaid_text.railroad.Node
---@return boolean
local function needs_brackets(node, item)
  if item.kind == "exception" then
    return node.kind == "sequence" or MARKS[node.kind] ~= nil
  end
  return item.kind == "sequence" and MARKS[node.kind] ~= nil
end

---@param node mermaid_text.railroad.Node
---@param measure mermaid_text.Measure
---@return mermaid_text.railroad_layout.Part
local function size(node, measure)
  local kind = node.kind
  if #node.items == 0 then
    local text = shown(node)
    local border = kind == "nonterminal" and 1 or 0
    -- A space on both sides of the text, and the border of a box.
    local width = measure.width(text) + 2 + 2 * border
    return { kind = kind, text = text, parts = {}, width = width, up = border, down = border }
  end
  ---@type mermaid_text.railroad_layout.Part[]
  local parts = {}
  for index, item in ipairs(node.items) do
    local sign = MARKS[kind] and MARKS[kind][index]
    parts[#parts + 1] = sign and mark(sign) or nil
    local bracketed = needs_brackets(node, item)
    parts[#parts + 1] = bracketed and mark("(") or nil
    parts[#parts + 1] = size(item, measure)
    parts[#parts + 1] = bracketed and mark(")") or nil
  end
  local part = { kind = kind, parts = parts, width = 0, up = parts[1].up, down = parts[1].down }
  if kind == "sequence" or MARKS[kind] then
    for _, item in ipairs(parts) do
      part.width = part.width + item.width
      part.up, part.down = math.max(part.up, item.up), math.max(part.down, item.down)
    end
    part.width = part.width + GAP * (#parts - 1)
    return part
  end
  for index, item in ipairs(parts) do
    part.width = math.max(part.width, item.width)
    if index > 1 then
      part.down = part.down + item.up + 1 + item.down
    end
  end
  part.width = part.width + 2 * RAIL
  if kind == "optional" or kind == "zero_or_more" then
    part.up = part.up + 1
  end
  if kind == "one_or_more" or kind == "zero_or_more" then
    part.down = part.down + 1
    if node.count then
      part.count = " " .. node.count .. "× "
      -- The corners of the line are one cell each.
      part.count_width = measure.width(part.count)
      part.width = math.max(part.width, part.count_width + COUNT_LINE + 2)
    end
  end
  return part
end

---@type fun(canvas: mermaid_text.Canvas, part: mermaid_text.railroad_layout.Part, x: integer, y: integer)
local place

---Draw the items of a sequence, an exception or a predicate, one after another on the track.
---@param canvas mermaid_text.Canvas
---@param part mermaid_text.railroad_layout.Part
---@param x integer
---@param y integer
local function place_sequence(canvas, part, x, y)
  for index, item in ipairs(part.parts) do
    place(canvas, item, x, y)
    if index > 1 then
      -- After both items: a line drawn first would make the border of a box its own.
      canvas:line(x - GAP - 1, y, x, y, "edge")
    end
    x = x + item.width + GAP
  end
end

---Draw what has several ways through it: the branches of a choice, or one item and the lines past it.
---@param canvas mermaid_text.Canvas
---@param part mermaid_text.railroad_layout.Part
---@param x integer
---@param y integer
local function place_branches(canvas, part, x, y)
  local right = x + part.width - 1
  -- The row of the last branch drawn.
  local last = y
  for index, item in ipairs(part.parts) do
    local at = index == 1 and y or last + part.parts[index - 1].down + 1 + item.up
    place(canvas, item, x + RAIL, at)
    canvas:line(x, at, x + RAIL, at, "edge")
    canvas:line(x + RAIL + item.width - 1, at, right, at, "edge")
    canvas:line(x, last, x, at, "edge")
    canvas:line(right, last, right, at, "edge")
    last = at
  end
  local rows = {}
  if part.kind == "optional" or part.kind == "zero_or_more" then
    rows[#rows + 1] = y - part.up
  end
  if part.kind == "one_or_more" or part.kind == "zero_or_more" then
    rows[#rows + 1] = y + part.down
  end
  for _, row in ipairs(rows) do
    canvas:line(x, y, x, row, "edge")
    canvas:line(right, y, right, row, "edge")
    canvas:line(x, row, right, row, "edge")
    if row > y and part.count then
      -- In the middle, with the arrowhead before the count.
      local from = x + math.floor((part.width - part.count_width - COUNT_LINE) / 2)
      canvas:arrow(from + 1, row, "left")
      canvas:text(from + 3, row, part.count, "text")
    elseif row > y then
      canvas:arrow(x + math.floor((part.width - 1) / 2), row, "left")
    end
  end
end

---Draw a part whose first cell on the track is `x`, `y`.
---@param canvas mermaid_text.Canvas
---@param part mermaid_text.railroad_layout.Part
---@param x integer
---@param y integer
function place(canvas, part, x, y)
  if part.kind == "nonterminal" then
    canvas:box(x, y - 1, part.width, 3)
    canvas:text(x + 1, y, " " .. part.text .. " ", "text")
  elseif part.text then
    canvas:text(x, y, " " .. part.text .. " ", "text")
  elseif part.kind == "sequence" or MARKS[part.kind] then
    place_sequence(canvas, part, x, y)
  else
    place_branches(canvas, part, x, y)
  end
end

---Draw a railroad diagram: its rules one below the other, their names in a column.
---@param model mermaid_text.Railroad
---@param measure mermaid_text.Measure
---@param limits { rows: integer, columns: integer } the most the drawing may take, its title included
---@param title? string drawn above the diagram
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(model, measure, limits, title)
  ---@type mermaid_text.railroad_layout.Part[]
  local parts = {}
  local names, width = 0, 0
  -- A blank row between two rules.
  local rows = #model.rules - 1 + (title and 1 or 0)
  for index, rule in ipairs(model.rules) do
    local part = size(rule.expression, measure)
    parts[index] = part
    names = math.max(names, measure.width(rule.name))
    width = math.max(width, part.width)
    rows = rows + part.up + 1 + part.down
  end
  local columns = math.max(names + 1 + LEAD + width + LEAD, title and measure.width(title) or 0)
  if columns > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(columns))
  elseif rows > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(rows))
  end
  local canvas = Canvas.new(measure)
  local x, y = names + 1, 0
  for index, part in ipairs(parts) do
    y = y + part.up
    canvas:text(0, y, model.rules[index].name, "text")
    place(canvas, part, x + LEAD, y)
    local right = x + LEAD + part.width + LEAD - 1
    canvas:line(x, y, x + LEAD, y, "edge")
    canvas:line(right - LEAD, y, right, y, "edge")
    -- The ends of the track are bars.
    for _, stop in ipairs({ x, right }) do
      canvas:connect(stop, y, Canvas.UP, "edge")
      canvas:connect(stop, y, Canvas.DOWN, "edge")
    end
    y = y + part.down + 2
  end
  if title then
    canvas:title(title)
  end
  return canvas
end

return M
