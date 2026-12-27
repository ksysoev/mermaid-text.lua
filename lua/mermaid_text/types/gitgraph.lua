---@brief The diagram type `gitGraph`: its keywords, its limits, and how it is drawn: the parser
--- (lua/mermaid_text/gitgraph.lua), the size checks here, and the layout (lua/mermaid_text/gitgraph_layout.lua).

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local errors = require("mermaid_text.errors")

---The largest git graph that is drawn. A drawing is made cell by cell, and its rows and columns are limited like those of
---a sequence diagram (lua/mermaid_text/types/sequence.lua).
---@type table<string, integer>
local LIMITS = {
  commits = 500,
  rows = 1000,
  -- Also what limits the commits of a graph that goes to the right: each one takes at least four.
  columns = 700,
}

---Whether the front matter or a directive names the main branch. The configuration is not read, so the parser is only
---told why it may find a branch that it does not know. A comment with the word counts too.
---@param source mermaid_text.Source
---@return boolean
local function names_main_branch(source)
  for _, line in ipairs(source.raw) do
    if line:find("mainBranchName", 1, true) then
      return true
    end
  end
  return false
end

---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits)
  local diagram, err = require("mermaid_text.gitgraph").parse(source.lines, measure, names_main_branch(source))
  if not diagram then
    return nil, err
  end
  if #diagram.commits > limits.commits then
    return nil, errors.too_large(("too large to draw (%d commits)"):format(#diagram.commits))
  end
  local title = diagram.title or source.title
  local title_width = title and measure.width(title) or 0
  if title_width > limits.columns then
    return nil, errors.too_large(("too large to draw (%d columns)"):format(title_width))
  end
  local size = { rows = limits.rows, columns = limits.columns }
  local canvas, draw_err = require("mermaid_text.gitgraph_layout").draw(diagram, measure, size, title and 1 or 0)
  if canvas and title then
    canvas:title(title)
  end
  return canvas, draw_err
end

---@type mermaid_text.Type
return { name = "gitgraph", keywords = { "gitGraph", "gitGraph:" }, limits = LIMITS, draw = draw }
