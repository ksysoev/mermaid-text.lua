---@brief The layout of Ishikawa (fishbone) diagrams: a horizontal spine that ends in the effect, and a bone for each
--- cause at the top, up or down from the spine, with what is below that cause listed along it.
---
---     Methods          Machines
---        │                 │
---        ├─ no SOP         ├─ old press   ┌─────────┐
---     ───┼─────────────────┴─────────────►│ Defects │
---        ├─ training                      └─────────┘
---        │
---     People
---
--- The bones alternate: the first cause is above the spine, the second below it at the same place, the third above it
--- to the right of them, and so on. Such a pair has a slot of columns for its labels and lists, with a few blank ones
--- to the next slot, so no text meets one of another bone. The labels of a side are in line, on the far side of the
--- lists. A list is in the order of the source on both sides, and what is below a cause in it starts under its text.
---
--- Nothing here calls itself, however deep the tree is: a cause comes after its parent in the source.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Canvas = require("mermaid_text.canvas")
local errors = require("mermaid_text.errors")

local M = {}

-- The columns from a line to the text of a cause in a list: a connector and the space after it.
local STEP = 3
-- The blank columns between two slots.
local GAP = 3
-- The columns of the spine before the first bone, at least, and those of a spine without bones.
local LEAD, BARE_SPINE = 3, 6

---A cause in the list of a bone.
---@class mermaid_text.ishikawa.Entry
---@field label string[]
---@field x integer where its text starts, from the bone
---@field y integer its first row in the list, from 0
---@field last_child? integer the row of the last cause below it, in the same way

---@class mermaid_text.ishikawa.Bone
---@field label string[]
---@field entries mermaid_text.ishikawa.Entry[]
---@field height integer the rows of its list
---@field left integer the columns it takes to the left of its line
---@field right integer those to the right of it
---@field x integer

---@param lines string[]
---@param measure mermaid_text.Measure
---@return integer
local function text_width(lines, measure)
  local width = 0
  for _, line in ipairs(lines) do
    width = math.max(width, measure.width(line))
  end
  return width
end

---The bones with their lists. They have no place yet.
---@param causes mermaid_text.ishikawa.Cause[]
---@param measure mermaid_text.Measure
---@return mermaid_text.ishikawa.Bone[]
local function new_bones(causes, measure)
  ---@type mermaid_text.ishikawa.Bone[]
  local bones = {}
  -- The causes that are in a list, by their index.
  ---@type table<integer, mermaid_text.ishikawa.Entry>
  local entries = {}
  for index, cause in ipairs(causes) do
    local width = text_width(cause.label, measure)
    if cause.depth == 1 then
      local left = math.floor(width / 2)
      bones[#bones + 1] =
        { label = cause.label, entries = {}, height = 0, left = left, right = math.max(width - left - 1, 0), x = 0 }
    else
      local bone = bones[#bones]
      local entry = { label = cause.label, x = (cause.depth - 1) * STEP, y = bone.height }
      local parent = entries[cause.parent]
      if parent then
        parent.last_child = entry.y
      end
      entries[index] = entry
      bone.entries[#bone.entries + 1] = entry
      bone.height = bone.height + #cause.label
      bone.right = math.max(bone.right, entry.x + width - 1)
    end
  end
  return bones
end

---Give the bones their columns.
---@param bones mermaid_text.ishikawa.Bone[]
---@return integer x the one of the box of the effect
local function place_bones(bones)
  if #bones == 0 then
    return BARE_SPINE
  end
  local start = 0
  for index = 1, #bones, 2 do
    local above, below = bones[index], bones[index + 1] or bones[index]
    above.x = start + math.max(above.left, below.left, index == 1 and LEAD or 0)
    below.x = above.x
    start = above.x + math.max(above.right, below.right) + 1 + GAP
  end
  return start
end

---The rows the bones of a side take: the labels, a row of only the lines, and the lists.
---@param bones mermaid_text.ishikawa.Bone[]
---@param first integer the first bone of the side: 1 above the spine, 2 below it
---@return integer rows
---@return integer label_rows of the tallest label
local function side_rows(bones, first)
  local label_rows, list_rows = 0, 0
  for index = first, #bones, 2 do
    label_rows = math.max(label_rows, #bones[index].label)
    list_rows = math.max(list_rows, bones[index].height)
  end
  return bones[first] and label_rows + 1 + list_rows or 0, label_rows
end

---Draw the list of a bone.
---@param canvas mermaid_text.Canvas
---@param bone mermaid_text.ishikawa.Bone
---@param top integer its first row
local function draw_list(canvas, bone, top)
  for _, entry in ipairs(bone.entries) do
    local x, y = bone.x + entry.x, top + entry.y
    canvas:line(x - STEP, y, x - 2, y, "edge")
    if entry.last_child then
      -- From its last row, whose text is drawn over the line.
      canvas:line(x, y + #entry.label - 1, x, top + entry.last_child, "edge")
    end
  end
  for _, entry in ipairs(bone.entries) do
    for index, line in ipairs(entry.label) do
      canvas:text(bone.x + entry.x, top + entry.y + index - 1, line, "text")
    end
  end
end

---Write `lines` from row `y` on, each one centered.
---@param canvas mermaid_text.Canvas
---@param x integer the column of their middle
---@param y integer
---@param lines string[]
---@param measure mermaid_text.Measure
local function draw_centered(canvas, x, y, lines, measure)
  for index, line in ipairs(lines) do
    canvas:text(x - math.floor(measure.width(line) / 2), y + index - 1, line, "text")
  end
end

---Draw an Ishikawa diagram.
---@param diagram mermaid_text.ishikawa.Diagram
---@param measure mermaid_text.Measure
---@param limits { rows: integer, columns: integer } the most rows and columns of the drawing
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(diagram, measure, limits)
  local bones = new_bones(diagram.causes, measure)
  local box_x = place_bones(bones)
  local effect_width = text_width(diagram.effect, measure)
  local box_width, box_height = math.max(effect_width, 1) + 4, #diagram.effect + 2
  if box_x + box_width > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(box_x + box_width))
  end
  local above, labels_above = side_rows(bones, 1)
  local below, labels_below = side_rows(bones, 2)
  -- The spine meets the box at its middle row, the upper one of two.
  local box_above = math.floor((box_height - 1) / 2)
  local spine = math.max(above, box_above)
  local rows = spine + 1 + math.max(below, box_height - 1 - box_above)
  if rows > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(rows))
  end

  local canvas = Canvas.new(measure)
  canvas:line(0, spine, box_x - 1, spine, "edge")
  canvas:arrow(box_x - 1, spine, "right")
  canvas:box(box_x, spine - box_above, box_width, box_height)
  for index, line in ipairs(diagram.effect) do
    local x = box_x + math.floor((box_width - measure.width(line)) / 2)
    canvas:text(x, spine - box_above + index, line, "text")
  end
  for index, bone in ipairs(bones) do
    if index % 2 == 1 then
      local label_end = spine - above + labels_above
      canvas:line(bone.x, label_end, bone.x, spine, "edge")
      draw_list(canvas, bone, label_end + 1)
      draw_centered(canvas, bone.x, label_end - #bone.label, bone.label, measure)
    else
      local label_top = spine + below - labels_below + 1
      canvas:line(bone.x, spine, bone.x, label_top - 1, "edge")
      draw_list(canvas, bone, label_top - 1 - bone.height)
      draw_centered(canvas, bone.x, label_top, bone.label, measure)
    end
  end
  return canvas
end

return M
