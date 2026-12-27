-- A reader of drawn flowcharts for the specs (tests/test_mermaid_layout.lua,
-- tests/test_mermaid_docs.lua): it reads the edges back from a drawing, and finds what is wrong
-- with the drawing of a graph. Not a spec itself.

-- Interpreted like the modules that draw (see lua/mermaid_text/layout.lua): compiled, the reader
-- hits the same LuaJIT problem, and may find faults in good drawings.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Graph = require("mermaid_text.graph")
local layout = require("mermaid_text.layout")
local neovim = require("tests.neovim_measure")

local M = {}

-- What a line glyph connects to, to read a drawing back: normal, thick and dotted lines.
local SIDES = {
  ["│"] = { "up", "down" },
  ["─"] = { "left", "right" },
  ["┌"] = { "down", "right" },
  ["┐"] = { "down", "left" },
  ["└"] = { "up", "right" },
  ["┘"] = { "up", "left" },
  ["├"] = { "up", "down", "right" },
  ["┤"] = { "up", "down", "left" },
  ["┬"] = { "down", "left", "right" },
  ["┴"] = { "up", "left", "right" },
  ["┼"] = { "up", "down", "left", "right" },
  ["┃"] = { "up", "down" },
  ["━"] = { "left", "right" },
  ["┏"] = { "down", "right" },
  ["┓"] = { "down", "left" },
  ["┗"] = { "up", "right" },
  ["┛"] = { "up", "left" },
  ["┣"] = { "up", "down", "right" },
  ["┫"] = { "up", "down", "left" },
  ["┳"] = { "down", "left", "right" },
  ["┻"] = { "up", "left", "right" },
  ["╋"] = { "up", "down", "left", "right" },
  ["┆"] = { "up", "down" },
  ["┄"] = { "left", "right" },
}
-- The style a glyph shows; corners and junctions of normal glyphs are also those of dotted lines.
local STYLES = { ["│"] = "normal", ["─"] = "normal", ["┆"] = "dotted", ["┄"] = "dotted" }
for _, glyph in ipairs({ "┃", "━", "┏", "┓", "┗", "┛", "┣", "┫", "┳", "┻", "╋" }) do
  STYLES[glyph] = "thick"
end
-- The heads of one cell: those that point somewhere, by where, and those that look the same every way.
local POINTED = {
  arrow = { up = "▲", down = "▼", left = "◄", right = "►" },
  triangle = { up = "△", down = "▽", left = "◁", right = "▷" },
  open = { up = "^", down = "v", left = "<", right = ">" },
}
local ROUND = { ["○"] = "circle", ["×"] = "cross", ["◆"] = "diamond", ["◇"] = "hollow_diamond" }
-- The parts of a crow's foot: a bar across a line that runs up and down or left and right.
local BARS = { up = "┿", down = "┿", left = "╂", right = "╂" }
-- Every glyph a head may have.
local HEADS = { ["┿"] = true, ["╂"] = true }
for glyph in pairs(ROUND) do
  HEADS[glyph] = true
end
for _, glyphs in pairs(POINTED) do
  for _, glyph in pairs(glyphs) do
    HEADS[glyph] = true
  end
end
-- How the heads are written in an edge key, at the start and at the end of an edge.
local TAIL_MARKS = { arrow = "<", circle = "o-", cross = "x-" }
local HEAD_MARKS = { arrow = ">", circle = "o", cross = "x" }
local STEP = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }
local BACK = { up = "down", down = "up", left = "right", right = "left" }

-- The glyph of the top left corner of each shape, and how far it is inset.
local CORNERS = {
  rect = { "┌", 0 },
  subroutine = { "┌", 0 },
  round = { "╭", 0 },
  stadium = { "╭", 0 },
  cylinder = { "╭", 0 },
  circle = { "╭", 1 },
  rhombus = { "╱", 0 },
  hexagon = { "╱", 1 },
}
-- The glyphs of the shapes without an outline.
local MARKS = { start = "●", ["end"] = "◉" }

local function connects(glyph, side)
  return SIDES[glyph] ~= nil and vim.tbl_contains(SIDES[glyph], side)
end

-- Whether a line leaves the cell `glyph` of `box` on `side`, where `next_glyph` is: from a straight part of the
-- border, which it joins, or from a fixed part of a shape, which it ends on. So does a line from a bar or a
-- mark, whose own line ends at the end of it.
local function line_leaves(box, glyph, next_glyph, side)
  if glyph and (box.shape == "bar" or MARKS[box.shape] or not SIDES[glyph]) then
    return connects(next_glyph, BACK[side])
  end
  return connects(glyph, side)
end

local function box_at(boxes, x, y)
  for _, box in ipairs(boxes) do
    if x >= box.x and x < box.x + box.width and y >= box.y and y < box.y + box.height then
      return box
    end
  end
  return nil
end

-- Whether `x`, `y` is on the border of `frame`.
local function on_border(frame, x, y)
  local right, bottom = frame.x + frame.width - 1, frame.y + frame.height - 1
  local inside = x >= frame.x and x <= right and y >= frame.y and y <= bottom
  return inside and (x == frame.x or x == right or y == frame.y or y == bottom)
end

-- The box at `x`, `y`, or the frame whose border is there: what a line may end at.
local function end_at(boxes, frames, x, y)
  local box = box_at(boxes, x, y)
  if box then
    return box
  end
  for _, frame in ipairs(frames or {}) do
    if on_border(frame, x, y) then
      return frame
    end
  end
  return nil
end

-- How an edge reads: "A>B" for an arrow from A to B, "A-oB" and "A-xB" for a circle and a cross
-- at B, "A-B" for no head, "A<>B", "Ao-oB" and "Ax-xB" for a head at both ends (whose nodes are
-- then in sorted order, as for no head), "A-{triangle}B" for the other heads, " thick" or " dotted"
-- after it for those lines, and its label in quotes after that, its lines joined by "<br>": 'A>B "yes"'.
-- The text of an end is in brackets after its node: "A(1)>B(0..*)". An edge with a head at its start only
-- reads as the one the other way with a head at its end: the two look the same.
function M.edge_key(from, to, tail, head, line, label, tail_text, head_text)
  local function ends(a, b, a_head, b_head, a_text, b_text)
    local mark
    if a_head then
      mark = (TAIL_MARKS[a_head] or ("{%s}-"):format(a_head)) .. (HEAD_MARKS[b_head] or ("{%s}"):format(b_head))
    elseif b_head then
      mark = b_head == "arrow" and ">" or "-" .. (HEAD_MARKS[b_head] or ("{%s}"):format(b_head))
    else
      mark = "-"
    end
    return a .. (a_text and ("(%s)"):format(a_text) or "") .. mark .. b .. (b_text and ("(%s)"):format(b_text) or "")
  end
  local key
  if head and not tail then
    key = ends(from, to, tail, head, tail_text, head_text)
  elseif tail and not head then
    key = ends(to, from, head, tail, head_text, tail_text)
  else
    local there, back =
      ends(from, to, tail, head, tail_text, head_text), ends(to, from, head, tail, head_text, tail_text)
    if from == to then
      key = there < back and there or back
    else
      key = from < to and there or back
    end
  end
  if line and line ~= "normal" then
    key = key .. " " .. line
  end
  if label then
    key = key .. (' "%s"'):format(type(label) == "table" and table.concat(label, "<br>") or label)
  end
  return key
end

-- The cells of the label that has a cell at `x`, `y`: the cells of kind "text" that touch it, or
-- touch one that does, also at a corner. The lines of a label are next to each other, and two
-- labels never are. The title of a frame, on its border, is no part of a label.
local function label_cells(canvas, x, y, frames)
  local cells, queue = {}, { { x, y } }
  cells[x .. "," .. y] = { x, y }
  while #queue > 0 do
    local cell = table.remove(queue)
    for dx = -1, 1 do
      for dy = -1, 1 do
        local nx, ny = cell[1] + dx, cell[2] + dy
        local key = nx .. "," .. ny
        if not cells[key] and select(2, canvas:get(nx, ny)) == "text" and not end_at({}, frames, nx, ny) then
          cells[key] = { nx, ny }
          queue[#queue + 1] = { nx, ny }
        end
      end
    end
  end
  return cells
end

-- The text of a label as its cells show it: its rows, top to bottom, each trimmed, joined by "<br>".
local function label_text(canvas, cells)
  local rows = {}
  for _, cell in pairs(cells) do
    local row = rows[cell[2]] or { first = cell[1], last = cell[1] }
    row.first, row.last = math.min(row.first, cell[1]), math.max(row.last, cell[1])
    rows[cell[2]] = row
  end
  local ys = vim.tbl_keys(rows)
  table.sort(ys)
  local lines = {}
  for index, y in ipairs(ys) do
    local glyphs = {}
    for x = rows[y].first, rows[y].last do
      glyphs[#glyphs + 1] = canvas:get(x, y) or " "
    end
    lines[index] = vim.trim(table.concat(glyphs))
  end
  return table.concat(lines, "<br>")
end

-- The head next to a box or a frame at `x`, `y`, whose line goes on to `side`, and its cells; nil for
-- none. A head that points another way than at the box is none.
local function head_at(canvas, x, y, side)
  local near, kind = canvas:get(x, y)
  if kind ~= "edge" then
    return nil, 0
  end
  local far = canvas:get(x + STEP[side][1], y + STEP[side][2])
  local bar = BARS[side]
  -- The toes spread towards the box: they are an open arrowhead that points away from it.
  local many = near == POINTED.open[side]
  if (many or near == bar) and (far == bar or far == "○") then
    if many then
      return far == bar and "one_or_more" or "zero_or_more", 2
    end
    return far == bar and "one" or "zero_or_one", 2
  end
  for name, glyphs in pairs(POINTED) do
    if near == glyphs[BACK[side]] then
      return name, 1
    end
  end
  return ROUND[near], ROUND[near] and 1 or 0
end

-- The edges a reader finds in a drawing, as a sorted list of edge keys (see edge_key()), and how many
-- times each was found: once from either end, so twice for each edge drawn with its own line. A line
-- is followed from each place it leaves the border of a box, and from each head next to a box:
-- along the line, through its junctions but never back towards the side of the box it left,
-- over the lines of other edges it crosses, through the text of a label it runs into, to the
-- heads it ends in and the borders of the boxes it joins. The style is that of the glyphs passed:
-- "corners" for a line that is only corners and junctions. The label is the one the way to an end
-- passed through. An end that is neither a head nor a border is reported as an edge to "?", and
-- so is a way through two labels, or a second way from one line to the same
-- box or frame that ends in another cell; and so is a line that turns back but is no self-loop. The frames of subgraphs (`frames`, optional) are ends too: a
-- line that joins the border of a frame, or a head next to it that points at it, is an edge to
-- or from the subgraph; a line that crosses a border passes over it. A line without a junction that
-- comes back to the side of the box it left is a self-loop. The text of an end is the one to the right of
-- a line that runs up or down, on the row next to the box, a blank cell between; on a line that runs left
-- or right, the one right after the head, or after one cell of the line when it has no head.
function M.read_edges(canvas, boxes, frames)
  local found = {}
  local function add(key)
    found[key] = (found[key] or 0) + 1
  end
  -- What is at the end of a line next to a box or a frame, its first cell at `x`, `y` and the line going on
  -- to `side`: its head and its text, and the cell the line goes on from after them.
  local function read_end(x, y, side)
    local head, length = head_at(canvas, x, y, side)
    local step = STEP[side]
    local text
    if side == "up" or side == "down" then
      if select(2, canvas:get(x + 2, y)) == "text" and select(2, canvas:get(x + 1, y)) ~= "text" then
        text = label_text(canvas, label_cells(canvas, x + 2, y, frames))
      end
      return head, text, x + step[1] * length, y + step[2] * length
    end
    local after = x + step[1] * math.max(length, 1)
    if select(2, canvas:get(after, y)) == "text" then
      text = label_text(canvas, label_cells(canvas, after, y, frames))
      while select(2, canvas:get(after, y)) == "text" do
        after = after + step[1]
      end
      return head, text, after, y
    end
    return head, nil, x + step[1] * length, y
  end
  -- Whether a line that runs to `side` ends in the cells from `x`, `y` on: in a head next to a box or a
  -- frame, or, when `bare`, in a last cell of line that joins one. Gives the box, and the last cell.
  local function ends_at(x, y, side, bare)
    for length = 1, 2 do
      local near_x, near_y = x + STEP[side][1] * (length - 1), y + STEP[side][2] * (length - 1)
      local border_x, border_y = near_x + STEP[side][1], near_y + STEP[side][2]
      if select(2, canvas:get(border_x, border_y)) == "node" then
        local box = end_at(boxes, frames, border_x, border_y)
        local _, cells = head_at(canvas, near_x, near_y, BACK[side])
        if box and (cells == length or (bare and length == 1 and connects(canvas:get(x, y), side))) then
          return box, near_x, near_y
        end
      end
    end
    return nil
  end
  local function follow(x, y, side, out, walk, label)
    local glyph, kind = canvas:get(x, y)
    if kind == "node" then
      -- The border of the box, or of the frame, at the other end of a line without a head there.
      local box = end_at(boxes, frames, x, y)
      local _, text = read_end(x - STEP[side][1], y - STEP[side][2], BACK[side])
      walk.ends[#walk.ends + 1] = { box and box.id or "?", nil, label, text }
      return
    end
    if kind == "text" then
      local after = x
      while (side == "left" or side == "right") and select(2, canvas:get(after, y)) == "text" do
        after = after + STEP[side][1]
      end
      local box, near_x, near_y = ends_at(after, y, side, true)
      if after ~= x and box then
        -- The text of the end the line comes to.
        local head, text = read_end(near_x, near_y, BACK[side])
        walk.ends[#walk.ends + 1] = { box.id, head, label, text }
        return
      end
      if label then
        walk.ends[#walk.ends + 1] = { "?", nil, label }
        return
      end
      -- A label on the line: the line goes on after its text, on the same row or column.
      local text = label_text(canvas, label_cells(canvas, x, y, frames))
      repeat
        x, y = x + STEP[side][1], y + STEP[side][2]
      until select(2, canvas:get(x, y)) ~= "text"
      return follow(x, y, side, out, walk, text)
    end
    if HEADS[glyph] then
      local box, near_x, near_y = ends_at(x, y, side)
      if box then
        local head, text = read_end(near_x, near_y, BACK[side])
        walk.ends[#walk.ends + 1] = { box.id, head, label, text }
      else
        walk.ends[#walk.ends + 1] = { "?", nil, label }
      end
      return
    end
    if not connects(glyph, BACK[side]) then
      if kind ~= "edge" then
        walk.ends[#walk.ends + 1] = { "?", nil, label }
        return
      end
      -- A line of another edge: this one passes over it.
      return follow(x + STEP[side][1], y + STEP[side][2], side, out, walk, label)
    end
    if walk.seen[x .. "," .. y] then
      return
    end
    walk.seen[x .. "," .. y] = true
    if STYLES[glyph] then
      walk.styles[STYLES[glyph]] = true
    end
    for _, next_side in ipairs(SIDES[glyph]) do
      if next_side ~= BACK[side] and next_side ~= BACK[out] then
        follow(x + STEP[next_side][1], y + STEP[next_side][2], next_side, out, walk, label)
      end
    end
  end
  -- Whether the line through `x`, `y` passes over something there: the border of a frame, or a line
  -- that goes on at either side of it.
  local function crosses(x, y, glyph)
    for _, frame in ipairs(frames or {}) do
      if on_border(frame, x, y) then
        return true
      end
    end
    for side, step in pairs(STEP) do
      local next_glyph, kind = canvas:get(x + step[1], y + step[2])
      if not connects(glyph, side) and kind == "edge" and connects(next_glyph, BACK[side]) then
        return true
      end
    end
    return false
  end
  -- Follow the line that starts next to `box` on `side` as a self-loop: around its corners, back to
  -- `box` on the same side. Returns what it ends in there, or nil for another line: one with a
  -- junction, through two labels, that crosses a line or a frame, or that ends elsewhere: a loop has
  -- room of its own.
  local function read_loop(box, x, y, out)
    local side, styles, label = out, {}, nil
    -- The end of the loop, its last cell at `end_x`, `end_y`.
    local function finish(end_x, end_y)
      local reached = box_at(boxes, end_x + STEP[side][1], end_y + STEP[side][2])
      -- By its id, as the cells of an actor are boxes of their own (see with_actors()).
      if side ~= BACK[out] or not reached or reached.id ~= box.id then
        return nil
      end
      local head, text = read_end(end_x, end_y, BACK[side])
      return { head = head, label = label, text = text, styles = vim.tbl_keys(styles) }
    end
    -- A line of so many cells goes round in a circle.
    for _ = 1, 10000 do
      local glyph, kind = canvas:get(x, y)
      if kind == "node" then
        return finish(x - STEP[side][1], y - STEP[side][2])
      elseif kind == "text" then
        local text = label_text(canvas, label_cells(canvas, x, y, frames))
        while select(2, canvas:get(x + STEP[side][1], y + STEP[side][2])) == "text" do
          x, y = x + STEP[side][1], y + STEP[side][2]
        end
        local reached, near_x, near_y = ends_at(x + STEP[side][1], y + STEP[side][2], side, true)
        if reached and (side == "left" or side == "right") then
          return finish(near_x, near_y)
        end
        if label then
          return nil
        end
        label = text
      elseif HEADS[glyph] then
        local reached, near_x, near_y = ends_at(x, y, side)
        return reached and finish(near_x, near_y)
      elseif kind ~= "edge" then
        return nil
      elseif connects(glyph, BACK[side]) then
        if #SIDES[glyph] ~= 2 or crosses(x, y, glyph) then
          return nil
        end
        if STYLES[glyph] then
          styles[STYLES[glyph]] = true
        end
        side = SIDES[glyph][1] == BACK[side] and SIDES[glyph][2] or SIDES[glyph][1]
      else
        return nil
      end
      x, y = x + STEP[side][1], y + STEP[side][2]
    end
    return nil
  end
  -- The style of a line, by the styles of its glyphs. A line of corners only is normal or dotted, as
  -- there are no dotted corners.
  local function style_of(styles)
    return #styles == 0 and "corners" or #styles == 1 and styles[1] or "mixed"
  end
  -- Follow the line that starts next to `box` on `side`, its first cell at `x`, `y`, and record what it
  -- leads to.
  local function walk_from(box, x, y, side)
    local tail, tail_text
    tail, tail_text, x, y = read_end(x, y, side)
    local loop = read_loop(box, x, y, side)
    if loop then
      add(M.edge_key(box.id, box.id, tail, loop.head, style_of(loop.styles), loop.label, tail_text, loop.text))
      return
    end
    local walk = { ends = {}, seen = {}, styles = {} }
    follow(x, y, side, side, walk)
    local line = style_of(vim.tbl_keys(walk.styles))
    -- A line that turns back and is no self-loop.
    if #walk.ends == 0 then
      add(box.id .. ">?")
    end
    local reached = {}
    for _, item in ipairs(walk.ends) do
      local to, head, label, text = item[1], item[2], item[3], item[4]
      -- Two ways to one end: two edges between the same nodes that share a part of their lines.
      local shared = reached[to]
      reached[to] = true
      if to == "?" or shared then
        add(box.id .. ">?")
      else
        add(M.edge_key(box.id, to, tail, head, line, label, tail_text, text))
      end
    end
  end
  for _, frame in ipairs(frames or {}) do
    local right, bottom = frame.x + frame.width - 1, frame.y + frame.height - 1
    for y = frame.y, bottom do
      for x = frame.x, right do
        -- The side of the border the cell is on, which faces out of the frame; not a corner.
        local side = (y == frame.y and x > frame.x and x < right) and "up"
          or (y == bottom and x > frame.x and x < right) and "down"
          or (x == frame.x and y > frame.y and y < bottom) and "left"
          or (x == right and y > frame.y and y < bottom) and "right"
          or nil
        local glyph, kind = canvas:get(x, y)
        if side and kind == "node" then
          local nx, ny = x + STEP[side][1], y + STEP[side][2]
          if connects(glyph, side) or head_at(canvas, nx, ny, side) then
            walk_from(frame, nx, ny, side)
          end
        end
      end
    end
  end
  for _, box in ipairs(boxes) do
    for y = box.y, box.y + box.height - 1 do
      for x = box.x, box.x + box.width - 1 do
        local glyph = canvas:get(x, y)
        for side, step in pairs(STEP) do
          local nx, ny = x + step[1], y + step[2]
          if
            not box_at(boxes, nx, ny)
            and not (box.within and box_at({ box.within }, nx, ny) and (step[1] ~= 0) ~= box.along)
          then
            local next_glyph = canvas:get(nx, ny)
            -- Or from a head that points at the box.
            if line_leaves(box, glyph, next_glyph, side) or head_at(canvas, nx, ny, side) then
              walk_from(box, nx, ny, side)
            end
          end
        end
      end
    end
  end
  local edges = vim.tbl_keys(found)
  table.sort(edges)
  return edges, found
end

-- The drawing of `canvas` as it is shown: its cells read back from the rows it gives out, not
-- from the cells the layout drew. A cell the rows leave out (one drawn before the first row or
-- column) is not there.
function M.printed(canvas)
  local grid = {}
  for y, chunks in ipairs(canvas:chunks()) do
    local row, x = {}, 0
    for _, chunk in ipairs(chunks) do
      for _, glyph in ipairs(vim.fn.split(chunk[1], "\\zs")) do
        if chunk[2] then
          row[x] = { glyph, chunk[2] }
        end
        x = x + 1
        if vim.api.nvim_strwidth(glyph) == 2 then
          row[x] = { "", chunk[2] }
          x = x + 1
        end
      end
    end
    grid[y - 1] = row
  end
  return {
    get = function(_, x, y)
      local cell = grid[y] and grid[y][x]
      if cell then
        return cell[1], cell[2]
      end
      return nil, nil
    end,
  }
end

-- What a cell of `box` drawn as `shape` is: "border" (a cell of its outline), "blank" (a corner a
-- circle or a hexagon leaves out) or "inside"; and the rectangle its label is in.
local function outline(box, shape)
  local right, bottom = box.x + box.width - 1, box.y + box.height - 1
  local extra_x = shape == "subroutine" and 1 or 0
  local extra_y = shape == "cylinder" and 1 or 0
  local function cell(x, y)
    local inset = shape == "circle" or shape == "hexagon"
    if inset and (x == box.x or x == right) and (y == box.y or y == bottom) then
      return "blank"
    end
    if y == box.y or y == bottom or x == box.x or x == right then
      return "border"
    end
    if x == box.x + extra_x or x == right - extra_x or y == box.y + extra_y then
      return "border"
    end
    return "inside"
  end
  return cell, { box.x + 1 + extra_x, box.y + 1 + extra_y, right - 1 - extra_x, bottom - 1 }
end

-- The labels of edges in a drawing: the text outside the boxes and off the borders of the frames,
-- each label as label_text() reads it, with a cell of it, `{ text, x, y }`, sorted by text.
local function edge_labels(canvas, boxes, frames, width, height)
  local labels, seen = {}, {}
  for y = 0, height - 1 do
    for x = 0, width - 1 do
      local text = select(2, canvas:get(x, y)) == "text"
      if not seen[x .. "," .. y] and text and not box_at(boxes, x, y) and not end_at({}, frames, x, y) then
        local cells = label_cells(canvas, x, y, frames)
        for key in pairs(cells) do
          seen[key] = true
        end
        labels[#labels + 1] = { label_text(canvas, cells), x, y }
      end
    end
  end
  table.sort(labels, function(a, b)
    return a[1] < b[1]
  end)
  return labels
end

-- What is wrong with `box`, drawn for `node`, whose shape has no outline, or nil: not one row or column, not in
-- the glyphs of its shape, or not of kind "node".
local function bare_problem(canvas, node, box)
  if box.width ~= 1 and box.height ~= 1 then
    return ("%s is not a row or a column"):format(box.id)
  end
  local marks = 0
  for y = box.y, box.y + box.height - 1 do
    for x = box.x, box.x + box.width - 1 do
      local glyph, kind = canvas:get(x, y)
      marks = marks + (glyph == MARKS[node.shape] and 1 or 0)
      local bar = box.width > 1 and "━" or "┃"
      local fits = node.shape == "bar" and glyph == bar
        or node.shape ~= "bar" and (glyph == MARKS[node.shape] or SIDES[glyph] ~= nil)
      if kind ~= "node" or not fits then
        return ("%s is drawn with %s"):format(box.id, glyph)
      end
    end
  end
  if node.shape ~= "bar" and marks ~= 1 then
    return ("%s has %d marks"):format(box.id, marks)
  end
  return nil
end

local function meet(a, b)
  return a.x < b.x + b.width and b.x < a.x + a.width and a.y < b.y + b.height and b.y < a.y + a.height
end

-- What is wrong with the box of the note at `index` of `notes`, or nil: it is on a box, another note or the border
-- of a frame, or its border or its text is broken.
local function note_problem(canvas, boxes, frames, notes, index)
  local note = notes[index]
  for _, box in ipairs(boxes) do
    if meet(note, box) then
      return ("a note of %s is on %s"):format(note.id, box.id)
    end
  end
  for other = index + 1, #notes do
    if meet(note, notes[other]) then
      return ("a note of %s is on another note"):format(note.id)
    end
  end
  for y = note.y, note.y + note.height - 1 do
    local glyphs = {}
    for x = note.x, note.x + note.width - 1 do
      local glyph, kind = canvas:get(x, y)
      if on_border(note, x, y) then
        if kind ~= "node" or not SIDES[glyph] or #SIDES[glyph] ~= 2 then
          return ("the border of a note of %s is broken"):format(note.id)
        end
      else
        glyphs[#glyphs + 1] = glyph or " "
      end
      for _, frame in ipairs(frames) do
        if on_border(frame, x, y) then
          return ("a note of %s is on the frame of %s"):format(note.id, frame.id)
        end
      end
    end
    local line = note.text[y - note.y]
    if line and vim.trim(table.concat(glyphs)) ~= vim.trim(line) then
      return ("a note of %s has the row %s"):format(note.id, table.concat(glyphs))
    end
  end
  return nil
end

-- What is wrong with the texts `drawn`, a sorted list, or nil: they must be `labels`, those of edges, and
-- `ends`, those of the ends of edges. One text may be that of several ends alike: of edges that share the
-- line there.
local function texts_problem(drawn, labels, ends)
  local least, most = {}, {}
  for _, text in ipairs(labels) do
    least[text], most[text] = (least[text] or 0) + 1, (most[text] or 0) + 1
  end
  local once = {}
  for _, text in ipairs(ends) do
    most[text] = (most[text] or 0) + 1
    if not once[text] then
      once[text] = true
      least[text] = (least[text] or 0) + 1
    end
  end
  local counts = {}
  for _, text in ipairs(drawn) do
    counts[text] = (counts[text] or 0) + 1
  end
  for text in pairs(vim.tbl_extend("keep", {}, counts, most)) do
    local count = counts[text] or 0
    if count < (least[text] or 0) or count > (most[text] or 0) then
      local expected = vim.list_extend(vim.list_extend({}, labels), ends)
      table.sort(expected)
      return ("%s, not %s"):format(vim.inspect(drawn), vim.inspect(expected))
    end
  end
  return nil
end

-- The direction of what is directly in `subgraph`: its own, or the one around it; of the graph for nil.
local function direction_in(graph, subgraph)
  while subgraph do
    if subgraph.direction then
      return subgraph.direction
    end
    subgraph = subgraph.parent
  end
  return graph.direction
end

-- The names of the fields of a box along the axis its notes, and the regions around it, are on, and along the
-- other one, in a part of a drawing with the direction `direction`.
local function cross_axes(direction)
  if direction == "TB" or direction == "BT" then
    return "x", "width", "y", "height"
  end
  return "y", "height", "x", "width"
end

-- The cells of the dotted line between `first` and `last`, a box and a note or two notes in the order they are in
-- along the axis of the notes, and its place on the other axis; or nil when none joins them.
local function note_join(direction, canvas, first, last)
  local at, size, across, breadth = cross_axes(direction)
  local from, to = first[at] + first[size], last[at] - 1
  local low = math.max(first[across], last[across])
  local high = math.min(first[across] + first[breadth], last[across] + last[breadth]) - 1
  for place = low, high do
    local cells = {}
    for step = from, to do
      local x, y = step, place
      if at == "y" then
        x, y = place, step
      end
      if canvas:get(x, y) == (at == "x" and "┄" or "┆") then
        cells[#cells + 1] = x .. "," .. y
      end
    end
    if #cells == to - from + 1 then
      return cells, place
    end
  end
  return nil
end

-- `canvas` without the notes and the dotted lines that join them; or nil and what is wrong with them: not the
-- notes of the graph, a wrong box (see note_problem()), one on another side of its node, or not joined to what is
-- before it on that side: the box or a note. A line that joins a note meets its border beside its text, not at
-- a corner.
local function without_notes(graph, canvas, boxes, frames, notes)
  local expected, drawn, by_id = {}, {}, {}
  for _, node in ipairs(graph.nodes) do
    for _, note in ipairs(node.notes or {}) do
      expected[#expected + 1] = { node.id, note.side, note.text }
    end
  end
  for index, note in ipairs(notes) do
    drawn[index] = { note.id, note.side, note.text }
  end
  if not vim.deep_equal(drawn, expected) then
    return nil, ("the notes are %s, not %s"):format(vim.inspect(drawn), vim.inspect(expected))
  end
  for _, box in ipairs(boxes) do
    by_id[box.id] = box
  end
  -- What is before the next note of a side of a node.
  local before, erased = {}, {}
  for index, note in ipairs(notes) do
    local err = note_problem(canvas, boxes, frames, notes, index)
    if err then
      return nil, err
    end
    local direction = direction_in(graph, graph:subgraph_of(note.id))
    local at, size, across, breadth = cross_axes(direction)
    local key = note.id .. "\0" .. note.side
    local first, last = before[key] or by_id[note.id], note
    if note.side == "left" then
      first, last = last, first
    end
    if first[at] + first[size] > last[at] then
      return nil, ("a note of %s is not on its %s side"):format(note.id, note.side)
    end
    local joined, place = note_join(direction, canvas, first, last)
    if not joined then
      return nil, ("a note of %s is not joined to it"):format(note.id)
    end
    for _, met in ipairs({ before[key] or note, note }) do
      if place == met[across] or place == met[across] + met[breadth] - 1 then
        return nil, ("a note of %s is joined at a corner"):format(note.id)
      end
    end
    for _, cell in ipairs(joined) do
      erased[cell] = true
    end
    for y = note.y, note.y + note.height - 1 do
      for x = note.x, note.x + note.width - 1 do
        erased[x .. "," .. y] = true
      end
    end
    before[key] = note
  end
  return {
    get = function(_, x, y)
      if not erased[x .. "," .. y] then
        return canvas:get(x, y)
      end
      return nil, nil
    end,
  }
end

-- What is wrong with the regions of `subgraph`, whose frame is `frame`, or nil: the boxes in them are not side by
-- side in the order of the regions, or have no dashed rule from one side of the frame to the other between them.
local function regions_problem(graph, canvas, boxes, frame, subgraph)
  local at, size, across, breadth = cross_axes(direction_in(graph, subgraph))
  local reached = frame[at]
  for index, region in ipairs(subgraph.children) do
    local first, last = math.huge, -math.huge
    for _, box in ipairs(boxes) do
      if Graph.within(graph:subgraph_of(box.id), region) then
        first, last = math.min(first, box[at]), math.max(last, box[at] + box[size] - 1)
      end
    end
    local ruled = index == 1
    for place = reached + 1, first - 1 do
      local whole = true
      for step = frame[across] + 1, frame[across] + frame[breadth] - 2 do
        local x, y = place, step
        if at == "y" then
          x, y = step, place
        end
        local glyph, kind = canvas:get(x, y)
        -- A line that passes over the rule.
        whole = whole and kind == "edge" and (glyph == (at == "x" and "┆" or "┄") or SIDES[glyph] ~= nil)
      end
      ruled = ruled or whole
    end
    if first <= reached or not ruled then
      return ("the region %s of %s is not after a rule"):format(region.id, subgraph.id)
    end
    reached = last
  end
  return nil
end

-- The subgraphs of `graph` that have a frame: all but the regions.
local function framed_subgraphs(graph)
  return vim.tbl_filter(function(subgraph)
    return not subgraph.region
  end, graph.subgraphs)
end

-- What is wrong with the regions of all subgraphs of `graph`, or with the number of the frames, or nil.
local function all_regions_problem(graph, canvas, boxes, frames)
  local framed = framed_subgraphs(graph)
  if #frames ~= #framed then
    return ("%d frames for %d subgraphs"):format(#frames, #framed)
  end
  for index, subgraph in ipairs(framed) do
    local first = subgraph.children[1]
    local err = first and first.region and regions_problem(graph, canvas, boxes, frames[index], subgraph)
    if err then
      return err
    end
  end
  return nil
end

-- What is wrong with the texts in `frame`, drawn for `subgraph`, or nil; `labels` are all of the drawing.
local function frame_labels_problem(graph, subgraph, frame, labels)
  local right, bottom = frame.x + frame.width - 1, frame.y + frame.height - 1
  -- An end inside the frame: a node in the subgraph, or a subgraph nested in it.
  local function within(id)
    local nested = graph:subgraph(id)
    if nested then
      return nested ~= subgraph and Graph.within(nested, subgraph)
    end
    return Graph.within(graph:subgraph_of(id), subgraph)
  end
  local expected, ends, drawn = {}, {}, {}
  for _, edge in ipairs(graph.edges) do
    if edge.label and within(edge.from) and within(edge.to) then
      expected[#expected + 1] = table.concat(edge.label, "<br>")
    end
    if edge.tail_label and within(edge.from) then
      ends[#ends + 1] = edge.tail_label
    end
    if edge.head_label and within(edge.to) then
      ends[#ends + 1] = edge.head_label
    end
  end
  for _, label in ipairs(labels) do
    if label[2] > frame.x and label[2] < right and label[3] > frame.y and label[3] < bottom then
      drawn[#drawn + 1] = label[1]
    end
  end
  local wrong = texts_problem(drawn, expected, ends)
  if wrong then
    return ("the frame of %s holds the labels %s"):format(subgraph.id, wrong)
  end
  return nil
end

-- What is wrong with the frames of the subgraphs of `graph`, or nil: a frame whose border is
-- broken or has not its title on its top side, a box inside a frame it is not in or outside one it
-- is in, or on a frame's border or next to it; a frame that is not inside the frame of the
-- subgraph it is nested in, or that overlaps another one; the label of an edge inside a frame
-- that does not hold both ends of the edge, or outside one that does, or the text of an end not where the
-- end is.
local function frame_problem(graph, canvas, boxes, frames, labels)
  local by_id = {}
  for _, frame in ipairs(frames) do
    by_id[frame.id] = frame
  end
  -- Whether `a` holds `b` with a blank cell at least between their borders.
  local function holds(a, b)
    return b.x >= a.x + 2
      and b.y >= a.y + 2
      and b.x + b.width <= a.x + a.width - 2
      and b.y + b.height <= a.y + a.height - 2
  end
  local function apart(a, b)
    return a.x + a.width <= b.x or b.x + b.width <= a.x or a.y + a.height <= b.y or b.y + b.height <= a.y
  end
  local framed = framed_subgraphs(graph)
  for _, subgraph in ipairs(framed) do
    local frame = by_id[subgraph.id]
    if not frame then
      return ("the subgraph %s has no frame"):format(subgraph.id)
    end
    local right, bottom = frame.x + frame.width - 1, frame.y + frame.height - 1
    local corners = { [frame.x .. "," .. frame.y] = "┌", [right .. "," .. frame.y] = "┐" }
    corners[frame.x .. "," .. bottom], corners[right .. "," .. bottom] = "└", "┘"
    local top = {}
    for y = frame.y, bottom do
      for x = frame.x, right do
        if on_border(frame, x, y) then
          local glyph, kind = canvas:get(x, y)
          local corner = corners[x .. "," .. y]
          if corner and (glyph ~= corner or kind ~= "node") then
            return ("the corner of the frame of %s is %s"):format(subgraph.id, glyph)
          elseif y == frame.y then
            top[#top + 1] = glyph or " "
          end
          if kind == nil or (kind == "text" and y ~= frame.y) then
            return ("the border of the frame of %s is broken"):format(subgraph.id)
          end
        end
      end
    end
    local title = table.concat(subgraph.title, " ")
    if not table.concat(top):find("─ " .. vim.pesc(title) .. " ─") then
      return ("the frame of %s has the top %s"):format(subgraph.id, table.concat(top))
    end
    for _, box in ipairs(boxes) do
      local member = Graph.within(graph:subgraph_of(box.id), subgraph)
      if member and not holds(frame, box) then
        return ("%s is not inside the frame of %s"):format(box.id, subgraph.id)
      elseif not member and not apart(frame, box) then
        return ("%s is on the frame of %s"):format(box.id, subgraph.id)
      end
    end
    for _, other in ipairs(framed) do
      local other_frame = by_id[other.id]
      if other ~= subgraph and Graph.within(other, subgraph) then
        if not holds(frame, other_frame) then
          return ("the frame of %s is not inside the frame of %s"):format(other.id, subgraph.id)
        end
      elseif other ~= subgraph and not Graph.within(subgraph, other) and not apart(frame, other_frame) then
        return ("the frames of %s and %s overlap"):format(subgraph.id, other.id)
      end
    end
    local labels_err = frame_labels_problem(graph, subgraph, frame, labels)
    if labels_err then
      return labels_err
    end
  end
  return nil
end

-- What is wrong with the edges read from a drawing, or nil; `expected` has how many edges of the
-- graph have each key.
local function edges_problem(canvas, boxes, frames, expected)
  local read, found = M.read_edges(canvas, boxes, frames)
  local known, corners = {}, {}
  for _, key in ipairs(read) do
    local base, rest = key:match("^(.-) corners(.*)$")
    if base then
      corners[#corners + 1] = { base .. rest, base .. " dotted" .. rest, found[key] }
    else
      known[key] = found[key]
    end
  end
  -- A line of corners only is the dotted edge or the normal one, whichever was not found yet.
  for _, item in ipairs(corners) do
    local normal, dotted, count = item[1], item[2], item[3]
    local missing = math.max(2 * (expected[dotted] or 0) - (known[dotted] or 0), 0)
    local taken = math.min(missing, count)
    if taken > 0 then
      known[dotted] = (known[dotted] or 0) + taken
    end
    if count > taken then
      known[normal] = (known[normal] or 0) + count - taken
    end
  end
  -- Each edge is found from both of its ends.
  local function list(counts, times)
    local items = {}
    for key, count in pairs(counts) do
      items[#items + 1] = ("%s (%d)"):format(key, count * times)
    end
    table.sort(items)
    return table.concat(items, " ")
  end
  local drawn_edges, graph_edges = list(known, 1), list(expected, 2)
  if drawn_edges ~= graph_edges then
    return ("the drawing has the ends of edges %s, the graph %s"):format(drawn_edges, graph_edges)
  end
  return nil
end

-- What is wrong with the inside of `box`, drawn for `node`, which has a label only, or nil.
local function label_problem(canvas, node, box, area)
  local inside = {}
  for y = area[2], area[4] do
    local row = {}
    for x = area[1], area[3] do
      row[#row + 1] = canvas:get(x, y) or " "
    end
    inside[#inside + 1] = vim.trim(table.concat(row))
  end
  if vim.trim(table.concat(inside, "\n")) ~= vim.trim(table.concat(node.label, "\n")) then
    return ("the label of %s is not in its box"):format(box.id)
  end
  return nil
end

-- What is wrong with the inside of `box`, drawn for `node`, which has compartments, or nil: the title,
-- the rules and the rows of its sections are not in their places, or not of their kind. The columns of a
-- row are read as words with spaces between them, and a rule as "-".
local function sections_problem(canvas, node, box, area)
  local expected = {}
  for _, line in ipairs(node.label) do
    expected[#expected + 1] = "node " .. line
  end
  for _, section in ipairs(node.sections) do
    if #section.rows > 0 or section.keep_empty then
      expected[#expected + 1] = "-"
      for _, row in ipairs(section.rows) do
        expected[#expected + 1] = vim.trim((("text " .. table.concat(row, " ")):gsub("%s+", " ")))
      end
      if #section.rows == 0 then
        expected[#expected + 1] = ""
      end
    end
  end
  local straight = not vim.tbl_contains({ "stadium", "circle", "rhombus", "hexagon" }, node.shape)
  local drawn = {}
  for y = area[2], area[4] do
    local glyphs, kinds, ruled = {}, {}, true
    for x = area[1], area[3] do
      local glyph, kind = canvas:get(x, y)
      glyphs[#glyphs + 1] = glyph or " "
      kinds[kind or "blank"] = true
      ruled = ruled and glyph == "─" and kind == "node"
    end
    if ruled then
      if
        straight
        and not (connects(canvas:get(box.x, y), "right") and connects(canvas:get(box.x + box.width - 1, y), "left"))
      then
        return ("a rule of %s does not join its border"):format(box.id)
      end
      drawn[#drawn + 1] = "-"
    else
      kinds.blank = nil
      local names = vim.tbl_keys(kinds)
      local text = table.concat(names, "+") .. " " .. vim.trim((table.concat(glyphs):gsub("%s+", " ")))
      drawn[#drawn + 1] = vim.trim(text)
    end
  end
  -- The rows a box has to spare: after the last section, or around a title alone.
  while #expected == #node.label and drawn[1] == "" do
    table.remove(drawn, 1)
  end
  while #drawn > #expected and drawn[#drawn] == "" do
    drawn[#drawn] = nil
  end
  if not vim.deep_equal(drawn, expected) then
    return ("%s holds %s, not %s"):format(box.id, vim.inspect(drawn), vim.inspect(expected))
  end
  return nil
end

-- The rows of the stick figure of an actor, from its middle: the glyphs of its cells.
local FIGURE = { { " ", "○", " " }, { "─", "┼", "─" }, { "╱", " ", "╲" } }

-- What is wrong with the actor `node` in `box`, or nil: its figure is broken, or not in the middle, or its label is not under it.
local function actor_problem(canvas, node, box)
  local centre, top = box.x + math.floor((box.width - 1) / 2), box.y
  while canvas:get(centre, top) ~= "○" or select(2, canvas:get(centre, top)) ~= "node" do
    top = top + 1
    if top >= box.y + box.height then
      return ("%s has no figure"):format(box.id)
    end
  end
  for index, glyphs in ipairs(FIGURE) do
    for offset, expected in ipairs(glyphs) do
      local glyph, kind = canvas:get(centre + offset - 2, top + index - 1)
      if expected ~= " " and (glyph ~= expected or kind ~= "node") then
        return ("the figure of %s is broken"):format(box.id)
      end
    end
  end
  for index, line in ipairs(node.label) do
    local y = top + #FIGURE + index - 1
    local glyphs = {}
    local width = neovim.width(line)
    local first = box.x + 1 + math.floor((box.width - 2 - width) / 2)
    for x = first, first + width - 1 do
      local glyph, kind = canvas:get(x, y)
      if kind ~= "text" then
        return ("the label of %s is not under it"):format(box.id)
      end
      glyphs[#glyphs + 1] = glyph or " "
    end
    if vim.trim(table.concat(glyphs)) ~= vim.trim(line) then
      return ("the label of %s is not under it"):format(box.id)
    end
  end
  return nil
end

-- `canvas` and `boxes` as read_edges() reads them, whose lines end at boxes. The lines of an actor go on inside its box,
-- as it has no border: each cell of what is drawn of it, and a blank one on either side, is a box of its own here. A
-- line that ends anywhere else in the box ends at nothing. Inside the box, lines run only along the way the ranks follow
-- each other. The dotted line of a note is not one of them, and an actor has no other dotted line.
local function with_actors(graph, canvas, boxes)
  local split, solid = {}, {}
  for _, box in ipairs(boxes) do
    if box.shape ~= "actor" then
      split[#split + 1] = box
    else
      local direction = direction_in(graph, graph:subgraph_of(box.id))
      local horizontal = direction == "LR" or direction == "RL"
      local function drawn(x, y)
        local glyph, kind = canvas:get(x, y)
        return box_at({ box }, x, y) and (kind == "node" or kind == "text" or glyph == "┄" or glyph == "┆")
      end
      for y = box.y, box.y + box.height - 1 do
        for x = box.x, box.x + box.width - 1 do
          local blank = not canvas:get(x, y) and (drawn(x - 1, y) or drawn(x + 1, y))
          if drawn(x, y) or blank then
            solid[x .. "," .. y] = true
            split[#split + 1] =
              { id = box.id, shape = "actor", x = x, y = y, width = 1, height = 1, within = box, along = horizontal }
          end
        end
      end
    end
  end
  return {
    get = function(_, x, y)
      if solid[x .. "," .. y] then
        return "actor", "node"
      end
      return canvas:get(x, y)
    end,
  },
    split
end

-- What is wrong with `box`, drawn for `node`, or nil: its border or its inside.
local function box_problem(canvas, node, box)
  if node.shape == "actor" then
    return actor_problem(canvas, node, box)
  end
  local bare = node.shape == "bar" or MARKS[node.shape] ~= nil
  local bare_err = bare and bare_problem(canvas, node, box)
  if bare_err then
    return bare_err
  end
  local cell, area = outline(box, bare and "rect" or node.shape)
  for y = box.y, box.y + box.height - 1 do
    for x = box.x, box.x + box.width - 1 do
      local part = cell(x, y)
      local _, kind = canvas:get(x, y)
      if part == "border" and kind ~= "node" then
        return ("the border of %s is broken"):format(box.id)
      elseif part == "blank" and kind ~= nil then
        return ("the corner of %s is not blank"):format(box.id)
      elseif part == "inside" and kind ~= nil and kind ~= "text" and not (node.sections and kind == "node") then
        return ("a line runs through %s"):format(box.id)
      end
    end
  end
  local corner = CORNERS[node.shape]
  if not bare and canvas:get(box.x + corner[2], box.y) ~= corner[1] then
    return ("%s is not drawn as a %s"):format(box.id, node.shape)
  end
  local content_problem = node.sections and sections_problem or label_problem
  local content_err = not bare and content_problem(canvas, node, box, area)
  if content_err then
    return content_err
  end
  return nil
end

-- What is wrong with the way the edges of `graph` run, or nil: the two ends of each, boxes or frames, follow each other
-- in the direction of the innermost subgraph around both. Those of an edge in a cycle may be either way round. A self-loop
-- is not looked at.
local function flow_problem(graph, boxes, frames)
  local by_id = {}
  for _, list in ipairs({ boxes, frames }) do
    for _, item in ipairs(list) do
      by_id[item.id] = item
    end
  end
  -- The nodes an end stands for: itself, or those in the subgraph.
  local function members(id)
    local subgraph = graph:subgraph(id)
    if not subgraph then
      return { id }
    end
    local ids = {}
    for _, node in ipairs(graph.nodes) do
      if Graph.within(graph:subgraph_of(node.id), subgraph) then
        ids[#ids + 1] = node.id
      end
    end
    return ids
  end
  local function around(id)
    local subgraph = graph:subgraph(id)
    if subgraph then
      return subgraph.parent
    end
    return graph:subgraph_of(id)
  end
  -- Whether a path leads from `from` to `to` in the part of the graph that is laid out with `scope`: a subgraph with a
  -- direction of its own is laid out without the edges outside of it. An edge at a subgraph is taken as one at each
  -- node in it.
  local function reaches(from, to, scope)
    while scope and not scope.direction do
      scope = scope.parent
    end
    local leaving = {}
    for _, edge in ipairs(graph.edges) do
      if not scope or (Graph.within(around(edge.from), scope) and Graph.within(around(edge.to), scope)) then
        for _, id in ipairs(members(edge.from)) do
          leaving[id] = vim.list_extend(leaving[id] or {}, members(edge.to))
        end
      end
    end
    local stack, seen, targets = members(from), {}, {}
    for _, id in ipairs(members(to)) do
      targets[id] = true
    end
    while #stack > 0 do
      local id = table.remove(stack)
      if targets[id] then
        return true
      end
      if not seen[id] then
        seen[id] = true
        vim.list_extend(stack, leaving[id] or {})
      end
    end
    return false
  end
  for _, edge in ipairs(graph.edges) do
    if edge.from ~= edge.to then
      local scope = around(edge.from)
      while scope and not Graph.within(around(edge.to), scope) do
        scope = scope.parent
      end
      local direction = direction_in(graph, scope)
      local _, _, along, length = cross_axes(direction)
      local first, last = by_id[edge.from], by_id[edge.to]
      if direction == "BT" or direction == "RL" then
        first, last = last, first
      end
      local after = first[along] + first[length] <= last[along]
      local before = last[along] + last[length] <= first[along]
      if not after and not (before and reaches(edge.to, edge.from, scope)) then
        return ("the edge from %s to %s does not run %s"):format(edge.from, edge.to, direction)
      end
    end
  end
  return nil
end

-- Whether the box or frame `b` comes after `a` in `direction`.
function M.follows(a, b, direction)
  if direction == "BT" or direction == "RL" then
    a, b = b, a
  end
  local _, _, along, length = cross_axes(direction)
  return a[along] + a[length] <= b[along]
end

-- The boxes and the frames of the drawing of `graph`, by id.
function M.places(graph)
  local canvas, boxes, frames = layout.draw(graph, neovim)
  assert(canvas and frames, boxes)
  local by_id = {}
  for _, list in ipairs({ boxes, frames }) do
    for _, item in ipairs(list) do
      by_id[item.id] = item
    end
  end
  return by_id
end

-- What is wrong with the drawing of `graph`, or nil: two boxes that overlap, a box whose border
-- is broken, not of its shape, or that has a line through it, a label outside its box, a row
-- wider than the width the canvas reports, text outside the boxes other than the labels of the
-- edges and the texts of their ends (a label on a box or on another label), edges other than the graph's, with other heads,
-- lines or labels, or two edges on one line, or a frame of a subgraph that is wrong (see frame_problem()). An edge to or
-- from a subgraph must be read as one to or from its frame: read as one to or from a node in it,
-- it is another edge. In a subgraph with a direction of its own all of it is looked at in that direction. All of it is read from the drawing as it is shown.
function M.problem(graph)
  local drawn, boxes, frames, notes = layout.draw(graph, neovim)
  if not drawn then
    ---@cast boxes mermaid_text.Error
    return ("the graph is not drawn: %s"):format(boxes.message)
  end
  -- With their shapes, for read_edges().
  boxes = vim.tbl_map(function(box)
    return vim.tbl_extend("force", box, { shape = graph:node(box.id).shape })
  end, boxes)
  ---@cast boxes mermaid_text.layout.Box[]
  frames = frames or {}
  local canvas, notes_err = without_notes(graph, M.printed(drawn), boxes, frames, notes or {})
  if not canvas then
    return notes_err
  end
  for index, box in ipairs(boxes) do
    for other = index + 1, #boxes do
      local b = boxes[other]
      if box.x < b.x + b.width and b.x < box.x + box.width and box.y < b.y + b.height and b.y < box.y + box.height then
        return ("%s and %s overlap"):format(box.id, b.id)
      end
    end
    local box_err = box_problem(canvas, graph:node(box.id), box)
    if box_err then
      return box_err
    end
  end
  for _, line in ipairs(drawn:lines()) do
    if vim.api.nvim_strwidth(line) > drawn:width() or line:find(" $") then
      return ("the row %q is wider than the canvas says, or ends in a space"):format(line)
    end
  end
  -- How many edges of the graph have each key: edges that differ in their length only read alike.
  local expected, labels, ends = {}, {}, {}
  for _, edge in ipairs(graph.edges) do
    local key =
      M.edge_key(edge.from, edge.to, edge.tail, edge.head, edge.line, edge.label, edge.tail_label, edge.head_label)
    expected[key] = (expected[key] or 0) + 1
    vim.list_extend(ends, { edge.tail_label })
    vim.list_extend(ends, { edge.head_label })
    if edge.label then
      labels[#labels + 1] = table.concat(edge.label, "<br>")
    end
  end
  local drawn_labels = edge_labels(canvas, boxes, frames, drawn:width(), drawn:height())
  local texts = {}
  for index, label in ipairs(drawn_labels) do
    texts[index] = label[1]
  end
  local wrong = texts_problem(texts, labels, ends)
  if wrong then
    return ("the texts outside the boxes are %s"):format(wrong)
  end
  local frame_err = all_regions_problem(graph, canvas, boxes, frames)
    or frame_problem(graph, canvas, boxes, frames, drawn_labels)
  if frame_err then
    return frame_err
  end
  local flow_err = flow_problem(graph, boxes, frames)
  if flow_err then
    return flow_err
  end
  local read_canvas, read_boxes = with_actors(graph, canvas, boxes)
  return edges_problem(read_canvas, read_boxes, frames, expected)
end

return M
