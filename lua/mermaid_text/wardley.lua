---@brief The parser of wardley maps: the lines of a source to components with their places, the links between them, pipelines,
--- notes and the stages of evolution. It follows the grammar of Mermaid 13
--- (packages/diagram-wardley/grammar/wardley.ebnf of its repository), and builds the map in the order Mermaid does: the
--- anchors, the components, the pipelines, and then what names one of them, wherever it is in the source.
---
--- A statement ends with its line. A name is in quotes, or words of ASCII letters, digits and some signs. The source comes
--- whole from lua/mermaid_text/source.lua, so comments, directives and the texts for screen readers are skipped here.
--- Styling, which Mermaid does not have here, is ignored as in the other types.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

---An anchor or a component, or one of a pipeline.
---@class mermaid_text.wardley.Node
---@field name string as it is drawn: one line; may be empty
---@field anchor boolean
---@field visibility number from 0, at the bottom, to 1
---@field evolution number from 0, at the left, to 1
---@field marks string[] its decorators, such as "buy" and "inertia"
---@field target? number the evolution it goes to
---@field pipeline? mermaid_text.wardley.Pipeline the one it is in

---@class mermaid_text.wardley.Pipeline
---@field parent mermaid_text.wardley.Node
---@field nodes mermaid_text.wardley.Node[] at least one

---@class mermaid_text.wardley.Link
---@field from mermaid_text.wardley.Node
---@field to mermaid_text.wardley.Node another one
---@field label? string one line, not empty
---@field dotted boolean
---@field head boolean whether an arrow points to `to`
---@field tail boolean whether one points to `from`

---A text at a place of the map.
---@class mermaid_text.wardley.Note
---@field text string one line; may be empty
---@field visibility number
---@field evolution number
---@field number? string of an annotation, as it is written

---@class mermaid_text.wardley.Stage
---@field name string one line; may be empty
---@field from number the evolution it starts at, from 0 to 1
---@field to number where it ends; `from` or more

---@class mermaid_text.Wardley
---@field title? string one line, not empty
---@field nodes mermaid_text.wardley.Node[]
---@field links mermaid_text.wardley.Link[]
---@field pipelines mermaid_text.wardley.Pipeline[]
---@field notes mermaid_text.wardley.Note[]
---@field annotations mermaid_text.wardley.Note[]
---@field stages mermaid_text.wardley.Stage[] at least two

---A name as it is written, without its quotes, which tells what it names.
---@alias mermaid_text.wardley.Name string

---@class mermaid_text.wardley.RawNode
---@field name mermaid_text.wardley.Name
---@field anchor boolean
---@field visibility number
---@field evolution number
---@field marks string[]

---@class mermaid_text.wardley.RawPipeline
---@field parent mermaid_text.wardley.Name
---@field pos integer where it is in the source
---@field nodes { name: mermaid_text.wardley.Name, evolution: number }[]

---@class mermaid_text.wardley.RawLink
---@field from mermaid_text.wardley.Name
---@field to mermaid_text.wardley.Name
---@field arrow string|nil "->" when a line is all it says, "-.->", or a flow: "+>", "+<" or "+<>"
---@field dotted boolean
---@field label? string

---The statements read so far, by their kind.
---@class mermaid_text.wardley.Reader
---@field text string the lines of the source, joined by "\n"
---@field left_out table<integer, boolean> see `left_out_starts()` of lua/mermaid_text/text.lua
---@field measure mermaid_text.Measure
---@field first integer where the statement being read starts
---@field title? string
---@field stages { name: string, boundary: number|nil }[]
---@field anchors mermaid_text.wardley.RawNode[]
---@field components mermaid_text.wardley.RawNode[]
---@field pipelines mermaid_text.wardley.RawPipeline[]
---@field links mermaid_text.wardley.RawLink[]
---@field evolves { name: mermaid_text.wardley.Name, evolution: number }[]
---@field notes mermaid_text.wardley.Note[]
---@field annotations mermaid_text.wardley.Note[]

-- The stages of a map that names none.
---@type string[]
local STAGES = { "Genesis", "Custom Built", "Product", "Commodity" }

-- How the source of a component is told after it.
---@type table<string, boolean>
local STRATEGIES = { build = true, buy = true, outsource = true, market = true }

-- The arrows of a link that tell no direction.
---@type string[]
local ARROWS = { "^%-%.%->()", "^%-%->()", "^%->()", "^>()" }

---The position after the white space and the comments at `pos` on its line.
---@param text string
---@param pos integer
---@return integer
local function skip(text, pos)
  return Text.skip_comments(text, pos, false)
end

---Whether an arrow without a flow is at `pos`.
---@param text string
---@param pos integer
---@return boolean
local function at_arrow(text, pos)
  return text:find("^%-?%->", pos) ~= nil or text:find("^%-%.%->", pos) ~= nil
end

---The position after the classes (`:::name`) and icons (`::icon(name)`) at `pos`, and the white space there.
---@param text string
---@param pos integer
---@return integer
local function skip_classes(text, pos)
  pos = skip(text, pos)
  while true do
    local after = text:match("^::icon%([^)\n]*%)()", pos)
    if not after and text:find("^:::[%w_%-]", pos) then
      after = pos + 3
      while text:find("^[%w_%-]", after) and not at_arrow(text, after) do
        after = after + 1
      end
    end
    if not after then
      return pos
    end
    pos = skip(text, after)
  end
end

---The error for the line that `pos` is on, from its statement on when that starts there.
---@param reader mermaid_text.wardley.Reader
---@param pos integer
---@return mermaid_text.Error
local function cannot_parse(reader, pos)
  local text = reader.text
  local start = pos
  while start > reader.first and text:sub(start - 1, start - 1) ~= "\n" do
    start = start - 1
  end
  local line = Text.strip(text:sub(start, Text.line_end(text, start) - 1))
  return errors.cannot_parse(line, reader.measure, Text.line_of(reader.text, pos))
end

---The position after the white space and the directives at `pos`, between two parts of a name.
---@param text string
---@param pos integer
---@return integer after
---@return boolean spaced whether there is white space
local function skip_gap(text, pos)
  local spaced = false
  while true do
    local blank = text:match("^[ \t]+()", pos)
    local after = blank or Text.after_directive(text, pos)
    if not after then
      return pos, spaced
    end
    pos, spaced = after, spaced or blank ~= nil
  end
end

---Read a name, with the classes and icons after it.
---@param reader mermaid_text.wardley.Reader
---@param pos integer
---@return mermaid_text.wardley.Name|nil name nil when none starts there
---@return integer after the position after it and the white space there
---@return boolean quoted
local function read_name(reader, pos)
  local text = reader.text
  local quoted, after = Text.read_quoted(text, pos, nil, reader.left_out)
  if quoted then
    return quoted, skip_classes(text, after), true
  elseif not text:find("^[%a_]", pos) then
    return nil, pos, false
  end
  after = pos
  ---@type string[]
  local parts = {}
  while true do
    local start = after
    while text:find("^[%w_()&%-]", after) and not at_arrow(text, after) do
      after = after + 1
    end
    parts[#parts + 1] = text:sub(start, after - 1)
    -- Another word of it, or the rest of one that a directive is in.
    local further, spaced = skip_gap(text, after)
    if further == after or not text:find(spaced and "^[%a_(]" or "^[%w_()&%-]", further) or at_arrow(text, further) then
      break
    end
    parts[#parts + 1] = spaced and " " or ""
    after = further
  end
  return table.concat(parts), skip_classes(text, after), false
end

---Read `sign` and the white space after it.
---@param text string
---@param pos integer
---@param sign string
---@return integer|nil after
local function read_sign(text, pos, sign)
  return text:sub(pos, pos + #sign - 1) == sign and skip(text, pos + #sign) or nil
end

---Read a number, as it is written.
---@param text string
---@param pos integer
---@return string|nil digits
---@return integer after the position after it and the white space there
local function read_digits(text, pos)
  local digits, after = text:match("^([%-+]?[%d%.]+)()", pos)
  if not digits or not tonumber(digits) then
    return nil, pos
  end
  return digits, skip(text, after)
end

---Read a coordinate: up to 1 it is a part of the axis, and above a percentage, as in Mermaid.
---@param reader mermaid_text.wardley.Reader
---@param pos integer
---@return number|nil value from 0 to 1
---@return integer after
---@return mermaid_text.Error|nil err
local function read_coordinate(reader, pos)
  local digits, after = read_digits(reader.text, pos)
  if not digits then
    return nil, pos, cannot_parse(reader, pos)
  end
  local value = tonumber(digits) --[[@as number]]
  if value < 0 or value > 100 then
    local message = "a coordinate must be from 0 to 1, or a percentage up to 100, not %s"
    local err = errors.syntax(message:format(Text.clip(digits, reader.measure)))
    return nil, pos, errors.at_line(err, Text.line_of(reader.text, pos))
  end
  return value > 1 and value / 100 or value, after
end

---Read a list of `count` numbers in brackets.
---@param reader mermaid_text.wardley.Reader
---@param pos integer
---@param count integer
---@param read fun(reader: mermaid_text.wardley.Reader, pos: integer): number|nil, integer, mermaid_text.Error|nil
---@return number[]|nil values
---@return integer after the position after it and the white space there
---@return mermaid_text.Error|nil err
local function read_list(reader, pos, count, read)
  local text = reader.text
  ---@type number[]
  local values = {}
  local after = read_sign(text, pos, "[")
  for index = 1, count do
    if not after then
      return nil, pos, cannot_parse(reader, pos)
    end
    local value, value_end, err = read(reader, after)
    if not value then
      return nil, pos, err
    end
    values[index] = value
    after = read_sign(text, value_end, index < count and "," or "]")
  end
  if not after then
    return nil, pos, cannot_parse(reader, pos)
  end
  return values, after
end

---Read a number of pixels, which moves nothing here.
---@param reader mermaid_text.wardley.Reader
---@param pos integer
---@return number|nil value
---@return integer after
---@return mermaid_text.Error|nil err
local function read_pixels(reader, pos)
  local digits, after = read_digits(reader.text, pos)
  return tonumber(digits), after, not digits and cannot_parse(reader, pos) or nil
end

---Read what may follow the place of a component: `label [x, y]`, which is ignored, and its decorators.
---@param reader mermaid_text.wardley.Reader
---@param pos integer
---@param marks? string[] gets the decorators; nil where there are none
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_decorators(reader, pos, marks)
  local text = reader.text
  while true do
    pos = skip_classes(text, pos)
    local label = text:match("^label%s*()%[", pos)
    local mark, after = text:match("^%(%s*(%l+)%s*%)()", pos)
    if not mark then
      mark, after = text:match("^(inertia)%f[^%w_]()", pos)
    end
    if label then
      local offset, label_end, err = read_list(reader, label, 2, read_pixels)
      if not offset then
        return nil, err
      end
      pos = label_end
    elseif marks and mark and (STRATEGIES[mark] or mark == "inertia") then
      marks[#marks + 1] = mark
      pos = after
    else
      return pos
    end
  end
end

---@alias mermaid_text.wardley.Read fun(reader: mermaid_text.wardley.Reader, pos: integer): integer|nil, mermaid_text.Error|nil

---Read an anchor or a component after its keyword.
---@param reader mermaid_text.wardley.Reader
---@param pos integer
---@param anchor boolean
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_node(reader, pos, anchor)
  local name, name_end = read_name(reader, pos)
  if not name then
    return nil, cannot_parse(reader, pos)
  end
  local at, after, err = read_list(reader, name_end, 2, read_coordinate)
  if not at then
    return nil, err
  end
  ---@type mermaid_text.wardley.RawNode
  local node = { name = name, anchor = anchor, visibility = at[1], evolution = at[2], marks = {} }
  local list = anchor and reader.anchors or reader.components
  list[#list + 1] = node
  if anchor then
    return after
  end
  return read_decorators(reader, after, node.marks)
end

---Read a text in quotes and a place.
---@param reader mermaid_text.wardley.Reader
---@param pos integer
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_note(reader, pos)
  local note, note_end = Text.read_quoted(reader.text, pos)
  if not note then
    return nil, cannot_parse(reader, pos)
  end
  local at, after, err = read_list(reader, skip(reader.text, note_end), 2, read_coordinate)
  if not at then
    return nil, err
  end
  reader.notes[#reader.notes + 1] = { text = Text.quoted_line(note), visibility = at[1], evolution = at[2] }
  return after
end

---Read a number, a place and a text in quotes.
---@param reader mermaid_text.wardley.Reader
---@param pos integer
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_annotation(reader, pos)
  local text = reader.text
  local number, number_end = text:match("^(%d+)()", pos)
  local comma = number and read_sign(text, skip(text, number_end), ",")
  if not comma then
    return nil, cannot_parse(reader, pos)
  end
  local at, at_end, err = read_list(reader, comma, 2, read_coordinate)
  if not at then
    return nil, err
  end
  local note, after = Text.read_quoted(text, at_end)
  if not note then
    return nil, cannot_parse(reader, at_end)
  end
  reader.annotations[#reader.annotations + 1] =
    { number = number, text = Text.quoted_line(note), visibility = at[1], evolution = at[2] }
  return after
end

---Read the names of the stages, each with where it ends when that is given.
---@param reader mermaid_text.wardley.Reader
---@param pos integer
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_evolution(reader, pos)
  local text = reader.text
  ---@type { name: string, boundary: number|nil }[]
  local stages = {}
  ---@type integer|nil
  local next_pos = pos
  while next_pos do
    local name, after = read_name(reader, next_pos)
    if not name then
      return nil, cannot_parse(reader, next_pos)
    end
    local stage = { name = Text.quoted_line(name) }
    local at = read_sign(text, after, "@")
    if at then
      local digits
      digits, after = read_digits(text, at)
      if not digits then
        return nil, cannot_parse(reader, at)
      end
      stage.boundary = math.min(math.max(tonumber(digits) --[[@as number]], 0), 1)
    end
    local slash = read_sign(text, after, "/")
    if slash then
      local second
      second, after = read_name(reader, slash)
      if not second then
        return nil, cannot_parse(reader, slash)
      end
      stage.name = stage.name .. " / " .. Text.quoted_line(second)
    end
    stages[#stages + 1] = stage
    pos, next_pos = after, read_sign(text, after, "->")
  end
  if #stages < 2 then
    return nil, cannot_parse(reader, pos)
  end
  reader.stages = stages
  return pos
end

---Read the name of a component and where it goes.
---@param reader mermaid_text.wardley.Reader
---@param pos integer
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_evolve(reader, pos)
  local name, name_end = read_name(reader, pos)
  if not name then
    return nil, cannot_parse(reader, pos)
  end
  local evolution, after, err = read_coordinate(reader, name_end)
  if not evolution then
    return nil, err
  end
  reader.evolves[#reader.evolves + 1] = { name = name, evolution = evolution }
  return after
end

---Read a pipeline: the name of its component, and in braces components with their evolution only.
---@param reader mermaid_text.wardley.Reader
---@param pos integer
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_pipeline(reader, pos)
  local text = reader.text
  local parent, parent_end = read_name(reader, pos)
  local open = parent and read_sign(text, parent_end, "{")
  if not parent or not open then
    return nil, cannot_parse(reader, pos)
  end
  ---@type mermaid_text.wardley.RawPipeline
  local pipeline = { parent = parent, pos = pos, nodes = {} }
  pos = Text.skip_comments(text, open, true)
  while text:sub(pos, pos) ~= "}" or #pipeline.nodes == 0 do
    local start = text:match("^component%f[^%w_%-]()", pos)
    if not start then
      if pos > #text then
        local err = errors.syntax("the pipeline is not closed")
        return nil, errors.at_line(err, Text.line_of(reader.text, pipeline.pos))
      end
      return nil, cannot_parse(reader, pos)
    end
    local name, name_end = read_name(reader, skip(text, start))
    if not name then
      return nil, cannot_parse(reader, pos)
    end
    local at, at_end, err = read_list(reader, name_end, 1, read_coordinate)
    if not at then
      return nil, err
    end
    pipeline.nodes[#pipeline.nodes + 1] = { name = name, evolution = at[1] }
    local after, label_err = read_decorators(reader, at_end)
    if not after then
      return nil, label_err
    end
    pos = Text.skip_comments(text, after, true)
    if pos == after and pos <= #text and text:sub(pos, pos) ~= "}" then
      return nil, cannot_parse(reader, pos)
    end
  end
  reader.pipelines[#reader.pipelines + 1] = pipeline
  return pos + 1
end

---Read the flow of a link beside a name.
---@param text string
---@param pos integer
---@return string|nil flow
---@return integer after the position after it and the white space there
local function read_flow(text, pos)
  local flow = text:match("^%+<>", pos) or text:match("^%+[<>]", pos)
  return flow, flow and skip(text, pos + #flow) or pos
end

---Read a link.
---@param reader mermaid_text.wardley.Reader
---@param pos integer
---@return integer|nil after nil when there is none
local function read_link(reader, pos)
  local text = reader.text
  local from, from_end, from_quoted = read_name(reader, pos)
  if not from then
    return nil
  end
  local flow, after = read_flow(text, from_end)
  ---@type mermaid_text.wardley.RawLink
  local link = { from = from, to = "", dotted = false }
  -- A flow with a label: `+'text'>`.
  local label, sign, label_end = text:match("^%+'([^']*)'([<>]>?)()", after)
  if label and sign ~= ">>" then
    link.label, link.arrow, after = label, "+" .. sign, skip(text, label_end)
  else
    for _, pattern in ipairs(ARROWS) do
      local arrow_end = text:match(pattern, after)
      if arrow_end then
        link.arrow = text:sub(after, arrow_end - 1)
        link.dotted = link.arrow == "-.->"
        after = skip(text, arrow_end)
        break
      end
    end
  end
  local to, to_end, to_quoted = read_name(reader, after)
  -- Two names beside each other are a link too, but only in quotes: otherwise they are one name.
  if not to or not (flow or link.arrow or (from_quoted and to_quoted)) then
    return nil
  end
  link.to = to
  local second_flow
  second_flow, after = read_flow(text, to_end)
  link.arrow = flow or second_flow or link.arrow
  if text:sub(after, after) == ";" then
    local line_end = Text.line_end(text, after)
    local rest = Text.without_directives(text:sub(after + 1, line_end - 1))
    link.label = link.label or rest:match("^(.-)%s%%%%") or rest
    after = line_end
  end
  link.label = link.label and Text.quoted_line(Text.strip(link.label)) or nil
  link.label = link.label ~= "" and link.label or nil
  reader.links[#reader.links + 1] = link
  return after
end

---How each statement is read after its keyword and the white space there.
---@type table<string, mermaid_text.wardley.Read>
local STATEMENTS = {
  anchor = function(reader, pos)
    return read_node(reader, pos, true)
  end,
  component = function(reader, pos)
    return read_node(reader, pos, false)
  end,
  note = read_note,
  annotation = read_annotation,
  evolution = read_evolution,
  evolve = read_evolve,
  pipeline = read_pipeline,
  -- The place of the list of the annotations, which is below the map here.
  annotations = function(reader, pos)
    local at, after, err = read_list(reader, pos, 2, read_coordinate)
    return at and after or nil, err
  end,
  size = function(reader, pos)
    local size, after, err = read_list(reader, pos, 2, read_pixels)
    return size and after or nil, err
  end,
  accelerator = function(reader)
    return nil, errors.not_supported("accelerators are", Text.line_of(reader.text, reader.first))
  end,
  deaccelerator = function(reader)
    return nil, errors.not_supported("deaccelerators are", Text.line_of(reader.text, reader.first))
  end,
  title = function(reader, pos)
    local line_end = Text.line_end(reader.text, pos)
    local line = Text.without_directives(reader.text:sub(pos, line_end - 1))
    local title = Text.quoted_line(Text.strip(line:match("^(.-)%%%%") or line))
    reader.title = title ~= "" and title or nil
    return line_end
  end,
}

---Read the text for screen readers at `pos`.
---@param reader mermaid_text.wardley.Reader
---@param pos integer
---@return integer|nil after nil when there is none
---@return mermaid_text.Error|nil err
local function read_accessibility(reader, pos)
  local text = reader.text
  local word, word_end = text:match("^(acc%u%l+)()", pos)
  if word ~= "accTitle" and word ~= "accDescr" then
    return nil
  end
  local after = skip(text, word_end)
  local sign = text:sub(after, after)
  if sign == ":" then
    return Text.line_end(text, after)
  elseif sign == "{" and word == "accDescr" then
    local closer = text:find("}", after, true)
    if not closer then
      return nil, errors.at_line(errors.syntax("`accDescr` is not closed"), Text.line_of(reader.text, pos))
    end
    return closer + 1
  end
end

---Read the statement at `reader.first`.
---@param reader mermaid_text.wardley.Reader
---@return integer|nil after
---@return mermaid_text.Error|nil err
local function read_statement(reader)
  local text, first = reader.text, reader.first
  local after, err = read_accessibility(reader, first)
  if after or err then
    return after, err
  elseif text:find("^%-%-%-[ \t\r]*\n", first) then
    return nil, errors.not_supported("blocks of YAML in a diagram are", Text.line_of(reader.text, first))
  end
  local word, word_end = text:match("^([%a_][%w_%-]*)()", first)
  if STATEMENTS[word] then
    return STATEMENTS[word](reader, skip(text, word_end))
  end
  after = read_link(reader, first)
  local styling = Text.STYLING_WORDS[word]
  if after and not (styling and text:find("^[^\n]", skip_classes(text, after))) then
    return after
  elseif styling then
    reader.links[#reader.links] = not after and reader.links[#reader.links] or nil
    return Text.line_end(text, first)
  end
  return nil, cannot_parse(reader, first)
end

---The nodes of a map by what names them.
---@class mermaid_text.wardley.Names
---@field nodes mermaid_text.wardley.Node[]
---@field by_id table<string, mermaid_text.wardley.Node>
---@field by_name table<mermaid_text.wardley.Name, mermaid_text.wardley.Node> those of pipelines, by their names alone

---Add a node, or change the one that is there: as in Mermaid, the last one says where it is.
---@param names mermaid_text.wardley.Names changed in place
---@param id string
---@param raw mermaid_text.wardley.RawNode
---@return mermaid_text.wardley.Node
local function add_node(names, id, raw)
  local node = names.by_id[id]
  if not node then
    node = { name = "", anchor = false, visibility = 0, evolution = 0, marks = {} }
    names.by_id[id] = node
    names.nodes[#names.nodes + 1] = node
  end
  node.name, node.anchor, node.marks = Text.quoted_line(raw.name), raw.anchor, raw.marks
  node.visibility, node.evolution = raw.visibility, raw.evolution
  return node
end

---Add the components of the pipelines. The last pipeline of a component is the one that is drawn, as in Mermaid.
---@param names mermaid_text.wardley.Names changed in place
---@param reader mermaid_text.wardley.Reader
---@return mermaid_text.wardley.Pipeline[]|nil
---@return mermaid_text.Error|nil err
local function add_pipelines(names, reader)
  ---@type mermaid_text.wardley.Pipeline[]
  local pipelines = {}
  ---@type table<string, integer>
  local places = {}
  for _, raw in ipairs(reader.pipelines) do
    local parent = names.by_id[raw.parent]
    if not parent then
      return nil, errors.at_line(errors.syntax("the pipeline is of no component"), Text.line_of(reader.text, raw.pos))
    end
    local place = places[raw.parent] or #pipelines + 1
    local pipeline = { parent = parent, nodes = {} }
    places[raw.parent], pipelines[place] = place, pipeline
    for _, item in ipairs(raw.nodes) do
      local node = add_node(names, raw.parent .. "_" .. item.name, {
        name = item.name,
        anchor = false,
        visibility = parent.visibility,
        evolution = item.evolution,
        marks = {},
      })
      node.pipeline = pipeline
      names.by_name[item.name] = names.by_name[item.name] or node
    end
  end
  ---@type table<mermaid_text.wardley.Pipeline, boolean>
  local drawn = {}
  for _, pipeline in ipairs(pipelines) do
    drawn[pipeline] = true
  end
  for _, node in ipairs(names.nodes) do
    if node.pipeline and drawn[node.pipeline] then
      table.insert(node.pipeline.nodes, node)
    else
      -- It stays on the map when another pipeline replaced its own.
      node.pipeline = nil
    end
  end
  ---@type mermaid_text.wardley.Pipeline[]
  local kept = {}
  for _, pipeline in ipairs(pipelines) do
    kept[#kept + 1] = #pipeline.nodes > 0 and pipeline or nil
  end
  return kept
end

---The stages with their places: where they are said to end when each one says it, and otherwise all as wide.
---@param raw { name: string, boundary: number|nil }[]
---@return mermaid_text.wardley.Stage[]
local function place_stages(raw)
  local given = true
  for _, stage in ipairs(raw) do
    given = given and stage.boundary ~= nil
  end
  ---@type mermaid_text.wardley.Stage[]
  local stages = {}
  local from = 0
  for index, stage in ipairs(raw) do
    local to = given and math.max(stage.boundary, from) or index / #raw
    stages[index] = { name = stage.name, from = from, to = to }
    from = to
  end
  return stages
end

---The map that the statements describe.
---@param reader mermaid_text.wardley.Reader
---@return mermaid_text.Wardley|nil
---@return mermaid_text.Error|nil err
local function build(reader)
  ---@type mermaid_text.wardley.Names
  local names = { nodes = {}, by_id = {}, by_name = {} }
  for _, list in ipairs({ reader.anchors, reader.components }) do
    for _, raw in ipairs(list) do
      add_node(names, raw.name, raw)
    end
  end
  local pipelines, err = add_pipelines(names, reader)
  if not pipelines then
    return nil, err
  end
  ---@type table<mermaid_text.wardley.Node, integer>
  local indexes = {}
  for index, node in ipairs(names.nodes) do
    indexes[node] = index
  end
  ---@type mermaid_text.wardley.Link[]
  local links = {}
  ---@type table<string, boolean>
  local known = {}
  for _, raw in ipairs(reader.links) do
    local from = names.by_id[raw.from] or names.by_name[raw.from]
    local to = names.by_id[raw.to] or names.by_name[raw.to]
    -- Mermaid leaves out a link that names no component, and one of a component to itself.
    if from and to and from ~= to then
      local head = raw.arrow == "+>" or raw.arrow == "+<>"
      local tail = raw.arrow == "+<" or raw.arrow == "+<>"
      -- One written twice alike is over the first one in Mermaid.
      local key = ("%d %d %s %s %s %s"):format(
        indexes[from],
        indexes[to],
        tostring(head),
        tostring(tail),
        tostring(raw.dotted),
        raw.label or ""
      )
      if not known[key] then
        known[key] = true
        links[#links + 1] = { from = from, to = to, label = raw.label, dotted = raw.dotted, head = head, tail = tail }
      end
    end
  end
  for _, evolve in ipairs(reader.evolves) do
    -- One of a pipeline goes by its whole name only, as in Mermaid: `Parent_Name`.
    local node = names.by_id[evolve.name]
    if node then
      node.target = evolve.evolution
    end
  end
  return {
    title = reader.title,
    nodes = names.nodes,
    links = links,
    pipelines = pipelines,
    notes = reader.notes,
    annotations = reader.annotations,
    stages = place_stages(reader.stages),
  }
end

---Read the source of a wardley map.
---@param lines string[] as `read()` of lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@param left_out? table<integer, boolean> the lines that are no part of a text, as `read()` gives them
---@return mermaid_text.Wardley|nil
---@return mermaid_text.Error|nil err
function M.parse(lines, measure, left_out)
  ---@type mermaid_text.wardley.Reader
  local reader = {
    text = Text.quote_attributes(table.concat(lines, "\n")),
    left_out = Text.left_out_starts(lines, left_out),
    measure = measure,
    first = 1,
    stages = {},
    anchors = {},
    components = {},
    pipelines = {},
    links = {},
    evolves = {},
    notes = {},
    annotations = {},
  }
  for index, name in ipairs(STAGES) do
    reader.stages[index] = { name = name }
  end
  local text = reader.text
  local start = Text.skip_comments(text, 1, true)
  if start > #text then
    return nil, errors.syntax("the diagram is empty")
  end
  reader.first = start
  local word, word_end = text:match("^([%w%-]*)()", start)
  if not Source.is_keyword(word, { "wardley" }) then
    return nil, cannot_parse(reader, start)
  end
  -- The first statement may be on the line of the keyword.
  local pos = Text.skip_comments(text, word_end, true)
  if pos == word_end and pos <= #text then
    return nil, cannot_parse(reader, start)
  end
  while pos <= #text do
    reader.first = pos
    local after, err = read_statement(reader)
    if not after then
      return nil, err
    end
    after = skip_classes(text, after)
    if after <= #text and text:sub(after, after) ~= "\n" then
      return nil, cannot_parse(reader, after)
    end
    pos = Text.skip_comments(text, after, true)
  end
  return build(reader)
end

return M
