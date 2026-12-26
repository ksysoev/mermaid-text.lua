# mermaid-text.lua

Draw [Mermaid](https://mermaid.js.org) diagrams as text, in pure Lua: the source of a diagram in, lines of
box-drawing characters out. No browser, no Node.js, no external program.

> [!NOTE]
> Not released yet. The renderer was imported from [rubric.nvim](https://github.com/ksysoev/rubric.nvim) and still
> needs Neovim 0.11 or later to run; plain Lua comes next. The API will change before 0.1.0. See the
> [design](docs/design.md).

```
flowchart LR
    draft[Write a draft] --> review{Approved?}
    review -->|Yes| publish[Publish]
    review -->|No| revise[Revise]
```

```
                                            ┌─────────┐
                                  ┌─ Yes ──►│ Publish │
┌───────────────┐   ╱───────────╲ │         └─────────┘
│ Write a draft ├──►< Approved? >─┤
└───────────────┘   ╲───────────╱ │         ┌────────┐
                                  └─ No ───►│ Revise │
                                            └────────┘
```

## Planned for the first release

- Flowcharts and sequence diagrams, as rubric.nvim draws them today.
- Neovim, LuaJIT and plain Lua, with no dependencies.
- Rows as plain strings, and as runs marked `node`, `text` or `edge` for the host to color.

## Development

Install [mise](https://mise.jdx.dev), then run `mise trust && mise install` once.

```sh
mise run fmt    # format with StyLua
mise run lint   # StyLua check, selene and the lua-language-server type check
mise run test   # the specs (mini.test, in headless Neovim), all or the files named
```

## Contributing and releasing

See [CONTRIBUTING.md](CONTRIBUTING.md), which also explains how to cut a release.

## License

[MIT](LICENSE)
