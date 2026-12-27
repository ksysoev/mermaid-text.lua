# Design: mermaid-text.lua

Status: **draft**, high level, to be refined. What is settled so far is under [Decisions](#decisions).

## Why

rubric.nvim has a Mermaid renderer written in Lua: about 5,800 lines in `lua/rubric/mermaid/`, with about 6,500 lines
of specs. It never touches a buffer, so little ties it to rubric. A package of its own gives:

- **A second user.** duet.nvim draws diagrams with an external program (`mmdflux` or `mermaid-ascii`) and shows the
  source when neither is installed. With this package it could always draw flowcharts and sequence diagrams.
- **Other hosts.** Anything that runs Lua can use it.
- **Its own pace.** Diagram types and layout fixes are released without a rubric release, and the reverse.

## Scope

The package takes a diagram's source and returns its drawing, or the reason there is none.

| In the package | In the host (rubric, duet, ...) |
| --- | --- |
| Detecting the diagram type | Finding the diagram in a document |
| Parsing, layout, drawing | Placing the drawing: extmarks, windows, wrapping, reveal |
| Size limits | Highlight groups and configuration |
| Default text measuring | Exact text measuring, when the host knows better |
| Reasons for a failure | Logging, `:checkhealth`, caching |

Not goals for the first release: new diagram types, a command-line program, output in plain ASCII (the drawings use
Unicode box characters), colors, matching Mermaid's own layout.

## Structure

```
source ─► init ─► parser ─► model ─► layout ─► canvas ─► diagram
          (type)  flowchart  graph    layout    lines, chunks
                  sequence            sequence_layout
```

| Module (`lua/mermaid_text/`) | Today in rubric | Job |
| --- | --- | --- |
| `init.lua` | `init.lua`, in part | Public API, table of types |
| `types/flowchart.lua`, `types/sequence.lua` | `init.lua`, in part | A diagram type: its name, keywords, limits with defaults, and how it is drawn |
| `flowchart.lua`, `sequence.lua` | same | Parsers: source lines to a model |
| `graph.lua` | same | Model of nodes, with or without compartments, edges and subgraphs |
| `graph_limits.lua` | `init.lua`, in part | Size checks of that model, for every type that draws one |
| `layout.lua`, `sequence_layout.lua` | same | Layouts: a model to a canvas |
| `canvas.lua` | same | Grid of cells, line joins, glyphs |
| `errors.lua` | new | Why a diagram is not drawn: the kinds and their messages |
| `text.lua` | same | Labels: `<br>`, entity codes, trimming |
| `measure.lua` | new | Default character splitting and width |
| `unicode.lua` | new, generated | The character ranges `measure.lua` reads |
| `util.lua` | new | The few `vim.*` helpers the code uses |

A diagram type is keywords, limits, a parser and a layout, declared by its module in `types/`. Adding one adds modules
and a line in the table of types; the rest of `init.lua` and the canvas know no type.

## API (sketch)

```lua
local mermaid = require("mermaid_text")

local diagram, err = mermaid.render(source, opts)

-- diagram.lines   string[]            rows as text
-- diagram.chunks  { text, kind? }[][] rows as runs; kind is "node", "text" or "edge"
-- diagram.width   integer             cells of the widest row
-- diagram.height  integer             number of rows

-- err.kind        "unsupported" | "syntax" | "too_large" | "glyph_width" | "internal"
-- err.message     string              short, fit to show to a user
-- err.detail      string?             of "internal": the original error and its traceback

-- opts.measure    { chars = fun(s): string[], width = fun(s): integer }
-- opts.limits     { <type> = { <limit> = integer } }  overrides of the size limits, for this call
```

- `render()` never raises on a bad diagram. A bug inside a parser or a layout is caught and returned as `internal`, so
  the host can log its `detail` as an error. Today rubric's logger is called from inside the renderer.
- `diagram` has the shape rubric uses today, so its display code barely changes.
- `render()` is synchronous. The size limits exist because an editor waits for it; the defaults are today's.
  Each type declares its own, and the README lists them.
- No state is kept between calls. **Done.** The cache moves to rubric, which knows when it goes stale: widths change
  with `'ambiwidth'`, `'emoji'` and `setcellwidths()`.

## Text measuring

This is the one real design problem of the move. A drawing lines up only when the package and the screen agree on how
many cells each character takes.

- **The host can supply it.** In Neovim: `nvim_strwidth()` for `width`, and `vim.fn.split(s, [[\zs]])` for `chars`.
- **Both functions are needed, not only the width.** An emoji joined from several code points is one character of two
  cells. Splitting it by code point and adding up the widths gives another result.
- **It is an argument, not a global setting.** Two plugins in one Neovim may share the module.
- **The default** covers plain Lua: UTF-8 decoding, a generated table of wide and zero-width ranges, and simple rules
  for joined emoji. It will not match every terminal. `scripts/unicode.lua` generates the table from Unicode's data
  files: East Asian Width W and F and the emoji shown as such by default are two cells, ambiguous characters one. Where
  it differs from Neovim, and why, is in `tests/measure_samples.lua`.
- **Box characters must be one cell wide.** `render()` checks them with the given `width` and returns `glyph_width`
  when they are not, as with `'ambiwidth'` set to `double`.

## Portability

Targets: Lua 5.1, LuaJIT (so Neovim) and Lua 5.4.

Tried on 2026-12-26 with rubric's modules unchanged, a small stand-in for `vim`, and 49 diagrams (mostly the flowchart
examples of Mermaid's documentation). LuaJIT, Lua 5.1 and Lua 5.4 gave the same bytes as Neovim 0.12.6. Lua 5.4 needed
one fix, the missing global `unpack`. The stand-in measured text crudely, and the same way everywhere, so this says
nothing about widths.

What ties the code to Neovim or rubric today:

- `nvim_strwidth`, `split(\zs)`, `strchars`, `strcharpart`: replaced by `measure`. **Done.**
- `nr2char`, `vim.trim`, `vim.split`, `vim.startswith`, `vim.tbl_*`, `vim.list_extend`, `vim.deep_equal`: small
  helpers in `util.lua`. **Done**, and the global `unpack`, which Lua 5.4 does not have, is gone with them.
- `rubric.log`, `rubric.util`, `rubric.config`, `vim.health`, all in `init.lua`: stay in rubric.

The modules turn LuaJIT's compiler off for themselves on macOS arm64, where compiled code drew wrong diagrams
(rubric.nvim#72). That workaround moves along, with the spec that checks it.

## Distribution

rubric promises no plugin dependencies, and so should not ask its users to install a second plugin. Each plugin
therefore carries a copy of a pinned release (option A).

| Option | For | Against |
| --- | --- | --- |
| **A. Copy into each plugin** (chosen) | Nothing to install; each plugin pins its version | A copy in each repository; updates need a sync |
| B. LuaRocks dependency | One copy, normal versioning | Not every plugin manager installs rocks |
| C. A plugin dependency | One copy, simple for us | Every user changes their config; versions can clash |

A script in the plugin fetches a tagged release into, say, `lua/rubric/vendor/mermaid_text/` and rewrites the
module prefix in `require()`. Two plugins with different versions then do not clash. The package is still published
on LuaRocks for everyone else. Versions follow SemVer, starting at 0.1.0.

## Tests

- The specs of the parsers, layouts and canvas move with the code, and so does the checker of drawing invariants
  (`tests/mermaid_check.lua`). Specs of buffers, windows and the cache stay in rubric.
- The moved specs keep running on mini.test in headless Neovim, so they move with few changes.
- A set of diagrams with their expected drawings runs on each target Lua, and proves portability in CI. **Done:**
  `tests/diagram_samples.lua`, which the specs in Neovim draw too.
- New: specs of `measure`, comparing the default with Neovim's answers.

## Plan

1. **Import** the modules and specs from rubric with their git history, renamed only, with tooling and CI like rubric's.
   The calls to rubric's log, config and health check are cut here already: they cannot run outside it. **Done.**
2. **Decouple**: `measure`, `util`, structured errors, no cache, no `vim`. Drawings must not change.
3. **Release 0.1.0** on LuaRocks.
4. **Switch rubric** to the package and delete its copy. Its Mermaid screenshots must not change.
5. **Adopt in duet** as the default renderer. An external program runs only when `diagrams.cmd` names one.

From step 1 to step 4 the code exists twice: renderer fixes should land here first, and be copied to rubric only when
they cannot wait.

## Decisions

Made on 2026-12-26.

1. **Distribution:** each plugin copies in a pinned release, under its own module prefix. LuaRocks serves everyone else.
2. **Git history:** imported from rubric with `git filter-repo`, since the layout's reasons are in its commits.
3. **Errors:** `err` is a table with a `kind` and a `message`, so hosts need not match on text. **Done.** A
   construct the parser recognizes and Mermaid accepts is `unsupported`; what cannot be parsed is `syntax`.
4. **duet:** this package draws by default, and a program set in `diagrams.cmd` wins over it. duet no longer picks up
   `mmdflux` or `mermaid-ascii` from `PATH` by itself: the same diagram then looks the same on every machine.
5. **Lua versions:** 5.1, LuaJIT and 5.4 from 0.1.0. The trial above needed one small fix for 5.4, and CI keeps it so.
6. **Limits:** per type, declared by the type with their defaults, and overridden per call with `opts.limits`. A name no
   type declares, or a value that is not a positive integer, is raised to the caller. **Done.**
