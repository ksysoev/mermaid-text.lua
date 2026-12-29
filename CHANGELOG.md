# Changelog

What changed for the users of mermaid-text.lua, by version. Versions follow [Semantic Versioning](https://semver.org);
the [README](README.md#versions) says what that covers before 1.0.0.

## Unreleased

- Draws state diagrams (`stateDiagram-v2`, `stateDiagram`): states, transitions, starts and ends, composite states with
  concurrent regions, choices, forks, joins and notes, whose text wraps at 40 cells. The
  [support matrix](docs/support.md#state-diagrams) says what is not drawn. Their size limits are in `opts.limits.state`.
- Draws class diagrams (`classDiagram`, `classDiagram-v2`): classes with their attributes, methods, annotations and
  generics, every relation with its UML ends, multiplicities and label, lollipop interfaces, namespaces and notes, whose
  text wraps at 40 cells. The [support matrix](docs/support.md#class-diagrams) says what is not drawn. Their size limits
  are in `opts.limits.class`.
- Draws architecture diagrams (`architecture`): services are placed by the sides their edges leave from, groups are
  frames and junctions are where lines cross. The limits in `opts.limits.architecture` are `nodes`, `edges`, `groups`,
  `aligned` and `node_rows`. The [support matrix](docs/support.md#architecture) says what is not drawn.
- Draws entity relationship diagrams (`erDiagram`): entities with their attributes, relationships with crow's feet, and
  subgraphs as frames. The limits are `nodes`, `edges`, `subgraphs` and `node_rows` in `opts.limits.er`.
- Draws requirement diagrams (`requirementDiagram`): requirements and elements with their fields, `contains` as a solid
  arrow and every other relation as a dashed one. The limits are `nodes`, `edges` and `node_rows` in
  `opts.limits.requirement`.
- Draws swimlane diagrams (`swimlane`): flowcharts whose subgraphs at the top are lanes, bands across the whole drawing,
  as columns or rows. The [support matrix](docs/support.md#swimlanes) says what is not drawn.
- Draws agentflow diagrams (`agentflow`): a box shape for each kind of step, containers as frames or, collapsed, as one
  box. The limits are `nodes`, `edges` and `subgraphs` in `opts.limits.agentflow`. The
  [support matrix](docs/support.md#agentflow) has the shapes and what is not drawn.
- Draws C4 diagrams (`C4Context`, `C4Container`, `C4Component`, `C4Dynamic`, `C4Deployment`): elements as boxes with
  their type, technology and description, which wraps at 40 cells, boundaries and deployment nodes as frames, and every
  kind of relation. The [support matrix](docs/support.md#c4-diagrams) says what is not drawn. Their size limits are in
  `opts.limits.c4`.
- Draws `c4-beta` diagrams, the second C4 syntax of Mermaid 13, like the other C4 diagrams: every kind of element, arrow
  and diagram, steps, and the cylinders and dashed lines of `style`. Its colors and the legend are ignored.
- Draws use case diagrams (`usecase`): actors as stick figures, use cases, system boundaries as frames, notes, whose text
  wraps at 40 cells, and every kind of relation, with `«include»` and `«extend»`. The
  [support matrix](docs/support.md#use-case-diagrams) says what is not drawn. Their size limits are in
  `opts.limits.usecase`.
- Draws block diagrams (`block`): blocks on the grid of columns the source gives, with spans, spaces, block arrows and
  blocks in blocks, and links that go around the blocks between. The limits are `blocks`, `edges`, `block_depth`, `rows`
  and `columns` in `opts.limits.block`. The [support matrix](docs/support.md#block-diagrams) says what is not drawn.
- Draws treeView diagrams (`treeView`): a tree of lines like a listing of folders, given by indentation or by box-drawing
  connectors, with the descriptions in a column. The [support matrix](docs/support.md#treeview) says what is not drawn.
  The limits are `nodes` and `columns` in `opts.limits.treeview`.
- Draws mindmaps (`mindmap`): a tree that grows to the right from its root, with every shape of node. The limits are
  `nodes`, `rows` and `columns` in `opts.limits.mindmap`. The [support matrix](docs/support.md#mindmaps) says what is
  ignored.
- Draws kanban boards (`kanban`): columns of equal width side by side, with a box for each task and its ticket, assignee
  and priority; texts may be markdown strings and go on over several lines. The [support matrix](docs/support.md#kanban) says what is not drawn. The limits are `tasks`, `rows` and
  `columns` in `opts.limits.kanban`.
- `opts.width` sets the width in cells that the drawing of a scaled type is fitted to, 80 by default. Kanban boards,
  packet and cynefin diagrams, timelines, user journeys, event models, pie charts, gantt charts, quadrant charts, XY
  charts, radar charts, wardley maps, treemaps, Venn and sankey diagrams are such types; the others ignore it.
- Wrapped Chinese and Japanese text does not start a line with closing punctuation or end one with an opening bracket,
  unless the line has no other place to break.
- Draws git graphs (`gitGraph`): commits as points on a lane for each branch, from left to right, down or up, with their
  ids and tags, merges, and cherry-picks as dotted lines. The limits are `commits`, `rows` and `columns` in
  `opts.limits.gitgraph`. The [support matrix](docs/support.md#git-graphs) says what is not drawn.
- Draws Ishikawa (fishbone) diagrams (`ishikawa`): a horizontal spine that ends in the effect, with the causes above and
  below it and their sub-causes listed along them. The limits are `nodes`, `rows` and `columns` in
  `opts.limits.ishikawa`. The [support matrix](docs/support.md#ishikawa) says what is ignored.
- Draws packet diagrams (`packet`): rows of 32 bits, split into fields with the numbers of their bits above, where every
  bit is equally wide and the rows fit in `opts.width`. The limits are `fields`, `rows` and `columns` in
  `opts.limits.packet`. The [support matrix](docs/support.md#packet) says what is ignored.
- Draws cynefin diagrams (`cynefin`): the framework's grid of four frames with confusion between them, the items as lists,
  and the transitions as arrows between the frames, or in a list below where there is no room for one. The drawing is as
  wide as `opts.width`. The limits are `items`, `transitions`, `rows` and `columns` in `opts.limits.cynefin`. The
  [support matrix](docs/support.md#cynefin) says what is not drawn.
- Draws timelines (`timeline`): a list down a line, with a point for each time period, its events beside it, and the names
  of the sections above their periods. The [support matrix](docs/support.md#timelines) says what is not drawn. The limits
  are `periods`, `events`, `rows` and `columns` in `opts.limits.timeline`.
- Draws user journeys (`journey`): a table of the tasks by section, each with its score as a bar and its actors, never
  wider than `opts.width`. The limits are `tasks`, `rows` and `columns` in `opts.limits.journey`. The
  [support matrix](docs/support.md#user-journeys) says what is not drawn.
- Draws JSON diagrams (`json`): a tree of keys and values, with `path@{ view: collapsed }`. The JSON must be strict; a
  mistake in it is a `syntax` error with its line. The limits are `depth`, `nodes`, `text` and `columns` in
  `opts.limits.json`; the first and the third shorten the drawing instead of giving an error. The
  [support matrix](docs/support.md#json) says what is ignored.
- Draws YAML diagrams (`yaml`): the same tree as for JSON, of the subset of YAML that Mermaid reads, with anchors, aliases
  and block scalars. Tags, complex keys and several documents are `unsupported`. The limits are `depth`, `nodes`, `text`
  and `columns` in `opts.limits.yaml`. The [support matrix](docs/support.md#yaml) says how each is read.
- Draws event modeling diagrams (`eventmodeling`): a grid with a column for each frame and a lane for each kind and
  namespace, the data of the frames, and arrows between them. What does not fit in `opts.width` goes on in another band
  below. The limits are `frames`, `links`, `rows` and `columns` in `opts.limits.eventmodeling`. The
  [support matrix](docs/support.md#event-modeling) says what is not drawn.
- Draws railroad diagrams of grammars in EBNF (`railroad-ebnf`), ABNF (`railroad-abnf`), PEG (`railroad-peg`) and in
  Mermaid's intermediate form (`railroad`): a track for each rule, with branches, lines past what is optional and lines
  back from what is repeated, with the count when that is limited (`2..5×`). The limits are `items`, `depth`, `rows` and
  `columns` in `opts.limits.railroad`. The [support matrix](docs/support.md#railroad) says how each expression is drawn.
- Draws ZenUML diagrams (`zenuml`) as sequence diagrams: calls with their activations and replies, async messages,
  creations, `if`, loops, `opt`, `par` and `try` as frames, annotators as marks (`«actor»`) and comments as notes. The
  limits are `participants`, `items`, `blocks`, `block_depth`, `rows` and `columns` in `opts.limits.zenuml`. The
  [support matrix](docs/support.md#zenuml) says what is not drawn.
- Draws pie charts (`pie`) as a table: a row for each slice, with a bar in proportion to its value, exact to an eighth of a
  cell, its percentage and, with `showData`, its value. The limits are `slices`, `rows` and `columns` in
  `opts.limits.pie`. The [support matrix](docs/support.md#pie) says what is not drawn.
- Draws gantt charts (`gantt`): a row for each task with a bar on an axis of dates, where done, active and critical tasks
  have fills of their own and milestones are points. Dates are computed as in Mermaid, with `after`, `until` and
  `excludes`, and depend on neither the clock nor the time zone. The limits are `tasks`, `days`, `rows` and `columns` in
  `opts.limits.gantt`. The [support matrix](docs/support.md#gantt) says what is not drawn.
- Draws quadrant charts (`quadrantChart`): a frame split in four, half as high as it is wide in cells, with the titles of the
  quadrants, the labels of the axes at their ends, and the points with their names. A name that would overlap something
  is a number, with the name in a list below. The limits are `points`, `rows` and `columns` in `opts.limits.quadrant`.
  The [support matrix](docs/support.md#quadrant) says what is not drawn.
- Draws XY charts (`xychart`), vertical and horizontal: bars, exact to an eighth of a cell, and lines between two axes with
  their numbers and categories, and a legend. The limits are `series`, `values`, `rows` and `columns` in
  `opts.limits.xychart`, where `height` sets the rows of a vertical chart, 16 by default. The
  [support matrix](docs/support.md#xy-chart) says what is not drawn.
- Draws radar charts (`radar`) as a group of bars for each axis: a bar for each curve, exact to an eighth of a cell, on one
  scale from `min` to `max`, with its value, and a legend. The limits are `axes`, `curves`, `rows` and `columns` in
  `opts.limits.radar`. The [support matrix](docs/support.md#radar) says what is not drawn.
- Draws wardley maps (`wardley`): components and anchors at their places in a frame, visibility up and evolution to the right
  with its stages, links as lines that go around everything else, movements as arrows, pipelines as boxes, notes and
  annotations. A name that would overlap something is a number, with the name in a list below. The limits are
  `components`, `links`, `notes`, `rows` and `columns` in `opts.limits.wardley`. The
  [support matrix](docs/support.md#wardley) says what is not drawn.
- Draws treemaps (`treemap`): nested boxes that take the width, with the cells of each leaf in proportion to its value. A
  section is a frame with its name on it, and a leaf a box with its name and its value. A text without room is cut, or is a
  number, with the text in a list below. The limits are `nodes`, `rows` and `columns` in `opts.limits.treemap`. The
  [support matrix](docs/support.md#treemap) says what is not drawn.
- Draws Venn diagrams (`venn`) as a list of their regions in a frame: each set and each union, with its label, size and
  texts. The limits are `regions`, `texts`, `rows` and `columns` in `opts.limits.venn`. The
  [support matrix](docs/support.md#venn) says what is not drawn.
- Draws sankey diagrams (`sankey`) as a list of the flows by source, each with a bar, exact to an eighth of a cell, and its
  value, and a table of the nodes with what flows in and out of them. The limits are `flows`, `rows` and `columns` in
  `opts.limits.sankey`. The [support matrix](docs/support.md#sankey) says what is not drawn.
- Front matter is read instead of being an error, and its `title` is drawn above the diagram. Its `config` is ignored.
- `%%` comments after a statement, `%%{...}%%` directives over several lines, and `accTitle` and `accDescr`, also as a
  `{ ... }` block, are skipped in every diagram type. Unquoted text that ends a line, such as a sequence diagram's
  message or a subgraph's title, now ends at ` %%`; text in quotes, brackets, bars or a link does not. In an Ishikawa
  diagram, as in Mermaid, only comments on a line of their own are skipped, and `accTitle` and `accDescr` are text.
- A `%%{...}%%` directive may be anywhere between two parts of the document of a JSON or a YAML diagram, such as a key and
  its value. It was a `syntax` error there. In quoted texts it is text.
- As in Mermaid, a `%%{...}%%` directive over several lines no longer splits the statement it is in: `A --> B` is a link
  also with one before the `B`. An error in such a statement has the number of the directive's last line. This goes for
  quoted texts too, and for every diagram type but JSON and YAML diagrams, as said above.
- A `%%{...}%%` directive on one line in the name of a wardley map's component is no longer an error. One in the title of a
  wardley map or a railroad diagram no longer loses the text after it, and one in the title or a message of a ZenUML diagram
  is no longer drawn. One in a `title`, `accTitle:` or `accDescr:` of a `c4-beta` diagram, or in a `style` of it whose value
  cannot be read, is no longer an error. Nor is one inside a word, a tag, an arrow or a color of a `c4-beta` diagram: the
  parts around it join.
- As in Mermaid, nothing in the metadata of an agentflow (`@{ ... }`) is a comment, so one after a value is part of the
  value. In the brackets of a mindmap's node only a line that starts with `%%` is a comment. Both hold over several lines,
  where text after `%%` was lost.
- As in Mermaid, `%%` right after a `%%{...}%%` directive in the middle of a line is text where any other `%%` there is: in
  the notes of a state diagram, the texts of a kanban board, the members of a class, and the labels, stereotypes and names of
  use case and sankey diagrams. The text after it was lost, or a second directive after it was drawn.
- As in Mermaid, an HTML tag with attributes in double quotes does not end a `label` in double quotes in the metadata of
  an agentflow or a kanban board, on one line or over several: `a@{ label: "x <b c="d">y</b>" }`. The rest of the label
  was lost.
- As in Mermaid, a text in single quotes in the metadata of an agentflow or a kanban board may go on over lines, however
  they are indented: a space joins them, and blank lines are one line break. It was cut at its first line. Another key after
  its closing quote (`label: 'x⏎ y', shape: tool`, where ⏎ is a line break) is a `syntax` error: it was lost.
- As in Mermaid, a comment line in a text over several lines leaves no blank row, and the blank lines right above it go with
  it: in the text of a mindmap's node, a note of a state diagram and the texts of a kanban board. A `%%{...}%%` directive
  alone on several lines in such a text, or in the metadata of an agentflow, leaves one blank row.
- A `%%{...}%%` directive on one line in a block `accDescr { ... }` is skipped with it, in every diagram type that skips the
  block. The block ended at the `}` of the directive: most types gave an error, and timelines and treeView diagrams drew
  the rest of the block. In JSON and YAML diagrams this goes for a directive over several lines too.
- A keyword with `-beta` after it, such as `sequenceDiagram-beta`, is read as the keyword.
- A flowchart's link with different heads at its two ends, such as `A o--> B`, is drawn instead of being an error.
- Some graphs, such as flowcharts with solid and dotted links between the same boxes or with a cycle, are drawn much
  narrower: their boxes no longer move apart for nothing. This goes for every type made of nodes and edges.
- From top to bottom and bottom to top, diagrams made of nodes and edges may be up to two columns wider, which can keep
  a line straight that had a bend. Subgraphs with a direction of their own stay as they were.
- Boxes without any relation no longer stand in one long row: from top to bottom and bottom to top, those of a frame, and
  those outside all frames, are put in rows of at most 120 columns. This goes for every type made of nodes and edges but
  swimlanes. Boxes that fit in one such row are drawn as before.
- A frame without any relation, to it or to anything in it, takes a place in those rows as a box does, so diagrams with
  many such frames are narrower. Frames and boxes that fit side by side in 120 columns are drawn as before.
- The ids of a flowchart may have dashes, dots and some other signs in them, such as `my-node` and `a.b`, and a subgraph
  with a title may have an id of several words: `subgraph one two[Title]`.
- Quoted texts of several lines in flowcharts and half arrows (`A-|\B: text`) in sequence diagrams are `unsupported`
  errors that name them, no longer `syntax` errors. The [support matrix](docs/support.md#flowcharts) lists what is not
  drawn in both types.
- The dashed line of a note in a state, class or use case diagram always meets the note beside its text. It met a corner of
  some notes of one line, next to something taller.
- The dashed line of a note in a state or use case diagram is also drawn when the state, use case or actor has an edge to
  itself: it runs past that edge, and the box is a row or a column larger where it needs one.
- A comment or an `accTitle` below a label of a packet diagram is skipped also when the label has an HTML tag over several
  lines with an apostrophe in an attribute. In packet, cynefin and quadrant diagrams, pie charts and treemaps, such a
  label may start on the line of the keyword.
- A subgraph of a flowchart or an ER diagram, a container of an agentflow diagram and a composite state or a concurrent
  region of a state diagram are drawn in their own `direction`, such as a top-down frame in a left-to-right diagram. One
  with a link from something in it to something outside takes the direction around it, as in Mermaid.
- As in Mermaid, a composite state without a `direction` runs from top to bottom, with its concurrent regions side by side,
  also in a state diagram with the direction `LR`, `RL` or `BT`. It took the direction around it, and does so now only
  when a transition leads from a state in it to one outside, or the other way.
- A `direction` in a subgraph of a swimlane diagram is accepted when it is the same as the diagram's. Any other one is still
  `unsupported` there.
- `A&B` is now one node in flowcharts, swimlane and agentflow diagrams, as in Mermaid. It was drawn as two, `A` and `B`:
  write `A & B`, with a blank on both sides of the `&`, for these. `A& B`, `A &B` and `A[x]&B` are `syntax` errors.
- The ids in these three types may also have `:`, `,`, `#`, `%`, `\`, `` ` `` and `&` in them, and a dash at the start or
  the end, such as `a:b` and `A-`. A quoted id of a subgraph may have a title: `subgraph "q r"[Title]`.
- A class after a node in these three types may have the same characters as an id, such as `A:::b:c` and `A:::c&B`. These
  were `syntax` errors. So may one after a block of a block diagram, where the rest of such a name was drawn as another
  block or was an error. `a:::b:2` still is a block that takes two columns. Classes are ignored, as before.
- Unquoted texts of several lines in these three types are `unsupported` errors that name them, as quoted ones are, no
  longer `syntax` errors.
- A value of a chart that is far smaller than the smallest number shown, such as one with 152 zeros after its point, is
  drawn as `<0.01` on Neovim 0.12 too. A bug in its LuaJIT made it a huge number, or an error about the width.
- Flowcharts and swimlane diagrams with thousands of subgraphs named in the body of another one are refused quickly. With
  20,000 nested ones, the error is `too_large` also when another subgraph names the outermost; it was `internal`.
- As in Mermaid, no-break spaces, the spaces of typography such as an em space, the wide space of Chinese and Japanese and
  a byte order mark are white space between words, around statements and after the keyword. This goes for flowcharts,
  swimlane, sequence, state, class, requirement, block, C4 (but not `c4-beta`), agentflow, Ishikawa and event modeling
  diagrams, mindmaps, kanban boards, timelines, user journeys, and XY, gantt and quadrant charts. In a label they stay as
  they are, and inside metadata (`@{ ... }`), which is YAML, nothing changes. Before the keyword they are skipped in every
  type, so a file that starts with a byte order mark is drawn.
- Packet, cynefin and quadrant diagrams, pie charts and treemaps with thousands of `%%{...}%%` directives on one line are
  read quickly. The time grew with the square of the length of the line.
- As in Mermaid, a `%%{...}%%` directive in a railroad diagram ends at its first `}%%` also when a `{` follows at once:
  `%%{a}%%{b}%%` is a directive and the text `{b}`, which is a `syntax` error between two rules. The rest of the line was
  lost without an error.

## 0.1.0

The first release. The renderer comes from [rubric.nvim](https://github.com/ksysoev/rubric.nvim) and no longer needs
Neovim.

- Draws flowcharts (`flowchart`, `graph`) and sequence diagrams (`sequenceDiagram`) as lines of box-drawing characters.
- Runs on Lua 5.1, LuaJIT and Lua 5.4, with no dependencies.
- `render(source, opts)` returns the drawing as strings (`lines`) and as runs marked `node`, `text` or `edge` (`chunks`),
  with its `width` and `height`.
- A diagram that is not drawn gives an error with a `kind` (`unsupported`, `syntax`, `too_large`, `glyph_width` or
  `internal`) and a short `message`.
- `opts.measure` replaces the package's own measuring of text, as with Neovim's `nvim_strwidth()`.
- `opts.limits` changes the size limits of a diagram type for a call.
