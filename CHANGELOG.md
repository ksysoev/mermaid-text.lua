# Changelog

What changed for the users of mermaid-text.lua, by version. Versions follow [Semantic Versioning](https://semver.org);
the [README](README.md#versions) says what that covers before 1.0.0.

## 0.1.0

The first release. The renderer comes from [rubric.nvim](https://github.com/ksysoev/rubric.nvim) and no longer needs
Neovim.

- Draws flowcharts (`flowchart`, `graph`) and sequence diagrams (`sequenceDiagram`) as lines of box-drawing characters.
- Links of flowcharts may have an arrowhead, a circle or a cross at either end, alike or not.
- Runs on Lua 5.1, LuaJIT and Lua 5.4, with no dependencies.
- `render(source, opts)` returns the drawing as strings (`lines`) and as runs marked `node`, `text` or `edge` (`chunks`),
  with its `width` and `height`.
- A diagram that is not drawn gives an error with a `kind` (`unsupported`, `syntax`, `too_large`, `glyph_width` or
  `internal`) and a short `message`.
- `opts.measure` replaces the package's own measuring of text, as with Neovim's `nvim_strwidth()`.
- `opts.limits` changes the size limits of a diagram type for a call.
