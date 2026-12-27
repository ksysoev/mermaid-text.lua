---@brief The layout of an event modeling diagram: a grid with a lane for each row and a frame for each column. The
--- frames that do not fit in the width go on in another band below, with all the lanes again.
---
--- A column has one box, so a link may run up or down in the column of the frame it comes from, whatever the lanes on its
--- way. It enters the next box of a lane from the left, on the row of its number. When other boxes of the lane are in
--- between, it runs in a channel above or below the lane and enters the box from there. Links that enter a box at one
--- place join, and pass over all others. A link between two bands is drawn as two ends, each with the number of the frame
--- on the other side.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

-- The widest the names of the lanes and the texts of a frame get before they wrap.
local LANE_TEXT, FRAME_TEXT = 14, 30
-- The cells between the names of the lanes and the first column: a blank, the rule and a blank.
local RULE = 3
-- The cells between two columns: a line and an arrowhead.
local GAP = 2
-- The least width of a box: with room for its number and kind, and for the numbers at the ends of links.
local MIN_BOX = 11
-- The cells of a box around its text.
local BORDER = 4
-- More cells than any drawing has: a width may be a number that is no integer in Lua 5.4.
local MAX_WIDTH = 2 ^ 31

-- The groups of the lines of the grid. The links that come in at one place have the next ones, and those that go on in
-- another band the negative index of the frame they come from.
local LANE_LINE, RULE_LINE = 1, 2

---A frame with its place in a band.
---@class mermaid_text.eventmodeling.Box
---@field index integer of the frame
---@field lane integer
---@field head string[] its number, its kind and its name
---@field data string[]
---@field width integer
---@field height integer
---@field x integer
---@field before? mermaid_text.eventmodeling.Box the box before it in its lane and band
---@field above mermaid_text.eventmodeling.Port[] the links at its top side, from the left
---@field below mermaid_text.eventmodeling.Port[] the links at its bottom side, from the left

---A place on the top or the bottom side of a box where a line starts or ends.
---@class mermaid_text.eventmodeling.Port
---@field x integer
---@field order integer a port with a higher one is further to the right

---A link in a band.
---@class mermaid_text.eventmodeling.Link
---@field from mermaid_text.eventmodeling.Box
---@field port? mermaid_text.eventmodeling.Port where it leaves; nil when it leaves from the right side

---The links to a box that come in at the same place.
---@class mermaid_text.eventmodeling.Entry
---@field to mermaid_text.eventmodeling.Box
---@field group integer of its lines
---@field side "left"|"above"|"below"
---@field links mermaid_text.eventmodeling.Link[]
---@field port? mermaid_text.eventmodeling.Port where they come in, on the top or the bottom side
---@field track? integer the row of the channel they run in
---@field ends { text: string, track: integer }[] the links from another band

---The links from a box to other bands.
---@class mermaid_text.eventmodeling.Exit
---@field from mermaid_text.eventmodeling.Box
---@field port mermaid_text.eventmodeling.Port
---@field ids string[] the numbers of the frames they go to
---@field ends { text: string, track: integer }[] these numbers in lines

---The rows of a lane in a band, from the top: a channel, the boxes and another channel.
---@class mermaid_text.eventmodeling.Row
---@field above integer the rows of the channel above the boxes
---@field height integer
---@field below integer
---@field boxes integer
---@field entered boolean whether a link comes in from below, which takes a row for its arrowhead
---@field y integer of the first row of the boxes, in the band

---@class mermaid_text.eventmodeling.Band
---@field boxes mermaid_text.eventmodeling.Box[]
---@field entries mermaid_text.eventmodeling.Entry[]
---@field exits mermaid_text.eventmodeling.Exit[]
---@field rows mermaid_text.eventmodeling.Row[] by lane
---@field height integer

---A horizontal piece in a channel, whose track is still to be found.
---@class mermaid_text.eventmodeling.Piece
---@field first integer
---@field last integer
---@field place fun(track: integer) called with its track, counted from 1 at the top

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

---The lines of some data, wrapped. What is broken off a line is indented as the line is.
---@param lines string[]
---@param room integer
---@param measure mermaid_text.Measure
---@return string[]
local function wrap_data(lines, room, measure)
  local wrapped = {}
  for _, line in ipairs(lines) do
    local blanks, text = line:match("^(%s*)(.*)$")
    if measure.width(line) > room then
      blanks = blanks:sub(1, math.floor(room / 2))
    end
    for _, piece in ipairs(Text.wrap({ text }, room - #blanks, measure)) do
      wrapped[#wrapped + 1] = blanks .. piece
    end
  end
  return wrapped
end

---The most ports each frame can have on one side: for the links that come in, one for each that goes out to the side, and
---one for those to other bands.
---@param model mermaid_text.EventModel
---@return integer[]
local function count_ports(model)
  local up, down = {}, {}
  for index, frame in ipairs(model.frames) do
    up[index], down[index] = 0, 0
    for _, source in ipairs(frame.sources) do
      local side = model.frames[source].lane < frame.lane and down or up
      side[source] = side[source] + 1
    end
  end
  local counts = {}
  for index in ipairs(model.frames) do
    counts[index] = 1 + math.max(up[index], down[index] + (up[index] > 0 and 1 or 0))
  end
  return counts
end

---The frames as boxes in bands, without their links.
---@param model mermaid_text.EventModel
---@param room integer the cells for the columns
---@param measure mermaid_text.Measure
---@param most_rows integer the rows the drawing may have
---@return mermaid_text.eventmodeling.Band[]|nil
---@return integer|nil rows of a box that is higher than the drawing may be
local function place_boxes(model, room, measure, most_rows)
  ---@type mermaid_text.eventmodeling.Band[]
  local bands = {}
  -- The place for the next box in the last band, and the last box of each lane there.
  local x = 0
  ---@type table<integer, mermaid_text.eventmodeling.Box>
  local last = {}
  local text_room = math.min(FRAME_TEXT, room - BORDER)
  -- No box has more links to the boxes of its band than there are other columns.
  local most_ports = math.floor((room + GAP) / (MIN_BOX + GAP)) + 1
  local ports = count_ports(model)
  -- The wrapped lines of a data block, which many frames may share.
  ---@type table<string[], string[]>
  local wrapped = {}
  for index, frame in ipairs(model.frames) do
    local head = Text.wrap({ frame.id .. " " .. frame.kind, frame.name }, text_room, measure)
    local data = wrapped[frame.data] or wrap_data(frame.data, text_room, measure)
    wrapped[frame.data] = data
    local height = #head + 2 + (#data > 0 and #data + 1 or 0)
    if height > most_rows then
      return nil, height
    end
    local text = math.max(widest(head, measure), widest(data, measure))
    local width = math.max(MIN_BOX, text + BORDER, 2 * math.min(ports[index], most_ports) + 5)
    if #bands == 0 or x + width > room then
      bands[#bands + 1] = { boxes = {}, entries = {}, exits = {}, rows = {}, height = 0 }
      x, last = 0, {}
    end
    ---@type mermaid_text.eventmodeling.Box
    local box = {
      index = index,
      lane = frame.lane,
      head = head,
      data = data,
      width = width,
      height = height,
      x = x,
      before = last[frame.lane],
      above = {},
      below = {},
    }
    last[frame.lane] = box
    x = x + width + GAP
    local boxes = bands[#bands].boxes
    boxes[#boxes + 1] = box
  end
  return bands
end

---A new port of `box`.
---@param box mermaid_text.eventmodeling.Box
---@param side "above"|"below"
---@param order integer
---@return mermaid_text.eventmodeling.Port
local function add_port(box, side, order)
  local port = { x = 0, order = order }
  table.insert(box[side], port)
  return port
end

---Find where the links leave and enter the boxes.
---@param model mermaid_text.EventModel
---@param bands mermaid_text.eventmodeling.Band[]
local function connect_boxes(model, bands)
  local lanes = #model.lanes
  ---@type table<integer, integer>, table<integer, mermaid_text.eventmodeling.Box>
  local band_of, boxes = {}, {}
  -- The numbers of the frames in later bands that the links of a frame go to.
  ---@type table<integer, string[]>
  local later = {}
  local group = RULE_LINE
  for number, band in ipairs(bands) do
    for _, box in ipairs(band.boxes) do
      band_of[box.index], boxes[box.index] = number, box
      ---@type table<string, mermaid_text.eventmodeling.Entry>
      local entries = {}
      ---@param side "left"|"above"|"below"
      ---@return mermaid_text.eventmodeling.Entry
      local function entry_at(side)
        if not entries[side] then
          -- The port of what comes in is the first: it comes from the left.
          ---@type mermaid_text.eventmodeling.Port|nil
          local port
          if side ~= "left" then
            port = add_port(box, side --[[@as "above"|"below"]], 0)
          end
          group = group + 1
          entries[side] = { to = box, group = group, side = side, links = {}, port = port, ends = {} }
          table.insert(band.entries, entries[side])
        end
        return entries[side]
      end
      for _, source in ipairs(model.frames[box.index].sources) do
        local from = boxes[source]
        if band_of[source] ~= number then
          later[source] = later[source] or {}
          table.insert(later[source], model.frames[box.index].id)
          table.insert(entry_at("above").ends, { text = model.frames[source].id, track = 0 })
        elseif from == box.before then
          table.insert(entry_at("left").links, { from = from })
        else
          -- The further a line goes, the further to the left it leaves, so that it crosses no other line of the box.
          local free = not box.before or box.before.index < source
          local distance = 2 * math.abs(from.lane - box.lane) + (free and 1 or 0)
          local side = from.lane < box.lane and "below" or "above"
          local entry = entry_at(free and "left" or (from.lane > box.lane and "below" or "above"))
          table.insert(entry.links, { from = from, port = add_port(from, side, 2 * lanes + 2 - distance) })
        end
      end
    end
  end
  for index in ipairs(model.frames) do
    local ids, from = later[index], boxes[index]
    if ids then
      local port = add_port(from, "below", 2 * lanes + 3)
      local exits = bands[band_of[index]].exits
      exits[#exits + 1] = { from = from, port = port, ids = ids, ends = {} }
    end
  end
end

---Place the ports of a side of `box`: around its middle, with a cell between two.
---@param box mermaid_text.eventmodeling.Box
---@param ports mermaid_text.eventmodeling.Port[] changed in place
---@param first integer the first place, from the left border
---@param last integer the last one
local function place_ports(box, ports, first, last)
  -- Stable, as in place_pieces().
  ---@type table<mermaid_text.eventmodeling.Port, integer>
  local places = {}
  for index, port in ipairs(ports) do
    places[port] = index
  end
  table.sort(ports, function(a, b)
    if a.order ~= b.order then
      return a.order < b.order
    end
    return places[a] < places[b]
  end)
  local length = 2 * (#ports - 1)
  local start = math.floor((box.width - 1 - length) / 2)
  start = math.max(first, math.min(start, last - length))
  for index, port in ipairs(ports) do
    port.x = box.x + start + 2 * (index - 1)
  end
end

---Give each piece the first track it has to itself.
---@param pieces mermaid_text.eventmodeling.Piece[] of one channel
---@return integer tracks
local function place_pieces(pieces)
  -- Stable, which `table.sort()` is not: the drawing is the same on every Lua.
  ---@type table<mermaid_text.eventmodeling.Piece, integer>
  local places = {}
  for index, piece in ipairs(pieces) do
    places[piece] = index
  end
  table.sort(pieces, function(a, b)
    if a.first ~= b.first then
      return a.first < b.first
    end
    return places[a] < places[b]
  end)
  ---@type integer[] the last cell in use, by track
  local ends = {}
  for _, piece in ipairs(pieces) do
    local track = 1
    while ends[track] and ends[track] + 1 >= piece.first do
      track = track + 1
    end
    ends[track] = piece.last
    piece.place(track)
  end
  return #ends
end

---The numbers of frames in lines, with a comma between two on one line.
---@param ids string[]
---@param room integer the cells of a line, enough for one number
---@return string[]
local function join_ids(ids, room)
  local lines = {}
  for _, id in ipairs(ids) do
    local line = lines[#lines]
    if line and #line + 2 + #id <= room then
      lines[#lines] = line .. ", " .. id
    else
      lines[#lines + 1] = id
    end
  end
  return lines
end

---Place the links of a band: their ports, and their tracks in the channels between the lanes.
---@param band mermaid_text.eventmodeling.Band changed in place
---@param measure mermaid_text.Measure
local function route(band, measure)
  -- The ends of the links to other bands need the room for a number beside them.
  ---@type table<mermaid_text.eventmodeling.Box, boolean>, table<mermaid_text.eventmodeling.Box, boolean>
  local ends_above, ends_below = {}, {}
  for _, entry in ipairs(band.entries) do
    ends_above[entry.to] = ends_above[entry.to] or #entry.ends > 0
  end
  for _, exit in ipairs(band.exits) do
    ends_below[exit.from] = true
  end
  for _, box in ipairs(band.boxes) do
    place_ports(box, box.above, ends_above[box] and 4 or 1, box.width - 2)
    place_ports(box, box.below, 1, box.width - (ends_below[box] and 6 or 2))
  end

  ---@type table<integer, mermaid_text.eventmodeling.Piece[]>, table<integer, mermaid_text.eventmodeling.Piece[]>
  local above, below = {}, {}
  for lane in ipairs(band.rows) do
    above[lane], below[lane] = {}, {}
  end
  for _, entry in ipairs(band.entries) do
    local lane, port = entry.to.lane, entry.port
    local pieces = entry.side == "below" and below[lane] or above[lane]
    if port and #entry.links > 0 then
      local first = port.x
      for _, link in ipairs(entry.links) do
        first = math.min(first, link.port.x)
      end
      table.insert(pieces, {
        first = first,
        last = port.x,
        place = function(track)
          entry.track = track
        end,
      })
      band.rows[lane].entered = band.rows[lane].entered or entry.side == "below"
    end
    local x = port and port.x or 0
    -- Only an entry with a port has any.
    for _, stub in ipairs(entry.ends) do
      table.insert(pieces, {
        first = x - 1 - measure.width(stub.text),
        last = x,
        place = function(track)
          stub.track = track
        end,
      })
    end
  end
  for _, exit in ipairs(band.exits) do
    local box, x = exit.from, exit.port.x
    for index, line in ipairs(join_ids(exit.ids, box.x + box.width - 1 - (x + 2))) do
      local stub = { text = line, track = 0 }
      exit.ends[index] = stub
      table.insert(below[box.lane], {
        first = x,
        last = x + 2 + measure.width(line),
        place = function(track)
          stub.track = track
        end,
      })
    end
  end
  for lane, row in ipairs(band.rows) do
    local tracks = place_pieces(above[lane])
    -- A row for the arrowheads.
    row.above = tracks > 0 and tracks + 1 or 0
    row.below = place_pieces(below[lane]) + (row.entered and 1 or 0)
  end
end

---Find the rows of a band.
---@param band mermaid_text.eventmodeling.Band changed in place
---@param names string[][] the lines of the name of each lane
---@param measure mermaid_text.Measure
local function place_rows(band, names, measure)
  for lane in ipairs(names) do
    band.rows[lane] = { above = 0, height = 0, below = 0, boxes = 0, entered = false, y = 0 }
  end
  for _, box in ipairs(band.boxes) do
    local row = band.rows[box.lane]
    row.boxes, row.height = row.boxes + 1, math.max(row.height, box.height)
  end
  route(band, measure)
  local y = 0
  for lane, row in ipairs(band.rows) do
    -- The name is beside the first line of the boxes, below their border.
    row.height = math.max(row.height, #names[lane] + (row.boxes > 0 and 1 or 0))
    -- A line between two lanes.
    row.y = y + (lane > 1 and 1 or 0) + row.above
    y = row.y + row.height + row.below
  end
  band.height = y
end

---Draw the lanes of a band: their names, the rule beside them and the lines between them.
---@param canvas mermaid_text.Canvas
---@param band mermaid_text.eventmodeling.Band
---@param top integer the first row of the band
---@param names string[][]
---@param rule_x integer
---@param right integer the last column of the drawing
local function draw_lanes(canvas, band, top, names, rule_x, right)
  for lane, row in ipairs(band.rows) do
    if lane > 1 then
      local y = top + row.y - row.above - 1
      canvas:line(0, y, right, y, "edge", LANE_LINE, "dotted")
    end
    for index, line in ipairs(names[lane]) do
      canvas:text(0, top + row.y + index - (row.boxes > 0 and 0 or 1), line, "text")
    end
  end
  if band.height > 1 then
    canvas:line(rule_x, top, rule_x, top + band.height - 1, "node", RULE_LINE)
  else
    canvas:connect(rule_x, top, 1, "node", RULE_LINE)
  end
end

---@param canvas mermaid_text.Canvas
---@param box mermaid_text.eventmodeling.Box
---@param x integer
---@param y integer
local function draw_box(canvas, box, x, y)
  canvas:box(x, y, box.width, box.height)
  for index, line in ipairs(box.head) do
    canvas:text(x + 2, y + index, line, "text")
  end
  if #box.data > 0 then
    local rule = y + #box.head + 1
    canvas:line(x, rule, x + box.width - 1, rule, "node")
    for index, line in ipairs(box.data) do
      canvas:text(x + 2, rule + index, line, "text")
    end
  end
end

---Draw the links to a box that come in at one place.
---@param canvas mermaid_text.Canvas
---@param entry mermaid_text.eventmodeling.Entry
---@param band mermaid_text.eventmodeling.Band
---@param left integer the first column of the boxes
---@param top integer the first row of the band
local function draw_entry(canvas, entry, band, left, top)
  local box, group = entry.to, entry.group
  local row = band.rows[box.lane]
  local box_y = top + row.y
  -- The row the links run on, and where they end there.
  local y, x = box_y + 1, left + box.x - 1
  local port = entry.port
  if port then
    x = left + port.x
    if entry.side == "above" then
      y = box_y - row.above + (entry.track or 0) - 1
    else
      y = box_y + row.height + (entry.track or 0)
    end
  end
  -- The rows of the port that the line to the arrowhead starts from: the furthest one.
  local far = entry.track and y or nil
  for _, link in ipairs(entry.links) do
    local from = link.from
    local from_y = top + band.rows[from.lane].y
    if link.port then
      local link_x = left + link.port.x
      local down = from.lane < box.lane
      canvas:line(link_x, from_y + (down and from.height - 1 or 0), link_x, y, "edge", group)
      canvas:line(link_x, y, x, y, "edge", group)
    else
      canvas:line(left + from.x + from.width - 1, y, x, y, "edge", group)
    end
  end
  if not port then
    canvas:arrow(x, y, "right")
    return
  end
  for _, stub in ipairs(entry.ends) do
    local stub_y = box_y - row.above + stub.track - 1
    canvas:text(x - 1 - #stub.text, stub_y, stub.text, "text")
    canvas:connect(x, stub_y, 4, "edge", group)
    far = math.min(far or stub_y, stub_y)
  end
  if entry.side == "above" then
    canvas:line(x, far or y, x, box_y - 1, "edge", group)
    canvas:arrow(x, box_y - 1, "down")
  else
    canvas:line(x, y, x, box_y + box.height, "edge", group)
    canvas:arrow(x, box_y + box.height, "up")
  end
end

---Draw the links from a box to other bands.
---@param canvas mermaid_text.Canvas
---@param exit mermaid_text.eventmodeling.Exit
---@param band mermaid_text.eventmodeling.Band
---@param left integer
---@param top integer
local function draw_exit(canvas, exit, band, left, top)
  local box = exit.from
  local row = band.rows[box.lane]
  local x, box_y = left + exit.port.x, top + row.y
  for _, stub in ipairs(exit.ends) do
    local y = box_y + row.height + (row.entered and 1 or 0) + stub.track - 1
    canvas:line(x, box_y + box.height - 1, x, y, "edge", -box.index)
    canvas:line(x, y, x + 1, y, "edge", -box.index)
    canvas:arrow(x + 1, y, "right")
    canvas:text(x + 3, y, stub.text, "text")
  end
end

---Draw an event modeling diagram.
---@param model mermaid_text.EventModel
---@param measure mermaid_text.Measure
---@param width integer the cells the drawing may take
---@param limits table<string, integer> `rows` and `columns` of the drawing
---@param title? string of the front matter, for a diagram without one of its own
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
function M.draw(model, measure, width, limits, title)
  width = math.min(width, MAX_WIDTH)
  ---@type string[][]
  local names = {}
  local names_width = 0
  for lane, name in ipairs(model.lanes) do
    names[lane] = Text.wrap({ name }, LANE_TEXT, measure)
    names_width = math.max(names_width, widest(names[lane], measure))
  end
  local left = names_width + RULE
  if left + MIN_BOX > width then
    local message = "too large to draw (the event model needs a width of %d)"
    return nil, errors.too_large(message:format(left + MIN_BOX))
  end

  local bands, too_high = place_boxes(model, width - left, measure, limits.rows)
  if not bands then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(too_high))
  end
  connect_boxes(model, bands)
  title = model.title or title
  local above = title and Text.wrap({ title }, width, measure) or {}
  -- A blank row between two bands.
  local rows, columns = #above + #bands - 1, 0
  for _, band in ipairs(bands) do
    place_rows(band, names, measure)
    local last = band.boxes[#band.boxes]
    rows, columns = rows + band.height, math.max(columns, left + last.x + last.width)
  end
  local full = math.max(columns, widest(above, measure))
  if full > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(full))
  elseif rows > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(rows))
  end

  local canvas = require("mermaid_text.canvas").new(measure)
  local top = 0
  for _, band in ipairs(bands) do
    draw_lanes(canvas, band, top, names, names_width + 1, columns - 1)
    for _, box in ipairs(band.boxes) do
      draw_box(canvas, box, left + box.x, top + band.rows[box.lane].y)
    end
    for _, entry in ipairs(band.entries) do
      draw_entry(canvas, entry, band, left, top)
    end
    for _, exit in ipairs(band.exits) do
      draw_exit(canvas, exit, band, left, top)
    end
    top = top + band.height + 1
  end
  for index = #above, 1, -1 do
    canvas:title(above[index])
  end
  return canvas
end

return M
