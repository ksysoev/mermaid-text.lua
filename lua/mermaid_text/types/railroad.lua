---@brief The diagram type `railroad`: its keywords, its limits, and how it is drawn: a parser for each form
--- (lua/mermaid_text/railroad.lua, lua/mermaid_text/railroad_ebnf.lua, lua/mermaid_text/railroad_abnf.lua,
--- lua/mermaid_text/railroad_peg.lua), which checks how deep expressions are nested, the number of items, checked here, and
--- the layout (lua/mermaid_text/railroad_layout.lua), which checks the size of the drawing.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Source = require("mermaid_text.source")
local errors = require("mermaid_text.errors")

---The largest railroad diagram that is drawn. Its time grows with the cells of the drawing.
---@type table<string, integer>
local LIMITS = {
  -- Terminals, names of rules, special sequences and classes of characters in the rules.
  items = 1000,
  -- Expressions nested in each other. Those in brackets count too.
  depth = 30,
  rows = 1000,
  columns = 700,
}

---The module of the parser, by the keyword of the form.
---@type table<string, string>
local PARSERS = {
  ["railroad"] = "mermaid_text.railroad",
  ["railroad-ebnf"] = "mermaid_text.railroad_ebnf",
  ["railroad-abnf"] = "mermaid_text.railroad_abnf",
  ["railroad-peg"] = "mermaid_text.railroad_peg",
}

---The title of the diagram is drawn rather than the one of the front matter.
---@param source mermaid_text.Source
---@param measure mermaid_text.Measure
---@param limits table<string, integer>
---@return mermaid_text.Canvas|nil
---@return mermaid_text.Error|nil err
local function draw(source, measure, limits)
  for form, parser in pairs(PARSERS) do
    if Source.is_keyword(source.word, { form }) then
      local model, err = require(parser).parse(source.lines, measure, limits.depth, source.left_out)
      if not model then
        return nil, err
      elseif model.items > limits.items then
        return nil, errors.too_large(("too large to draw (%d items)"):format(model.items))
      end
      return require("mermaid_text.railroad_layout").draw(model, measure, limits, model.title or source.title)
    end
  end
  return nil, errors.unknown_type(source.word, measure)
end

---@type mermaid_text.Type
return {
  name = "railroad",
  keywords = { "railroad", "railroad-ebnf", "railroad-abnf", "railroad-peg" },
  limits = LIMITS,
  draw = draw,
}
