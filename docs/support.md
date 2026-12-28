# Supported diagram types

The 34 diagram types of Mermaid v13.0.0 and what this package does with each. A type is a page of Mermaid's
documentation; JSON and YAML diagrams share one and have a row each. All of them are drawn. The last column says
how, and what of each is not drawn.

In Mermaid the bare keyword is the official one, and the form with `-beta`, where there is one, is an alias of it, but for
[`c4-beta`](#c4-beta). This package reads a keyword of every type it draws with `-beta` too.

What is the same in every type is read for all of them. The `title` of the front matter is drawn above the diagram. The
rest of the front matter, `%%{init: ...}%%` and other directives, `%%` comments, `accTitle` and `accDescr` are skipped.
Only an [Ishikawa diagram](#ishikawa) takes some of these for text, and so do the strings of a [JSON diagram](#json) and of a
[railroad diagram](#railroad), and the document of a [YAML diagram](#yaml). A directive over several lines is skipped in a
text in quotes too, in every type but JSON and YAML diagrams, and what is around it is one statement.

## Flowcharts and sequence diagrams

| Type | Keywords | Drawn | Shape of the drawing |
| --- | --- | --- | --- |
| [Flowchart](https://mermaid.js.org/syntax/flowchart.html) | `flowchart`, `graph` | yes | Boxes in ranks, joined by lines with arrowheads; subgraphs are frames. [Some syntax](#flowcharts) is not drawn |
| [Sequence](https://mermaid.js.org/syntax/sequenceDiagram.html) | `sequenceDiagram` | yes | Participants in a row, with lifelines down and messages across; blocks are frames. [Some syntax](#sequence-diagrams) is not drawn |

Mermaid's `flowchart-elk`, a flowchart with another layout, is not drawn.

### Flowcharts

An id may have letters, digits and the characters ``! # $ % & ' * + , - . / : ? \ _ ` ``: `my-node`, `a:b`, `A-`. A link
right after an id ends it (`A-->B`), and so does the `:::` of a class. `A&B` is one node, and only an `&` with a blank on
both sides joins two: `A & B`. As in Mermaid, a node's id may not start with a keyword and a sign, such as `end-1` or
`end:1`. The id of a subgraph with a title may be several words, also in quotes: `subgraph one two[Title]`,
`subgraph "one two"[Title]`. The name of a class after a node, which is ignored, may have the same characters as an id:
`A:::b:c`. [Swimlanes](#swimlanes) and [agentflow diagrams](#agentflow) have the same ids and class names.

A subgraph with a `direction` is drawn in it, whatever the direction around it, and a subgraph without one takes the one
around it. As in Mermaid, the `direction` of a subgraph is ignored when a link leads from something in it to something
outside. A link to or from the subgraph itself does not count.

Not drawn, each an error of the kind `unsupported`:

- texts of several lines, quoted or not, and markdown strings (``"`**text**`"``), in a node, a link or a title;
- a `direction` outside of any subgraph, and one that is not alone on its line, of which Mermaid leaves out all else;
- the shapes written `@{ ... }`, flags, parallelograms, trapezoids, ellipses and double circles;
- invisible links (`~~~`), ids of links (`e1@-->`), and a link with a head only at its start (`A <--- B`);
- a link from a subgraph to itself or to what is in it;
- an empty subgraph, one without a name, two of one name, and one with the id of a node that has a text;
- a blank text.

### Sequence diagrams

Not drawn, each an error of the kind `unsupported`:

- half arrows, solid and dotted, in both directions: `-|\`, `-|/`, `-\\`, `-//`, `/|-`, `\|-`, `//-`, `\\-`, and the same
  with two dashes;
- arrows with two heads (`<<->>`, `<<-->>`) and central connections (`A->>()B`);
- participants with a type (`@{ "type": "database" }`), and created and destroyed ones;
- participant boxes (`box`), background highlights (`rect`), titles and `par_over` blocks.

### Line ends

What the ends of the lines between boxes look like, here at a box to the right (`─►│`). A pointed one turns with its
line. Flowcharts have arrows, circles and crosses, on either end or on both, alike or not, class diagrams the open arrow,
the triangle and the diamonds, and ER diagrams the last four. A flowchart's link with different ends, such as `A o--> B`,
is drawn as it is written, where Mermaid leaves out the end at its start.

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
| [State](https://mermaid.js.org/syntax/stateDiagram.html) | `stateDiagram-v2`, `stateDiagram` | yes | Rounded boxes; `●` and `◉` for start and end; composite states are frames, with a dashed rule between concurrent regions. [Not drawn](#state-diagrams): some transitions and notes of composite states, history states |
| [Class](https://mermaid.js.org/syntax/classDiagram.html) | `classDiagram`, `classDiagram-v2` | yes | Boxes with compartments for attributes and methods; UML [line ends](#line-ends); namespaces are frames. [Not drawn](#class-diagrams): markdown strings, quoted texts of several lines, lollipops with another end |
| [ER](https://mermaid.js.org/syntax/entityRelationshipDiagram.html) | `erDiagram` | yes | Boxes with a table of attributes; crow's-foot line ends; subgraphs are frames |
| [Requirement](https://mermaid.js.org/syntax/requirementDiagram.html) | `requirementDiagram` | yes | Boxes with the fields as rows; arrows labelled with the relation, dashed except for `contains` |
| [C4](https://mermaid.js.org/syntax/c4.html) | `C4Context`, `C4Container`, `C4Component`, `C4Dynamic`, `C4Deployment`, `c4-beta` | yes | Boxes with name, type, technology and wrapped description; databases are cylinders; boundaries are frames. [Not drawn](#c4-diagrams): the direction of a relation, styles (but for cylinders and dashed lines in `c4-beta`), markdown strings, quoted texts of several lines |
| [Use case](https://mermaid.js.org/syntax/usecase.html) | `usecase`, `usecase-beta` | yes | Stick figures for actors and boxes with round sides for use cases; systems are frames. [Not drawn](#use-case-diagrams): JSON tables, markdown strings |
| [Swimlanes](https://mermaid.js.org/syntax/swimlanes.html) | `swimlane`, `swimlane-beta` | yes | A flowchart in lanes, each a band across the whole drawing; [some syntax](#swimlanes) is not drawn |
| [Agentflow](https://mermaid.js.org/syntax/agentflow.html) | `agentflow`, `agentflow-beta` | yes | Boxes [shaped by the kind of step](#agentflow); flows are frames; [some syntax](#agentflow) is not drawn |
| [Architecture](https://mermaid.js.org/syntax/architecture.html) | `architecture`, `architecture-beta` | yes | Services as boxes, placed by the sides their lines leave from, not as in Mermaid; groups are frames; [some syntax](#architecture) is not drawn |
| [Block](https://mermaid.js.org/syntax/block.html) | `block`, `block-beta` | yes | Boxes on the grid of columns the source gives, with lines around them; [some syntax](#block-diagrams) is not drawn |

In an ER diagram a `subgraph` is a frame around its entities, with relationships to and from it by its name, not by its
title. An entity named in two subgraphs is in the first one to end, and a subgraph is drawn in its own `direction`
unless a relationship leads from something in it to something outside, both as in a [flowchart](#flowcharts). Not drawn,
with an error of the kind `unsupported`: an empty subgraph, a relationship between a subgraph and itself or what is in
it, two subgraphs of one name, a subgraph with the name of an entity that has an alias or attributes, markdown strings
(``"`**text**`"``), quoted texts and attributes of several lines, a blank name, and the parent end `u`. The marks of
`**bold**` and `_italic_` in other texts are drawn as written. A relationship written twice alike is drawn once. As in
Mermaid, an unquoted label is one word, a word of the syntax, such as `class`, `one` or `to`, is a name only in quotes,
and `2FA` without quotes is two entities, `2` and `FA`.

Not drawn in a requirement diagram: markdown strings (``"`**text**`"``) and quoted texts of several lines, which give
an error of the kind `unsupported`. The marks of `**bold**` and `*italic*` in other texts are drawn as written. As
in Mermaid, `contains` is a solid arrow and every other relation a dashed one, and a relation to a name that is not
defined is left out.

### State diagrams

A left note is drawn on the left of its state and a right one on its right. In a diagram with the direction `LR` or
`RL`, where the transitions leave on those sides, a left note is above its state and a right one below it. The same goes
for a composite state with such a direction. The text of a note wraps at 40 cells.

As in Mermaid, a composite state with a `direction` is drawn in it, and one without runs from top to bottom, whatever the
direction around it. But when a transition leads from a state in the composite state to one outside, or the other way,
the composite state takes the direction around it: that of the composite state it is in, or of the diagram. The line to a
note never does this, as a note is where its state is. When a composite state is opened twice, the `direction` of the
first part counts.

Concurrent regions are side by side in a composite state that runs from top to bottom, and one above the other in one
that takes the direction `LR` or `RL`. A `direction` in one of them is that of the region only. A region without one, or
one that a transition leads out of or into, takes the direction of its composite state.

Not drawn, an error of the kind `unsupported`:

- a transition from a composite state to itself, or between it and a state in it;
- a note beside a composite state;
- history states (`[H]`), and `state id <<...>>` with another word than `choice`, `fork` or `join`;
- a transition from a fork or a join to itself, and a description of a fork, a join or `[*]`;
- markdown strings, embedded diagrams (`mermaid id { ... }`) and collapsed views (`@{ view: collapsed }`).

Styles, classes and links (`classDef`, `class`, `style`, `:::`, `click`) are ignored. As in Mermaid, `state id` alone and
a floating note (`note "text" as id`) draw nothing.

### Class diagrams

| Part | Drawn as |
| --- | --- |
| Class | A box with its name, then its attributes and its methods below a rule each; a part without members is left out |
| Annotation (`<<interface>>`) | `«interface»` above the name, each of several on its own line |
| Generic (`List~T~`) | `List<T>`, in names and members |
| Relation | A line with its [ends](#line-ends), dashed for `..`; the multiplicities next to the ends, the label in the middle |
| Lollipop (`bar ()-- foo`) | A circle with the name of the interface, one for each relation |
| Namespace | A frame with its name or label on the border; `A.B` is a frame in the frame `A` |
| Note | A box beside its class, joined by a dashed line; a note for no class is a box of its own. Its text wraps at 40 cells |

The members are drawn as they are written, with their visibility (`+`, `-`, `#`, `~`) and classifiers (`*`, `$`). A
relation written twice alike is drawn once.

From top to bottom, a parent is above its children however the relation is written: `Duck --|> Animal` is drawn as
`Animal <|-- Duck`, where Mermaid puts `Duck` on top. Any other relation between a class and one of its ancestors is
laid out that way too. A cycle of relations through other classes may still put a parent lower. With `direction BT`,
`LR` or `RL` a relation runs as it is written, as in Mermaid. In a diagram with the direction `LR` or `RL`, a note is
above its class.

As in Mermaid, a name alone on a line declares nothing, a text after a `:` ends at another `:` or a `;`, and a namespace
holds only classes, notes and namespaces. Between the braces of a class, `%%` starts a comment only at the start of a
line, or on the line of the `{` when the `}` is on a line below; a text after a `:`, as everywhere in this package, ends
at ` %%`. Styles and click actions (`classDef`, `style`, `cssClass`, `:::name`, `click`, `link`, `callback`) are
ignored.

Not drawn, each an error of the kind `unsupported`:

- markdown strings (``"`**text**`"``) and quoted texts of several lines;
- a lollipop with a head or another lollipop at its other end, such as `A ()--> B`;
- a blank name or label of a class.

### Swimlanes

The lanes are the subgraphs at the top, in source order: columns side by side when the diagram runs up or down, rows when
it runs left or right. A subgraph in a lane is a frame. A node named in two lanes is in the first, and a lane without
nodes is left out. Nodes in no lane come after the last one.

Not drawn, each an error of the kind `unsupported`:

- links to or from a lane as a whole;
- a diagram without nodes, and an empty subgraph in a lane that has nodes;
- a `direction` in a lane or a subgraph that is not the diagram's, also when a link crosses its frame, and one outside of
  any lane;
- what is not drawn in a flowchart either: the shapes written `@{ ... }`, flags, parallelograms, trapezoids and double
  circles, markdown strings, texts of several lines, quoted or not, invisible links (`~~~`) and ids of links (`e1@-->`).

### Agentflow

| Kind | Drawn as | Looks like |
| --- | --- | --- |
| `task`, and a node without a kind | Rounded box | `│ A │` with round corners |
| `tool` | Subroutine | `││ A ││` |
| `input` | Stadium | `( A )` |
| `decision` | Rhombus | `< A >` with slanted corners |
| `refdoc` | Cylinder | `│ A │` below a second line, with round corners |
| `action` | Hexagon | `< A >` with slanted, inset corners |
| `connector` | Rounded box | as a task |
| `flow` | Frame with its name on the border | |
| `flow` with `view: collapsed`, or with nothing in it | Box with square corners | `│ A │` |

A link `-->` ends in an arrow, `--x` in a cross (`×`), and `-.-` is a dotted line without an end. A link to a node in a
collapsed container ends at the container. Mermaid's names of the shapes above, such as `diamond`, are read too. As in
Mermaid, a node in the brackets of another shape, such as `([A])`, is a task. Of the metadata (`@{ ... }`), `shape`
and `label` of a node and `view` of a container are used and all else is ignored, `connectorRef` included. As in
Mermaid, `view` belongs on the line of the `flow` or after its `end`. A `flow` without a title shows its id. A
node may be named `connectors`, which Mermaid leaves out. Nothing in the metadata is a `%%` comment, also on a line of its
own: `#` starts one there. As in YAML, a text in single quotes may go on over lines, however they are indented: a space
joins them, and blank lines between them are one line break. The next key is then on a line of its own; one after the
closing quote is an error of the kind `syntax`, as in Mermaid.

A container with a `direction` is drawn in it, unless a link leads from something in it to something outside, as a
subgraph of a [flowchart](#flowcharts) is. A collapsed one is a box, whatever its `direction`.

Not drawn, each an error of the kind `unsupported`:

- a `direction` outside of any container, and one that is not alone on its line;
- shapes of other names, double circles, ellipses, flags and trapezoids;
- a `flow` without a name;
- a link from a container to itself or to what is in it, unless the container is collapsed;
- markdown strings, and texts of several lines, quoted or not, in brackets or in a link.

### C4 diagrams

| Part | Drawn as |
| --- | --- |
| Person | A box marked `«person»` above its name |
| System, container, component | A box with its name and its type and technology, such as `[Container: Java]` |
| Database (`SystemDb`, `ContainerDb`, `ComponentDb`) | The same in a cylinder |
| Queue (`SystemQueue`, `ContainerQueue`, `ComponentQueue`) | The same in a box marked `«queue»` |
| External element (`..._Ext`) | Marked `«external»` |
| Description | Below a rule in the box |
| Boundary, deployment node | A frame with its name and type on the border: `Shop [SYSTEM]`. One that holds nothing is a box |
| Relation | An arrow with its label, and its technology below it; `BiRel` has an arrow at both ends, `Rel_Back` runs back |
| `title` | A line above the diagram, in place of the title of the front matter |

The texts of a box and of a relation wrap at 40 cells. Every macro is drawn in every one of the five diagrams. A relation
may join boundaries. One written twice alike is drawn once.

As in Mermaid, the relations of a `C4Dynamic` diagram are numbered in the order they are written in, and the index of
`RelIndex` is not looked at. An alias given twice changes the element that has it, and a relation without a label
argument is left out; one to an alias that nothing has is an error of the kind `syntax`.

Unlike in Mermaid, the layout decides where the elements are:

- `Rel_U`, `Rel_Down` and the others with a direction are drawn as plain relations;
- `Node_L` and `Node_R` are drawn as `Node`;
- `direction` turns the whole diagram, as in a flowchart.

Not drawn, each an error of the kind `unsupported`:

- a `direction` in a boundary that is not the diagram's;
- a relation of a boundary with itself or with what is in it;
- markdown strings (``"`**text**`"``) and quoted texts of several lines.

Styles and layout settings (`UpdateElementStyle`, `UpdateRelStyle`, `UpdateLayoutConfig`, `AddElementTag`, `AddRelTag`,
`classDef`, `style`, `click`), sprites, tags and links are ignored, and so are the description of a relation and the one
of a deployment node that is a frame.

#### `c4-beta`

The second C4 syntax of Mermaid 13, which its documentation does not mention yet, is drawn in the same way. Its keyword
has no form without `-beta`:

```
c4-beta container
person buyer "Buyer" "Places orders."
softwareSystem shop "Shop" {
  container api "API" "Serves orders." "Kotlin"
  container db "Orders" "" "PostgreSQL" :::store
}
buyer --> api : "Orders using" "HTTPS"
api --> db : "Reads and writes" :::async
style store shape:cylinder
style async line:dashed
```

| Part | Drawn as |
| --- | --- |
| `person`, `softwareSystem`, `container`, `component`, `group`, `deploymentNode`, `infrastructureNode` | A box with its kind and technology, such as `[Container: Kotlin]`, or `«person»`. One whose body holds elements is a frame with the same on its border |
| `instances "2..4"` of a deployment node | `x2..4` after its kind |
| `:::external` | Marked `«external»` |
| `-->`, `<--`, `<-->`, `---` | An arrow to the right end, to the left one or to both, or a line without one |
| Step (`2:`) | A number before the label, in a `dynamic` diagram only |
| `style` with `shape:cylinder` | The elements of the tag or the kind as cylinders |
| `style` with `line:dashed` or `line:dotted` | The relations of the tag with a dashed line |

As in Mermaid, only `title`, `accTitle`, `accDescr`, `direction`, `legend` and `style` cannot be ids. Left out as there are
the technology of a person or a software system, `instances` of anything but a deployment node, and a `style` with a value
that cannot be read (`fill:#12`), as a whole. An id that is declared twice, or that a relation names and nothing has, is an
error of the kind `syntax`.

Not drawn, each an error of the kind `unsupported`: a relation of a frame with itself or with what is in it, and markdown
strings. The colors of a `style`, tags without one, the `legend` and the description of a frame are ignored.

### Use case diagrams

| Part | Drawn as |
| --- | --- |
| Actor | A stick figure with its label under it, without a box around it |
| Use case `Login`, `Login("Sign in")` | A box with round sides: `( Sign in )` |
| Use case `Login[Sign in]` | A box with square corners |
| `<<Employee>>` | `«Employee»` above the label |
| `systemBoundary` | A frame with its title on the border. One that holds nothing is a box |
| `-->`, `--o`, `--x`, `--` and `<--`, `o--`, `x--` | A line with an arrow, a circle, a cross or nothing at that end |
| `--\|>` | A line with a hollow triangle at the more general one |
| `..> : include`, `..> : extend` | A dashed arrow with `«include»` or `«extend»` on it |
| `note for` | A box joined to its actor or use case by a dashed line; its text wraps at 40 cells |

An actor looks like this:

```text
     ○         ╭─────────────╮
    ─┼─ ──────►( Place order )
    ╱ ╲        ╰─────────────╯
  Customer
```

As in Mermaid, the diagram runs from left to right unless a `direction` says otherwise, a name that nothing declares is a
use case, and more dashes make a line longer. A relation written twice alike is drawn once.

Not drawn, each an error of the kind `unsupported`:

- JSON tables (`json Order@{ ... }`);
- markdown strings (``"`**text**`"``).

The metadata of an actor, a use case, a boundary or a relation (`@{ type: hollow, icon: "fa:user", business: true }`) is
read and ignored: every actor is the same figure, and a `package` is a frame. So are `classDef`, `class`, `style`, `:::`,
`click` and `linkStyle`, and the ids of relations (`e1@-->`). What is ignored is not checked either: an unknown key or
value of the metadata, a class or a style of a name that nothing has, or an id that two relations share is no error here,
though it is in Mermaid.

What would change the drawing is an error of the kind `syntax`, as in Mermaid: a name with two labels, shapes or
stereotypes, or of two kinds, an `include` or `extend` with an actor, a generalization between an actor and a use case, a
relation in or to a boundary, or a boundary in another one.

A `%%` in a label, in quotes or in a stereotype is text (`A <<50 %% off>>`). After a statement it starts a comment, which
Mermaid takes only on a line of its own.

An actor with more lines on a side than fit at its figure and label, or with a relation to itself, has a border on that
side, which the lines join.

### Architecture

Mermaid places these diagrams with a force-directed layout. Here they are placed on a grid, so a drawing has the same
sides and lines but other places: `a:R -- L:b` puts `a` and `b` on a row, `a:B -- T:b` in a column, and `a:T -- L:b` puts
`b` above `a` and to the right of it. `align row` and `align column` count first. Where these contradict each other, the
earlier one holds, and the line of the other goes around. The search for places has a bound, so in a large diagram with
many groups a line may go around although places that keep all of these exist.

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

### Block diagrams

The columns of a grid all have the width that its widest block needs, and the blocks of a row have one height. A grid in
a block has columns of its own. A block that is wider than the columns left in its row is cut to them. A block that has
blocks in it is a frame with its text as the title, whatever its shape, as in Mermaid.

A block arrow (`id<["Label"]>(right)`) is a box with an arrowhead in the border of each side it points to: `x` is left
and right, `y` is up and down, and several may be given, as in `(x, down)`. No link meets the box at an arrowhead.

A link takes a free way from block to block. It never runs through a block that is not its own; it may cross other links
and the frames of blocks that have blocks in them. The grid gets more room when the links need it. A link that still has
no free way, or none with a place for its label, is an error of the kind `unsupported`, with its line. The search for
the ways gives up after a while, which many links with long labels, or between the same two blocks, can lead to: that is
an error of the kind `too_large`.

Styles, classes and links (`classDef`, `class`, `style`, `:::`, `click`) are ignored, and an icon such as `fa:fa-car` is
drawn as written. The name of a class after a block (`a:::name`) may have the characters of an id of a
[flowchart](#flowcharts), but a `:` and a number at its end are the span: `a:::b:2` takes two columns. As in Mermaid, a
block with a link after it loses its span.

Not drawn, each an error of the kind `unsupported`:

- flags, parallelograms, trapezoids and double circles;
- a shape or a text that a block with blocks in it is given after its `end`;
- a link between a block and one in it;
- invisible links (`~~~`), and texts of links between bars (`-->|text|`);
- markdown strings, and quoted texts of several lines.

A text without double quotes, in brackets or on a link, is an error of the kind `syntax`.

## Trees, lists and lanes

| Type | Keywords | Drawn | Shape of the drawing |
| --- | --- | --- | --- |
| [Mindmap](https://mermaid.js.org/syntax/mindmap.html) | `mindmap` | yes | A tree that grows to the right from its root, not around it as in Mermaid; [colors and icons](#mindmaps) are not drawn |
| [TreeView](https://mermaid.js.org/syntax/treeView.html) | `treeView`, `treeView-beta` | yes | A tree of lines downwards, like a listing of folders, with the descriptions in a column. [Not drawn](#treeview): icons, highlights, markdown strings, quoted texts of several lines |
| [Kanban](https://mermaid.js.org/syntax/kanban.html) | `kanban` | yes | Columns side by side, with a box for each task; they share [`opts.width`](../README.md#width). [Not drawn](#kanban): links of tickets, icons |
| [Timeline](https://mermaid.js.org/syntax/timeline.html) | `timeline` | yes | A list down a vertical line, a point for each period, fitted to [`opts.width`](../README.md#width); always vertical, also with `LR`. [Not drawn](#timelines): colors, icons, markdown strings, texts on the line below their keyword |
| [User journey](https://mermaid.js.org/syntax/userJourney.html) | `journey` | yes | A table of the tasks by section, each with its score as a bar and its actors, in at most [`opts.width`](../README.md#width). [Not drawn](#user-journeys): markdown strings, faces and colors, scores that are not from 1 to 5 |
| [Git graph](https://mermaid.js.org/syntax/gitgraph.html) | `gitGraph`, `gitGraph:` | yes | Commits as points on a lane for each branch, from left to right, down (`TB:`) or up (`BT:`). [Not drawn](#git-graphs): another name of the main branch |
| [Packet](https://mermaid.js.org/syntax/packet.html) | `packet`, `packet-beta` | yes | Rows of 32 bits, split into fields with the numbers of their bits above; they fit in [`opts.width`](../README.md#width). [Not drawn](#packet): other lengths of a row, a descending order of the bits, rows without numbers |
| [Ishikawa](https://mermaid.js.org/syntax/ishikawa.html) | `ishikawa`, `ishikawa-beta` | yes | A horizontal spine that ends in the effect, with the causes above and below it and their sub-causes listed along them; [styling and the title](#ishikawa) are not drawn |
| [JSON](https://mermaid.js.org/syntax/json.html) | `json`, `json-beta` | yes | A tree of keys and values downwards, not linked cards as in Mermaid. [Not drawn](#json): colors, the direction, the end of long strings |
| [YAML](https://mermaid.js.org/syntax/json.html) | `yaml`, `yaml-beta` | yes | The same tree as for JSON. [Not drawn](#yaml): tags, complex keys, several documents, the links of aliases, and what is not drawn for JSON |
| [Event modeling](https://mermaid.js.org/syntax/eventmodeling.html) | `eventmodeling` | yes | A grid with a column for each frame, from left to right, and a lane for each kind and namespace, joined by arrows; it goes on in another band below when it is wider than [`opts.width`](../README.md#width). [Not drawn](#event-modeling): frames that come from themselves, notes, specifications, colors, the `swimlane` layout |
| [Cynefin](https://mermaid.js.org/syntax/cynefin.html) | `cynefin`, `cynefin-beta`, `cynefin:`, `cynefin-beta:` | yes | Four frames in a 2x2 grid, with confusion between them, items as lists and transitions as arrows, as wide as [`opts.width`](../README.md#width). [Not drawn](#cynefin): the subtitles of the domains, wavy boundaries; diagonal transitions are in a list |
| [Railroad](https://mermaid.js.org/syntax/railroad.html) | `railroad`, `railroad-beta`, `railroad-ebnf`, `railroad-ebnf-beta`, `railroad-abnf`, `railroad-abnf-beta`, `railroad-peg`, `railroad-peg-beta` | yes | A track from left to right for each rule, with branches, lines past what is optional and lines back from what is repeated. [Not drawn](#railroad): in ABNF, repetitions of zero times, prose values (`<...>`) and texts with `%s` or `%i` |
| [ZenUML](https://mermaid.js.org/syntax/zenuml.html) | `zenuml` | yes | As a [sequence diagram](#flowcharts-and-sequence-diagrams): calls activate the participant they go to, and blocks are frames. [Not drawn](#zenuml): groups, references, dividers, colors, icons, a box where a participant is created |

### Mindmaps

```text
 ╭───────╮  ┌─ Origins
( mindmap )─┼─ Research ─┬─ On effectiveness
 ╰───────╯  └─ Tools     └─ On automatic creation
```

The root is on the left, and the nodes of one depth start in one column. Children are below each other in the order of
the source. A branch meets a node at its middle row, the upper one of two. A bang and a cloud are rounded boxes, like
`(text)`.

As in Mermaid, the parent of a node is the nearest one above it that is indented less, whatever the number of spaces; a
tab counts as one. A second node without a parent is an error of the kind `syntax`.

A label breaks at `<br>` and where the source breaks it. In a markdown string (``"`**text**`"``) the marks of bold and
italic text are left out, and it wraps at 40 cells. In other labels, where Mermaid 13 reads markdown too, the marks are
drawn as written.

Icons (`::icon(...)`) and classes (`:::name`) are ignored, and so are the colors and the layout that the `config` of the
front matter chooses. Mermaid has no other styling in mindmaps and takes a line such as `classDef a fill:#f96` for a
node. Here these are ignored: `classDef`, `style` and `linkStyle` with a common property (`classDef a fill:#f96`), and
`click` with a link or a `call` (`click a "https://example.com"`). `class a b` and any other `click` may be text, and
are ignored only when they are not indented more than the root. Any other line that starts with one of these words, such
as `style guide`, is a node.

As in Mermaid, an icon or a class has a line of its own: `Status:::done` is text, and `Status ::icon(done)` is a node
`done` with a rounded border. After a shape (`id[text]:::done`) they are ignored. In the brackets of a shape `%%` is text,
also over several lines, but a line that starts with it is a comment. Unlike in Mermaid, a `%%` after a space starts a
comment also in a text without a shape: write `["50 %% more"]` for the text.

All shapes and texts of nodes are drawn: none is an error of the kind `unsupported`. The keyword needs a space or a line
break after it, so `mindmap((root))` is not read as a mindmap.

### Ishikawa

```text
Methods          Machines
   │                 │
   ├─ no SOP         ├─ old press   ┌─────────┐
───┼─────────────────┴─────────────►│ Defects │
   ├─ training                      └─────────┘
   │
People
```

The effect is in the box at the end of the spine. The causes at the top are straight lines up and down from it, not
slanted ones as in Mermaid: the first is above the spine, the second below it, the third above it again, and so on from
left to right. Mermaid starts at the effect and goes to the left. The sub-causes of a cause are listed along its line, in
the order of the source from top to bottom on both sides, and what is below a sub-cause starts under its text.

As in Mermaid, the first line of text is the effect, on the line of the keyword or below it, and its indentation does not
count. Every other line is a cause, below the nearest one above it that is indented less, whatever the number of spaces;
a tab counts as one. A cause that is indented less than the first one is at the top. Blank lines may be anywhere, where
Mermaid refuses some of them. Without an effect, or with a line that starts with the word `ishikawa`, the diagram is an
error of the kind `syntax`.

A label breaks at `<br>` and wraps at 40 cells. A line that is a markdown string (``"`**text**`"``) as a whole is drawn
without its quotes and the marks of bold and italic text; in other lines these are drawn as written.

As in Mermaid, `%%` starts a comment only at the start of a line or right after the keyword: `50 %% more` is text. So are
lines that start with `accTitle` or `accDescr`. The blanks around a directive before a cause are its indentation. The
`title` of the front matter is not drawn, as the effect is in its place.

Mermaid has no styling here and takes it for text. This package ignores classes (`:::name`) and icons (`::icon(...)`) at
the end of a line or on a line of their own, and these statements when they are complete: `classDef name fill:#f00`,
`style name fill:#f00` with a common property, `click name "https://example.com"` (or `href "..."`, `call name()`), and
`class name other` when `other` has a `classDef`. Any other line that starts with one of these words, such as
`style guide`, `style of work: calm` or `click Save "twice"`, is a cause.

All causes are drawn, however deep they are: none is an error of the kind `unsupported`.

### TreeView

```text
├── src/
│   ├── index.ts  entry point
│   └── utils.ts
└── README.md     read me first
```

The levels are given by indentation, or by connectors: `├──`, `└──` and `│`, or the heavy `┣━━`, `┗━━` and `┃`. A
diagram with a connector at the start of any line is read the second way. A single root has no connector, several have
one each. A description (`## text`) is drawn in a column beside all names, and a `title` statement before the first
entry above the tree. Names are drawn as they are written, with their spaces and the `/` of a directory; a `<br>` in one
is text.

The levels are checked, where Mermaid takes any indentation. Each of these is an error of the kind `syntax`:

- tabs and spaces mixed in the indentation, on one line or in the diagram (among connectors, a tab goes to the next
  multiple of four columns);
- an entry further below its parent than the first step to the right in the diagram, which skips a level;
- an entry to the left of the one above it that is in line with no level above;
- in a diagram with connectors, an indented name without one.

Icons (`icon(name)`) and classes (`:::name`) are ignored, so `:::highlight` marks nothing. The styling statements of
other diagrams are names to Mermaid here. This package ignores them when they are complete: `classDef name fill:#f00`,
`style name fill:#f00`, `click name "url"` (or `href`, `call`), and `class name other` when `other` has a
`classDef`. In quotes, such a text is a name. As in the other types, ` %%` ends a name or a description, where to Mermaid
it is text; in quotes, a name keeps it.

Not drawn, each an error of the kind `unsupported`: markdown strings (``"`**text**`"``), quoted texts of several lines
and blank names.

### Kanban

```text
┌─ To do ──────────────────┐ ┌─ In progress ────────────┐
│┌────────────────────────┐│ │┌────────────────────────┐│
││ Write the docs         ││ ││ Draw the board         ││
│└────────────────────────┘│ ││ #MC-31  @knsv  High    ││
│┌────────────────────────┐│ │└────────────────────────┘│
││ Update the site        ││ │                          │
│└────────────────────────┘│ │                          │
└──────────────────────────┘ └──────────────────────────┘
```

The columns share [`opts.width`](../README.md#width) equally, and are all as high as the longest one. The texts wrap to
their column, and a word longer than a line is broken. A title that does not fit on the border goes on below it.

The items indented like the first one are columns. An item indented more is a task of the column above it, however deep;
one indented less is an error of the kind `syntax`. An item is `id[text]`, only an id, or only `[text]`, and other brackets
mean the same. As in Mermaid 13, a column whose id was used before is that column again: its tasks are added there.

Of the metadata (`@{ ... }`), the `ticket`, `assigned` and `priority` of a task are its last line, and a `label` replaces
the text of an item. The rest is ignored, and so are the first three on a column, as in Mermaid.

Ignored: `ticketBaseUrl`, as text has no links, classes (`:::name`) and icons (`::icon(name)`). The styling statements of
other diagrams are items to Mermaid here. This package ignores them when they are complete, as in a
[treeView](#treeview), and `style` and `click` only for an id that the board has. As in the other types, ` %%` ends an item
that is only an id, where to Mermaid it is text; in brackets it is kept.

A text may go on over several lines, quoted or not, and each line of the source starts a new line in the drawing. As in
Mermaid, a text without quotes ends at the next closing bracket, even on a line below: with a forgotten `]`, the next item
is a part of it. A line that starts with `%%` is left out of a text. A `label` breaks at its lines only in double quotes;
YAML joins the others. One in single quotes is read as in an [agentflow](#agentflow): blank lines in it are a line break,
and a key after its closing quote is an error when it went on over lines. Markdown strings (``"`**text**`"``) are drawn without their marks. Mermaid also reads the markdown
in other texts; here `**text**` keeps its stars.

Not drawn, an error of the kind `unsupported`: blank texts.

### Git graphs

```text
                                           [v1.0]
main     ●────┬─────────✖───┬────────────┬─●
         init │         fix ┆            │
              │             ╰┄╮          │
              │               ┆ [fix]    │
develop       ╰─●─────────────┴─●──────■─╯
                parser
```

Each branch has a lane, a row from left to right (`gitGraph` and `gitGraph LR:`) or a column that goes down
(`gitGraph TB:`) or up (`gitGraph BT:`). The lanes are in the order the branches are made in, or by their `order:`. A
branch without commits of its own shows only its name.

A commit is a point (`●`), a cross with `type: REVERSE` (`✖`) or a square with `type: HIGHLIGHT` (`■`). A merge and a
cherry-pick are points too, a merge unless it has a type. The line of a merge comes from the last commit of the branch
that it merges, and the line of a cherry-pick, which is dotted, from the commit that it copies. A line that crosses
another passes over it, which shows as a gap; where lines join, they belong together.

Each commit has a place of its own, in the order of the source. Its id is below it, and its tags are above it, in
brackets; when time goes down or up, both are to its right. A long id wraps, at 24 cells from left to right and at 40
otherwise. As in Mermaid, a cherry-pick without a `tag:` has the tag `cherry-pick:` with the id of its commit. Unlike in
Mermaid, a commit without an id shows none, and a commit that repeats an id is drawn beside the first one, not in its
place.

The messages of commits (`msg:`) are ignored, as in Mermaid, and so is the `gitGraph` part of the `config`:
`showBranches`, `showCommitLabel`, `rotateCommitLabel`, `parallelCommits`, `mainBranchOrder` and the colors. Mermaid has
no other styling in git graphs. Here `classDef`, `class`, `style`, `linkStyle`, `click`, `link` and `links` are ignored,
and so are a class (`:::name`) and an icon (`::icon(...)`) at the end of a line.

Not drawn, an error of the kind `unsupported`: another name of the main branch (`mainBranchName`), when the source goes
to that branch, merges it, or makes a branch `main` beside it. In other graphs the main branch is shown as `main`.

What Mermaid refuses is an error of the kind `syntax`, such as a merge of a branch into itself, a `checkout` of a branch
that does not exist, or a cherry-pick of a commit that is on the branch already.

### Packet

```text
 0     3 4     7 8            15 16                           31
┌───────┬───────┬───────────────┬───────────────────────────────┐
│Version│  IHL  │Type of Service│         Total Length          │
└───────┴───────┴───────────────┴───────────────────────────────┘
 32                                                          127
┌────────────────────────────────────────────────────────────────
│                             Data
└────────────────────────────────────────────────────────────────
                              Data
────────────────────────────────────────────────────────────────┐
                              Data                              │
────────────────────────────────────────────────────────────────┘
```

A row is 32 bits, and every bit takes the same number of cells, the most that fit in [`opts.width`](../README.md#width):
2 with the default of 80. A border between two fields is the last cell of a bit, so at 65 to 96 cells a field of one bit has
room for one character, and at 129 for three. A label is one line, where a `<br>` is a space, and one that is too long for
its field is cut with `…`. At fewer than 65 cells the label of a single bit is not shown.

A field that goes on in the next row is open on that side, in both rows, and has its label in each of its rows. The
numbers of its first and last bit are above the first of them. A row in which no field starts has no numbers. Numbers
that would touch each other are left out, as in Mermaid: first those of last bits, then those of single bits.

As in Mermaid, the first field starts at bit 0 and any other right after the one before it. A gap, an overlap, a field
that ends before it starts and a field of no bits are errors of the kind `syntax`.

The `title` of the diagram is drawn above it, rather than the one of the front matter. In a markdown string
(``"`**text**`"``) the marks of bold and italic text are left out; in other labels they are drawn as written.

Ignored: the `packet` part of the `config`. The rows always have 32 bits (`bitsPerRow`) and their numbers (`showBits`), in
ascending order (`bitOrder`). Mermaid has no styling in packet diagrams. Here `classDef`, `class`, `style`, `linkStyle`,
`click`, `link` and `links` are ignored, and so are a class (`:::name`) and an icon (`::icon(...)`) at the end of a line.
All the syntax of Mermaid 13 is read, so nothing is an error of the kind `unsupported`.

### Cynefin

```text
┌─ Complex ──────────────────┐                    ┌─ Complicated ──────────────┐
│ - Market research          │ Pattern identified │ - Competitive analysis     │
│                            ├───────────────────►│                            │
└────────────────────────────┘                    └───────────────────────────┬┘
 ▲                        ┌─────── Confusion ────────┐                        │
 │ Stabilized             │                          │ Best practice codified │
 │                        └──────────────────────────┘                        ▼
┌┴ Chaotic ──────────────────┐                    ┌─ Clear ────────────────────┐
│ - Crisis management        │    Complacency     │ - Standard pricing         │
│                            │◄───────────────────┤                            │
└────────────────────────────┘                    └────────────────────────────┘

Complex ──► Clear: Shortcut
```

The five domains are always drawn, at their places in Mermaid and whatever their order in the source; one without items is
an empty frame. The four frames at the corners have one size. The drawing is as wide as [`opts.width`](../README.md#width),
36 cells at least, and the items wrap to their frames. All items of confusion are drawn, not only the first three.

A transition is an arrow between two frames beside each other or above each other, or between confusion and a corner, with
its label beside it. These are in a list below the grid, in the order of the source:

- a transition from corner to corner across the grid (complex and clear, complicated and chaotic);
- one with a label that does not fit beside its arrow: a word is too wide, or it takes more than four lines. In a wider
  drawing it may fit;
- one of two opposite ones above each other, when both labels together do not fit beside confusion;
- one that repeats an arrow, from and to the same domains;
- a second one between confusion and the same corner;
- between frames beside each other, any transition when the drawing is narrower than 39 cells.

As in Mermaid, a domain that is there twice has the items of the last one, and a transition from a domain to itself is not
drawn. An item before the first domain, or after a transition or a title, is an error of the kind `syntax`.

The last `title` of the diagram is drawn above it, rather than the one of the front matter. In a markdown string
(``"`**text**`"``) the marks of bold and italic text are left out; in other texts they are drawn as written.

Not drawn: the subtitles of the domains ("Probe → Sense → Respond", "Emergent Practices"), the wavy boundaries and the
cliff between clear and chaotic. The `cynefin` part of the `config` is ignored: `width`, `height`, `padding`,
`showDomainDescriptions`, `boundaryAmplitude` and `seed`. Mermaid has no styling in cynefin diagrams. Here `classDef`,
`class`, `style`, `linkStyle`, `click`, `link` and `links` at the start of a line are ignored, and so are a class
(`:::name`) and an icon (`::icon(...)`) after a domain, an item or a transition.

A block between two lines `---` below the keyword, which Mermaid skips, is an error of the kind `unsupported`.

### Timelines

```text
History of Social Media Platform

Early years
●─ 2002 ── LinkedIn
│
●─ 2004 ── Facebook
│          Google
```

A timeline is always a list from top to bottom, with `timeline LR`, `timeline TD` or neither: in text, periods with many
events do not fit side by side. The name of a section is above its periods, and the periods before the first section have
none.

The texts wrap to [`opts.width`](../README.md#width), and a `<br>` breaks them too. When an event of a period takes several
lines, an empty row is between the events of that period. A `title` in the diagram is drawn rather than the one of the front
matter.

As in Mermaid, almost any line is a period. A period ends at its first `:` or `#`, and a `#` there starts a comment, unless
it is that of an entity code (`#35;`). An event starts at a `:` with white space after it, so `10:30` is an error as a
period, and text in an event. An event belongs to the last period, also when a section is between them. As in the other
types, ` %%` ends a text, where to Mermaid it is a part of it.

Ignored: colors, classes (`:::name`), and icons on a line of their own (`::icon(name)`); one such as `fa:fa-car` in a text
is drawn as written. The styling statements of other diagrams are periods or mistakes to Mermaid here. This package ignores
them when they are complete, as in a [treeView](#treeview), and `style` and `click` only for a period that the timeline has,
or when Mermaid could not read the line (`style a fill:#f00`, `click a "https://example.com"`).

Not drawn, each an error of the kind `unsupported`: markdown strings (``"`**text**`"``), blank texts, and a title, a section
or an event whose text is on the line below. The marks of `**bold**` in other texts are drawn as written.

### User journeys

```text
 My working day
 Go to work
   Make tea        █████ 5  Me
   Go upstairs     ███   3  Me
   Do work         █     1  Me, Cat
 Go home
   Go downstairs   █████ 5  Me
   Sit down        █████ 5  Me
```

A row for each task: its name, its score as a bar of one cell for each point and as a number, and its actors, if it has
any. The tasks are below the name of their section, and the title is at the top. The table is as wide as its texts. When
that is more than [`opts.width`](../README.md#width), the names and the actors wrap.

A score is a number from 1 to 5, as Mermaid's documentation says. Any other is an error of the kind `syntax`, though
Mermaid itself draws one. The bar of a fraction, such as 2.5, is rounded to a whole cell, and the
number has at most six digits.

As in Mermaid, the keywords are read in any case, a `#` that starts no entity code (`#35;`) starts a comment, and these
are errors of the kind `syntax`: a `;`, a `:` in the name of a section, and a task whose name starts with the word
`journey`. As in the other types, ` %%` ends a task, where to Mermaid it is text.

Mermaid has no styling in user journeys. Here classes (`:::name`), icons (`::icon(...)`) and the statements `classDef`,
`class`, `style`, `linkStyle`, `click`, `link` and `links` are ignored. A line with a number after its `:` is a task all
the same, such as `style guide review: 4: Me`, unless it only sets a property, such as `style a stroke-width: 4` or
`style a opacity:1`. The faces, the colors and the legend of the actors are not drawn, as the numbers and the
names say the same, and the `journey` part of the `config` is ignored.

Not drawn, each an error of the kind `unsupported`: markdown strings (``"`**text**`"``), blank names of tasks and
sections, and a `title` or a `section` with its text on the line below.

### JSON

```text
├── "app": "billing"
├── "regions"
│   ├── [0]: "us-east"
│   └── [1]: "eu-west"
├── "database": {…} 3 keys
└── "labels": {}
```

The entries keep the order of the source, and a key that is there twice is drawn twice. An item of an array has its index,
from 0. The document itself has no row, unless it is a scalar or empty.

Strings are drawn with their escapes decoded, in quotes, and with a space for each line break or other control character.
Numbers are drawn as written. A string or a key wider than 80 cells is cut with a `…`.

`path@{ view: collapsed }`, on a line before or after the document, draws an object or an array as `{…}` or `[…]` with the
number of its entries. A path is `key`, `key[0].other`, `["a key"]` or `$.key`; of a key that is there twice it is the
first. As in Mermaid, a path that leads to nothing, to a scalar or to the document itself is ignored. What is nested deeper
than 20 levels is collapsed too, and `view: expanded` does not open it. Both numbers are [limits](../README.md#limits) that
a host can change.

The document is strict JSON (RFC 8259): a comment, a comma after the last entry or a key without quotes is an error of the
kind `syntax` with its line and what was expected there. `%%` comments, `accTitle` and `accDescr` may be around the document,
not in it. `%%{...}%%` directives may be in it too, anywhere between two of its parts. More than 256 levels are an error of
the kind `too_large`, whatever the limits.

Ignored: `direction`, `classDef`, `class`, `style`, `click` and `path:::name`, and `json.collapseDepth` in the `config` of
the front matter.

### YAML

```yaml
yaml
services.cache@{ view: collapsed }

services:
  db: &db
    image: postgres # the main one
    ports: [5432]
  replica: *db
  cache: {size: 1.0, on: True}
```

```text
"services"
├── "db"
│   ├── "image": "postgres"
│   └── "ports"
│       └── [0]: 5432
├── "replica"
│   ├── "image": "postgres"
│   └── "ports"
│       └── [0]: 5432
└── "cache": {…} 2 keys
```

A document is drawn as the [JSON](#json) of the same data, with the same statements and limits. The statements are
before the document only, as in Mermaid: from its first line on, or from a `---` on, all is YAML. Even a `# comment`
starts it. In it `#` starts a comment, and `%%` is text. Only `%%{...}%%` directives are taken out of it, but not of
quoted and block scalars. A document whose first key starts like a statement (`style guide url:`) needs the `---`.

The reader knows the subset of YAML that Mermaid draws: block and flow mappings and sequences, plain, single-quoted and
double-quoted scalars, block scalars (`|`, `>`), comments, anchors and aliases.

- Numbers are drawn as written (`1.0`, `0x1F`, `.inf`). `True` is drawn as `true`, and `~` or a value that is left out
  as `null`. All other plain scalars are strings, `yes` and `on` too.
- An alias is drawn as the value of its anchor, once more, where Mermaid has a link to it. One that is in the value it
  stands for has no end, so it is drawn as `{…}` or `[…]`. A path does not lead on from an alias: what is collapsed
  inside the anchored value is collapsed in both.
- A key that is there twice is drawn twice, `<<` is an ordinary key, and `[a: 1]` has the string `a: 1`, all as in
  Mermaid.

Not drawn, each an error of the kind `unsupported`: tags (`!!str`, `!name`), complex keys (`? key`, or a collection as a
key), a quoted key in a sequence (`["a": 1]`), an anchor or an alias of a key outside of brackets, `%YAML` directives,
and more than one document. A mistake, such as a bad indentation or a quote that is not closed, is an error of the kind
`syntax` with its line. More than 64 levels are an error of the kind `too_large`, whatever the limits.

### Event modeling

```text
              │ ┌─────────┐
UI/Automation │ │ 01 ui   │
              │ │ Cart    │
              │ └────┬────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │      │       ┌────────────┐                 ┌─────────┐
Command/Read  │      └──────►│ 02 cmd     │        ┌───────►│ 04 rmo  │
Model         │              │ AddItem    │        │        │ Items   │
              │              ├────────────┤        │        └─────────┘
              │              │ id: number │        │
              │              └─────┬──────┘        │
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │                    │         ┌─────┴─────┐
Stream: Shop  │                    └────────►│ 03 evt    │
              │                              │ ItemAdded │
              │                              └───────────┘
```

A frame is a box in a column of its own, with its number, its kind (`ui`, `pcr`, `cmd`, `rmo` or `evt`), its name and,
below a line, its data. The columns are in the order of the source, whatever the numbers. The lanes are those of
Mermaid, with its names: `UI/Automation`, `Command/Read Model` and `Events`, and below each of them one for every
namespace of its kinds, such as `Stream: Inventory` for the events of `Inventory`. Only the lanes that have a frame are there.

The arrows are Mermaid's too. A frame comes from the nearest one before it in another lane, unless it is a reset frame
(`rf`) or names its sources with `->>`. A source that is not in the diagram, or comes later, draws no arrow. Arrows that
enter a box at the same place join; otherwise lines that cross do not.

The frames that do not fit in [`opts.width`](../README.md#width) go on in another band below, which has all the lanes
again. An arrow from one band to another is drawn as two ends with the number of the frame at the other side: `└► 04`
below the frame it comes from, and `03 ┐` above the one it goes to. The texts of a frame wrap at 30 cells, or less when the
width is smaller.

As in Mermaid, a `title` in the diagram counts only after something else on its line (`eventmodeling title My model`); a
`title` at the start of a line is an error of the kind `syntax`. So are two frames of one number, and inline data of
several lines, which needs a `data` block. `//` and `/* */` are comments too, and all of a `data` block but `%%{...}%%` is text. The type
of some data (`` `json` ``) is not shown.

Mermaid has no styling in event models. Here classes (`:::name`), icons (`::icon(...)`) and the statements `classDef`,
`class`, `style`, `linkStyle`, `click`, `link` and `links` are ignored, each with the rest of its line.

Not drawn, as in Mermaid: `note`, `gwt` and `entity`. The `config` is ignored, so `layout: swimlane` gives the same drawing.
A frame that comes from itself (`tf 01 ui Cart ->> 01`) is an error of the kind `unsupported`.

### Railroad

```text
                                  ┌─────────────────────┐
                                  │       ┌───────────┐ │
          ┌───────┐   ┌───────┐   │       │ ┌───────┐ │ │
number ├──┴─ "-" ─┴─┬─┤ digit ├─┬─┴─ "." ─┼─┤ digit ├─┼─┴──┤
                    │ └───────┘ │         │ └───────┘ │
                    └─────◄─────┘         └─────◄─────┘

digit  ├──┬─ "0" ────────┬──┤
          └─ ? 1 to 9 ? ─┘
```

The drawing of this grammar:

```text
number = "-"? digit+ ("." digit*)? ;
digit = "0" | ? 1 to 9 ? ;
```

A rule is a track from left to right between two bars, with its name before it. A text of the grammar is in quotes, the
name of a rule in a box, and a special sequence, which describes something in words, between question marks. Every way
along the lines from the left bar to the right one is a text that the rule allows. A line goes to the right, but one with
a `◄` goes back:

| Grammar | EBNF | ABNF | PEG | Intermediate form | Drawn |
| --- | --- | --- | --- | --- | --- |
| Text | `"a"` | `"a"`, `%x61`, `%d13.10` | `"a"` | `terminal("a")` | In quotes |
| Rule | `b` | `b` | `b` | `nonterminal("b")` | In a box |
| Description | `? c ?` | | | `special("c")` | Between question marks |
| One of several characters | | `%x30-39` | `[0-9]`, `[^a-z]`, `.` | | Without quotes: `[0-9]`, `[^a-z]`, `any character` |
| Sequence | `a b`, `a , b` | `a b` | `a b` | `sequence(a, b)` | One after another on the track |
| Choice | `a \| b` | `a / b` | `a / b` | `choice(a, b)` | Branches below each other, the first one on the track |
| Optional | `a?`, `[ a ]` | `[ a ]`, `*1a` | `a?` | `optional(a)` | A line above it that passes it by |
| Once or more | `a+` | `1*a` | `a+` | `oneOrMore(a)` | A line below it that goes back |
| Any number of times | `a*`, `{ a }` | `*a` | `a*` | `zeroOrMore(a)` | Both lines |
| A number of times | | `2*5a`, `3a`, `2*a`, `*5a` | | | The line back has the count: `2..5×`, `3×`, `2+×`, `0..5×`. From 0 on, there is a line above too |
| Predicate | | | `&a`, `!a` | | A `&` (`a` must follow, but is not read) or `!` (`a` must not follow) before `a`; a sequence is in brackets without quotes |
| Exception | `a - b` | | | | A `-` between the two, as in Mermaid: `a` but not `b`. It is in brackets without quotes in a sequence, as is a sequence in it |

`railroad-ebnf` reads both notations of EBNF, also mixed, and the comments `/* */` and `(* *)`; `railroad`, the
intermediate form, reads `/* */`. The same grammar gives the same drawing in every form that can say it. In quotes, `\n`, `\r` and `\t` are
control characters, which are drawn as they are written, and so is `\\`, a backslash; before any other character a `\` goes. A long rule stays on one
track: the drawing is as wide as it needs, whatever `opts.width` is.

The `title` of the diagram is drawn above it, rather than the one of the front matter. It is a line above the first rule.
A rule without its `;` is an error of the kind `syntax`, with the line where it should be.

In some places Mermaid 13 reads EBNF in another way. In `a? b?` it takes `? b?` for a special sequence; here a `?` right
after an element always makes that one optional. So does one after a space, unless there are only words up to the next `?`; a `,` before a
special sequence makes it clear. In `a-"b"` and `a- b` the `-` is the sign of an exception, not the end of the name `a-`. A rule may have a name that starts with `title`, or be called `title`.

Two readings are Mermaid's, but not those of the W3C: `a - b*` is `(a - b)*`, for which `a - (b*)` is the way to write the
other, and `[a-z]` is no class of characters but the rule `a-z`, optional.

In ABNF (`railroad-abnf`), as in Mermaid, the `;` of a rule is the last thing on its line, but for a `%%` comment: with
other text after it, it starts a comment, which the rule goes on after. Outside of a rule every `;` starts one, also
without text. Names have no `_`, and texts are in double quotes, where a
`\` is a character like any other. A numeric value is drawn as the text it stands for (`%x47.45.54` as `"GET"`, `%d13.10` as
`"\r\n"`) and a range of digits or of letters of one case as `[0-9]`; one with other characters stays as it is written, such as
`%x80-FF`. The drawing does not say that `"get"` stands for `GET` too in ABNF. `a =/ b` adds alternatives to the last rule `a` above
it, whose name may be in another case, which Mermaid does not read. A count that goes down (`5*2a`) is an error of the
kind `syntax`.

In PEG (`railroad-peg`) a `#` starts a comment. An element has one `&` or `!` before it and one `?`, `*` or `+` after it at most,
as in Mermaid, and `!a*` is `!(a*)`. Mermaid draws a predicate as one text, `!(...)`, where here the drawing has all of it. It does not
read classes of characters. Here they are on one line, drawn as they are written, and `\]` is a `]` in one.

Ignored: the `railroad` part of the `config`. Mermaid has no styling in railroad diagrams. Here classes (`:::name`), icons
(`::icon(...)`) and the statements `classDef`, `class`, `style`, `linkStyle`, `click`, `link` and `links` are ignored, each
statement with the rest of its line.

Not drawn, each an error of the kind `unsupported`, are in ABNF: repetitions of zero times (`0a`, `*0a`), and two things that
Mermaid does not read either, prose values (`<any octet>`) and texts that say whether case counts (`%s"a"`, `%i"a"`).

### ZenUML

```text
zenuml
  @Actor Client
  // Place an order
  Client->Shop.checkout(cart) {
    if (cart.isEmpty()) {
      return "nothing"
    }
    order = new Order(cart)
    Mail->Client: thanks
  }
```

```text
╭─────────╮        ┌──────┐      ┌─────────────┐  ┌──────┐
│ «actor» │        │ Shop │      │ order:Order │  │ Mail │
│ Client  │        │      │      │             │  │      │
╰────┬────╯        └──┬───┘      └──────┬──────┘  └──┬───┘
     │                │                 │            │
   ┌─┴────────────────┴─┐               │            │
   │   Place an order   │               │            │
   └─┬────────────────┬─┘               │            │
     │ checkout(cart) │                 │            │
     │───────────────►┃                 │            │
     │                ┃                 │            │
   ┌─ alt [cart.isEmpty()] ─┐           │            │
   │ │    nothing     ┃     │           │            │
   │ │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┃     │           │            │
   └────────────────────────┘           │            │
     │                ┃ «create» (cart) │            │
     │                ┃────────────────►┃            │
     │                ┃      order      ┃            │
     │                ┃◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┃            │
     │                ┃                 │     thanks │
     │<──────────────────────────────────────────────│
     │                ┃                 │            │
     │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┃                 │            │
     │                │                 │            │
```

A call (`A.method()`) is a message with a filled arrowhead (`►`), and an async message (`A->B: text`) has an open one
(`>`). Replies are dotted. A call comes from the participant whose block it is in; at the top it comes from the one of
`@Starter`, or from a caller without a name, which is a `●` beside the boxes.

- A call with a block `{ ... }` activates its receiver, and a reply ends that: the `return` that ends the block, or one
  without a text, which Mermaid does not draw. A call without a block has no activation, unless its value is assigned:
  `x = A.method()` has the reply `x`, after that of a `return` in its block, as in Mermaid.
  A call of its own (`check()`) has neither.
- `new A(x)` is a message `«create» (x)`. `A` is at the top like every participant, not at the row of the message.
  As in Mermaid, the participant of `a = new A()` is `a:A`, and `a.run()` is a call of another one, `a`.
- `while`, `for`, `forEach` and `loop` are frames titled `loop`, and `if` is one titled `alt`. `opt`, `par`, `critical`,
  `section`, `frame` and `try` with `catch` and `finally` are frames too.
- An annotator (`@Database`) and a stereotype (`<<main>>`) are marks above the name: `«database»`. `@Actor` has round
  corners too.
- A `// comment` is a note over the participants of the message below it, or of the first message in the block below it.
  The marks of bold and italic text go, other markdown stays as it is written. Comments in other places are
  ignored, as in Mermaid.

Ignored: colors and widths of participants, icons before a name (`[rocket]Web`; in the text of a message, a reply or a
block they stay as they are written), `/* ... */` comments, and the statements `classDef`,
`class`, `style`, `linkStyle`, `click`, `link`, `links` and `:::name`, each at the start of a line and with all its
parts. Mermaid has no such statements in ZenUML, so `style.apply()` is a call. As in Mermaid, comments in the brackets
of a call or a condition are drawn with it, and `%%` starts a comment there too.

Not drawn, each an error of the kind `unsupported`: participant groups (`group`), references (`ref`) and dividers
(`== text ==`). A `{`, a `(`, a `/*` or a quote that nothing closes is an error of the kind `syntax`, where Mermaid draws
what there is. The numbers that Mermaid gives the messages are not drawn either.

## Charts

A chart fills a width in cells. Its series are told apart by the fills `█ ▓ ▒ ░` and a legend. Four types have no
faithful shape in text, so a substitute shows their data: pie, radar, venn and sankey.

| Type | Keywords | Drawn | Shape of the drawing |
| --- | --- | --- | --- |
| [Gantt](https://mermaid.js.org/syntax/gantt.html) | `gantt` | yes | A row for each task, with a bar on an axis of dates, as wide as [`opts.width`](../README.md#width). [Not drawn](#gantt): `vert` markers, compact mode, the line of today, other tokens of `dateFormat` than those of numeric dates and times |
| [XY chart](https://mermaid.js.org/syntax/xyChart.html) | `xychart`, `xychart-beta` | yes | Bars and lines between two axes, as wide as [`opts.width`](../README.md#width). [Not drawn](#xy-chart): labels of points, values on the bars, the colors |
| [Quadrant](https://mermaid.js.org/syntax/quadrantChart.html) | `quadrantChart` | yes | A frame split in four, with the points at their places, as wide as [`opts.width`](../README.md#width). [Not drawn](#quadrant): the styles of points, the colors, the places of the axes |
| [Treemap](https://mermaid.js.org/syntax/treemap.html) | `treemap`, `treemap-beta` | yes | Nested boxes with areas proportional to their values, as wide as [`opts.width`](../README.md#width). [Not drawn](#treemap): the colors, the format of the values, the other settings of the `config` |
| [Wardley](https://mermaid.js.org/syntax/wardley.html) | `wardley`, `wardley-beta` | yes | Components at their places in a frame: visibility up, evolution to the right, as wide as [`opts.width`](../README.md#width). [Not drawn](#wardley): accelerators and deaccelerators, the size of the canvas, the offsets of labels, the colors |
| [Pie](https://mermaid.js.org/syntax/pie.html) | `pie`, `pie-beta` | yes | Substitute: a bar for each slice, with its percentage, as wide as [`opts.width`](../README.md#width). [Not drawn](#pie): the circle and its hole, the colors, a highlighted slice |
| [Radar](https://mermaid.js.org/syntax/radar.html) | `radar`, `radar-beta` | yes | Substitute: a group of bars for each axis, one bar with its value for each curve, as wide as [`opts.width`](../README.md#width). [Not drawn](#radar): the axes around a point, the graticule and its ticks, the colors |
| [Venn](https://mermaid.js.org/syntax/venn.html) | `venn`, `venn-beta` | yes | Substitute: a list of the regions in a frame, each with its sets, label, size and texts, at most as wide as [`opts.width`](../README.md#width). [Not drawn](#venn): the circles and how they overlap, the colors |
| [Sankey](https://mermaid.js.org/syntax/sankey.html) | `sankey`, `sankey-beta` | yes | Substitute: a list of the flows by source, with bars proportional to their values, and a table of the totals of the nodes, as wide as [`opts.width`](../README.md#width). [Not drawn](#sankey): the bands between the nodes, the colors |

### Gantt

```text
 A section
   Completed task  ░░░░░░
   Active task              ▓▓▓▓▓▓▓▓
   Future task                      ███████████████
 Critical tasks
   Fix the parser        ▒▒▒▒▒▒▒▒▒
   Released                                       ◆
                   ┌──────────────────────────────┐
                   2014-01-06            2014-01-17

 █ task   ▓ active   ▒ critical   ░ done
 ◆ milestone
```

A row for each task, in the order of the source, below the name of its section: its name and a bar from its start to its
end, both within a cell. The drawing is as wide as [`opts.width`](../README.md#width). The names wrap to two fifths of it
at most, and the axis, from the first start to the last end, takes the rest. A bar has one cell at least; a task that ends
before it starts has none.

The bars have a fill for each tag, and a milestone is a `◆` in the middle of its duration. The legend has those that are in
the chart, and there is none when all tasks are plain. Of several tags one shows: `milestone`, then `crit`, `active` and
`done`. So a critical task that is done looks like any critical one.

Dates are computed as in Mermaid 13:

- A task starts at its date, at the latest end of the tasks after `after`, or at the end of the task above it. It ends at
  its date, at the earliest start of the tasks after `until`, or after its duration (`ms`, `s`, `m`, `h`, `d`, `w`, `M` or
  `y`). The tasks that it names may be below it.
- Each day that `excludes` names (dates, weekdays, `weekends`) and `includes` does not moves the end of a task by a day,
  unless the end is a date like `2024-01-31`. A bar ends where the work does, and the next task starts after the excluded
  days. `weekend friday` makes Friday and Saturday the weekend.
- `inclusiveEndDates` makes an end that is a date the end of that day.

There are no time zones, and nothing depends on the day of the drawing. What `dateFormat` leaves out is of 2000-01-01,
00:00, where Mermaid takes it from today: `HH:mm` gives times of one day.

`dateFormat` has the tokens `YYYY`, `YY`, `MM`, `DD`, `HH`, `mm` and `ss`, signs between them, `T`, and texts in square
brackets. The other settings are for the axis:

- `axisFormat` has the directives `%a`, `%A`, `%b`, `%B`, `%d`, `%e`, `%H`, `%I`, `%j`, `%L`, `%m`, `%M`, `%p`, `%S`, `%y`,
  `%Y` and `%%`, with `-`, `_` or `0` after the `%` for how a number is filled up. With any other one the dates on the axis
  are like `2024-01-31`, as they are without `axisFormat`. When `dateFormat` has only a time, they are like `13:30`.
- `tickInterval` and `weekday` are read as in Mermaid. Without an interval, or with one that has more ticks than there are
  cells, the ticks are at round times with room for their texts, or at the two ends of the axis. A text that would touch
  the one before it is left out.

An error of the kind `syntax`, with its line, is some of what Mermaid draws in another way: an id that no task has (today,
in Mermaid), an end that is neither a date nor a duration (a duration of 0), a date in another format than `dateFormat`,
a word in `excludes` that is no day, a year before 100, and tasks that wait for each other. So are more than 10,000
excluded days in a task, as in Mermaid, and a chart without tasks, which is empty there.

A `%` in the name of a task is a part of it (`5% buffer :3d`), unless the line starts with it. To Mermaid it may start a
comment.

The last `title` of the chart is drawn above it, rather than the one of the front matter.

Not drawn, each an error of the kind `unsupported`: vertical markers (`vert`), the other tokens of `dateFormat`, such as
`MMM`, `X` and `x`, weekdays in `excludes` when `dateFormat` has no year, dates there when it has no year, month or day,
dates after the year 9999, and names in markdown.

Ignored: the line of today and `todayMarker`, `topAxis`, and `click`. So is the front matter but for its title, `displayMode:
compact` with it: each task has a row of its own. Mermaid has no other styling in gantt charts. Here classes (`:::name`),
icons (`::icon(...)`) and the statements `classDef`, `class`, `style`, `linkStyle`, `link` and `links` are ignored, unless
the line ends like a task: `style guide :3d` is one.

### Quadrant

```text
             Reach and engagement of campaigns
      High ┌───────────────────────┬───────────────────────┐
Engagement │    Need to promote    │   We should expand    │
           │                       │                       │
           │                       │                       │
           │                       │                       │
           │                       │                       │
           │     Campaign F ●      │                       │
           │                       │                       │
           │                       │  ● Campaign C         │
           │                       │                       │
           │   Campaign A ●        │                       │
           │                       │                       │
           ├───────────────────────┼───────────────────────┤
           │      Re-evaluate      │    May be improved    │
           │                       │                       │
           │                       │                       │
           │       Campaign E ●    │ Campaign D ●          │
           │                       │                       │
           │          Campaign B ● │                       │
           │                       │                       │
           │                       │                       │
           │                       │                       │
           │                       │                       │
       Low │                       │                       │
Engagement └───────────────────────┴───────────────────────┘
           Low Reach                              High Reach
```

The frame takes the whole width that the labels of the y-axis leave, and is half as high as it is wide in cells, so that
it looks square in a terminal. The labels of the x-axis are below it and those of the y-axis at its left, each at its end
of the axis: the first one of the y-axis is at the bottom. The labels wrap, those of the y-axis to at most a quarter of
the width. As in Mermaid, an arrow without a label after it (`x-axis Low -->`) is drawn as `⟶`.

A point is a `●` on the cell of its coordinates. It is always inside the frame, and on a line in the middle only when a
coordinate is exactly 0.5. Its name is beside it, at the right or at the left. A name that would overlap another one, a
point or a title, or that does not fit in the frame, is a number instead, and is in a list below the chart with the
coordinates, rounded to two decimals. Points on the same cell share a number. Where points are so close that a number has
no room either, it is left out, and the coordinates tell which point it is.

The title of a quadrant is in the first of its rows without a point, or in its middle when the chart has no points. In a
crowded quadrant it may share its rows with points. One without room is in the list below (`Top right: ...`). The last
`title` of the diagram is drawn above it, rather than the one of the front matter.

As in Mermaid, a text with a `:` or a bracket needs double quotes: `"a: (b)"`. In a markdown string (``"`**text**`"``) the
marks of bold and italic text are left out. The numbers `1.0` and `.5`, which Mermaid does not read, are coordinates too.
One under 0 or over 1 is an error of the kind `syntax`.

Not drawn: the styles of points (`radius`, `color`, `stroke-color`, `stroke-width`), direct ones and those of a
`classDef`; they are not checked either. The `quadrantChart` part of the `config` is ignored: the sizes, and the places of
the axes (`xAxisPosition`, `yAxisPosition`). Mermaid has no other styling in quadrant charts. Here a line that starts with
`class`, `style`, `linkStyle`, `click`, `link` or `links` is ignored unless it is a point (`style guide: [0.1, 0.2]`), and
so are a class (`:::name`) and an icon (`::icon(...)`) at the end of a statement. No syntax of Mermaid's quadrant charts is
an error of the kind `unsupported`.

### Treemap

```text
                         Budget
┌─ Operations ──────────────────────┐┌─ Marketing ─────┐
│┌─────────────────────────────────┐││┌───────────────┐│
││                                 ││││               ││
││                                 ││││               ││
││                                 ││││               ││
││                                 ││││               ││
││                                 ││││               ││
││                                 ││││               ││
││                                 ││││               ││
││            Salaries             ││││               ││
││             700000              ││││  Advertising  ││
││                                 ││││    400000     ││
││                                 ││││               ││
││                                 ││││               ││
││                                 ││││               ││
││                                 ││││               ││
││                                 ││││               ││
││                                 ││││               ││
│└─────────────────────────────────┘│││               ││
│┌─────────────────────┐┌──────────┐│││               ││
││                     ││          ││││               ││
││                     ││          │││└───────────────┘│
││      Equipment      ││ Supplies │││┌────────────┐┌─┐│
││       200000        ││  100000  ││││   Events   ││ ││
││                     ││          ││││   100000   ││1││
││                     ││          ││││            ││ ││
│└─────────────────────┘└──────────┘││└────────────┘└─┘│
└───────────────────────────────────┘└─────────────────┘

1  Gifts: 5000
```

The map takes the whole [`opts.width`](../README.md#width), and is half as high as it is wide in cells, so that it looks
square in a terminal. With many boxes it is higher: at least
one and a half times as high as the smallest boxes need, so that those of large values can be larger. A section is a frame with its name on it, and
its sections and leaves fill it. A leaf is a box with its name and, below it or after it, its value. As in Mermaid, a
map may have several sections or leaves at the top level.

The cells of a leaf, those of its border included, are in proportion to its value among all leaves of the map. As sizes are
whole cells and the frames take some, this is not exact: in Mermaid's own examples it is within 15% in 80 columns, and small
boxes are further off. No box is smaller than one line of text needs, so the leaves with the smallest values may be larger
than their part. The boxes are kept near to squares, and are in the order of their values: the largest one at the top left.

A name wraps at its spaces, and is cut with `…` when it still does not fit. A leaf without room for its value and three
cells of its name, or for all of a shorter one, has a number instead, and its name and value are in a list below the map. So
does a section, with its name.

Values are shown as they are written, `1,000` with its comma. A leaf with the value 0 is left out, and so is a section
without any other value in it. A map with nothing left, which is empty in Mermaid, is an error of the kind `syntax`. So is a
negative value, and one that Mermaid cuts short without an error: `1_000`, which it reads as 1, and `1.2.3`. A value too
large for a number (from about 1.8 * 10^308 on) is an error of the kind `too_large`.

As in Mermaid, a row is in the nearest section above it that is indented less, and one that is indented under a leaf is beside
that leaf. A tab counts as one space. Several rows may be on one line. White space at the end of a line does not indent the
row below, unlike in Mermaid.

The last `title` of the diagram is drawn above it, rather than the one of the front matter. In a markdown string
(``"`**text**`"``) the marks of bold and italic text are left out; in other texts they are drawn as written.

Not drawn: the colors, and the styles of a `classDef`. The `treemap` part of the `config` is ignored: `valueFormat`,
`showValues`, the sizes and the paddings. Mermaid has no styling but `classDef` and `:::name` in treemaps. Here lines that
start with `class`, `style`, `linkStyle`, `click`, `link` or `links` are ignored too, and so are icons (`::icon(...)`) at the
end of a row. No syntax of Mermaid's treemaps is an error of the kind `unsupported`.

### XY chart

```text
 Boxes sold
 80 ┐                                              ▓▓▓▓▓
    │                                              ▓▓▓▓▓
 70 ┤                                              ▓▓▓▓▓
    │                            ▃▃▃▃▃             ▓▓▓▓▓
 60 ┤                            █████      ╭─────●▓▓▓▓▓
    │                            █████      │      ▓▓▓▓▓
 50 ┤                            █████▓▓▓▓▓ │      ▓▓▓▓▓
    │                          ╭─────●──────╯ ▂▂▂▂▂▓▓▓▓▓
 40 ┤               ▁▁▁▁▁      │ █████▓▓▓▓▓   █████▓▓▓▓▓
    │               █████      │ █████▓▓▓▓▓   █████▓▓▓▓▓
 30 ┤             ╭─────●▅▅▅▅▅─╯ █████▓▓▓▓▓   █████▓▓▓▓▓
    │             │ █████▓▓▓▓▓   █████▓▓▓▓▓   █████▓▓▓▓▓
 20 ┤  █████      │ █████▓▓▓▓▓   █████▓▓▓▓▓   █████▓▓▓▓▓
    │  ████●▃▃▃▃▃─╯ █████▓▓▓▓▓   █████▓▓▓▓▓   █████▓▓▓▓▓
 10 ┤  █████▓▓▓▓▓   █████▓▓▓▓▓   █████▓▓▓▓▓   █████▓▓▓▓▓
    │  █████▓▓▓▓▓   █████▓▓▓▓▓   █████▓▓▓▓▓   █████▓▓▓▓▓
  0 ┴──────┬────────────┬────────────┬────────────┬──────
         spring       summer       autumn       winter
 █ apples   ▓ pears   ● planned
```

The categories are side by side, each with its bars, and the values go up. The drawing fits in
[`opts.width`](../README.md#width), and has 16 rows between the axes, or as many as `opts.limits.xychart.height`. A bar
is exact to an eighth of a row. The label of a category is one line, cut with `…` when it is wider than its columns.

`xychart horizontal` has the categories below each other, and bars that grow to the right, exact to an eighth of a cell.
A label is cut there to a third of the width, but a number of the x axis is not.

Several bars of a category are side by side, with the fills `█ ▓ ▒ ░`. The points of the lines are `● ◆ ■ ▲`, each on
the row where a bar of its value would end. The fifth one starts again with the first fill or point, and the end of a
bar that is only a part of a cell has the same block in every fill. A line goes over the bars, but behind the cells
where they end, so that their length can be read; a point is drawn over them. Where lines are on the same cells, the
last one shows. The legend has the series with a name, as in Mermaid. When there are several bars, or several lines,
those without a name are in it too, as `bar 1` or `line 2`.

A range of the y axis is honored: a value outside it is drawn at its edge. Without a range it goes from the smallest
value to the largest one, and with bars it has 0 in it, as otherwise the smallest bar would have no length, as in
Mermaid. A range from a larger number to a smaller one turns the axis around. When all values are the same, or both ends
of the range, the axis goes from half of that number to one and a half of it, or from 0 to 1. When 0 is in a range that
goes below it, bars start at 0, and those below it go the other way. Unicode has fewer blocks for these: they are exact
to about a third of a cell. In any other range bars start at its first number, and one whose value is not beyond that
has no length.

As in Mermaid, values without a category are left out. Without categories, the x axis has a range, or goes from 1 to the
number of values of the first series, and each line goes over all of it. Bars beside a series with another number of
values are then `unsupported`. Categories with the same name are drawn beside each other, where Mermaid draws them over
each other, and an `x-axis` holds for the series before it too.

A number beyond 10^300 is an error of the kind `too_large`.

Text without quotes is, as in Mermaid, words of ASCII letters, digits and the signs `+ = * # _ . & -`, which no keyword
such as `line` or `title` may be among; any other text needs double quotes. After `x-axis` and `y-axis`, a digit starts
a range. Unlike in Mermaid, a list in brackets may be on several lines.

The last `title` of the diagram is drawn above it, rather than the one of the front matter. The titles of the axes are
above the axis on the left and below the other one.

Not drawn, an error of the kind `unsupported`: labels of points (`line [5 "peak"]`). On bars they are ignored, as in
Mermaid. The `config` is ignored: `chartOrientation`, the values on the bars (`showDataLabel`), what of the axes, the
titles and the legend is shown, the sizes, and the colors. Mermaid has no styling in XY charts. Here `classDef`,
`class`, `style`, `linkStyle`, `click`, `link` and `links` are ignored, and so are a class (`:::name`) and an icon
(`::icon(...)`) after a statement.

### Wardley

```text
                            Tea Shop
▲ Visibility
┌──────────────────────────────────────────────────────────────┐
│                                                              │
│    Standardising power              ┌■ Business              │
│    allows Kettles to                │                        │
│    evolve faster                    │                        │
│                                     │                        │
│                                     ● Cup of Tea             │
│                                                │             │
│                                                │             │
│                                                │             │
│                                                ● Hot Water   │
│                                                │             │
│                                                │             │
│                                                │             │
│                      ● Kettle (inertia)────────┘             │
│           ┌─ Kettle (inertia) ──────────────┐                │
│           │                                 │                │
│           │ ● Stove     ● Electric  ● Smart │                │
│           │                  │              │                │
│           └──────────────────│──────────────┘                │
│                              │                               │
│                              │                               │
│                              Power (buy) ●┄┄┄┄┄┄┄┄┄┄►        │
│                                                              │
│                                                              │
└────────────────┬──────────────┬─────────────┬────────────────┘
     Genesis       Custom Built     Product       Commodity
                                                     Evolution ►
```

The map takes the whole width, and has three rows for each eight cells of it. A component is a `●` and an anchor a `■` on the
cell of its coordinates: the visibility goes up and the evolution to the right. The rows of a pipeline are its own, so what is
below one moves down, but the order of the components stays: one that is more visible is never below another, and one that
is more evolved never at its left. As in Mermaid, a coordinate over 1 is a percentage: `50.0` is `0.5`. Whole numbers are
read too.

A name is beside its component, at the right or at the left, with its decorators after it: `Power (buy, inertia)`. A name that
would overlap something is a number instead, and is in a list below the map with the coordinates, rounded to two
decimals. Components on one cell share a number. The number is beside the mark, or above or below it; where components are so
close that it has no room, the list has the mark (`●`) in its place, and the coordinates tell which one it is.

A link is a line that turns at right angles and goes around the components and their names. It ends at the mark of a
component or at its name. Lines cross, and never join: one that is interrupted goes straight on after the crossing. As in
Mermaid, a link has an arrowhead only when it is a flow (`+>`, `+<`, `+<>`), and `-.->` is a dotted line. The label of a link
is on its line, or, when it has no room there, in the list, as `A -> B: label`, with the arrow of its kind. A link is in the list too when there is no
way left for its line, or when one of its ends shares its cell with another component. A `%%` after a space starts a
comment in the label after a `;`.

`evolve` is a dotted arrow to the place where the component will be. One that has no room, or that is shorter than a cell,
is in the list. An arrow to a place next to another component ends up to two cells before it, as it is no link to
that one, or is in the list. A `pipeline` is a box under its component, with the component's name on its side and its own
components in it.

A note is as near to its place as there is room, or in the list, with a letter that is on the map (`[a]`), or as `note` when not even that has room. An annotation is its
number on the map (`[1]`), if there is room, with its text in the list, wherever `annotations [x, y]` puts that in Mermaid. The names of the
stages are below the map, and replaced by those of an `evolution` statement. When each has a boundary (`Genesis@0.2`), the
stages are as wide as these say. One with less than three cells has its name in the list.

As in Mermaid, a name without quotes is words of ASCII letters, digits and the signs `_ & ( ) -`; any other needs quotes.
Unlike there, it may start with a keyword (`notebook`). A link or an `evolve` that names no component, and a link from a
component to itself, draw nothing, and a link written twice alike is drawn once. A component of a pipeline is moved by its whole name, `evolve Kettle_Smart 0.8`.

A trend (`A -.- (0.5, 0.6)`) is an error of the kind `syntax`, as in Mermaid 13.

Not drawn, an error of the kind `unsupported`: `accelerator` and `deaccelerator`, and a block of YAML (`---`) in the
diagram. `size` and the offset of a label (`label [x, y]`) are ignored, and so is the `config`. Mermaid has no styling in
wardley maps. Here `classDef`, `class`, `style`, `linkStyle`, `click`, `link` and `links` are ignored unless the line is a link
between components, and so are a class (`:::name`) and an icon (`::icon(...)`) after a name or a statement.

### Pie

```text
 Key elements in Product X
 Calcium    ██████████████████    39.8%  42.96
 Potassium  █████████████████████ 46.3%  50.05
 Magnesium  ████▎                  9.3%  10.01
 Iron       ██▏                    4.6%      5
```

A row for each slice, in the order of the source: its label, a bar, its percentage and, with `showData`, its value. The
drawing is as wide as [`opts.width`](../README.md#width). The bar of the largest slice takes all the room that the texts
leave, and the others are in proportion to it, exact to an eighth of a cell; the smallest slice still has the thinnest block
(`▏`). A label is one line, where a `<br>` is a space, and one that is wider than a third of the drawing is cut with `…`.

Percentages have at most one decimal and values at most two, without zeros at their end; what would be rounded to 0 is
shown as `<0.1%` or `<0.01`, and a value from 10^15 on with an exponent. The percentages may not add up to exactly 100.

A value must be more than 0, as Mermaid's documentation says. 0 is an error of the kind `syntax`, like a negative value,
though Mermaid 13 itself takes it and draws no slice. So is a chart without slices, which is empty in Mermaid. A value too
large for a number (from about 1.8 * 10^308 on), which Mermaid leaves out, is an error of the kind `too_large`. As in Mermaid,
a label that is there again keeps its first value.

The last `title` of the diagram is drawn above it, rather than the one of the front matter. In a markdown string
(``"`**text**`"``) the marks of bold and italic text are left out; in other texts they are drawn as written.

Not drawn: the circle and the hole of a donut (`donutHole`), the colors, and a highlighted slice (`highlightSlice`). The
rest of the `pie` part of the `config`, `textPosition` and `legendPosition`, is ignored too. Mermaid has no styling in pie
charts. Here `classDef`, `class`, `style`, `linkStyle`, `click`, `link` and `links` are ignored, and so are a class
(`:::name`) and an icon (`::icon(...)`) at the end of a line.

A block between two lines `---` below the keyword, which Mermaid skips, is an error of the kind `unsupported`.

### Radar

```text
 Grades            █ Alice   ▓ Bob
 Math     █████████████████▉    85
          ▓▓▓▓▓▓▓▓▓▓▓▓▓▋        65
 Science  ██████████████████▉   90
          ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▊      75
```

A group of bars for each axis, in the order of the source, with a bar and its value for every curve. The drawing is as wide
as [`opts.width`](../README.md#width). The label of an axis wraps at a third of it, and may take more rows than there are
curves.

All bars are on one scale, exact to an eighth of a cell. It goes from `min`, or 0, to `max`, or the largest value of all
curves, and a bar that ends there takes all the room that the texts leave. A value at `min` or below it has no bar, and one
above `max` has the longest one; the numbers show the values themselves. When `max` is not more than `min`, there are no
bars. Values have at most two decimals; one that would be rounded to 0 is shown as `<0.01`, and one from 10^15 on with an
exponent.

The bars of an axis are in the order of the curves, with the fills `█ ▓ ▒ ░`; the fifth curve starts again with the first
one. The legend has the curves in the same order, so that those with the same fill can be told apart. It is beside the title
when both fit in a row, and below it otherwise. A chart with one curve has none. `showLegend false` is ignored, as
the drawing could not be read without it.

As in Mermaid, the values of a curve are in the order of the axes (`{85, 90}`) or name them (`{science: 90, math: 85}`). Of
several values for an axis the first one counts, and one for an axis that is not there is left out. A curve with another
number of values than there are axes, which Mermaid leaves out of its chart, is an error of the kind `syntax`, as is one
without a value for an axis. So is a chart without axes or curves. Names are ASCII letters, digits, `_` and `-`. They may not
be a keyword, nor start with a digit or with `circle`, `polygon`, `true`, `false` or `title`. Values have no sign and no
exponent. One too large for a number (from about 1.8 * 10^308 on) is an error of the kind `too_large`.

The last `title` of the diagram is drawn above it, rather than the one of the front matter.

Not drawn: the axes around a point and the shapes of the curves, the rings (`graticule`, `ticks`), and the colors. The
`config` is ignored. Mermaid has no styling in radar charts. Here `classDef`, `class`, `style`, `linkStyle`, `click`, `link`
and `links` are ignored, and so are a class (`:::name`) and an icon (`::icon(...)`) after an axis, a curve or an option.

A block between two lines `---` below the keyword, which Mermaid skips, is an error of the kind `unsupported`.

### Venn

```text
 Team overlap
 ┌ Frontend ───────────────────┐
 │ React, Design Systems       │
 ├ Backend (12) ───────────────┤
 │ API                         │
 ├ Frontend ∩ Backend: Shared ─┤
 │ OpenAPI                     │
 └─────────────────────────────┘
```

A list of the regions in one frame: the sets, then the unions, each in the order of the source. The title of a set is its
label, or its id when it has none. That of a union is the titles of its sets with `∩` between them, and its label after a `:`.
A size (`:12`) follows in brackets, without a `+` and zeros before it; without one, nothing is shown. The texts of a region are below its title,
with commas between them. Titles and texts wrap to [`opts.width`](../README.md#width), a title on the rows below the line it
starts on. The frame is as wide as they need.

As in Mermaid, a text on an indented line right below a set or a union belongs to that region (`text a1["React"]`), and any other
one names its sets (`text A,B ab["Shared"]`). When these are no set or union of the diagram, the text has a region of its own
at the end; Mermaid draws it only in an overlap that a union of more sets implies. A set or a union that is there several times, which Mermaid draws
several times, is one region, with the last label and the last size.

A union of sets that are not declared above it is an error of the kind `syntax`, and so are a union of one set and a diagram
without sets. Ids are ASCII letters, digits, `_` and `-`, or any text in double quotes, and in upper and lower case they are
different ones. A bare id may not start with a digit or a `-`, nor be a keyword, alone or with a `-`
after it (`text-editor`). As in Mermaid, a title ends at a `;` or a `#`,
and `title` alone on its line takes the next line. The last `title` of the diagram is drawn above it, rather than the one of
the front matter.

Not drawn: the circles, how large they are and how they overlap, the overlaps that the source does not name, and the colors.
`style` is ignored, and so is the `config`. As another statement may follow a `style` on its line, a value with a keyword in it
needs quotes, in Mermaid too (`font-family:"Open Text Sans"`). Mermaid has no other styling in Venn diagrams. Here `classDef`, `class`,
`linkStyle`, `click`, `link` and `links` are ignored too, and so are a class (`:::name`) and an icon (`::icon(...)`) after an
id, a label or a size.

### Sankey

```text
 Coal ──► Electricity  █████████████████████ 127.9
      ──► Industry     █████                  30.1
 Gas  ──► Electricity  ████████▍              51.0
 ─────────────────────────────────────────────────
 Totals          in    out
 Coal           0.0  158.0
 Electricity  178.9    0.0
 Industry      30.1    0.0
 Gas            0.0   51.0
```

The flows by source, in the order of the first flow of each, with a bar and the value for every one. Below them is a table of
the nodes, in the order in which they are first named, with the sums of what flows in and out of them. The drawing is as wide
as [`opts.width`](../README.md#width).

All bars are on one scale, exact to an eighth of a cell, and the one of the largest flow takes all the room that the texts
leave. A flow of 0 has none. A quarter of what the arrows and the numbers leave is kept for the bars. Names that do not fit in
the rest are cut with `…`, so two of them may look the same in a narrow drawing; the table has more room for them.

All numbers have as many decimals as the value that has the most, but not more than three, so that the totals are the sums of
the values above. One that would be rounded to 0 is shown as `<0.001`, and one from 10^15 on with an exponent.

As in Mermaid, the body is CSV with the three columns source, target and value. A name with a comma, a quote or a line break
is in double quotes, with `""` for a quote. Empty lines are skipped, and a flow that is there twice is drawn twice. Unlike in
Mermaid, a name may have any characters, not only those of ASCII, there may be white space around quotes, and flows may go
around in a circle. The value must be a number as a whole, such as `12.5` or `1.5e3`, where Mermaid leaves out what follows
one and so reads `"1,000"` as 1. A negative one, which Mermaid draws as 0, is an error of the kind `syntax`, like a missing
one. A value or a total too large for a number (from about 1.8 * 10^308 on) is an error of the kind `too_large`.

A blank name is shown as `""`.

A comment is a line that starts with `%%`, or follows a value. In a name `%%` is text, but as in
Mermaid, a line of it that starts with `%%` is a comment.

The title of the front matter is drawn above the flows. Mermaid does not show it.

Not drawn: the bands between the nodes, and the colors. The `config` is ignored: `linkColor`, `nodeAlignment`, `nodeColors`,
the sizes, `prefix` and `suffix`, and `showValues`, as the values are always shown. Mermaid has no styling in sankey diagrams.
Here `classDef`, `class`, `style`, `linkStyle`, `click`, `link` and `links` are ignored, unless the line is a flow, and so
are a class (`:::name`) and an icon (`::icon(...)`) after a name or a value. A `class` statement with several nodes needs a
`classDef` of its class.

A block between two lines `---` below the keyword, which Mermaid skips, is an error of the kind `unsupported`.
