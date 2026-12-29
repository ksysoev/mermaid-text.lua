# mermaid-text.lua

Draw [Mermaid](https://mermaid.js.org) diagrams as text, in pure Lua: the source of a diagram in, lines of
box-drawing characters out. No browser, no Node.js, no external program.

It runs on Lua 5.1, LuaJIT and Lua 5.4, with no dependencies, so a script, a server or an editor plugin can use it.

```mermaid
flowchart LR
    draft[Write a draft] --> review{Approved?}
    review -->|Yes| publish[Publish]
    review -->|No| revise[Revise]
```

The [documentation site](https://ksysoev.github.io/mermaid-text.lua/) draws that diagram with this package, as text.

Flowcharts, sequence, ZenUML, state, class, entity relationship (ER), requirement, swimlane, agentflow, C4, use case,
architecture, block, treeView, Ishikawa (fishbone), packet and cynefin diagrams, mindmaps, kanban boards, git graphs,
timelines, user journeys, JSON and YAML documents, event models, railroad diagrams of grammars, pie charts, gantt
charts, quadrant charts, XY charts, radar charts, Wardley maps, treemaps, Venn diagrams and sankey diagrams are drawn
today: all 34 diagram types of Mermaid. The [support matrix](docs/support.md) lists what of each is not drawn.

## Install

```sh
luarocks install mermaid-text.lua
```

In Neovim, a plugin manager can install it too. To call the package from your own config, add this spec to those of
[lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{ "ksysoev/mermaid-text.lua", version = ">=0.1.0" }
```

A plugin that is built on the package lists the same spec under its `dependencies`. Any other plugin manager can install
the repository as well: its modules are in `lua/`, and it needs no `setup()` call and no build step.

Or copy `lua/mermaid_text/` of a release into your project: it is all there is to the package.

## Usage

```lua
local mermaid = require("mermaid_text")

local source = [[
flowchart LR
    draft[Write a draft] --> review{Approved?}
    review -->|Yes| publish[Publish]
    review -->|No| revise[Revise]
]]

local diagram, err = mermaid.render(source)
if diagram then
  print(table.concat(diagram.lines, "\n"))
elseif err.kind == "internal" then
  io.stderr:write(err.message, "\n", err.detail, "\n") -- a bug in the package: please report it
else
  print(err.message) -- such as: line 2: invisible links are not supported yet
end
```

It prints:

```text
                                            ┌─────────┐
                                  ┌─ Yes ──►│ Publish │
┌───────────────┐   ╱───────────╲ │         └─────────┘
│ Write a draft ├──►< Approved? >─┤
└───────────────┘   ╲───────────╱ │         ┌────────┐
                                  └─ No ───►│ Revise │
                                            └────────┘
```

### In Neovim

A drawing lines up when the package and the screen agree on how many cells each character takes. By default the
package measures text itself, as most terminals show it. Neovim knows better how it shows a text, so pass its own
functions as `opts.measure`:

```lua
local measure = {
  chars = function(text) return vim.fn.split(text, [[\zs]]) end, -- the characters of a text
  width = vim.api.nvim_strwidth,                                 -- the cells a text takes
}

local source = [[
sequenceDiagram
    Alice->>Bob: こんにちは 👋
    Bob-->>Alice: Hi!
]]

local diagram, err = require("mermaid_text").render(source, { measure = measure })
print(diagram and table.concat(diagram.lines, "\n") or err.message)
```

It prints:

```text
┌───────┐        ┌─────┐
│ Alice │        │ Bob │
└───┬───┘        └──┬──┘
    │               │
    │ こんにちは 👋 │
    │──────────────►│
    │      Hi!      │
    │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│
    │               │
```

## API

### `render(source, opts)`

Returns the drawn diagram, or `nil` and an [error](#errors). `source` is the diagram's text, its lines joined by `"\n"`.
`opts` may be left out, and so may each option in it:

| Option | What |
| --- | --- |
| `measure` | How to measure text: a table of two functions, `chars(text)`, the list of a text's characters, and `width(text)`, the cells a text takes. Default: the package's own, `require("mermaid_text.measure")` |
| `width` | The [width](#width) in cells of a drawing that is made to fill one, a positive integer. Default: 80 |
| `limits` | [Size limits](#limits) to change for this call, by diagram type |

A `measure` without both functions, or a `width` that is not a positive integer, is a mistake in the host's code, and
`render` throws an error.

`render` keeps nothing between calls: each call draws the diagram again, and its result is yours to change. A host that
redraws often should keep the results on its side, by source, and drop them when its `measure` gives other widths, as
Neovim's does after a change of `'ambiwidth'`, `'emoji'` and `setcellwidths()`.

### Width

The drawing of a scaled type is fitted to `opts.width` and is never wider, and its texts wrap or are cut to fit. The scaled types
are:

- `kanban`: the columns share the width equally. The cells that are left over stay unused.
- `packet`: every bit takes the same number of cells, the most that 32 of them fit with. The cells that are left over stay
  unused. Labels are cut to their fields.
- `cynefin`: the framework takes the whole width. The labels of its transitions get a part of it; one that does not fit
  there is in a list below.
- `timeline`: the names of the periods get up to half of the width, or more when the events leave it, and the events the
  rest. With short texts the drawing is narrower.
- `journey`: the names of the tasks and the actors wrap when they do not fit beside each other. With short texts the
  table is narrower.
- `eventmodeling`: the frames that do not fit beside each other go on in another band below. The texts in a frame wrap at
  30 cells, or less when the width is smaller.
- `pie`: the longest bar takes the room that the texts leave. A label is cut to a third of the width.
- `gantt`: the names of the tasks get up to two fifths of the width and wrap there. The axis takes the rest.
- `quadrant`: the frame takes the width that the labels of the y-axis leave, which get up to a quarter of it, and is half
  as high as it is wide. A name of a point that does not fit beside it is in a list below.
- `xychart`: the categories share the width, each as wide as the others, so a few cells may be left. The label of one is cut
  to its columns. A horizontal chart gives its values the width, and cuts a label to a third of it.
- `radar`: a bar as long as the scale takes the room that the texts leave. The labels of the axes get up to a third of the
  width and wrap there.
- `wardley`: the map takes the whole width, and has three rows for each eight cells of it, and more with pipelines. A name
  that does not fit beside its component is in a list below.
- `treemap`: the map takes the whole width, and is half as high as it is wide, or higher when its boxes need it. A text
  that does not fit in its box is cut, or in a list below.
- `venn`: the names of the regions and their texts wrap to it. With short texts the frame is narrower.
- `sankey`: a quarter of what the arrows and the numbers leave is kept for the bars, which get what the names do not need too.
  Longer names are cut.

Every other type is as wide as its diagram needs and ignores the option.

A scaled type cannot be drawn in any width: a kanban board needs 11 cells for each column, less one, a packet diagram 33,
a cynefin diagram 36, a timeline 15, and a user journey 23, or a few more when a score has a fraction. The last two need
less when their texts are short. An event model needs up to 28, by the names of its lanes, a pie chart up to 19, or
more with `showData`, by its longest value, a gantt chart up to 19, and a quadrant chart 15, or up to 21 with labels
of the y-axis. An XY chart needs 3 cells for each category, or 2 for each value without categories, or one for each of
its bars and one more, and those of the numbers on its left. A horizontal one needs 8 beside its labels, or more by
the numbers below it. A radar chart needs up to 13, or more when a value has more than one digit. A wardley map needs
40, a treemap 10, or more with many levels, a Venn diagram up to 10, and a sankey diagram up to 19 and the cells of its
longest value, or more when the totals are long. Below that the error is of the kind `"too_large"`, and its message has the
width that is needed.

### The diagram

A drawn `diagram` has:

- `lines`: its rows, as strings.
- `chunks`: its rows as lists of runs, `{ text, kind }`, where the kind is `"node"`, `"text"`, `"edge"` or nil, for the
  host to color.
- `width` and `height`: its size, in cells and rows.

### Errors

`render` does not throw on a bad diagram. It returns `nil` and an error, a table with a `message`, which is short and
fit to show to a user, and a `kind`:

| `kind` | When |
| --- | --- |
| `"unsupported"` | Mermaid knows the diagram type or the syntax, but it is not drawn yet; also any unknown type |
| `"syntax"` | The source cannot be parsed, or has nothing to draw; Mermaid syntax the parser does not recognize gives this too |
| `"too_large"` | The diagram exceeds a size limit of its type (`opts.limits`), or does not fit in `opts.width` |
| `"glyph_width"` | The box characters are not one cell wide by `opts.measure`, as with Neovim's when `'ambiwidth'` is `double` |
| `"internal"` | A bug in a parser or a layout; `detail` has the original error and its traceback, to log |

### Limits

`render` works at once, while the host waits, so each diagram type limits the size of what it draws. A larger diagram
gives an error of the kind `"too_large"`. A host changes the limits for a call with `opts.limits`:

```lua
local mermaid = require("mermaid_text")

local lines = { "flowchart TD" }
for i = 1, 150 do
  lines[#lines + 1] = ("n%d --> n%d"):format(i, i + 1)
end
local source = table.concat(lines, "\n")

local diagram, err = mermaid.render(source)
print(diagram, err.kind .. ": " .. err.message)

diagram = mermaid.render(source, { limits = { flowchart = { nodes = 200, edges = 200 } } })
print(diagram.height .. " rows")
```

It prints:

```text
nil	too_large: too large to draw (more than 100 edges)
753 rows
```

| Type | Limit | Default | The most |
| --- | --- | --- | --- |
| `flowchart` | `nodes` | 100 | nodes; also the extra ranks of all links together: one for each extra dash, at least one for a link with text, none for a link from a node to itself |
| `flowchart` | `edges` | 100 | links, each of several between the same two nodes counted; one written twice alike is drawn once |
| `flowchart` | `subgraphs` | 50 | subgraphs |
| `sequence` | `participants` | 30 | participants |
| `sequence` | `items` | 200 | messages and notes together |
| `sequence` | `blocks` | 50 | blocks (`loop`, `alt`, ...) |
| `sequence` | `block_depth` | 8 | blocks nested in each other |
| `sequence` | `rows` | 1000 | rows of the drawing |
| `sequence` | `activations` | 1000 | `activate` and `deactivate` statements |
| `sequence` | `columns` | 700 | columns of the drawing |
| `state` | `nodes` | 100 | states, with choices, forks, joins, and the starts and ends of each scope; also the transitions with text, but for those from a state to itself |
| `state` | `edges` | 100 | transitions; one written twice alike is drawn once |
| `state` | `subgraphs` | 50 | composite states, and the regions of those that have several |
| `state` | `notes` | 50 | notes |
| `state` | `node_rows` | 100 | lines of a note, once wrapped, and of a state's descriptions after the first |
| `class` | `nodes` | 100 | classes, the interfaces of lollipops and the notes beside no class; also the relations with a label between two different classes |
| `class` | `edges` | 100 | relations; one written twice alike is drawn once |
| `class` | `subgraphs` | 50 | namespaces, with those that only a dotted name makes |
| `class` | `notes` | 50 | notes |
| `class` | `node_rows` | 100 | rows of the members and annotations in one box, and lines of a note, once wrapped |
| `requirement` | `nodes` | 100 | requirements and elements; also the relations between two different ones |
| `requirement` | `edges` | 100 | relations; one written twice is drawn once |
| `requirement` | `node_rows` | 100 | rows of the fields in one box |
| `swimlane` | `nodes` | 100 | as for `flowchart` |
| `swimlane` | `edges` | 100 | as for `flowchart` |
| `swimlane` | `subgraphs` | 50 | lanes that have nodes, and the subgraphs in them |
| `er` | `nodes` | 100 | entities; also the relationships with a label between two different ones |
| `er` | `edges` | 100 | relationships; one written twice alike is drawn once |
| `er` | `subgraphs` | 50 | subgraphs |
| `er` | `node_rows` | 100 | rows of the attributes in one box |
| `agentflow` | `nodes` | 100 | as for `flowchart`; a collapsed container is one, and the nodes in it do not count |
| `agentflow` | `edges` | 100 | as for `flowchart`, with the links in collapsed containers |
| `agentflow` | `subgraphs` | 50 | containers (`flow`), with the collapsed ones and those in them |
| `c4` | `nodes` | 100 | elements, and the boundaries that hold nothing, also of `c4-beta`; also the relations with a text between two different ones |
| `c4` | `edges` | 100 | relations; one written twice alike is drawn once |
| `c4` | `subgraphs` | 50 | boundaries, deployment nodes and `c4-beta` elements that hold something |
| `c4` | `node_rows` | 100 | rows of one box: its name, type and description, once wrapped |
| `architecture` | `nodes` | 100 | services and junctions |
| `architecture` | `edges` | 100 | edges |
| `architecture` | `groups` | 50 | groups |
| `architecture` | `aligned` | 200 | members of all `align` statements together |
| `architecture` | `node_rows` | 100 | lines in the box of one service, its icon's included |
| `usecase` | `nodes` | 100 | actors and use cases, and the boundaries that hold nothing; also the extra ranks of all relations together: one for each extra dash, at least one for a relation with a text, `include` and `extend` ones with them |
| `usecase` | `edges` | 100 | relations; one written twice alike is drawn once |
| `usecase` | `subgraphs` | 50 | boundaries that hold something |
| `usecase` | `notes` | 50 | notes |
| `usecase` | `node_rows` | 100 | lines of a note, once wrapped |
| `block` | `blocks` | 100 | blocks, with those that have blocks in them; a `space` is none |
| `block` | `edges` | 100 | links; also, whatever the limit, `render` gives up when it takes too long to find paths for them |
| `block` | `block_depth` | 8 | blocks nested in each other |
| `block` | `rows` | 1000 | rows of the drawing |
| `block` | `columns` | 700 | columns of the drawing |
| `treeview` | `nodes` | 500 | entries |
| `treeview` | `columns` | 700 | columns of the drawing; each level of the tree takes four |
| `mindmap` | `nodes` | 1000 | nodes, with the root |
| `mindmap` | `rows` | 1000 | rows of the drawing |
| `mindmap` | `columns` | 700 | columns of the drawing |
| `kanban` | `tasks` | 200 | tasks |
| `kanban` | `rows` | 1000 | rows of the drawing |
| `kanban` | `columns` | 700 | columns of the drawing, not of the board |
| `gitgraph` | `commits` | 500 | commits, with merges and cherry-picks |
| `gitgraph` | `rows` | 1000 | rows of the drawing |
| `gitgraph` | `columns` | 700 | columns of the drawing; in a graph from left to right each commit takes four or more |
| `ishikawa` | `nodes` | 1000 | causes, and the effect |
| `ishikawa` | `rows` | 1000 | rows of the drawing |
| `ishikawa` | `columns` | 700 | columns of the drawing |
| `packet` | `fields` | 500 | fields |
| `packet` | `rows` | 1000 | rows of the drawing; each row of 32 bits takes four, or two when no field starts in it |
| `packet` | `columns` | 700 | columns of the drawing |
| `cynefin` | `items` | 200 | items of all domains |
| `cynefin` | `transitions` | 100 | transitions, those in the list too |
| `cynefin` | `rows` | 1000 | rows of the drawing |
| `cynefin` | `columns` | 700 | columns of the drawing: as many as `opts.width` |
| `timeline` | `periods` | 200 | time periods |
| `timeline` | `events` | 500 | events of all periods |
| `timeline` | `rows` | 1000 | rows of the drawing |
| `timeline` | `columns` | 700 | columns of the drawing |
| `journey` | `tasks` | 500 | tasks |
| `journey` | `rows` | 1000 | rows of the drawing |
| `journey` | `columns` | 700 | columns of the drawing |
| `json` | `depth` | 20 | levels of objects and arrays whose entries are drawn; those below are drawn as `{…}` or `[…]`, not an error |
| `json` | `nodes` | 500 | keys and items that are drawn, each a row |
| `json` | `text` | 80 | cells of a string or a key; a longer one is cut with `…`, not an error |
| `json` | `columns` | 700 | columns of the drawing; each level of the tree takes four |
| `yaml` | `depth` | 20 | levels of mappings and sequences whose entries are drawn; those below are drawn as `{…}` or `[…]`, not an error |
| `yaml` | `nodes` | 500 | keys and items that are drawn, each a row, those of an alias included |
| `yaml` | `text` | 80 | cells of a string or a key; a longer one is cut with `…`, not an error |
| `yaml` | `columns` | 700 | columns of the drawing; each level of the tree takes four |
| `eventmodeling` | `frames` | 200 | frames |
| `eventmodeling` | `links` | 400 | arrows between frames, those of Mermaid's inference included |
| `eventmodeling` | `rows` | 1000 | rows of the drawing |
| `eventmodeling` | `columns` | 700 | columns of the drawing |
| `railroad` | `items` | 1000 | texts, names of rules, special sequences, and classes and ranges of characters in all rules |
| `railroad` | `depth` | 30 | expressions nested in each other, and brackets |
| `railroad` | `rows` | 1000 | rows of the drawing |
| `railroad` | `columns` | 700 | columns of the drawing |
| `zenuml` | `participants` | 30 | participants |
| `zenuml` | `items` | 200 | messages, replies and comments together |
| `zenuml` | `blocks` | 50 | blocks (`if`, `while`, ...) |
| `zenuml` | `block_depth` | 20 | `{ ... }` nested in each other, those of calls and of blocks |
| `zenuml` | `rows` | 1000 | rows of the drawing |
| `zenuml` | `columns` | 700 | columns of the drawing |
| `pie` | `slices` | 500 | slices; one whose label is there again does not count |
| `pie` | `rows` | 1000 | rows of the drawing |
| `pie` | `columns` | 700 | columns of the drawing: as many as `opts.width` |
| `gantt` | `tasks` | 500 | tasks, milestones included |
| `gantt` | `days` | 100000 | days of all tasks that are compared with `excludes`; none without it |
| `gantt` | `rows` | 1000 | rows of the drawing |
| `gantt` | `columns` | 700 | columns of the drawing: as many as `opts.width` |
| `quadrant` | `points` | 500 | points |
| `quadrant` | `rows` | 1000 | rows of the drawing, with the list below the chart |
| `quadrant` | `columns` | 700 | columns of the drawing: as many as `opts.width` |
| `xychart` | `series` | 50 | bars and lines: `bar` and `line` statements |
| `xychart` | `values` | 2000 | values of all series |
| `xychart` | `height` | 16 | not a limit but a setting: the rows between the axes of a vertical chart, at least 2 |
| `xychart` | `rows` | 1000 | rows of the drawing |
| `xychart` | `columns` | 700 | columns of the drawing, counted as `opts.width` |
| `radar` | `axes` | 200 | axes |
| `radar` | `curves` | 50 | curves |
| `radar` | `rows` | 1000 | rows of the drawing: at least one for each curve of each axis |
| `radar` | `columns` | 700 | columns of the drawing: as many as `opts.width` |
| `wardley` | `components` | 200 | components and anchors, those of pipelines included |
| `wardley` | `links` | 300 | links between components; one written twice alike is drawn once |
| `wardley` | `notes` | 100 | notes and annotations |
| `wardley` | `rows` | 1000 | rows of the drawing, with the list below the map |
| `wardley` | `columns` | 700 | columns of the drawing: as many as `opts.width` |
| `treemap` | `nodes` | 500 | sections and leaves, all levels together |
| `treemap` | `rows` | 1000 | rows of the drawing, with the list below the map |
| `treemap` | `columns` | 700 | columns of the drawing: as many as `opts.width` |
| `venn` | `regions` | 500 | sets, unions and other areas with texts |
| `venn` | `texts` | 2000 | texts |
| `venn` | `rows` | 1000 | rows of the drawing |
| `venn` | `columns` | 700 | columns of the drawing: `opts.width` at most |
| `sankey` | `flows` | 500 | flows, the rows of its source |
| `sankey` | `rows` | 1000 | rows of the drawing: one for each flow and each node, and two more |
| `sankey` | `columns` | 700 | columns of the drawing: as many as `opts.width` |

The time a drawing takes grows faster than its size: at a few times the defaults it can take seconds. An unknown type or
limit, or a value that is not a positive integer, is a mistake in the host's code, and `render` throws an error.

## Versions

The package follows [Semantic Versioning](https://semver.org) from 0.1.0. Until 1.0.0, a change that breaks a host's code
comes only with a new minor version (0.1.x to 0.2.0) and is in the [changelog](CHANGELOG.md); a patch version is safe to
take. The promise covers what [API](#api) describes. It does not cover the other modules, the wording of messages, or the
look of a drawing, which may improve in any version.

## Development

Only the tools need Neovim: the specs and the site's generator run in it. Install
[mise](https://mise.jdx.dev), then run `mise trust && mise install` once.

```sh
mise run fmt            # format with StyLua
mise run lint           # StyLua check, selene and the lua-language-server type check
mise run test           # the specs (mini.test, in headless Neovim), all or the files named
mise run test-portable  # a set of diagrams and this page's plain Lua examples on Lua 5.1, LuaJIT and Lua 5.4
mise run site           # build the documentation site into .site/
mise run unicode        # generate the table of character widths from Unicode's data files
```

## Contributing and releasing

See [CONTRIBUTING.md](CONTRIBUTING.md), which also explains how to cut a release, and the [design](docs/design.md).

## License

[MIT](LICENSE)
