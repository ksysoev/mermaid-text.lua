---@brief Which `direction` statements of a diagram's scopes (subgraphs, containers, the regions of composite states)
--- change something, and which nothing. The parsers read the statements, this module keeps Mermaid's rule: a scope whose
--- frame a link crosses, from something in it to something outside of it, ignores its direction and has the one around
--- it. A link to or from the scope itself does not cross its frame.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local M = {}

---The direction that a scope asks for.
---@class mermaid_text.directions.Choice
---@field scope table
---@field direction mermaid_text.Direction

---A `direction` statement in a scope.
---@class mermaid_text.directions.Statement: mermaid_text.directions.Choice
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

---The direction that each scope asks for, without the scopes that a link crosses.
---@param choices mermaid_text.directions.Choice[] of several for one scope, the last one counts
---@param links mermaid_text.directions.Link[]
---@param parent_of fun(scope: table): table|nil
---@return table<table, mermaid_text.Direction>
local function own_directions(choices, links, parent_of)
  local crossed = crossed_scopes(links, parent_of)
  ---@type table<table, mermaid_text.Direction>
  local own = {}
  for _, choice in ipairs(choices) do
    if not crossed[choice.scope] then
      own[choice.scope] = choice.direction
    end
  end
  return own
end

---The direction around `scope`: the one of the innermost scope around it that has its own, or the diagram's.
---@param scope table
---@param own table<table, mermaid_text.Direction>
---@param direction mermaid_text.Direction the diagram's
---@param parent_of fun(scope: table): table|nil
---@return mermaid_text.Direction
local function direction_around(scope, own, direction, parent_of)
  local around = parent_of(scope)
  while around and not own[around] do
    around = parent_of(around)
  end
  return around and own[around] or direction
end

---The scopes laid out in another direction than the one around them, with that direction: no link crosses them.
---@param choices mermaid_text.directions.Choice[] of several for one scope, the last one counts
---@param direction mermaid_text.Direction the diagram's
---@param links mermaid_text.directions.Link[]
---@param parent_of fun(scope: table): table|nil the scope that a scope is in, nil at the top
---@return table<table, mermaid_text.Direction>
function M.changes(choices, direction, links, parent_of)
  local own = own_directions(choices, links, parent_of)
  ---@type table<table, mermaid_text.Direction>
  local changed = {}
  for scope, asked in pairs(own) do
    if asked ~= direction_around(scope, own, direction, parent_of) then
      changed[scope] = asked
    end
  end
  return changed
end

---The first statement in the source that changes something: its scope is not crossed, and the direction is not the
---one around the scope.
---@param statements mermaid_text.directions.Statement[] of several for one scope, the last one counts for what is in it
---@param direction mermaid_text.Direction the diagram's
---@param links mermaid_text.directions.Link[]
---@param parent_of fun(scope: table): table|nil the scope that a scope is in, nil at the top
---@return integer|nil lnum its line, nil when no statement changes anything
function M.first_change(statements, direction, links, parent_of)
  local own = own_directions(statements, links, parent_of)
  ---@type integer|nil
  local first
  for _, statement in ipairs(statements) do
    local scope = statement.scope
    if own[scope] and statement.direction ~= direction_around(scope, own, direction, parent_of) then
      first = math.min(first or statement.lnum, statement.lnum)
    end
  end
  return first
end

return M
