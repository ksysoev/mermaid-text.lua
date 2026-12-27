# mermaid-text.lua

Draw [Mermaid](https://mermaid.js.org) diagrams as text, in pure Lua: the source of a diagram in, lines of
box-drawing characters out. No browser, no Node.js, no external program.

> [!NOTE]
> Not released yet. The renderer was imported from [rubric.nvim](https://github.com/ksysoev/rubric.nvim) and now runs
> without Neovim, on Lua 5.1, LuaJIT and Lua 5.4. The API will change before 0.1.0. See the
> [design](docs/design.md).

```mermaid
flowchart LR
    draft[Write a draft] --> review{Approved?}
    review -->|Yes| publish[Publish]
    review -->|No| revise[Revise]
```

The [documentation site](https://ksysoev.github.io/mermaid-text.lua/) draws that diagram with this package, as text.

## Planned for the first release

- Flowcharts and sequence diagrams, as rubric.nvim draws them today.
- Neovim, LuaJIT and plain Lua, with no dependencies.
- Rows as plain strings, and as runs marked `node`, `text` or `edge` for the host to color.

## API

```lua
local diagram, err = require("mermaid_text").render(source)

if diagram then
  print(table.concat(diagram.lines, "\n"))
elseif err.kind == "internal" then
  log(err.message, err.detail) -- `log` is yours: this is a bug in the package
else
  print(err.message)           -- line 2: invisible links are not supported yet
end
```

`source` is the diagram's text, its lines joined by `"\n"`.

A drawing lines up when the package and the screen agree on how many cells each character takes. By default the
package measures text itself, as most terminals show it. A host that knows better passes its own functions as
`opts.measure`. In Neovim:

```lua
local measure = {
  chars = function(text) return vim.fn.split(text, [[\zs]]) end, -- the characters of a text
  width = vim.api.nvim_strwidth,                                 -- the cells a text takes
}
local diagram, err = require("mermaid_text").render(source, { measure = measure })
```

A `measure` without both functions is a mistake in the host's code, and `render` throws an error.

A drawn `diagram` has:

- `lines`: its rows, as strings.
- `chunks`: its rows as lists of runs, `{ text, kind }`, where the kind is `"node"`, `"text"`, `"edge"` or nil.
- `width` and `height`: its size, in cells and rows.

`render` does not throw on a bad diagram. It returns `nil` and an error, a table with a `message`, which is short and
fit to show to a user, and a `kind`:

| `kind` | When |
| --- | --- |
| `"unsupported"` | Mermaid knows the diagram type or the syntax, but it is not drawn yet; also any unknown type |
| `"syntax"` | The source cannot be parsed, or has nothing to draw; Mermaid syntax the parser does not recognize gives this too |
| `"too_large"` | The diagram exceeds a size limit |
| `"glyph_width"` | The box characters are not one cell wide by `opts.measure`, as with Neovim's when `'ambiwidth'` is `double` |
| `"internal"` | A bug in a parser or a layout; `detail` has the original error and its traceback, to log |

`render` keeps nothing between calls: each call draws the diagram again, and its result is yours to change. A host that
redraws often should keep the results on its side, by source, and drop them when its `measure` gives other widths, as
Neovim's does after a change of `'ambiwidth'`, `'emoji'` and `setcellwidths()`.

## Development

Install [mise](https://mise.jdx.dev), then run `mise trust && mise install` once.

```sh
mise run fmt            # format with StyLua
mise run lint           # StyLua check, selene and the lua-language-server type check
mise run test           # the specs (mini.test, in headless Neovim), all or the files named
mise run test-portable  # a set of diagrams on Lua 5.1, LuaJIT and Lua 5.4, without Neovim
mise run site           # build the documentation site into .site/
mise run unicode        # generate the table of character widths from Unicode's data files
```

## Contributing and releasing

See [CONTRIBUTING.md](CONTRIBUTING.md), which also explains how to cut a release.

## License

[MIT](LICENSE)
