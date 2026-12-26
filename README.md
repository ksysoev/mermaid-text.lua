# mermaid-text.lua

Draw [Mermaid](https://mermaid.js.org) diagrams as text, in pure Lua: the source of a diagram in, lines of
box-drawing characters out. No browser, no Node.js, no external program.

> [!NOTE]
> Design stage: there is no code here yet. The renderer exists and works inside
> [rubric.nvim](https://github.com/ksysoev/rubric.nvim), and will move here. See the
> [design draft](docs/design.md).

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

## License

[MIT](LICENSE)
