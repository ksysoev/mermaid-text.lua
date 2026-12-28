---@brief The parser of block diagrams: the source of one in, its blocks as a tree and the links between
--- them out. A block diagram is a grid that its author defines: blocks stand in the order they are named,
--- in the columns of the composite block around them. The layout is lua/mermaid_text/block_layout.lua.
---
--- The syntax is that of Mermaid 13. A line break is only white space in it: a statement may go on over
--- the next line, and a line may have several. A text is always quoted.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Blanks = require("mermaid_text.blanks")
local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local flow_scanner = require("mermaid_text.flow_scanner")

local cannot_parse, fail, unsupported = flow_scanner.cannot_parse, flow_scanner.fail, flow_scanner.unsupported

local M = {}

---What a block is: a box, a box with arrowheads on its border, a frame around blocks, or empty cells.
---@alias mermaid_text.block.Kind "leaf"|"arrow"|"composite"|"space"

---A block of the grid. One of the kind "space" has only `kind` and `cells`.
---@class mermaid_text.block.Block
---@field kind mermaid_text.block.Kind
---@field id? string nil for a composite without a name
---@field cells integer of a space: the cells of one column it takes
---@field span integer the columns it takes, at least 1
---@field shape mermaid_text.Shape of a leaf
---@field label string[]|nil of a leaf and an arrow; of a composite its title, nil without one
---@field directions table<mermaid_text.canvas.Direction, boolean> of an arrow: where it points
---@field columns integer|nil of a composite: the columns of its grid; nil for one row of all its blocks
---@field children mermaid_text.block.Block[] of a composite, in the order of their places
---@field parent mermaid_text.block.Block|nil the composite it is in; nil for the diagram itself

---A link between two blocks.
---@class mermaid_text.block.Edge
---@field from mermaid_text.block.Block
---@field to mermaid_text.block.Block
---@field line mermaid_text.Line
---@field head? mermaid_text.Head
---@field tail? mermaid_text.Head
---@field label? string[]
---@field lnum integer the line it starts on

---@class mermaid_text.BlockDiagram
---@field root mermaid_text.block.Block the composite of everything
---@field edges mermaid_text.block.Edge[]
---@field count integer the blocks, without spaces and the root

---The position in the source: that of the flowchart's scanner, whose line is one of `lines`.
---@class mermaid_text.block.Scanner: mermaid_text.flowchart.Scanner
---@field lines string[] the lines of the diagram as `text` has them
---@field raws string[] the same as `raw` has them

---A composite whose `end` is still to come.
---@class mermaid_text.block.Open
---@field block mermaid_text.block.Block
---@field lnum integer the line it starts on
---@field used boolean whether it has a statement

---@class mermaid_text.block.State
---@field by_id table<string, mermaid_text.block.Block>
---@field open mermaid_text.block.Open[] the composites around the statement; the first is the diagram itself
---@field edges mermaid_text.block.Edge[]
---@field count integer
---@field max_depth integer

---The shapes of a block, by the brackets around its text. The longer opener of two that start alike
---comes first.
---@type mermaid_text.flowchart.Brackets[]
local SHAPES = {
  { "([", "])", "stadium" },
  { "[[", "]]", "subroutine" },
  { "[(", ")]", "cylinder" },
  { "((", "))", "circle" },
  { "{{", "}}", "hexagon" },
  { "[", "]", "rect" },
  { "(", ")", "round" },
  { "{", "}", "rhombus" },
}

---The openers of shapes this package does not draw, looked for before SHAPES: a double circle, an
---ellipse, a flag, the parallelograms and trapezoids, and a box with two lines on its side.
---@type string[]
local OTHER_SHAPES = { "(((", "(-", ">", "[/", "[\\", "[|" }

---The directions of a block arrow by their word, and where each points.
---@type { [1]: string, [2]: mermaid_text.canvas.Direction[] }[]
local DIRECTIONS = {
  { "right", { "right" } },
  { "left", { "left" } },
  { "up", { "up" } },
  { "down", { "down" } },
  { "x", { "left", "right" } },
  { "y", { "up", "down" } },
}

---The heads of links by their sign.
---@type table<string, mermaid_text.Head>
local HEADS = { [">"] = "arrow", ["<"] = "arrow", x = "cross", o = "circle" }

---The unlabelled links and the closing parts of labelled ones: a pattern that gives the head's sign and the
---position after it, and the line. The longest reading is taken, as Mermaid does: `---o` has a circle.
---@type { [1]: string, [2]: mermaid_text.Line }[]
local LINKS = {
  { "^%-%-+([>xo])()", "normal" },
  { "^%-%-%-+()()", "normal" },
  { "^==+([>xo])()", "thick" },
  { "^===+()()", "thick" },
  { "^%-?%.+%-([>xo]?)()", "dotted" },
}

-- An id: Mermaid's characters, without those that never are part of one on purpose.
local ID = '^[^%(%[%-%){}%s<>:=;"]+'

-- The largest number read as it is: more is too large to draw anyway.
local MAX_NUMBER = 1000000000

---@param digits string
---@return integer
local function number(digits)
  return math.min(tonumber(digits) --[[@as integer]], MAX_NUMBER)
end

---Go to the next character that is no white space, on a line below when there is none on this one.
---@param scanner mermaid_text.block.Scanner
---@param pattern? string what is skipped on a line, from its start to a position capture; default white space
---@return boolean found false at the end of the source
local function skip_blank(scanner, pattern)
  pattern = pattern or "^%s*()"
  while true do
    scanner.pos = scanner.text:match(pattern, scanner.pos)
    if scanner.pos <= #scanner.text then
      return true
    end
    if scanner.lnum >= #scanner.lines then
      return false
    end
    scanner.lnum = scanner.lnum + 1
    scanner.text, scanner.raw, scanner.pos = scanner.lines[scanner.lnum], scanner.raws[scanner.lnum], 1
  end
end

---The captures of `pattern` at the next character that is no white space. The scanner stays where it is when
---there is no match, and goes to that character when there is one.
---@param scanner mermaid_text.block.Scanner
---@param pattern string starts with `^`
---@return any ... nil when there is no match
local function peek(scanner, pattern)
  local lnum, text, raw, pos = scanner.lnum, scanner.text, scanner.raw, scanner.pos
  if skip_blank(scanner) and scanner.text:find(pattern, scanner.pos) then
    return scanner.text:match(pattern, scanner.pos)
  end
  scanner.lnum, scanner.text, scanner.raw, scanner.pos = lnum, text, raw, pos
end

---Whether `word` is at the scanner's position, with no letter, digit or `_` after it.
---@param scanner mermaid_text.block.Scanner
---@param word string
---@return boolean
local function at_word(scanner, word)
  return scanner.text:find("^" .. word .. "%f[^%w_]", scanner.pos) ~= nil
end

---Whether a line below the scanner's has a quote: it closes a text that starts on this one.
---@param scanner mermaid_text.block.Scanner
---@return boolean
local function quoted_below(scanner)
  for lnum = scanner.lnum + 1, #scanner.lines do
    if scanner.lines[lnum]:find('"', 1, true) then
      return true
    end
  end
  return false
end

---Read the quoted text at the scanner's position and what must be right after it.
---@param scanner mermaid_text.block.Scanner
---@param closer string
---@param what string what the text is of: "a block"
---@return string|nil raw
---@return mermaid_text.Error|nil err
local function read_quoted(scanner, closer, what)
  local text, pos = scanner.text, scanner.pos
  if text:sub(pos, pos) ~= '"' then
    return fail(scanner, ("the text of %s needs double quotes"):format(what))
  elseif text:sub(pos + 1, pos + 1) == "`" then
    return unsupported(scanner, "markdown strings are")
  end
  local quote = text:find('"', pos + 1, true)
  if not quote then
    if quoted_below(scanner) then
      return unsupported(scanner, "quoted texts of several lines are")
    end
    return fail(scanner, "a quoted text is not closed")
  end
  if text:sub(quote + 1, quote + #closer) ~= closer then
    return cannot_parse(scanner)
  end
  scanner.pos = quote + 1 + #closer
  return scanner.raw:sub(pos + 1, quote - 1)
end

---The lines of the text `raw`. HTML's way to write an entity code, `&nbsp;`, is read too, as Mermaid's
---documentation of block diagrams uses it.
---@param raw string
---@return string[]
---@return boolean blank whether there is nothing to see
local function label_of(raw)
  local lines = Text.label_lines((Text.without_blank_lines(raw):gsub("&#?(%w+);", function(name)
    return Text.entity(name) and "#" .. name .. ";" or nil
  end))) or { "" }
  for _, line in ipairs(lines) do
    if line:find("%S") then
      return lines, false
    end
  end
  return lines, true
end

---What the brackets after an id say.
---@class mermaid_text.block.Outline
---@field shape? mermaid_text.Shape nil for a block arrow
---@field directions? table<mermaid_text.canvas.Direction, boolean> of a block arrow
---@field raw string the text, as it is written

---Read the directions of a block arrow, up to the `)` after them.
---@param scanner mermaid_text.block.Scanner
---@return table<mermaid_text.canvas.Direction, boolean>|nil
---@return mermaid_text.Error|nil err
local function read_directions(scanner)
  local directions = {}
  while true do
    skip_blank(scanner)
    if scanner.text:sub(scanner.pos, scanner.pos) == ")" then
      break
    end
    -- The comma between two may be left out, as in Mermaid.
    if scanner.text:sub(scanner.pos, scanner.pos) == "," then
      scanner.pos = scanner.pos + 1
      skip_blank(scanner)
    end
    local at = scanner.pos
    local found = false
    for _, direction in ipairs(DIRECTIONS) do
      local word = direction[1]
      if not found and scanner.text:sub(at, at + #word - 1) == word then
        found = true
        scanner.pos = at + #word
        for _, side in ipairs(direction[2]) do
          directions[side] = true
        end
      end
    end
    if not found then
      return cannot_parse(scanner)
    end
  end
  if not next(directions) then
    return fail(scanner, "a block arrow has no direction")
  end
  scanner.pos = scanner.pos + 1
  return directions
end

---Read the shape or the block arrow after an id, if there is one.
---@param scanner mermaid_text.block.Scanner
---@return mermaid_text.block.Outline|false|nil outline false when there is none, nil on an error
---@return mermaid_text.Error|nil err
local function read_outline(scanner)
  if not peek(scanner, "^[%[%({>]") and not peek(scanner, "^<%[") then
    return false
  end
  local text, pos = scanner.text, scanner.pos
  for _, opener in ipairs(OTHER_SHAPES) do
    if text:sub(pos, pos + #opener - 1) == opener then
      return unsupported(scanner, "block shapes of this kind are")
    end
  end
  if text:sub(pos, pos) == "<" then
    scanner.pos = pos + 2
    local raw, err = read_quoted(scanner, "]>", "a block")
    if not raw then
      return nil, err
    end
    if not peek(scanner, "^%(") then
      return fail(scanner, "a block arrow has no direction")
    end
    scanner.pos = scanner.pos + 1
    local directions
    directions, err = read_directions(scanner)
    if not directions then
      return nil, err
    end
    return { directions = directions, raw = raw }
  end
  for _, shape in ipairs(SHAPES) do
    if text:sub(pos, pos + #shape[1] - 1) == shape[1] then
      scanner.pos = pos + #shape[1]
      local raw, err = read_quoted(scanner, shape[2], "a block")
      if not raw then
        return nil, err
      end
      return { shape = shape[3], raw = raw }
    end
  end
  return cannot_parse(scanner)
end

---The position after the name of a class at `pos`, or nil when there is none. A `:` and a number at its end are the
---span of the block.
---@param text string
---@param pos integer
---@return integer|nil
local function class_end(text, pos)
  local stop = flow_scanner.id_end(text, pos)
  if not stop then
    return nil
  end
  local before_span = text:sub(pos, stop - 1):match("^.*():%d+$")
  stop = before_span and pos + before_span - 1 or stop
  return stop > pos and stop or nil
end

---A mention of a block, as it is read.
---@class mermaid_text.block.Mention
---@field id string
---@field outline mermaid_text.block.Outline|false

---Read a block: its id, and the shape and the class after it.
---@param scanner mermaid_text.block.Scanner on the id
---@return mermaid_text.block.Mention|nil
---@return mermaid_text.Error|nil err
local function read_mention(scanner)
  local id = scanner.text:match(ID, scanner.pos)
  if not id then
    return cannot_parse(scanner)
  end
  -- Ids to Mermaid, but never meant as such: syntax of flowcharts.
  if id:sub(1, 1) == "|" then
    return unsupported(scanner, "texts of links between bars are")
  elseif id:find("~~~", 1, true) then
    return unsupported(scanner, "invisible links are")
  end
  scanner.pos = scanner.pos + #id
  flow_scanner.skip_class(scanner, class_end)
  local outline, err = read_outline(scanner)
  if outline == nil then
    return nil, err
  end
  flow_scanner.skip_class(scanner, class_end)
  return { id = id, outline = outline }
end

---A link as it is read, before it joins its blocks.
---@class mermaid_text.block.Link
---@field line mermaid_text.Line
---@field head? mermaid_text.Head
---@field tail? mermaid_text.Head
---@field label? string[]
---@field lnum integer

---Read a link without a text, or the closing part of one with a text, at the scanner's position.
---@param scanner mermaid_text.block.Scanner
---@param tails string a pattern of the signs its start may have
---@return mermaid_text.block.Link|nil nil when there is none
local function read_line(scanner, tails)
  local text = scanner.text
  local tail, from = text:match("^(" .. tails .. "?)()", scanner.pos)
  for _, form in ipairs(LINKS) do
    local sign, after = text:match(form[1], from)
    if sign then
      -- The sign of a link without a head is its position, a number.
      ---@cast after integer
      scanner.pos = after
      return { line = form[2], head = HEADS[sign], tail = HEADS[tail], lnum = scanner.lnum }
    end
  end
end

---Read the link after a block, if there is one.
---@param scanner mermaid_text.block.Scanner
---@return mermaid_text.block.Link|false|nil link false when there is none, nil on an error
---@return mermaid_text.Error|nil err
local function read_link(scanner)
  if not peek(scanner, "^<?[%-=]") then
    return false
  end
  local lnum = scanner.lnum
  local link = read_line(scanner, "<")
  if link then
    return link
  end
  -- The opening part of a link with a text.
  local tail, after = scanner.text:match("^(<?)%-%-()", scanner.pos)
  if not after then
    tail, after = scanner.text:match("^(<?)%-%.()", scanner.pos)
  end
  if not after then
    tail, after = scanner.text:match("^(<?)==()", scanner.pos)
  end
  if not after then
    return cannot_parse(scanner)
  end
  local start = scanner.pos
  scanner.pos = after
  if not peek(scanner, '^"') then
    if
      scanner.text:find("%-%-", after)
      or scanner.text:find("==", after, true)
      or scanner.text:find(".-", after, true)
    then
      return fail(scanner, "the text of a link needs double quotes")
    end
    scanner.pos = start
    return cannot_parse(scanner)
  end
  local raw, err = read_quoted(scanner, "", "a link")
  if not raw then
    return nil, err
  end
  skip_blank(scanner)
  link = read_line(scanner, "[<xo]")
  if not link then
    return fail(scanner, "a link with a text is not closed")
  end
  local label, blank = label_of(raw)
  link.label = not blank and label or nil
  link.tail = link.tail or HEADS[tail]
  link.lnum = lnum
  return link
end

---The composite whose statements are being read.
---@param state mermaid_text.block.State
---@return mermaid_text.block.Block
local function current(state)
  return state.open[#state.open].block
end

---Add `block` at the next place of the grid being read.
---@param state mermaid_text.block.State
---@param block mermaid_text.block.Block
local function place(state, block)
  local parent = current(state)
  block.parent = parent
  parent.children[#parent.children + 1] = block
  if block.id then
    state.by_id[block.id] = block
  end
  state.count = state.count + 1
end

---@param id? string
---@return mermaid_text.block.Block
local function new_block(id)
  return { kind = "leaf", id = id, span = 1, shape = "rect", label = { id }, cells = 1, directions = {}, children = {} }
end

---The block that `mention` names, placed when it is new. A later mention changes the shape and the text it
---gives, and never the place.
---@param scanner mermaid_text.block.Scanner
---@param state mermaid_text.block.State
---@param mention mermaid_text.block.Mention
---@param span integer of a new block
---@return mermaid_text.block.Block|nil
---@return mermaid_text.Error|nil err
local function apply(scanner, state, mention, span)
  local id, outline = mention.id, mention.outline
  local block = state.by_id[id]
  if not block then
    block = new_block(id)
    block.span = span
    place(state, block)
  end
  if outline then
    if block.kind == "composite" then
      return unsupported(scanner, "shapes of blocks with blocks in them are")
    end
    block.kind = outline.shape and "leaf" or "arrow"
    block.shape = outline.shape or "rect"
    block.directions = outline.directions or {}
    if outline.raw ~= "" then
      block.label = label_of(outline.raw)
    end
  end
  return block
end

---Make `block` a composite, with the text of `outline` as its title.
---@param block mermaid_text.block.Block
---@param outline mermaid_text.block.Outline|false
local function compose(block, outline)
  local kept = block.kind == "composite" and block.label or nil
  block.kind, block.label = "composite", kept
  if outline then
    local label, blank = label_of(outline.raw)
    block.label = not blank and label or nil
  end
end

---Whether a word that is no id is at the scanner's position: a link cannot end there.
---@param scanner mermaid_text.block.Scanner
---@return boolean
local function at_keyword(scanner)
  return at_word(scanner, "end") or at_word(scanner, "space") or at_word(scanner, "block")
end

---Read a block, its span, and the blocks that links join to it.
---@param scanner mermaid_text.block.Scanner on the id of the first block
---@param state mermaid_text.block.State
---@param composite boolean whether the first block is a composite, whose statements follow
---@return mermaid_text.block.Block|nil first
---@return mermaid_text.Error|nil err
local function read_chain(scanner, state, composite)
  local mention, err = read_mention(scanner)
  if not mention then
    return nil, err
  end
  local digits = peek(scanner, "^:(%d+)")
  if digits then
    scanner.pos = scanner.pos + 1 + #digits
    flow_scanner.skip_class(scanner, class_end)
  end
  local link
  link, err = read_link(scanner)
  if link == nil then
    return nil, err
  end
  -- As in Mermaid, a span counts only without a link after it.
  local span = digits and not link and math.max(number(digits), 1) or 1
  local title = mention.outline
  if composite then
    mention.outline = false
  end
  local first, block
  first, err = apply(scanner, state, mention, span)
  if not first then
    return nil, err
  end
  if composite then
    compose(first, title)
  end
  block = first
  while link do
    if not skip_blank(scanner) or scanner.text:sub(scanner.pos, scanner.pos) == ";" or at_keyword(scanner) then
      return nil, errors.at_line(errors.syntax("a link has no block after it"), link.lnum)
    end
    mention, err = read_mention(scanner)
    if not mention then
      return nil, err
    end
    local to
    to, err = apply(scanner, state, mention, 1)
    if not to then
      return nil, err
    end
    state.edges[#state.edges + 1] = {
      from = block,
      to = to,
      line = link.line,
      head = link.head,
      tail = link.tail,
      label = link.label,
      lnum = link.lnum,
    }
    block = to
    link, err = read_link(scanner)
    if link == nil then
      return nil, err
    end
  end
  return first
end

---Read a composite up to its first statement: the scanner is after `block`, or on its `:`.
---@param scanner mermaid_text.block.Scanner
---@param state mermaid_text.block.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function open_composite(scanner, state)
  local lnum = scanner.lnum
  local block, err
  if scanner.text:sub(scanner.pos, scanner.pos) == ":" then
    scanner.pos = scanner.pos + 1
    if not peek(scanner, ID) or at_keyword(scanner) then
      return nil, errors.at_line(errors.syntax("`block:` has no name after it"), lnum)
    end
    block, err = read_chain(scanner, state, true)
    if not block then
      return nil, err
    end
  else
    block = new_block()
    compose(block, false)
    place(state, block)
  end
  state.open[#state.open + 1] = { block = block, lnum = lnum, used = false }
  -- Stop at once: the layout, which goes down the tree by recursion, never sees a deeper one.
  local depth = #state.open - 1
  if depth > state.max_depth then
    return nil, errors.too_large(("too large to draw (blocks nested %d deep)"):format(depth))
  end
  return true
end

---Read the statement `end`.
---@param scanner mermaid_text.block.Scanner
---@param state mermaid_text.block.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function close_composite(scanner, state)
  if #state.open == 1 then
    return fail(scanner, "`end` without a block")
  elseif not state.open[#state.open].used then
    return fail(scanner, "a block with an `end` has nothing in it")
  end
  state.open[#state.open] = nil
  scanner.pos = scanner.pos + #"end"
  return true
end

---Read `columns 3` or `columns auto`, if it is at the scanner's position. Without a number, `columns` is an id.
---@param scanner mermaid_text.block.Scanner
---@param state mermaid_text.block.State
---@return boolean
local function read_columns(scanner, state)
  if not at_word(scanner, "columns") then
    return false
  end
  local lnum, text, raw, pos = scanner.lnum, scanner.text, scanner.raw, scanner.pos
  scanner.pos = pos + #"columns"
  local value = peek(scanner, "^%d+") or peek(scanner, "^auto%f[^%w_]")
  if not value then
    scanner.lnum, scanner.text, scanner.raw, scanner.pos = lnum, text, raw, pos
    return false
  end
  scanner.pos = scanner.pos + #value
  local count = value ~= "auto" and number(value) or 0
  current(state).columns = count > 0 and count or nil
  return true
end

---Read `space` or `space:3`, if it is at the scanner's position.
---@param scanner mermaid_text.block.Scanner
---@param state mermaid_text.block.State
---@return boolean
local function read_space(scanner, state)
  if not at_word(scanner, "space") then
    return false
  end
  local digits = scanner.text:match("^space:(%d+)", scanner.pos)
  scanner.pos = scanner.pos + #"space" + (digits and 1 + #digits or 0)
  local children = current(state).children
  local space = new_block()
  space.kind, space.label, space.cells = "space", nil, digits and number(digits) or 1
  children[#children + 1] = space
  return true
end

---Whether a statement that only styles the diagram, or makes it clickable, is at the scanner's position: the rest
---of the line is part of it. `click` is an id too, so it is one of these only at the start of a line, before what
---a link or a call starts with, or with the names of a block and a callback alone.
---@param scanner mermaid_text.block.Scanner
---@return boolean
local function at_styling(scanner)
  local word = scanner.text:match("^(%a+)%s", scanner.pos)
  if word == "click" then
    local rest = scanner.pos == 1 and scanner.text:match("^click%s+[^%s]+%s+(.*)$") or ""
    -- The text of a tooltip may follow the callback.
    local callback = rest:match("^([%w_.]+)%s*;?$") or rest:match('^([%w_.]+)%s+"')
    return rest:find('^"') ~= nil
      or rest:find("^href%s") ~= nil
      or rest:find("^call%s") ~= nil
      or (callback ~= nil and callback ~= "end" and callback ~= "space")
  end
  return word ~= nil and flow_scanner.IGNORED[word] == true
end

---@param scanner mermaid_text.block.Scanner on the first character of a statement
---@param state mermaid_text.block.State
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_statement(scanner, state)
  if at_word(scanner, "end") then
    return close_composite(scanner, state)
  end
  state.open[#state.open].used = true
  if at_styling(scanner) then
    -- A link after the word: as in Mermaid, the word is no id even then.
    if scanner.text:find("^%a+%s+<?[%-=]", scanner.pos) and not at_word(scanner, "click") then
      return cannot_parse(scanner)
    end
    scanner.pos = #scanner.text + 1
    return true
  elseif at_word(scanner, "block") then
    local alias = at_word(scanner, "block%-beta") and #"block-beta"
    scanner.pos = scanner.pos + (alias or #"block")
    return open_composite(scanner, state)
  elseif read_columns(scanner, state) or read_space(scanner, state) then
    return true
  end
  local block, err = read_chain(scanner, state, false)
  return block and true, err
end

---Whether `outer` is a composite around `block`.
---@param outer mermaid_text.block.Block
---@param block mermaid_text.block.Block
---@return boolean
local function is_in(block, outer)
  local parent = block.parent
  while parent and parent ~= outer do
    parent = parent.parent
  end
  return parent ~= nil
end

---Parse the source of a block diagram.
---@param lines string[] of the source, as lua/mermaid_text/source.lua reads it
---@param measure mermaid_text.Measure what cuts the text an error quotes
---@param max_depth? integer the most blocks nested in each other; default no limit
---@return mermaid_text.BlockDiagram|nil
---@return mermaid_text.Error|nil err
function M.parse(lines, measure, max_depth)
  ---@type string[], string[]
  local raws, texts = {}, {}
  for index, line in ipairs(lines) do
    raws[index] = Blanks.strip(line)
    texts[index] = Blanks.mask(raws[index])
  end
  ---@type mermaid_text.block.Scanner
  local scanner = {
    lines = texts,
    raws = raws,
    text = texts[1] or "",
    raw = raws[1] or "",
    pos = 1,
    lnum = 1,
    measure = measure,
  }
  if not skip_blank(scanner) then
    return nil, errors.syntax("the diagram is empty")
  end
  local word, after = scanner.text:match("^([^%s;]*)()", scanner.pos)
  if not Source.is_keyword(word, { "block" }) then
    return nil, errors.unknown_type(word, measure)
  end
  scanner.pos = after
  local root = new_block()
  compose(root, false)
  ---@type mermaid_text.block.State
  local state = {
    by_id = {},
    open = { { block = root, lnum = scanner.lnum, used = false } },
    edges = {},
    count = 0,
    max_depth = max_depth or math.huge,
  }
  while skip_blank(scanner, "^[%s;]*()") do
    local ok, err = read_statement(scanner, state)
    if not ok then
      return nil, err
    end
  end
  if #state.open > 1 then
    return nil, errors.at_line(errors.syntax("a block is not closed"), state.open[#state.open].lnum)
  elseif state.count == 0 then
    return nil, errors.syntax("the diagram has no blocks")
  end
  for _, edge in ipairs(state.edges) do
    if is_in(edge.from, edge.to) or is_in(edge.to, edge.from) then
      return nil, errors.not_supported("links between a block and one in it are", edge.lnum)
    end
  end
  return { root = root, edges = state.edges, count = state.count }
end

return M
