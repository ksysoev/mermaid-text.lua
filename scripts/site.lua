-- Build the documentation site into a folder (default .site/): `nvim --clean -l scripts/site.lua [dir [source]]`,
-- or `mise run site`. README.md is the landing page and each docs/*.md a page. Mermaid blocks are drawn
-- by this package. A link to a page or anchor the site does not have, a duplicate anchor or an
-- unclosed code fence fails the build: the errors, as `file:line: message`, go to stderr and nothing is
-- written. It works on the repository the script is in, or on the folder `source` given as the second
-- argument (the specs use that).

local script = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.normalize(vim.fn.fnamemodify(script, ":p:h:h"))
vim.opt.runtimepath:prepend(root)
package.path = root .. "/?.lua;" .. package.path
vim.o.swapfile = false

local out = arg and arg[1] or ".site"
local source = arg and arg[2] or root

local files, errors = require("scripts.site.build").build(source)
if not files then
  local lines =
    vim.list_extend(vim.deepcopy(errors or {}), { ("site: %d error(s), nothing written"):format(#(errors or {})) })
  vim.api.nvim_echo({ { table.concat(lines, "\n") .. "\n" } }, false, { err = true })
  os.exit(1)
end

vim.fn.mkdir(out, "p")
for name, content in pairs(files) do
  local file = assert(io.open(out .. "/" .. name, "wb"))
  file:write(content)
  file:close()
end
print(("site: %d files in %s"):format(vim.tbl_count(files), out))
