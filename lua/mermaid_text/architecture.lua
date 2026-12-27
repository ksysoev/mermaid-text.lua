---@brief The parser of Mermaid architecture diagrams: the lines of an `architecture` diagram in, a
--- mermaid_text.architecture.Model out: groups, nodes (services and junctions), the edges between sides of nodes,
--- and the nodes to line up.
---
--- The syntax is the one of Mermaid 13. Blanks are free around every token, and a statement ends with its line.
--- An id is ASCII, and starts neither with one of the capitals `L`, `R`, `T` and `B`, which are read as a side, nor
--- with `title`. The mistakes that only show when every line is read, such as an edge to a service that is not
--- declared, are looked for in Mermaid's order: groups, services, junctions, edges, alignments. A group must come
--- after its parent; anything else may come in any order.
---
--- Styles, classes, click actions, icons that are not built in and the `title` in the diagram, which Mermaid does not
--- draw either, are read and left out. Errors are returned, not thrown.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")
local util = require("mermaid_text.util")

local M = {}

---The words an architecture diagram may start with.
---@type string[]
M.KEYWORDS = { "architecture" }

---A side of a node: left, right, top or bottom.
---@alias mermaid_text.architecture.Side "L"|"R"|"T"|"B"

---@class mermaid_text.architecture.Group
---@field id string
---@field title string[] the lines of its title; its id when it has none
---@field parent? string the id of the group it is in
---@field lnum integer

---@class mermaid_text.architecture.Node
---@field id string
---@field kind "service"|"junction"
---@field label string[] what is in the box of a service; empty for a junction
---@field shape mermaid_text.canvas.Shape
---@field group? string the id of the group it is in
---@field lnum integer

---@class mermaid_text.architecture.End
---@field node string the id of a node
---@field side mermaid_text.architecture.Side the side of the node the edge is at
---@field group boolean the edge ends at the frame of the node's group, not at the node
---@field head boolean it has an arrowhead

---@class mermaid_text.architecture.Edge
---@field from mermaid_text.architecture.End
---@field to mermaid_text.architecture.End
---@field label? string[]
---@field lnum integer

---Nodes to line up, in this order: on a row from left to right, or in a column from top to bottom.
---@class mermaid_text.architecture.Align
---@field axis "row"|"column"
---@field members string[] ids of nodes, two at least
---@field lnum integer

---@class mermaid_text.architecture.Model
---@field groups mermaid_text.architecture.Group[] a parent comes before the groups in it
---@field nodes mermaid_text.architecture.Node[]
---@field edges mermaid_text.architecture.Edge[]
---@field aligns mermaid_text.architecture.Align[]

---The icons that Mermaid has built in. Any other needs an icon pack.
---@type table<string, boolean>
local ICONS = { cloud = true, database = true, disk = true, internet = true, server = true }

---The words that are no ids.
---@type table<string, boolean>
local KEYWORDS = {
  ["architecture-beta"] = true,
  junction = true,
  service = true,
  column = true,
  group = true,
  align = true,
  row = true,
  ["in"] = true,
}

---The words that start a statement which only styles the diagram or makes it clickable. They are ids too.
---@type table<string, boolean>
local STYLING = { classDef = true, class = true, style = true, linkStyle = true, click = true }

-- A text that Mermaid draws as Markdown.
local MARKDOWN = '^"`[^`]*`"$'

---The line being read, and how far it is read.
---@class mermaid_text.architecture.Scanner
---@field text string the line, its no-break spaces made spaces
---@field pos integer byte index of the next character to read
---@field lnum integer the line's number in the diagram, from 1
---@field measure mermaid_text.Measure what cuts the text an error quotes
---@field lines string[] every line of the diagram

---The error for text that is no syntax this parser knows, from the scanner's position on.
---@param scanner mermaid_text.architecture.Scanner
---@return nil
---@return mermaid_text.Error
local function cannot_parse(scanner)
  local rest = util.trim(scanner.text:sub(scanner.pos))
  if rest == "" then
    rest = util.trim(scanner.text)
  end
  return nil, errors.cannot_parse(rest, scanner.measure, scanner.lnum)
end

---Read the text that `pattern` matches at the scanner's position, after blanks.
---@param scanner mermaid_text.architecture.Scanner
---@param pattern string without an anchor and captures
---@return string|nil text nil, with nothing read, when it does not match
local function accept(scanner, pattern)
  local text, after = scanner.text:match("^%s*(" .. pattern .. ")()", scanner.pos)
  if text then
    scanner.pos = after
  end
  return text
end

---The word at the scanner's position, after blanks: letters, digits, `_`, and `-` but not at its end.
---@param scanner mermaid_text.architecture.Scanner
---@return string|nil word nil when there is none
---@return integer after the position after it
local function peek_word(scanner)
  local first, run = scanner.text:match("^%s*()([%w_][%w_%-]*)", scanner.pos)
  if not run then
    return nil, scanner.pos
  end
  local word = run:match("^.*[%w_]")
  return word, first + #word
end

---Read `word` at the scanner's position when it is the word there.
---@param scanner mermaid_text.architecture.Scanner
---@param word string
---@return boolean read
local function accept_word(scanner, word)
  local found, after = peek_word(scanner)
  if found ~= word then
    return false
  end
  scanner.pos = after
  return true
end

---Skip the classes at the scanner's position, if there are any: `:::one,two`. They may be after each part of a statement.
---@param scanner mermaid_text.architecture.Scanner
local function skip_classes(scanner)
  accept(scanner, ":::%s*[%w_][%w_%-,]*")
end

---Read an id and the classes after it.
---@param scanner mermaid_text.architecture.Scanner
---@return string|nil id nil on an error
---@return mermaid_text.Error|nil err
local function read_id(scanner)
  local word, after = peek_word(scanner)
  if not word or KEYWORDS[word] or word:find("^[LRTB]") or word:find("^title") then
    return cannot_parse(scanner)
  end
  scanner.pos = after
  skip_classes(scanner)
  return word
end

---The position after the text in quotes at `pos`, or nil when nothing on the line closes it. A `\` escapes the
---character after it.
---@param text string
---@param pos integer
---@return integer|nil
local function after_quoted(text, pos)
  local quote = text:sub(pos, pos)
  local at = text:find("[" .. quote .. "\\]", pos + 1)
  while at do
    if text:sub(at, at) == quote then
      return at + 1
    end
    at = text:find("[" .. quote .. "\\]", at + 2)
  end
end

---The error for a quoted text that its line does not close. Mermaid lets one go on over the lines below.
---@param scanner mermaid_text.architecture.Scanner its position is at the text
---@param quote string
---@return nil
---@return mermaid_text.Error
local function not_closed(scanner, quote)
  for index = scanner.lnum + 1, #scanner.lines do
    if scanner.lines[index]:find(quote, 1, true) then
      return nil, errors.not_supported("quoted texts of several lines are", scanner.lnum)
    end
  end
  return cannot_parse(scanner)
end

---The lines of a text, none for a blank one. As in Mermaid, a pair of quotes around it is left out.
---@param scanner mermaid_text.architecture.Scanner
---@param text string
---@return string[]|nil lines nil on an error
---@return mermaid_text.Error|nil err
local function text_lines(scanner, text)
  text = util.trim(text)
  if text:find(MARKDOWN) then
    return nil, errors.not_supported("markdown strings are", scanner.lnum)
  end
  local quote = text:match("^[\"']")
  if quote and text:sub(-1) == quote then
    text = text:sub(2, -2):gsub("\\([\"'])", "%1")
  end
  return Text.label_lines(text) or {}
end

---Read a label at the scanner's position, if there is one: `[text]` or `["text"]`.
---@param scanner mermaid_text.architecture.Scanner
---@return string[]|nil lines none for no label and for a blank one; nil on an error
---@return mermaid_text.Error|nil err
local function read_label(scanner)
  local text = scanner.text
  local open = text:match("^%s*()%[", scanner.pos)
  if not open then
    return {}
  end
  scanner.pos = open
  local quote = text:match("^[\"']", open + 1)
  local after = quote and after_quoted(text, open + 1)
  if after and text:sub(after, after) == "]" then
    scanner.pos = after + 1
    return text_lines(scanner, text:sub(open + 1, after - 1))
  end
  -- A quoted text without a bracket after it is any text without brackets: `["a" b]`, `["a" ]`.
  local raw = text:match("^%[([^%[%]]+)%]", open)
  if not raw then
    if quote and not after then
      return not_closed(scanner, quote)
    end
    return cannot_parse(scanner)
  end
  scanner.pos = open + #raw + 2
  return text_lines(scanner, raw)
end

---Read the icon of a service or a group, if there is one: `(name)`, or a text in quotes for a service.
---@param scanner mermaid_text.architecture.Scanner
---@param with_text boolean whether it may be a text
---@return string|nil name nil when there is none, or on an error
---@return string[]|nil lines of a text
---@return mermaid_text.Error|nil err
local function read_icon(scanner, with_text)
  local first, quote = scanner.text:match("^%s*()([\"'])", scanner.pos)
  if quote and with_text then
    scanner.pos = first
    local after = after_quoted(scanner.text, first)
    if not after then
      local _, err = not_closed(scanner, quote)
      return nil, nil, err
    end
    scanner.pos = after
    local text = scanner.text:sub(first, after - 1)
    if text:find(MARKDOWN) then
      return nil, nil, errors.not_supported("markdown strings are", scanner.lnum)
    end
    -- Unlike in a label, a `\` may escape any character here, itself too.
    return nil, Text.label_lines((text:sub(2, -2):gsub("\\(.)", "%1")))
  end
  local icon = accept(scanner, "%([%w_:%-]+%)")
  return icon and icon:sub(2, -2)
end

---Read `in parent`, if it is there.
---@param scanner mermaid_text.architecture.Scanner
---@return string|nil parent nil when there is none, or on an error
---@return mermaid_text.Error|nil err
local function read_parent(scanner)
  if accept_word(scanner, "in") then
    return read_id(scanner)
  end
end

---Read what is after `group`: `api(cloud)[API] in parent`.
---@param scanner mermaid_text.architecture.Scanner
---@param model mermaid_text.architecture.Model
---@return mermaid_text.Error|nil err
local function read_group(scanner, model)
  local id, title, parent, err
  id, err = read_id(scanner)
  if not id then
    return err
  end
  read_icon(scanner, false)
  skip_classes(scanner)
  title, err = read_label(scanner)
  if not title then
    return err
  end
  skip_classes(scanner)
  parent, err = read_parent(scanner)
  if err then
    return err
  end
  model.groups[#model.groups + 1] =
    { id = id, title = #title > 0 and title or { id }, parent = parent, lnum = scanner.lnum }
end

---Read what is after `service`: `db(database)[Database] in api`.
---@param scanner mermaid_text.architecture.Scanner
---@param model mermaid_text.architecture.Model
---@return mermaid_text.Error|nil err
local function read_service(scanner, model)
  local id, icon, lines, label, parent, err
  id, err = read_id(scanner)
  if not id then
    return err
  end
  icon, lines, err = read_icon(scanner, true)
  if err then
    return err
  end
  skip_classes(scanner)
  label, err = read_label(scanner)
  if not label then
    return err
  end
  skip_classes(scanner)
  parent, err = read_parent(scanner)
  if err then
    return err
  end
  label = #label > 0 and label or { id }
  util.extend(label, lines or {})
  if icon and ICONS[icon] then
    label[#label + 1] = "(" .. icon .. ")"
  end
  model.nodes[#model.nodes + 1] = {
    id = id,
    kind = "service",
    label = label,
    shape = icon == "database" and "cylinder" or "rect",
    group = parent,
    lnum = scanner.lnum,
  }
end

---Read what is after `junction`: `center in api`.
---@param scanner mermaid_text.architecture.Scanner
---@param model mermaid_text.architecture.Model
---@return mermaid_text.Error|nil err
local function read_junction(scanner, model)
  local id, parent, err
  id, err = read_id(scanner)
  if not id then
    return err
  end
  parent, err = read_parent(scanner)
  if err then
    return err
  end
  model.nodes[#model.nodes + 1] =
    { id = id, kind = "junction", label = {}, shape = "rect", group = parent, lnum = scanner.lnum }
end

---Read what is after `align`: `row a b c`.
---@param scanner mermaid_text.architecture.Scanner
---@param model mermaid_text.architecture.Model
---@return mermaid_text.Error|nil err
local function read_align(scanner, model)
  local axis = accept_word(scanner, "row") and "row" or accept_word(scanner, "column") and "column"
  if not axis then
    return select(2, cannot_parse(scanner))
  end
  ---@type string[]
  local members = {}
  repeat
    local id, err = read_id(scanner)
    if not id then
      return err
    end
    members[#members + 1] = id
  until #members > 1 and not peek_word(scanner)
  model.aligns[#model.aligns + 1] = { axis = axis, members = members, lnum = scanner.lnum }
end

---Read an edge: `a{group}:R <-[label]-> L:b{group}`. Either of `<` and `>` is a head at either end.
---@param scanner mermaid_text.architecture.Scanner
---@param model mermaid_text.architecture.Model
---@return mermaid_text.Error|nil err
local function read_edge(scanner, model)
  local from, to, label, err
  from, err = read_id(scanner)
  if not from then
    return err
  end
  local from_group = accept(scanner, "{group}") ~= nil
  local from_side = accept(scanner, ":") and accept(scanner, "[LRTB]")
  if not from_side then
    return select(2, cannot_parse(scanner))
  end
  local from_head = accept(scanner, "[<>]") ~= nil
  if not accept(scanner, "%-%-") then
    if not accept(scanner, "%-") or not scanner.text:find("^%s*%[", scanner.pos) then
      return select(2, cannot_parse(scanner))
    end
    label, err = read_label(scanner)
    if not label then
      return err
    end
    if not accept(scanner, "%-") then
      return select(2, cannot_parse(scanner))
    end
  end
  local to_head = accept(scanner, "[<>]") ~= nil
  local to_side = accept(scanner, "[LRTB]")
  if not to_side or not accept(scanner, ":") then
    return select(2, cannot_parse(scanner))
  end
  to, err = read_id(scanner)
  if not to then
    return err
  end
  local to_group = accept(scanner, "{group}") ~= nil
  model.edges[#model.edges + 1] = {
    from = { node = from, side = from_side, group = from_group, head = from_head },
    to = { node = to, side = to_side, group = to_group, head = to_head },
    label = label and #label > 0 and label or nil,
    lnum = scanner.lnum,
  }
end

---What reads the statement a word starts.
---@type table<string, fun(scanner: mermaid_text.architecture.Scanner, model: mermaid_text.architecture.Model): mermaid_text.Error|nil>
local STATEMENTS = { group = read_group, service = read_service, junction = read_junction, align = read_align }

---Read the statement at the scanner's position, if there is one, up to the end of its line.
---@param scanner mermaid_text.architecture.Scanner
---@param model mermaid_text.architecture.Model
---@return mermaid_text.Error|nil err
local function read_statement(scanner, model)
  local text = scanner.text
  if
    text:find("^%s*$", scanner.pos)
    or text:find("^%s*title%s", scanner.pos)
    or text:find("^%s*title$", scanner.pos)
  then
    return nil
  end
  local word, after = peek_word(scanner)
  if STYLING[word] and text:find("^%s+[^%s:{]", after) then
    return nil
  end
  local read = STATEMENTS[word]
  if read then
    scanner.pos = after
  end
  local err = (read or read_edge)(scanner, model)
  if err then
    return err
  end
  skip_classes(scanner)
  -- A comment that lua/mermaid_text/source.lua left, as what is before it looks like the start of a text.
  if not text:find("^%s*$", scanner.pos) and not text:find("^%s*%%%%", scanner.pos) then
    return select(2, cannot_parse(scanner))
  end
end

---What an id stands for.
---@alias mermaid_text.architecture.Declared mermaid_text.architecture.Group|mermaid_text.architecture.Node

---The error for a mistake in the statement on line `lnum`.
---@param lnum integer
---@param message string with a `%s` for the id
---@param id string
---@param measure mermaid_text.Measure
---@return mermaid_text.Error
local function mistake(lnum, message, id, measure)
  return errors.at_line(errors.syntax(message:format('"' .. Text.clip(id, measure) .. '"')), lnum)
end

---The mistake in the declarations, if there is one: an id declared twice, or a parent that is no group.
---@param model mermaid_text.architecture.Model
---@param groups table<string, mermaid_text.architecture.Group> gets the groups by id
---@param nodes table<string, mermaid_text.architecture.Node> gets the nodes by id
---@param measure mermaid_text.Measure
---@return mermaid_text.Error|nil
local function check_declarations(model, groups, nodes, measure)
  ---@param item mermaid_text.architecture.Declared
  ---@param parent string|nil
  ---@return mermaid_text.Error|nil
  local function check(item, parent)
    if groups[item.id] or nodes[item.id] then
      return mistake(item.lnum, "%s is declared twice", item.id, measure)
    elseif parent == item.id then
      return mistake(item.lnum, "%s cannot be in itself", item.id, measure)
    elseif parent and nodes[parent] then
      return mistake(item.lnum, "%s is not a group", parent, measure)
    elseif parent and not groups[parent] then
      return mistake(item.lnum, "the group %s is not declared", parent, measure)
    end
  end
  for _, group in ipairs(model.groups) do
    local err = check(group, group.parent)
    if err then
      return err
    end
    groups[group.id] = group
  end
  for _, kind in ipairs({ "service", "junction" }) do
    for _, node in ipairs(model.nodes) do
      if node.kind == kind then
        local err = check(node, node.group)
        if err then
          return err
        end
        nodes[node.id] = node
      end
    end
  end
end

---Whether the group `id` is `outer` or is in it, at any depth.
---@param groups table<string, mermaid_text.architecture.Group> by id
---@param id string|nil
---@param outer string
---@return boolean
local function is_inside(groups, id, outer)
  while id and id ~= outer do
    id = groups[id].parent
  end
  return id == outer
end

---The mistake in `edge`, if there is one. The `{group}` of a node in no group is dropped, as in Mermaid.
---@param edge mermaid_text.architecture.Edge
---@param groups table<string, mermaid_text.architecture.Group> by id
---@param nodes table<string, mermaid_text.architecture.Node> by id
---@param measure mermaid_text.Measure
---@return mermaid_text.Error|nil
local function check_edge(edge, groups, nodes, measure)
  local ends = { edge.from, edge.to }
  for _, item in ipairs(ends) do
    if not nodes[item.node] and not groups[item.node] then
      return mistake(edge.lnum, "%s is not declared", item.node, measure)
    end
  end
  for _, item in ipairs(ends) do
    if groups[item.node] then
      return mistake(edge.lnum, "%s is a group: add {group} to a service in it", item.node, measure)
    end
  end
  for index, item in ipairs(ends) do
    local group, other = nodes[item.node].group, nodes[ends[3 - index].node].group
    item.group = item.group and group ~= nil
    if item.group and group == other then
      return mistake(edge.lnum, "both ends are in the group of %s, which has {group}", item.node, measure)
    elseif
      item.group and is_inside(groups, other, group --[[@as string]])
    then
      return errors.not_supported("edges from the frame of a group to what is in it are", edge.lnum)
    end
  end
  if edge.from.node == edge.to.node and edge.from.side == edge.to.side then
    return errors.not_supported("edges from a side to itself are", edge.lnum)
  end
end

---The first mistake in what the statements say about each other, in Mermaid's order.
---@param model mermaid_text.architecture.Model
---@param measure mermaid_text.Measure
---@return mermaid_text.Error|nil
local function check_model(model, measure)
  ---@type table<string, mermaid_text.architecture.Group>, table<string, mermaid_text.architecture.Node>
  local groups, nodes = {}, {}
  local err = check_declarations(model, groups, nodes, measure)
  if err then
    return err
  end
  for _, edge in ipairs(model.edges) do
    err = check_edge(edge, groups, nodes, measure)
    if err then
      return err
    end
  end
  for _, align in ipairs(model.aligns) do
    ---@type table<string, boolean>
    local seen = {}
    for _, id in ipairs(align.members) do
      if not nodes[id] then
        return mistake(align.lnum, "%s is not a service or a junction", id, measure)
      elseif seen[id] then
        return mistake(align.lnum, "%s is listed twice", id, measure)
      end
      seen[id] = true
    end
  end
end

---The line that ends the block `---` … `---` that starts on line `lnum`, which Mermaid skips.
---@param lines string[]
---@param lnum integer
---@return integer|nil last nil when no block starts there
local function block_end(lines, lnum)
  if util.trim(lines[lnum]) == "---" then
    for index = lnum + 1, #lines do
      if util.trim(lines[index]) == "---" then
        return index
      end
    end
  end
end

---Parse an architecture diagram.
---@param lines string[] the lines of the diagram, as lua/mermaid_text/source.lua gives them
---@param measure mermaid_text.Measure
---@return mermaid_text.architecture.Model|nil model
---@return mermaid_text.Error|nil err a short reason, with the line it is about when there is one
function M.parse(lines, measure)
  ---@type mermaid_text.architecture.Model|nil
  local model
  local lnum = 1
  while lnum <= #lines do
    -- A no-break space is white space to an editor.
    local text = util.trim((lines[lnum]:gsub(Text.NBSP, " ")))
    ---@type mermaid_text.architecture.Scanner
    local scanner = { text = text, pos = 1, lnum = lnum, measure = measure, lines = lines }
    if not model and text ~= "" then
      local word, after = text:match("^([^%s;]+)()")
      if not word or not Source.is_keyword(word, M.KEYWORDS) then
        return nil, errors.unknown_type(word or text, measure)
      end
      scanner.pos = after
      model = { groups = {}, nodes = {}, edges = {}, aligns = {} }
    end
    local last = model and block_end(lines, lnum)
    if last then
      lnum = last
    elseif model then
      local err = read_statement(scanner, model)
      if err then
        return nil, err
      end
    end
    lnum = lnum + 1
  end
  if not model then
    return nil, errors.syntax("the diagram is empty")
  end
  if #model.nodes == 0 and #model.groups == 0 then
    return nil, errors.syntax("the diagram has no services")
  end
  local err = check_model(model, measure)
  if err then
    return nil, err
  end
  return model
end

return M
