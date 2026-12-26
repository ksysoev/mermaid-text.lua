-- Init file of the test runner and of a spec's child Neovim (`nvim --clean -u tests/minit.lua`).
-- Both run from the repository root (scripts/test.sh changes to it).

local root = vim.fn.getcwd()

vim.opt.runtimepath:prepend(root)
vim.opt.runtimepath:append(root .. "/.tests/mini.test")

vim.o.swapfile = false
