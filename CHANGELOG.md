# Changelog

What changed for the users of mermaid-text.lua, by version. Versions follow [Semantic Versioning](https://semver.org);
the [README](README.md#versions) says what that covers before 1.0.0.

## 0.1.0

The first release. The renderer comes from [rubric.nvim](https://github.com/ksysoev/rubric.nvim), no longer needs Neovim,
and draws every diagram type of Mermaid 13.

### The package

- Runs on Lua 5.1, LuaJIT and Lua 5.4, with no dependencies.
- `render(source, opts)` returns the drawing as strings (`lines`) and as runs marked `node`, `text` or `edge` (`chunks`),
  with its `width` and `height`.
- A diagram that is not drawn gives an error with a `kind` (`unsupported`, `syntax`, `too_large`, `glyph_width` or
  `internal`) and a short `message`.
- `opts.measure` replaces the package's own measuring of text, as with Neovim's `nvim_strwidth()`.
- `opts.width` sets the width in cells that the drawing of a scaled type is fitted to, 80 by default. Kanban boards,
  packet and cynefin diagrams, timelines, user journeys, event models, pie charts, gantt charts, quadrant charts, XY
  charts, radar charts, Wardley maps, treemaps, Venn and sankey diagrams are such types; the others ignore it. The
  README says [how each uses it](README.md#width).
- `opts.limits` changes the size limits of a diagram type for a call. The README lists [the limits](README.md#limits) of
  every type, with their defaults.

### Diagram types

The [support matrix](docs/support.md) says how each type is drawn, and what of it is not.

Boxes and lines:

- Flowcharts (`flowchart`, `graph`): boxes in ranks, joined by lines with arrows, circles or crosses at their ends, and
  subgraphs as frames.
- State diagrams (`stateDiagram-v2`, `stateDiagram`): states, transitions, starts and ends, composite states with
  concurrent regions, choices, forks, joins and notes.
- Class diagrams (`classDiagram`, `classDiagram-v2`): classes with their attributes, methods, annotations and generics,
  every relation with its UML ends, multiplicities and label, lollipop interfaces, namespaces and notes.
- Entity relationship diagrams (`erDiagram`): entities with their attributes, relationships with crow's feet, and
  subgraphs as frames.
- Requirement diagrams (`requirementDiagram`): requirements and elements with their fields, `contains` as a solid arrow
  and every other relation as a dashed one.
- Swimlane diagrams (`swimlane`): flowcharts whose subgraphs at the top are lanes, bands across the whole drawing, as
  columns or rows.
- Agentflow diagrams (`agentflow`): a box shape for each kind of step, and containers as frames or, collapsed, as one box.
- C4 diagrams (`C4Context`, `C4Container`, `C4Component`, `C4Dynamic`, `C4Deployment`, and Mermaid 13's second syntax,
  `c4-beta`): elements as boxes with their type, technology and description, boundaries and deployment nodes as frames,
  and every kind of relation.
- Use case diagrams (`usecase`): actors as stick figures, use cases, system boundaries as frames, notes, and every kind
  of relation, with `«include»` and `«extend»`.
- Architecture diagrams (`architecture`): services placed by the sides their edges leave from, groups as frames, and
  junctions where lines cross.
- Block diagrams (`block`): blocks on the grid of columns the source gives, with spans, spaces, block arrows and blocks
  in blocks, and links that go around the blocks between.

Messages between participants:

- Sequence diagrams (`sequenceDiagram`): participants with their lifelines, messages, activations, notes, and blocks such
  as `loop` and `alt` as frames.
- ZenUML diagrams (`zenuml`), as sequence diagrams: calls with their activations and replies, async messages, creations,
  `if`, loops, `opt`, `par` and `try` as frames, annotators as marks (`«actor»`) and comments as notes.

Trees, lists and lanes:

- Mindmaps (`mindmap`): a tree that grows to the right from its root, with every shape of node.
- TreeView diagrams (`treeView`): a tree of lines like a listing of folders, given by indentation or by box-drawing
  connectors, with the descriptions in a column.
- Ishikawa (fishbone) diagrams (`ishikawa`): a spine that ends in the effect, with the causes above and below it and their
  sub-causes listed along them.
- JSON (`json`) and YAML (`yaml`) diagrams: a tree of keys and values, with `path@{ view: collapsed }`. JSON must be
  strict. YAML is the subset that Mermaid reads, with anchors, aliases and block scalars.
- Kanban boards (`kanban`): columns of equal width side by side, with a box for each task and its ticket, assignee and
  priority.
- Timelines (`timeline`): a list down a line, with a point for each time period, its events beside it, and the names of
  the sections above their periods.
- User journeys (`journey`): a table of the tasks by section, each with its score as a bar and its actors.
- Git graphs (`gitGraph`): commits as points on a lane for each branch, from left to right, down or up, with their ids and
  tags, merges, and cherry-picks as dotted lines.
- Event modeling diagrams (`eventmodeling`): a grid with a column for each frame and a lane for each kind and namespace,
  the data of the frames, and arrows between them. What does not fit in the width goes on in another band below.
- Packet diagrams (`packet`): rows of 32 bits, split into fields with the numbers of their bits above, where every bit is
  equally wide.
- Cynefin diagrams (`cynefin`): the framework's grid of four frames with confusion between them, the items as lists, and
  the transitions as arrows between the frames, or in a list below where there is no room for one.
- Railroad diagrams of grammars in EBNF (`railroad-ebnf`), ABNF (`railroad-abnf`), PEG (`railroad-peg`) and in Mermaid's
  intermediate form (`railroad`): a track for each rule, with branches, lines past what is optional and lines back from
  what is repeated.

Charts and maps:

- Pie charts (`pie`), as a table: a row for each slice, with a bar in proportion to its value, exact to an eighth of a cell,
  its percentage and, with `showData`, its value.
- Gantt charts (`gantt`): a row for each task with a bar on an axis of dates, where done, active and critical tasks have
  fills of their own and milestones are points. Dates are computed as in Mermaid, with `after`, `until` and `excludes`,
  and depend on neither the clock nor the time zone.
- Quadrant charts (`quadrantChart`): a frame split in four, with the titles of the quadrants, the labels of the axes, and
  the points with their names.
- XY charts (`xychart`), vertical and horizontal: bars and lines between two axes with their numbers and categories, and a
  legend.
- Radar charts (`radar`), as a group of bars for each axis: a bar for each curve, exact to an eighth of a cell, on one
  scale, with its value, and a legend.
- Wardley maps (`wardley`): components and anchors at their places in a frame, links as lines that go around everything
  else, movements as arrows, pipelines as boxes, notes and annotations.
- Treemaps (`treemap`): nested boxes, with the cells of each leaf in proportion to its value.
- Venn diagrams (`venn`), as a list of their regions in a frame: each set and each union, with its label, size and texts.
- Sankey diagrams (`sankey`), as a list of the flows by source, each with a bar, exact to an eighth of a cell, and its
  value, and a table of the nodes with what flows in and out of them.

### In all or most types

- The `title` of the front matter is drawn above the diagram, but for Ishikawa diagrams. A title in the diagram itself
  wins over it. The `config` of the front matter is ignored.
- `%%` comments, `%%{...}%%` directives, also over several lines, and `accTitle` and `accDescr` are skipped. In a few
  types some of these are text, as in Mermaid: the [support matrix](docs/support.md) says where.
- A keyword with `-beta` after it, such as `sequenceDiagram-beta`, is read as the keyword.
- As in Mermaid, no-break spaces and other white space of Unicode are blanks between words in flowcharts, swimlane,
  sequence, state, class, requirement, block, C4 (but not `c4-beta`), agentflow, Ishikawa and event modeling diagrams,
  mindmaps, kanban boards, timelines, user journeys, and XY, gantt and quadrant charts. Before the keyword they are
  skipped in every type, so a file that starts with a byte order mark is drawn.
- Boxes and frames without any relation are put in rows of at most 120 columns, from top to bottom and bottom to top, in
  every type made of nodes and edges but swimlanes.
- Wrapped Chinese and Japanese text does not start a line with closing punctuation or end one with an opening bracket,
  unless the line has no other place to break.
- Styling, such as `classDef`, `style` and `click`, is ignored in the types that have it, but for the cylinders and dashed
  lines of `style` in `c4-beta` diagrams.
