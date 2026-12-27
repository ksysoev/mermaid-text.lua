---@brief A drawing canvas for text diagrams: a grid of cells that boxes, lines, arrowheads and
--- text are drawn on, and that is read back as lines of text. A line is not stored as glyphs but
--- as the directions each of its cells connects to, so lines that meet, cross or leave a box
--- become the right corner or junction (`┌ ┬ ┼ …`) whatever the order they were drawn in. A corner
--- can be rounded (`╭`). Lines can be told apart by a group: a line drawn across a line of another group does not join it but
--- passes over it, so a `┼` always is a junction. A line is normal (`─`), dotted (`┄`) or thick
--- (`━`). Boxes come in shapes: their straight sides are lines, so a line that leaves a box joins
--- its border, and their rounded or slanted parts fixed glyphs. A frame around a group of boxes
--- is a rectangle of a group of its own, with a title on its top side, which lines pass over.
--- Every cell has a kind ("node", "text" or "edge"), which the editor side maps to a highlight
--- group.
--- Coordinates are 0-based, x to the right and y down. No diagram type is known here: any text
--- diagram can draw on a canvas.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local M = {}

---What a cell belongs to: the border of a box, the text in one, or a line between boxes.
---@alias mermaid_text.canvas.Kind "node"|"text"|"edge"

---How a line is drawn: as a normal, dotted or thick line.
---@alias mermaid_text.canvas.Style "normal"|"dotted"|"thick"

---What an end of a line has on it: an arrowhead, a circle, a cross, an open arrowhead, a hollow
---triangle, a filled or a hollow diamond, or a crow's foot, which takes two cells (see CROWS_FEET).
---@alias mermaid_text.canvas.Head "arrow"|"circle"|"cross"|"open"|"triangle"|"diamond"|"hollow_diamond"|"one"|"zero_or_one"|"one_or_more"|"zero_or_more"

---Where a head points.
---@alias mermaid_text.canvas.Direction "up"|"down"|"left"|"right"

---The outline of a box (see mermaid_text.Shape), or a mark: the start and the end of a state diagram, the bar of a
---fork, a commit that is reverted or highlighted.
---@alias mermaid_text.canvas.Shape "rect"|"round"|"stadium"|"subroutine"|"cylinder"|"circle"|"rhombus"|"hexagon"|"start"|"end"|"reverse"|"highlight"|"milestone"|"bar"|"actor"

---A side of a cell, as the bit that stands for it in a cell's mask.
---@alias mermaid_text.canvas.Side 1|2|4|8

M.UP = 1
M.DOWN = 2
M.LEFT = 4
M.RIGHT = 8

---The glyph of a line cell, by the sides it connects to. A cell with one side is the end of a
---line, drawn as the line itself.
---@type table<integer, string>
local LINE_GLYPHS = {
  [1] = "│",
  [2] = "│",
  [3] = "│",
  [4] = "─",
  [8] = "─",
  [12] = "─",
  [10] = "┌",
  [6] = "┐",
  [9] = "└",
  [5] = "┘",
  [11] = "├",
  [7] = "┤",
  [14] = "┬",
  [13] = "┴",
  [15] = "┼",
}

---The corners of a line that is rounded there (see Canvas:round()), by the sides they connect to.
---@type table<integer, string>
local ROUND_GLYPHS = { [10] = "╭", [6] = "╮", [9] = "╰", [5] = "╯" }

---The glyph of a cell of a thick line, by the sides it connects to.
---@type table<integer, string>
local THICK_GLYPHS = {
  [1] = "┃",
  [2] = "┃",
  [3] = "┃",
  [4] = "━",
  [8] = "━",
  [12] = "━",
  [10] = "┏",
  [6] = "┓",
  [9] = "┗",
  [5] = "┛",
  [11] = "┣",
  [7] = "┫",
  [14] = "┳",
  [13] = "┻",
  [15] = "╋",
}

---The glyph of a straight cell of a dotted line; its corners and junctions are the ones of a
---normal line, as there are no dotted ones.
---@type table<integer, string>
local DOTTED_GLYPHS = {
  [1] = "┆",
  [2] = "┆",
  [3] = "┆",
  [4] = "┄",
  [8] = "┄",
  [12] = "┄",
}

---@type table<string, string>
local ARROW_GLYPHS = { up = "▲", down = "▼", left = "◄", right = "►" }

---The glyphs of an open arrowhead: ASCII, so one cell wide everywhere.
---@type table<string, string>
local OPEN_GLYPHS = { up = "^", down = "v", left = "<", right = ">" }

---The glyphs of a hollow triangle.
---@type table<string, string>
local TRIANGLE_GLYPHS = { up = "△", down = "▽", left = "◁", right = "▷" }

---The glyphs of the heads that have one for each way they point.
---@type table<mermaid_text.canvas.Head, table<string, string>>
local POINTED_GLYPHS = { arrow = ARROW_GLYPHS, open = OPEN_GLYPHS, triangle = TRIANGLE_GLYPHS }

---The glyphs of the heads that look the same whichever way they point.
---@type table<mermaid_text.canvas.Head, string>
local HEAD_GLYPHS = { circle = "○", cross = "×", diamond = "◆", hollow_diamond = "◇" }

---The parts of a crow's foot, by the way it points: a bar across the line, the toes, which spread
---towards the box, and a circle. The bar is heavy, so it is no junction (`┼`).
---@type table<string, table<string, string>>
local FOOT_GLYPHS = {
  bar = { up = "┿", down = "┿", left = "╂", right = "╂" },
  toes = { up = OPEN_GLYPHS.down, down = OPEN_GLYPHS.up, left = OPEN_GLYPHS.right, right = OPEN_GLYPHS.left },
  circle = { up = "○", down = "○", left = "○", right = "○" },
}

---The parts of the crow's feet: first the one next to the box, which tells the most there may be (a
---bar for one, the toes for many), then the one that tells the least (a circle for none, a bar for one).
---@type table<mermaid_text.canvas.Head, { [1]: string, [2]: string }>
local CROWS_FEET = {
  one = { "bar", "bar" },
  zero_or_one = { "bar", "circle" },
  one_or_more = { "toes", "bar" },
  zero_or_more = { "toes", "circle" },
}

---The fixed glyphs of the shapes of boxes: rounded corners, round and pointed sides, slants, the
---line through a mark, the cells of a bar, and the head and the shoulders of an actor.
---@type table<string, string>
local SHAPE_GLYPHS = {
  top_left = "╭",
  top_right = "╮",
  bottom_left = "╰",
  bottom_right = "╯",
  round_left = "(",
  round_right = ")",
  point_left = "<",
  point_right = ">",
  rise = "╱",
  fall = "╲",
  line_across = "─",
  line_down = "│",
  bar_across = "━",
  bar_down = "┃",
  head = "○",
  shoulders = "┼",
}

---The marks of one cell: the start and the end of a state diagram, the commits of a git graph, where a normal one is a
---start, and the milestones of a gantt chart.
---@type table<string, string>
local MARK_GLYPHS = { start = "●", ["end"] = "◉", reverse = "✖", highlight = "■", milestone = "◆" }

---The glyphs of a full cell of a meter, by the series it belongs to; the fifth series starts again with the first one.
---@type string[]
local FILL_GLYPHS = { "█", "▓", "▒", "░" }

---The glyphs of the last cell of a meter that is not full, by the way it grows and its eighths; false for a full cell.
---There are none in the other fills, and for a meter that grows down or to the left only those of an eighth and of a half.
---@type table<mermaid_text.canvas.Direction, (string|false)[]>
local PART_GLYPHS = {
  right = { "▏", "▎", "▍", "▌", "▋", "▊", "▉" },
  up = { "▁", "▂", "▃", "▄", "▅", "▆", "▇" },
  down = { "▔", "▔", "▀", "▀", "▀", "▀", false },
  left = { "▕", "▕", "▐", "▐", "▐", "▐", false },
}

---How far a meter goes on in each cell, by the way it grows.
---@type table<mermaid_text.canvas.Direction, { [1]: integer, [2]: integer }>
local STEPS = { right = { 1, 0 }, up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 } }

---The marks of the points of a line chart, by the series they belong to; the fifth series starts again with the first one.
---@type string[]
local POINT_GLYPHS = { "●", "◆", "■", "▲" }

---Whether every glyph a canvas draws lines, corners and the heads of flowcharts and sequence diagrams
---with takes one screen cell. The other heads, the marks, the points and the meters count only where one is drawn (see Canvas:fits()).
---In Neovim they take two with 'ambiwidth' set to "double", and may with |setcellwidths()|: a
---drawing made of them would be torn apart.
---@param measure mermaid_text.Measure
---@return boolean
function M.single_width(measure)
  local heads = { HEAD_GLYPHS.circle, HEAD_GLYPHS.cross }
  local sets = { LINE_GLYPHS, THICK_GLYPHS, DOTTED_GLYPHS, ARROW_GLYPHS, OPEN_GLYPHS, heads, SHAPE_GLYPHS }
  for _, glyphs in ipairs(sets) do
    for _, glyph in pairs(glyphs) do
      if measure.width(glyph) ~= 1 then
        return false
      end
    end
  end
  return true
end

---The cells a head takes along its line.
---@param head mermaid_text.canvas.Head
---@return integer
function M.head_length(head)
  return CROWS_FEET[head] and 2 or 1
end

---@class mermaid_text.canvas.Cell
---@field kind mermaid_text.canvas.Kind
---@field mask integer the sides a line cell connects to, a sum of UP, DOWN, LEFT and RIGHT
---@field group? integer the group of the line drawn there last
---@field style? mermaid_text.canvas.Style the style of the line drawn there last; nil for a normal one
---@field round? boolean whether the line has a round corner there, if it has a corner
---@field glyph? string a fixed glyph: text, a head or a part of a shape; "" for the second cell of a wide character

---A run of cells of one kind on a row; the kind is nil for blank cells.
---@alias mermaid_text.canvas.Chunk { [1]: string, [2]: mermaid_text.canvas.Kind? }

---@class mermaid_text.Canvas
---@field private rows table<integer, table<integer, mermaid_text.canvas.Cell>> by y, then x
---@field private ends table<integer, integer> by y: the x of the row's last cell
---@field private last_row integer the y of the last row with a cell, -1 when there is none
---@field private measure mermaid_text.Measure
---@field private torn boolean whether a head, a mark, a point or a meter was drawn with a glyph that is not one cell wide
local Canvas = {}
Canvas.__index = Canvas

---An empty canvas.
---@param measure mermaid_text.Measure what splits the text written on it into cells
---@return mermaid_text.Canvas
function M.new(measure)
  return setmetatable({ rows = {}, ends = {}, last_row = -1, measure = measure, torn = false }, Canvas)
end

---The cell at `x`, `y`, created when it is missing. A cell that exists keeps its kind: a line
---that starts on the border of a box is part of the box there.
---@private
---@param x integer
---@param y integer
---@param kind mermaid_text.canvas.Kind
---@return mermaid_text.canvas.Cell
function Canvas:cell(x, y, kind)
  local row = self.rows[y]
  if not row then
    row = {}
    self.rows[y] = row
    self.last_row = math.max(self.last_row, y)
  end
  local cell = row[x]
  if not cell then
    cell = { kind = kind, mask = 0 }
    row[x] = cell
    self.ends[y] = math.max(self.ends[y] or -1, x)
  end
  return cell
end

---Connect the cell at `x`, `y` to its neighbour on `side`. The neighbour does not change: `line()` and `join()` connect
---both.
---@param x integer
---@param y integer
---@param side mermaid_text.canvas.Side
---@param kind mermaid_text.canvas.Kind
---@param group? integer nil to join whatever line is there
---@param style? mermaid_text.canvas.Style default "normal"
function Canvas:connect(x, y, side, kind, group, style)
  local cell = self:cell(x, y, kind)
  if group and cell.group and cell.group ~= group then
    -- A line of another group is there: this one passes over it. A part of a shape stays one, also where
    -- lines end on it from both sides.
    cell.mask = 0
    cell.kind = (cell.glyph and cell.kind == "node") and "node" or kind
  end
  cell.group = group or cell.group
  cell.style = style ~= "normal" and style or nil
  -- The sides are bits: add the bit unless the mask has it.
  if cell.mask % (side * 2) < side then
    cell.mask = cell.mask + side
  end
end

---Draw a straight line between two cells, both included. Its two end cells connect inward only,
---so a line that ends on another line joins it. Where it meets a line of its own group, or one
---without a group, the two join; a line of another group it passes over, which shows as a gap
---in that line.
---@param x1 integer
---@param y1 integer
---@param x2 integer
---@param y2 integer either equal to `y1` (a horizontal line), or `x2` equals `x1` (a vertical one)
---@param kind mermaid_text.canvas.Kind
---@param group? integer the lines this one joins where it meets them
---@param style? mermaid_text.canvas.Style default "normal"; a cell of kind "node" is always drawn normal
function Canvas:line(x1, y1, x2, y2, kind, group, style)
  if y1 == y2 then
    for x = math.min(x1, x2), math.max(x1, x2) - 1 do
      self:connect(x, y1, M.RIGHT, kind, group, style)
      self:connect(x + 1, y1, M.LEFT, kind, group, style)
    end
  elseif x1 == x2 then
    for y = math.min(y1, y2), math.max(y1, y2) - 1 do
      self:connect(x1, y, M.DOWN, kind, group, style)
      self:connect(x1, y + 1, M.UP, kind, group, style)
    end
  end
end

---Join the cell at `x1`, `y1` to its neighbour at `x2`, `y2`, whatever their groups: a line
---that ends next to a line of another group, such as the border of a frame, and joins it there.
---@param x1 integer
---@param y1 integer
---@param x2 integer
---@param y2 integer a neighbour of the first cell
function Canvas:join(x1, y1, x2, y2)
  local side = x2 > x1 and M.RIGHT or x2 < x1 and M.LEFT or y2 > y1 and M.DOWN or M.UP
  local back = ({ [M.RIGHT] = M.LEFT, [M.LEFT] = M.RIGHT, [M.DOWN] = M.UP, [M.UP] = M.DOWN })[side]
  for _, item in ipairs({ { x1, y1, side }, { x2, y2, back } }) do
    local cell = self:cell(item[1], item[2], "edge")
    if cell.mask % (item[3] * 2) < item[3] then
      cell.mask = cell.mask + item[3]
    end
  end
end

---Round the corner that a line has at `x`, `y` (`╭` for `┌`). A cell that is no corner in the end, but a junction, stays
---as it is, and so does a thick line.
---@param x integer
---@param y integer
function Canvas:round(x, y)
  self:cell(x, y, "edge").round = true
end

---Draw the frame of a group of boxes: a rectangle whose top left corner is at `x`, `y`, with
---`title` on its top side (`┌─ Title ───┐`). Its sides are lines of `group`, so a line of another
---group passes over them. The title is text, and so are the spaces around it.
---@param x integer
---@param y integer
---@param width integer in cells, the border included; at least the title's width and 6
---@param height integer in cells, the border included; at least 2
---@param title string one line
---@param group? integer nil for a frame that a line which ends on it joins, like the border of a box
---@param at? integer the x of the space before the title; default `x + 2`
function Canvas:frame(x, y, width, height, title, group, at)
  local right, bottom = x + width - 1, y + height - 1
  self:line(x, y, right, y, "node", group)
  self:line(x, bottom, right, bottom, "node", group)
  self:line(x, y, x, bottom, "node", group)
  self:line(right, y, right, bottom, "node", group)
  self:text(at or x + 2, y, " " .. title .. " ", "text")
end

---Put the fixed glyph of a shape at `x`, `y`: a part of a box's border that no line changes.
---@private
---@param x integer
---@param y integer
---@param name string a key of SHAPE_GLYPHS or MARK_GLYPHS
function Canvas:fixed(x, y, name)
  local cell = self:cell(x, y, "node")
  cell.kind, cell.glyph = "node", SHAPE_GLYPHS[name] or MARK_GLYPHS[name]
  self.torn = self.torn or (MARK_GLYPHS[name] ~= nil and self.measure.width(cell.glyph) ~= 1)
end

---Fill the cells between two corners, both included, with the fixed glyphs of a line or a bar, along the
---longer side.
---@private
---@param x1 integer
---@param y1 integer
---@param x2 integer
---@param y2 integer
---@param name "line"|"bar"
function Canvas:strip(x1, y1, x2, y2, name)
  local glyph = name .. (x2 - x1 >= y2 - y1 and "_across" or "_down")
  for y = y1, y2 do
    for x = x1, x2 do
      self:fixed(x, y, glyph)
    end
  end
end

---Draw the border of a box whose top left corner is at `x`, `y`. Its straight sides are lines, so
---a line that starts or ends on one joins it (`┬`); its corners and its sides that are not
---straight are fixed glyphs, which a line that ends on them leaves as they are:
---
---    rect      round     stadium   subroutine  cylinder  circle    rhombus   hexagon
---    ┌───┐     ╭───╮     ╭───╮     ┌┬───┬┐     ╭───╮      ╭─╮      ╱───╲      ╱─╲
---    │ A │     │ A │     ( A )     ││ A ││     ├───┤     ( A )     < A >     < A >
---    └───┘     ╰───╯     ╰───╯     └┴───┴┘     │ A │      ╰─╯      ╲───╱      ╲─╱
---                                              ╰───╯
---
---A circle and a hexagon leave their four corner cells blank. A rhombus and a hexagon have their
---points on the middle row, or the two middle rows, and straight sides above and below them.
---
---A start (`●`), an end (`◉`), a reverse (`✖`) and a highlight (`■`) are one cell. A longer one, a single row or column, has a line through it
---for the edges that meet it: `──◉──`. A bar is a single row or column of thick line. Both stay whole where a
---line ends on them.
---
---An actor is a stick figure, always three cells wide and high:
---
---     ○
---    ─┼─
---    ╱ ╲
---@param x integer
---@param y integer
---@param width integer in cells, the border included; at least 2, at least 5 for a circle or a hexagon, at least 1 for a mark or a bar, 3 for an actor
---@param height integer in cells, the border included; at least 2, at least 3 for a cylinder, at least 1 for a mark or a bar, 3 for an actor
---@param shape? mermaid_text.canvas.Shape default "rect"
function Canvas:box(x, y, width, height, shape)
  local right, bottom = x + width - 1, y + height - 1
  shape = shape or "rect"
  if MARK_GLYPHS[shape] then
    self:strip(x, y, right, bottom, "line")
    self:fixed(x + math.floor((width - 1) / 2), y + math.floor((height - 1) / 2), shape)
    return
  elseif shape == "bar" then
    self:strip(x, y, right, bottom, "bar")
    return
  elseif shape == "actor" then
    self:fixed(x + 1, y, "head")
    self:fixed(x, y + 1, "line_across")
    self:fixed(x + 1, y + 1, "shoulders")
    self:fixed(x + 2, y + 1, "line_across")
    self:fixed(x, y + 2, "rise")
    self:fixed(x + 2, y + 2, "fall")
    return
  end
  if shape == "rect" or shape == "subroutine" then
    self:line(x, y, right, y, "node")
    self:line(x, bottom, right, bottom, "node")
    self:line(x, y, x, bottom, "node")
    self:line(right, y, right, bottom, "node")
    if shape == "subroutine" then
      self:line(x + 1, y, x + 1, bottom, "node")
      self:line(right - 1, y, right - 1, bottom, "node")
    end
    return
  end
  -- Corners inset by a cell for a circle and a hexagon, whose sides then start a row lower.
  local inset = (shape == "circle" or shape == "hexagon") and 1 or 0
  local slanted = shape == "rhombus" or shape == "hexagon"
  local round_sides = shape == "stadium" or shape == "circle"
  self:line(x + inset, y, right - inset, y, "node")
  self:line(x + inset, bottom, right - inset, bottom, "node")
  if not round_sides then
    self:line(x, y + inset, x, bottom - inset, "node")
    self:line(right, y + inset, right, bottom - inset, "node")
  end
  if shape == "cylinder" then
    self:line(x, y + 1, right, y + 1, "node")
  end
  self:fixed(x + inset, y, slanted and "rise" or "top_left")
  self:fixed(right - inset, y, slanted and "fall" or "top_right")
  self:fixed(x + inset, bottom, slanted and "fall" or "bottom_left")
  self:fixed(right - inset, bottom, slanted and "rise" or "bottom_right")
  local middle_first, middle_last = math.floor((height - 1) / 2), math.ceil((height - 1) / 2)
  for row = 1, height - 2 do
    if round_sides then
      self:fixed(x, y + row, "round_left")
      self:fixed(right, y + row, "round_right")
    elseif slanted and (row == middle_first or row == middle_last) then
      self:fixed(x, y + row, "point_left")
      self:fixed(right, y + row, "point_right")
    end
  end
end

---Put `glyph` at `x`, `y`: a part of a chart.
---@private
---@param x integer
---@param y integer
---@param glyph string
function Canvas:plot(x, y, glyph)
  local cell = self:cell(x, y, "node")
  cell.kind, cell.glyph = "node", glyph
  self.torn = self.torn or self.measure.width(glyph) ~= 1
end

---Draw a meter, the bar of a chart, from `x`, `y` on: full cells, and a block of some eighths of a cell for the rest. It is
---exact to an eighth, or to a quarter when it grows down or to the left, and at least an eighth long when `length` is
---more than 0.
---@param x integer
---@param y integer
---@param length number in cells
---@param series? integer from 1 on, which chooses the fill; default 1, `█`
---@param direction? mermaid_text.canvas.Direction the way it grows; default "right"
---@return integer cells it takes
function Canvas:meter(x, y, length, series, direction)
  if length <= 0 then
    return 0
  end
  direction = direction or "right"
  local eighths = math.max(math.floor(length * 8 + 0.5), 1)
  local full, part = math.floor(eighths / 8), eighths % 8
  local fill = FILL_GLYPHS[((series or 1) - 1) % #FILL_GLYPHS + 1]
  local cells = full + (part > 0 and 1 or 0)
  local step = STEPS[direction]
  for at = 0, cells - 1 do
    self:plot(x + at * step[1], y + at * step[2], at == full and PART_GLYPHS[direction][part] or fill)
  end
  return cells
end

---Draw a point of a line chart, over what is there.
---@param x integer
---@param y integer
---@param series integer from 1 on, which chooses the mark
function Canvas:point(x, y, series)
  self:plot(x, y, POINT_GLYPHS[(series - 1) % #POINT_GLYPHS + 1])
end

---Take the fixed glyph at `x`, `y` away, so that a line drawn there shows.
---@param x integer
---@param y integer
function Canvas:uncover(x, y)
  local cell = self.rows[y] and self.rows[y][x]
  if cell then
    cell.kind, cell.glyph = "edge", nil
  end
end

---Write `text` from `x`, `y` to the right. A character two cells wide takes two cells.
---@param x integer
---@param y integer
---@param text string one line
---@param kind mermaid_text.canvas.Kind
function Canvas:text(x, y, text, kind)
  for _, char in ipairs(self.measure.chars(text)) do
    local width = self.measure.width(char)
    if width > 0 then
      local cell = self:cell(x, y, kind)
      cell.kind, cell.glyph = kind, char
      for filler = 1, width - 1 do
        local next_cell = self:cell(x + filler, y, kind)
        next_cell.kind, next_cell.glyph = kind, ""
      end
      x = x + width
    elseif x > 0 then
      -- A combining character belongs to the cell before it, a blank one at the start of a text. A
      -- line there stays as it is.
      local before = self:cell(x - 1, y, kind)
      if before.glyph or before.mask == 0 then
        before.glyph = (before.glyph or " ") .. char
      end
    end
  end
end

---Write the title of the diagram on new rows above all that is drawn. Its lines are placed from the last to the first,
---each centered over the drawing with the lines below it. A line wider than that moves all below it to the right, to its
---middle. Call it once, with the whole title, and last: every call moves all that is drawn, so its coordinates change.
---@param title string|string[] one line, or the lines from the top
function Canvas:title(title)
  local lines = type(title) == "string" and { title } or title --[[@as string[] ]]
  local count = #lines
  local width = self:width()
  -- How far the drawing moves to the right in all, and by the index of a line, how far it had moved when that line was
  -- written. The lines are written above row 0, and everything moves to its place once, at the end.
  local shift = 0
  ---@type table<integer, integer>
  local shift_at = {}
  for index = count, 1, -1 do
    local spare = width - self.measure.width(lines[index])
    local step = math.max(math.floor(-spare / 2), 0)
    local y = index - 1 - count
    self:text(math.max(math.floor(spare / 2), 0), y, lines[index], "text")
    shift = shift + step
    shift_at[index] = shift
    width = math.max(width + step, (self.ends[y] or -1) + 1)
  end
  ---@type table<integer, table<integer, mermaid_text.canvas.Cell>>, table<integer, integer>
  local rows, ends = {}, {}
  for y, row in pairs(self.rows) do
    local by = shift - (shift_at[y + count + 1] or 0)
    local moved = {}
    for x, cell in pairs(row) do
      moved[x + by] = cell
    end
    rows[y + count], ends[y + count] = moved, self.ends[y] + by
  end
  self.rows, self.ends, self.last_row = rows, ends, self.last_row + count
end

---Put the drawing of `other` at `x`, `y`, where nothing may be drawn yet, nor be drawn over it later. It takes the cells
---of `other`, which must not be used any more.
---@param x integer
---@param y integer
---@param other mermaid_text.Canvas
function Canvas:put(x, y, other)
  for from_y, cells in pairs(other.rows) do
    local row = self.rows[y + from_y] or {}
    self.rows[y + from_y] = row
    for from_x, cell in pairs(cells) do
      row[x + from_x] = cell
    end
    self.ends[y + from_y] = math.max(self.ends[y + from_y] or -1, x + other.ends[from_y])
  end
  self.last_row = math.max(self.last_row, y + other.last_row)
  self.torn = self.torn or other.torn
end

---Put `glyph` at `x`, `y`: a part of a head, over the line there.
---@private
---@param x integer
---@param y integer
---@param glyph string
function Canvas:mark(x, y, glyph)
  local cell = self:cell(x, y, "edge")
  cell.kind, cell.glyph = "edge", glyph
  self.torn = self.torn or self.measure.width(glyph) ~= 1
end

---Whether every head, mark, point and meter drawn takes one screen cell for each of its glyphs. The other glyphs are the ones
---`single_width()` checks.
---@return boolean
function Canvas:fits()
  return not self.torn
end

---Draw a head over the line that ends at `x`, `y`. One of two cells has its second cell on the line,
---behind the first.
---@param x integer
---@param y integer
---@param direction mermaid_text.canvas.Direction where the head points; a circle, a cross and a diamond look the same either way
---@param head? mermaid_text.canvas.Head default "arrow"; "open" is an arrowhead of two strokes (`>`)
function Canvas:arrow(x, y, direction, head)
  local foot = CROWS_FEET[head]
  if not foot then
    self:mark(x, y, HEAD_GLYPHS[head] or (POINTED_GLYPHS[head] or ARROW_GLYPHS)[direction])
    return
  end
  local back_x = direction == "left" and 1 or direction == "right" and -1 or 0
  local back_y = direction == "up" and 1 or direction == "down" and -1 or 0
  self:mark(x, y, FOOT_GLYPHS[foot[1]][direction])
  self:mark(x + back_x, y + back_y, FOOT_GLYPHS[foot[2]][direction])
end

---The glyph of a cell drawn as a line.
---@param cell mermaid_text.canvas.Cell
---@return string|nil
local function line_glyph(cell)
  if cell.kind ~= "node" then
    if cell.style == "thick" then
      return THICK_GLYPHS[cell.mask]
    elseif cell.style == "dotted" and DOTTED_GLYPHS[cell.mask] then
      return DOTTED_GLYPHS[cell.mask]
    end
  end
  if cell.round and ROUND_GLYPHS[cell.mask] then
    return ROUND_GLYPHS[cell.mask]
  end
  return LINE_GLYPHS[cell.mask]
end

---What the cell at `x`, `y` shows.
---@param x integer
---@param y integer
---@return string|nil glyph nil for a blank cell, "" for the second cell of a wide character
---@return mermaid_text.canvas.Kind|nil kind
function Canvas:get(x, y)
  local cell = self.rows[y] and self.rows[y][x]
  if not cell then
    return nil, nil
  end
  return cell.glyph or line_glyph(cell) or " ", cell.kind
end

---The rows of the canvas as runs of cells of one kind, for highlighting. A row has no run after
---its last cell, so no trailing spaces.
---@return mermaid_text.canvas.Chunk[][]
function Canvas:chunks()
  local rows = {}
  for y = 0, self.last_row do
    local cells = self.rows[y] or {}
    ---@type mermaid_text.canvas.Chunk[]
    local chunks = {}
    -- The glyphs of the run being read, joined once when it ends: a row of a large diagram has
    -- hundreds of cells.
    ---@type string[]
    local glyphs = {}
    ---@type mermaid_text.canvas.Kind|nil
    local kind
    for x = 0, self.ends[y] or -1 do
      local cell = cells[x]
      local cell_kind = cell and cell.kind or nil
      if #glyphs > 0 and cell_kind ~= kind then
        chunks[#chunks + 1] = { table.concat(glyphs), kind }
        glyphs = {}
      end
      kind = cell_kind
      glyphs[#glyphs + 1] = cell and (cell.glyph or line_glyph(cell) or " ") or " "
    end
    if #glyphs > 0 then
      chunks[#chunks + 1] = { table.concat(glyphs), kind }
    end
    rows[y + 1] = chunks
  end
  return rows
end

---The rows of the canvas as text, without trailing spaces.
---@param chunks? mermaid_text.canvas.Chunk[][] what `chunks()` returned, when the caller has it
---@return string[]
function Canvas:lines(chunks)
  local lines = {}
  for y, row in ipairs(chunks or self:chunks()) do
    local parts = {}
    for index, chunk in ipairs(row) do
      parts[index] = chunk[1]
    end
    lines[y] = table.concat(parts)
  end
  return lines
end

---The number of screen columns of the widest row.
---@return integer
function Canvas:width()
  local width = 0
  for _, cells in pairs(self.ends) do
    width = math.max(width, cells + 1)
  end
  return width
end

---The number of rows.
---@return integer
function Canvas:height()
  return self.last_row + 1
end

return M
