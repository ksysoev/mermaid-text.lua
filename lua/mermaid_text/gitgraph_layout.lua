---@brief The layout of git graphs: a diagram of lua/mermaid_text/gitgraph.lua in, a canvas out. A branch is a lane and
--- each commit has a place of its own along the lanes, in the order of the source:
---
---     main     ●───●─┬───────┬─●───●
---                    │       │
---     develop        ╰─●───●─╯
---
--- The places are counted along the lanes, in the direction of time, and the lanes across them; only `Drawing:cell_at()`
--- knows whether time goes to the right, down or up.
---
--- The lines that go across the lanes have places of their own: one before a merge or a cherry-pick, for the line into it,
--- and one after a commit and its text, for the lines out of it. So no line across meets a commit or a text. Along the
--- lanes, a line to a branch takes the lane of that branch, which is empty before its first commit, and a line to a merge
--- the lane it comes from, which is empty after the branch's last one. A cherry-pick, and a merge of a commit that others
--- follow on its lane, have no such lane: their lines go along a track between two lanes. A line that crosses another
--- passes over it, so a junction always is a branch or a merge.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Canvas = require("mermaid_text.canvas")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

---The cells an id wraps at beside the lanes of a graph that goes to the right, where every one makes it longer.
local ID_WIDTH = 24

---The marks of the commits, by their type.
---@type table<mermaid_text.gitgraph.CommitType, mermaid_text.canvas.Shape>
local MARKS = { NORMAL = "start", REVERSE = "reverse", HIGHLIGHT = "highlight" }

---The places of a graph along its lanes: how far a line across is from what is beside it, and the least there is between
---two commits and after a text.
---@class mermaid_text.gitgraph.Spacing
---@field line integer
---@field commit integer
---@field text integer

---@type mermaid_text.gitgraph.Spacing
local TO_THE_RIGHT = { line = 2, commit = 4, text = 3 }
---@type mermaid_text.gitgraph.Spacing
local UP_OR_DOWN = { line = 1, commit = 2, text = 2 }

---A commit with its places along the lanes.
---@class mermaid_text.gitgraph.Item
---@field commit mermaid_text.gitgraph.Commit
---@field lane integer
---@field text string[] what is beside it: its id, and its tags when the graph goes down or up
---@field at integer its own place
---@field into? integer the place of the line into it across the lanes
---@field out table<mermaid_text.canvas.Style, integer> the places of the lines out of it, 0 until they are placed
---@field next? integer the place of the next commit on its lane

---A line along the lanes, on a lane or on a track.
---@class mermaid_text.gitgraph.Run
---@field from integer
---@field to integer
---@field style mermaid_text.canvas.Style

---What goes along the lanes at one place across them.
---@class mermaid_text.gitgraph.Rail
---@field across integer
---@field runs mermaid_text.gitgraph.Run[]

---Lines across the lanes at one place, joined to the rails where they turn.
---@class mermaid_text.gitgraph.Bus
---@field style mermaid_text.canvas.Style
---@field stops table<mermaid_text.gitgraph.Rail, boolean>

---The lines out of one commit that go along the lanes between two of them.
---@class mermaid_text.gitgraph.Net
---@field gap integer the lane before the track
---@field from integer
---@field to integer
---@field rail mermaid_text.gitgraph.Rail

---@class mermaid_text.gitgraph.Drawing
---@field direction mermaid_text.gitgraph.Direction
---@field measure mermaid_text.Measure
---@field branches mermaid_text.gitgraph.Branch[]
---@field items mermaid_text.gitgraph.Item[]
---@field by_commit table<mermaid_text.gitgraph.Commit, mermaid_text.gitgraph.Item>
---@field lanes mermaid_text.gitgraph.Rail[] by branch
---@field nets mermaid_text.gitgraph.Net[]
---@field tracks mermaid_text.gitgraph.Net[][][] by the lane before them, then by track
---@field buses table<integer, mermaid_text.gitgraph.Bus> by their place along the lanes
---@field length integer the places along the lanes
---@field breadth integer the cells across them
---@field offset integer the cells before the first place, for the names of the branches
local Drawing = {}
Drawing.__index = Drawing

---@param tags string[]
---@return string[]
local function in_brackets(tags)
  local shown = {}
  for index, tag in ipairs(tags) do
    shown[index] = "[" .. tag .. "]"
  end
  return shown
end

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

---The text beside a commit. In a graph that goes to the right the tags are on the other side of the lane.
---@param commit mermaid_text.gitgraph.Commit
---@param to_the_right boolean
---@param measure mermaid_text.Measure
---@return string[]
local function text_of(commit, to_the_right, measure)
  local lines = Text.wrap(commit.label, to_the_right and ID_WIDTH or Text.NOTE_WIDTH, measure)
  if not to_the_right and #commit.tags > 0 then
    local tags = table.concat(in_brackets(commit.tags), " ")
    if #lines == 0 then
      lines[1] = tags
    else
      lines[#lines] = lines[#lines] .. " " .. tags
    end
  end
  return lines
end

---Whether the line from `source` to the merge or the cherry-pick `item` needs a track: another commit is on the way.
---@param source mermaid_text.gitgraph.Item
---@param item mermaid_text.gitgraph.Item
---@return boolean
local function needs_track(source, item)
  return item.commit.picked ~= nil or (source.next ~= nil and source.next <= item.at)
end

---The item that the line across the lanes into `item` comes from, and the style of the line.
---@param item mermaid_text.gitgraph.Item
---@return mermaid_text.gitgraph.Item|nil
---@return mermaid_text.canvas.Style
function Drawing:source_of(item)
  local commit = item.commit
  local source = commit.merged or commit.picked
  return source and self.by_commit[source], commit.picked and "dotted" or "normal"
end

---Make an item for each commit, and find which of them have lines out of them. `at` and `next` are the numbers of the
---commits until `place_along()`.
---@param commits mermaid_text.gitgraph.Commit[]
function Drawing:add_items(commits)
  ---@type table<integer, mermaid_text.gitgraph.Item>
  local last = {}
  for index, commit in ipairs(commits) do
    ---@type mermaid_text.gitgraph.Item
    local item = {
      commit = commit,
      lane = commit.branch.index,
      text = text_of(commit, self.direction == "LR", self.measure),
      at = index,
      out = {},
    }
    self.items[index], self.by_commit[commit] = item, item
    if last[item.lane] then
      last[item.lane].next = index
    end
    last[item.lane] = item
  end
  for _, item in ipairs(self.items) do
    local parent = item.commit.parent and self.by_commit[item.commit.parent]
    if parent and parent.lane ~= item.lane then
      parent.out.normal = 0
    end
    local source, style = self:source_of(item)
    if source and needs_track(source, item) then
      source.out[style] = 0
    end
  end
end

---Give each commit its place along the lanes, and places to the lines into it and out of it.
function Drawing:place_along()
  local to_the_right = self.direction == "LR"
  local spacing = to_the_right and TO_THE_RIGHT or UP_OR_DOWN
  -- The first place that is free for a line, and the one for a commit.
  local for_line, for_commit = 0, 0
  for _, item in ipairs(self.items) do
    if self:source_of(item) then
      item.into = for_line
      for_commit = math.max(for_commit, for_line + spacing.line)
    end
    item.at = for_commit
    local extent = #item.text
    if to_the_right then
      extent = math.max(widest(item.text, self.measure), widest(in_brackets(item.commit.tags), self.measure))
    end
    local last = item.at + math.max(extent, 1) - 1
    self.length = math.max(self.length, last + 1)
    for_line, for_commit = last + spacing.line, math.max(item.at + spacing.commit, last + spacing.text)
    for _, style in ipairs({ "normal", "dotted" }) do
      if item.out[style] then
        item.out[style] = for_line
        for_line = for_line + spacing.line
        for_commit = math.max(for_commit, for_line)
      end
    end
  end
  -- From the numbers of the next commits to their places.
  for _, item in ipairs(self.items) do
    item.next = item.next and self.items[item.next].at
  end
end

---Add a line along a lane or a track.
---@param rail mermaid_text.gitgraph.Rail
---@param from integer
---@param to integer
---@param style mermaid_text.canvas.Style
local function add_run(rail, from, to, style)
  rail.runs[#rail.runs + 1] = { from = from, to = to, style = style }
end

---Make the lines across the lanes at `along` turn at `rail`.
---@param along integer
---@param rail mermaid_text.gitgraph.Rail
---@param style mermaid_text.canvas.Style
function Drawing:add_stop(along, rail, style)
  local bus = self.buses[along]
  if not bus then
    bus = { style = style, stops = {} }
    self.buses[along] = bus
  end
  bus.stops[rail] = true
end

---Find the way of every line.
function Drawing:route()
  -- The nets by the place they start at and the lane before their track.
  ---@type table<integer, table<integer, mermaid_text.gitgraph.Net>>
  local nets = {}
  for _, item in ipairs(self.items) do
    local lane = self.lanes[item.lane]
    local parent = item.commit.parent and self.by_commit[item.commit.parent]
    if parent and parent.lane == item.lane then
      add_run(lane, parent.at, item.at, "normal")
    elseif parent then
      local out = parent.out.normal
      add_run(self.lanes[parent.lane], parent.at, out, "normal")
      self:add_stop(out, self.lanes[parent.lane], "normal")
      self:add_stop(out, lane, "normal")
      add_run(lane, out, item.at, "normal")
    end
    local source, style = self:source_of(item)
    if source then
      local into = item.into --[[@as integer]]
      local rail = self.lanes[source.lane]
      if needs_track(source, item) then
        local out = source.out[style]
        add_run(rail, source.at, out, style)
        self:add_stop(out, rail, style)
        -- On the side of the lane that the line goes to, and of one lane below it, unless that is the last.
        local below = item.lane > source.lane or (item.lane == source.lane and item.lane < #self.lanes)
        local gap = below and source.lane or source.lane - 1
        nets[out] = nets[out] or {}
        local net = nets[out][gap]
        if not net then
          net = { gap = gap, from = out, to = into, rail = { across = 0, runs = {} } }
          nets[out][gap] = net
          self.nets[#self.nets + 1] = net
          self:add_stop(out, net.rail, style)
        end
        net.to = into
        rail = net.rail
        add_run(rail, out, into, style)
      else
        add_run(rail, source.at, into, style)
      end
      self:add_stop(into, rail, style)
      self:add_stop(into, lane, style)
      add_run(lane, into, item.at, style)
    end
  end
end

---Give each net a track between its lanes that is free from its start to its end.
function Drawing:choose_tracks()
  for gap = 1, #self.lanes do
    self.tracks[gap] = {}
  end
  -- The nets start in no order: one is made when its first line ends.
  table.sort(self.nets, function(a, b)
    return a.from < b.from
  end)
  for _, net in ipairs(self.nets) do
    local tracks = self.tracks[net.gap]
    local index = 1
    while tracks[index] and tracks[index][#tracks[index]].to >= net.from do
      index = index + 1
    end
    tracks[index] = tracks[index] or {}
    table.insert(tracks[index], net)
  end
end

---Set the place across the lanes of each lane and track, and the cells they take.
function Drawing:place_across()
  local to_the_right = self.direction == "LR"
  -- What the lanes need on each side of them: their tags before them, their ids or all their texts after them.
  ---@type integer[], integer[]
  local before, after = {}, {}
  for index, branch in ipairs(self.branches) do
    before[index] = 0
    after[index] = to_the_right and 0 or math.max(self.measure.width(branch.label) - 1, 0)
  end
  for _, item in ipairs(self.items) do
    local lane, size = item.lane, #item.text
    if to_the_right then
      before[lane] = math.max(before[lane], #item.commit.tags)
    else
      size = size > 0 and widest(item.text, self.measure) + 1 or 0
    end
    after[lane] = math.max(after[lane], size)
  end
  -- Lanes side by side need more cells between them than lanes below each other.
  local step = to_the_right and 1 or 2
  local at = 0
  for index, lane in ipairs(self.lanes) do
    lane.across = at + before[index]
    local last = lane.across + after[index]
    self.breadth = last + 1
    local tracks = self.tracks[index]
    for number, nets in ipairs(tracks) do
      for _, net in ipairs(nets) do
        net.rail.across = last + number * step
      end
    end
    at = last + math.max(#tracks + 1, 2) * step
    if not to_the_right and #tracks == 0 then
      at = math.max(last + 3, lane.across + 4)
    end
  end
end

---The cell of the canvas at a place along the lanes and one across them.
---@param along integer
---@param across integer
---@return integer x
---@return integer y
function Drawing:cell_at(along, across)
  if self.direction == "LR" then
    return self.offset + along, across
  elseif self.direction == "TB" then
    return across, self.offset + along
  end
  return across, self.length - 1 - along
end

---Draw a line along the lanes or across them.
---@param canvas mermaid_text.Canvas
---@param from integer[] its place along and across
---@param to integer[]
---@param group integer
---@param style mermaid_text.canvas.Style
function Drawing:line(canvas, from, to, group, style)
  local x1, y1 = self:cell_at(from[1], from[2])
  local x2, y2 = self:cell_at(to[1], to[2])
  canvas:line(x1, y1, x2, y2, "edge", group, style)
end

---Join the line across the lanes at `along` to the lines along `rail`, which it was drawn over, where it turns.
---@param canvas mermaid_text.Canvas
---@param along integer
---@param rail mermaid_text.gitgraph.Rail
function Drawing:join(canvas, along, rail)
  local back, ahead = false, false
  for _, run in ipairs(rail.runs) do
    if run.from <= along and along <= run.to then
      back, ahead = back or run.from < along, ahead or along < run.to
    end
  end
  local sides = { LR = { Canvas.LEFT, Canvas.RIGHT }, TB = { Canvas.UP, Canvas.DOWN }, BT = { Canvas.DOWN, Canvas.UP } }
  local x, y = self:cell_at(along, rail.across)
  if back then
    canvas:connect(x, y, sides[self.direction][1], "edge")
  end
  if ahead then
    canvas:connect(x, y, sides[self.direction][2], "edge")
  end
  canvas:round(x, y)
end

---Draw every line: first those along the lanes, then those across them, which pass over the others where they do not
---turn.
---@param canvas mermaid_text.Canvas
function Drawing:draw_lines(canvas)
  ---@type mermaid_text.gitgraph.Rail[]
  local rails = {}
  for _, lane in ipairs(self.lanes) do
    rails[#rails + 1] = lane
  end
  for _, net in ipairs(self.nets) do
    rails[#rails + 1] = net.rail
  end
  for group, rail in ipairs(rails) do
    -- A normal line hides a dotted one on the same lane.
    for _, style in ipairs({ "dotted", "normal" }) do
      for _, run in ipairs(rail.runs) do
        if run.style == style then
          self:line(canvas, { run.from, rail.across }, { run.to, rail.across }, group, style)
        end
      end
    end
  end
  for along, bus in pairs(self.buses) do
    local first, last = math.huge, 0
    for rail in pairs(bus.stops) do
      first, last = math.min(first, rail.across), math.max(last, rail.across)
    end
    self:line(canvas, { along, first }, { along, last }, #rails + 1, bus.style)
    for rail in pairs(bus.stops) do
      self:join(canvas, along, rail)
    end
  end
end

---Draw the commits with their texts, and the names of the branches.
---@param canvas mermaid_text.Canvas
function Drawing:draw_texts(canvas)
  for index, branch in ipairs(self.branches) do
    local across = self.lanes[index].across
    if self.direction == "LR" then
      canvas:text(0, across, branch.label, "text")
    else
      canvas:text(across, self.direction == "TB" and 0 or self.length, branch.label, "text")
    end
  end
  for _, item in ipairs(self.items) do
    local x, y = self:cell_at(item.at, self.lanes[item.lane].across)
    canvas:box(x, y, 1, 1, MARKS[item.commit.type])
    if self.direction == "LR" then
      local tags = in_brackets(item.commit.tags)
      for number, tag in ipairs(tags) do
        canvas:text(x, y - #tags + number - 1, tag, "text")
      end
      for number, line in ipairs(item.text) do
        canvas:text(x, y + number, line, "text")
      end
    else
      -- The lines of a text go down, also where time goes up: the last one is beside the commit there.
      local top = self.direction == "TB" and y or y - #item.text + 1
      for number, line in ipairs(item.text) do
        canvas:text(x + 2, top + number - 1, line, "text")
      end
    end
  end
end

---Lay out `diagram` and draw it on a canvas.
---@param diagram mermaid_text.gitgraph.Diagram
---@param measure mermaid_text.Measure
---@param limits { rows: integer, columns: integer } the largest drawing
---@param title_rows integer the rows that the title takes above the drawing
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(diagram, measure, limits, title_rows)
  ---@type mermaid_text.gitgraph.Drawing
  local self = setmetatable({
    direction = diagram.direction,
    measure = measure,
    branches = diagram.branches,
    items = {},
    by_commit = {},
    lanes = {},
    nets = {},
    tracks = {},
    buses = {},
    length = 0,
    breadth = 0,
    offset = 0,
  }, Drawing)
  local names = {}
  for index, branch in ipairs(diagram.branches) do
    names[index] = branch.label
    self.lanes[index] = { across = 0, runs = {} }
  end
  self:add_items(diagram.commits)
  self:place_along()
  self:route()
  self:choose_tracks()
  self:place_across()
  local columns, rows
  if self.direction == "LR" then
    local name_width = widest(names, measure)
    self.offset = name_width + 2
    columns, rows = self.length > 0 and self.offset + self.length or name_width, self.breadth
  else
    -- The names are above the graph, or below one that goes up.
    self.offset = 1
    columns, rows = self.breadth, self.offset + self.length
  end
  rows = rows + title_rows
  if columns > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(columns))
  elseif rows > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(rows))
  end
  local canvas = Canvas.new(measure)
  self:draw_lines(canvas)
  self:draw_texts(canvas)
  return canvas
end

return M
