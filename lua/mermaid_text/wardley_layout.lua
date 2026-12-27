---@brief The layout of a wardley map: a frame that takes the width it is given, with the visibility up and the evolution to
--- the right, whose stages are below it.
---
--- An anchor is a `■` and a component a `●` on the cell of its coordinates, so what is more visible is never below, and what
--- is more evolved never at the left. The rows of a pipeline are its own: those below it move down. Its box is under its
--- component.
---
--- What is drawn takes its cells in this order: the marks, the arrows of the evolution, the names, the links, which go around
--- all of these (lua/mermaid_text/block_router.lua), and the notes. A name without room beside its mark is a number, and
--- is in a list below the map, and so is each link that no line can show.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Canvas = require("mermaid_text.canvas")
local Chart = require("mermaid_text.chart")
local Router = require("mermaid_text.block_router")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local M = {}

-- The least width: the longest name of the default stages fits in its part of it.
local MIN_WIDTH = 40
-- The rows for the coordinates: so many for each cell of the width, and at least so many. A pipeline adds more.
local ROWS_PER_CELL, MIN_ROWS = 3 / 8, 12
-- The rows of the box of a pipeline, and those from its component to what is below the box.
local BOX_ROWS, PIPELINE_ROWS = 5, 7
-- The cells between the left side of a box and its first component, and what a title needs beside itself.
local BOX_MARGIN, TITLE_MARGIN = 2, 6
-- The cells between a mark and its name, and the least ones between two texts.
local NAME_GAP, FREE_GAP = 1, 2
-- The cells between a number of the list and the text.
local LIST_GAP = 2
-- The most cells of a line of a note, as a part of the width, and of a label on a link.
local NOTE_PART, LABEL_WIDTH = 0.35, 24
-- How far from its place a note may be.
local NOTE_ROWS, NOTE_CELLS = 3, 12
-- How many cells before its place an arrow may end, so as not to point to a component there.
local ARROW_CELLS = 2
-- A stage with fewer cells than this has its name in the list.
local MIN_STAGE = 3

-- How many cells the searches for the ways of the lines may look at.
local STEPS = 600000
-- What it costs a line to end at the name of a component rather than at its mark.
local NAME_COST = 40

---The names of the ways of a path, by their number, and the sides of a cell they lead out of.
---@type mermaid_text.canvas.Direction[]
local NAMES = { "up", "right", "down", "left" }
---@type mermaid_text.canvas.Side[]
local SIDES = { Canvas.UP, Canvas.RIGHT, Canvas.DOWN, Canvas.LEFT }

---The components on one cell, with their name or number.
---@class mermaid_text.wardley.Spot
---@field x integer
---@field y integer
---@field nodes mermaid_text.wardley.Node[]
---@field first integer the first column of the mark with its text
---@field last integer the last one
---@field pipeline? mermaid_text.wardley.Pipeline the one whose box it is in

---The box of a pipeline.
---@class mermaid_text.wardley.Box
---@field x integer
---@field y integer
---@field width integer
---@field title string
---@field pipeline mermaid_text.wardley.Pipeline

---@class mermaid_text.wardley.Label
---@field x integer
---@field y integer
---@field text string

---A line of the map with its path.
---@class mermaid_text.wardley.Route
---@field path mermaid_text.router.Path
---@field dotted boolean
---@field head boolean
---@field tail boolean
---@field label? string
---@field place? mermaid_text.router.Place of the label

---A layout under way. Coordinates are those of the frame, whose top left corner is 0, 0.
---@class mermaid_text.wardley.Layout
---@field map mermaid_text.Wardley
---@field measure mermaid_text.Measure
---@field width integer of the frame
---@field height integer of the frame
---@field margin integer the cells at both sides of the plane that only boxes are on
---@field rows table<number, integer> by visibility
---@field tops table<mermaid_text.wardley.Pipeline, integer> the first rows of the boxes
---@field router mermaid_text.Router
---@field spots mermaid_text.wardley.Spot[]
---@field by_node table<mermaid_text.wardley.Node, mermaid_text.wardley.Spot>
---@field boxes mermaid_text.wardley.Box[]
---@field labels mermaid_text.wardley.Label[]
---@field routes mermaid_text.wardley.Route[]
---@field list { [1]: string, [2]: string }[] the rows below the map: what is at their start, and the text
---@field lines string[] the links and movements that are not drawn as lines
local Layout = {}
Layout.__index = Layout

---The column of an evolution.
---@param evolution number
---@return integer
function Layout:column(evolution)
  local cells = self.width - 2 - 2 * self.margin
  return 1 + self.margin + math.min(math.floor(evolution * cells), cells - 1)
end

---Give each visibility its row, and the boxes theirs. The rows are in the order of the visibilities.
function Layout:place_rows()
  local map = self.map
  local base = math.max(math.floor(self.width * ROWS_PER_CELL), MIN_ROWS)
  ---@type table<number, mermaid_text.wardley.Pipeline[]>
  local pipelines = {}
  ---@type number[]
  local values = {}
  for _, list in ipairs({ map.nodes, map.notes, map.annotations }) do
    for _, item in ipairs(list) do
      if not pipelines[item.visibility] then
        pipelines[item.visibility] = {}
        values[#values + 1] = item.visibility
      end
    end
  end
  for _, pipeline in ipairs(map.pipelines) do
    table.insert(pipelines[pipeline.parent.visibility], pipeline)
  end
  table.sort(values, function(a, b)
    return a > b
  end)
  local least, last = 1, base
  for _, value in ipairs(values) do
    local row = math.max(least, 1 + math.min(math.floor((1 - value) * base), base - 1))
    self.rows[value], least = row, row
    for index, pipeline in ipairs(pipelines[value]) do
      self.tops[pipeline] = row + 1 + (index - 1) * (BOX_ROWS + 1)
      least = self.tops[pipeline] + PIPELINE_ROWS - 1
      last = math.max(last, least - 1)
    end
    last = math.max(last, row)
  end
  self.height = last + 2
end

---Put the marks on their cells.
function Layout:place_nodes()
  ---@type table<string, mermaid_text.wardley.Spot>
  local known = {}
  for _, node in ipairs(self.map.nodes) do
    local x, y = self:column(node.evolution), self.rows[node.visibility]
    if node.pipeline then
      y = self.tops[node.pipeline] + (BOX_ROWS - 1) / 2
    end
    local key = x .. "," .. y
    if not known[key] then
      known[key] = { x = x, y = y, nodes = {}, first = x, last = x, pipeline = node.pipeline }
      self.spots[#self.spots + 1] = known[key]
    end
    table.insert(known[key].nodes, node)
    self.by_node[node] = known[key]
  end
end

---The name of a component with its decorators.
---@param node mermaid_text.wardley.Node
---@return string
local function name_of(node)
  if #node.marks == 0 then
    return node.name
  end
  return Text.trim(("%s (%s)"):format(node.name, table.concat(node.marks, ", ")))
end

---Place the boxes of the pipelines: each as wide as its components and their names need, if there is room.
function Layout:place_boxes()
  local measure = self.measure
  for _, pipeline in ipairs(self.map.pipelines) do
    local left, right = self.width, 0
    for _, node in ipairs(pipeline.nodes) do
      local x = self:column(node.evolution)
      local name_cells = NAME_GAP + measure.width(name_of(node))
      -- The name is at the left of a component with an arrow to the right.
      local before = node.target and node.target > node.evolution
      left = math.min(left, x - BOX_MARGIN - (before and name_cells or 0))
      right = math.max(right, x + BOX_MARGIN + (before and 0 or name_cells))
    end
    local title = name_of(pipeline.parent)
    left = math.max(left, 1)
    right = math.max(right, left + measure.width(title) + TITLE_MARGIN - 1)
    right = math.min(right, self.width - 2)
    left = math.max(math.min(left, right - measure.width(title) - TITLE_MARGIN + 1), 1)
    self.boxes[#self.boxes + 1] = {
      x = left,
      y = self.tops[pipeline],
      width = right - left + 1,
      title = Text.cut(title, right - left + 1 - TITLE_MARGIN, measure),
      pipeline = pipeline,
    }
  end
end

---Set up the board of the lines with the boxes and the marks.
function Layout:fill_board()
  for _, box in ipairs(self.boxes) do
    self.router:frame(box.x, box.y, box.width, BOX_ROWS, box.pipeline)
    if box.title ~= "" then
      self.router:wall(box.x + 2, box.y, self.measure.width(box.title) + 2, 1)
    end
  end
  for _, spot in ipairs(self.spots) do
    self.router:box(spot.x, spot.y, 1, 1)
  end
end

---The columns that a text in the box of `pipeline`, or else in the frame, may take.
---@param pipeline mermaid_text.wardley.Pipeline|nil
---@return integer first
---@return integer last
function Layout:bounds(pipeline)
  for _, box in ipairs(self.boxes) do
    if box.pipeline == pipeline then
      return box.x + 1, box.x + box.width - 2
    end
  end
  return 1, self.width - 2
end

---Whether the cells from `first` to `last` of a row are free, and the `gap` cells on both sides, but for those of the mark
---that a text belongs to.
---@param y integer
---@param first integer
---@param last integer
---@param gap integer
---@param spot? mermaid_text.wardley.Spot
---@return boolean
function Layout:has_room(y, first, last, gap, spot)
  local least, most = self:bounds(spot and spot.pipeline)
  if first < least or last > most then
    return false
  end
  for x = math.max(first - gap, least), math.min(last + gap, most) do
    if not (spot and spot.x == x) and not self.router:is_free(x, y) then
      return false
    end
  end
  return true
end

---Whether a mark is on the cells from `first` to `last` of a row.
---@param first integer
---@param last integer
---@param y integer
---@return boolean
function Layout:has_mark(first, last, y)
  for _, spot in ipairs(self.spots) do
    if spot.y == y and spot.x >= first and spot.x <= last then
      return true
    end
  end
  return false
end

---Place `text` beside a mark, at its right or at its left.
---@param spot mermaid_text.wardley.Spot changed in place
---@param text string
---@param own_gap integer the cells between it and the mark
---@param gap integer the least cells between it and anything else
---@param alone? boolean whether no mark may be right above or below it
---@return boolean placed
function Layout:place_beside(spot, text, own_gap, gap, alone)
  local width = self.measure.width(text)
  for _, x in ipairs({ spot.x + 1 + own_gap, spot.x - own_gap - width }) do
    local last = x + width - 1
    local shared = alone and (self:has_mark(x, last, spot.y - 1) or self:has_mark(x, last, spot.y + 1))
    if not shared and self:has_room(spot.y, x, last, gap, spot) then
      spot.first, spot.last = math.min(x, spot.x), math.max(x + width - 1, spot.x)
      self.router:box(spot.first, spot.y, spot.last - spot.first + 1, 1)
      self.labels[#self.labels + 1] = { x = x, y = spot.y, text = text }
      return true
    end
  end
  return false
end

---Place the number of a mark: beside it, or else above or below it. Next to another mark it would seem to be the one of
---that, and next to a name a part of it.
---@param spot mermaid_text.wardley.Spot changed in place
---@param text string
---@return boolean placed
function Layout:place_number(spot, text)
  -- A cell less is enough between it and a mark or a side, but not a text.
  local cells = #text + FREE_GAP
  local least = self:has_text(spot, spot.x - cells, spot.x + cells) and FREE_GAP or 1
  for gap = FREE_GAP, least, -1 do
    if self:place_beside(spot, text, 0, gap, true) then
      return true
    end
  end
  for _, step in ipairs({ -1, 1 }) do
    local x, y = spot.x, spot.y + step
    local last = x + #text - 1
    -- One of two digits is over the cell beside the mark too.
    local shared = self:has_mark(x + 1, last, spot.y) or self:has_mark(x - 1, last + 1, y + step)
    if not shared and self:has_room(y, x, last, FREE_GAP) then
      self.router:box(x, y, #text, 1)
      self.labels[#self.labels + 1] = { x = x, y = y, text = text }
      return true
    end
  end
  return false
end

---Whether the name or number of another mark on the row of `spot` is on the cells from `first` to `last`.
---@param spot mermaid_text.wardley.Spot
---@param first integer
---@param last integer
---@return boolean
function Layout:has_text(spot, first, last)
  for _, other in ipairs(self.spots) do
    if other ~= spot and other.y == spot.y then
      for x = math.max(first, other.first), math.min(last, other.last) do
        if x ~= other.x then
          return true
        end
      end
    end
  end
  return false
end

---`text` with the coordinates it is at, as they are in the source: the visibility first.
---@param text string
---@param item { visibility: number, evolution: number }
---@return string
local function with_place(text, item)
  local place = ("[%s, %s]"):format(Chart.number(item.visibility), Chart.number(item.evolution))
  return text == "" and place or text .. " " .. place
end

---Place the names, and the numbers of those without room. A component without room for a number either has its mark in the
---list instead.
function Layout:place_names()
  ---@type mermaid_text.wardley.Spot[]
  local numbered = {}
  for _, spot in ipairs(self.spots) do
    local name = name_of(spot.nodes[1])
    if #spot.nodes > 1 or (name ~= "" and not self:place_beside(spot, name, NAME_GAP, FREE_GAP)) then
      numbered[#numbered + 1] = spot
    end
  end
  local count = 0
  ---@type mermaid_text.wardley.Spot[]
  local unmarked = {}
  ---@param spot mermaid_text.wardley.Spot
  ---@param start string
  local function add(spot, start)
    for index, node in ipairs(spot.nodes) do
      self.list[#self.list + 1] = { index == 1 and start or "", with_place(name_of(node), node) }
    end
  end
  for _, spot in ipairs(numbered) do
    local text = tostring(count + 1)
    if self:place_number(spot, text) then
      count = count + 1
      add(spot, text)
    else
      unmarked[#unmarked + 1] = spot
    end
  end
  for _, spot in ipairs(unmarked) do
    add(spot, spot.nodes[1].anchor and "■" or "●")
  end
end

---The places where a line may end at a component: at the sides of its mark, or at its name.
---@param spot mermaid_text.wardley.Spot
---@return mermaid_text.router.Port[]
local function ports_of(spot)
  local y = spot.y
  ---@type mermaid_text.router.Port[]
  local ports = {
    { x = spot.first - 1, y = y, way = Router.LEFT, cost = spot.first == spot.x and 0 or NAME_COST },
    { x = spot.last + 1, y = y, way = Router.RIGHT, cost = spot.last == spot.x and 0 or NAME_COST },
  }
  for x = spot.first, spot.last do
    local cost = x == spot.x and 0 or NAME_COST
    ports[#ports + 1] = { x = x, y = y - 1, way = Router.UP, cost = cost }
    ports[#ports + 1] = { x = x, y = y + 1, way = Router.DOWN, cost = cost }
  end
  return ports
end

---Draw the arrows from the components to where they go.
function Layout:route_evolution()
  for _, node in ipairs(self.map.nodes) do
    if node.target then
      local spot, x = self.by_node[node], self:column(node.target)
      local forward = x > spot.x
      local back = forward and -1 or 1
      -- With a free cell before another component: a head beside it would look like a link to it.
      for _ = 1, ARROW_CELLS do
        if (x - spot.x) * back < 0 and self:has_mark(math.min(x, x - back), math.max(x, x - back), spot.y) then
          x = x + back
        end
      end
      -- As if to a box behind the head.
      local target = { x = x - back, y = spot.y, width = 1, height = 1 }
      local path = (x - spot.x) * back < 0
        and not self:has_mark(target.x, target.x, spot.y)
        and #spot.nodes == 1
        and self.router:find({
          starts = ports_of(spot),
          goals = { { x = x, y = spot.y, way = forward and Router.LEFT or Router.RIGHT, cost = 0 } },
          target = target,
          head = true,
          tail = false,
          free = {},
          closed = {},
          rough = 0,
        })
      if path then
        self.router:take(path)
        self.routes[#self.routes + 1] = { path = path, dotted = true, head = true, tail = false }
      else
        self.lines[#self.lines + 1] = ("%s evolves to %s"):format(self:reference(node), Chart.number(node.target))
      end
    end
  end
end

---What names a component in the list: that of a pipeline with its parent when another one has its name.
---@param node mermaid_text.wardley.Node
---@return string
function Layout:reference(node)
  if not node.pipeline then
    return node.name
  end
  for _, other in ipairs(self.map.nodes) do
    if other ~= node and other.name == node.name then
      return node.pipeline.parent.name .. "_" .. node.name
    end
  end
  return node.name
end

---A link as a row of the list, with the arrow of its kind.
---@param link mermaid_text.wardley.Link
---@return string
function Layout:link_text(link)
  local arrow = link.dotted and "-.->" or "->"
  if link.head or link.tail then
    arrow = "+" .. (link.tail and "<" or "") .. (link.head and ">" or "") .. (link.dotted and " -.->" or "")
  end
  local label = link.label and ": " .. link.label or ""
  return ("%s %s %s%s"):format(self:reference(link.from), arrow, self:reference(link.to), label)
end

---The links, those between near components first: the others have more ways to go.
---@return integer[] indexes
function Layout:sorted_links()
  local links, indexes, ranks = self.map.links, {}, {}
  for index, link in ipairs(links) do
    local a, b = self.by_node[link.from], self.by_node[link.to]
    indexes[index], ranks[index] = index, math.abs(a.x - b.x) + 2 * math.abs(a.y - b.y)
  end
  table.sort(indexes, function(a, b)
    return ranks[a] < ranks[b] or (ranks[a] == ranks[b] and a < b)
  end)
  return indexes
end

---Find the way of a link, and the place of its label.
---@param link mermaid_text.wardley.Link
---@return boolean shown whether the line tells all of it
function Layout:route_link(link)
  local from, to = self.by_node[link.from], self.by_node[link.to]
  if from == to then
    return false
  end
  ---@type table<any, boolean>
  local free = {}
  if from.pipeline ~= to.pipeline then
    free[from.pipeline or to.pipeline] = true
    free[to.pipeline or from.pipeline] = true
  end
  local path = self.router:find({
    starts = ports_of(from),
    goals = ports_of(to),
    target = { x = to.first, y = to.y, width = to.last - to.first + 1, height = 1 },
    head = link.head,
    tail = link.tail,
    free = free,
    closed = {},
    rough = 0,
  })
  if not path then
    return false
  end
  local width = link.label and self.measure.width(link.label) or 0
  local place = link.label and width <= LABEL_WIDTH and self.router:place(path, width, 1, link.head, link.tail) or nil
  self.router:take(path, place)
  self.routes[#self.routes + 1] =
    { path = path, dotted = link.dotted, head = link.head, tail = link.tail, label = link.label, place = place }
  -- A line to a cell with several components does not tell which one it is to.
  return #from.nodes == 1 and #to.nodes == 1 and (place ~= nil or not link.label)
end

---Draw the links as lines, and list those that no line shows.
function Layout:route_links()
  ---@type table<integer, boolean>
  local shown = {}
  for _, index in ipairs(self:sorted_links()) do
    shown[index] = self:route_link(self.map.links[index])
  end
  for index, link in ipairs(self.map.links) do
    if not shown[index] then
      self.lines[#self.lines + 1] = self:link_text(link)
    end
  end
end

---Place the lines of a text as near to a place of the map as there is room.
---@param lines string[]
---@param x integer
---@param y integer
---@return boolean placed
function Layout:place_text(lines, x, y)
  local width = 0
  for _, line in ipairs(lines) do
    width = math.max(width, self.measure.width(line))
  end
  x = math.max(math.min(x, self.width - 1 - width), 1)
  ---@type integer|nil, integer|nil
  local best_x, best_y
  local best = math.huge
  for dy = -NOTE_ROWS, NOTE_ROWS do
    for dx = -NOTE_CELLS, NOTE_CELLS do
      local distance = math.abs(dx) + 3 * math.abs(dy)
      if distance < best then
        local fits = true
        for row = y + dy, y + dy + #lines - 1 do
          fits = fits and self:has_room(row, x + dx, x + dx + width - 1, FREE_GAP)
        end
        if fits then
          best, best_x, best_y = distance, x + dx, y + dy
        end
      end
    end
  end
  if not best_x or not best_y then
    return false
  end
  for index, line in ipairs(lines) do
    self.labels[#self.labels + 1] = { x = best_x, y = best_y + index - 1, text = line }
  end
  self.router:wall(best_x, best_y, width, #lines)
  return true
end

---The letter of a note that has no room: a, b, ..., z, aa, ab, ...
---@param index integer
---@return string
local function letter(index)
  local text = ""
  while index > 0 do
    index = index - 1
    text = string.char(97 + index % 26) .. text
    index = math.floor(index / 26)
  end
  return text
end

---Place the numbers of the annotations, whose texts are in the list, and the notes.
function Layout:place_notes()
  -- What is in a box belongs to its pipeline.
  for _, box in ipairs(self.boxes) do
    self.router:wall(box.x, box.y, box.width, BOX_ROWS)
  end
  for _, note in ipairs(self.map.annotations) do
    local mark = ("[%s]"):format(note.number)
    self:place_text({ mark }, self:column(note.evolution), self.rows[note.visibility])
    self.list[#self.list + 1] = { mark, with_place(note.text, note) }
  end
  local count = 0
  local most = math.floor(self.width * NOTE_PART)
  for _, note in ipairs(self.map.notes) do
    local x, y = self:column(note.evolution), self.rows[note.visibility]
    if note.text ~= "" and not self:place_text(Text.wrap({ note.text }, most, self.measure), x, y) then
      local mark = ("[%s]"):format(letter(count + 1))
      if self:place_text({ mark }, x, y) then
        count = count + 1
      else
        mark = "note"
      end
      self.list[#self.list + 1] = { mark, with_place(note.text, note) }
    end
  end
end

---The rows below the frame with the names of the stages, each in the middle of its part of the axis.
---@return mermaid_text.wardley.Label[] labels
---@return integer[] ticks the columns where one stage ends and the next starts
function Layout:place_stages()
  ---@type mermaid_text.wardley.Label[], integer[]
  local labels, ticks = {}, {}
  local stages, left = self.map.stages, 0
  for index, stage in ipairs(stages) do
    local right = (index == #stages and stage.to >= 1) and self.width - 1 or self:column(stage.to)
    local cells = right - left - 1
    if stage.name ~= "" and cells < MIN_STAGE then
      self.list[#self.list + 1] = { "", ("Stage %d: %s"):format(index, stage.name) }
    elseif stage.name ~= "" then
      for row, line in ipairs(Text.wrap({ stage.name }, cells, self.measure)) do
        local x = left + 1 + math.floor((cells - self.measure.width(line)) / 2)
        labels[#labels + 1] = { x = x, y = self.height + row - 1, text = line }
      end
    end
    if right > left and right < self.width - 1 then
      ticks[#ticks + 1] = right
    end
    left = right
  end
  return labels, ticks
end

---The rows of the list, wrapped to the width.
---@return string[]
function Layout:list_rows()
  local indent = 0
  for _, entry in ipairs(self.list) do
    indent = math.max(indent, self.measure.width(entry[1]))
  end
  indent = indent > 0 and indent + LIST_GAP or 0
  ---@type string[]
  local rows = {}
  for _, entry in ipairs(self.list) do
    for index, line in ipairs(Text.wrap({ entry[2] }, self.width - indent, self.measure)) do
      local start = index == 1 and entry[1] or ""
      rows[#rows + 1] = start .. (" "):rep(indent - self.measure.width(start)) .. line
    end
  end
  return util.extend(rows, Text.wrap(self.lines, self.width, self.measure))
end

---Draw a line with its heads and its label.
---@param canvas mermaid_text.Canvas
---@param route mermaid_text.wardley.Route
---@param group integer
---@param top integer the row of the frame
local function draw_route(canvas, route, group, top)
  local cells, ways, place = route.path.cells, Router.ways(route.path), route.place
  for index, cell in ipairs(cells) do
    local covered = place
      and cell.y == place.y
      and cell.x >= place.x - (place.row and 1 or 0)
      and cell.x < place.x + place.width + (place.row and 1 or 0)
    if not covered then
      local style = route.dotted and "dotted" or "normal"
      canvas:connect(cell.x, top + cell.y, SIDES[(ways[index] + 1) % 4 + 1], "edge", group, style)
      canvas:connect(cell.x, top + cell.y, SIDES[ways[index + 1]], "edge", group, style)
    end
  end
  if place and route.label then
    canvas:text(place.x, top + place.y, route.label, "text")
  end
  if route.tail then
    canvas:arrow(cells[1].x, top + cells[1].y, NAMES[(ways[1] + 1) % 4 + 1])
  end
  if route.head then
    canvas:arrow(cells[#cells].x, top + cells[#cells].y, NAMES[ways[#ways]])
  end
end

---Draw a wardley map.
---@param map mermaid_text.Wardley
---@param measure mermaid_text.Measure
---@param width integer the cells the drawing may take
---@param limits table<string, integer> `rows` and `columns` of the drawing
---@param title? string drawn above it
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(map, measure, width, limits, title)
  if width < MIN_WIDTH then
    return nil, errors.too_large(("too large to draw (needs a width of %d)"):format(MIN_WIDTH))
  elseif width > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(width))
  end
  local layout = setmetatable({
    map = map,
    measure = measure,
    width = width,
    height = 0,
    margin = #map.pipelines > 0 and BOX_MARGIN or 0,
    rows = {},
    tops = {},
    spots = {},
    by_node = {},
    boxes = {},
    labels = {},
    routes = {},
    list = {},
    lines = {},
  }, Layout)
  layout:place_rows()
  -- Before the ways of the lines are looked for, which takes the most time.
  if layout.height > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(layout.height))
  end
  layout.router = Router.new(width, layout.height, STEPS)
  layout:place_nodes()
  layout:place_boxes()
  layout:fill_board()
  layout:route_evolution()
  layout:place_names()
  layout:route_links()
  layout:place_notes()
  local stages, ticks = layout:place_stages()

  local above = title and Text.wrap({ title }, width, measure) or {}
  local list = layout:list_rows()
  -- The row with the name of the vertical axis, and the one of the other axis.
  local top = #above + 1
  local axis_row = top + layout.height
  for _, label in ipairs(stages) do
    axis_row = math.max(axis_row, top + label.y + 1)
  end
  local rows = axis_row + 1 + (#list > 0 and #list + 1 or 0)
  if rows > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(rows))
  end

  local canvas = Canvas.new(measure)
  for index, line in ipairs(above) do
    canvas:text(math.floor((width - measure.width(line)) / 2), index - 1, line, "text")
  end
  canvas:text(0, top - 1, "▲ Visibility", "text")
  local axis = "Evolution ►"
  canvas:text(width - measure.width(axis), axis_row, axis, "text")
  canvas:box(0, top, width, layout.height)
  for _, x in ipairs(ticks) do
    canvas:connect(x, top + layout.height - 1, Canvas.DOWN, "node")
  end
  for index, box in ipairs(layout.boxes) do
    local group = #layout.routes + index
    canvas:frame(box.x, top + box.y, box.width, BOX_ROWS, box.title, group)
  end
  for index, route in ipairs(layout.routes) do
    draw_route(canvas, route, index, top)
  end
  for _, spot in ipairs(layout.spots) do
    canvas:box(spot.x, top + spot.y, 1, 1, spot.nodes[1].anchor and "highlight" or "start")
  end
  for _, label in ipairs(util.extend(stages, layout.labels)) do
    canvas:text(label.x, top + label.y, label.text, "text")
  end
  for index, line in ipairs(list) do
    canvas:text(0, axis_row + 1 + index, line, "text")
  end
  return canvas
end

return M
