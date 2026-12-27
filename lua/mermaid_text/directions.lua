---@brief Which `direction` statements of a diagram's scopes (subgraphs, containers, the regions of composite states)
--- change nothing. The parsers read the statements, this module keeps Mermaid's rule: a scope whose frame a link
--- crosses, from something in it to something outside of it, ignores its direction and has the one around it. A
--- link to or from the scope itself does not cross its frame.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local M = {}

---A `direction` statement in a scope.
---@class mermaid_text.directions.Statement
---@field scope table
---@field direction mermaid_text.Direction
---@field lnum integer

---The scopes that the two ends of a link are in: of an end that is a scope, the one around it. Nil at the top.
---@class mermaid_text.directions.Link
---@field from? table
---@field to? table

---The scopes whose frame a link crosses: those around one of its ends only.
---@param links mermaid_text.directions.Link[]
---@param parent_of fun(scope: table): table|nil
---@return table<table, boolean>
local function crossed_scopes(links, parent_of)
  ---@type table<table, boolean>
  local crossed = {}
  for _, link in ipairs(links) do
    ---@type table<table, boolean>
    local around_from = {}
    local scope = link.from
    while scope do
      around_from[scope] = true
      scope = parent_of(scope)
    end
    local shared = link.to
    while shared and not around_from[shared] do
      crossed[shared] = true
      shared = parent_of(shared)
    end
    scope = link.from
    while scope and scope ~= shared do
      crossed[scope] = true
      scope = parent_of(scope)
    end
  end
  return crossed
end

---The first statement in the source that changes something: its scope is not crossed, and the direction is not the
---one around the scope.
---@param statements mermaid_text.directions.Statement[] of several for one scope, the last one counts for what is in it
---@param direction mermaid_text.Direction the diagram's
---@param links mermaid_text.directions.Link[]
---@param parent_of fun(scope: table): table|nil the scope that a scope is in, nil at the top
---@return integer|nil lnum its line, nil when no statement changes anything
function M.first_change(statements, direction, links, parent_of)
  local crossed = crossed_scopes(links, parent_of)
  ---@type table<table, mermaid_text.Direction>
  local own = {}
  for _, statement in ipairs(statements) do
    if not crossed[statement.scope] then
      own[statement.scope] = statement.direction
    end
  end
  ---@type integer|nil
  local first
  for _, statement in ipairs(statements) do
    if own[statement.scope] then
      local around = parent_of(statement.scope)
      while around and not own[around] do
        around = parent_of(around)
      end
      if statement.direction ~= (around and own[around] or direction) then
        first = math.min(first or statement.lnum, statement.lnum)
      end
    end
  end
  return first
end

return M
