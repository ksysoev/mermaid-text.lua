---@brief The parser of `c4-beta` diagrams, the second syntax of Mermaid 13 for C4 diagrams: the lines of a source in, a
--- mermaid_text.Graph out (lua/mermaid_text/c4_graph.lua). It follows Mermaid's grammar
--- (packages/diagram-c4/grammar/c4beta.ebnf of its repository).
---
--- A statement is on one line: an element (`container api "API" "Serves orders." "Kotlin" :::tag`), whose body, lines of
--- elements between a `{` and a `}`, makes it a frame, a relation (`a --> b : "Reads" "SQL"`), a `title`, a `direction`, a
--- `legend` or a `style`. Any word but those that start the last four and the texts for screen readers may be an id, also
--- the name of a kind. The source comes whole from lua/mermaid_text/source.lua, so comments, directives and the texts for
--- screen readers are skipped here. As in Mermaid, directives go before anything else is read, but for those in quotes.
---
--- Of a `style`, only what has a meaning in text is drawn: the shape `cylinder` and dashed lines. Colors and the legend are
--- read and left out, and so is what Mermaid leaves out: the technology of a person or a software system, instances of
--- anything but a deployment node, and steps outside a `dynamic` diagram. Errors are returned, not thrown.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local C4Graph = require("mermaid_text.c4_graph")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

---What the diagram may be of, after its keyword.
---@type table<string, boolean>
local DIAGRAM_KINDS = { context = true, container = true, component = true, dynamic = true, deployment = true }

---What the boxes call the kinds of elements. A person has a mark that says so.
---@type table<string, string>
local TYPES = {
  person = "",
  softwareSystem = "Software System",
  container = "Container",
  component = "Component",
  group = "Group",
  deploymentNode = "Deployment Node",
  infrastructureNode = "Infrastructure Node",
}

---The words that are no id.
---@type table<string, boolean>
local RESERVED = { title = true, accTitle = true, accDescr = true, direction = true, legend = true, style = true }

---@type table<string, mermaid_text.Direction>
local DIRECTIONS = { TB = "TB", BT = "BT", LR = "LR", RL = "RL" }

---The words that open a color when a `(` is right after them.
---@type table<string, boolean>
local COLOR_FUNCTIONS = { rgb = true, rgba = true, hsl = true, hsla = true }

---How the lines of relations are drawn, by the value of `line` in a style.
---@type table<string, mermaid_text.Line>
local LINES = { solid = "normal", dashed = "dotted", dotted = "dotted" }

---What a written `\n` stands for: a line break of a label.
---@type table<string, string>
local ESCAPES = { n = "<br>" }

---What a token is. A `stray` one is a character that starts none, and an `unclosed` one a quote that nothing closes on
---its line. `end` is the end of the source.
---@alias mermaid_text.c4_beta.Kind "word"|"text"|"unclosed"|"arrow"|"tag"|"color"|"sign"|"stray"|"break"|"end"

---@class mermaid_text.c4_beta.Token
---@field kind mermaid_text.c4_beta.Kind
---@field value string the text without its quotes, the tag without its colons, and otherwise the token as it is written
---@field first integer where it starts
---@field after integer the position after it

---An element, as its statement says.
---@class mermaid_text.c4_beta.Element: mermaid_text.c4.Element
---@field kind string
---@field tags string[]
---@field parent? mermaid_text.c4_beta.Element

---@class mermaid_text.c4_beta.Relation: mermaid_text.c4.Relation
---@field tags string[]

---What the `style` statements say of a tag or a kind.
---@class mermaid_text.c4_beta.Style
---@field shape? mermaid_text.Shape
---@field line? mermaid_text.Line

---What the reading of a source has found so far.
---@class mermaid_text.c4_beta.Reader
---@field text string the lines of the source, joined by "\n", without directives but those in quotes
---@field measure mermaid_text.Measure
---@field limits table<string, integer>
---@field token mermaid_text.c4_beta.Token the next one
---@field lnum integer the line `counted` is on
---@field counted integer the position up to which the lines are counted
---@field first integer where the statement being read starts
---@field dynamic boolean whether the steps of relations are drawn
---@field title? string
---@field direction mermaid_text.Direction
---@field elements mermaid_text.c4_beta.Element[]
---@field by_id table<string, mermaid_text.c4_beta.Element>
---@field relations mermaid_text.c4_beta.Relation[]
---@field styles table<string, mermaid_text.c4_beta.Style> by the tag or the kind
---@field open { element: mermaid_text.c4_beta.Element, lnum: integer }[] the elements whose bodies are being read

---The position after the words of letters, digits and `_` at `pos`, joined by a `-` each; `pos` without any.
---@param text string
---@param pos integer
---@return integer
local function word_end(text, pos)
  local after = text:match("^[%w_]+()", pos)
  while after do
    pos = after
    after = text:match("^%-[%w_]+()", pos)
  end
  return pos
end

---The arrow at `pos`. One of three dashes ends there.
---@param text string
---@param pos integer
---@return string|nil
local function arrow_at(text, pos)
  return text:match("^<%-%->", pos)
    or text:match("^%-%->", pos)
    or text:match("^<%-%-", pos)
    or text:match("^(%-%-%-)%f[^%->]", pos)
end

---The position after the color at `pos`: a `#` with 3, 4, 6 or 8 digits.
---@param text string
---@param pos integer
---@return integer|nil
local function after_hex(text, pos)
  local digits = text:match("^#(%x+)%f[^%w_]", pos)
  local count = digits and #digits or 0
  return (count == 3 or count == 4 or count == 6 or count == 8) and pos + count + 1 or nil
end

---The position after the color whose name ends before `pos`, `rgb(…)`: its `)`, before any other bracket or comment.
---@param text string
---@param pos integer
---@return integer|nil
local function after_color(text, pos)
  local inside, after = text:match("^%(([^()\n]*)%)()", pos)
  return inside and not inside:find("%%", 1, true) and after or nil
end

---`line` without the directives outside its quoted texts and the comment that ends it: what is around one joins, also in the
---middle of a word. In a text without quotes, such as a title, a quote is a sign like others, so `skip_line()` takes out
---those that are left there.
---@param line string
---@return string
local function join_parts(line)
  ---@type string[]
  local kept = {}
  local from, pos = 1, 1
  while true do
    local found = line:find("[\"'%%]", pos)
    if not found then
      break
    elseif line:sub(found, found) ~= "%" then
      local quoted, after = Text.read_quoted(line, found, ESCAPES)
      if not quoted then
        break
      end
      pos = after
    elseif line:sub(found + 1, found + 1) ~= "%" then
      pos = found + 1
    else
      local after = Text.after_directive(line, found)
      if not after then
        break
      end
      kept[#kept + 1] = line:sub(from, found - 1)
      from, pos = after, after
    end
  end
  kept[#kept + 1] = line:sub(from)
  return table.concat(kept)
end

---The position after the white space and the comment at `pos`. No directive is left there, so a `%%{` is a comment that ends
---with its line, whatever is below it.
---@param text string
---@param pos integer
---@return integer
local function skip_comment(text, pos)
  while true do
    pos = text:match("^[ \t\r\v\f]+()", pos) or pos
    if text:sub(pos, pos + #Text.NBSP - 1) == Text.NBSP then
      pos = pos + #Text.NBSP
    elseif text:sub(pos, pos + #Text.WIDE_SPACE - 1) == Text.WIDE_SPACE then
      pos = pos + #Text.WIDE_SPACE
    else
      return text:sub(pos, pos + 1) == "%%" and Text.line_end(text, pos) or pos
    end
  end
end

---The token at `pos`, after white space and a comment.
---@param text string
---@param pos integer
---@return mermaid_text.c4_beta.Token
local function token_at(text, pos)
  pos = skip_comment(text, pos)
  ---@param kind mermaid_text.c4_beta.Kind
  ---@param after integer
  ---@param value? string
  ---@return mermaid_text.c4_beta.Token
  local function token(kind, after, value)
    return { kind = kind, value = value or text:sub(pos, after - 1), first = pos, after = after }
  end
  local char = text:sub(pos, pos)
  if char == "" then
    return token("end", pos)
  elseif char == "\n" then
    return token("break", pos + 1)
  elseif char == '"' or char == "'" then
    local line_end = Text.line_end(text, pos)
    local value, after = Text.read_quoted(text:sub(pos, line_end - 1), 1, ESCAPES)
    if not value then
      return token("unclosed", line_end)
    end
    return token("text", pos + after - 1, value)
  elseif char == ":" then
    local after = text:sub(pos, pos + 2) == ":::" and word_end(text, pos + 3) or pos + 3
    if after > pos + 3 then
      return token("tag", after, text:sub(pos + 3, after - 1))
    end
    return token("sign", pos + 1)
  elseif char == "," or char == "{" or char == "}" then
    return token("sign", pos + 1)
  elseif char == "#" then
    local after = after_hex(text, pos)
    return token(after and "color" or "stray", after or pos + 1)
  end
  local arrow = arrow_at(text, pos)
  if arrow then
    return token("arrow", pos + #arrow)
  end
  local after = word_end(text, pos)
  if after == pos then
    return token("stray", pos + 1)
  end
  local color_end = COLOR_FUNCTIONS[text:sub(pos, after - 1)] and after_color(text, after)
  return token(color_end and "color" or "word", color_end or after)
end

---Move to the token at `pos` or after it, by default the one after the next.
---@param reader mermaid_text.c4_beta.Reader
---@param pos? integer
---@return mermaid_text.c4_beta.Token passed the one that was next
local function advance(reader, pos)
  local passed = reader.token
  reader.token = token_at(reader.text, pos or passed.after)
  return passed
end

---Whether the next token is of `kind`, and `value` when there is one.
---@param reader mermaid_text.c4_beta.Reader
---@param kind mermaid_text.c4_beta.Kind
---@param value? string
---@return boolean
local function is_next(reader, kind, value)
  local token = reader.token
  return token.kind == kind and (value == nil or token.value == value)
end

---Move after the next token when it is `value`, a sign.
---@param reader mermaid_text.c4_beta.Reader
---@param value string
---@return boolean
local function accept(reader, value)
  if is_next(reader, "sign", value) then
    advance(reader)
    return true
  end
  return false
end

---Whether nothing is left of the line.
---@param reader mermaid_text.c4_beta.Reader
---@return boolean
local function at_line_end(reader)
  return is_next(reader, "break") or is_next(reader, "end")
end

---The number of the line that `pos` is on. Positions are asked for in their order, as only the lines since the last one
---are counted.
---@param reader mermaid_text.c4_beta.Reader
---@param pos integer
---@return integer
local function line_of(reader, pos)
  if pos > reader.counted then
    local _, breaks = reader.text:sub(reader.counted, pos - 1):gsub("\n", "")
    reader.lnum, reader.counted = reader.lnum + breaks, pos
  end
  return reader.lnum
end

---The error for the statement being read: what is next is not what may be there. At the end of the line, the statement is
---not complete.
---@param reader mermaid_text.c4_beta.Reader
---@return nil
---@return mermaid_text.Error
local function cannot_parse(reader)
  local token, text = reader.token, reader.text
  if token.kind == "unclosed" then
    return nil, errors.at_line(errors.syntax("a quoted text is not closed"), line_of(reader, token.first))
  end
  local pos = at_line_end(reader) and reader.first or token.first
  local rest = Text.strip(text:sub(pos, Text.line_end(text, pos) - 1))
  return nil, errors.cannot_parse(rest, reader.measure, line_of(reader, pos))
end

---Read an id.
---@param reader mermaid_text.c4_beta.Reader
---@return string|nil
---@return mermaid_text.Error|nil err
local function read_id(reader)
  if not is_next(reader, "word") or RESERVED[reader.token.value] then
    return cannot_parse(reader)
  end
  return advance(reader).value
end

---Move to the end of the line that `pos` is on.
---@param reader mermaid_text.c4_beta.Reader
---@param pos integer
---@return string passed the text from `pos` up to there, without directives and the comment that ends it
local function skip_line(reader, pos)
  local line_end = Text.line_end(reader.text, pos)
  local line = Text.without_directives(reader.text:sub(pos, line_end - 1))
  advance(reader, line_end)
  return line:match("^(.-)%%%%") or line
end

---Read a quoted text.
---@param reader mermaid_text.c4_beta.Reader
---@param left_out? boolean whether it is not drawn
---@return string[]|nil lines
---@return mermaid_text.Error|nil err
local function read_text(reader, left_out)
  if not is_next(reader, "text") then
    return cannot_parse(reader)
  end
  local token = advance(reader)
  if left_out then
    return {}
  elseif token.value:find("^`[^`]*`$") then
    return nil, errors.not_supported("markdown strings are", line_of(reader, token.first))
  end
  return Text.label_lines(Text.keep_nbsp(token.value)) or {}
end

---Read the tags at the end of a statement.
---@param reader mermaid_text.c4_beta.Reader
---@return string[]
local function read_tags(reader)
  local tags = {}
  while is_next(reader, "tag") do
    tags[#tags + 1] = advance(reader).value
  end
  return tags
end

---Read the body of an element from after its `{`: its `}`, or the end of the line, with the elements on those below.
---@param reader mermaid_text.c4_beta.Reader
---@param element mermaid_text.c4_beta.Element
---@param lnum integer the line it is on
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function open_body(reader, element, lnum)
  if accept(reader, "}") then
    return true
  elseif not at_line_end(reader) then
    return cannot_parse(reader)
  end
  reader.open[#reader.open + 1] = { element = element, lnum = lnum }
  local most = reader.limits.subgraphs
  if most and #reader.open > most + 1 then
    -- All but the last hold another one.
    return nil, C4Graph.too_many_frames(most)
  end
  return true
end

---Read an element, from its kind on.
---@param reader mermaid_text.c4_beta.Reader
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_element(reader)
  local lnum = line_of(reader, reader.first)
  local kind = advance(reader).value
  local id, id_err = read_id(reader)
  if not id then
    return nil, id_err
  end
  local name, name_err = read_text(reader)
  if not name then
    return nil, name_err
  end
  local type_name = TYPES[kind]
  ---@type string[]|nil, string[]|nil, string[]|nil, mermaid_text.Error|nil
  local descr, techn, instances, err = {}, {}, {}, nil
  if is_next(reader, "text") then
    descr, err = read_text(reader)
    if descr and is_next(reader, "text") then
      techn, err = read_text(reader, kind == "person" or kind == "softwareSystem")
    end
  end
  if not err and is_next(reader, "word", "instances") then
    advance(reader)
    instances, err = read_text(reader, kind ~= "deploymentNode")
  end
  if not descr or not techn or not instances then
    return nil, err
  elseif reader.by_id[id] then
    local message = ('the id "%s" is declared twice'):format(Text.clip(id, reader.measure))
    return nil, errors.at_line(errors.syntax(message), lnum)
  end
  local parts = {}
  parts[1] = C4Graph.bracketed(techn, type_name .. ": ") or (type_name ~= "" and "[" .. type_name .. "]" or nil)
  parts[#parts + 1] = #instances > 0 and "x" .. table.concat(instances, " ") or nil
  local open = reader.open[#reader.open]
  ---@type mermaid_text.c4_beta.Element
  local element = {
    id = id,
    kind = kind,
    name = name,
    type = #parts > 0 and table.concat(parts, " ") or nil,
    descr = descr,
    tags = read_tags(reader),
    parent = open and open.element,
  }
  reader.elements[#reader.elements + 1] = element
  reader.by_id[id] = element
  if accept(reader, "{") then
    return open_body(reader, element, lnum)
  end
  return true
end

---Read a relation, from its step or its first id on.
---@param reader mermaid_text.c4_beta.Reader
---@param step? string
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_relation(reader, step)
  local from, from_err = read_id(reader)
  if not from then
    return nil, from_err
  elseif not is_next(reader, "arrow") then
    return cannot_parse(reader)
  end
  local arrow = advance(reader).value
  local to, to_err = read_id(reader)
  if not to then
    return nil, to_err
  end
  ---@type string[]|nil, string[]|nil, mermaid_text.Error|nil
  local label, techn, err = {}, {}, nil
  if accept(reader, ":") then
    label, err = read_text(reader)
    if label and is_next(reader, "text") then
      techn, err = read_text(reader)
    end
  end
  if not label or not techn then
    return nil, err
  end
  reader.relations[#reader.relations + 1] = {
    from = from,
    to = to,
    back = arrow == "<--",
    head = arrow ~= "---" and "arrow" or nil,
    tail = arrow == "<-->" and "arrow" or nil,
    number = reader.dynamic and step and step:gsub("^0+(%d)", "%1") or nil,
    label = label,
    techn = techn,
    tags = read_tags(reader),
    lnum = line_of(reader, reader.first),
  }
  return true
end

---Whether a character that starts no token is at `pos`, right there.
---@param reader mermaid_text.c4_beta.Reader
---@param pos integer
---@return boolean
local function is_stray(reader, pos)
  local token = token_at(reader.text, pos)
  return token.kind == "stray" and token.first == pos
end

---Read a style. As in Mermaid, one with a value that cannot be read (`fill:#12`) is left out as a whole.
---@param reader mermaid_text.c4_beta.Reader
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_style(reader)
  advance(reader)
  local target, target_err = read_id(reader)
  if not target then
    return nil, target_err
  end
  ---@type mermaid_text.c4_beta.Style
  local style = {}
  repeat
    local key, key_err = read_id(reader)
    if not key then
      return nil, key_err
    elseif not accept(reader, ":") then
      return cannot_parse(reader)
    end
    local token = reader.token
    if token.kind == "stray" or (token.kind == "word" and is_stray(reader, token.after)) then
      skip_line(reader, token.first)
      return true
    elseif token.kind == "color" then
      advance(reader)
    else
      local value, value_err = read_id(reader)
      if not value then
        return nil, value_err
      elseif key == "shape" and value == "cylinder" then
        style.shape = "cylinder"
      elseif key == "line" then
        style.line = LINES[value] or style.line
      end
    end
  until not accept(reader, ",")
  local known = reader.styles[target] or {}
  reader.styles[target] = { shape = style.shape or known.shape, line = style.line or known.line }
  return true
end

---Read a statement that starts with a word that is no id.
---@param reader mermaid_text.c4_beta.Reader
---@param word string
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_reserved(reader, word)
  if word == "title" then
    local title = Text.trim(skip_line(reader, reader.token.after))
    if title:find('^"`[^`]*`"$') then
      return nil, errors.not_supported("markdown strings are", line_of(reader, reader.first))
    end
    reader.title = table.concat(C4Graph.lines_of(title), " ")
    return true
  elseif word == "style" then
    return read_style(reader)
  elseif word == "direction" or word == "legend" then
    advance(reader)
    local value = is_next(reader, "word") and reader.token.value or ""
    if word == "direction" and DIRECTIONS[value] then
      reader.direction = DIRECTIONS[value]
    elseif word == "direction" or (value ~= "on" and value ~= "off") then
      return cannot_parse(reader)
    end
    advance(reader)
    return true
  end
  local colon = skip_comment(reader.text, reader.token.after)
  if reader.text:sub(colon, colon) == ":" then
    skip_line(reader, colon + 1)
    return true
  end
  local after, unclosed = Text.after_accessibility(reader.text, reader.first)
  if unclosed then
    return nil, errors.at_line(errors.syntax("`accDescr` is not closed"), line_of(reader, reader.first))
  elseif not after then
    return cannot_parse(reader)
  end
  advance(reader, after)
  return true
end

---Read the statement that is next.
---@param reader mermaid_text.c4_beta.Reader
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_statement(reader)
  local token = reader.token
  reader.first = token.first
  if accept(reader, "}") then
    if #reader.open == 0 then
      return nil, errors.at_line(errors.syntax("`}` without a `{`"), line_of(reader, token.first))
    end
    table.remove(reader.open)
    return true
  elseif token.kind ~= "word" then
    return cannot_parse(reader)
  end
  local word, after = token.value, token_at(reader.text, token.after)
  if TYPES[word] and after.kind ~= "arrow" then
    return read_element(reader)
  elseif #reader.open > 0 then
    -- A body holds elements only.
    return cannot_parse(reader)
  elseif RESERVED[word] then
    return read_reserved(reader, word)
  elseif word:find("^%d+$") and after.kind == "sign" and after.value == ":" then
    advance(reader, after.after)
    return read_relation(reader, word)
  elseif after.kind ~= "arrow" then
    return cannot_parse(reader)
  end
  return read_relation(reader)
end

---Read the line of the keyword.
---@param reader mermaid_text.c4_beta.Reader
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
local function read_header(reader)
  while is_next(reader, "break") do
    advance(reader)
  end
  local token = reader.token
  if token.kind == "end" then
    return nil, errors.syntax("the diagram is empty")
  elseif token.kind ~= "word" or token.value ~= "c4-beta" then
    return nil, errors.unknown_type(reader.text:match("^[^%s;]+", token.first) or token.value, reader.measure)
  end
  reader.first = token.first
  advance(reader)
  if is_next(reader, "word") and DIAGRAM_KINDS[reader.token.value] then
    reader.dynamic = advance(reader).value == "dynamic"
  end
  return true
end

---Give the elements and the relations what the styles of their kinds and tags say, and the elements their marks.
---@param reader mermaid_text.c4_beta.Reader
local function apply_tags(reader)
  local styles = reader.styles
  for _, element in ipairs(reader.elements) do
    local external = false
    element.shape = styles[element.kind] and styles[element.kind].shape
    for _, tag in ipairs(element.tags) do
      external = external or tag == "external"
      element.shape = element.shape or (styles[tag] and styles[tag].shape)
    end
    local marks = { external and "«external»" or nil }
    marks[#marks + 1] = element.kind == "person" and "«person»" or nil
    element.mark = #marks > 0 and table.concat(marks, " ") or nil
  end
  for _, relation in ipairs(reader.relations) do
    -- The last tag that says something of the line counts.
    for _, tag in ipairs(relation.tags) do
      relation.line = styles[tag] and styles[tag].line or relation.line
    end
  end
end

---Parse a `c4-beta` diagram.
---@param lines string[] the lines of the diagram, as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@param limits? table<string, integer> `edges`, `subgraphs` and `node_rows`: the parse stops at one more; nil for no
---limits
---@return mermaid_text.Graph|nil graph
---@return mermaid_text.Error|string|nil title the text of the `title` statement, empty when it has none, or nil without
---the statement; without a graph the error, a short reason with the line it is about when there is one
function M.parse(lines, measure, limits)
  ---@type string[]
  local joined = {}
  for lnum, line in ipairs(lines) do
    joined[lnum] = join_parts(line)
  end
  local text = table.concat(joined, "\n")
  ---@type mermaid_text.c4_beta.Reader
  local reader = {
    text = text,
    measure = measure,
    limits = limits or {},
    token = token_at(text, 1),
    lnum = 1,
    counted = 1,
    first = 1,
    dynamic = false,
    direction = "TB",
    elements = {},
    by_id = {},
    relations = {},
    styles = {},
    open = {},
  }
  local ok, err = read_header(reader)
  while ok and not is_next(reader, "end") do
    -- A statement is alone on its line.
    if not is_next(reader, "break") then
      return cannot_parse(reader)
    end
    while is_next(reader, "break") do
      advance(reader)
    end
    if not is_next(reader, "end") then
      ok, err = read_statement(reader)
    end
  end
  if not ok then
    return nil, err
  end
  local open = reader.open[#reader.open]
  if open then
    return nil, errors.at_line(errors.syntax("the body of an element is not closed"), open.lnum)
  elseif #reader.elements == 0 and #reader.relations == 0 then
    return nil, errors.syntax("the diagram has no elements")
  end
  apply_tags(reader)
  local graph, build_err = C4Graph.build({
    direction = reader.direction,
    elements = reader.elements,
    relations = reader.relations,
    find = function(alias)
      return reader.by_id[alias]
    end,
  }, measure, reader.limits)
  if not graph then
    return nil, build_err
  end
  return graph, reader.title
end

return M
