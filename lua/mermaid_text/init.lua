---@brief Mermaid diagrams as text: the source of a diagram in, the lines of a Unicode drawing
--- out. `render()` finds the diagram's type from its first word, parses it, lays it out and
--- draws it, all in Lua and at once, and remembers the result until the text changes. A diagram of
--- a type this package does not draw, or one it cannot parse, gives a short reason instead. A
--- diagram type is a parser and a layout (see TYPES): of flowcharts
--- (lua/mermaid_text/flowchart.lua, layout.lua, with the model in graph.lua) and of sequence
--- diagrams (lua/mermaid_text/sequence.lua, sequence_layout.lua). The canvas
--- (lua/mermaid_text/canvas.lua) and the reading of labels (lua/mermaid_text/text.lua) are shared.
--- Nothing here touches a buffer: the host shows the drawing.

local util = require("mermaid_text.util")

local M = {}

---A diagram type this package draws.
---@class mermaid_text.Type
---@field name string
---@field keywords string[] the words a diagram of the type starts with
---@field draw fun(lines: string[], measure: mermaid_text.Measure): mermaid_text.Canvas|nil, string|nil the canvas, or nil and a reason

---A drawn diagram.
---@class mermaid_text.Diagram
---@field lines string[] its rows as text
---@field chunks mermaid_text.canvas.Chunk[][] its rows as runs of one kind, for highlighting
---@field width integer screen columns of its widest row
---@field height integer the number of rows

---What a host may choose for a call of `render()`.
---@class mermaid_text.Options
---@field measure? mermaid_text.Measure how to measure text; default `mermaid_text.measure`

---What is remembered of a diagram's text: the drawing, or why there is none, and the functions
---that measured it. A call with other ones draws the text anew.
---@class mermaid_text.Entry
---@field diagram? mermaid_text.Diagram
---@field err? string
---@field chars fun(text: string): string[]
---@field width fun(text: string): integer

---The largest graph that is laid out. The layout is done at once, while the editor waits, and
---its time grows faster than the graph: the worst graphs of this size (long edges that cross
---many ranks) take well under a third of a second, graphs a few times larger take seconds.
M.MAX_NODES = 100
M.MAX_EDGES = 100
---The most subgraphs that are laid out. Each frame adds a border item on either side in every
---rank it spans, and nested frames are put in line round after round: hundreds of them around a
---few nodes take a third of a second and a canvas of over a thousand rows.
M.MAX_SUBGRAPHS = 50
---The largest sequence diagram that is drawn: its participants, its messages and notes together,
---its blocks, and how deep they are nested. Its layout takes a time that grows with the items
---times the participants, a few tens of milliseconds at these sizes, but its drawing grows with
---both too: a row or more for every item, a column of text for every participant, and four
---columns for every level of blocks.
M.MAX_PARTICIPANTS = 30
M.MAX_SEQUENCE_ITEMS = 200
M.MAX_BLOCKS = 50
M.MAX_BLOCK_DEPTH = 8
---The most rows of a sequence diagram that are drawn, as `sequence_rows()` counts them. The
---limits above bound neither the lines of a text (`<br>`) nor the parts of a block (`else`,
---`and`, `option`), and each is a row over all the participants: a diagram of tens of thousands
---of them takes seconds.
M.MAX_SEQUENCE_ROWS = 1000
---The most `activate` and `deactivate` statements of a sequence diagram: they take no row, so
---no other limit counts them.
M.MAX_ACTIVATIONS = 1000
---The most columns of a sequence diagram that are drawn. No other limit bounds the length of a
---text, and a drawing is made cell by cell: the widest one of the most rows, full of text, takes
---a few hundred milliseconds, one of tens of thousands of columns seconds.
M.MAX_SEQUENCE_COLUMNS = 700

---The ranks that the long links of `graph` add to the layout: a link of length n crosses n - 1
---ranks between its ends, each a point to place like a node. A link with text is at least two
---ranks long, as the layout puts its text on a rank of its own.
---@param graph mermaid_text.Graph
---@return integer
local function long_link_ranks(graph)
  local ranks = 0
  for _, edge in ipairs(graph.edges) do
    local length = edge.label and math.max(edge.length, 2) or edge.length
    ranks = ranks + length - 1
  end
  return ranks
end

---@param lines string[]
---@param measure mermaid_text.Measure
---@return mermaid_text.Canvas|nil
---@return string|nil err
local function draw_flowchart(lines, measure)
  local graph, err = require("mermaid_text.flowchart").parse(lines, measure, M.MAX_EDGES)
  if not graph then
    return nil, err
  end
  if #graph.nodes > M.MAX_NODES or #graph.edges > M.MAX_EDGES then
    return nil, ("too large to draw (%d nodes, %d edges)"):format(#graph.nodes, #graph.edges)
  end
  if #graph.subgraphs > M.MAX_SUBGRAPHS then
    return nil, ("too large to draw (%d subgraphs)"):format(#graph.subgraphs)
  end
  -- Each rank a long link crosses is laid out like a node: a few links of a thousand dashes
  -- would take seconds under the limits above.
  local ranks = long_link_ranks(graph)
  if ranks > M.MAX_NODES then
    return nil, ("too large to draw (links %d ranks longer than the shortest)"):format(ranks)
  end
  local canvas, boxes = require("mermaid_text.layout").draw(graph, measure)
  if not canvas then
    return nil, boxes --[[@as string]]
  end
  return canvas
end

---The rows that `items` take at most, as the layout places them
---(lua/mermaid_text/sequence_layout.lua): a row for each line of a text, one or two for the
---line of a message, the borders of a note and of a block, a line for each part of a block, and
---a blank row above a note, a block and a message without text, which the layout leaves out
---where there is one already.
---@param items mermaid_text.sequence.Item[]
---@return integer
local function item_rows(items)
  local rows = 0
  for _, item in ipairs(items) do
    if item.kind == "message" then
      rows = rows + math.max(#item.text, 1) + (item.from == item.to and 2 or 1)
    elseif item.kind == "note" then
      rows = rows + #item.text + 3
    elseif item.kind == "block" then
      rows = rows + 2
      for _, section in ipairs(item.sections) do
        rows = rows + 1 + math.max(item_rows(section.items), 1)
      end
    end
  end
  return rows
end

---The rows the drawing of `sequence` has at most: the boxes of its participants, a blank row
---below them, its items, and the row the lifelines end on.
---@param sequence mermaid_text.Sequence
---@return integer
local function sequence_rows(sequence)
  local box = 0
  for _, participant in ipairs(sequence.participants) do
    box = math.max(box, #participant.label + 2)
  end
  return box + 1 + item_rows(sequence.items) + 1
end

---@param lines string[]
---@param measure mermaid_text.Measure
---@return mermaid_text.Canvas|nil
---@return string|nil err
local function draw_sequence(lines, measure)
  local sequence, err = require("mermaid_text.sequence").parse(lines, measure)
  if not sequence then
    return nil, err
  end
  local counts = sequence.counts
  if #sequence.participants > M.MAX_PARTICIPANTS or counts.items > M.MAX_SEQUENCE_ITEMS then
    local reason = "too large to draw (%d participants, %d messages and notes)"
    return nil, reason:format(#sequence.participants, counts.items)
  end
  if counts.blocks > M.MAX_BLOCKS then
    return nil, ("too large to draw (%d blocks)"):format(counts.blocks)
  end
  if counts.depth > M.MAX_BLOCK_DEPTH then
    return nil, ("too large to draw (blocks nested %d deep)"):format(counts.depth)
  end
  if counts.activations > M.MAX_ACTIVATIONS then
    return nil, ("too large to draw (%d activations)"):format(counts.activations)
  end
  local rows = sequence_rows(sequence)
  if rows > M.MAX_SEQUENCE_ROWS then
    return nil, ("too large to draw (%d rows)"):format(rows)
  end
  return require("mermaid_text.sequence_layout").draw(sequence, measure, M.MAX_SEQUENCE_COLUMNS)
end

---The diagram types this package draws. The first one also gets a text that is of none of them: its
---parser words the reason.
---@type mermaid_text.Type[]
M.TYPES = {
  { name = "flowchart", keywords = { "flowchart", "graph" }, draw = draw_flowchart },
  { name = "sequence", keywords = { "sequenceDiagram" }, draw = draw_sequence },
}

---Texts remembered before the cache is emptied. An edited diagram is a new text on every
---redraw, so the cache must not grow with them.
M.CACHE_SIZE = 64

---@type table<string, mermaid_text.Entry>
local cache = {}
local cached = 0
---What the width of the text in the cached drawings depended on (`cell_env()`).
---@type string|nil
local cached_env
local stats = { hits = 0, misses = 0 }

---Why nothing is drawn while a box-drawing character takes two screen cells.
local WIDTH_REASON = "needs single-width box characters"

---What the number of screen cells a character takes depends on, as one string: 'ambiwidth', 'emoji'
---and setcellwidths(). Neovim has no event for the last one.
---@return string
local function cell_env()
  return table.concat({ vim.o.ambiwidth, tostring(vim.o.emoji), vim.json.encode(vim.fn.getcellwidths()) }, "|")
end

---The first word of a diagram, which names its type: of the first line that is not blank and
---not a `%%` comment. No-break spaces around a line are white space, as they are to the parser
---of sequence diagrams.
---@param lines string[]
---@return string|nil
local function keyword(lines)
  for _, line in ipairs(lines) do
    local text = require("mermaid_text.text").trim(line)
    if text ~= "" and not util.starts_with(text, "%%") then
      return text:match("^[^%s;]+")
    end
  end
  return nil
end

---@param lines string[]
---@return mermaid_text.Type|nil
local function type_of(lines)
  local word = keyword(lines)
  for _, kind in ipairs(M.TYPES) do
    if util.contains(kind.keywords, word) then
      return kind
    end
  end
  return nil
end

---Draw the diagram `text`, without the cache.
---@param text string
---@param measure mermaid_text.Measure
---@return mermaid_text.Diagram|nil diagram
---@return string|nil err
local function build(text, measure)
  local lines = util.split(text, "\n")
  -- A text that is no flowchart goes to the flowchart parser too: it words the reason.
  local kind = type_of(lines) or M.TYPES[1]
  -- A layout that fails must not take the rest of the buffer's rendering with it.
  local ok, canvas, err = pcall(kind.draw, lines, measure)
  if not ok then
    return nil, "cannot draw the diagram"
  end
  if not canvas then
    return nil, err or "cannot draw the diagram"
  end
  local chunks = canvas:chunks()
  return { lines = canvas:lines(chunks), chunks = chunks, width = canvas:width(), height = canvas:height() }
end

---Why no diagram can be drawn at all now, or nil when one can: the glyphs of a drawing must take
---one screen cell each. Asked on every call, as the answer may change with an option of the host.
---@param measure mermaid_text.Measure
---@return string|nil
local function unfit(measure)
  if require("mermaid_text.canvas").single_width(measure) then
    return nil
  end
  return WIDTH_REASON
end

---The measure `opts` asks for. One that is not complete is a mistake in the host's code, not in a
---diagram: an error, raised where the host called `render()`.
---@param opts mermaid_text.Options|nil
---@return mermaid_text.Measure
local function measure_of(opts)
  local measure = opts and opts.measure
  if measure == nil then
    return require("mermaid_text.measure")
  end
  if type(measure) ~= "table" then
    error("mermaid_text: opts.measure must be a table with the functions chars and width", 3)
  end
  for _, name in ipairs({ "chars", "width" }) do
    if type(measure[name]) ~= "function" then
      error(("mermaid_text: opts.measure.%s must be a function"):format(name), 3)
    end
  end
  return measure
end

---Draw a Mermaid diagram as text. The result, a reason included, is cached by `text`, for the
---functions that measured it: a host that passes the same ones on every call, not new closures,
---gets the cached drawing. The cache is dropped when the widths of characters change in Neovim
---('emoji', setcellwidths()): a drawing is laid out by them. No diagram is drawn while the
---box-drawing characters are not one screen cell wide.
---
---The drawing lines up where the screen gives text the widths `opts.measure` does: how to pass
---Neovim's is in docs/design.md, Text measuring. A measure without both functions is an error.
---@param text string the diagram's source, its lines joined by "\n"
---@param opts? mermaid_text.Options
---@return mermaid_text.Diagram|nil diagram the same table for the same text and measure, while it is cached
---@return string|nil err a short reason when there is no diagram
function M.render(text, opts)
  local measure = measure_of(opts)
  local reason = unfit(measure)
  if reason then
    return nil, reason
  end
  local env = cell_env()
  if env ~= cached_env then
    cache, cached, cached_env = {}, 0, env
  end
  local entry = cache[text]
  if entry and entry.chars == measure.chars and entry.width == measure.width then
    stats.hits = stats.hits + 1
    return entry.diagram, entry.err
  end
  stats.misses = stats.misses + 1
  if not entry then
    if cached >= M.CACHE_SIZE then
      cache, cached = {}, 0
    end
    cached = cached + 1
  end
  local diagram, err = build(text, measure)
  cache[text] = { diagram = diagram, err = err, chars = measure.chars, width = measure.width }
  return diagram, err
end

---How often `render()` found its text in the cache, and how often it did not, since `reset()`.
---@return { hits: integer, misses: integer }
function M.stats()
  return { hits = stats.hits, misses = stats.misses }
end

---Forget every cached diagram and the counts of `stats()`.
function M.reset()
  cache, cached = {}, 0
  stats = { hits = 0, misses = 0 }
end

return M
