---@brief What the parsers of diagrams in the flowchart's syntax share (lua/mermaid_text/flowchart.lua and
--- lua/mermaid_text/agentflow.lua): the position in the line being read, the errors about it, and the parts
--- of the syntax that are the same in both: the header, an id, a text in brackets or quotes, the shape of a node,
--- a class after it, chains of nodes joined by links, and the statements that only style the diagram. How a
--- node and a link are read is each parser's own.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Blanks = require("mermaid_text.blanks")
local Source = require("mermaid_text.source")
local Text = require("mermaid_text.text")
local errors = require("mermaid_text.errors")

local clip, label_lines = Text.clip, Text.label_lines

local M = {}

---The directions of the header and of `direction` statements, and what the graph calls them (`TD` is another name of `TB`).
---@type table<string, mermaid_text.Direction>
local DIRECTIONS = { TD = "TB", TB = "TB", BT = "BT", LR = "LR", RL = "RL" }

---Mermaid's other names of the directions, which this package does not read.
---@type table<string, boolean>
local OTHER_DIRECTIONS = { [">"] = true, ["<"] = true, ["^"] = true, v = true, BR = true }

---Statements that only style the diagram or make it clickable: skipped to the `;` or the end of
---the line that ends them, as they may hold `:`, `,` and quoted text of their own.
---@type table<string, boolean>
M.IGNORED = { style = true, classDef = true, class = true, linkStyle = true, click = true }

-- The characters unquoted text in a node's brackets may not have: Mermaid reads them as brackets.
M.NODE_TEXT = '^[^%[%]%(%){}"]*()'
-- The characters unquoted text between the bars of a link may not have.
M.BAR_TEXT = '^[^|"]*()'
-- The characters Mermaid allows in neither of them. On one line this package is not that strict.
local STRICT_TEXT = '^[^%[%]%(%){}|"]*()'

-- The characters of an id, but for `-` and `:`, which may also start a link or a class.
local ID_CHARS = "^[%w_\128-\255.+*/!?'$#%%&,\\`]+()"

---The line being read, and how far it is read.
---@class mermaid_text.flowchart.Scanner
---@field text string the line, trimmed, with plain spaces for its other blanks: what the syntax is matched in
---@field raw string the same as it is written, as long as `text`: what the labels are cut out of
---@field pos integer byte index of the next character to read
---@field lnum integer the line's number in the diagram, from 1
---@field measure mermaid_text.Measure what cuts the text an error quotes
---@field lines string[] every line of the diagram

---Set the text the scanner reads.
---@param scanner mermaid_text.flowchart.Scanner
---@param line string as it is written
function M.set_text(scanner, line)
  scanner.raw = Blanks.strip(line)
  scanner.text, scanner.pos = Blanks.mask(scanner.raw), 1
end

---A scanner at the start of a line.
---@param line string as it is written
---@param lnum integer
---@param measure mermaid_text.Measure
---@param lines string[] every line of the diagram
---@return mermaid_text.flowchart.Scanner
function M.new(line, lnum, measure, lines)
  ---@type mermaid_text.flowchart.Scanner
  local scanner = { text = "", raw = "", pos = 1, lnum = lnum, measure = measure, lines = lines }
  M.set_text(scanner, line)
  return scanner
end

---A syntax error on the scanner's line.
---@param scanner mermaid_text.flowchart.Scanner
---@param message string
---@return nil
---@return mermaid_text.Error
function M.fail(scanner, message)
  return nil, errors.at_line(errors.syntax(message), scanner.lnum)
end

---@param scanner mermaid_text.flowchart.Scanner
---@param what string the construct, with its verb: "invisible links are"
---@return nil
---@return mermaid_text.Error
function M.unsupported(scanner, what)
  return nil, errors.not_supported(what, scanner.lnum)
end

---The error for `raw`, the text of a node or a title, that has no line to draw. Mermaid draws a blank
---one (`A[ ]`), but does not parse one without any character (`A[]`).
---@param scanner mermaid_text.flowchart.Scanner
---@param raw string
---@param message string
---@return nil
---@return mermaid_text.Error
function M.no_text(scanner, raw, message)
  local err = raw == "" and errors.syntax(message) or errors.unsupported(message)
  return nil, errors.at_line(err, scanner.lnum)
end

---The error for text that is no syntax the parser knows, from the scanner's position on.
---@param scanner mermaid_text.flowchart.Scanner
---@param known? boolean the text is a construct Mermaid draws: `unsupported`, not `syntax`
---@return nil
---@return mermaid_text.Error
function M.cannot_parse(scanner, known)
  return nil, errors.cannot_parse(scanner.raw:sub(scanner.pos), scanner.measure, scanner.lnum, known)
end

---@param scanner mermaid_text.flowchart.Scanner
function M.skip_spaces(scanner)
  scanner.pos = scanner.text:match("^%s*()", scanner.pos)
end

---The position after the id at `pos`, or nil when there is none. A `-` is part of an id, but not the
---dashes of a link after it, and so is a `:`, but not the `:::` before a class.
---@param text string
---@param pos integer
---@return integer|nil
function M.id_end(text, pos)
  local stop = pos
  while true do
    local longer = text:match(ID_CHARS, stop)
      or text:match("^%-()[^%-.>]", stop)
      or text:match("^%-()$", stop)
      or (not text:find("^:::", stop) and text:match("^:()", stop))
    if not longer then
      return stop > pos and stop or nil
    end
    stop = longer
  end
end

---The error for the quoted text at the scanner's position when it is not drawn: a markdown string, or one that
---only a line below closes.
---@param scanner mermaid_text.flowchart.Scanner
---@param after string a pattern for what follows the closing quote: the next quote below may start another text
---@return mermaid_text.Error|nil err nil also when no quote is there, or nothing closes it
function M.quote_error(scanner, after)
  local text, pos = scanner.text, scanner.pos
  if text:sub(pos, pos) ~= '"' then
    return nil
  end
  if text:sub(pos + 1, pos + 1) == "`" then
    return errors.not_supported("markdown strings are", scanner.lnum)
  end
  if text:find('"', pos + 1, true) then
    return nil
  end
  for index = scanner.lnum + 1, #scanner.lines do
    local rest = scanner.lines[index]:match('"(.*)$')
    if rest then
      -- A line ends a statement, as `;` does.
      return (Blanks.mask(rest) .. ";"):find("^%s*" .. after)
          and errors.not_supported("quoted texts of several lines are", scanner.lnum)
        or nil
    end
  end
end

---The error for the unquoted text at the scanner's position when a line below closes it.
---@param scanner mermaid_text.flowchart.Scanner
---@param text_end fun(line: string, from: integer): integer the position after the text that starts or goes on at `from`, after the end of the line when all of it is text
---@param closer string a pattern for what closes the text
---@return mermaid_text.Error|nil err nil also when the text ends on its line, or nothing closes it
local function open_text_error(scanner, text_end, closer)
  if text_end(scanner.text, scanner.pos) <= #scanner.text then
    return nil
  end
  for index = scanner.lnum + 1, #scanner.lines do
    local line = scanner.lines[index]
    local stop = text_end(line, 1)
    if stop <= #line then
      return line:find("^" .. closer, stop) and errors.not_supported("texts of several lines are", scanner.lnum) or nil
    end
  end
end

---The error for the text inside a link (`-- text -->`) at the scanner's position when it is not drawn: a markdown
---string, or a text that only a line below closes.
---@param scanner mermaid_text.flowchart.Scanner
---@param after string a pattern for what follows the closing quote of a quoted text
---@param sign string a pattern for what unquoted text may not have: where the link must go on
---@param closer string a pattern for the rest of the link, from the sign on
---@return mermaid_text.Error|nil err
function M.inner_text_error(scanner, after, sign, closer)
  return M.quote_error(scanner, after)
    or open_text_error(scanner, function(line, from)
      return math.min(line:find(sign, from) or math.huge, line:find('"', from, true) or #line + 1)
    end, closer)
end

---Read text and the `closer` after it, from the scanner's position: `"quoted"`, which may hold
---any character but `"`, or unquoted text of the characters `chars` allows.
---@param scanner mermaid_text.flowchart.Scanner
---@param closer string
---@param chars string a pattern that matches the allowed characters from its start and gives the position after them
---@return string|nil raw the text, without the quotes; nil when there is no such text or on an error
---@return mermaid_text.Error|nil err
function M.read_text(scanner, closer, chars)
  -- A quoted name has no closer: the statement ends after it, or a title or metadata follows.
  local after = closer == "" and "[;%[@]" or closer:gsub("%p", "%%%0")
  local err = M.quote_error(scanner, after)
  if err then
    return nil, err
  end
  local text, pos = scanner.text, scanner.pos
  local raw, stop
  if text:sub(pos, pos) == '"' then
    local quote = text:find('"', pos + 1, true)
    if quote then
      raw, stop = scanner.raw:sub(pos + 1, quote - 1), quote + 1
    end
  else
    stop = text:match(chars, pos)
    raw = scanner.raw:sub(pos, stop - 1)
  end
  if not raw or text:sub(stop, stop + #closer - 1) ~= closer then
    if text:sub(pos, pos) == '"' then
      return nil
    end
    return nil,
      open_text_error(scanner, function(line, from)
        return math.min(line:match(chars, from), line:match(STRICT_TEXT, from))
      end, after)
  end
  scanner.pos = stop + #closer
  return raw
end

---The brackets around the text of a node, and the shape they give it.
---@alias mermaid_text.flowchart.Brackets { [1]: string, [2]: string, [3]: mermaid_text.Shape }

---The shape and text of a node, as they are read.
---@class mermaid_text.flowchart.Outline
---@field shape mermaid_text.Shape
---@field label string[]

---Read the shape and text of a node at the scanner's position, if it has them.
---@param scanner mermaid_text.flowchart.Scanner
---@param shapes mermaid_text.flowchart.Brackets[] the longer opener of two that start alike comes first
---@param others string[] the openers of shapes that are not drawn; looked for first
---@return mermaid_text.flowchart.Outline|false|nil outline false when the node has no brackets, nil on an error
---@return mermaid_text.Error|nil err
function M.read_shape(scanner, shapes, others)
  local text, pos = scanner.text, scanner.pos
  for _, opener in ipairs(others) do
    if text:sub(pos, pos + #opener - 1) == opener then
      return M.unsupported(scanner, "node shapes are")
    end
  end
  for _, shape in ipairs(shapes) do
    local opener, closer, name = shape[1], shape[2], shape[3]
    if text:sub(pos, pos + #opener - 1) == opener then
      scanner.pos = pos + #opener
      local raw, err = M.read_text(scanner, closer, M.NODE_TEXT)
      if err then
        return nil, err
      end
      if not raw then
        scanner.pos = pos
        return M.cannot_parse(scanner)
      end
      local label = label_lines(raw)
      if not label then
        return M.no_text(scanner, raw, "a node has an empty label")
      end
      return { shape = name, label = label }
    end
  end
  return false
end

---Skip a class after a node (`A:::name`) at the scanner's position, if there is one.
---@param scanner mermaid_text.flowchart.Scanner
function M.skip_class(scanner)
  local text = scanner.text
  local class_end = text:match("^:::[%w_]+()", scanner.pos)
  if class_end then
    -- A class name may have dashes between its words, but not the dashes of a link right after
    -- it: `A:::foo-->B`, `A:::my-class-.->B`.
    while text:match("^%-[%w_]", class_end) do
      class_end = text:match("^%-[%w_]+()", class_end)
    end
    scanner.pos = class_end
  end
end

---The position of the `;` that ends the statement in which `pos` is, or after the end of `text`:
---a `;` in a quoted string is part of the statement.
---@param text string
---@param pos integer
---@return integer
function M.statement_end(text, pos)
  while true do
    local found = text:find('[;"]', pos)
    if not found or text:sub(found, found) == ";" then
      return found or #text + 1
    end
    local close = text:find('"', found + 1, true)
    if not close then
      return #text + 1
    end
    pos = close + 1
  end
end

---Read the header: the diagram's keyword and its direction.
---@param scanner mermaid_text.flowchart.Scanner
---@param keywords string[]
---@return mermaid_text.Direction|nil
---@return mermaid_text.Error|nil err
function M.read_header(scanner, keywords)
  local word, stop = scanner.text:match("^([^%s;]+)()")
  if not Source.is_keyword(word, keywords) then
    return nil, errors.unknown_type(word, scanner.measure)
  end
  scanner.pos = stop
  M.skip_spaces(scanner)
  local direction, after = scanner.text:match("^([^%s;]+)()", scanner.pos)
  if not direction then
    -- Mermaid draws a diagram without a direction top-down.
    return "TB"
  end
  if not DIRECTIONS[direction] then
    local message = ('unknown direction "%s"'):format(clip(direction, scanner.measure))
    local err = OTHER_DIRECTIONS[direction] and errors.unsupported(message) or errors.syntax(message)
    return nil, errors.at_line(err, scanner.lnum)
  end
  scanner.pos = after
  M.skip_spaces(scanner)
  if scanner.pos <= #scanner.text and scanner.text:sub(scanner.pos, scanner.pos) ~= ";" then
    return M.cannot_parse(scanner)
  end
  return DIRECTIONS[direction]
end

---Read the `direction` statement at the scanner's position. It must be alone on its line: Mermaid leaves out all
---else on it, also what is before it.
---@param scanner mermaid_text.flowchart.Scanner
---@return mermaid_text.Direction|nil direction nil when it is no such statement: the position is then the same
function M.read_direction(scanner)
  local direction = DIRECTIONS[scanner.text:match("^direction%s+(%u%u)[%s;]*$")]
  if direction then
    scanner.pos = #scanner.text + 1
  end
  return direction
end

---Whether a link, or an `&` between two nodes, follows the word of `text` that ends before `after`. The id of
---another node may start with a `-` or an `&` too.
---@param text string
---@param after integer
---@return boolean
function M.is_joined(text, after)
  local pos = text:match("^%s*()", after)
  return text:find("^[=~<]", pos) ~= nil
    or text:find("^%-[%-.>]", pos) ~= nil
    or text:find("^&%s", pos) ~= nil
    or text:find("^&$", pos) ~= nil
end

---Whether the word of `text` that ends before `after` is the keyword of a statement, not the
---id of a node: the statement ends there, or a space and something other than a link follow.
---@param text string
---@param after integer
---@return boolean
function M.is_keyword(text, after)
  local following = text:match("^%s*(.?)", after)
  if following == "" or following == ";" then
    return true
  end
  return text:match("^%s", after) ~= nil and not M.is_joined(text, after)
end

---A link as it is read, before it joins its nodes.
---@class mermaid_text.flowchart.Link: mermaid_text.EdgeOptions
---@field line mermaid_text.Line
---@field length integer

---The position after the `&` that joins the node before `pos` to another one, and after the blanks around it. An `&`
---without a blank on each side joins nothing: it is a character of an id.
---@param text string
---@param pos integer
---@return integer|nil
local function after_ampersand(text, pos)
  local sign, after = text:match("^%s*()&%s*()", pos)
  if not sign then
    return nil
  end
  -- The first character of the text: it follows metadata of several lines, and the text is trimmed.
  local blank_before = sign == 1 or text:find("^%s", sign - 1)
  local blank_after = sign == #text or after > sign + 1
  return blank_before and blank_after and after or nil
end

---Read nodes joined by `&` (`A & B`), or a single node.
---@generic T
---@param scanner mermaid_text.flowchart.Scanner
---@param state T
---@param read_node fun(scanner: mermaid_text.flowchart.Scanner, state: T): string|nil, mermaid_text.Error|nil reads a node and returns its id
---@return string[]|nil ids
---@return mermaid_text.Error|nil err
local function read_group(scanner, state, read_node)
  local ids = {}
  local seen = {}
  while true do
    local id, err = read_node(scanner, state)
    if not id then
      return nil, err
    end
    -- A node named twice in a group is linked once: the edges of a link are then as many as
    -- its pairs of ends, which bounds the work of a long group.
    if not seen[id] then
      seen[id] = true
      ids[#ids + 1] = id
    end
    local after = after_ampersand(scanner.text, scanner.pos)
    if not after then
      return ids
    end
    scanner.pos = after
    if scanner.pos > #scanner.text then
      return M.fail(scanner, "`&` has no node after it")
    end
  end
end

---What the chains of nodes and links are read into.
---@class mermaid_text.flowchart.Chains
---@field graph mermaid_text.Graph
---@field links table<string, integer> the line of the first link between two ends, by "from\0to"
---@field max_edges? integer the most edges the graph may have; nil for no limit

---Read a statement of nodes, or groups of nodes joined by `&`, joined by links. A link joins every node
---of the group before it to every node of the group after it.
---@generic T: mermaid_text.flowchart.Chains
---@param scanner mermaid_text.flowchart.Scanner
---@param state T
---@param read_node fun(scanner: mermaid_text.flowchart.Scanner, state: T): string|nil, mermaid_text.Error|nil reads a node and returns its id
---@param read_link fun(scanner: mermaid_text.flowchart.Scanner, state: T): mermaid_text.flowchart.Link|false|nil, mermaid_text.Error|nil false at the end of the statement
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
function M.read_chain(scanner, state, read_node, read_link)
  local graph = state.graph
  local froms, err = read_group(scanner, state, read_node)
  while froms do
    local link
    link, err = read_link(scanner, state)
    if not link then
      -- The end of the statement, or an error.
      return link == false or nil, err
    end
    local tos
    tos, err = read_group(scanner, state, read_node)
    if not tos then
      return nil, err
    end
    for _, from in ipairs(froms) do
      for _, to in ipairs(tos) do
        graph:add_edge(from, to, link)
        local key = from .. "\0" .. to
        state.links[key] = state.links[key] or scanner.lnum
        -- Stop at once: groups joined by `&` multiply into edges, `A & … --> B & …` of a
        -- thousand nodes on each side into a million.
        if state.max_edges and #graph.edges > state.max_edges then
          return nil, errors.too_large(("too large to draw (more than %d edges)"):format(state.max_edges))
        end
      end
    end
    froms = tos
  end
  return nil, err
end

---Read the statements from the scanner's position to the end of its line.
---@generic T
---@param scanner mermaid_text.flowchart.Scanner
---@param state T
---@param read_statement fun(scanner: mermaid_text.flowchart.Scanner, state: T): boolean|nil, mermaid_text.Error|nil
---@return boolean|nil ok
---@return mermaid_text.Error|nil err
function M.read_statements(scanner, state, read_statement)
  while true do
    scanner.pos = scanner.text:match("^[%s;]*()", scanner.pos)
    if scanner.pos > #scanner.text then
      return true
    end
    local ok, err = read_statement(scanner, state)
    if not ok then
      return nil, err
    end
  end
end

return M
