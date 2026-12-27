# Supported diagram types

The 34 diagram types of Mermaid v13.0.0 and what this package does with each. A type is a page of Mermaid's
documentation. The types that are not drawn give an error of the kind `unsupported`; for them, the last column is the
plan, which may change until the type is drawn.

In Mermaid the bare keyword is the official one, and the form with `-beta`, where there is one, is an alias of it. This
package reads a keyword of every type it draws with `-beta` too.

What is the same in every type is read for all of them. The `title` of the front matter is drawn above the diagram. The
rest of the front matter, `%%{init: ...}%%` and other directives, `%%` comments, `accTitle` and `accDescr` are skipped.

## Flowcharts and sequence diagrams

| Type | Keywords | Drawn | Shape of the drawing |
| --- | --- | --- | --- |
| [Flowchart](https://mermaid.js.org/syntax/flowchart.html) | `flowchart`, `graph` | yes | Boxes in ranks, joined by lines with arrowheads; subgraphs are frames |
| [Sequence](https://mermaid.js.org/syntax/sequenceDiagram.html) | `sequenceDiagram` | yes | Participants in a row, with lifelines down and messages across; blocks are frames |

Mermaid's `flowchart-elk`, a flowchart with another layout, is not drawn.

### Line ends

What the ends of the lines between boxes look like, here at a box to the right (`─►│`). A pointed one turns with its
line. Flowcharts have arrows, circles and crosses, on either end or on both, alike or not, and ER diagrams the last four;
the others are for the class diagrams to come. A flowchart's link with different ends, such as `A o--> B`, is drawn as
it is written, where Mermaid leaves out the end at its start.

| End | Drawn | Up, down, left | Meaning |
| --- | --- | --- | --- |
| Arrow | `─►` | `▲` `▼` `◄` | Direction |
| Circle | `─○` | the same | A flowchart's `--o` |
| Cross | `─×` | the same | A flowchart's `--x` |
| Open arrow | `─>` | `^` `v` `<` | Association, dependency (dashed line) |
| Hollow triangle | `─▷` | `△` `▽` `◁` | Inheritance, realization (dashed line) |
| Filled diamond | `─◆` | the same | Composition |
| Hollow diamond | `─◇` | the same | Aggregation |
| Two bars | `─╂╂` | `┿` on lines up and down | Exactly one |
| Circle and bar | `─○╂` | `┿` on lines up and down | Zero or one |
| Bar and toes | `─╂<` | toes `v` `^` `>`, bar `┿` on lines up and down | One or more |
| Circle and toes | `─○<` | toes `v` `^` `>` | Zero or more |

The last four are the crow's feet of ER diagrams. The sign next to the box is the most there may be, one (a bar) or many
(toes that spread towards the box); the one behind it is the least, none (a circle) or one (a bar).

An end may also have a text, such as `1` or `0..*`: to the right of a line that runs up or down, and on a line that runs
left or right. A dashed line, solid line or thick line goes with every end.

## Graph family

Boxes joined by lines, placed as in a flowchart unless the row says otherwise.

| Type | Keywords | Drawn | Shape of the drawing |
| --- | --- | --- | --- |
| [State](https://mermaid.js.org/syntax/stateDiagram.html) | `stateDiagram-v2`, `stateDiagram` | no | Rounded boxes; `●` and `◉` for start and end; composite states are frames |
| [Class](https://mermaid.js.org/syntax/classDiagram.html) | `classDiagram`, `classDiagram-v2` | no | Boxes with compartments for attributes and methods; UML line ends |
| [ER](https://mermaid.js.org/syntax/entityRelationshipDiagram.html) | `erDiagram` | yes | Boxes with a table of attributes; crow's-foot line ends |
| [Requirement](https://mermaid.js.org/syntax/requirementDiagram.html) | `requirementDiagram` | yes | Boxes with the fields as rows; arrows labelled with the relation |
| [C4](https://mermaid.js.org/syntax/c4.html) | `C4Context`, `C4Container`, `C4Component`, `C4Dynamic`, `C4Deployment`, `c4-beta` | no | Boxes with name, technology and wrapped description; boundaries are frames |
| [Use case](https://mermaid.js.org/syntax/usecase.html) | `usecase`, `usecase-beta` | no | Stick figures for actors and rounded boxes for use cases; the system is a frame |
| [Swimlanes](https://mermaid.js.org/syntax/swimlanes.html) | `swimlane`, `swimlane-beta` | yes | A flowchart in lanes, each a band across the whole drawing; [some syntax](#swimlanes) is not drawn |
| [Agentflow](https://mermaid.js.org/syntax/agentflow.html) | `agentflow`, `agentflow-beta` | no | Boxes shaped by the kind of step; flows are frames |
| [Architecture](https://mermaid.js.org/syntax/architecture.html) | `architecture`, `architecture-beta` | yes | Services as boxes, placed by the sides their lines leave from, not as in Mermaid; groups are frames; [some syntax](#architecture) is not drawn |
| [Block](https://mermaid.js.org/syntax/block.html) | `block`, `block-beta` | no | Boxes on the grid of columns the source gives, with a layout of its own |

Not drawn in an ER diagram, with an error of the kind `unsupported`: subgraphs, markdown strings (``"`**text**`"``),
quoted texts and attributes of several lines, a blank name, and the parent end `u`. The marks of `**bold**` and
`_italic_` in other texts are drawn as written. A relationship written twice alike is drawn once. As in Mermaid, an
unquoted label is one word, a word of the syntax, such as `class`, `one` or `to`, is a name only in quotes, and `2FA`
without quotes is two entities, `2` and `FA`.

Not drawn in a requirement diagram: markdown strings (``"`**text**`"``) and quoted texts of several lines, which give
an error of the kind `unsupported`. The marks of `**bold**` and `*italic*` in other texts are drawn as written. Every
relation is a solid arrow, also those that Mermaid dashes. As in Mermaid, a relation to a name that is not defined is
left out.

### Swimlanes

The lanes are the subgraphs at the top, in source order: columns side by side when the diagram runs up or down, rows when
it runs left or right. A subgraph in a lane is a frame. A node named in two lanes is in the first, and a lane without
nodes is left out. Nodes in no lane come after the last one.

Not drawn, each an error of the kind `unsupported`:

- links to or from a lane as a whole;
- a diagram without nodes, and an empty subgraph in a lane that has nodes;
- what is not drawn in a flowchart either: `direction` in a subgraph, the shapes written `@{ ... }`, flags,
  parallelograms, trapezoids and double circles, markdown strings, invisible links (`~~~`) and ids of links (`e1@-->`).

### Architecture

Mermaid places these diagrams with a force-directed layout. Here they are placed on a grid, so a drawing has the same
sides and lines but other places: `a:R -- L:b` puts `a` and `b` on a row, `a:B -- T:b` in a column, and `a:T -- L:b` puts
`b` above `a` and to the right of it. `align row` and `align column` count first. Where these contradict each other, the
earlier one holds, and the line of the other goes around. A group is placed by itself: alignments and edges across its
frame order its nodes too, but where nothing says which of two nodes in it comes first, they are put as they are declared,
and an alignment with nodes of other groups may not hold. Aligning the two as well settles it.

A service is a box with its title, or its id without one. Below it is the name of a built-in icon, such as `(server)`,
or its text icon; a `database` is a cylinder. A junction has no box: its lines meet there (`┼`), and any other two lines
that cross pass over each other. An edge with `{group}` ends at the frame of the group.

Read and left out: icons of icon packs, icons of groups, styles, classes, click actions, a `title` in the diagram, which
Mermaid does not draw either, and the `config` of the front matter (`seed`, `randomize`, ...).

Not drawn, each an error of the kind `unsupported`:

- markdown strings (``"`**text**`"``) and quoted texts of several lines;
- an edge from the frame of a group to something in that group;
- an edge from a side of a service to the same side of the same service.

As in Mermaid, an id is ASCII and starts neither with a capital `L`, `R`, `T` or `B` nor with `title`. Two edges between
the same sides of a junction and of a service are one line.

## Trees, lists and lanes

| Type | Keywords | Drawn | Shape of the drawing |
| --- | --- | --- | --- |
| [Mindmap](https://mermaid.js.org/syntax/mindmap.html) | `mindmap` | no | A tree that grows to the right from its root |
| [TreeView](https://mermaid.js.org/syntax/treeView.html) | `treeView`, `treeView-beta` | no | A tree of lines downwards, like a listing of folders |
| [Kanban](https://mermaid.js.org/syntax/kanban.html) | `kanban` | no | Columns side by side, with a box for each task |
| [Timeline](https://mermaid.js.org/syntax/timeline.html) | `timeline` | no | A list down a vertical line, a point for each period |
| [User journey](https://mermaid.js.org/syntax/userJourney.html) | `journey` | no | Tasks by section, each with its score as a bar and its actors |
| [Git graph](https://mermaid.js.org/syntax/gitgraph.html) | `gitGraph` | no | Commits as points on a lane for each branch |
| [Packet](https://mermaid.js.org/syntax/packet.html) | `packet`, `packet-beta` | no | Rows of 32 bits, split into fields |
| [Ishikawa](https://mermaid.js.org/syntax/ishikawa.html) | `ishikawa`, `ishikawa-beta` | no | A horizontal spine that ends in the effect, with the causes above and below it |
| [JSON and YAML](https://mermaid.js.org/syntax/json.html) | `json`, `json-beta`, `yaml`, `yaml-beta` | no | A tree of keys and values |
| [Event modeling](https://mermaid.js.org/syntax/eventmodeling.html) | `eventmodeling` | no | A grid: time from left to right, a lane for each kind of step |
| [Cynefin](https://mermaid.js.org/syntax/cynefin.html) | `cynefin`, `cynefin-beta` | no | Four frames in a 2x2 grid, with confusion between them; items as lists |
| [Railroad](https://mermaid.js.org/syntax/railroad.html) | `railroad`, `railroad-beta`, `railroad-ebnf`, `railroad-ebnf-beta`, `railroad-abnf`, `railroad-abnf-beta`, `railroad-peg`, `railroad-peg-beta` | no | A track from left to right for each rule, with branches and loops |
| [ZenUML](https://mermaid.js.org/syntax/zenuml.html) | `zenuml` | no | As a sequence diagram |

## Charts

A chart fills a width in cells. Its series are told apart by the fills `█ ▓ ▒ ░` and a legend. Four types have no
faithful shape in text, so a substitute will show their data: pie, radar, venn and sankey.

| Type | Keywords | Drawn | Shape of the drawing |
| --- | --- | --- | --- |
| [Gantt](https://mermaid.js.org/syntax/gantt.html) | `gantt` | no | A row for each task, with a bar on an axis of dates |
| [XY chart](https://mermaid.js.org/syntax/xyChart.html) | `xychart`, `xychart-beta` | no | Bars and lines between two axes |
| [Quadrant](https://mermaid.js.org/syntax/quadrantChart.html) | `quadrantChart` | no | A frame split in four, with the points at their places |
| [Treemap](https://mermaid.js.org/syntax/treemap.html) | `treemap`, `treemap-beta` | no | Nested boxes with areas proportional to their values |
| [Wardley](https://mermaid.js.org/syntax/wardley.html) | `wardley`, `wardley-beta` | no | Components at their places in a frame: visibility up, evolution to the right |
| [Pie](https://mermaid.js.org/syntax/pie.html) | `pie` | no | Substitute: a bar for each slice, with its percentage |
| [Radar](https://mermaid.js.org/syntax/radar.html) | `radar`, `radar-beta` | no | Substitute: a group of bars for each axis, one bar for each curve |
| [Venn](https://mermaid.js.org/syntax/venn.html) | `venn`, `venn-beta` | no | Substitute: a list of the regions, each with its sets and its text |
| [Sankey](https://mermaid.js.org/syntax/sankey.html) | `sankey`, `sankey-beta` | no | Substitute: a list of the flows by source, with bars proportional to their values |
