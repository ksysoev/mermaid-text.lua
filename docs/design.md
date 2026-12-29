# Design: mermaid-text.lua

Status: **released** as 0.1.0, with every diagram type of Mermaid 13. The [plan](#plan) says what is done and what comes
next, the [roadmap](#roadmap) how the types were planned, and [Decisions](#decisions) what was chosen and why.

## Why

rubric.nvim has a Mermaid renderer written in Lua: about 5,800 lines in `lua/rubric/mermaid/`, with about 6,500 lines
of specs, when this package was made from it. It never touches a buffer, so little tied it to rubric. A package of its
own gives:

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

Not goals: a command-line program, output in plain ASCII (the drawings use Unicode box characters), colors, matching
Mermaid's own layout.

## Structure

```
text ─► source ─► init ─► types/* ─► parser ─► model ─► layout ─► canvas ─► diagram
        (lines,   (type)  (limits)   flowchart    graph    layout           lines, chunks
         title)                      requirement  graph    layout
                                     state        graph    layout
                                     class        graph    layout
                                     er           graph    layout
                                     agentflow    graph    layout
                                     c4           graph    layout
                                     c4_beta      graph    layout
                                     usecase      graph    layout
                                     block                 block_layout
                                     mindmap               mindmap_layout
                                     gitgraph              gitgraph_layout
                                     ishikawa              ishikawa_layout
                                     packet                packet_layout
                                     cynefin               cynefin_layout
                                     pie                   pie_layout
                                     gantt                 gantt_layout
                                     quadrant              quadrant_layout
                                     xychart               xychart_layout
                                     radar                 radar_layout
                                     wardley               wardley_layout ─► block_router
                                     treemap               treemap_layout
                                     venn                  venn_layout
                                     sankey                sankey_layout
                                     sequence              sequence_layout
                                     architecture          architecture_layout
                                     treeview              tree
                                     kanban                kanban_layout
                                     timeline              timeline_layout
                                     journey               journey_layout
                                     json      json_tree   tree
                                     yaml      json_tree   tree
                                     eventmodeling         eventmodeling_layout
                                     railroad              railroad_layout
                                     railroad_ebnf         railroad_layout
                                     railroad_abnf         railroad_layout
                                     railroad_peg          railroad_layout
                                     zenuml                sequence_layout
```

| Module (`lua/mermaid_text/`) | In rubric | Job |
| --- | --- | --- |
| `init.lua` | `init.lua`, in part | Public API, table of types |
| `types/flowchart.lua`, `types/sequence.lua`, `types/state.lua`, `types/class.lua`, `types/requirement.lua`, `types/swimlane.lua`, `types/er.lua`, `types/agentflow.lua`, `types/c4.lua`, `types/usecase.lua`, `types/architecture.lua`, `types/block.lua`, `types/treeview.lua`, `types/mindmap.lua`, `types/kanban.lua`, `types/gitgraph.lua`, `types/ishikawa.lua`, `types/packet.lua`, `types/cynefin.lua`, `types/timeline.lua`, `types/journey.lua`, `types/json.lua`, `types/yaml.lua`, `types/eventmodeling.lua`, `types/railroad.lua`, `types/pie.lua`, `types/zenuml.lua`, `types/gantt.lua`, `types/quadrant.lua`, `types/xychart.lua`, `types/radar.lua`, `types/wardley.lua`, `types/treemap.lua`, `types/venn.lua`, `types/sankey.lua` | `init.lua`, in part | A diagram type: its name, keywords, limits with defaults, and how it is drawn |
| `blanks.lua` | new | White space as JavaScript's `\s` has it, for the types whose grammar in Mermaid has all of it between words |
| `source.lua` | new | Reads what is the same in every type: front matter, directives, comments, accessibility texts, the first word |
| `flowchart.lua`, `sequence.lua` | same | Parsers: source lines to a model (of a sequence diagram, `sequence.lua`'s own). `flowchart.lua` reads swimlane diagrams too |
| `state.lua` | new | Parser of state diagrams, to the model of a flowchart |
| `class.lua` | new | Parser of class diagrams, to the model of a flowchart |
| `requirement.lua`, `er.lua` | new | Parsers of requirement and ER diagrams, to the model of a flowchart |
| `agentflow.lua` | new | Parser of agentflow diagrams, to the model of a flowchart |
| `c4.lua`, `c4_beta.lua` | new | Parsers of C4 diagrams, to the model of a flowchart: the one with macros, and the one of `c4-beta` |
| `c4_graph.lua` | new | What these parsers share: from elements and relations to the model |
| `usecase.lua` | new | Parser of use case diagrams, to the model of a flowchart |
| `subgraphs.lua` | `flowchart.lua`, in part | What the parsers of flowcharts and ER diagrams share: which nodes and subgraphs are in a subgraph, and which of these are not drawn |
| `directions.lua` | new | What the parsers of flowcharts, ER diagrams, agentflow diagrams and state diagrams share: which `direction` in a subgraph changes something, and which nothing |
| `flow_scanner.lua` | `flowchart.lua`, in part | What the parsers of flowcharts, agentflow diagrams and block diagrams share: header, texts in brackets, chains of links, styling |
| `architecture.lua` | new | Parser of architecture diagrams, to a model of its own: groups, nodes, and edges between sides of nodes |
| `block.lua` | new | Parser of block diagrams, to a model of its own: a tree of blocks, and links |
| `treeview.lua` | new | Parser of treeView diagrams, to the entries of a tree |
| `mindmap.lua` | new | Parser of mindmaps, to a model of its own: a tree of nodes |
| `kanban.lua` | new | Parser of kanban boards, to a model of its own: columns with their tasks |
| `ishikawa.lua` | new | Parser of Ishikawa diagrams, to a model of its own: an effect and a tree of causes |
| `packet.lua` | new | Parser of packet diagrams, to a model of its own: fields with their bits |
| `cynefin.lua` | new | Parser of cynefin diagrams, to a model of its own: the items of the five domains, and transitions |
| `pie.lua` | new | Parser of pie charts, to a model of its own: slices with their values |
| `gantt.lua` | new | Parser of gantt charts, to a model of its own: settings, and sections with their tasks |
| `gantt_schedule.lua` | new | When the tasks of a gantt chart start and end: `after`, `until`, durations and excluded days |
| `dates.lua` | new | The calendar in plain Lua, without a clock or time zones: dates read by a format, and durations added to them |
| `quadrant.lua` | new | Parser of quadrant charts, to a model of its own: labels of the axes, titles of the quadrants, and points |
| `xychart.lua` | new | Parser of XY charts, to a model of its own: two axes, and bars and lines with their values |
| `radar.lua` | new | Parser of radar charts, to a model of its own: axes, curves with a value for each, and the scale |
| `wardley.lua` | new | Parser of wardley maps, to a model of its own: components with their places, links, pipelines, notes and stages |
| `treemap.lua` | new | Parser of treemaps, to a model of its own: a tree of sections and leaves |
| `venn.lua` | new | Parser of Venn diagrams, to a model of its own: the sets and their unions, each with its title and texts |
| `sankey.lua` | new | Parser of sankey diagrams, to a model of its own: the flows by source, and the nodes with what flows in and out of them |
| `metadata.lua` | new | Reads the metadata of a node (`@{ ... }`), for the parsers of agentflow diagrams and kanban boards |
| `styling.lua` | new | Tells styling statements from names, for the parsers of treeView diagrams, kanban boards, Ishikawa diagrams, timelines, user journeys, railroad diagrams and gantt charts |
| `gitgraph.lua` | new | Parser of git graphs, to a model of its own: branches, and commits with those they come from |
| `timeline.lua` | new | Parser of timelines, to a model of its own: sections with their periods and events |
| `journey.lua` | new | Parser of user journeys, to a model of its own: sections with their tasks |
| `json.lua` | new | Parser of JSON diagrams, with a strict JSON reader, to a model of its own: a document, and what of it is collapsed |
| `yaml.lua` | new | Parser of YAML diagrams, to the model of a JSON diagram, with that one's statements |
| `yaml_reader.lua` | new | Reader of the subset of YAML that Mermaid draws |
| `json_tree.lua` | new | A document, JSON or YAML, as the entries of a tree, with long strings and deep values cut short |
| `eventmodeling.lua` | new | Parser of event modeling diagrams, to a model of its own: lanes, and frames with their data and those they come from |
| `railroad_scanner.lua` | new | What the parsers of railroad diagrams share: white space, comments, the title, styling, and rules but for their expressions |
| `railroad.lua` | new | Model of a railroad diagram, rules with a tree of expressions, and the parser of its intermediate form |
| `railroad_ebnf.lua`, `railroad_abnf.lua`, `railroad_peg.lua` | new | Parsers of railroad diagrams in EBNF, ABNF and PEG, to the model of `railroad.lua` |
| `zenuml.lua` | new | Parser of ZenUML diagrams, to the model of a sequence diagram |
| `zenuml_scanner.lua` | new | The tokens of a ZenUML diagram, without what draws nothing |
| `graph.lua` | same | Model of a flowchart, a state diagram, a class diagram, a requirement diagram, an ER diagram, an agentflow diagram, a C4 diagram and a use case diagram: nodes, with or without compartments and notes, edges with a head and a text at each end, and subgraphs, which may be lanes or have regions |
| `graph_parts.lua` | new | Takes the subgraphs with a direction of their own, and the unconnected ones that go into rows, out of that model, each as a graph of its own, for `layout.lua` |
| `graph_limits.lua` | `init.lua`, in part | Size checks of that model, and its drawing with `layout.lua` and a title, for every type that draws one |
| `sequence_limits.lua` | `init.lua`, in part | Size checks of the model of a sequence diagram, for sequence and ZenUML diagrams |
| `layout.lua`, `sequence_layout.lua` | same | Layouts: a model to a canvas |
| `architecture_grid.lua`, `architecture_routes.lua`, `architecture_layout.lua` | new | Layout of architecture diagrams: the cells of the nodes on a grid, the ways of the edges between them, and the canvas |
| `block_layout.lua` | new | Layout of block diagrams: a grid in each block, with more room as the links need it |
| `block_router.lua` | new | Paths of the links of a block diagram around its blocks, and of the lines of a wardley map: a search over the cells, with a limit on its steps |
| `tree.lua` | new | Layout of a tree as rows with connectors, from a list of entries with their depth; it knows no diagram type, so other trees can use it |
| `mindmap_layout.lua` | new | Layout of mindmaps: a tree to the right, a column for each depth |
| `kanban_layout.lua` | new | Layout of a kanban board: columns that share `opts.width`, with the texts wrapped to them |
| `gitgraph_layout.lua` | new | Layout of git graphs: a lane for each branch, a place along the lanes for each commit and each line across them |
| `ishikawa_layout.lua` | new | Layout of Ishikawa diagrams: a spine, and bones above and below it with lists along them |
| `packet_layout.lua` | new | Layout of packet diagrams: rows of 32 bits, each as many cells wide as fit in `opts.width` |
| `cynefin_layout.lua` | new | Layout of cynefin diagrams: a grid as wide as `opts.width`, with an arrow for each transition that has room for its label, and a list of the others |
| `pie_layout.lua` | new | Layout of a pie chart: a row for each slice, with a bar that fits in `opts.width` |
| `gantt_layout.lua` | new | Layout of a gantt chart: a row for each task, with its name and a bar on an axis that fits in `opts.width` |
| `gantt_axis.lua` | new | The ticks of that axis and their texts: `tickInterval` and `axisFormat` |
| `quadrant_layout.lua` | new | Layout of a quadrant chart: a frame split in four that fits in `opts.width`, with the names beside their points or in a list below |
| `xychart_layout.lua` | new | Layout of an XY chart: bars and lines between two axes, in columns or rows that fit in `opts.width` |
| `radar_layout.lua` | new | Layout of a radar chart: for each axis a bar and a value for every curve, on one scale that fits in `opts.width` |
| `wardley_layout.lua` | new | Layout of a wardley map: a frame that fits in `opts.width`, with the names beside their components or in a list below, and the links routed around them |
| `treemap_layout.lua` | new | Layout of a treemap: boxes in `opts.width`, squarified in whole cells, with the cells of a leaf in proportion to its value and the texts without room in a list below |
| `venn_layout.lua` | new | Layout of a Venn diagram: a list of its regions in one frame, with the titles on its lines and the texts wrapped to `opts.width` |
| `sankey_layout.lua` | new | Layout of a sankey diagram: a list of the flows with their bars, on one scale that fits in `opts.width`, and a table of the totals |
| `chart.lua` | new | What the chart types share: numbers and percentages as text, the ticks of an axis, and the legend of the series. The bars and points are the canvas's |
| `timeline_layout.lua` | new | Layout of a timeline: a list down a line, with the texts wrapped to `opts.width` |
| `journey_layout.lua` | new | Layout of a user journey: a table that fits in `opts.width`, with the names and the actors wrapped to it |
| `eventmodeling_layout.lua` | new | Layout of event modeling diagrams: a grid of lanes and frames in bands that fit in `opts.width`, and the links between the frames |
| `railroad_layout.lua` | new | Layout of railroad diagrams: a track for each rule, with branches below it, lines past an expression above it and lines back below it |
| `canvas.lua` | same | Grid of cells, line joins, glyphs, the bars of charts |
| `errors.lua` | new | Why a diagram is not drawn: the kinds and their messages |
| `text.lua` | same | Labels: `<br>`, entity codes, trimming, type parameters, quoted texts with escapes, the marks of markdown strings, classes and icons after a statement, wrapping and cutting to a width |
| `measure.lua` | new | Default character splitting and width |
| `unicode.lua` | new, generated | The character ranges `measure.lua` reads |
| `util.lua` | new | The few `vim.*` helpers the code uses |

A diagram type is keywords, limits, a parser and a layout, declared by its module in `types/`. Adding one adds modules
and a line in the table of types; the rest of `init.lua`, the source's reader and the canvas know no type.
[CONTRIBUTING](https://github.com/ksysoev/mermaid-text.lua/blob/main/CONTRIBUTING.md#adding-a-diagram-type) has the steps.

**Unconnected boxes stand in rows.** Graph types ignore `opts.width`, but a rank of `layout.lua` may hold any number of
boxes that no edge asks to be there. So in a drawing from top to bottom or bottom to top, the boxes without any relation are
filled into rows of at most 120 columns, in the order of the source, along a row and then from row to row down the drawing.
Each frame has rows of its own, and so have the boxes outside all frames. A wider box has a row of its own.

A frame without any relation is such a box of the frame around it: none is at the frame, at a box in it or at anything
nested in it. It counts with its whole width, takes the place where the source first names it, and stays whole, with rows
of its own inside.

- An edge from a box to itself is a relation. A note is not, and counts in the width of its box; nor is an edge to the
  frame a box is in.
- Boxes and frames that fit in one row stay in the first rank, among the others. Several rows are a block without a frame:
  a rank for each row, one column where they all start, and connected boxes and frames before it.
- The lines beside a block start on the side of it that they come from, and so do not run around it.
- A frame spans several ranks, but a row is one. So a frame in one of several rows is drawn first, by itself, and placed
  as one box, as a subgraph with a direction of its own is. So is one in no such
  row that has rows in it, when a line would run between them. The innermost frames are looked at first, as the rows in a frame say how wide it is.
- The limit is for the rows of one frame, not for the drawing: connected frames side by side, connected boxes and the
  blocks beside them add up. A frame with several rows is taller, so two frames that would be one above the other may be
  side by side. Only what is unconnected is moved, as another row of connected boxes would need lines that pass it.
- A subgraph with a direction of its own is a box in the rows also when it has links inside, as none leaves it. The
  concurrent regions of a state stay side by side.
- Left to right and right to left, where such boxes are in one column, and in swimlanes, nothing is moved.

**A subgraph may have a direction of its own**, in flowcharts, ER, agentflow and state diagrams. `layout.lua` lays out a
graph in one direction. A subgraph with another one is taken out of the graph (`graph_parts.lua`) and drawn first, by
itself and with all that is in it. The layout around it places that drawing as one box, with the frame and the title of
the subgraph, and the places of the nodes in it are moved along.

- This is Mermaid's rule: only a subgraph that no link crosses has a direction of its own. So no line has to pass its
  frame and turn there: the links of the subgraph itself end at the frame, as at a box. One that a link crosses is laid
  out with the diagram around it, in that one's direction.
- In a state diagram, a composite state without a `direction` asks for top to bottom, as in Mermaid. This default is of
  `state.lua` only: in the other types a subgraph without one has the direction around it.
- A concurrent region of a state diagram may have one too. Its drawing is placed without a frame or a title, as the only
  box of the region, so the rules between the regions stay as they are.
- The regions of a composite state that is taken out are at the top of its own graph. The rules between them run across
  that drawing, and go on to the frame that is drawn around it.
- Such subgraphs nest, each drawn before the one it is in. The size limits are checked before, on the whole graph.
- Top-down and bottom-up, the lines at the top of the frame come after its title.

**Architecture diagrams have a layout of their own.** `layout.lua` has one direction for all edges of a frame, and so two
sides of a box that edges use. An edge of an architecture diagram names the sides it is at, any of four, so `a:R -- L:b` and
`a:B -- T:c` in one diagram ask for a row and a column at once. Its layout takes the sides as constraints on a grid, drops
those that contradict earlier ones, takes what edges across a frame say of the nodes in it into that group, and finds
each edge the shortest way through the lanes and channels of the grid.

## API

```lua
local mermaid = require("mermaid_text")

local diagram, err = mermaid.render(source, opts) -- opts and each option in it may be left out

-- diagram.lines   string[]            rows as text
-- diagram.chunks  { text, kind? }[][] rows as runs; kind is "node", "text" or "edge"
-- diagram.width   integer             cells of the widest row
-- diagram.height  integer             number of rows

-- err.kind        "unsupported" | "syntax" | "too_large" | "glyph_width" | "internal"
-- err.message     string              short, fit to show to a user
-- err.detail      string?             of "internal": the original error and its traceback

-- opts.measure    { chars = fun(s): string[], width = fun(s): integer }
-- opts.width      integer             cells the drawing of a scaled type may take; default 80
-- opts.limits     { <type> = { <limit> = integer } }  overrides of the size limits, for this call
```

The [README](../README.md#api) describes it for users.

- `render()` never raises on a bad diagram. A bug inside a parser or a layout is caught and returned as `internal`, so
  the host can log its `detail` as an error. A mistake in `opts` is one in the host's code, and is raised.
- `diagram` has the shape rubric uses, so its display code barely changes.
- `render()` is synchronous. The size limits exist because an editor waits for it; the defaults are rubric's.
  Each type declares its own, and the README lists them.
- No state is kept between calls. A cache is the host's, which knows when it goes stale: in Neovim, widths change with
  `'ambiwidth'`, `'emoji'` and `setcellwidths()`.

## Text measuring

This was the one real design problem of the move. A drawing lines up only when the package and the screen agree on how
many cells each character takes.

- **The host can supply it.** In Neovim: `nvim_strwidth()` for `width`, and `vim.fn.split(s, [[\zs]])` for `chars`.
- **Both functions are needed, not only the width.** An emoji joined from several code points is one character of two
  cells. Splitting it by code point and adding up the widths gives another result.
- **It is an argument of each call, not a global setting.** Two plugins in one Neovim may share the module.
- **The default**, `measure.lua`, covers plain Lua. It does not match every terminal. Its rules:
  - East Asian Width W and F and the emoji shown as such by default are two cells, ambiguous characters one.
    `scripts/unicode.lua` generates the table from Unicode's data files.
  - Combining marks, and the vowels and finals of decomposed Hangul, join the character before them. They and invisible
    format characters take no cell.
  - Emoji joined by a zero-width joiner, an emoji with a skin tone and one followed by variation selector 16 are one
    character of two cells. Two regional indicators, a flag, are one character too.
  - A control character, and a byte that is not UTF-8, is one cell.

  Where it differs from Neovim, and why, is in `tests/measure_samples.lua`.
- **Box characters must be one cell wide.** `render()` checks them with the given `width` and returns `glyph_width`
  when they are not, as with `'ambiwidth'` set to `double`. The heads of UML and ER lines count only in a drawing that
  has them.

## Portability

Targets: Lua 5.1, LuaJIT (so Neovim) and Lua 5.4. CI draws the same diagrams on each (see [Tests](#tests)), and lint
fails when a module uses `vim`.

Tried before the move, on 2026-12-26, with rubric's modules unchanged, a small stand-in for `vim`, and 49 diagrams
(mostly the flowchart examples of Mermaid's documentation). LuaJIT, Lua 5.1 and Lua 5.4 gave the same bytes as Neovim
0.12.6. Lua 5.4 needed one fix, the missing global `unpack`. The stand-in measured text crudely, and the same way
everywhere, so this says nothing about widths.

What tied the code to Neovim or rubric:

- `nvim_strwidth`, `split(\zs)`, `strchars`, `strcharpart`: replaced by `measure`.
- `nr2char`, `vim.trim`, `vim.split`, `vim.startswith`, `vim.tbl_*`, `vim.list_extend`, `vim.deep_equal`: small
  helpers in `util.lua`. The global `unpack`, which Lua 5.4 does not have, is gone with them.
- `rubric.log`, `rubric.util`, `rubric.config`, `vim.health`, all in `init.lua`: stayed in rubric.

The modules turn LuaJIT's compiler off for themselves on macOS arm64, where compiled code drew wrong diagrams
(rubric.nvim#72). That workaround moved along, with the spec that checks it.

## Distribution

A host takes the package as a real dependency, from LuaRocks or as a plugin (options B and C). There is one copy of the
code, and a fix reaches every host with an update of the package.

| Option | For | Against |
| --- | --- | --- |
| A. A copy in each plugin | Nothing to install; each plugin pins its version | A copy in each repository; updates need a sync |
| **B. LuaRocks dependency** (chosen) | One copy, normal versioning | Not every plugin manager installs rocks |
| **C. A plugin dependency** (chosen) | One copy; works with managers that install no rocks | Without a manager that reads dependencies, users add it themselves; all plugins share one version |

rubric.nvim is to be the first such host ([plan](#plan), step 4): its rock will depend on `mermaid-text.lua`, and a
plugin manager will install this repository beside it. The repository is a plugin as it is, since its modules are in
`lua/`. Plugins in one Neovim share the module, so a host asks for a range of versions, such as `>=0.1.0`, not for an
exact one. The package keeps no state or settings between calls, so its hosts do not disturb each other. Versions follow
SemVer, starting at 0.1.0.

## Tests

- The specs of the parsers, layouts and canvas moved with the code, and so did the checker of drawing invariants
  (`tests/check.lua`). Specs of buffers, windows and the cache stayed in rubric.
- The specs, `tests/test_*.lua`, run on mini.test in headless Neovim, and most of them draw with Neovim's own measure.
- A set of diagrams with their expected drawings, `tests/diagram_samples.lua`, runs on each target Lua and proves
  portability in CI. The specs in Neovim draw it too.
- The default `measure` is compared with Neovim's answers, and gives the same ones on each target Lua.
- The README's examples run as written, in Neovim and, but for the one that uses `vim`, on each target Lua.

## Plan

1. **Import** the modules and specs from rubric with their git history, renamed only, with tooling and CI like rubric's.
   The calls to rubric's log, config and health check are cut here already: they cannot run outside it. **Done.**
2. **Decouple**: `measure`, `util`, structured errors, no cache, no `vim`. Drawings must not change.
   **Done.**
3. **Release 0.1.0** on LuaRocks and as a tag for plugin managers. **Done.**
4. **Switch rubric** to the package as a dependency and delete its built-in renderer. Its Mermaid screenshots
   must not change.
5. **Adopt in duet** as the default renderer. An external program runs only when `diagrams.cmd` names one.

From step 1 to step 4 the code exists twice: renderer fixes should land here first, and be made in rubric's built-in
renderer too only when they cannot wait.

## Roadmap

0.1.0 draws every diagram type of Mermaid 13. After flowcharts and sequence diagrams they were planned in these steps:

1. State, class and ER diagrams.
2. The rest of the graph family: requirement, C4, use case, swimlanes, agentflow, architecture and block.
3. Trees, lists and lanes: mindmaps, treeView, kanban, git graphs, Ishikawa, packet, cynefin, timelines, user journeys,
   JSON, YAML, event modeling, railroad and ZenUML.
4. Charts: pie, gantt, quadrant, XY charts, radar, Wardley maps, treemap, venn and sankey. Pie, radar, venn and sankey
   have no faithful shape in text and get substitutes, such as percent bars.

The [support matrix](support.md) has every type, the shape of its drawing, and what is not drawn.

## Decisions

Made on 2026-12-26, the first one changed on 2026-12-29.

1. **Distribution:** hosts depend on the package, from LuaRocks or as a plugin, and rubric.nvim will be the first to.
   The first choice was a copy of a release in each plugin.
2. **Git history:** imported from rubric with `git filter-repo`, since the layout's reasons are in its commits.
3. **Errors:** `err` is a table with a `kind` and a `message`, so hosts need not match on text. A
   construct the parser recognizes and Mermaid accepts is `unsupported`; what cannot be parsed is `syntax`.
4. **duet:** this package draws by default, and a program set in `diagrams.cmd` wins over it. duet no longer picks up
   `mmdflux` or `mermaid-ascii` from `PATH` by itself: the same diagram then looks the same on every machine.
5. **Lua versions:** 5.1, LuaJIT and 5.4 from 0.1.0. CI runs the package on all three.
6. **Limits:** per type, declared by the type with their defaults, and overridden per call with `opts.limits`. A name no
   type declares, or a value that is not a positive integer, is raised to the caller.
7. **Front matter:** only its `title` is used, as a line above the drawing. Its `config`, and directives, set options of
   Mermaid's own layout and look, which do not apply to text. The title is found by its line, without a YAML parser.
8. **Comments:** `%%` ends a line after white space, except in quotes, brackets, bars or the text of a link,
   where it may be text. In ER and class diagrams, whose relations are written with brackets, bars and dashes that
   nothing closes, only quotes count, and in a class diagram backticks and the braces of a class: on the lines between
   those, only one that starts with `%%` is a comment. In an architecture diagram `'` quotes a title or a text icon too.
   In an event modeling diagram, whose parser reads the comments, `%%` in the data is text, and so it is in the quotes of
   a railroad diagram, an XY and a radar chart, a wardley map and a Venn diagram, and in the text of a message in a ZenUML diagram.
   In an Ishikawa diagram, whose lines are all text, only a line that starts with `%%` is a comment. In a sankey diagram,
   whose names are any text, one may be after a value too.
   In git graphs, packet and cynefin diagrams and pie charts only quotes hold text, `'` too, and any other `%%` starts a
   comment. In a quadrant chart double quotes hold text over several lines too, but not in a title. In a
   treemap quotes of both kinds do, without escapes. In a `c4-beta` diagram, whose parser reads the comments, quotes of
   both kinds do, on one line and with escapes, and any other `%%` starts a comment.
   In an agentflow nothing in metadata (`@{ ... }`) is a comment, quoted or not. In a mindmap `%%` in the brackets of a
   node is text, quoted or not, unless its line starts with it. Both hold over several lines, where `accTitle` and
   `accDescr` are text too, but not in a text that nothing closes. In a kanban board, whose parser reads the comments,
   the same holds for the brackets and the metadata of an item, and a comment line leaves no blank line in the text.
   A comment line leaves none in the text of a mindmap's node and in a note of a state diagram either, and the blank lines
   right above it go too. A directive alone on its lines leaves one in any text, however many lines it has.
   Directives of several lines are none of these texts: they are taken out before anything else is read, in quotes too, but
   in JSON and YAML diagrams. In quotes, one on a single line is text like any other `%%`.
   In a JSON diagram comments are around the document only, as JSON has none. In a YAML diagram they are before the document
   only, as in it `%%` is text. The parsers of both skip directives in the document too, but not in its quoted texts.
9. **Measuring:** passed per call as `opts.measure`, with a default in plain Lua. The rules of the default are under
   [Text measuring](#text-measuring).
10. **Width:** `opts.width` binds the scaled types only, those whose drawing has no size of its own: kanban boards, packet
    and cynefin diagrams, timelines, user journeys, event models, and the charts. The others are as wide as their
    diagram needs, as a graph squeezed into a width is hard to read.
