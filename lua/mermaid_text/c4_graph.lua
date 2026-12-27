---@brief What the parsers of C4 diagrams share (lua/mermaid_text/c4.lua and lua/mermaid_text/c4_beta.lua): from the
--- elements and the relations they read to a mermaid_text.Graph. An element is a node: its marks, its name and its type in
--- the label, its description in a compartment. One that holds others is a subgraph, and a relation is an edge with its
--- label and its technology. Errors are returned, not thrown.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Graph = require("mermaid_text.graph")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local M = {}

---The cells a text wraps at: the widest a box is inside.
---@type integer
local TEXT_WIDTH = 40

---An element, or a boundary: it is a frame when it holds something, and a box otherwise.
---@class mermaid_text.c4.Element
---@field id string its id in the graph
---@field name string[]
---@field type? string what is after its name, in brackets as `bracketed()` makes it; nil for nothing
---@field descr string[]
---@field mark? string above its name: `«person»`
---@field shape? mermaid_text.Shape
---@field parent? mermaid_text.c4.Element the one it is in

---@class mermaid_text.c4.Relation
---@field from string the alias written first
---@field to string
---@field back? boolean drawn from `to` to `from`
---@field head? mermaid_text.Head
---@field tail? mermaid_text.Head
---@field line? mermaid_text.Line
---@field number? string
---@field label string[]
---@field techn string[]
---@field lnum integer

---What a parser has read.
---@class mermaid_text.c4.Content
---@field direction mermaid_text.Direction
---@field elements mermaid_text.c4.Element[] in the order they were first named
---@field relations mermaid_text.c4.Relation[]
---@field find fun(alias: string): mermaid_text.c4.Element|nil what an alias means in a relation

---The lines of a text. A written `\n` breaks a line too.
---@param raw? string
---@return string[] lines none for a blank text
function M.lines_of(raw)
  return raw and Text.label_lines((Text.keep_nbsp(raw):gsub("\\n", "<br>"))) or {}
end

---The lines of `text` as one in square brackets.
---@param text string[]
---@param before? string what is before the text in the brackets
---@return string|nil line nil when there is no text
function M.bracketed(text, before)
  return #text > 0 and "[" .. (before or "") .. table.concat(text, " ") .. "]" or nil
end

---Whether `element` is `outer` or in it.
---@param element? mermaid_text.c4.Element
---@param outer mermaid_text.c4.Element
---@return boolean
function M.within(element, outer)
  while element do
    if element == outer then
      return true
    end
    element = element.parent
  end
  return false
end

---Add `more` to `lines`, wrapped.
---@param lines string[]
---@param more string[]
---@param measure mermaid_text.Measure
local function append(lines, more, measure)
  for _, line in ipairs(Text.wrap(more, TEXT_WIDTH, measure)) do
    lines[#lines + 1] = line
  end
end

---Add an element that holds nothing to the graph as a box.
---@param graph mermaid_text.Graph
---@param element mermaid_text.c4.Element
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Error|nil
local function add_box(graph, element, measure, limits)
  local label = { element.mark }
  append(label, element.name, measure)
  append(label, { element.type }, measure)
  if #label == 0 then
    label[1] = " "
  end
  local rows = {}
  for _, line in ipairs(Text.wrap(element.descr, TEXT_WIDTH, measure)) do
    rows[#rows + 1] = { line }
  end
  -- Here, as the check of the graph counts the rows of the compartments only.
  if #label + #rows > (limits.node_rows or math.huge) then
    return errors.too_large(("too large to draw (%d rows in a node)"):format(#label + #rows))
  end
  graph:add_node(element.id, label, element.shape, #rows > 0 and { { rows = rows } } or nil)
end

---Add the subgraph of an element that holds something, after those it is in.
---@param graph mermaid_text.Graph
---@param element mermaid_text.c4.Element
---@return mermaid_text.Subgraph
local function add_frame(graph, element)
  local frame = graph:subgraph(element.id)
  if not frame then
    local parent = element.parent and add_frame(graph, element.parent)
    -- One line on the border, which does not wrap.
    local parts = { element.mark }
    local name = table.concat(element.name, " ")
    parts[#parts + 1] = name ~= "" and name or nil
    parts[#parts + 1] = element.type
    frame = graph:add_subgraph(element.id, { table.concat(parts, " ") }, parent) --[[@as mermaid_text.Subgraph]]
  end
  return frame
end

---Add the relations to the graph, now that every alias is known.
---@param graph mermaid_text.Graph
---@param content mermaid_text.c4.Content
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Error|nil
local function add_relations(graph, content, measure, limits)
  for _, relation in ipairs(content.relations) do
    ---@type mermaid_text.c4.Element[]
    local ends = {}
    for at, alias in ipairs({ relation.from, relation.to }) do
      local element = content.find(alias)
      if not element then
        local quoted = Text.clip(alias, measure)
        return errors.at_line(errors.syntax(('no element or boundary is named "%s"'):format(quoted)), relation.lnum)
      end
      ends[at] = element
    end
    local from, to = ends[1], ends[2]
    if (graph:subgraph(from.id) and M.within(to, from)) or (graph:subgraph(to.id) and M.within(from, to)) then
      local what = from == to and "relations of a boundary with itself are"
        or "relations between a boundary and what is in it are"
      return errors.not_supported(what, relation.lnum)
    end
    if relation.back then
      from, to = to, from
    end
    local texts = relation.label
    if relation.number then
      texts[1] = relation.number .. ":" .. (texts[1] and " " .. texts[1] or "")
    end
    local label = {}
    append(label, texts, measure)
    append(label, { M.bracketed(relation.techn) }, measure)
    graph:add_edge(from.id, to.id, {
      line = relation.line,
      head = relation.head,
      tail = relation.tail,
      label = #label > 0 and label or nil,
      lnum = relation.lnum,
    })
    -- Looked at for each: the graph compares an edge with the others between its nodes.
    local most = limits.edges
    if most and #graph.edges > most then
      return errors.too_large(("too large to draw (more than %d relations)"):format(most))
    end
  end
end

---The error for more frames than the limit.
---@param most integer
---@return mermaid_text.Error
function M.too_many_frames(most)
  return errors.too_large(("too large to draw (more than %d subgraphs)"):format(most))
end

---The graph of what was read.
---@param content mermaid_text.c4.Content
---@param measure mermaid_text.Measure
---@param limits table<string, integer> `edges`, `subgraphs` and `node_rows`; none for no limit
---@return mermaid_text.Graph|nil
---@return mermaid_text.Error|nil err
function M.build(content, measure, limits)
  ---@type table<mermaid_text.c4.Element, boolean>
  local filled = {}
  local frames = 0
  for _, element in ipairs(content.elements) do
    local parent = element.parent
    if parent and not filled[parent] then
      filled[parent] = true
      frames = frames + 1
    end
  end
  local most = limits.subgraphs
  if most and frames > most then
    -- Before they are added, as each looks for the one it is in.
    return nil, M.too_many_frames(most)
  end
  local graph = Graph.new(content.direction)
  for _, element in ipairs(content.elements) do
    if filled[element] then
      add_frame(graph, element)
    else
      local err = add_box(graph, element, measure, limits)
      if err then
        return nil, err
      end
      if element.parent then
        graph:add_member(add_frame(graph, element.parent), element.id)
      end
    end
  end
  local err = add_relations(graph, content, measure, limits)
  if err then
    return nil, err
  end
  return graph
end

return M
