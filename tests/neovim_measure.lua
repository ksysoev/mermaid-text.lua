-- Neovim's own measuring of text, as a host in Neovim passes it to render(). The expected drawings of the
-- specs are made with it, so they do not change with the default one (lua/mermaid_text/measure.lua).
-- Not a spec itself.

---@type mermaid_text.Measure
return {
  chars = function(text)
    return vim.fn.split(text, [[\zs]])
  end,
  width = vim.api.nvim_strwidth,
}
