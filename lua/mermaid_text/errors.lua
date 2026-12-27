---@brief Why a diagram is not drawn, as `render()` returns it: a kind for the host to act on and a message
--- for the user. The parsers and layouts make these where they find the problem, as only they know its kind.

-- Interpreted on macOS arm64, not compiled by LuaJIT: see lua/mermaid_text/layout.lua.
if jit and jit.os == "OSX" and jit.arch == "arm64" then
  jit.off(true, true)
end

local Text = require("mermaid_text.text")

local M = {}

---`unsupported`: Mermaid knows the diagram type or the syntax, this package does not draw it yet. Also
---any word that names no diagram type.
---`syntax`: the source cannot be parsed, or has nothing to draw. Mostly a mistake in it, but Mermaid syntax
---that a parser here does not recognize gives it too.
---`too_large`: a size limit is exceeded.
---`glyph_width`: the box characters are not one cell wide.
---`internal`: a bug in a parser or a layout.
---@alias mermaid_text.ErrorKind "unsupported"|"syntax"|"too_large"|"glyph_width"|"internal"

---@class mermaid_text.Error
---@field kind mermaid_text.ErrorKind
---@field message string short, fit to show to a user
---@field detail? string of an `internal` error: the original error and its traceback, to log

---@param message string
---@return mermaid_text.Error
function M.unsupported(message)
  return { kind = "unsupported", message = message }
end

---@param message string
---@return mermaid_text.Error
function M.syntax(message)
  return { kind = "syntax", message = message }
end

---@param message string
---@return mermaid_text.Error
function M.too_large(message)
  return { kind = "too_large", message = message }
end

---@param message string
---@return mermaid_text.Error
function M.glyph_width(message)
  return { kind = "glyph_width", message = message }
end

---@param message string
---@param detail string
---@return mermaid_text.Error
function M.internal(message, detail)
  return { kind = "internal", message = message, detail = detail }
end

---`err` with the line of the source it is about in front of its message.
---@param err mermaid_text.Error
---@param lnum integer
---@return mermaid_text.Error
function M.at_line(err, lnum)
  return { kind = err.kind, message = ("line %d: %s"):format(lnum, err.message), detail = err.detail }
end

---The error for a construct that Mermaid draws and this package does not.
---@param what string the construct, with its verb: "invisible links are"
---@param lnum integer
---@return mermaid_text.Error
function M.not_supported(what, lnum)
  return M.at_line(M.unsupported(what .. " not supported yet"), lnum)
end

---The error for text that is no syntax its parser knows.
---@param text string quoted in the message, cut short when it is long
---@param measure mermaid_text.Measure what cuts it
---@param lnum integer
---@param known? boolean the text is a construct Mermaid draws: `unsupported`, not `syntax`
---@return mermaid_text.Error
function M.cannot_parse(text, measure, lnum, known)
  local message = ('cannot parse "%s"'):format(Text.clip(text, measure))
  return M.at_line(known and M.unsupported(message) or M.syntax(message), lnum)
end

---The error for a diagram whose first word is the keyword of no type, or not of the parser's own.
---@param word string
---@param measure mermaid_text.Measure what cuts it when it is long
---@return mermaid_text.Error
function M.unknown_type(word, measure)
  return M.unsupported(('"%s" is not supported'):format(Text.clip(word, measure)))
end

return M
