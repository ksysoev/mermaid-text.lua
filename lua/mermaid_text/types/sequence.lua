---@brief The diagram type `sequence`: its keywords, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/sequence.lua), the size checks here, and the layout
--- (lua/mermaid_text/sequence_layout.lua).

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

---The largest sequence diagram that is drawn. Its layout takes a time that grows with the items
---times the participants, a few tens of milliseconds at the default sizes, but its drawing grows with
---both too: a row or more for every item, a column of text for every participant, and four
---columns for every level of blocks.
---@type table<string, integer>
local LIMITS = {
  participants = 30,
  -- Messages and notes together.
  items = 200,
  blocks = 50,
  -- How deep blocks are nested.
  block_depth = 8,
  -- Rows as `sequence_rows()` counts them. The limits above bound neither the lines of a text (`<br>`)
  -- nor the parts of a block (`else`, `and`, `option`), and each is a row over all the participants: a
  -- diagram of tens of thousands of them takes seconds.
  rows = 1000,
  -- `activate` and `deactivate` statements: they take no row, so no other limit counts them.
  activations = 1000,
  -- No other limit bounds the length of a text, and a drawing is made cell by cell: the widest one of
  -- the most rows, full of text, takes a few hundred milliseconds, one of tens of thousands of columns
  -- seconds.
  columns = 700,
}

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

---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits)
  local sequence, err = require("mermaid_text.sequence").parse(source.lines, measure)
  if not sequence then
    return nil, err
  end
  local counts = sequence.counts
  if #sequence.participants > limits.participants or counts.items > limits.items then
    local reason = "too large to draw (%d participants, %d messages and notes)"
    return nil, errors.too_large(reason:format(#sequence.participants, counts.items))
  end
  if counts.blocks > limits.blocks then
    return nil, errors.too_large(("too large to draw (%d blocks)"):format(counts.blocks))
  end
  if counts.depth > limits.block_depth then
    return nil, errors.too_large(("too large to draw (blocks nested %d deep)"):format(counts.depth))
  end
  if counts.activations > limits.activations then
    return nil, errors.too_large(("too large to draw (%d activations)"):format(counts.activations))
  end
  local rows = sequence_rows(sequence) + (source.title and 1 or 0)
  if rows > limits.rows then
    return nil, errors.too_large(("too large to draw (%d rows)"):format(rows))
  end
  local title_width = source.title and measure.width(source.title) or 0
  if title_width > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(title_width))
  end
  local canvas, draw_err = require("mermaid_text.sequence_layout").draw(sequence, measure, limits.columns)
  if canvas and source.title then
    canvas:title(source.title)
  end
  return canvas, draw_err
end

---@type mermaid_text.Type
return { name = "sequence", keywords = { "sequenceDiagram" }, limits = LIMITS, draw = draw }
