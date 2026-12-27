-- Diagrams with their expected drawings, in plain Lua: read by tests/test_diagrams.lua, which draws them in
-- Neovim, and by tests/diagrams_portable.lua, which draws them on any Lua. One set of expectations for both.
--
-- The drawings are made with the default measure (lua/mermaid_text/measure.lua), and are the same with
-- Neovim's. A text the two measure differently does not belong here: see tests/measure_samples.lua.
--
-- The examples are those of Mermaid's documentation (https://mermaid.js.org/syntax/flowchart.html,
-- https://mermaid.js.org/syntax/sequenceDiagram.html, https://mermaid.js.org/syntax/stateDiagram.html,
-- https://mermaid.js.org/syntax/requirementDiagram.html,
-- https://mermaid.js.org/syntax/classDiagram.html, https://mermaid.js.org/syntax/entityRelationshipDiagram.html,
-- https://mermaid.js.org/syntax/swimlanes.html, https://mermaid.js.org/syntax/c4.html,
-- https://mermaid.js.org/syntax/usecase.html, https://mermaid.js.org/syntax/agentflow.html,
-- https://mermaid.js.org/syntax/architecture.html, https://mermaid.js.org/syntax/block.html,
-- https://mermaid.js.org/syntax/treeView.html, https://mermaid.js.org/syntax/mindmap.html,
-- https://mermaid.js.org/syntax/kanban.html, https://mermaid.js.org/syntax/gitgraph.html,
-- https://mermaid.js.org/syntax/ishikawa.html, https://mermaid.js.org/syntax/timeline.html,
-- https://mermaid.js.org/syntax/userJourney.html, https://mermaid.js.org/syntax/packet.html,
-- https://mermaid.js.org/syntax/cynefin.html, https://mermaid.js.org/syntax/json.html,
-- https://mermaid.js.org/syntax/eventmodeling.html, https://mermaid.js.org/syntax/railroad.html,
-- https://mermaid.js.org/syntax/zenuml.html, https://mermaid.js.org/syntax/pie.html,
-- https://mermaid.js.org/syntax/gantt.html, https://mermaid.js.org/syntax/xyChart.html,
-- https://mermaid.js.org/syntax/radar.html, https://mermaid.js.org/syntax/wardley.html and
-- https://mermaid.js.org/syntax/venn.html, MIT) that use only syntax this package draws. They are copied as they are on the page, numbered in the page's order, without the indentation of the
-- page's code block. The other diagrams are our own.

---@class mermaid_text.test.DiagramSample
---@field name string
---@field docs? { type: string, example: integer } the example of a documentation page it is, for tests/test_docs.lua
---@field width? integer the `opts.width` it is drawn with
---@field source string
---@field drawing string the rows expected, joined by "\n"

---@type mermaid_text.test.DiagramSample[]
local samples = {
  {
    name = "flowchart example 1",
    docs = { type = "flowchart", example = 1 },
    source = [[
flowchart LR
    draft[Write a draft] --> review{Approved?}
    review -->|Yes| publish[Publish]
    review -->|No| revise[Revise]
]],
    drawing = [[
                                            ┌─────────┐
                                  ┌─ Yes ──►│ Publish │
┌───────────────┐   ╱───────────╲ │         └─────────┘
│ Write a draft ├──►< Approved? >─┤
└───────────────┘   ╲───────────╱ │         ┌────────┐
                                  └─ No ───►│ Revise │
                                            └────────┘
]],
  },
  {
    name = "flowchart example 2",
    docs = { type = "flowchart", example = 2 },
    source = [[
flowchart LR
    id
]],
    drawing = [[
┌────┐
│ id │
└────┘
]],
  },
  {
    name = "flowchart example 3",
    docs = { type = "flowchart", example = 3 },
    source = [[
flowchart LR
    A[Draft] --> B[Publish]
]],
    drawing = [[
┌───────┐   ┌─────────┐
│ Draft ├──►│ Publish │
└───────┘   └─────────┘
]],
  },
  {
    name = "flowchart example 4",
    docs = { type = "flowchart", example = 4 },
    source = [[
flowchart LR
    id["This ❤ Unicode"]
]],
    drawing = [[
┌────────────────┐
│ This ❤ Unicode │
└────────────────┘
]],
  },
  {
    name = "flowchart example 6",
    docs = { type = "flowchart", example = 6 },
    source = [[
flowchart TD
    Start --> Stop
]],
    drawing = [[
┌───────┐
│ Start │
└───┬───┘
    │
    ▼
 ┌──────┐
 │ Stop │
 └──────┘
]],
  },
  {
    name = "flowchart example 7",
    docs = { type = "flowchart", example = 7 },
    source = [[
flowchart LR
    Start --> Stop
]],
    drawing = [[
┌───────┐   ┌──────┐
│ Start ├──►│ Stop │
└───────┘   └──────┘
]],
  },
  {
    name = "flowchart example 8",
    docs = { type = "flowchart", example = 8 },
    source = [[
flowchart LR
    A[Hard edge] -->|Link text| B(Round edge)
    B --> C{Decision}
    C -->|One| D[Result one]
    C -->|Two| E[Result two]
]],
    drawing = [[
                                                                      ┌────────────┐
                                                            ┌─ One ──►│ Result one │
┌───────────┐                 ╭────────────╮   ╱──────────╲ │         └────────────┘
│ Hard edge ├─── Link text ──►│ Round edge ├──►< Decision >─┤
└───────────┘                 ╰────────────╯   ╲──────────╱ │         ┌────────────┐
                                                            └─ Two ──►│ Result two │
                                                                      └────────────┘
]],
  },
  {
    name = "flowchart example 9",
    docs = { type = "flowchart", example = 9 },
    source = [[
flowchart LR
    id1(This is the text in the box)
]],
    drawing = [[
╭─────────────────────────────╮
│ This is the text in the box │
╰─────────────────────────────╯
]],
  },
  {
    name = "flowchart example 10",
    docs = { type = "flowchart", example = 10 },
    source = [[
flowchart LR
    id1([This is the text in the box])
]],
    drawing = [[
╭─────────────────────────────╮
( This is the text in the box )
╰─────────────────────────────╯
]],
  },
  {
    name = "flowchart example 11",
    docs = { type = "flowchart", example = 11 },
    source = [=[
flowchart LR
    id1[[This is the text in the box]]
]=],
    drawing = [[
┌┬─────────────────────────────┬┐
││ This is the text in the box ││
└┴─────────────────────────────┴┘
]],
  },
  {
    name = "flowchart example 12",
    docs = { type = "flowchart", example = 12 },
    source = [[
flowchart LR
    id1[(Database)]
]],
    drawing = [[
╭──────────╮
├──────────┤
│ Database │
╰──────────╯
]],
  },
  {
    name = "flowchart example 13",
    docs = { type = "flowchart", example = 13 },
    source = [[
flowchart LR
    id1((This is the text in the circle))
]],
    drawing = [[
 ╭──────────────────────────────╮
( This is the text in the circle )
 ╰──────────────────────────────╯
]],
  },
  {
    name = "flowchart example 15",
    docs = { type = "flowchart", example = 15 },
    source = [[
flowchart LR
    id1{This is the text in the box}
]],
    drawing = [[
╱─────────────────────────────╲
< This is the text in the box >
╲─────────────────────────────╱
]],
  },
  {
    name = "flowchart example 16",
    docs = { type = "flowchart", example = 16 },
    source = [[
flowchart LR
    id1{{This is the text in the box}}
]],
    drawing = [[
 ╱───────────────────────────╲
< This is the text in the box >
 ╲───────────────────────────╱
]],
  },
  {
    name = "flowchart example 72",
    docs = { type = "flowchart", example = 72 },
    source = [[
flowchart LR
    A-->B
]],
    drawing = [[
┌───┐   ┌───┐
│ A ├──►│ B │
└───┘   └───┘
]],
  },
  {
    name = "flowchart example 73",
    docs = { type = "flowchart", example = 73 },
    source = [[
flowchart LR
    A --- B
]],
    drawing = [[
┌───┐   ┌───┐
│ A ├───┤ B │
└───┘   └───┘
]],
  },
  {
    name = "flowchart example 74",
    docs = { type = "flowchart", example = 74 },
    source = [[
flowchart LR
    A-- This is the text! ---B
]],
    drawing = [[
┌───┐                         ┌───┐
│ A ├─── This is the text! ───┤ B │
└───┘                         └───┘
]],
  },
  {
    name = "flowchart example 75",
    docs = { type = "flowchart", example = 75 },
    source = [[
flowchart LR
    A---|This is the text|B
]],
    drawing = [[
┌───┐                        ┌───┐
│ A ├─── This is the text ───┤ B │
└───┘                        └───┘
]],
  },
  {
    name = "flowchart example 76",
    docs = { type = "flowchart", example = 76 },
    source = [[
flowchart LR
    A-->|text|B
]],
    drawing = [[
┌───┐            ┌───┐
│ A ├─── text ──►│ B │
└───┘            └───┘
]],
  },
  {
    name = "flowchart example 77",
    docs = { type = "flowchart", example = 77 },
    source = [[
flowchart LR
    A-- text -->B
]],
    drawing = [[
┌───┐            ┌───┐
│ A ├─── text ──►│ B │
└───┘            └───┘
]],
  },
  {
    name = "flowchart example 78",
    docs = { type = "flowchart", example = 78 },
    source = [[
flowchart LR
   A-.->B;
]],
    drawing = [[
┌───┐   ┌───┐
│ A ├┄┄►│ B │
└───┘   └───┘
]],
  },
  {
    name = "flowchart example 79",
    docs = { type = "flowchart", example = 79 },
    source = [[
flowchart LR
   A-. text .-> B
]],
    drawing = [[
┌───┐            ┌───┐
│ A ├┄┄┄ text ┄┄►│ B │
└───┘            └───┘
]],
  },
  {
    name = "flowchart example 80",
    docs = { type = "flowchart", example = 80 },
    source = [[
flowchart LR
   A ==> B
]],
    drawing = [[
┌───┐   ┌───┐
│ A ├━━►│ B │
└───┘   └───┘
]],
  },
  {
    name = "flowchart example 81",
    docs = { type = "flowchart", example = 81 },
    source = [[
flowchart LR
   A == text ==> B
]],
    drawing = [[
┌───┐            ┌───┐
│ A ├━━━ text ━━►│ B │
└───┘            └───┘
]],
  },
  {
    name = "flowchart example 83",
    docs = { type = "flowchart", example = 83 },
    source = [[
flowchart LR
   A -- text --> B -- text2 --> C
]],
    drawing = [[
┌───┐            ┌───┐             ┌───┐
│ A ├─── text ──►│ B ├─── text2 ──►│ C │
└───┘            └───┘             └───┘
]],
  },
  {
    name = "flowchart example 84",
    docs = { type = "flowchart", example = 84 },
    source = [[
flowchart LR
   a --> b & c--> d
]],
    drawing = [[
        ┌───┐
      ┌►│ b ├─┐
┌───┐ │ └───┘ │ ┌───┐
│ a ├─┤       ├►│ d │
└───┘ │ ┌───┐ │ └───┘
      └►│ c ├─┘
        └───┘
]],
  },
  {
    name = "flowchart example 85",
    docs = { type = "flowchart", example = 85 },
    source = [[
flowchart TB
    A & B--> C & D
]],
    drawing = [[
┌───┐   ┌───┐
│ A │   │ B │
└─┬─┘   └─┬─┘
  ├───────┤
  ▼       ▼
┌───┐   ┌───┐
│ C │   │ D │
└───┘   └───┘
]],
  },
  {
    name = "flowchart example 86",
    docs = { type = "flowchart", example = 86 },
    source = [[
flowchart TB
    A --> C
    A --> D
    B --> C
    B --> D
]],
    drawing = [[
┌───┐   ┌───┐
│ A │   │ B │
└─┬─┘   └─┬─┘
  ├───────┤
  ▼       ▼
┌───┐   ┌───┐
│ C │   │ D │
└───┘   └───┘
]],
  },
  {
    name = "flowchart example 93",
    docs = { type = "flowchart", example = 93 },
    source = [[
flowchart LR
    A --o B
]],
    drawing = [[
┌───┐   ┌───┐
│ A ├──○│ B │
└───┘   └───┘
]],
  },
  {
    name = "flowchart example 94",
    docs = { type = "flowchart", example = 94 },
    source = [[
flowchart LR
    A --x B
]],
    drawing = [[
┌───┐   ┌───┐
│ A ├──×│ B │
└───┘   └───┘
]],
  },
  {
    name = "flowchart example 95",
    docs = { type = "flowchart", example = 95 },
    source = [[
flowchart LR
    A o--o B
    B <--> C
    C x--x D
]],
    drawing = [[
┌───┐   ┌───┐   ┌───┐   ┌───┐
│ A │○─○│ B │◄─►│ C │×─×│ D │
└───┘   └───┘   └───┘   └───┘
]],
  },
  {
    name = "flowchart example 96",
    docs = { type = "flowchart", example = 96 },
    source = [[
flowchart TD
    A[Start] --> B{Is it?}
    B -->|Yes| C[OK]
    C --> D[Rethink]
    D --> B
    B ---->|No| E[End]
]],
    drawing = [[
       ┌───────┐
       │ Start │
       └───┬───┘
           │
           ▼
       ╱────────╲
       < Is it? >
       ╲───┬────╱
           │ ▲
     ┌─────┴─│───┐
     │     ┌─┘   │
     │     │     │
    Yes    │     No
     │     │     │
     ▼     │     │
   ┌────┐  │     │
   │ OK │  │     │
   └─┬──┘  │     │
     │     │     │
     │ ┌───┘     │
     ▼ │         ▼
┌──────┴──┐   ┌─────┐
│ Rethink │   │ End │
└─────────┘   └─────┘
]],
  },
  {
    name = "flowchart example 97",
    docs = { type = "flowchart", example = 97 },
    source = [[
flowchart TD
    A[Start] --> B{Is it?}
    B -- Yes --> C[OK]
    C --> D[Rethink]
    D --> B
    B -- No ----> E[End]
]],
    drawing = [[
       ┌───────┐
       │ Start │
       └───┬───┘
           │
           ▼
       ╱────────╲
       < Is it? >
       ╲───┬────╱
           │ ▲
     ┌─────┴─│───┐
     │     ┌─┘   │
     │     │     │
    Yes    │     No
     │     │     │
     ▼     │     │
   ┌────┐  │     │
   │ OK │  │     │
   └─┬──┘  │     │
     │     │     │
     │ ┌───┘     │
     ▼ │         ▼
┌──────┴──┐   ┌─────┐
│ Rethink │   │ End │
└─────────┘   └─────┘
]],
  },
  {
    name = "flowchart example 98",
    docs = { type = "flowchart", example = 98 },
    source = [[
flowchart LR
    id1["This is the (text) in the box"]
]],
    drawing = [[
┌───────────────────────────────┐
│ This is the (text) in the box │
└───────────────────────────────┘
]],
  },
  {
    name = "flowchart example 99",
    docs = { type = "flowchart", example = 99 },
    source = [[
flowchart LR
    A["A double quote:#quot;"] --> B["A dec char:#9829;"]
]],
    drawing = [[
┌──────────────────┐   ┌──────────────┐
│ A double quote:" ├──►│ A dec char:♥ │
└──────────────────┘   └──────────────┘
]],
  },
  {
    name = "flowchart example 100",
    docs = { type = "flowchart", example = 100 },
    source = [[
flowchart TB
    c1-->a2
    subgraph one
    a1-->a2
    end
    subgraph two
    b1-->b2
    end
    subgraph three
    c1-->c2
    end
]],
    drawing = [[
┌─ one ─────┐   ┌─ three ─┐   ┌─ two ──┐
│           │   │         │   │        │
│ ┌────┐    │   │ ┌────┐  │   │ ┌────┐ │
│ │ a1 │    │   │ │ c1 │  │   │ │ b1 │ │
│ └─┬──┘    │   │ └─┬──┘  │   │ └─┬──┘ │
│   └──┐ ┌──────────┤     │   │   │    │
│      ▼ ▼  │   │   ▼     │   │   ▼    │
│    ┌────┐ │   │ ┌────┐  │   │ ┌────┐ │
│    │ a2 │ │   │ │ c2 │  │   │ │ b2 │ │
│    └────┘ │   │ └────┘  │   │ └────┘ │
│           │   │         │   │        │
└───────────┘   └─────────┘   └────────┘
]],
  },
  {
    name = "flowchart example 101",
    docs = { type = "flowchart", example = 101 },
    source = [[
flowchart TB
    c1-->a2
    subgraph ide1 [one]
    a1-->a2
    end
]],
    drawing = [[
         ┌─ one ──┐
         │        │
┌────┐   │ ┌────┐ │
│ c1 │   │ │ a1 │ │
└─┬──┘   │ └─┬──┘ │
  └──────────┤    │
         │   ▼    │
         │ ┌────┐ │
         │ │ a2 │ │
         │ └────┘ │
         │        │
         └────────┘
]],
  },
  {
    name = "flowchart example 102",
    docs = { type = "flowchart", example = 102 },
    source = [[
flowchart TB
    c1-->a2
    subgraph one
    a1-->a2
    end
    subgraph two
    b1-->b2
    end
    subgraph three
    c1-->c2
    end
    one --> two
    three --> two
    two --> c2
]],
    drawing = [[
┌─ one ─────┐   ┌─ three ─┐
│           │   │         │
│ ┌────┐    │   │ ┌────┐  │
│ │ a1 │    │   │ │ c1 │  │
│ └─┬──┘    │   │ └─┬──┘  │
│   └──┐ ┌──────────┤     │
│      ▼ ▼  │   │   ▼     │
│    ┌────┐ │   │ ┌────┐  │
│    │ a2 │ │   │ │ c2 │  │
│    └────┘ │   │ └────┘  │
│           │   │     ▲   │
└──────┬────┘   └───┬─│───┘
       │            │ │
       └─────┬──────┘ │
             ▼        │
         ┌────────────┴─ two ─┐
         │                    │
         │ ┌────┐             │
         │ │ b1 │             │
         │ └─┬──┘             │
         │   │                │
         │   ▼                │
         │ ┌────┐             │
         │ │ b2 │             │
         │ └────┘             │
         │                    │
         └────────────────────┘
]],
  },
  {
    name = "flowchart example 107",
    docs = { type = "flowchart", example = 107 },
    source = [[
flowchart LR
    A-->B
    B-->C
    C-->D
    click A callback "Tooltip for a callback"
    click B "https://www.github.com" "This is a tooltip for a link"
    click C call callback() "Tooltip for a callback"
    click D href "https://www.github.com" "This is a tooltip for a link"
]],
    drawing = [[
┌───┐   ┌───┐   ┌───┐   ┌───┐
│ A ├──►│ B ├──►│ C ├──►│ D │
└───┘   └───┘   └───┘   └───┘
]],
  },
  {
    name = "flowchart example 108",
    docs = { type = "flowchart", example = 108 },
    source = [[
flowchart LR
    A-->B
    B-->C
    C-->D
    D-->E
    click A "https://www.github.com" _blank
    click B "https://www.github.com" "Open this in a new tab" _blank
    click C href "https://www.github.com" _blank
    click D href "https://www.github.com" "Open this in a new tab" _blank
]],
    drawing = [[
┌───┐   ┌───┐   ┌───┐   ┌───┐   ┌───┐
│ A ├──►│ B ├──►│ C ├──►│ D ├──►│ E │
└───┘   └───┘   └───┘   └───┘   └───┘
]],
  },
  {
    name = "flowchart example 109",
    docs = { type = "flowchart", example = 109 },
    source = [[
flowchart LR
%% this is a comment A -- text --> B{node}
   A -- text --> B -- text2 --> C
]],
    drawing = [[
┌───┐            ┌───┐             ┌───┐
│ A ├─── text ──►│ B ├─── text2 ──►│ C │
└───┘            └───┘             └───┘
]],
  },
  {
    name = "flowchart example 111",
    docs = { type = "flowchart", example = 111 },
    source = [[
flowchart LR
    id1(Start)-->id2(Stop)
    style id1 fill:#f9f,stroke:#333,stroke-width:4px
    style id2 fill:#bbf,stroke:#f66,stroke-width:2px,color:#fff,stroke-dasharray: 5 5
]],
    drawing = [[
╭───────╮   ╭──────╮
│ Start ├──►│ Stop │
╰───────╯   ╰──────╯
]],
  },
  {
    name = "flowchart example 112",
    docs = { type = "flowchart", example = 112 },
    source = [[
flowchart LR
    A:::someclass --> B
    classDef someclass fill:#f96
]],
    drawing = [[
┌───┐   ┌───┐
│ A ├──►│ B │
└───┘   └───┘
]],
  },
  {
    name = "flowchart example 113",
    docs = { type = "flowchart", example = 113 },
    source = [[
flowchart LR
    A:::foo & B:::bar --> C:::foobar
    classDef foo stroke:#f00
    classDef bar stroke:#0f0
    classDef foobar stroke:#00f
]],
    drawing = [[
┌───┐
│ A ├─┐
└───┘ │ ┌───┐
      ├►│ C │
┌───┐ │ └───┘
│ B ├─┘
└───┘
]],
  },
  {
    name = "flowchart example 114",
    docs = { type = "flowchart", example = 114 },
    source = [[
flowchart LR
    A:::myStyle --> B
    classDef myStyle fill:#ff0000,stroke:#ffff00,stroke-width:4px
]],
    drawing = [[
┌───┐   ┌───┐
│ A ├──►│ B │
└───┘   └───┘
]],
  },
  {
    name = "flowchart example 115",
    docs = { type = "flowchart", example = 115 },
    source = [[
flowchart TD
    B["fa:fa-twitter for peace"]
    B-->C[fa:fa-ban forbidden]
    B-->D(fa:fa-spinner)
    B-->E(A fa:fa-camera-retro perhaps?)
]],
    drawing = [[
                     ┌─────────────────────────┐
                     │ fa:fa-twitter for peace │
                     └────────────┬────────────┘
           ┌──────────────────────┼───────────────────────────┐
           ▼                      ▼                           ▼
┌─────────────────────┐   ╭───────────────╮   ╭───────────────────────────────╮
│ fa:fa-ban forbidden │   │ fa:fa-spinner │   │ A fa:fa-camera-retro perhaps? │
└─────────────────────┘   ╰───────────────╯   ╰───────────────────────────────╯
]],
  },
  {
    name = "flowchart example 116",
    docs = { type = "flowchart", example = 116 },
    source = [[
flowchart TD
    B["fa:fa-twitter for peace"]
    B-->C["fab:fa-truck-bold a custom icon"]
]],
    drawing = [[
    ┌─────────────────────────┐
    │ fa:fa-twitter for peace │
    └────────────┬────────────┘
                 │
                 ▼
┌─────────────────────────────────┐
│ fab:fa-truck-bold a custom icon │
└─────────────────────────────────┘
]],
  },
  {
    name = "flowchart with a title in front matter",
    source = [[
---
title: Node
---
flowchart LR
    id
]],
    drawing = [[
 Node
┌────┐
│ id │
└────┘
]],
  },
  {
    name = "flowchart of icons with comments after them",
    source = [[
flowchart TD
    B[fa:fa-twitter] %% standard icon
    B-->E(fak:fa-custom-icon-name) %% custom icon
]],
    drawing = [[
     ┌───────────────┐
     │ fa:fa-twitter │
     └───────┬───────┘
             │
             ▼
╭─────────────────────────╮
│ fak:fa-custom-icon-name │
╰─────────────────────────╯
]],
  },
  {
    name = "a flowchart with dashes and dots in its ids, and a subgraph id of several words",
    source = [[
flowchart LR
    subgraph order flow[Orders]
        my-node-->a.b
    end
    a.b-.->x-1/2[Done]
    style my-node fill:#fff
]],
    drawing = [[
┌─ Orders ──────────────┐
│                       │
│ ┌─────────┐   ┌─────┐ │   ┌──────┐
│ │ my-node ├──►│ a.b ├┄┄┄┄►│ Done │
│ └─────────┘   └─────┘ │   └──────┘
│                       │
└───────────────────────┘
]],
  },
  {
    name = "sequence example 1",
    docs = { type = "sequence", example = 1 },
    source = [[
sequenceDiagram
    Alice->>John: Hello John, how are you?
    John-->>Alice: Great!
    Alice-)John: See you later!
]],
    drawing = [[
┌───────┐                   ┌──────┐
│ Alice │                   │ John │
└───┬───┘                   └──┬───┘
    │                          │
    │ Hello John, how are you? │
    │─────────────────────────►│
    │          Great!          │
    │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│
    │      See you later!      │
    │─────────────────────────>│
    │                          │
]],
  },
  {
    name = "sequence example 2",
    docs = { type = "sequence", example = 2 },
    source = [[
sequenceDiagram
    participant Alice
    participant Bob
    Bob->>Alice: Hi Alice
    Alice->>Bob: Hi Bob
]],
    drawing = [[
┌───────┐   ┌─────┐
│ Alice │   │ Bob │
└───┬───┘   └──┬──┘
    │          │
    │ Hi Alice │
    │◄─────────│
    │  Hi Bob  │
    │─────────►│
    │          │
]],
  },
  {
    name = "sequence example 3",
    docs = { type = "sequence", example = 3 },
    source = [[
sequenceDiagram
    actor Alice
    actor Bob
    Alice->>Bob: Hi Bob
    Bob->>Alice: Hi Alice
]],
    drawing = [[
╭───────╮   ╭─────╮
│ Alice │   │ Bob │
╰───┬───╯   ╰──┬──╯
    │          │
    │  Hi Bob  │
    │─────────►│
    │ Hi Alice │
    │◄─────────│
    │          │
]],
  },
  {
    name = "sequence example 10",
    docs = { type = "sequence", example = 10 },
    source = [[
sequenceDiagram
    participant A as Alice
    participant J as John
    A->>J: Hello John, how are you?
    J->>A: Great!
]],
    drawing = [[
┌───────┐                   ┌──────┐
│ Alice │                   │ John │
└───┬───┘                   └──┬───┘
    │                          │
    │ Hello John, how are you? │
    │─────────────────────────►│
    │          Great!          │
    │◄─────────────────────────│
    │                          │
]],
  },
  {
    name = "sequence example 17",
    docs = { type = "sequence", example = 17 },
    source = [[
sequenceDiagram
    Alice->>John: Hello John, how are you?
    activate John
    John-->>Alice: Great!
    deactivate John
]],
    drawing = [[
┌───────┐                   ┌──────┐
│ Alice │                   │ John │
└───┬───┘                   └──┬───┘
    │                          │
    │ Hello John, how are you? │
    │─────────────────────────►┃
    │          Great!          ┃
    │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┃
    │                          │
]],
  },
  {
    name = "sequence example 18",
    docs = { type = "sequence", example = 18 },
    source = [[
sequenceDiagram
    Alice->>+John: Hello John, how are you?
    John-->>-Alice: Great!
]],
    drawing = [[
┌───────┐                   ┌──────┐
│ Alice │                   │ John │
└───┬───┘                   └──┬───┘
    │                          │
    │ Hello John, how are you? │
    │─────────────────────────►┃
    │          Great!          ┃
    │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┃
    │                          │
]],
  },
  {
    name = "sequence example 19",
    docs = { type = "sequence", example = 19 },
    source = [[
sequenceDiagram
    Alice->>+John: Hello John, how are you?
    Alice->>+John: John, can you hear me?
    John-->>-Alice: Hi Alice, I can hear you!
    John-->>-Alice: I feel great!
]],
    drawing = [[
┌───────┐                    ┌──────┐
│ Alice │                    │ John │
└───┬───┘                    └──┬───┘
    │                           │
    │ Hello John, how are you?  │
    │──────────────────────────►┃
    │  John, can you hear me?   ┃
    │──────────────────────────►┃
    │ Hi Alice, I can hear you! ┃
    │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┃
    │       I feel great!       ┃
    │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┃
    │                           │
]],
  },
  {
    name = "sequence example 20",
    docs = { type = "sequence", example = 20 },
    source = [[
sequenceDiagram
    participant John
    Note right of John: Text in note
]],
    drawing = [[
┌──────┐
│ John │
└──┬───┘
   │
   │ ┌──────────────┐
   │ │ Text in note │
   │ └──────────────┘
   │
]],
  },
  {
    name = "sequence example 21",
    docs = { type = "sequence", example = 21 },
    source = [[
sequenceDiagram
    Alice->John: Hello John, how are you?
    Note over Alice,John: A typical interaction
]],
    drawing = [[
┌───────┐                   ┌──────┐
│ Alice │                   │ John │
└───┬───┘                   └──┬───┘
    │                          │
    │ Hello John, how are you? │
    │──────────────────────────│
    │                          │
  ┌─┴──────────────────────────┴─┐
  │    A typical interaction     │
  └─┬──────────────────────────┬─┘
    │                          │
]],
  },
  {
    name = "sequence example 22",
    docs = { type = "sequence", example = 22 },
    source = [[
sequenceDiagram
    Alice->John: Hello John,<br/>how are you?
    Note over Alice,John: A typical interaction<br/>But now in two lines
]],
    drawing = [[
┌───────┐            ┌──────┐
│ Alice │            │ John │
└───┬───┘            └──┬───┘
    │                   │
    │    Hello John,    │
    │   how are you?    │
    │───────────────────│
    │                   │
  ┌─┴───────────────────┴─┐
  │ A typical interaction │
  │ But now in two lines  │
  └─┬───────────────────┬─┘
    │                   │
]],
  },
  {
    name = "sequence example 23",
    docs = { type = "sequence", example = 23 },
    source = [[
sequenceDiagram
    participant Alice as Alice<br/>Johnson
    Alice->John: Hello John,<br/>how are you?
    Note over Alice,John: A typical interaction<br/>But now in two lines
]],
    drawing = [[
┌─────────┐           ┌──────┐
│  Alice  │           │ John │
│ Johnson │           │      │
└────┬────┘           └──┬───┘
     │                   │
     │    Hello John,    │
     │   how are you?    │
     │───────────────────│
     │                   │
   ┌─┴───────────────────┴─┐
   │ A typical interaction │
   │ But now in two lines  │
   └─┬───────────────────┬─┘
     │                   │
]],
  },
  {
    name = "sequence example 24",
    docs = { type = "sequence", example = 24 },
    source = [[
sequenceDiagram
    Alice->John: Hello John, how are you?
    loop Every minute
        John-->Alice: Great!
    end
]],
    drawing = [[
┌───────┐                   ┌──────┐
│ Alice │                   │ John │
└───┬───┘                   └──┬───┘
    │                          │
    │ Hello John, how are you? │
    │──────────────────────────│
    │                          │
  ┌─ loop [Every minute] ────────┐
  │ │          Great!          │ │
  │ │┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│ │
  └──────────────────────────────┘
    │                          │
]],
  },
  {
    name = "sequence example 25",
    docs = { type = "sequence", example = 25 },
    source = [[
sequenceDiagram
    Alice->>Bob: Hello Bob, how are you?
    alt is sick
        Bob->>Alice: Not so good :(
    else is well
        Bob->>Alice: Feeling fresh like a daisy
    end
    opt Extra response
        Bob->>Alice: Thanks for asking
    end
]],
    drawing = [[
┌───────┐                     ┌─────┐
│ Alice │                     │ Bob │
└───┬───┘                     └──┬──┘
    │                            │
    │  Hello Bob, how are you?   │
    │───────────────────────────►│
    │                            │
  ┌─ alt [is sick] ────────────────┐
  │ │       Not so good :(       │ │
  │ │◄───────────────────────────│ │
  ├┄ else [is well] ┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┤
  │ │ Feeling fresh like a daisy │ │
  │ │◄───────────────────────────│ │
  └────────────────────────────────┘
    │                            │
  ┌─ opt [Extra response] ─────────┐
  │ │     Thanks for asking      │ │
  │ │◄───────────────────────────│ │
  └────────────────────────────────┘
    │                            │
]],
  },
  {
    name = "sequence example 26",
    docs = { type = "sequence", example = 26 },
    source = [[
sequenceDiagram
    par Alice to Bob
        Alice->>Bob: Hello guys!
    and Alice to John
        Alice->>John: Hello guys!
    end
    Bob-->>Alice: Hi Alice!
    John-->>Alice: Hi Alice!
]],
    drawing = [[
┌───────┐      ┌─────┐  ┌──────┐
│ Alice │      │ Bob │  │ John │
└───┬───┘      └──┬──┘  └──┬───┘
    │             │        │
  ┌─ par [Alice to Bob] ─────┐
  │ │ Hello guys! │        │ │
  │ │────────────►│        │ │
  ├┄ and [Alice to John] ┄┄┄┄┤
  │ │ Hello guys! │        │ │
  │ │─────────────────────►│ │
  └──────────────────────────┘
    │  Hi Alice!  │        │
    │◄┄┄┄┄┄┄┄┄┄┄┄┄│        │
    │            Hi Alice! │
    │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│
    │             │        │
]],
  },
  {
    name = "sequence example 27",
    docs = { type = "sequence", example = 27 },
    source = [[
sequenceDiagram
    par Alice to Bob
        Alice->>Bob: Go help John
    and Alice to John
        Alice->>John: I want this done today
        par John to Charlie
            John->>Charlie: Can we do this today?
        and John to Diana
            John->>Diana: Can you help us today?
        end
    end
]],
    drawing = [[
┌───────┐       ┌─────┐   ┌──────┐               ┌─────────┐  ┌───────┐
│ Alice │       │ Bob │   │ John │               │ Charlie │  │ Diana │
└───┬───┘       └──┬──┘   └──┬───┘               └────┬────┘  └───┬───┘
    │              │         │                        │           │
  ┌─ par [Alice to Bob] ──────────────────────────────────────────────┐
  │ │ Go help John │         │                        │           │   │
  │ │─────────────►│         │                        │           │   │
  ├┄ and [Alice to John] ┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┤
  │ │ I want this done today │                        │           │   │
  │ │───────────────────────►│                        │           │   │
  │ │              │         │                        │           │   │
  │ │              │       ┌─ par [John to Charlie] ────────────────┐ │
  │ │              │       │ │ Can we do this today?  │           │ │ │
  │ │              │       │ │───────────────────────►│           │ │ │
  │ │              │       ├┄ and [John to Diana] ┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┤ │
  │ │              │       │ │ Can you help us today? │           │ │ │
  │ │              │       │ │───────────────────────────────────►│ │ │
  │ │              │       └────────────────────────────────────────┘ │
  └───────────────────────────────────────────────────────────────────┘
    │              │         │                        │           │
]],
  },
  {
    name = "sequence example 28",
    docs = { type = "sequence", example = 28 },
    source = [[
sequenceDiagram
    critical Establish a connection to the DB
        Service-->DB: connect
    option Network timeout
        Service-->Service: Log error
    option Credentials rejected
        Service-->Service: Log different error
    end
]],
    drawing = [[
┌─────────┐              ┌────┐
│ Service │              │ DB │
└────┬────┘              └─┬──┘
     │                     │
   ┌─ critical [Establish a connection to the DB] ─┐
   │ │       connect       │                       │
   │ │┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│                       │
   ├┄ option [Network timeout] ┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┤
   │ │ Log error           │                       │
   │ │┄┄┄┐                 │                       │
   │ │┄┄┄┘                 │                       │
   ├┄ option [Credentials rejected] ┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┤
   │ │ Log different error │                       │
   │ │┄┄┄┐                 │                       │
   │ │┄┄┄┘                 │                       │
   └───────────────────────────────────────────────┘
     │                     │
]],
  },
  {
    name = "sequence example 29",
    docs = { type = "sequence", example = 29 },
    source = [[
sequenceDiagram
    critical Establish a connection to the DB
        Service-->DB: connect
    end
]],
    drawing = [[
┌─────────┐  ┌────┐
│ Service │  │ DB │
└────┬────┘  └─┬──┘
     │         │
   ┌─ critical [Establish a connection to the DB] ─┐
   │ │ connect │                                   │
   │ │┄┄┄┄┄┄┄┄┄│                                   │
   └───────────────────────────────────────────────┘
     │         │
]],
  },
  {
    name = "sequence example 30",
    docs = { type = "sequence", example = 30 },
    source = [[
sequenceDiagram
    Consumer-->API: Book something
    API-->BookingService: Start booking process
    break when the booking process fails
        API-->Consumer: show failure
    end
    API-->BillingService: Start billing process
]],
    drawing = [[
┌──────────┐       ┌─────┐            ┌────────────────┐  ┌────────────────┐
│ Consumer │       │ API │            │ BookingService │  │ BillingService │
└────┬─────┘       └──┬──┘            └───────┬────────┘  └───────┬────────┘
     │                │                       │                   │
     │ Book something │                       │                   │
     │┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│                       │                   │
     │                │ Start booking process │                   │
     │                │┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│                   │
     │                │                       │                   │
   ┌─ break [when the booking process fails] ───┐                 │
   │ │  show failure  │                       │ │                 │
   │ │┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│                       │ │                 │
   └────────────────────────────────────────────┘                 │
     │                │ Start billing process │                   │
     │                │┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│
     │                │                       │                   │
]],
  },
  {
    name = "sequence example 32",
    docs = { type = "sequence", example = 32 },
    source = [[
sequenceDiagram
    Alice->>John: Hello John, how are you?
    %% this is a comment
    John-->>Alice: Great!
]],
    drawing = [[
┌───────┐                   ┌──────┐
│ Alice │                   │ John │
└───┬───┘                   └──┬───┘
    │                          │
    │ Hello John, how are you? │
    │─────────────────────────►│
    │          Great!          │
    │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│
    │                          │
]],
  },
  {
    name = "sequence example 33",
    docs = { type = "sequence", example = 33 },
    source = [[
sequenceDiagram
    A->>B: I #9829; you!
    B->>A: I #9829; you #infin; times more!
]],
    drawing = [[
┌───┐                         ┌───┐
│ A │                         │ B │
└─┬─┘                         └─┬─┘
  │                             │
  │          I ♥ you!           │
  │────────────────────────────►│
  │ I ♥ you #infin; times more! │
  │◄────────────────────────────│
  │                             │
]],
  },
  {
    name = "sequence example 34",
    docs = { type = "sequence", example = 34 },
    source = [[
sequenceDiagram
    autonumber
    Alice->>John: Hello John, how are you?
    loop HealthCheck
        John->>John: Fight against hypochondria
    end
    Note right of John: Rational thoughts!
    John-->>Alice: Great!
    John->>Bob: How about you?
    Bob-->>John: Jolly good!
]],
    drawing = [[
┌───────┐                      ┌──────┐                        ┌─────┐
│ Alice │                      │ John │                        │ Bob │
└───┬───┘                      └──┬───┘                        └──┬──┘
    │                             │                               │
    │ 1. Hello John, how are you? │                               │
    │────────────────────────────►│                               │
    │                             │                               │
    │                           ┌─ loop [HealthCheck] ──────────────┐
    │                           │ │ 2. Fight against hypochondria │ │
    │                           │ │───┐                           │ │
    │                           │ │◄──┘                           │ │
    │                           └───────────────────────────────────┘
    │                             │                               │
    │                             │ ┌────────────────────┐        │
    │                             │ │ Rational thoughts! │        │
    │                             │ └────────────────────┘        │
    │          3. Great!          │                               │
    │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│                               │
    │                             │       4. How about you?       │
    │                             │──────────────────────────────►│
    │                             │        5. Jolly good!         │
    │                             │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│
    │                             │                               │
]],
  },
  {
    name = "sequence example 35",
    docs = { type = "sequence", example = 35 },
    source = [[
sequenceDiagram
    participant Alice
    participant John
    link Alice: Dashboard @ https://dashboard.contoso.com/alice
    link Alice: Wiki @ https://wiki.contoso.com/alice
    link John: Dashboard @ https://dashboard.contoso.com/john
    link John: Wiki @ https://wiki.contoso.com/john
    Alice->>John: Hello John, how are you?
    John-->>Alice: Great!
    Alice-)John: See you later!
]],
    drawing = [[
┌───────┐                   ┌──────┐
│ Alice │                   │ John │
└───┬───┘                   └──┬───┘
    │                          │
    │ Hello John, how are you? │
    │─────────────────────────►│
    │          Great!          │
    │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│
    │      See you later!      │
    │─────────────────────────>│
    │                          │
]],
  },
  {
    name = "sequence example 36",
    docs = { type = "sequence", example = 36 },
    source = [[
sequenceDiagram
    participant Alice
    participant John
    links Alice: {"Dashboard": "https://dashboard.contoso.com/alice", "Wiki": "https://wiki.contoso.com/alice"}
    links John: {"Dashboard": "https://dashboard.contoso.com/john", "Wiki": "https://wiki.contoso.com/john"}
    Alice->>John: Hello John, how are you?
    John-->>Alice: Great!
    Alice-)John: See you later!
]],
    drawing = [[
┌───────┐                   ┌──────┐
│ Alice │                   │ John │
└───┬───┘                   └──┬───┘
    │                          │
    │ Hello John, how are you? │
    │─────────────────────────►│
    │          Great!          │
    │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│
    │      See you later!      │
    │─────────────────────────>│
    │                          │
]],
  },
  {
    name = "flowchart of CJK labels",
    source = [[
flowchart TD
    A[下書きを書く] --> B{承認？}
    B -->|はい| C[公開]
    B -->|いいえ| D[修正]
    D --> B
]],
    drawing = [[
┌──────────────┐
│ 下書きを書く │
└──────┬───────┘
       │
       ▼
   ╱────────╲
   < 承認？ >
   ╲───┬────╱
       │ ▲
       │ └─────────┐
   ┌───┴────┐      │
   │        │      │
  はい    いいえ   │
   │        │      │
   │        └─┐ ┌──┘
   ▼          ▼ │
┌──────┐   ┌────┴─┐
│ 公開 │   │ 修正 │
└──────┘   └──────┘
]],
  },
  {
    name = "flowchart of CJK labels, left to right",
    source = [[
flowchart LR
    A([시작]) --> B[(数据库)] -- 查询 --> C((結果))
]],
    drawing = [[
           ╭────────╮
╭──────╮   ├────────┤             ╭────╮
( 시작 )──►│ 数据库 ├─── 查询 ──►( 結果 )
╰──────╯   │        │             ╰────╯
           ╰────────╯
]],
  },
  {
    name = "flowchart of emoji labels",
    source = [[
flowchart LR
    A[Build 🔨] -->|✅ ok| B[Ship 🚀]
    A -->|❌ failed| C[👩‍💻 Fix it 👍🏽]
]],
    drawing = [[
                               ┌─────────┐
             ┌─── ✅ ok ──────►│ Ship 🚀 │
┌──────────┐ │                 └─────────┘
│ Build 🔨 ├─┤
└──────────┘ │               ┌──────────────┐
             └─ ❌ failed ──►│ 👩‍💻 Fix it 👍🏽 │
                             └──────────────┘
]],
  },
  {
    name = "flowchart of a subgraph with a CJK and emoji title",
    source = [[
flowchart TB
    subgraph team [開発 🧑‍🚀 チーム]
    a[设计] --> b[Ship 🚀]
    end
    b --> c[🇯🇵 日本]
]],
    drawing = [[
┌─ 開発 🧑‍🚀 チーム ─┐
│                  │
│   ┌──────┐       │
│   │ 设计 │       │
│   └──┬───┘       │
│      │           │
│      ▼           │
│ ┌─────────┐      │
│ │ Ship 🚀 │      │
│ └────┬────┘      │
│      │           │
└──────│───────────┘
       │
       ▼
  ┌─────────┐
  │ 🇯🇵 日本 │
  └─────────┘
]],
  },
  {
    name = "flowchart from right to left",
    source = [[
flowchart RL
    A[Écrire] -.-> B(Überprüfen) ==> C{{Готово}}
]],
    drawing = [[
 ╱──────╲    ╭────────────╮   ┌────────┐
< Готово >◄━━┤ Überprüfen │◄┄┄┤ Écrire │
 ╲──────╱    ╰────────────╯   └────────┘
]],
  },
  {
    name = "flowchart from bottom to top",
    source = [[
flowchart BT
    A --> B & C
    B & C --> D
    D -->|again<br>and again| A
]],
    drawing = [[
   ┌─────┐
   │  D  │
   └────┬┘
      ▲ │
      │ └───────────┐
  ┌───┴───┐         │
  │       │         │
┌─┴─┐   ┌─┴─┐       │
│ B │   │ C │     again
└───┘   └───┘   and again
  ▲       ▲         │
  └───┬───┘         │
      │ ┌───────────┘
      │ ▼
   ┌──┴──┐
   │  A  │
   └─────┘
]],
  },
  {
    name = "sequence diagram of CJK labels",
    source = [[
sequenceDiagram
    participant A as 客户
    actor B as サーバー
    A->>+B: 注文する
    Note right of B: 在庫を確認
    B-->>-A: 確認しました
]],
    drawing = [[
┌──────┐     ╭──────────╮
│ 客户 │     │ サーバー │
└──┬───┘     ╰────┬─────╯
   │              │
   │   注文する   │
   │─────────────►┃
   │              ┃
   │              ┃ ┌────────────┐
   │              ┃ │ 在庫を確認 │
   │              ┃ └────────────┘
   │ 確認しました ┃
   │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┃
   │              │
]],
  },
  {
    name = "sequence diagram of emoji labels",
    source = [[
sequenceDiagram
    participant U as 👩‍💻 Dev
    participant S as Server 🖥️
    U->>S: Deploy 🚀
    loop Every minute ⏰
        S->>S: Check ❤️
    end
    S--xU: 🔥 Failed
    Note over U,S: 🇺🇦 done 👍🏽
]],
    drawing = [[
┌────────┐  ┌───────────┐
│ 👩‍💻 Dev │  │ Server 🖥️ │
└───┬────┘  └─────┬─────┘
    │             │
    │  Deploy 🚀  │
    │────────────►│
    │             │
    │           ┌─ loop [Every minute ⏰] ─┐
    │           │ │ Check ❤️               │
    │           │ │───┐                    │
    │           │ │◄──┘                    │
    │           └──────────────────────────┘
    │  🔥 Failed  │
    │×┄┄┄┄┄┄┄┄┄┄┄┄│
    │             │
  ┌─┴─────────────┴─┐
  │   🇺🇦 done 👍🏽    │
  └─┬─────────────┬─┘
    │             │
]],
  },
  {
    name = "self-loops, one in a subgraph, top-down",
    source = [[
flowchart TD
  subgraph S
    A -->|again| A
  end
  A --> B --> B
]],
    drawing = [[
┌─ S ─────────┐
│             │
│ ┌───┐       │
│ │   ├───┐   │
│ │ A │ again │
│ │   │◄──┘   │
│ └─┬─┘       │
│   │         │
└───│─────────┘
    │
    ▼
  ┌───┐
  │   ├──┐
  │ B │  │
  │   │◄─┘
  └───┘
]],
  },
  {
    name = "three links between two nodes, top-down",
    source = [[
flowchart TD
  A -->|one| B
  A -.->|two| B
  B ==>|three| A
]],
    drawing = [[
      ┌─────┐
      │  A  │
      └┬─┬──┘
       │ ┆ ▲
  ┌────┘ ┆ ┗━━━━━┓
  │      ┆       ┃
 one    two    three
  │      ┆       ┃
  └────┐ ┆ ┏━━━━━┛
       ▼ ▼ ┃
      ┌────┴┐
      │  B  │
      └─────┘
]],
  },
  {
    name = "self-loops, one in a subgraph, bottom-up",
    source = [[
flowchart BT
  subgraph S
    A -->|again| A
  end
  A --> B --> B
]],
    drawing = [[
  ┌───┐
  │   │◄─┐
  │ B │  │
  │   ├──┘
  └───┘
    ▲
    │
┌───│─ S ─────┐
│   │         │
│ ┌─┴─┐       │
│ │   │◄──┐   │
│ │ A │ again │
│ │   ├───┘   │
│ └───┘       │
│             │
└─────────────┘
]],
  },
  {
    name = "three links between two nodes, bottom-up",
    source = [[
flowchart BT
  A -->|one| B
  A -.->|two| B
  B ==>|three| A
]],
    drawing = [[
      ┌─────┐
      │  B  │
      └────┬┘
       ▲ ▲ ┃
  ┌────┘ ┆ ┗━━━━━┓
  │      ┆       ┃
 one    two    three
  │      ┆       ┃
  └────┐ ┆ ┏━━━━━┛
       │ ┆ ▼
      ┌┴─┴──┐
      │  A  │
      └─────┘
]],
  },
  {
    name = "self-loops, one in a subgraph, left to right",
    source = [[
flowchart LR
  subgraph S
    A -->|again| A
  end
  A --> B --> B
]],
    drawing = [[
┌─ S ─────────┐
│             │
│ ┌─────────┐ │   ┌───┐
│ │    A    ├────►│ B │
│ └┬────────┘ │   └┬──┘
│  │       ▲  │    │ ▲
│  └ again ┘  │    └─┘
│             │
└─────────────┘
]],
  },
  {
    name = "three links between two nodes, left to right",
    source = [[
flowchart LR
  A -->|one| B
  A -.->|two| B
  B ==>|three| A
]],
    drawing = [[
┌───┐ ┌── one ──┐ ┌───┐
│   ├─┘         └►│   │
│ A ├┄┄┄┄ two ┄┄┄►│ B │
│   │◄┓         ┏━┤   │
└───┘ ┗━ three ━┛ └───┘
]],
  },
  {
    name = "self-loops, one in a subgraph, right to left",
    source = [[
flowchart RL
  subgraph S
    A -->|again| A
  end
  A --> B --> B
]],
    drawing = [[
        ┌─ S ─────────┐
        │             │
┌───┐   │ ┌─────────┐ │
│ B │◄────┤    A    │ │
└──┬┘   │ └────────┬┘ │
 ▲ │    │  ▲       │  │
 └─┘    │  └ again ┘  │
        │             │
        └─────────────┘
]],
  },
  {
    name = "three links between two nodes, right to left",
    source = [[
flowchart RL
  A -->|one| B
  A -.->|two| B
  B ==>|three| A
]],
    drawing = [[
┌───┐ ┌── one ──┐ ┌───┐
│   │◄┘         └─┤   │
│ B │◄┄┄┄ two ┄┄┄┄┤ A │
│   ├━┓         ┏►│   │
└───┘ ┗━ three ━┛ └───┘
]],
  },
  {
    name = "flowchart with front matter, a directive, comments and accessibility texts",
    source = [[
%% before the front matter
---
config:
  title: not this one
  theme: dark
title: "The way of a \"draft\"" # a comment
---
%%{init: {
  "flowchart": { "curve": "linear" }
}}%%
flowchart-beta LR %% the header
    accTitle: Publishing
    accDescr {
        A draft --> a page,
        when it is approved
    }
    A[100%% done] --> B["a %% b"] %% to the page
    %% B --> C
]],
    drawing = [[
   The way of a "draft"
┌────────────┐   ┌────────┐
│ 100%% done ├──►│ a %% b │
└────────────┘   └────────┘
]],
  },
  {
    name = "sequence diagram with front matter, a directive, comments and accessibility texts",
    source = [[
---
title: A long title for so small a drawing 日本
---
%%{init: { "theme": "dark" }}%%
sequenceDiagram-beta %% the header
    accTitle: Greeting
    accDescr {
        Alice->>Bob: not a message
    }
    participant A %% the client
    A->>B: Hi %% a greeting
]],
    drawing = [[
A long title for so small a drawing 日本
              ┌───┐  ┌───┐
              │ A │  │ B │
              └─┬─┘  └─┬─┘
                │      │
                │  Hi  │
                │─────►│
                │      │
]],
  },
  {
    name = "requirement example 1",
    docs = { type = "requirement", example = 1 },
    source = [[
requirementDiagram

requirement test_req {
id: 1
text: the test text.
risk: high
verifymethod: test
}

element test_entity {
type: simulation
}

test_entity - satisfies -> test_req
]],
    drawing = [[
  ┌──────────────────┐
  │    «element»     │
  │   test_entity    │
  ├──────────────────┤
  │ Type: simulation │
  └────────┬─────────┘
           │
           │
       satisfies
           │
           ▼
┌──────────────────────┐
│    «requirement»     │
│       test_req       │
├──────────────────────┤
│ ID: 1                │
│ Text: the test text. │
│ Risk: High           │
│ Verification: Test   │
└──────────────────────┘
]],
  },
  {
    name = "requirement example 2",
    docs = { type = "requirement", example = 2 },
    source = [[
requirementDiagram

requirement "__test_req__" {
    id: 1
    text: "*italicized text* **bold text**"
    risk: high
    verifymethod: test
}
]],
    drawing = [[
┌───────────────────────────────────────┐
│             «requirement»             │
│             __test_req__              │
├───────────────────────────────────────┤
│ ID: 1                                 │
│ Text: *italicized text* **bold text** │
│ Risk: High                            │
│ Verification: Test                    │
└───────────────────────────────────────┘
]],
  },
  {
    name = "requirement example 3",
    docs = { type = "requirement", example = 3 },
    source = [[
requirementDiagram

requirement test_req {
id: 1
text: the test text.
risk: high
verifymethod: test
}

functionalRequirement test_req2 {
id: 1.1
text: the second test text.
risk: low
verifymethod: inspection
}

performanceRequirement test_req3 {
id: 1.2
text: the third test text.
risk: medium
verifymethod: demonstration
}

interfaceRequirement test_req4 {
id: 1.2.1
text: the fourth test text.
risk: medium
verifymethod: analysis
}

physicalRequirement test_req5 {
id: 1.2.2
text: the fifth test text.
risk: medium
verifymethod: analysis
}

designConstraint test_req6 {
id: 1.2.3
text: the sixth test text.
risk: medium
verifymethod: analysis
}

element test_entity {
type: simulation
}

element test_entity2 {
type: word doc
docRef: reqs/test_entity
}

element test_entity3 {
type: "test suite"
docRef: github.com/all_the_tests
}


test_entity - satisfies -> test_req2
test_req - traces -> test_req2
test_req - contains -> test_req3
test_req3 - contains -> test_req4
test_req4 - derives -> test_req5
test_req5 - refines -> test_req6
test_entity3 - verifies -> test_req5
test_req <- copies - test_entity2
]],
    drawing = [[
                          ┌───────────────────────────┐
                          │         «element»         │
                          │       test_entity2        │
                          ├───────────────────────────┤
                          │ Type: word doc            │
                          │ Doc Ref: reqs/test_entity │
                          └─────────────┬─────────────┘
                                        │
                                        │
                                      copies
                                        │
                                        ▼
                             ┌──────────────────────┐
                             │    «requirement»     │                             ┌──────────────────┐
                             │       test_req       │                             │    «element»     │
                             ├──────────────────────┤                             │   test_entity    │
                             │ ID: 1                │                             ├──────────────────┤
                             │ Text: the test text. │                             │ Type: simulation │
                             │ Risk: High           │                             └────────┬─────────┘
                             │ Verification: Test   │                                      │
                             └──────────┬───────────┘                                      │
   ┌────────────────────────────────────┴─────────────────────────────────────┐            │
   │                                                                          │            │
 traces                                                                    contains    satisfies
   └──────────────────────────────────────────┬───────────────────────────────│────────────┘
                                              │                               └─┐
                                              ▼                                 ▼
                               ┌─────────────────────────────┐   ┌─────────────────────────────┐
                               │   «functionalRequirement»   │   │  «performanceRequirement»   │
                               │          test_req2          │   │          test_req3          │
                               ├─────────────────────────────┤   ├─────────────────────────────┤
                               │ ID: 1.1                     │   │ ID: 1.2                     │
                               │ Text: the second test text. │   │ Text: the third test text.  │
                               │ Risk: Low                   │   │ Risk: Medium                │
                               │ Verification: Inspection    │   │ Verification: Demonstration │
                               └─────────────────────────────┘   └──────────────┬──────────────┘
                                                                                │
                                                                                │
                                                                             contains
                                                                                │
                                                                                ▼
                                                                 ┌─────────────────────────────┐
                                                                 │   «interfaceRequirement»    │              ┌───────────────────────────────────┐
                                                                 │          test_req4          │              │             «element»             │
                                                                 ├─────────────────────────────┤              │           test_entity3            │
                                                                 │ ID: 1.2.1                   │              ├───────────────────────────────────┤
                                                                 │ Text: the fourth test text. │              │ Type: test suite                  │
                                                                 │ Risk: Medium                │              │ Doc Ref: github.com/all_the_tests │
                                                                 │ Verification: Analysis      │              └─────────────────┬─────────────────┘
                                                                 └──────────────┬──────────────┘                                │
                                                                                │                                               │
                                                                                │                                               │
                                                                             derives                                         verifies
                                                                                └───────────────────────┬───────────────────────┘
                                                                                                        ▼
                                                                                          ┌────────────────────────────┐
                                                                                          │   «physicalRequirement»    │
                                                                                          │         test_req5          │
                                                                                          ├────────────────────────────┤
                                                                                          │ ID: 1.2.2                  │
                                                                                          │ Text: the fifth test text. │
                                                                                          │ Risk: Medium               │
                                                                                          │ Verification: Analysis     │
                                                                                          └─────────────┬──────────────┘
                                                                                                        │
                                                                                                        │
                                                                                                     refines
                                                                                                        │
                                                                                                        ▼
                                                                                          ┌────────────────────────────┐
                                                                                          │     «designConstraint»     │
                                                                                          │         test_req6          │
                                                                                          ├────────────────────────────┤
                                                                                          │ ID: 1.2.3                  │
                                                                                          │ Text: the sixth test text. │
                                                                                          │ Risk: Medium               │
                                                                                          │ Verification: Analysis     │
                                                                                          └────────────────────────────┘
]],
  },
  {
    name = "requirement example 4",
    docs = { type = "requirement", example = 4 },
    source = [[
requirementDiagram

direction LR

requirement test_req {
    id: 1
    text: the test text.
    risk: high
    verifymethod: test
}

element test_entity {
    type: simulation
}

test_entity - satisfies -> test_req
]],
    drawing = [[
                                     ┌──────────────────────┐
                                     │    «requirement»     │
┌──────────────────┐                 │       test_req       │
│    «element»     │                 ├──────────────────────┤
│   test_entity    ├─── satisfies ──►│ ID: 1                │
├──────────────────┤                 │ Text: the test text. │
│ Type: simulation │                 │ Risk: High           │
└──────────────────┘                 │ Verification: Test   │
                                     └──────────────────────┘
]],
  },
  {
    name = "requirement example 5",
    docs = { type = "requirement", example = 5 },
    source = [[
requirementDiagram

requirement test_req {
    id: 1
    text: styling example
    risk: low
    verifymethod: test
}

element test_entity {
    type: simulation
}

style test_req fill:#ffa,stroke:#000, color: green
style test_entity fill:#f9f,stroke:#333, color: blue
]],
    drawing = [[
┌───────────────────────┐
│     «requirement»     │   ┌──────────────────┐
│       test_req        │   │    «element»     │
├───────────────────────┤   │   test_entity    │
│ ID: 1                 │   ├──────────────────┤
│ Text: styling example │   │ Type: simulation │
│ Risk: Low             │   └──────────────────┘
│ Verification: Test    │
└───────────────────────┘
]],
  },
  {
    name = "requirement example 6",
    docs = { type = "requirement", example = 6 },
    source = [[
requirementDiagram

requirement test_req {
    id: 1
    text: "class styling example"
    risk: low
    verifymethod: test
}

element test_entity {
    type: simulation
}

classDef important fill:#f96,stroke:#333,stroke-width:4px
classDef test fill:#ffa,stroke:#000
]],
    drawing = [[
┌─────────────────────────────┐
│        «requirement»        │   ┌──────────────────┐
│          test_req           │   │    «element»     │
├─────────────────────────────┤   │   test_entity    │
│ ID: 1                       │   ├──────────────────┤
│ Text: class styling example │   │ Type: simulation │
│ Risk: Low                   │   └──────────────────┘
│ Verification: Test          │
└─────────────────────────────┘
]],
  },
  {
    name = "requirement example 7",
    docs = { type = "requirement", example = 7 },
    source = [[
requirementDiagram

requirement test_req:::important {
    id: 1
    text: "class styling example"
    risk: low
    verifymethod: test
}

element test_entity {
    type: simulation
}

classDef important font-weight:bold

class test_entity important
style test_entity fill:#f9f,stroke:#333
]],
    drawing = [[
┌─────────────────────────────┐
│        «requirement»        │   ┌──────────────────┐
│          test_req           │   │    «element»     │
├─────────────────────────────┤   │   test_entity    │
│ ID: 1                       │   ├──────────────────┤
│ Text: class styling example │   │ Type: simulation │
│ Risk: Low                   │   └──────────────────┘
│ Verification: Test          │
└─────────────────────────────┘
]],
  },
  {
    name = "requirement diagram of CJK and emoji texts, with a title and both notations",
    source = [[
---
title: 要件 👍
---
requirementDiagram
  direction LR
  requirement "ログイン, 2FA" {
    id: "R-1"
    text: "パスワード: 8+ 文字 <br> 👋 & #quot;OK#quot;"
  }
  element "login.lua" {
    docref: "src/login.lua"
  }
  "ログイン, 2FA" <- satisfies - "login.lua"
]],
    drawing = [[
                                要件 👍
                                           ┌───────────────────────────┐
┌────────────────────────┐                 │       «requirement»       │
│       «element»        │                 │       ログイン, 2FA       │
│       login.lua        ├─── satisfies ──►├───────────────────────────┤
├────────────────────────┤                 │ ID: R-1                   │
│ Doc Ref: src/login.lua │                 │ Text: パスワード: 8+ 文字 │
└────────────────────────┘                 │ 👋 & "OK"                 │
                                           └───────────────────────────┘
]],
  },
  {
    name = "requirement diagram from bottom to top, with a self-loop",
    source = [[
requirementDiagram
  direction BT
  requirement a {
    risk: low
  }
  designConstraint b {
  }
  a - refines -> b
  b - traces -> b
]],
    drawing = [[
┌────────────────────┐
│                    │
│ «designConstraint» │◄──┐
│         b          │ traces
│                    ├───┘
└────────────────────┘
          ▲
          │
       refines
          │
          │
  ┌───────┴───────┐
  │ «requirement» │
  │       a       │
  ├───────────────┤
  │ Risk: Low     │
  └───────────────┘
]],
  },
  {
    name = "er example 1",
    docs = { type = "er", example = 1 },
    source = [[
---
title: Order example
---
erDiagram
    CUSTOMER ||--o{ ORDER : places
    ORDER ||--|{ LINE-ITEM : contains
    CUSTOMER }|..|{ DELIVERY-ADDRESS : uses
]],
    drawing = [[
          Order example
 ┌──────────┐
 │ CUSTOMER │
 └──────────┘
      ┿ v
      ┿ ┿
      │ └┄┄┄┄┄┄┄┄┄┄┄┄┄┄┐
      │                ┆
    places            uses
      │                ┆
      │                ┆
      ○                ┿
      ^                ^
  ┌───────┐   ┌──────────────────┐
  │ ORDER │   │ DELIVERY-ADDRESS │
  └───────┘   └──────────────────┘
      ┿
      ┿
      │
      │
   contains
      │
      │
      ┿
      ^
┌───────────┐
│ LINE-ITEM │
└───────────┘
]],
  },
  {
    name = "er example 2",
    docs = { type = "er", example = 2 },
    source = [[
erDiagram
    CUSTOMER ||--o{ ORDER : places
    CUSTOMER {
        string name
        string custNumber
        string sector
    }
    ORDER ||--|{ LINE-ITEM : contains
    ORDER {
        int orderNumber
        string deliveryAddress
    }
    LINE-ITEM {
        string productCode
        int quantity
        float pricePerUnit
    }
]],
    drawing = [[
   ┌────────────────────┐
   │      CUSTOMER      │
   ├────────────────────┤
   │ string  name       │
   │ string  custNumber │
   │ string  sector     │
   └────────────────────┘
             ┿
             ┿
             │
             │
           places
             │
             │
             ○
             ^
┌─────────────────────────┐
│          ORDER          │
├─────────────────────────┤
│ int     orderNumber     │
│ string  deliveryAddress │
└─────────────────────────┘
             ┿
             ┿
             │
             │
          contains
             │
             │
             ┿
             ^
  ┌──────────────────────┐
  │      LINE-ITEM       │
  ├──────────────────────┤
  │ string  productCode  │
  │ int     quantity     │
  │ float   pricePerUnit │
  └──────────────────────┘
]],
  },
  {
    name = "er example 3",
    docs = { type = "er", example = 3 },
    source = [[
erDiagram
    "This ❤ Unicode"
]],
    drawing = [[
┌────────────────┐
│ This ❤ Unicode │
└────────────────┘
]],
  },
  {
    name = "er example 4",
    docs = { type = "er", example = 4 },
    source = [[
erDiagram
    "This **is** _Markdown_"
]],
    drawing = [[
┌────────────────────────┐
│ This **is** _Markdown_ │
└────────────────────────┘
]],
  },
  {
    name = "er example 5",
    docs = { type = "er", example = 5 },
    source = [[
erDiagram
    CAR ||--o{ NAMED-DRIVER : allows
    PERSON }o..o{ NAMED-DRIVER : is
]],
    drawing = [[
┌─────┐   ┌────────┐
│ CAR │   │ PERSON │
└─────┘   └────────┘
   ┿          v
   ┿          ○
   └┐       ┌┄┘
    │       ┆
  allows    is
    │       ┆
    └──┐ ┌┄┄┘
       ○ ○
       ^ ^
┌──────────────┐
│ NAMED-DRIVER │
└──────────────┘
]],
  },
  {
    name = "er example 6",
    docs = { type = "er", example = 6 },
    source = [[
erDiagram
    CAR 1 to zero or more NAMED-DRIVER : allows
    PERSON many(0) optionally to 0+ NAMED-DRIVER : is
]],
    drawing = [[
┌─────┐   ┌────────┐
│ CAR │   │ PERSON │
└─────┘   └────────┘
   ┿          v
   ┿          ○
   └┐       ┌┄┘
    │       ┆
  allows    is
    │       ┆
    └──┐ ┌┄┄┘
       ○ ○
       ^ ^
┌──────────────┐
│ NAMED-DRIVER │
└──────────────┘
]],
  },
  {
    name = "er example 7",
    docs = { type = "er", example = 7 },
    source = [[
erDiagram
    CAR ||--o{ NAMED-DRIVER : allows
    CAR {
        string registrationNumber
        string make
        string model
    }
    PERSON ||--o{ NAMED-DRIVER : is
    PERSON {
        string firstName
        string lastName
        int age
    }
]],
    drawing = [[
┌────────────────────────────┐   ┌───────────────────┐
│            CAR             │   │      PERSON       │
├────────────────────────────┤   ├───────────────────┤
│ string  registrationNumber │   │ string  firstName │
│ string  make               │   │ string  lastName  │
│ string  model              │   │ int     age       │
└────────────────────────────┘   └───────────────────┘
              ┿                            ┿
              ┿                            ┿
              │                            │
              │                            │
            allows                         is
              │                            │
              └─────────────┬──────────────┘
                            ○
                            ^
                     ┌──────────────┐
                     │ NAMED-DRIVER │
                     └──────────────┘
]],
  },
  {
    name = "er example 8",
    docs = { type = "er", example = 8 },
    source = [[
erDiagram
    PERSON {
        string firstName
        string? middleName
        string lastName
    }
]],
    drawing = [[
┌─────────────────────┐
│       PERSON        │
├─────────────────────┤
│ string   firstName  │
│ string?  middleName │
│ string   lastName   │
└─────────────────────┘
]],
  },
  {
    name = "er example 9",
    docs = { type = "er", example = 9 },
    source = [[
erDiagram
    p[Person] {
        string firstName
        string lastName
    }
    a["Customer Account"] {
        string email
    }
    p ||--o| a : has
]],
    drawing = [[
┌───────────────────┐
│      Person       │
├───────────────────┤
│ string  firstName │
│ string  lastName  │
└───────────────────┘
          ┿
          ┿
          │
          │
         has
          │
          │
          ○
          ┿
 ┌──────────────────┐
 │ Customer Account │
 ├──────────────────┤
 │ string  email    │
 └──────────────────┘
]],
  },
  {
    name = "er example 10",
    docs = { type = "er", example = 10 },
    source = [[
erDiagram
    CAR ||--o{ NAMED-DRIVER : allows
    CAR {
        string registrationNumber PK
        string make
        string model
        string[] parts
    }
    PERSON ||--o{ NAMED-DRIVER : is
    PERSON {
        string driversLicense PK "The license #"
        string(99) firstName "Only 99 characters are allowed"
        string lastName
        string phone UK
        int age
    }
    NAMED-DRIVER {
        string carRegistrationNumber PK, FK
        string driverLicence PK, FK
    }
    MANUFACTURER only one to zero or more CAR : makes
]],
    drawing = [[
          ┌──────────────┐
          │ MANUFACTURER │
          └──────────────┘
                 ┿
                 ┿
                 │
                 │
               makes
                 │
                 │
                 ○
                 ^
┌──────────────────────────────────┐             ┌────────────────────────────────────────────────────────────────┐
│               CAR                │             │                             PERSON                             │
├──────────────────────────────────┤             ├────────────────────────────────────────────────────────────────┤
│ string    registrationNumber  PK │             │ string      driversLicense  PK  The license #                  │
│ string    make                   │             │ string(99)  firstName           Only 99 characters are allowed │
│ string    model                  │             │ string      lastName                                           │
│ string[]  parts                  │             │ string      phone           UK                                 │
└──────────────────────────────────┘             │ int         age                                                │
                 ┿                               └────────────────────────────────────────────────────────────────┘
                 ┿                                                               ┿
                 │                                                               ┿
                 │                                                               │
                 │                                                               │
               allows                                                            is
                 │                                                               │
                 └───────────────────────────────┬───────────────────────────────┘
                                                 ○
                                                 ^
                             ┌───────────────────────────────────────┐
                             │             NAMED-DRIVER              │
                             ├───────────────────────────────────────┤
                             │ string  carRegistrationNumber  PK, FK │
                             │ string  driverLicence          PK, FK │
                             └───────────────────────────────────────┘
]],
  },
  {
    name = "er example 11",
    docs = { type = "er", example = 11 },
    source = [[
erDiagram
    direction TB
    CUSTOMER ||--o{ ORDER : places
    CUSTOMER {
        string name
        string custNumber
        string sector
    }
    ORDER ||--|{ LINE-ITEM : contains
    ORDER {
        int orderNumber
        string deliveryAddress
    }
    LINE-ITEM {
        string productCode
        int quantity
        float pricePerUnit
    }
]],
    drawing = [[
   ┌────────────────────┐
   │      CUSTOMER      │
   ├────────────────────┤
   │ string  name       │
   │ string  custNumber │
   │ string  sector     │
   └────────────────────┘
             ┿
             ┿
             │
             │
           places
             │
             │
             ○
             ^
┌─────────────────────────┐
│          ORDER          │
├─────────────────────────┤
│ int     orderNumber     │
│ string  deliveryAddress │
└─────────────────────────┘
             ┿
             ┿
             │
             │
          contains
             │
             │
             ┿
             ^
  ┌──────────────────────┐
  │      LINE-ITEM       │
  ├──────────────────────┤
  │ string  productCode  │
  │ int     quantity     │
  │ float   pricePerUnit │
  └──────────────────────┘
]],
  },
  {
    name = "er example 12",
    docs = { type = "er", example = 12 },
    source = [[
erDiagram
    direction LR
    CUSTOMER ||--o{ ORDER : places
    CUSTOMER {
        string name
        string custNumber
        string sector
    }
    ORDER ||--|{ LINE-ITEM : contains
    ORDER {
        int orderNumber
        string deliveryAddress
    }
    LINE-ITEM {
        string productCode
        int quantity
        float pricePerUnit
    }
]],
    drawing = [[
┌────────────────────┐                                                             ┌──────────────────────┐
│      CUSTOMER      │                ┌─────────────────────────┐                  │      LINE-ITEM       │
├────────────────────┤                │          ORDER          │                  ├──────────────────────┤
│ string  name       │╂╂── places ──○<├─────────────────────────┤╂╂── contains ──╂<│ string  productCode  │
│ string  custNumber │                │ int     orderNumber     │                  │ int     quantity     │
│ string  sector     │                │ string  deliveryAddress │                  │ float   pricePerUnit │
└────────────────────┘                └─────────────────────────┘                  └──────────────────────┘
]],
  },
  {
    name = "er example 13",
    docs = { type = "er", example = 13 },
    source = [[
erDiagram
    subgraph title1
        CUSTOMER
        CUSTOMER {
            string name
            string custNumber
            string sector
        }
    end
    subgraph title2
        CAR ||--o{ NAMED-DRIVER : allows
        subgraph title3
            PERSON
            PERSON {
                string firstName
                string lastName
                int age
            }
        end
    end
]],
    drawing = [[
                             ┌─ title2 ────────────────────────────┐
                             │                                     │
┌─ title1 ───────────────┐   │           ┌─ title3 ──────────────┐ │
│                        │   │           │                       │ │
│ ┌────────────────────┐ │   │           │ ┌───────────────────┐ │ │
│ │      CUSTOMER      │ │   │           │ │      PERSON       │ │ │
│ ├────────────────────┤ │   │ ┌─────┐   │ ├───────────────────┤ │ │
│ │ string  name       │ │   │ │ CAR │   │ │ string  firstName │ │ │
│ │ string  custNumber │ │   │ └─────┘   │ │ string  lastName  │ │ │
│ │ string  sector     │ │   │    ┿      │ │ int     age       │ │ │
│ └────────────────────┘ │   │    ┿      │ └───────────────────┘ │ │
│                        │   │    │      │                       │ │
└────────────────────────┘   │    │      └───────────────────────┘ │
                             │    │                                │
                             │    │                                │
                             │    │                                │
                             │    │                                │
                             │  allows                             │
                             │    │                                │
                             │    └───┐                            │
                             │        ○                            │
                             │        ^                            │
                             │ ┌──────────────┐                    │
                             │ │ NAMED-DRIVER │                    │
                             │ └──────────────┘                    │
                             │                                     │
                             └─────────────────────────────────────┘
]],
  },
  {
    name = "er example 14",
    docs = { type = "er", example = 14 },
    source = [[
erDiagram
    subgraph title1
        CUSTOMER
    end
]],
    drawing = [[
┌─ title1 ─────┐
│              │
│ ┌──────────┐ │
│ │ CUSTOMER │ │
│ └──────────┘ │
│              │
└──────────────┘
]],
  },
  {
    name = "er example 15",
    docs = { type = "er", example = 15 },
    source = [[
erDiagram
    subgraph "Customer Domain"
        CUSTOMER
    end
]],
    drawing = [[
┌─ Customer Domain ─┐
│                   │
│ ┌──────────┐      │
│ │ CUSTOMER │      │
│ └──────────┘      │
│                   │
└───────────────────┘
]],
  },
  {
    name = "er example 16",
    docs = { type = "er", example = 16 },
    source = [[
erDiagram
    subgraph id1 [title 1]
        CUSTOMER
    end
]],
    drawing = [[
┌─ title 1 ────┐
│              │
│ ┌──────────┐ │
│ │ CUSTOMER │ │
│ └──────────┘ │
│              │
└──────────────┘
]],
  },
  {
    name = "er example 17",
    docs = { type = "er", example = 17 },
    source = [[
erDiagram
    subgraph title1
        A1 ||--|| A2 : links
    end

    subgraph title2
        B1 ||--|| B2 : links
    end

    subgraph title3
        C1 ||--|| C2 : links
    end

    title1 ||--|| title2 : links
    title2 ||--|| title3 : links
    title2 ||--|| C2 : links
]],
    drawing = [[
     ┌─ title1 ─┐
     │          │
     │  ┌────┐  │
     │  │ A1 │  │
     │  └────┘  │
     │    ┿     │
     │    ┿     │
     │    │     │
     │    │     │
     │  links   │
     │    │     │
     │    │     │
     │    ┿     │
     │    ┿     │
     │  ┌────┐  │
     │  │ A2 │  │
     │  └────┘  │
     │          │
     └──────────┘
          ┿
          ┿
          │
          │
        links
          │
          │
          ┿
          ┿
     ┌────── title2 ─┐
     │               │
     │  ┌────┐       │
     │  │ B1 │       │
     │  └────┘       │
     │    ┿          │
     │    ┿          │
     │    │          │
     │    │          │
     │  links        │
     │    │          │
     │    │          │
     │    ┿          │
     │    ┿          │
     │  ┌────┐       │
     │  │ B2 │       │
     │  └────┘       │
     │               │
     └───────────────┘
          ┿
          ┿
     ┌────┴─────┐
     │          │
   links        │
     │          │
     │          └─────┐
     ┿                │
     ┿                │
┌────── title3 ─┐     │
│               │     │
│  ┌────┐       │     │
│  │ C1 │       │   links
│  └────┘       │     │
│    ┿          │     │
│    ┿          │     │
│    │          │  ┌──┘
│    │          │  │
│  links        │  │
│    │          │  │
│    └────┬────────┘
│         ┿     │
│         ┿     │
│       ┌────┐  │
│       │ C2 │  │
│       └────┘  │
│               │
└───────────────┘
]],
  },
  {
    name = "er example 19",
    docs = { type = "er", example = 19 },
    source = [[
erDiagram
    id1||--||id2 : label
    style id1 fill:#f9f,stroke:#333,stroke-width:4px
    style id2 fill:#bbf,stroke:#f66,stroke-width:2px,color:#fff,stroke-dasharray: 5 5
]],
    drawing = [[
┌─────┐
│ id1 │
└─────┘
   ┿
   ┿
   │
   │
 label
   │
   │
   ┿
   ┿
┌─────┐
│ id2 │
└─────┘
]],
  },
  {
    name = "er example 20",
    docs = { type = "er", example = 20 },
    source = [[
erDiagram
    direction TB
    CAR:::someclass {
        string registrationNumber
        string make
        string model
    }
    PERSON:::someclass {
        string firstName
        string lastName
        int age
    }
    HOUSE:::someclass

    classDef someclass fill:#f96
]],
    drawing = [[
┌────────────────────────────┐   ┌───────────────────┐
│            CAR             │   │      PERSON       │
├────────────────────────────┤   ├───────────────────┤   ┌───────┐
│ string  registrationNumber │   │ string  firstName │   │ HOUSE │
│ string  make               │   │ string  lastName  │   └───────┘
│ string  model              │   │ int     age       │
└────────────────────────────┘   └───────────────────┘
]],
  },
  {
    name = "er example 21",
    docs = { type = "er", example = 21 },
    source = [[
erDiagram
    CAR {
        string registrationNumber
        string make
        string model
    }
    PERSON {
        string firstName
        string lastName
        int age
    }
    PERSON:::foo ||--|| CAR : owns
    PERSON o{--|| HOUSE:::bar : has

    classDef foo stroke:#f00
    classDef bar stroke:#0f0
    classDef foobar stroke:#00f
]],
    drawing = [[
    ┌───────────────────┐
    │      PERSON       │
    ├───────────────────┤
    │ string  firstName │
    │ string  lastName  │
    │ int     age       │
    └───────────────────┘
              ┿ v
              ┿ ○
              │ └────────────────────┐
              │                      │
             owns                   has
              │                      │
              │                      │
              ┿                      │
              ┿                      │
┌────────────────────────────┐       ┿
│            CAR             │       ┿
├────────────────────────────┤   ┌───────┐
│ string  registrationNumber │   │ HOUSE │
│ string  make               │   └───────┘
│ string  model              │
└────────────────────────────┘
]],
  },
  {
    name = "er example 22",
    docs = { type = "er", example = 22 },
    source = [[
erDiagram
    CAR {
        string registrationNumber
        string make
        string model
    }
    PERSON {
        string firstName
        string lastName
        int age
    }
    PERSON:::foo ||--|| CAR : owns
    PERSON o{--|| HOUSE:::bar : has

    classDef default fill:#f9f,stroke-width:4px
    classDef foo stroke:#f00
    classDef bar stroke:#0f0
    classDef foobar stroke:#00f
]],
    drawing = [[
    ┌───────────────────┐
    │      PERSON       │
    ├───────────────────┤
    │ string  firstName │
    │ string  lastName  │
    │ int     age       │
    └───────────────────┘
              ┿ v
              ┿ ○
              │ └────────────────────┐
              │                      │
             owns                   has
              │                      │
              │                      │
              ┿                      │
              ┿                      │
┌────────────────────────────┐       ┿
│            CAR             │       ┿
├────────────────────────────┤   ┌───────┐
│ string  registrationNumber │   │ HOUSE │
│ string  make               │   └───────┘
│ string  model              │
└────────────────────────────┘
]],
  },
  {
    name = "er example 23",
    docs = { type = "er", example = 23 },
    source = [[
---
title: Order example
config:
    layout: elk
---
erDiagram
    CUSTOMER ||--o{ ORDER : places
    ORDER ||--|{ LINE-ITEM : contains
    CUSTOMER }|..|{ DELIVERY-ADDRESS : uses
]],
    drawing = [[
          Order example
 ┌──────────┐
 │ CUSTOMER │
 └──────────┘
      ┿ v
      ┿ ┿
      │ └┄┄┄┄┄┄┄┄┄┄┄┄┄┄┐
      │                ┆
    places            uses
      │                ┆
      │                ┆
      ○                ┿
      ^                ^
  ┌───────┐   ┌──────────────────┐
  │ ORDER │   │ DELIVERY-ADDRESS │
  └───────┘   └──────────────────┘
      ┿
      ┿
      │
      │
   contains
      │
      │
      ┿
      ^
┌───────────┐
│ LINE-ITEM │
└───────────┘
]],
  },
  {
    name = "er diagram with every cardinality at both ends, solid and dashed",
    source = [[
erDiagram
  direction LR
  A ||--|| B : "one"
  B |o--o| C : "zero or one"
  D }|--|{ E : "one or more"
  E }o--o{ F : "zero or more"
  G ||..|| H : "one"
  H |o..o| I : "zero or one"
  J }|..|{ K : "one or more"
  K }o..o{ L : "zero or more"
]],
    drawing = [[
┌───┐                     ┌───┐                      ┌───┐
│ A │╂╂────── one ──────╂╂│ B │╂○── zero or one ───○╂│ C │
└───┘                     └───┘                      └───┘

┌───┐                     ┌───┐                      ┌───┐
│ D │>╂── one or more ──╂<│ E │>○── zero or more ──○<│ F │
└───┘                     └───┘                      └───┘

┌───┐                     ┌───┐                      ┌───┐
│ G │╂╂┄┄┄┄┄┄ one ┄┄┄┄┄┄╂╂│ H │╂○┄┄ zero or one ┄┄┄○╂│ I │
└───┘                     └───┘                      └───┘

┌───┐                     ┌───┐                      ┌───┐
│ J │>╂┄┄ one or more ┄┄╂<│ K │>○┄┄ zero or more ┄┄○<│ L │
└───┘                     └───┘                      └───┘
]],
  },
  {
    name = "er diagram with a self-relationship and two relationships of one pair",
    source = [[
erDiagram
  EMPLOYEE |o--o{ EMPLOYEE : manages
  EMPLOYEE ||--o{ PROJECT : leads
  EMPLOYEE }|..|{ PROJECT : "works on"
]],
    drawing = [[
┌──────────┐
│          │╂○──┐
│ EMPLOYEE │ manages
│          │>○──┘
└──────────┘
     ┿ v
     ┿ ┿
     │ └┄┄┄┄┄┄┄┐
     │         ┆
   leads    works on
     │         ┆
     └───┐ ┌┄┄┄┘
         ○ ┿
         ^ ^
    ┌─────────┐
    │ PROJECT │
    └─────────┘
]],
  },
  {
    name = "er diagram of CJK and emoji texts, from bottom to top",
    source = [[
---
title: 注文 🛒
---
erDiagram
  direction BT
  "注文 明細"[明細] {
    int 数量 "個数 👍<br>1 以上"
    map~string, 値~ メモ UK
  }
  顧客 1 optionally to many(1) "注文 明細" : "#quot;持つ#quot;"
]],
    drawing = [[
               注文 🛒
┌────────────────────────────────────┐
│                明細                │
├────────────────────────────────────┤
│ int              数量      個数 👍 │
│                            1 以上  │
│ map<string, 値>  メモ  UK          │
└────────────────────────────────────┘
                  v
                  ┿
                  ┆
                  ┆
                "持つ"
                  ┆
                  ┆
                  ┿
                  ┿
               ┌──────┐
               │ 顧客 │
               └──────┘
]],
  },
  {
    name = "links with other heads at either end, top down",
    source = [[
flowchart TD
  A o--> B
  A x-- no --o C
  B <-.-o D
  C o==x D
]],
    drawing = [[
┌─────┐
│  A  │
└─────┘
   ○ ×
   │ └───┐
   ▼     │
 ┌───┐   │
 │ B │   no
 └───┘   │
   ▲     │
   ┆    ┌┘
   ┆    ○
   ┆  ┌───┐
   ┆  │ C │
   ┆  └───┘
   ┆    ○
   └┄┄┐ ┃
      ○ ×
   ┌─────┐
   │  D  │
   └─────┘
]],
  },
  {
    name = "links with other heads at either end, left to right",
    source = [[
flowchart LR
  A o--> B
  A x-- no --o C
  C <---x D
]],
    drawing = [[
┌───┐   ┌───┐
│ A │○─►│ B │
│   │×┐ └───┘
└───┘ │         ┌───┐       ┌───┐
      └─ no ───○│ C │◄─────×│ D │
                └───┘       └───┘
]],
  },
  {
    name = "swimlane example 1",
    docs = { type = "swimlane", example = 1 },
    source = [[
swimlane LR
  subgraph Customer
    request[Request service]
    receive[Receive update]
  end

  subgraph Support
    triage[Triage request]
    answer[Send answer]
  end

  subgraph Engineering
    investigate[Investigate issue]
    fix[Prepare fix]
  end

  request --> triage
  triage -->|Known issue| answer
  triage -->|Needs code change| investigate
  investigate --> fix --> answer
  answer --> receive
]],
    drawing = [[
┌─ Customer ──────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┐
│                                                                                                                                                 │
│ ┌─────────────────┐                                                                                                          ┌────────────────┐ │
│ │ Request service ├─┐                                                                                                      ┌►│ Receive update │ │
│ └─────────────────┘ │                                                                                                      │ └────────────────┘ │
│                     │                                                                                                      │                    │
└─────────────────────│──────────────────────────────────────────────────────────────────────────────────────────────────────│────────────────────┘
                      │                                                                                                      │
┌─ Support ───────────│──────────────────────────────────────────────────────────────────────────────────────────────────────│────────────────────┐
│                     │                                                                                                      │                    │
│                     │ ┌────────────────┐                                                                   ┌─────────────┐ │                    │
│                     └►│ Triage request ├─┬─────────────────────────── Known issue ───────────────────────┬►│ Send answer ├─┘                    │
│                       └────────────────┘ │                                                               │ └─────────────┘                      │
│                                          │                                                               │                                      │
└──────────────────────────────────────────│───────────────────────────────────────────────────────────────│──────────────────────────────────────┘
                                           │                                                               │
                                           └─ Needs code change ─┐                                         │
                                                                 │                                         │
┌─ Engineering ──────────────────────────────────────────────────│─────────────────────────────────────────│──────────────────────────────────────┐
│                                                                │                                         │                                      │
│                                                                │ ┌───────────────────┐   ┌─────────────┐ │                                      │
│                                                                └►│ Investigate issue ├──►│ Prepare fix ├─┘                                      │
│                                                                  └───────────────────┘   └─────────────┘                                        │
│                                                                                                                                                 │
└─────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "swimlane example 4",
    docs = { type = "swimlane", example = 4 },
    source = [[
swimlane
  subgraph Sales
    lead[Qualify lead]
    quote[Prepare quote]
  end
]],
    drawing = [[
┌─ Sales ──────────────────────────────┐
│                                      │
│ ┌──────────────┐   ┌───────────────┐ │
│ │ Qualify lead │   │ Prepare quote │ │
│ └──────────────┘   └───────────────┘ │
│                                      │
└──────────────────────────────────────┘
]],
  },
  {
    name = "swimlane example 5",
    docs = { type = "swimlane", example = 5 },
    source = [[
swimlane LR
  subgraph sales [Sales team]
    lead[Qualify lead]
    quote[Prepare quote]
  end

  subgraph finance [Finance team]
    review[Review terms]
    approve[Approve quote]
  end

  lead --> quote --> review --> approve
]],
    drawing = [[
┌─ Sales team ────────────────────────────────────────────────────────────────┐
│                                                                             │
│ ┌──────────────┐   ┌───────────────┐                                        │
│ │ Qualify lead ├──►│ Prepare quote ├─┐                                      │
│ └──────────────┘   └───────────────┘ │                                      │
│                                      │                                      │
└──────────────────────────────────────│──────────────────────────────────────┘
                                       │
┌─ Finance team ───────────────────────│──────────────────────────────────────┐
│                                      │                                      │
│                                      │ ┌──────────────┐   ┌───────────────┐ │
│                                      └►│ Review terms ├──►│ Approve quote │ │
│                                        └──────────────┘   └───────────────┘ │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "swimlane example 6",
    docs = { type = "swimlane", example = 6 },
    source = [[
swimlane LR
  subgraph Intake
    start([Start])
    task[Do work]
    fix[Fix issues]
  end

  subgraph Review
    decision{Ready?}
  end

  subgraph Complete
    done((Done))
  end

  start --> task --> decision
  decision -->|Yes| done
  decision -->|No| fix
  fix --> task
]],
    drawing = [[
┌─ Intake ──────────────────────────────────────────────────────┐
│                                                               │
│ ╭───────╮   ┌─────────┐                        ┌────────────┐ │
│ ( Start )──►│ Do work │◄───────────────────────┤ Fix issues │ │
│ ╰───────╯   │         ├─┐                    ┌►│            │ │
│             └─────────┘ │                    │ └────────────┘ │
│                         │                    │                │
└─────────────────────────│────────────────────│────────────────┘
                          │                    │
                          │            ┌─ No ──┘
                          │            │
┌─ Review ────────────────│────────────│────────────────────────┐
│                         │            │                        │
│                         │ ╱────────╲ │                        │
│                         └►< Ready? >─┤                        │
│                           ╲────────╱ │                        │
│                                      │                        │
└──────────────────────────────────────│────────────────────────┘
                                       │
                                       └─ Yes ─┐
                                               │
┌─ Complete ───────────────────────────────────│────────────────┐
│                                              │                │
│                                              │     ╭────╮     │
│                                              └───►( Done )    │
│                                                    ╰────╯     │
│                                                               │
└───────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "swimlane example 7",
    docs = { type = "swimlane", example = 7 },
    source = [[
swimlane LR
  subgraph Buyer
    choose[Choose product]
    pay[Pay invoice]
  end

  subgraph Store
    reserve[Reserve stock]
    ship[Ship product]
  end

  choose --> reserve
  reserve -->|Invoice ready| pay
  pay --> ship
]],
    drawing = [[
┌─ Buyer ───────────────────────────────────────────────────────────────────────────────────────┐
│                                                                                               │
│ ┌────────────────┐                                         ┌─────────────┐                    │
│ │ Choose product ├─┐                                     ┌►│ Pay invoice ├─┐                  │
│ └────────────────┘ │                                     │ └─────────────┘ │                  │
│                    │                                     │                 │                  │
└────────────────────│─────────────────────────────────────│─────────────────│──────────────────┘
                     │                                     │                 │
                     │                   ┌─ Invoice ready ─┘                 │
                     │                   │                                   │
┌─ Store ────────────│───────────────────│───────────────────────────────────│──────────────────┐
│                    │                   │                                   │                  │
│                    │ ┌───────────────┐ │                                   │ ┌──────────────┐ │
│                    └►│ Reserve stock ├─┘                                   └►│ Ship product │ │
│                      └───────────────┘                                       └──────────────┘ │
│                                                                                               │
└───────────────────────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "swimlane example 8",
    docs = { type = "swimlane", example = 8 },
    source = [[
swimlane LR
  accTitle: Support escalation
  accDescr: A request starts with the customer, is triaged by support, and may be escalated to engineering.

  subgraph Customer
    request[Open request]
  end

  subgraph Support
    triage[Triage]
  end

  subgraph Engineering
    resolve[Resolve]
  end

  request --> triage --> resolve
]],
    drawing = [[
┌─ Customer ──────────────────────────────────┐
│                                             │
│ ┌──────────────┐                            │
│ │ Open request ├─┐                          │
│ └──────────────┘ │                          │
│                  │                          │
└──────────────────│──────────────────────────┘
                   │
┌─ Support ────────│──────────────────────────┐
│                  │                          │
│                  │ ┌────────┐               │
│                  └►│ Triage ├─┐             │
│                    └────────┘ │             │
│                               │             │
└───────────────────────────────│─────────────┘
                                │
┌─ Engineering ─────────────────│─────────────┐
│                               │             │
│                               │ ┌─────────┐ │
│                               └►│ Resolve │ │
│                                 └─────────┘ │
│                                             │
└─────────────────────────────────────────────┘
]],
  },
  {
    name = "swimlane example 9",
    docs = { type = "swimlane", example = 9 },
    source = [[
swimlane LR
  subgraph Customer
    submit[Submit order]
    confirm[Confirm delivery]
  end

  subgraph Store
    check[Check order]
    pack[Pack items]
  end

  subgraph Carrier
    collect[Collect package]
    deliver[Deliver package]
  end

  submit --> check --> pack --> collect --> deliver --> confirm
]],
    drawing = [[
┌─ Customer ─────────────────────────────────────────────────────────────────────────────────────────────────────────────┐
│                                                                                                                        │
│ ┌──────────────┐                                                                                  ┌──────────────────┐ │
│ │ Submit order ├─┐                                                                              ┌►│ Confirm delivery │ │
│ └──────────────┘ │                                                                              │ └──────────────────┘ │
│                  │                                                                              │                      │
└──────────────────│──────────────────────────────────────────────────────────────────────────────│──────────────────────┘
                   │                                                                              │
┌─ Store ──────────│──────────────────────────────────────────────────────────────────────────────│──────────────────────┐
│                  │                                                                              │                      │
│                  │ ┌─────────────┐   ┌────────────┐                                             │                      │
│                  └►│ Check order ├──►│ Pack items ├─┐                                           │                      │
│                    └─────────────┘   └────────────┘ │                                           │                      │
│                                                     │                                           │                      │
└─────────────────────────────────────────────────────│───────────────────────────────────────────│──────────────────────┘
                                                      │                                           │
┌─ Carrier ───────────────────────────────────────────│───────────────────────────────────────────│──────────────────────┐
│                                                     │                                           │                      │
│                                                     │ ┌─────────────────┐   ┌─────────────────┐ │                      │
│                                                     └►│ Collect package ├──►│ Deliver package ├─┘                      │
│                                                       └─────────────────┘   └─────────────────┘                        │
│                                                                                                                        │
└────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "swimlane example 10",
    docs = { type = "swimlane", example = 10 },
    source = [[
swimlane LR
  subgraph Applicant
    apply[Submit application]
    sign[Sign agreement]
  end

  subgraph Reviewer
    screen[Screen application]
    decide{Approved?}
  end

  subgraph System
    create[Create account]
    notify[Send welcome email]
  end

  apply -->|Application received| screen
  screen --> decide
  decide -->|Approved| create --> notify --> sign
  decide -->|Needs changes| apply
]],
    drawing = [[
┌─ Applicant ───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┐
│                                                                                                                                                                           │
│ ┌────────────────────┐                                                                                                                                                    │
│ │ Submit application │◄─┐                                                                                                                              ┌────────────────┐ │
│ │                    ├─┐│                                                                                                                            ┌►│ Sign agreement │ │
│ └────────────────────┘ ││                                                                                                                            │ └────────────────┘ │
│                        ││                                                                                                                            │                    │
└────────────────────────││────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────│────────────────────┘
                         ││                                                                                                                            │
                         │└──── Needs changes ──────────────────────────────┐                                                                          │
                         │                                                  │                                                                          │
                         └── Application received ─┐                        │                                                                          │
                                                   │                        │                                                                          │
┌─ Reviewer ───────────────────────────────────────│────────────────────────│──────────────────────────────────────────────────────────────────────────│────────────────────┐
│                                                  │                        │                                                                          │                    │
│                                                  │                        │ ╱───────────╲                                                            │                    │
│                                                  │ ┌────────────────────┐ └─< Approved? >─┐                                                          │                    │
│                                                  └►│ Screen application ├──►<           > │                                                          │                    │
│                                                    └────────────────────┘   ╲───────────╱ │                                                          │                    │
│                                                                                           │                                                          │                    │
└───────────────────────────────────────────────────────────────────────────────────────────│──────────────────────────────────────────────────────────│────────────────────┘
                                                                                            │                                                          │
                                                                                            └─ Approved ─┐                                             │
                                                                                                         │                                             │
┌─ System ───────────────────────────────────────────────────────────────────────────────────────────────│─────────────────────────────────────────────│────────────────────┐
│                                                                                                        │                                             │                    │
│                                                                                                        │ ┌────────────────┐   ┌────────────────────┐ │                    │
│                                                                                                        └►│ Create account ├──►│ Send welcome email ├─┘                    │
│                                                                                                          └────────────────┘   └────────────────────┘                      │
│                                                                                                                                                                           │
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "swimlane example 11",
    docs = { type = "swimlane", example = 11 },
    source = [[
swimlane TB
  subgraph Intake
    collect[Collect request]
    validate[Validate details]
  end

  subgraph Review
    review[Review request]
    decide{Ready?}
  end

  subgraph Delivery
    schedule[Schedule work]
    complete[Complete work]
  end

  collect --> validate --> review --> decide
  decide -->|Yes| schedule --> complete
  decide -->|No| collect
]],
    drawing = [[
┌─ Intake ─────────────┐        ┌─ Review ───────────┐         ┌─ Delivery ────────┐
│                      │        │                    │         │                   │
│ ┌─────────────────┐  │        │                    │         │                   │
│ │ Collect request │  │        │                    │         │                   │
│ └────────┬────────┘  │        │                    │         │                   │
│          │ ▲         │        │                    │         │                   │
│          │ └─────────────┐    │                    │         │                   │
│          ▼           │   │    │                    │         │                   │
│ ┌──────────────────┐ │   │    │                    │         │                   │
│ │ Validate details │ │   No   │                    │         │                   │
│ └────────┬─────────┘ │   │    │                    │         │                   │
│          │           │   │    │                    │         │                   │
│          └───────────────│──────────────┐          │         │                   │
│                      │   │    │         ▼          │         │                   │
│                      │   │    │ ┌────────────────┐ │         │                   │
│                      │   │    │ │ Review request │ │         │                   │
│                      │   │    │ └───────┬────────┘ │         │                   │
│                      │   │    │         │          │         │                   │
│                      │   └────────────┐ │          │         │                   │
│                      │        │       │ ▼          │         │                   │
│                      │        │   ╱───┴────╲       │         │                   │
│                      │        │   < Ready? >       │         │                   │
│                      │        │   ╲───┬────╱       │         │                   │
│                      │        │       └─────────────────┐    │                   │
│                      │        │                    │    │    │                   │
│                      │        │                    │   Yes   │                   │
│                      │        │                    │    └──────────────┐         │
│                      │        │                    │         │         ▼         │
│                      │        │                    │         │ ┌───────────────┐ │
│                      │        │                    │         │ │ Schedule work │ │
│                      │        │                    │         │ └───────┬───────┘ │
│                      │        │                    │         │         │         │
│                      │        │                    │         │         ▼         │
│                      │        │                    │         │ ┌───────────────┐ │
│                      │        │                    │         │ │ Complete work │ │
│                      │        │                    │         │ └───────────────┘ │
│                      │        │                    │         │                   │
└──────────────────────┘        └────────────────────┘         └───────────────────┘
]],
  },
  {
    name = "swimlane example 12",
    docs = { type = "swimlane", example = 12 },
    source = [[
swimlane LR
  subgraph ops [Operations]
    intake[Receive request]
    plan[Plan work]
  end

  subgraph legal [Legal]
    review[Review contract]
  end

  intake --> plan --> review

  classDef attention fill:#fff2cc,stroke:#d6a500,color:#111;
  class review attention;
]],
    drawing = [[
┌─ Operations ──────────────────────────────────────────────┐
│                                                           │
│ ┌─────────────────┐   ┌───────────┐                       │
│ │ Receive request ├──►│ Plan work ├─┐                     │
│ └─────────────────┘   └───────────┘ │                     │
│                                     │                     │
└─────────────────────────────────────│─────────────────────┘
                                      │
┌─ Legal ─────────────────────────────│─────────────────────┐
│                                     │                     │
│                                     │ ┌─────────────────┐ │
│                                     └►│ Review contract │ │
│                                       └─────────────────┘ │
│                                                           │
└───────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "swimlane example 13",
    docs = { type = "swimlane", example = 13 },
    source = [[
swimlane LR
  subgraph Support
    classify{Can support solve it?}
    respond[Respond to customer]
  end

  subgraph Product
    prioritize[Prioritize fix]
  end

  subgraph Engineering
    implement[Implement fix]
  end

  classify -->|Yes| respond
  classify -->|No| prioritize --> implement --> respond
]],
    drawing = [[
┌─ Support ───────────────────────────────────────────────────────────────────────────────────────────┐
│                                                                                                     │
│ ╱───────────────────────╲                                                   ┌─────────────────────┐ │
│ < Can support solve it? >─┬────────────── Yes ────────────────────────────┬►│ Respond to customer │ │
│ ╲───────────────────────╱ │                                               │ └─────────────────────┘ │
│                           │                                               │                         │
└───────────────────────────│───────────────────────────────────────────────│─────────────────────────┘
                            │                                               │
                            └─ No ─┐                                        │
                                   │                                        │
┌─ Product ────────────────────────│────────────────────────────────────────│─────────────────────────┐
│                                  │                                        │                         │
│                                  │ ┌────────────────┐                     │                         │
│                                  └►│ Prioritize fix ├─┐                   │                         │
│                                    └────────────────┘ │                   │                         │
│                                                       │                   │                         │
└───────────────────────────────────────────────────────│───────────────────│─────────────────────────┘
                                                        │                   │
┌─ Engineering ─────────────────────────────────────────│───────────────────│─────────────────────────┐
│                                                       │                   │                         │
│                                                       │ ┌───────────────┐ │                         │
│                                                       └►│ Implement fix ├─┘                         │
│                                                         └───────────────┘                           │
│                                                                                                     │
└─────────────────────────────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "a handoff over a lane, top-down",
    source = [[
swimlane TB
  subgraph one [First]
    a[Ask] --> b[Wait]
  end
  subgraph two [Second]
    c[Work] --> d[Rest]
  end
  subgraph three [Third]
    e[Answer]
  end
  a -->|skip| e
  a --> c
  e --> b
]],
    drawing = [[
┌─ First ──┐          ┌─ Second ─┐   ┌─ Third ────┐
│          │          │          │   │            │
│ ┌─────┐  │          │          │   │            │
│ │ Ask │  │          │          │   │            │
│ └──┬──┘  │          │          │   │            │
│    ├──────────┬──────────┐     │   │            │
│    │     │    │     │    ▼     │   │            │
│    │     │    │     │ ┌──────┐ │   │            │
│    │     │   skip   │ │ Work │ │   │            │
│    │     │    │     │ └──┬───┘ │   │            │
│    │     │    └──────────│───────────────┐      │
│    │     │          │    ▼     │   │     ▼      │
│    │     │          │ ┌──────┐ │   │ ┌────────┐ │
│    │     │          │ │ Rest │ │   │ │ Answer │ │
│    │     │          │ └──────┘ │   │ └───┬────┘ │
│    ├─────────────────────────────────────┘      │
│    ▼     │          │          │   │            │
│ ┌──────┐ │          │          │   │            │
│ │ Wait │ │          │          │   │            │
│ └──────┘ │          │          │   │            │
│          │          │          │   │            │
└──────────┘          └──────────┘   └────────────┘
]],
  },
  {
    name = "lanes with a frame, a shared node, an empty lane and a node in none, bottom-up",
    source = [[
swimlane-beta BT
  subgraph shop [Shop]
    subgraph desk [Desk]
      take[Take order]
    end
    take --> pay{Paid?}
  end
  subgraph gone [Not drawn]
    pay
  end
  subgraph store [Store]
    pack[(Pack)]
  end
  pay -->|yes| pack
  pack -.-> courier
]],
    drawing = [[
┌─ Shop ─────────────┐         ┌─ Store ──┐
│                    │         │          │
│                    │         │          │   ┌─────────┐
│                    │         │          │   │ courier │
│                    │         │          │   └─────────┘
│                    │         │          │        ▲
│                    │         │    ┌┄┄┄┄┄┄┄┄┄┄┄┄┄┄┘
│                    │         │ ╭──┴───╮ │
│                    │         │ ├──────┤ │
│                    │         │ │ Pack │ │
│                    │         │ ╰──────╯ │
│                    │         │    ▲     │
│                    │    ┌─────────┘     │
│                    │   yes   │          │
│                    │    │    │          │
│         ┌───────────────┘    │          │
│     ╱───┴───╲      │         │          │
│     < Paid? >      │         │          │
│     ╲───────╱      │         │          │
│         ▲          │         │          │
│         │          │         │          │
│ ┌───────│─ Desk ─┐ │         │          │
│ │       │        │ │         │          │
│ │ ┌─────┴──────┐ │ │         │          │
│ │ │ Take order │ │ │         │          │
│ │ └────────────┘ │ │         │          │
│ │                │ │         │          │
│ └────────────────┘ │         │          │
│                    │         │          │
└────────────────────┘         └──────────┘
]],
  },
  {
    name = "lanes, right to left",
    source = [[
swimlane RL
  subgraph Client
    send --> read
  end
  subgraph Server
    work --> work
  end
  send ==> work -->|reply| read
]],
    drawing = [[
┌─ Client ─────────────────────────────────┐
│                                          │
│ ┌──────┐                        ┌──────┐ │
│ │ read │◄┬──────────────────────┤ send │ │
│ └──────┘ │                    ┏━┤      │ │
│          │                    ┃ └──────┘ │
│          │                    ┃          │
└──────────│────────────────────┃──────────┘
           │                    ┃
           └─ reply ─┐          ┃
                     │          ┃
┌─ Server ───────────│──────────┃──────────┐
│                    │          ┃          │
│                    │ ┌──────┐ ┃          │
│                    └─┤ work │◄┛          │
│                      └────┬─┘            │
│                         ▲ │              │
│                         └─┘              │
│                                          │
└──────────────────────────────────────────┘
]],
  },
  {
    name = "agentflow example 1",
    docs = { type = "agentflow", example = 1 },
    source = [[
agentflow TB
  flow reviewer["Review Agent"]
    changes["Gather changes"]@{ shape: input }
    analyse["Analyse diff"]@{ shape: task }
    lint["run_linter"]@{ shape: tool }
    ok["Clean?"]@{ shape: decision }

    changes --> analyse --> lint --> ok
  end
]],
    drawing = [[
┌─ Review Agent ─────┐
│                    │
│ ╭────────────────╮ │
│ ( Gather changes ) │
│ ╰───────┬────────╯ │
│         │          │
│         ▼          │
│  ╭──────────────╮  │
│  │ Analyse diff │  │
│  ╰──────┬───────╯  │
│         │          │
│         ▼          │
│  ┌┬────────────┬┐  │
│  ││ run_linter ││  │
│  └┴─────┬──────┴┘  │
│         │          │
│         ▼          │
│     ╱────────╲     │
│     < Clean? >     │
│     ╲────────╱     │
│                    │
└────────────────────┘
]],
  },
  {
    name = "agentflow example 2",
    docs = { type = "agentflow", example = 2 },
    source = [[
agentflow LR
  brief["Brief"]@{ shape: input }
  draft["Draft copy"]@{ shape: task }
  spellcheck["spell_check"]@{ shape: tool }
  guide["Style guide"]@{ shape: refdoc }
  publish["Publish"]@{ shape: action }

  brief --> draft --> spellcheck --> publish
  draft -.- guide
]],
    drawing = [[
╭───────╮   ╭────────────╮   ┌┬─────────────┬┐    ╱───────╲
( Brief )──►│ Draft copy ├──►││ spell_check │├──►< Publish >
╰───────╯   │            ├┄┐ └┴─────────────┴┘    ╲───────╱
            ╰────────────╯ ┆
                           ┆  ╭─────────────╮
                           ┆  ├─────────────┤
                           └┄┄┤ Style guide │
                              │             │
                              ╰─────────────╯
]],
  },
  {
    name = "agentflow example 3",
    docs = { type = "agentflow", example = 3 },
    source = [[
agentflow TB
  check["Tests pass?"]@{ shape: decision }
  ship["Ship it"]@{ shape: action }
  fix["Fix the build"]@{ shape: task }
  logs["Build logs"]@{ shape: refdoc }

  check -- yes --> ship
  check -- no --> fix
  fix --x check
  fix -.- logs
]],
    drawing = [[
      ╱─────────────╲
      < Tests pass? >
      ╲──────┬──────╱
             │ ×
             │ └──────────┐
     ┌───────┴───────┐    │
     │               │    │
    yes              no   │
     │               │    │
     │               └┐ ┌─┘
     ▼                ▼ │
 ╱───────╲    ╭─────────┴─────╮
< Ship it >   │ Fix the build │
 ╲───────╱    ╰───────┬───────╯
                      ┆
                      ┆
                ╭─────┴──────╮
                ├────────────┤
                │ Build logs │
                ╰────────────╯
]],
  },
  {
    name = "agentflow example 4",
    docs = { type = "agentflow", example = 4 },
    source = [[
agentflow TB
  flow team["Content Team"]
    flow researcher["Researcher"]
      gather["Gather sources"]@{ shape: task }
    end

    flow writer["Writer"]
      compose["Compose draft"]@{ shape: task }
    end

    researcher --> writer
  end
]],
    drawing = [[
┌─ Content Team ─────────┐
│                        │
│ ┌─ Researcher ───────┐ │
│ │                    │ │
│ │ ╭────────────────╮ │ │
│ │ │ Gather sources │ │ │
│ │ ╰────────────────╯ │ │
│ │                    │ │
│ └─────────┬──────────┘ │
│           │            │
│           ▼            │
│ ┌─────────── Writer ─┐ │
│ │                    │ │
│ │ ╭───────────────╮  │ │
│ │ │ Compose draft │  │ │
│ │ ╰───────────────╯  │ │
│ │                    │ │
│ └────────────────────┘ │
│                        │
└────────────────────────┘
]],
  },
  {
    name = "agentflow example 5",
    docs = { type = "agentflow", example = 5 },
    source = [[
agentflow TB
  global
    corpus["Shared corpus"]@{ shape: refdoc }
  end

  flow summariser["Summariser"]
    summarise["Summarise"]@{ shape: task }
    summarise -.- corpus
  end

  flow indexer["Indexer"]
    index["Build index"]@{ shape: task }
    index -.- corpus
  end
]],
    drawing = [[
┌─ Summariser ──┐   ┌─ Indexer ───────┐
│               │   │                 │
│ ╭───────────╮ │   │ ╭─────────────╮ │
│ │ Summarise │ │   │ │ Build index │ │
│ ╰─────┬─────╯ │   │ ╰──────┬──────╯ │
│       ┆       │   │        ┆        │
└───────┆───────┘   └────────┆────────┘
        └┄┄┄┄┄┄┄┄┄┬┄┄┄┄┄┄┄┄┄┄┘
                  ┆
          ╭───────┴───────╮
          ├───────────────┤
          │ Shared corpus │
          ╰───────────────╯
]],
  },
  {
    name = "agentflow example 6",
    docs = { type = "agentflow", example = 6 },
    source = [[
agentflow TB
  flow intake["Intake"]
    receive["Receive request"]@{ shape: input }
  end

  flow processing["Processing"]
    validate["Validate"]@{ shape: task }
    enrich["Enrich"]@{ shape: task }
    validate --> enrich
  end
  processing@{ view: "collapsed" }

  flow output["Output"]
    publish["Publish"]@{ shape: action }
  end

  receive --> validate
  enrich --> publish
]],
    drawing = [[
┌─ Intake ────────────┐
│                     │
│ ╭─────────────────╮ │
│ ( Receive request ) │
│ ╰────────┬────────╯ │
│          │          │
└──────────│──────────┘
           │
           ▼
     ┌────────────┐
     │ Processing │
     └─────┬──────┘
           │
           │
    ┌──────│─ Output ─┐
    │      ▼          │
    │  ╱───────╲      │
    │ < Publish >     │
    │  ╲───────╱      │
    │                 │
    └─────────────────┘
]],
  },
  {
    name = "agentflow example 7",
    docs = { type = "agentflow", example = 7 },
    source = [[
agentflow LR
  connector github["GitHub API"]
  github@{ protocol: "http", endpoint: "https://api.github.com" }

  title["Issue title"]@{ shape: input }
  create["create_issue"]@{ shape: tool, connectorRef: "github.create_issue" }

  title --> create
]],
    drawing = [[
╭────────────╮
│ GitHub API │
╰────────────╯

╭─────────────╮   ┌┬──────────────┬┐
( Issue title )──►││ create_issue ││
╰─────────────╯   └┴──────────────┴┘
]],
  },
  {
    name = "agentflow example 8",
    docs = { type = "agentflow", example = 8 },
    source = [[
agentflow TB
  connector llm["LLM API"]
  llm@{ protocol: "http", endpoint: "https://api.example.com/chat" }

  flow coffee_team["Coffee Team"]
    city["city"]@{ shape: input, value: "Stockholm" }

    flow researcher["Researcher"]
      research["research_location"]@{ shape: tool, params: "city :: String", returns: "Report" }
      write["write_copy"]@{ shape: tool, connectorRef: "llm.chat", returns: "CoffeeCopy" }
      city --> research --> write
    end
    researcher@{ instruction: "Research the city and draft English coffee copy citing sources." }

    flow designer["Designer"]
      render["generate_html"]@{ shape: tool, connectorRef: "llm.chat", returns: "String" }
      brand["Nordic Brand Guide"]@{ shape: refdoc }
      render -.- brand
    end

    researcher --> designer
  end
]],
    drawing = [[
              ┌─ Coffee Team ───────────────┐
              │                             │
              │ ┌─ Researcher ────────────┐ │
              │ │                         │ │
╭─────────╮   │ │ ╭──────╮                │ │
│ LLM API │   │ │ ( city )                │ │
╰─────────╯   │ │ ╰──┬───╯                │ │
              │ │    └───────┐            │ │
              │ │            ▼            │ │
              │ │ ┌┬───────────────────┬┐ │ │
              │ │ ││ research_location ││ │ │
              │ │ └┴─────────┬─────────┴┘ │ │
              │ │        ┌───┘            │ │
              │ │        ▼                │ │
              │ │ ┌┬────────────┬┐        │ │
              │ │ ││ write_copy ││        │ │
              │ │ └┴────────────┴┘        │ │
              │ │                         │ │
              │ └────────┬────────────────┘ │
              │          └─┐                │
              │            ▼                │
              │ ┌──────────── Designer ──┐  │
              │ │                        │  │
              │ │ ┌┬───────────────┬┐    │  │
              │ │ ││ generate_html ││    │  │
              │ │ └┴───────┬───────┴┘    │  │
              │ │          └┐            │  │
              │ │           ┆            │  │
              │ │ ╭─────────┴──────────╮ │  │
              │ │ ├────────────────────┤ │  │
              │ │ │ Nordic Brand Guide │ │  │
              │ │ ╰────────────────────╯ │  │
              │ │                        │  │
              │ └────────────────────────┘  │
              │                             │
              └─────────────────────────────┘
]],
  },
  {
    name = "agentflow example 9",
    docs = { type = "agentflow", example = 9 },
    source = [[
---
config:
  agentflow:
    nodeSpacing: 70
    rankSpacing: 70
---
agentflow TB
  a["A"] --> b["B"]
]],
    drawing = [[
╭───╮
│ A │
╰─┬─╯
  │
  ▼
╭───╮
│ B │
╰───╯
]],
  },
  {
    name = "agentflow example 10",
    docs = { type = "agentflow", example = 10 },
    source = [[
---
config:
  layout: elk
---
agentflow TB
  flow tools["Tools"]
    a["a"]@{ shape: tool }
    b["b"]@{ shape: tool }
  end
]],
    drawing = [[
┌─ Tools ───────────┐
│                   │
│ ┌┬───┬┐   ┌┬───┬┐ │
│ ││ a ││   ││ b ││ │
│ └┴───┴┘   └┴───┴┘ │
│                   │
└───────────────────┘
]],
  },
  {
    name = "an agentflow with a collapsed container, a global node, a connector and a failure",
    source = [[
agentflow LR
  connector tickets["Ticket API"]@{ protocol: "http" }
  global
    policy["Policy"]@{ shape: refdoc }
  end
  flow triage["Triage"]
    ticket["Ticket"]@{ shape: input } --> urgent{"Urgent?"}
  end
  flow desk["Desk"]@{ view: collapsed }
    draft["Draft"]@{ shape: task } --> send["send"]@{ shape: tool }
    draft -.- policy
  end
  urgent -- no --> draft
  urgent --x close["Close"]@{ shape: action }
]],
    drawing = [[
  ╭────────────╮
  │ Ticket API │
  ╰────────────╯

┌─ Triage ─────────────────────┐
│                              │
│   ╭────────╮     ╱─────────╲ │    ╱─────╲
│   ( Ticket )────►< Urgent? >────×< Close >
│   ╰────────╯     <         >───┐  ╲─────╱               ╭────────╮
│                  ╲─────────╱ │ │             ┌──────┐   ├────────┤
│                              │ └─── no ─────►│ Desk ├┄┄┄┤ Policy │
└──────────────────────────────┘               └──────┘   │        │
                                                          ╰────────╯
]],
  },
  {
    name = "an agentflow with nested containers and metadata on several lines, bottom-up",
    source = [[
agentflow BT
  flow team["Team"]
    flow writer["Writer"]
      write@{
        shape: tool
        label: "write_copy"
        params: "city :: String"
      }
    end
    flow editor["Editor"]
      edit["Edit"] --x drop["Drop"]
    end
    writer -->|draft| editor
  end
  classDef hot fill:#f96
  class write hot
]],
    drawing = [[
┌─ Team ────────────────┐
│                       │
│     ┌─ Editor ─┐      │
│     │          │      │
│     │ ╭──────╮ │      │
│     │ │ Drop │ │      │
│     │ ╰──────╯ │      │
│     │    ×     │      │
│     │    │     │      │
│     │ ╭──┴───╮ │      │
│     │ │ Edit │ │      │
│     │ ╰──────╯ │      │
│     │          │      │
│     └──────────┘      │
│          ▲            │
│          │            │
│        draft          │
│          │            │
│          │            │
│ ┌────────┴─ Writer ─┐ │
│ │                   │ │
│ │ ┌┬────────────┬┐  │ │
│ │ ││ write_copy ││  │ │
│ │ └┴────────────┴┘  │ │
│ │                   │ │
│ └───────────────────┘ │
│                       │
└───────────────────────┘
]],
  },
  {
    name = "state example 1",
    docs = { type = "state", example = 1 },
    source = [[
---
title: Simple sample
---
stateDiagram
    [*] --> Still
    Still --> [*]

    Still --> Moving
    Moving --> Still
    Moving --> Crash
    Crash --> [*]
]],
    drawing = [[
 Simple sample
    ●
    │
    ▼
╭───────╮
│ Still │
╰─────┬─╯
    ▲ │
    │ ├───────┐
    └─│─┐     │
      ▼ │     │
  ╭─────┴──╮  │
  │ Moving │  │
  ╰───┬────╯  │
      │       │
      ▼       │
  ╭───────╮   │
  │ Crash │   │
  ╰───┬───╯   │
      ├───────┘
      ▼
      ◉
]],
  },
  {
    name = "state example 2",
    docs = { type = "state", example = 2 },
    source = [[
stateDiagram
    stateId
]],
    drawing = [[
╭─────────╮
│ stateId │
╰─────────╯
]],
  },
  {
    name = "state example 3",
    docs = { type = "state", example = 3 },
    source = [[
stateDiagram
    state "This is a state description" as s2
]],
    drawing = [[
╭─────────────────────────────╮
│ This is a state description │
╰─────────────────────────────╯
]],
  },
  {
    name = "state example 4",
    docs = { type = "state", example = 4 },
    source = [[
stateDiagram
    s2 : This is a state description
]],
    drawing = [[
╭─────────────────────────────╮
│ This is a state description │
╰─────────────────────────────╯
]],
  },
  {
    name = "state example 5",
    docs = { type = "state", example = 5 },
    source = [[
stateDiagram
    s1 --> s2
]],
    drawing = [[
╭────╮
│ s1 │
╰─┬──╯
  │
  ▼
╭────╮
│ s2 │
╰────╯
]],
  },
  {
    name = "state example 6",
    docs = { type = "state", example = 6 },
    source = [[
stateDiagram
    s1 --> s2: A transition
]],
    drawing = [[
    ╭────╮
    │ s1 │
    ╰─┬──╯
      │
      │
 A transition
      │
      ▼
    ╭────╮
    │ s2 │
    ╰────╯
]],
  },
  {
    name = "state example 7",
    docs = { type = "state", example = 7 },
    source = [[
stateDiagram
    [*] --> s1
    s1 --> [*]
]],
    drawing = [[
  ●
  │
  ▼
╭────╮
│ s1 │
╰─┬──╯
  │
  ▼
  ◉
]],
  },
  {
    name = "state example 8",
    docs = { type = "state", example = 8 },
    source = [[
stateDiagram
    [*] --> First
    state First {
        [*] --> second
        second --> [*]
    }

    [*] --> NamedComposite
    NamedComposite: Another Composite
    state NamedComposite {
        [*] --> namedSimple
        namedSimple --> [*]
        namedSimple: Another simple
    }
]],
    drawing = [[
                  ●
      ┌───────────┴───────────┐
      ▼                       ▼
┌─────── First ─┐   ┌─────────── Another Composite ─┐
│               │   │                               │
│     ●         │   │         ●                     │
│     │         │   │         │                     │
│     ▼         │   │         ▼                     │
│ ╭────────╮    │   │ ╭────────────────╮            │
│ │ second │    │   │ │ Another simple │            │
│ ╰───┬────╯    │   │ ╰───────┬────────╯            │
│     │         │   │         │                     │
│     ▼         │   │         ▼                     │
│     ◉         │   │         ◉                     │
│               │   │                               │
└───────────────┘   └───────────────────────────────┘
]],
  },
  {
    name = "state example 9",
    docs = { type = "state", example = 9 },
    source = [[
stateDiagram
    [*] --> First

    state First {
        [*] --> Second

        state Second {
            [*] --> second
            second --> Third

            state Third {
                [*] --> third
                third --> [*]
            }
        }
    }
]],
    drawing = [[
        ●
        │
        ▼
┌───────── First ───────┐
│                       │
│       ●               │
│       │               │
│       ▼               │
│ ┌─────── Second ────┐ │
│ │                   │ │
│ │     ●             │ │
│ │     │             │ │
│ │     ▼             │ │
│ │ ╭────────╮        │ │
│ │ │ second │        │ │
│ │ ╰───┬────╯        │ │
│ │     └─┐           │ │
│ │       ▼           │ │
│ │ ┌─────── Third ─┐ │ │
│ │ │               │ │ │
│ │ │     ●         │ │ │
│ │ │     │         │ │ │
│ │ │     ▼         │ │ │
│ │ │ ╭───────╮     │ │ │
│ │ │ │ third │     │ │ │
│ │ │ ╰───┬───╯     │ │ │
│ │ │     │         │ │ │
│ │ │     ▼         │ │ │
│ │ │     ◉         │ │ │
│ │ │               │ │ │
│ │ └───────────────┘ │ │
│ │                   │ │
│ └───────────────────┘ │
│                       │
└───────────────────────┘
]],
  },
  {
    name = "state example 10",
    docs = { type = "state", example = 10 },
    source = [[
stateDiagram
    [*] --> First
    First --> Second
    First --> Third

    state First {
        [*] --> fir
        fir --> [*]
    }
    state Second {
        [*] --> sec
        sec --> [*]
    }
    state Third {
        [*] --> thi
        thi --> [*]
    }
]],
    drawing = [[
            ●
            │
            ▼
       ┌────── First ─┐
       │              │
       │    ●         │
       │    │         │
       │    ▼         │
       │ ╭─────╮      │
       │ │ fir │      │
       │ ╰──┬──╯      │
       │    │         │
       │    ▼         │
       │    ◉         │
       │              │
       └────┬─────────┘
     ┌──────┴────────────┐
     ▼                   ▼
┌────── Second ─┐   ┌────── Third ─┐
│               │   │              │
│    ●          │   │    ●         │
│    │          │   │    │         │
│    ▼          │   │    ▼         │
│ ╭─────╮       │   │ ╭─────╮      │
│ │ sec │       │   │ │ thi │      │
│ ╰──┬──╯       │   │ ╰──┬──╯      │
│    │          │   │    │         │
│    ▼          │   │    ▼         │
│    ◉          │   │    ◉         │
│               │   │              │
└───────────────┘   └──────────────┘
]],
  },
  {
    name = "state example 11",
    docs = { type = "state", example = 11 },
    source = [[
stateDiagram
    state if_state <<choice>>
    [*] --> IsPositive
    IsPositive --> if_state
    if_state --> False: if n < 0
    if_state --> True : if n >= 0
]],
    drawing = [[
          ●
          │
          ▼
    ╭────────────╮
    │ IsPositive │
    ╰─────┬──────╯
          │
          ▼
        ╱───╲
        <   >
        ╲─┬─╱
    ┌─────┴──────┐
    │            │
 if n < 0    if n >= 0
    │            │
    ▼            ▼
╭───────╮     ╭──────╮
│ False │     │ True │
╰───────╯     ╰──────╯
]],
  },
  {
    name = "state example 12",
    docs = { type = "state", example = 12 },
    source = [[
stateDiagram
 state fork_state <<fork>>
   [*] --> fork_state
   fork_state --> State2
   fork_state --> State3

   state join_state <<join>>
   State2 --> join_state
   State3 --> join_state
   join_state --> State4
   State4 --> [*]
]],
    drawing = [[
          ●
          │
          ▼
       ━━━━━━━
    ┌─────┴──────┐
    ▼            ▼
╭────────╮   ╭────────╮
│ State2 │   │ State3 │
╰───┬────╯   ╰───┬────╯
    └─────┬──────┘
          ▼
       ━━━━━━━
          │
          ▼
      ╭────────╮
      │ State4 │
      ╰───┬────╯
          │
          ▼
          ◉
]],
  },
  {
    name = "state example 13",
    docs = { type = "state", example = 13 },
    source = [[
stateDiagram
    State1: The state with a note
    note right of State1
        Important information! You can write
        notes.
    end note
    State1 --> State2
    note left of State2 : This is the note to the left.
]],
    drawing = [[
                           ╭───────────────────────╮  ┌──────────────────────────────────────┐
                           │ The state with a note │┄┄│ Important information! You can write │
                           ╰───────────┬───────────╯  │ notes.                               │
                                       │              └──────────────────────────────────────┘
                                       │
                                       ▼
┌───────────────────────────────┐  ╭────────╮
│ This is the note to the left. │┄┄│ State2 │
└───────────────────────────────┘  ╰────────╯
]],
  },
  {
    name = "state example 14",
    docs = { type = "state", example = 14 },
    source = [[
stateDiagram
    [*] --> Active

    state Active {
        [*] --> NumLockOff
        NumLockOff --> NumLockOn : EvNumLockPressed
        NumLockOn --> NumLockOff : EvNumLockPressed
        --
        [*] --> CapsLockOff
        CapsLockOff --> CapsLockOn : EvCapsLockPressed
        CapsLockOn --> CapsLockOff : EvCapsLockPressed
        --
        [*] --> ScrollLockOff
        ScrollLockOff --> ScrollLockOn : EvScrollLockPressed
        ScrollLockOn --> ScrollLockOff : EvScrollLockPressed
    }
]],
    drawing = [[
        ●
        │
        ▼
┌───────── Active ─────────────────────────────────────────────────────────────────────────────────────────────────────────────────┐
│                                        ┆                                          ┆                                              │
│       ●                                ┆        ●                                 ┆         ●                                    │
│       │                                ┆        │                                 ┆         │                                    │
│       ▼                                ┆        ▼                                 ┆         ▼                                    │
│ ╭────────────╮                         ┆ ╭─────────────╮                          ┆ ╭───────────────╮                            │
│ │ NumLockOff │                         ┆ │ CapsLockOff │                          ┆ │ ScrollLockOff │                            │
│ ╰─────┬──────╯                         ┆ ╰──────┬──────╯                          ┆ ╰───────┬───────╯                            │
│       │ ▲                              ┆        │ ▲                               ┆         │ ▲                                  │
│       │ └───────────────────┐          ┆        │ └────────────────────┐          ┆         │ └──────────────────────┐           │
│       └─┐                   │          ┆        └─┐                    │          ┆         └─┐                      │           │
│         │                   │          ┆          │                    │          ┆           │                      │           │
│  EvNumLockPressed    EvNumLockPressed  ┆  EvCapsLockPressed    EvCapsLockPressed  ┆  EvScrollLockPressed    EvScrollLockPressed  │
│         │                   │          ┆          │                    │          ┆           │                      │           │
│       ┌─┘                   │          ┆        ┌─┘                    │          ┆         ┌─┘                      │           │
│       │ ┌───────────────────┘          ┆        │ ┌────────────────────┘          ┆         │ ┌──────────────────────┘           │
│       ▼ │                              ┆        ▼ │                               ┆         ▼ │                                  │
│ ╭───────┴───╮                          ┆  ╭───────┴────╮                          ┆  ╭────────┴─────╮                            │
│ │ NumLockOn │                          ┆  │ CapsLockOn │                          ┆  │ ScrollLockOn │                            │
│ ╰───────────╯                          ┆  ╰────────────╯                          ┆  ╰──────────────╯                            │
│                                        ┆                                          ┆                                              │
└──────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "state example 15",
    docs = { type = "state", example = 15 },
    source = [[
stateDiagram
    direction LR
    [*] --> A
    A --> B
    B --> C
    state B {
      direction LR
      a --> b
    }
    B --> D
]],
    drawing = [[
            ┌─ B ───────────┐   ╭───╮
            │               │ ┌►│ C │
    ╭───╮   │ ╭───╮   ╭───╮ │ │ ╰───╯
●──►│ A ├──►│ │ a ├──►│ b │ ├─┤
    ╰───╯   │ ╰───╯   ╰───╯ │ │ ╭───╮
            │               │ └►│ D │
            └───────────────┘   ╰───╯
]],
  },
  {
    name = "state example 16",
    docs = { type = "state", example = 16 },
    source = [[
stateDiagram
    [*] --> Still
    Still --> [*]
%% this is a comment
    Still --> Moving
    Moving --> Still %% another comment
    Moving --> Crash
    Crash --> [*]
]],
    drawing = [[
    ●
    │
    ▼
╭───────╮
│ Still │
╰─────┬─╯
    ▲ │
    │ ├───────┐
    └─│─┐     │
      ▼ │     │
  ╭─────┴──╮  │
  │ Moving │  │
  ╰───┬────╯  │
      │       │
      ▼       │
  ╭───────╮   │
  │ Crash │   │
  ╰───┬───╯   │
      ├───────┘
      ▼
      ◉
]],
  },
  {
    name = "state example 17",
    docs = { type = "state", example = 17 },
    source = [[
stateDiagram
direction TB

accTitle: This is the accessible title
accDescr: This is an accessible description

classDef notMoving fill:white
classDef movement font-style:italic
classDef badBadEvent fill:#f00,color:white,font-weight:bold,stroke-width:2px,stroke:yellow

[*]--> Still
Still --> [*]
Still --> Moving
Moving --> Still
Moving --> Crash
Crash --> [*]

class Still notMoving
class Moving, Crash movement
class Crash badBadEvent
]],
    drawing = [[
    ●
    │
    ▼
╭───────╮
│ Still │
╰─────┬─╯
    ▲ │
    │ ├───────┐
    └─│─┐     │
      ▼ │     │
  ╭─────┴──╮  │
  │ Moving │  │
  ╰───┬────╯  │
      │       │
      ▼       │
  ╭───────╮   │
  │ Crash │   │
  ╰───┬───╯   │
      ├───────┘
      ▼
      ◉
]],
  },
  {
    name = "state example 18",
    docs = { type = "state", example = 18 },
    source = [[
stateDiagram
   direction TB

   accTitle: This is the accessible title
   accDescr: This is an accessible description

   classDef notMoving fill:white
   classDef movement font-style:italic;
   classDef badBadEvent fill:#f00,color:white,font-weight:bold,stroke-width:2px,stroke:yellow

   [*] --> Still:::notMoving
   Still --> [*]
   Still --> Moving:::movement
   Moving --> Still
   Moving --> Crash:::movement
   Crash:::badBadEvent --> [*]
]],
    drawing = [[
    ●
    │
    ▼
╭───────╮
│ Still │
╰─────┬─╯
    ▲ │
    │ ├───────┐
    └─│─┐     │
      ▼ │     │
  ╭─────┴──╮  │
  │ Moving │  │
  ╰───┬────╯  │
      │       │
      ▼       │
  ╭───────╮   │
  │ Crash │   │
  ╰───┬───╯   │
      ├───────┘
      ▼
      ◉
]],
  },
  {
    name = "state example 19",
    docs = { type = "state", example = 19 },
    source = [[
stateDiagram
    classDef yourState font-style:italic,font-weight:bold,fill:white

    yswsii: Your state with spaces in it
    [*] --> yswsii:::yourState
    [*] --> SomeOtherState
    SomeOtherState --> YetAnotherState
    yswsii --> YetAnotherState
    YetAnotherState --> [*]
]],
    drawing = [[
                             ●
               ┌─────────────┴─────────────┐
               ▼                           ▼
╭──────────────────────────────╮   ╭────────────────╮
│ Your state with spaces in it │   │ SomeOtherState │
╰──────────────┬───────────────╯   ╰───────┬────────╯
               └─────────────┬─────────────┘
                             ▼
                    ╭─────────────────╮
                    │ YetAnotherState │
                    ╰────────┬────────╯
                             │
                             ▼
                             ◉
]],
  },
  {
    name = "state diagram with a self-transition and a labelled one",
    source = [[
stateDiagram-v2
    [*] --> Idle
    Idle --> Idle : tick
    Idle --> Running : start
    Running --> Done
    Done --> [*]
]],
    drawing = [[
     ●
     │
     ▼
  ╭──────╮
  │      ├──┐
  │ Idle │ tick
  │      │◄─┘
  ╰──┬───╯
     │
     │
   start
     │
     ▼
╭─────────╮
│ Running │
╰────┬────╯
     │
     ▼
  ╭──────╮
  │ Done │
  ╰──┬───╯
     │
     ▼
     ◉
]],
  },
  {
    name = "state diagram with a transition into a composite state nested two deep",
    source = [[
stateDiagram-v2
    [*] --> Off
    Off --> Warm
    state On {
        [*] --> Heating
        state Heating {
            [*] --> Cold
            Cold --> Warm
            Warm --> [*]
        }
        Heating --> [*]
    }
]],
    drawing = [[
          ┌─ On ───────────────┐
          │                    │
   ●      │      ●             │
   │      │      │             │
   │      │      ▼             │
   │      │ ┌────── Heating ─┐ │
   ▼      │ │                │ │
╭─────╮   │ │                │ │
│ Off │   │ │    ●           │ │
╰──┬──╯   │ │    │           │ │
   │      │ │    │           │ │
   │      │ │    ▼           │ │
   │      │ │ ╭──────╮       │ │
   │      │ │ │ Cold │       │ │
   │      │ │ ╰──┬───╯       │ │
   └─────────────┤           │ │
          │ │    ▼           │ │
          │ │ ╭──────╮       │ │
          │ │ │ Warm │       │ │
          │ │ ╰──┬───╯       │ │
          │ │    │           │ │
          │ │    ▼           │ │
          │ │    ◉           │ │
          │ │                │ │
          │ └────┬───────────┘ │
          │      │             │
          │      ▼             │
          │      ◉             │
          │                    │
          └────────────────────┘
]],
  },
  {
    name = "state diagram from left to right with notes and a fork",
    source = [[
stateDiagram-v2
    direction LR
    [*] --> A
    A --> A : again
    A --> B
    note left of A : on the left
    note right of A
        on the right,
        two lines
    end note
    note left of B : beside B
    state f <<fork>>
    B --> f
    f --> C
    f --> D
]],
    drawing = [[
     ┌─────────────┐    ┌──────────┐
     │ on the left │    │ beside B │
     └─────────────┘    └──────────┘       ╭───╮
            ┆                ┆           ┌►│ C │
       ╭─────────╮         ╭───╮       ┃ │ ╰───╯
●─────►│    A    ├────────►│ B ├──────►┃─┤
       ╰┬────────╯         ╰───╯       ┃ │ ╭───╮
        │       ▲                        └►│ D │
        └ again ┘                          ╰───╯

    ┌───────────────┐
    │ on the right, │
    │ two lines     │
    └───────────────┘
]],
  },
  {
    name = "state diagram from left to right with regions and a choice",
    source = [[
stateDiagram-v2
    direction LR
    state Work {
        [*] --> Read
        Read --> [*]
        --
        [*] --> Write
        Write --> [*]
    }
    Work --> Check
    state Check <<choice>>
    Check --> Good : ok
    Check --> Bad : not ok
    Bad --> Read
]],
    drawing = [[
┌─ Work ────────────┐
│                   │                      ╭──────╮
│     ╭──────╮      │         ┌─── ok ────►│ Good │
│ ●──►│ Read ├───►◉ ├─┐ ╱───╲ │            ╰──────╯
│     │      │◄─┐   │ └►<   >─┤
│     ╰──────╯  │   │   ╲───╱ │            ╭─────╮
│               │   │         └─ not ok ──►│ Bad │
│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄│                    ┌─┤     │
│               │   │ ┌──────────────────┘ ╰─────╯
│     ╭───────╮ │   │ │
│ ●──►│ Write ├──►◉ │ │
│     ╰───────╯ │   │ │
│               │   │ │
└───────────────│───┘ │
                │     │
                └─────┘
]],
  },
  {
    name = "state diagram with notes that wrap",
    source = [[
stateDiagram-v2
    Draft --> Review
    note right of Draft : A sentence that is longer than forty cells breaks at its spaces,<br>and after a break
    note right of Review
        日本語の文章には空白がないので、どの文字の間でも改行できます。
        See https://example.com/a/long/path/without/any/spaces/in/it
        👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻x👩‍💻👩‍💻
    end note
]],
    drawing = [[
           ┌──────────────────────────────────────┐
╭───────╮  │ A sentence that is longer than forty │
│ Draft │┄┄│ cells breaks at its spaces,          │
╰───┬───╯  │ and after a break                    │
    │      └──────────────────────────────────────┘
    │
    │
    │       ┌──────────────────────────────────────────┐
    │       │ 日本語の文章には空白がないので、どの文字 │
    ▼       │ の間でも改行できます。                   │
╭────────╮  │ See                                      │
│ Review │┄┄│ https://example.com/a/long/path/without/ │
╰────────╯  │ any/spaces/in/it                         │
            │ 👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻x  │
            │ 👩‍💻👩‍💻                                     │
            └──────────────────────────────────────────┘
]],
  },
  {
    name = "class example 1",
    docs = { type = "class", example = 1 },
    source = [[
---
title: Animal example
---
classDiagram
    note "From Duck till Zebra"
    Animal <|-- Duck
    note for Duck "can fly<br>can swim<br>can dive<br>can help in debugging"
    Animal <|-- Fish
    Animal <|-- Zebra
    Animal : +int age
    Animal : +String gender
    Animal: +isMammal()
    Animal: +mate()
    class Duck{
        +String beakColor
        +swim()
        +quack()
    }
    class Fish{
        -int sizeInFeet
        -canEat()
    }
    class Zebra{
        +bool is_wild
        +run()
    }
]],
    drawing = [[
                                         Animal example
                                                    ┌────────────────┐
                                                    │     Animal     │
                                                    ├────────────────┤
                                                    │ +int age       │   ┌──────────────────────┐
                                                    │ +String gender │   │ From Duck till Zebra │
                                                    ├────────────────┤   └──────────────────────┘
                                                    │ +isMammal()    │
                                                    │ +mate()        │
                                                    └────────────────┘
                                                            △
                                     ┌──────────────────────┼────────────────────┐
                                     │                      │                    │
                           ┌─────────┴─────────┐   ┌────────┴────────┐   ┌───────┴───────┐
┌───────────────────────┐  │       Duck        │   │      Fish       │   │     Zebra     │
│ can fly               │  ├───────────────────┤   ├─────────────────┤   ├───────────────┤
│ can swim              │┄┄│ +String beakColor │   │ -int sizeInFeet │   │ +bool is_wild │
│ can dive              │  ├───────────────────┤   ├─────────────────┤   ├───────────────┤
│ can help in debugging │  │ +swim()           │   │ -canEat()       │   │ +run()        │
└───────────────────────┘  │ +quack()          │   └─────────────────┘   └───────────────┘
                           └───────────────────┘
]],
  },
  {
    name = "class example 2",
    docs = { type = "class", example = 2 },
    source = [[
---
title: Bank example
---
classDiagram
    class BankAccount
    BankAccount : +String owner
    BankAccount : +Bigdecimal balance
    BankAccount : +deposit(amount)
    BankAccount : +withdrawal(amount)

]],
    drawing = [[
     Bank example
┌─────────────────────┐
│     BankAccount     │
├─────────────────────┤
│ +String owner       │
│ +Bigdecimal balance │
├─────────────────────┤
│ +deposit(amount)    │
│ +withdrawal(amount) │
└─────────────────────┘
]],
  },
  {
    name = "class example 3",
    docs = { type = "class", example = 3 },
    source = [[
classDiagram
    class Animal
    Vehicle <|-- Car
]],
    drawing = [[
┌────────┐   ┌─────────┐
│ Animal │   │ Vehicle │
└────────┘   └─────────┘
                  △
                  │
               ┌──┴──┐
               │ Car │
               └─────┘
]],
  },
  {
    name = "class example 4",
    docs = { type = "class", example = 4 },
    source = [[
classDiagram
    class Animal["Animal with a label"]
    class Car["Car with *! symbols"]
    Animal --> Car
]],
    drawing = [[
┌─────────────────────┐
│ Animal with a label │
└──────────┬──────────┘
           │
           v
┌─────────────────────┐
│ Car with *! symbols │
└─────────────────────┘
]],
  },
  {
    name = "class example 5",
    docs = { type = "class", example = 5 },
    source = [[
classDiagram
    class `Animal Class!`
    class `Car Class`
    `Animal Class!` --> `Car Class`
]],
    drawing = [[
┌───────────────┐
│ Animal Class! │
└───────┬───────┘
        │
        v
  ┌───────────┐
  │ Car Class │
  └───────────┘
]],
  },
  {
    name = "class example 6",
    docs = { type = "class", example = 6 },
    source = [[
classDiagram
class BankAccount
BankAccount : +String owner
BankAccount : +BigDecimal balance
BankAccount : +deposit(amount)
BankAccount : +withdrawal(amount)
]],
    drawing = [[
┌─────────────────────┐
│     BankAccount     │
├─────────────────────┤
│ +String owner       │
│ +BigDecimal balance │
├─────────────────────┤
│ +deposit(amount)    │
│ +withdrawal(amount) │
└─────────────────────┘
]],
  },
  {
    name = "class example 7",
    docs = { type = "class", example = 7 },
    source = [[
classDiagram
class BankAccount{
    +String owner
    +BigDecimal balance
    +deposit(amount)
    +withdrawal(amount)
}
]],
    drawing = [[
┌─────────────────────┐
│     BankAccount     │
├─────────────────────┤
│ +String owner       │
│ +BigDecimal balance │
├─────────────────────┤
│ +deposit(amount)    │
│ +withdrawal(amount) │
└─────────────────────┘
]],
  },
  {
    name = "class example 8",
    docs = { type = "class", example = 8 },
    source = [[
classDiagram
class BankAccount{
    +String owner
    +BigDecimal balance
    +deposit(amount) bool
    +withdrawal(amount) int
}
]],
    drawing = [[
┌─────────────────────────┐
│       BankAccount       │
├─────────────────────────┤
│ +String owner           │
│ +BigDecimal balance     │
├─────────────────────────┤
│ +deposit(amount) bool   │
│ +withdrawal(amount) int │
└─────────────────────────┘
]],
  },
  {
    name = "class example 9",
    docs = { type = "class", example = 9 },
    source = [[
classDiagram
class Square~Shape~{
    int id
    List~int~ position
    setPoints(List~int~ points)
    getPoints() List~int~
}

Square : -List~string~ messages
Square : +setMessages(List~string~ messages)
Square : +getMessages() List~string~
Square : +getDistanceMatrix() List~List~int~~
]],
    drawing = [[
┌──────────────────────────────────────┐
│            Square<Shape>             │
├──────────────────────────────────────┤
│ int id                               │
│ List<int> position                   │
│ -List<string> messages               │
├──────────────────────────────────────┤
│ setPoints(List<int> points)          │
│ getPoints() List<int>                │
│ +setMessages(List<string> messages)  │
│ +getMessages() List<string>          │
│ +getDistanceMatrix() List<List<int>> │
└──────────────────────────────────────┘
]],
  },
  {
    name = "class example 10",
    docs = { type = "class", example = 10 },
    source = [[
classDiagram
classA <|-- classB
classC *-- classD
classE o-- classF
classG <-- classH
classI -- classJ
classK <.. classL
classM <|.. classN
classO .. classP

]],
    drawing = [[
┌────────┐   ┌────────┐   ┌────────┐   ┌────────┐   ┌────────┐   ┌────────┐   ┌────────┐   ┌────────┐
│ classA │   │ classC │   │ classE │   │ classG │   │ classI │   │ classK │   │ classM │   │ classO │
└────────┘   └────────┘   └────────┘   └────────┘   └───┬────┘   └────────┘   └────────┘   └───┬────┘
    △            ◆            ◇            ^            │            ^            △            ┆
    │            │            │            │            │            ┆            ┆            ┆
┌───┴────┐   ┌───┴────┐   ┌───┴────┐   ┌───┴────┐   ┌───┴────┐   ┌───┴────┐   ┌───┴────┐   ┌───┴────┐
│ classB │   │ classD │   │ classF │   │ classH │   │ classJ │   │ classL │   │ classN │   │ classP │
└────────┘   └────────┘   └────────┘   └────────┘   └────────┘   └────────┘   └────────┘   └────────┘
]],
  },
  {
    name = "class example 11",
    docs = { type = "class", example = 11 },
    source = [[
classDiagram
classA --|> classB : Inheritance
classC --* classD : Composition
classE --o classF : Aggregation
classG --> classH : Association
classI -- classJ : Link(Solid)
classK ..> classL : Dependency
classM ..|> classN : Realization
classO .. classP : Link(Dashed)

]],
    drawing = [[
  ┌────────┐     ┌────────┐     ┌────────┐     ┌────────┐     ┌────────┐    ┌────────┐     ┌────────┐     ┌────────┐
  │ classB │     │ classC │     │ classE │     │ classG │     │ classI │    │ classK │     │ classN │     │ classO │
  └────────┘     └───┬────┘     └───┬────┘     └───┬────┘     └───┬────┘    └───┬────┘     └────────┘     └───┬────┘
      △              │              │              │              │             ┆              △              ┆
      │              │              │              │              │             ┆              ┆              ┆
 Inheritance    Composition    Aggregation    Association    Link(Solid)    Dependency    Realization    Link(Dashed)
      │              │              │              │              │             ┆              ┆              ┆
      │              ◆              ◇              v              │             v              ┆              ┆
  ┌───┴────┐     ┌────────┐     ┌────────┐     ┌────────┐     ┌───┴────┐    ┌────────┐     ┌───┴────┐     ┌───┴────┐
  │ classA │     │ classD │     │ classF │     │ classH │     │ classJ │    │ classL │     │ classM │     │ classP │
  └────────┘     └────────┘     └────────┘     └────────┘     └────────┘    └────────┘     └────────┘     └────────┘
]],
  },
  {
    name = "class example 12",
    docs = { type = "class", example = 12 },
    source = [[
classDiagram
classA <|-- classB : implements
classC *-- classD : composition
classE o-- classF : aggregation
]],
    drawing = [[
 ┌────────┐     ┌────────┐     ┌────────┐
 │ classA │     │ classC │     │ classE │
 └────────┘     └────────┘     └────────┘
     △              ◆              ◇
     │              │              │
 implements    composition    aggregation
     │              │              │
     │              │              │
 ┌───┴────┐     ┌───┴────┐     ┌───┴────┐
 │ classB │     │ classD │     │ classF │
 └────────┘     └────────┘     └────────┘
]],
  },
  {
    name = "class example 13",
    docs = { type = "class", example = 13 },
    source = [[
classDiagram
    Animal <|--|> Zebra
]],
    drawing = [[
┌────────┐
│ Animal │
└────────┘
    △
    │
    ▽
┌───────┐
│ Zebra │
└───────┘
]],
  },
  {
    name = "class example 14",
    docs = { type = "class", example = 14 },
    source = [[
classDiagram
  bar ()-- foo
]],
    drawing = [[
 ╭───╮
( bar )
 ╰─┬─╯
   │
   │
┌──┴──┐
│ foo │
└─────┘
]],
  },
  {
    name = "class example 15",
    docs = { type = "class", example = 15 },
    source = [[
classDiagram
  class Class01 {
    int amount
    draw()
  }
  Class01 --() bar
  Class02 --() bar

  foo ()-- Class01
]],
    drawing = [[
┌─────────┐     ╭───╮
│ Class02 │    ( foo )
└────┬────┘     ╰─┬─╯
     │            │
     │            │
     │      ┌─────┴──────┐
     │      │  Class01   │
   ╭─┴─╮    ├────────────┤
  ( bar )   │ int amount │
   ╰───╯    ├────────────┤
            │ draw()     │
            └─────┬──────┘
                  │
                  │
                ╭─┴─╮
               ( bar )
                ╰───╯
]],
  },
  {
    name = "class example 16",
    docs = { type = "class", example = 16 },
    source = [[
classDiagram
namespace BaseShapes {
    class Triangle
    class Rectangle {
      double width
      double height
    }
}
]],
    drawing = [[
┌─ BaseShapes ─────────────────────┐
│                                  │
│                ┌───────────────┐ │
│ ┌──────────┐   │   Rectangle   │ │
│ │ Triangle │   ├───────────────┤ │
│ └──────────┘   │ double width  │ │
│                │ double height │ │
│                └───────────────┘ │
│                                  │
└──────────────────────────────────┘
]],
  },
  {
    name = "class example 17",
    docs = { type = "class", example = 17 },
    source = [[
classDiagram
    namespace Auth["Authentication Service"] {
        class UserService {
            +login()
            +logout()
        }
    }
]],
    drawing = [[
┌─ Authentication Service ─┐
│                          │
│ ┌─────────────┐          │
│ │ UserService │          │
│ ├─────────────┤          │
│ │ +login()    │          │
│ │ +logout()   │          │
│ └─────────────┘          │
│                          │
└──────────────────────────┘
]],
  },
  {
    name = "class example 18",
    docs = { type = "class", example = 18 },
    source = [[
classDiagram
    namespace Company.Engineering.Backend {
        class Developer {
            +writeCode()
        }
    }
    namespace Company.Engineering.Frontend {
        class Designer {
            +createMockup()
        }
    }
    namespace Company.Engineering {
        class TechLead {
            +planSprint()
        }
    }
    TechLead --> Developer : leads
    TechLead --> Designer : leads
]],
    drawing = [[
┌─ Company ──────────────────────────────────────────────┐
│                                                        │
│ ┌─ Engineering ──────────────────────────────────────┐ │
│ │                                                    │ │
│ │ ┌───────────────┐                                  │ │
│ │ │   TechLead    │                                  │ │
│ │ ├───────────────┤                                  │ │
│ │ │ +planSprint() │                                  │ │
│ │ └───────┬───────┘                                  │ │
│ │    ┌────┴────────────┐                             │ │
│ │    │                 │                             │ │
│ │  leads             leads                           │ │
│ │    └─────┐           └──────────────┐              │ │
│ │          │                          │              │ │
│ │ ┌────────│─ Backend ─┐   ┌──────────│─ Frontend ─┐ │ │
│ │ │        v           │   │          v            │ │ │
│ │ │ ┌──────────────┐   │   │ ┌─────────────────┐   │ │ │
│ │ │ │  Developer   │   │   │ │    Designer     │   │ │ │
│ │ │ ├──────────────┤   │   │ ├─────────────────┤   │ │ │
│ │ │ │ +writeCode() │   │   │ │ +createMockup() │   │ │ │
│ │ │ └──────────────┘   │   │ └─────────────────┘   │ │ │
│ │ │                    │   │                       │ │ │
│ │ └────────────────────┘   └───────────────────────┘ │ │
│ │                                                    │ │
│ └────────────────────────────────────────────────────┘ │
│                                                        │
└────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "class example 19",
    docs = { type = "class", example = 19 },
    source = [[
classDiagram
    namespace Platform {
        namespace Auth {
            class UserService {
                +login()
                +logout()
            }
        }
        namespace Data {
            class Repository {
                +find()
                +save()
            }
        }
        class Gateway {
            +route()
        }
    }
    Gateway --> UserService : delegates
    Gateway --> Repository : delegates
]],
    drawing = [[
┌─ Platform ───────────────────────────────┐
│                                          │
│               ┌──────────┐               │
│               │ Gateway  │               │
│               ├──────────┤               │
│               │ +route() │               │
│               └────┬─────┘               │
│          ┌─────────┴──────────┐          │
│          │                    │          │
│      delegates            delegates      │
│          │                    │          │
│          │                    │          │
│ ┌─ Auth ─│────────┐   ┌───────│─ Data ─┐ │
│ │        v        │   │       v        │ │
│ │ ┌─────────────┐ │   │ ┌────────────┐ │ │
│ │ │ UserService │ │   │ │ Repository │ │ │
│ │ ├─────────────┤ │   │ ├────────────┤ │ │
│ │ │ +login()    │ │   │ │ +find()    │ │ │
│ │ │ +logout()   │ │   │ │ +save()    │ │ │
│ │ └─────────────┘ │   │ └────────────┘ │ │
│ │                 │   │                │ │
│ └─────────────────┘   └────────────────┘ │
│                                          │
└──────────────────────────────────────────┘
]],
  },
  {
    name = "class example 20",
    docs = { type = "class", example = 20 },
    source = [[
---
config:
  class:
    hierarchicalNamespaces: false
---
classDiagram
    namespace Company.Engineering.Backend {
        class Developer {
            +writeCode()
        }
    }
    namespace Company.Engineering.Frontend {
        class Designer {
            +createMockup()
        }
    }
    namespace Company {
        class CEO {
            +makeDecisions()
        }
    }
    CEO --> Developer : oversees
    CEO --> Designer : oversees
]],
    drawing = [[
┌─ Company ───────────────────────────────────────────────┐
│                                                         │
│               ┌──────────────────┐                      │
│               │       CEO        │                      │
│               ├──────────────────┤                      │
│               │ +makeDecisions() │                      │
│               └────────┬─────────┘                      │
│            ┌───────────┴────────────┐                   │
│            │                        │                   │
│         oversees                 oversees               │
│            │                        └─┐                 │
│            │                          │                 │
│ ┌──────────│──────────────────────────│─ Engineering ─┐ │
│ │          │                          │               │ │
│ │ ┌────────│─ Backend ─┐   ┌──────────│─ Frontend ─┐  │ │
│ │ │        v           │   │          v            │  │ │
│ │ │ ┌──────────────┐   │   │ ┌─────────────────┐   │  │ │
│ │ │ │  Developer   │   │   │ │    Designer     │   │  │ │
│ │ │ ├──────────────┤   │   │ ├─────────────────┤   │  │ │
│ │ │ │ +writeCode() │   │   │ │ +createMockup() │   │  │ │
│ │ │ └──────────────┘   │   │ └─────────────────┘   │  │ │
│ │ │                    │   │                       │  │ │
│ │ └────────────────────┘   └───────────────────────┘  │ │
│ │                                                     │ │
│ └─────────────────────────────────────────────────────┘ │
│                                                         │
└─────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "class example 21",
    docs = { type = "class", example = 21 },
    source = [[
classDiagram
    Customer "1" --> "*" Ticket
    Student "1" --> "1..*" Course
    Galaxy --> "many" Star : Contains
]],
    drawing = [[
┌──────────┐   ┌─────────┐   ┌────────┐
│ Customer │   │ Student │   │ Galaxy │
└────┬─────┘   └────┬────┘   └───┬────┘
     │ 1            │ 1          │
     │              │            │
     v *            v 1..*       │
 ┌────────┐     ┌────────┐       │
 │ Ticket │     │ Course │    Contains
 └────────┘     └────────┘       │
                                 │
                                 v many
                              ┌──────┐
                              │ Star │
                              └──────┘
]],
  },
  {
    name = "class example 22",
    docs = { type = "class", example = 22 },
    source = [[
classDiagram
  class Shape <<interface>>
]],
    drawing = [[
┌─────────────┐
│ «interface» │
│    Shape    │
└─────────────┘
]],
  },
  {
    name = "class example 23",
    docs = { type = "class", example = 23 },
    source = [[
classDiagram
class Shape
<<interface>> Shape
Shape : noOfVertices
Shape : draw()
]],
    drawing = [[
┌──────────────┐
│ «interface»  │
│    Shape     │
├──────────────┤
│ noOfVertices │
├──────────────┤
│ draw()       │
└──────────────┘
]],
  },
  {
    name = "class example 24",
    docs = { type = "class", example = 24 },
    source = [[
classDiagram
class Shape{
    <<interface>>
    noOfVertices
    draw()
}
class Color{
    <<enumeration>>
    RED
    BLUE
    GREEN
    WHITE
    BLACK
}

]],
    drawing = [[
                   ┌───────────────┐
┌──────────────┐   │ «enumeration» │
│ «interface»  │   │     Color     │
│    Shape     │   ├───────────────┤
├──────────────┤   │ RED           │
│ noOfVertices │   │ BLUE          │
├──────────────┤   │ GREEN         │
│ draw()       │   │ WHITE         │
└──────────────┘   │ BLACK         │
                   └───────────────┘
]],
  },
  {
    name = "class example 25",
    docs = { type = "class", example = 25 },
    source = [[
classDiagram
%% This whole line is a comment classDiagram class Shape <<interface>>
class Shape{
    <<interface>>
    noOfVertices
    draw()
}
]],
    drawing = [[
┌──────────────┐
│ «interface»  │
│    Shape     │
├──────────────┤
│ noOfVertices │
├──────────────┤
│ draw()       │
└──────────────┘
]],
  },
  {
    name = "class example 26",
    docs = { type = "class", example = 26 },
    source = [[
classDiagram
  direction RL
  class Student {
    -idCard : IdCard
  }
  class IdCard{
    -id : int
    -name : string
  }
  class Bike{
    -id : int
    -name : string
  }
  Student "1" --o "1" IdCard : carries
  Student "1" --o "1" Bike : rides
]],
    drawing = [[
┌────────────────┐
│     IdCard     │
├────────────────┤◇ 1 ── carries ─┐
│ -id : int      │                │     ┌──────────────────┐
│ -name : string │                │     │     Student      │
└────────────────┘                ├─ 1 ─┼──────────────────┤
                                  │     │ -idCard : IdCard │
┌────────────────┐                │     └──────────────────┘
│      Bike      │                │
├────────────────┤◇ 1 ─── rides ──┘
│ -id : int      │
│ -name : string │
└────────────────┘
]],
  },
  {
    name = "class example 27",
    docs = { type = "class", example = 27 },
    source = [[
classDiagram
    note "This is a general note"
    note for MyClass "This is a note for a class"
    class MyClass{
    }
]],
    drawing = [[
┌────────────────────────────┐  ┌─────────┐   ┌────────────────────────┐
│ This is a note for a class │┄┄│ MyClass │   │ This is a general note │
└────────────────────────────┘  └─────────┘   └────────────────────────┘
]],
  },
  {
    name = "class example 28",
    docs = { type = "class", example = 28 },
    source = [[
classDiagram
class Shape
link Shape "https://www.github.com" "This is a tooltip for a link"
class Shape2
click Shape2 href "https://www.github.com" "This is a tooltip for a link"
]],
    drawing = [[
┌───────┐   ┌────────┐
│ Shape │   │ Shape2 │
└───────┘   └────────┘
]],
  },
  {
    name = "class example 29",
    docs = { type = "class", example = 29 },
    source = [[
classDiagram
class Shape
callback Shape "callbackFunction" "This is a tooltip for a callback"
class Shape2
click Shape2 call callbackFunction() "This is a tooltip for a callback"
]],
    drawing = [[
┌───────┐   ┌────────┐
│ Shape │   │ Shape2 │
└───────┘   └────────┘
]],
  },
  {
    name = "class example 30",
    docs = { type = "class", example = 30 },
    source = [[
classDiagram
    class Class01
    class Class02
    callback Class01 "callbackFunction" "Callback tooltip"
    link Class02 "https://www.github.com" "This is a link"
    class Class03
    class Class04
    click Class03 call callbackFunction() "Callback tooltip"
    click Class04 href "https://www.github.com" "This is a link"
]],
    drawing = [[
┌─────────┐   ┌─────────┐   ┌─────────┐   ┌─────────┐
│ Class01 │   │ Class02 │   │ Class03 │   │ Class04 │
└─────────┘   └─────────┘   └─────────┘   └─────────┘
]],
  },
  {
    name = "class example 31",
    docs = { type = "class", example = 31 },
    source = [[
classDiagram
  class Animal
  class Mineral
  style Animal fill:#f9f,stroke:#333,stroke-width:4px
  style Mineral fill:#bbf,stroke:#f66,stroke-width:2px,color:#fff,stroke-dasharray: 5 5
]],
    drawing = [[
┌────────┐   ┌─────────┐
│ Animal │   │ Mineral │
└────────┘   └─────────┘
]],
  },
  {
    name = "class example 32",
    docs = { type = "class", example = 32 },
    source = [[
classDiagram
    class Animal:::someclass
    classDef someclass fill:#f96
]],
    drawing = [[
┌────────┐
│ Animal │
└────────┘
]],
  },
  {
    name = "class example 33",
    docs = { type = "class", example = 33 },
    source = [[
classDiagram
    class Animal:::someclass {
        -int sizeInFeet
        -canEat()
    }
    classDef someclass fill:#f96
]],
    drawing = [[
┌─────────────────┐
│     Animal      │
├─────────────────┤
│ -int sizeInFeet │
├─────────────────┤
│ -canEat()       │
└─────────────────┘
]],
  },
  {
    name = "class example 34",
    docs = { type = "class", example = 34 },
    source = [[
classDiagram
  class Animal:::pink
  class Mineral

  classDef default fill:#f96,color:red
  classDef pink color:#f9f
]],
    drawing = [[
┌────────┐   ┌─────────┐
│ Animal │   │ Mineral │
└────────┘   └─────────┘
]],
  },
  {
    name = "class example 35",
    docs = { type = "class", example = 35 },
    source = [[
classDiagram
    class Animal:::styleClass
]],
    drawing = [[
┌────────┐
│ Animal │
└────────┘
]],
  },
  {
    name = "class example 36",
    docs = { type = "class", example = 36 },
    source = [[
---
  config:
    class:
      hideEmptyMembersBox: true
---
classDiagram
  class Duck
]],
    drawing = [[
┌──────┐
│ Duck │
└──────┘
]],
  },
  {
    name = "class diagram with every relation, written both ways",
    source = [[
classDiagram
A1 <|-- A2
B1 *-- B2
C1 o-- C2
D1 <-- D2
E1 <.. E2
F1 <|.. F2
G1 -- G2
H1 .. H2
I1 --|> I2
J1 --* J2
K1 --o K2
L1 --> L2
M1 ..> M2
N1 ..|> N2
]],
    drawing = [[
┌────┐   ┌────┐   ┌────┐   ┌────┐   ┌────┐   ┌────┐   ┌────┐   ┌────┐   ┌────┐   ┌────┐   ┌────┐   ┌────┐   ┌────┐   ┌────┐
│ A1 │   │ B1 │   │ C1 │   │ D1 │   │ E1 │   │ F1 │   │ G1 │   │ H1 │   │ I2 │   │ J1 │   │ K1 │   │ L1 │   │ M1 │   │ N2 │
└────┘   └────┘   └────┘   └────┘   └────┘   └────┘   └─┬──┘   └─┬──┘   └────┘   └─┬──┘   └─┬──┘   └─┬──┘   └─┬──┘   └────┘
  △        ◆        ◇        ^        ^        △        │        ┆        △        │        │        │        ┆        △
  │        │        │        │        ┆        ┆        │        ┆        │        ◆        ◇        v        v        ┆
┌─┴──┐   ┌─┴──┐   ┌─┴──┐   ┌─┴──┐   ┌─┴──┐   ┌─┴──┐   ┌─┴──┐   ┌─┴──┐   ┌─┴──┐   ┌────┐   ┌────┐   ┌────┐   ┌────┐   ┌─┴──┐
│ A2 │   │ B2 │   │ C2 │   │ D2 │   │ E2 │   │ F2 │   │ G2 │   │ H2 │   │ I1 │   │ J2 │   │ K2 │   │ L2 │   │ M2 │   │ N1 │
└────┘   └────┘   └────┘   └────┘   └────┘   └────┘   └────┘   └────┘   └────┘   └────┘   └────┘   └────┘   └────┘   └────┘
]],
  },
  {
    name = "class diagram with a namespace, notes, two relations of one pair and one of a class to itself",
    source = [[
classDiagram
    namespace Shop {
        class Customer
        class Order {
            -List~Item~ items
            +total() int$
        }
        note for Order "one\nor more"
    }
    class Party["Any party"] {
        <<abstract>>
        #String name
        +contact()* String
    }
    Customer --|> Party
    Customer "1" *-- "0..*" Order : places
    Customer "1" ..> "2" Order : returns
    Order --> Order : next
    note "All prices in cents"
]],
    drawing = [[
            ┌────────────────────┐
            │     «abstract»     │
            │     Any party      │            ┌─────────────────────┐
            ├────────────────────┤            │ All prices in cents │
            │ #String name       │            └─────────────────────┘
            ├────────────────────┤
            │ +contact()* String │
            └────────────────────┘
                      △
                      │
┌─ Shop ──────────────│───────────────────┐
│                     │                   │
│                ┌────┴─────┐             │
│                │ Customer │             │
│                └───────┬──┘             │
│                   ◆ 1  ┆ 1              │
│                   │    └┄┄┄┄┄┐          │
│                   │          ┆          │
│                 places    returns       │
│                   │          ┆          │
│                   └┐       ┌┄┘          │
│                    │ 0..*  v 2          │
│              ┌─────┴─────────────┐      │
│ ┌─────────┐  │       Order       │      │
│ │ one     │  ├───────────────────┼──┐   │
│ │ or more │┄┄│ -List<Item> items │ next │
│ └─────────┘  ├───────────────────┤<─┘   │
│              │ +total() int$     │      │
│              └───────────────────┘      │
│                                         │
└─────────────────────────────────────────┘
]],
  },
  {
    name = "class diagram from left to right with a lollipop, generics and multiplicities",
    source = [[
classDiagram-v2
    direction LR
    class Repo~T~["Repository"]:::store {
        ~Map~string, List~T~~ cache
        +find(String id) T?
    }
    <<interface>> Repo
    SqlRepo ..|> Repo
    Repo "1" o-- "many" Row : holds
    Row <--> Cell
    note for Repo "Reads only"
    Closeable ()-- SqlRepo
    classDef store fill:#f96
]],
    drawing = [[
                                      ┌────────────┐
                                      │ Reads only │
                                      └────────────┘
                                             ┆
                              ┌─────────────────────────────┐
                              │         «interface»         │
 ╭─────────╮    ┌─────────┐   │        Repository<T>        │                       ┌─────┐   ┌──────┐
( Closeable )───┤ SqlRepo ├┄┄▷├─────────────────────────────┤◇ 1 ── holds ─── many ─┤ Row │<─>│ Cell │
 ╰─────────╯    └─────────┘   │ ~Map<string, List<T>> cache │                       └─────┘   └──────┘
                              ├─────────────────────────────┤
                              │ +find(String id) T?         │
                              └─────────────────────────────┘
]],
  },
  {
    name = "c4 example 1",
    docs = { type = "c4", example = 1 },
    source = [[
C4Context
  title System Context diagram for Internet Banking System
  Enterprise_Boundary(b0, "BankBoundary0") {
    Person(customerA, "Banking Customer A", "A customer of the bank, with personal bank accounts.")
    Person(customerB, "Banking Customer B")
    Person_Ext(customerC, "Banking Customer C", "desc")

    Person(customerD, "Banking Customer D", "A customer of the bank, <br/> with personal bank accounts.")

    System(SystemAA, "Internet Banking System", "Allows customers to view information about their bank accounts, and make payments.")

    Enterprise_Boundary(b1, "BankBoundary") {

      SystemDb_Ext(SystemE, "Mainframe Banking System", "Stores all of the core banking information about customers, accounts, transactions, etc.")

      System_Boundary(b2, "BankBoundary2") {
        System(SystemA, "Banking System A")
        System(SystemB, "Banking System B", "A system of the bank, with personal bank accounts. next line.")
      }

      System_Ext(SystemC, "E-mail system", "The internal Microsoft Exchange e-mail system.")
      SystemDb(SystemD, "Banking System D Database", "A system of the bank, with personal bank accounts.")

      Boundary(b3, "BankBoundary3", "boundary") {
        SystemQueue(SystemF, "Banking System F Queue", "A system of the bank.")
        SystemQueue_Ext(SystemG, "Banking System G Queue", "A system of the bank, with personal bank accounts.")
      }
    }
  }

  BiRel(customerA, SystemAA, "Uses")
  BiRel(SystemAA, SystemE, "Uses")
  Rel(SystemAA, SystemC, "Sends e-mails", "SMTP")
  Rel(SystemC, customerA, "Sends e-mails to")

  UpdateElementStyle(customerA, $fontColor="red", $bgColor="grey", $borderColor="red")
  UpdateRelStyle(customerA, SystemAA, $textColor="blue", $lineColor="blue", $offsetX="5")
  UpdateRelStyle(SystemAA, SystemE, $textColor="blue", $lineColor="blue", $offsetY="-10")
  UpdateRelStyle(SystemAA, SystemC, $textColor="blue", $lineColor="blue", $offsetY="-40", $offsetX="-50")
  UpdateRelStyle(SystemC, customerA, $textColor="red", $lineColor="red", $offsetX="-50", $offsetY="20")

  UpdateLayoutConfig($c4ShapeInRow="3", $c4BoundaryInRow="1")
]],
    drawing = [[
                                                                                                                                                                                                                                                                                                                                                                                                               System Context diagram for Internet Banking System
┌─ BankBoundary0 [ENTERPRISE] ──────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┐
│                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               │
│                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   ┌─ BankBoundary [ENTERPRISE] ─────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┐ │
│                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   │                                                                                                                                                                                                         │ │
│                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   │ ┌─ BankBoundary2 [SYSTEM] ─────────────────────────────────────────────┐                                                  ┌─ BankBoundary3 [boundary] ────────────────────────────────────────────────┐ │ │
│                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   │ │                                                                      │                                                  │                                                                           │ │ │
│ ┌───────────────────────────────────────┐                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      ┌──────────────────────────────┐   │ │                         ┌──────────────────────────────────────────┐ │   ╭──────────────────────────────────────────╮   │ ┌────────────────────────┐   ┌──────────────────────────────────────────┐ │ │ │
│ │               «person»                │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            ┌─────────────────────┐   │           «person»           │   │ │                         │             Banking System B             │ │   ├──────────────────────────────────────────┤   │ │        «queue»         │   │            «external» «queue»            │ │ │ │
│ │          Banking Customer A           │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   ┌────────────────────┐   │ «external» «person» │   │      Banking Customer D      │   │ │ ┌───────────────────┐   │            [Software System]             │ │   │        Banking System D Database         │   │ │ Banking System F Queue │   │          Banking System G Queue          │ │ │ │
│ ├───────────────────────────────────────┤                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   │      «person»      │   │ Banking Customer C  │   ├──────────────────────────────┤   │ │ │ Banking System A  │   ├──────────────────────────────────────────┤ │   │            [Software System]             │   │ │   [Software System]    │   │            [Software System]             │ │ │ │
│ │ A customer of the bank, with personal │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   │ Banking Customer B │   ├─────────────────────┤   │ A customer of the bank,      │   │ │ │ [Software System] │   │ A system of the bank, with personal bank │ │   ├──────────────────────────────────────────┤   │ ├────────────────────────┤   ├──────────────────────────────────────────┤ │ │ │
│ │ bank accounts.                        │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   └────────────────────┘   │ desc                │   │ with personal bank accounts. │   │ │ └───────────────────┘   │ accounts. next line.                     │ │   │ A system of the bank, with personal bank │   │ │ A system of the bank.  │   │ A system of the bank, with personal bank │ │ │ │
│ └───────────────────────────────────────┘                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            └─────────────────────┘   └──────────────────────────────┘   │ │                         └──────────────────────────────────────────┘ │   │ accounts.                                │   │ └────────────────────────┘   │ accounts.                                │ │ │ │
│                     ▲ ▲                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           │ │                                                                      │   ╰──────────────────────────────────────────╯   │                              └──────────────────────────────────────────┘ │ │ │
│                     │ │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           │ │                                                                      │                                                  │                                                                           │ │ │
│                     │ │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           │ └──────────────────────────────────────────────────────────────────────┘                                                  └───────────────────────────────────────────────────────────────────────────┘ │ │
│                     │ │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           │                                                                                                                                                                                                         │ │
│                     │ └────────────────────────────────────────────────┐                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          │                                                                                                                                                                                                         │ │
│                     │                                                  │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          │                                                                                                                                                                                                         │ │
│                    Uses                                                │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          │                                                                                                                                                                                                         │ │
│                     │                                                  │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          │                                                                                                                                                                                                         │ │
│                     │                                                  │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          │                                                                                                                                                                                                         │ │
│                     ▼                                                  │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          │                                                                                                                                                                                                         │ │
│  ┌──────────────────────────────────────┐                              │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          │                                                                                                                                                                                                         │ │
│  │       Internet Banking System        │                              │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          │                                                                                                                                                                                                         │ │
│  │          [Software System]           │                              │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          │                                                                                                                                                                                                         │ │
│  ├──────────────────────────────────────┤                       Sends e-mails to                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  │                                                                                                                                                                                                         │ │
│  │ Allows customers to view information │                              │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          │                                                                                                                                                                                                         │ │
│  │ about their bank accounts, and make  │                              │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          │                                                                                                                                                                                                         │ │
│  │ payments.                            │                              │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          │                                                                                                                                                                                                         │ │
│  └────────────────────┬─────────────────┘                              │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          │                                                                                                                                                                                                         │ │
│                     ▲ │                                                │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          │                                                                                                                                                                                                         │ │
│                     │ └──────────────────────────────────────┐         │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          │                                                                                                                                                                                                         │ │
│                     │                                        │         │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          │                                                                                                                                                                                                         │ │
│                    Uses                                Sends e-mails   │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          │                                                                                                                                                                                                         │ │
│                     │                                     [SMTP]       │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          │                                                                                                                                                                                                         │ │
│                     │                                        │         │                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          │                                                                                                                                                                                                         │ │
│                     │                                        │         └───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┐                                                                                                                                    │ │
│                     │                                        └───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┐ │                                                                                                                                    │ │
│                     └───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┐                                            │ │                                                                                                                                    │ │
│                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   │                     ▼                                            │ │                                                                                                                                    │ │
│                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   │ ╭────────────────────────────────────────╮                       ▼ │                                                                                                                                    │ │
│                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   │ ├────────────────────────────────────────┤   ┌─────────────────────┴──────────────────┐                                                                                                                 │ │
│                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   │ │               «external»               │   │               «external»               │                                                                                                                 │ │
│                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   │ │        Mainframe Banking System        │   │             E-mail system              │                                                                                                                 │ │
│                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   │ │           [Software System]            │   │           [Software System]            │                                                                                                                 │ │
│                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   │ ├────────────────────────────────────────┤   ├────────────────────────────────────────┤                                                                                                                 │ │
│                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   │ │ Stores all of the core banking         │   │ The internal Microsoft Exchange e-mail │                                                                                                                 │ │
│                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   │ │ information about customers, accounts, │   │ system.                                │                                                                                                                 │ │
│                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   │ │ transactions, etc.                     │   └────────────────────────────────────────┘                                                                                                                 │ │
│                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   │ ╰────────────────────────────────────────╯                                                                                                                                                              │ │
│                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   │                                                                                                                                                                                                         │ │
│                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   └─────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┘ │
│                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               │
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "c4 example 3",
    docs = { type = "c4", example = 3 },
    source = [[
C4Container
title Container diagram for Internet Banking System

System_Ext(email_system, "E-Mail System", "The internal Microsoft Exchange system", $tags="v1.0")
Person(customer, Customer, "A customer of the bank, with personal bank accounts", $tags="v1.0")

Container_Boundary(c1, "Internet Banking") {
    Container(spa, "Single-Page App", "JavaScript, Angular", "Provides all the Internet banking functionality to customers via their web browser")
    Container_Ext(mobile_app, "Mobile App", "C#, Xamarin", "Provides a limited subset of the Internet banking functionality to customers via their mobile device")
    Container(web_app, "Web Application", "Java, Spring MVC", "Delivers the static content and the Internet banking SPA")
    ContainerDb(database, "Database", "SQL Database", "Stores user registration information, hashed auth credentials, access logs, etc.")
    ContainerDb_Ext(backend_api, "API Application", "Java, Docker Container", "Provides Internet banking functionality via API")

}

System_Ext(banking_system, "Mainframe Banking System", "Stores all of the core banking information about customers, accounts, transactions, etc.")

Rel(customer, web_app, "Uses", "HTTPS")
UpdateRelStyle(customer, web_app, $offsetY="60", $offsetX="90")
Rel(customer, spa, "Uses", "HTTPS")
UpdateRelStyle(customer, spa, $offsetY="-40")
Rel(customer, mobile_app, "Uses")
UpdateRelStyle(customer, mobile_app, $offsetY="-30")

Rel(web_app, spa, "Delivers")
UpdateRelStyle(web_app, spa, $offsetX="130")
Rel(spa, backend_api, "Uses", "async, JSON/HTTPS")
Rel(mobile_app, backend_api, "Uses", "async, JSON/HTTPS")
Rel_Back(database, backend_api, "Reads from and writes to", "sync, JDBC")

Rel(email_system, customer, "Sends e-mails to")
UpdateRelStyle(email_system, customer, $offsetX="-45")
Rel(backend_api, email_system, "Sends e-mails using", "sync, SMTP")
UpdateRelStyle(backend_api, email_system, $offsetY="-60")
Rel(backend_api, banking_system, "Uses", "sync/async, XML/HTTPS")
UpdateRelStyle(backend_api, banking_system, $offsetY="-50", $offsetX="-140")
]],
    drawing = [[
                                                   Container diagram for Internet Banking System
                                         ┌────────────────────────────────────────┐
                                         │               «external»               │
                                         │             E-Mail System              │
                                         │           [Software System]            │
                                         ├────────────────────────────────────────┤
                                         │ The internal Microsoft Exchange system │
                                         └───────────────────┬────────────────────┘
                                                             │ ▲
                                                             │ └──────────────────────────────────────────┐
                                                             │                                            │
                                                      Sends e-mails to                                    │
                                                             │                                            │
                                                             ▼                                            │
                                         ┌───────────────────────────────────────┐                        │
                                         │               «person»                │                        │
                                         │               Customer                │                        │
                                         ├───────────────────────────────────────┤                        │
                                         │ A customer of the bank, with personal │                        │
                                         │ bank accounts                         │                        │
                                         └───────────────────┬───────────────────┘                        │
                                                             │                                            │
                    ┌────────────────────────────────────────┼───────────────────────────┐                │
                    │                                        │                           │                │
                   Uses                                    Uses                          │                │
                    │                                     [HTTPS]                        │                │
                    │                                        │                           │                │
                    │                                        │                           │                └──────────────────┐
                    │                                        │                           └──────────────────┐                │
                    │                                        │                                              │                │
┌───────────────────│────────────────────────────────────────│─ Internet Banking [CONTAINER] ────────┐      │                │
│                   ▼                                        │                                       │      │                │
│ ┌───────────────────────────────────┐                      ▼                                       │      │                │
│ │            «external»             │   ┌─────────────────────────────────────┐                    │      │                │
│ │            Mobile App             │   │           Web Application           │                    │      │                │
│ │     [Container: C#, Xamarin]      │   │    [Container: Java, Spring MVC]    │                    │    Uses      Sends e-mails using
│ ├───────────────────────────────────┤   ├─────────────────────────────────────┤                    │   [HTTPS]       [sync, SMTP]
│ │ Provides a limited subset of the  │   │ Delivers the static content and the │                    │      │                │
│ │ Internet banking functionality to │   │ Internet banking SPA                │                    │      │                │
│ │ customers via their mobile device │   └──────────────────┬──────────────────┘                    │      │                │
│ └─────────────────┬─────────────────┘                      │                                       │      │                │
│                   │                                        │                                       │      │                │
│                   └──────────────────────┐                 └─┐                                     │  ┌───┘                │
│                                          │                   │                                     │  │  ┌─────────────────┘
│                                          │                   │                                     │  │  │
│                                          │                Delivers                                 │  │  │
│                                          │                   │                                     │  │  │
│                                          │                   └─────────────┬──────────────────────────┘  │
│                                          │                                 │                       │  ┌──┘
│                                          │                                 ▼                       │  │
│                                          │            ┌──────────────────────────────────────────┐ │  │
│                                          │            │             Single-Page App              │ │  │
│                                          │            │     [Container: JavaScript, Angular]     │ │  │
│                                        Uses           ├──────────────────────────────────────────┤ │  │
│                                 [async, JSON/HTTPS]   │ Provides all the Internet banking        │ │  │
│                                          │            │ functionality to customers via their web │ │  │
│                                          │            │ browser                                  │ │  │
│                                          │            └────────────────────┬─────────────────────┘ │  │
│                                          │                                 │                       │  │
│                                          └────┐                            └─────┐                 │  │
│                                               │                                  │                 │  │
│                                               │                                Uses                │  │
│                                               │                         [async, JSON/HTTPS]        │  │
│                                               │                                  │                 │  │
│                                               └──────────────────────────┬───────┘                 │  │
│                                                                          │ ┌──────────────────────────┘
│                                                                          ▼ │                       │
│                                                     ╭──────────────────────┴──────────────────╮    │
│                                                     ├─────────────────────────────────────────┤    │
│                                                     │               «external»                │    │
│                                                     │             API Application             │    │
│                                                     │   [Container: Java, Docker Container]   │    │
│                                                     ├─────────────────────────────────────────┤    │
│                                                     │ Provides Internet banking functionality │    │
│                                                     │ via API                                 │    │
│                                                     ╰────────────────────┬────────────────────╯    │
│                                                   ┌──────────────────────┴────────────────────────────────────────┐
│                                                   │                                                │              │
│                                        Reads from and writes to                                    │            Uses
│                                              [sync, JDBC]                                          │   [sync/async, XML/HTTPS]
│                                                   │                                                │              └────────┐
│                                                   ▼                                                │                       ▼
│                               ╭───────────────────────────────────────╮                            │   ┌────────────────────────────────────────┐
│                               ├───────────────────────────────────────┤                            │   │               «external»               │
│                               │               Database                │                            │   │        Mainframe Banking System        │
│                               │       [Container: SQL Database]       │                            │   │           [Software System]            │
│                               ├───────────────────────────────────────┤                            │   ├────────────────────────────────────────┤
│                               │ Stores user registration information, │                            │   │ Stores all of the core banking         │
│                               │ hashed auth credentials, access logs, │                            │   │ information about customers, accounts, │
│                               │ etc.                                  │                            │   │ transactions, etc.                     │
│                               ╰───────────────────────────────────────╯                            │   └────────────────────────────────────────┘
│                                                                                                    │
└────────────────────────────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "c4 example 4",
    docs = { type = "c4", example = 4 },
    source = [[
C4Component
title Component diagram for Internet Banking System - API Application

Container(spa, "Single Page Application", "javascript and angular", "Provides all the internet banking functionality to customers via their web browser.")
Container(ma, "Mobile App", "Xamarin", "Provides a limited subset to the internet banking functionality to customers via their mobile device.")
ContainerDb(db, "Database", "Relational Database Schema", "Stores user registration information, hashed authentication credentials, access logs, etc.")
System_Ext(mbs, "Mainframe Banking System", "Stores all of the core banking information about customers, accounts, transactions, etc.")

Container_Boundary(api, "API Application") {
    Component(sign, "Sign In Controller", "MVC Rest Controller", "Allows users to sign in to the internet banking system")
    Component(accounts, "Accounts Summary Controller", "MVC Rest Controller", "Provides customers with a summary of their bank accounts")
    Component(security, "Security Component", "Spring Bean", "Provides functionality related to singing in, changing passwords, etc.")
    Component(mbsfacade, "Mainframe Banking System Facade", "Spring Bean", "A facade onto the mainframe banking system.")

    Rel(sign, security, "Uses")
    Rel(accounts, mbsfacade, "Uses")
    Rel(security, db, "Read & write to", "JDBC")
    Rel(mbsfacade, mbs, "Uses", "XML/HTTPS")
}

Rel_Back(spa, sign, "Uses", "JSON/HTTPS")
Rel(spa, accounts, "Uses", "JSON/HTTPS")

Rel(ma, sign, "Uses", "JSON/HTTPS")
Rel(ma, accounts, "Uses", "JSON/HTTPS")

UpdateRelStyle(spa, sign, $offsetY="-40")
UpdateRelStyle(spa, accounts, $offsetX="40", $offsetY="40")

UpdateRelStyle(ma, sign, $offsetX="-90", $offsetY="40")
UpdateRelStyle(ma, accounts, $offsetY="-40")

    UpdateRelStyle(sign, security, $offsetX="-160", $offsetY="10")
    UpdateRelStyle(accounts, mbsfacade, $offsetX="140", $offsetY="10")
    UpdateRelStyle(security, db, $offsetY="-40")
    UpdateRelStyle(mbsfacade, mbs, $offsetY="-40")
]],
    drawing = [[
                                                            Component diagram for Internet Banking System - API Application
                                                  ┌────────────────────────────────────┐
                                                  │             Mobile App             │
                                                  │        [Container: Xamarin]        │
                                                  ├────────────────────────────────────┤
                                                  │ Provides a limited subset to the   │
                                                  │ internet banking functionality to  │
                                                  │ customers via their mobile device. │
                                                  └─────────────────┬──────────────────┘
                                            ┌───────────────────────┴────────────────────────┐
                                            │                                                │
                                           Uses                                              │
                                       [JSON/HTTPS]                                          │
                                            │                                                └──────────────────────────────────────────┐
                                            └────────────────────────────────────────────────────────┐                                  │
                                                                                                     │                                  │
                                                                              ┌──────────────────────│─ API Application [CONTAINER] ─┐  │
                                                                              │                      ▼                               │  │
                                                                              │ ┌─────────────────────────────────────────┐          │  │
                                                                              │ │           Sign In Controller            │          │  │
                                                                              │ │    [Component: MVC Rest Controller]     │          │  │
                                                                              │ ├─────────────────────────────────────────┤          │  │
                                                                              │ │ Allows users to sign in to the internet │          │  │
                                                                              │ │ banking system                          │          │  │
                                                                              │ └────────────────────┬────────────────────┘          │  │
                                                                              │                      │                               │  └─────────────────────┐
                                                                              │   ┌──────────────────┴────────────────────────────────────────┐               │
                                                                              │   │                                                  │        │               │
                                                                              │  Uses                                                │       Uses            Uses
                                                                              │   │                                                  │   [JSON/HTTPS]    [JSON/HTTPS]
                                                                              │   └────────────────┐                                 │        │               └────────────────────────┐
                                                                              │                    │                                 │        └───────────────┐                        │
                                                                              │                    ▼                                 │                        ▼                        │
                                                                              │ ┌──────────────────────────────────────┐             │   ┌──────────────────────────────────────────┐  │
                                                                              │ │          Security Component          │             │   │         Single Page Application          │  │
                                                                              │ │       [Component: Spring Bean]       │             │   │   [Container: javascript and angular]    │  │
                                                                              │ ├──────────────────────────────────────┤             │   ├──────────────────────────────────────────┤  │
                                                                              │ │ Provides functionality related to    │             │   │ Provides all the internet banking        │  │
                                                                              │ │ singing in, changing passwords, etc. │             │   │ functionality to customers via their web │  │
                                                                              │ └──────────────────┬───────────────────┘             │   │ browser.                                 │  │
                                                                              │                    │                                 │   └────────────────────┬─────────────────────┘  │
                     ┌─────────────────────────────────────────────────────────────────────────────┘                                 │  ┌─────────────────────│────────────────────────┘
                     │                                              ┌───────────────────────────────────────────────────────────────────│─────────────────────┘
                     │                                              │         │                                                      │  │
              Read & write to                                      Uses       │                                                      │  │
                  [JDBC]                                       [JSON/HTTPS]   │                                                      │  │
                     │                                              └──────────────────────────────┬────────────────────────────────────┘
                     ▼                                                        │                    │                                 │
╭─────────────────────────────────────────╮                                   │                    ▼                                 │
├─────────────────────────────────────────┤                                   │ ┌──────────────────────────────────────┐             │
│                Database                 │                                   │ │     Accounts Summary Controller      │             │
│ [Container: Relational Database Schema] │                                   │ │   [Component: MVC Rest Controller]   │             │
├─────────────────────────────────────────┤                                   │ ├──────────────────────────────────────┤             │
│ Stores user registration information,   │                                   │ │ Provides customers with a summary of │             │
│ hashed authentication credentials,      │                                   │ │ their bank accounts                  │             │
│ access logs, etc.                       │                                   │ └──────────────────┬───────────────────┘             │
╰─────────────────────────────────────────╯                                   │                    │                                 │
                                                                              │   ┌────────────────┘                                 │
                                                                              │   │                                                  │
                                                                              │  Uses                                                │
                                                                              │   └────────────────┐                                 │
                                                                              │                    ▼                                 │
                                                                              │ ┌─────────────────────────────────────┐              │
                                                                              │ │   Mainframe Banking System Facade   │              │
                                                                              │ │      [Component: Spring Bean]       │              │
                                                                              │ ├─────────────────────────────────────┤              │
                                                                              │ │ A facade onto the mainframe banking │              │
                                                                              │ │ system.                             │              │
                                                                              │ └──────────────────┬──────────────────┘              │
                                                                              │                    │                                 │
                                                                              └────────────────────│─────────────────────────────────┘
                                                                                ┌──────────────────┘
                                                                                │
                                                                              Uses
                                                                           [XML/HTTPS]
                                                                                │
                                                                                ▼
                                                            ┌────────────────────────────────────────┐
                                                            │               «external»               │
                                                            │        Mainframe Banking System        │
                                                            │           [Software System]            │
                                                            ├────────────────────────────────────────┤
                                                            │ Stores all of the core banking         │
                                                            │ information about customers, accounts, │
                                                            │ transactions, etc.                     │
                                                            └────────────────────────────────────────┘
]],
  },
  {
    name = "c4 example 5",
    docs = { type = "c4", example = 5 },
    source = [[
C4Dynamic
title Dynamic diagram for Internet Banking System - API Application

ContainerDb(c4, "Database", "Relational Database Schema", "Stores user registration information, hashed authentication credentials, access logs, etc.")
Container(c1, "Single-Page Application", "JavaScript and Angular", "Provides all of the Internet banking functionality to customers via their web browser.")
Container_Boundary(b, "API Application") {
  Component(c3, "Security Component", "Spring Bean", "Provides functionality Related to signing in, changing passwords, etc.")
  Component(c2, "Sign In Controller", "Spring MVC Rest Controller", "Allows users to sign in to the Internet Banking System.")
}
Rel(c1, c2, "Submits credentials to", "JSON/HTTPS")
Rel(c2, c3, "Calls isAuthenticated() on")
Rel(c3, c4, "select * from users where username = ?", "JDBC")

UpdateRelStyle(c1, c2, $textColor="red", $offsetY="-40")
UpdateRelStyle(c2, c3, $textColor="red", $offsetX="-40", $offsetY="60")
UpdateRelStyle(c3, c4, $textColor="red", $offsetY="-40", $offsetX="10")
]],
    drawing = [[
Dynamic diagram for Internet Banking System - API Application
    ┌──────────────────────────────────────────┐
    │         Single-Page Application          │
    │   [Container: JavaScript and Angular]    │
    ├──────────────────────────────────────────┤
    │ Provides all of the Internet banking     │
    │ functionality to customers via their web │
    │ browser.                                 │
    └────────────────────┬─────────────────────┘
                         │
                         │
             1: Submits credentials to
                   [JSON/HTTPS]
                         │
                         │
  ┌──────────────────────│─ API Application [CONTAINER] ─┐
  │                      ▼                               │
  │ ┌─────────────────────────────────────────┐          │
  │ │           Sign In Controller            │          │
  │ │ [Component: Spring MVC Rest Controller] │          │
  │ ├─────────────────────────────────────────┤          │
  │ │ Allows users to sign in to the Internet │          │
  │ │ Banking System.                         │          │
  │ └────────────────────┬────────────────────┘          │
  │                      │                               │
  │                      │                               │
  │        2: Calls isAuthenticated() on                 │
  │                      │                               │
  │                      ▼                               │
  │   ┌──────────────────────────────────────┐           │
  │   │          Security Component          │           │
  │   │       [Component: Spring Bean]       │           │
  │   ├──────────────────────────────────────┤           │
  │   │ Provides functionality Related to    │           │
  │   │ signing in, changing passwords, etc. │           │
  │   └──────────────────┬───────────────────┘           │
  │                      │                               │
  └──────────────────────│───────────────────────────────┘
                         │
                         │
      3: select * from users where username =
                         ?
                      [JDBC]
                         │
                         ▼
    ╭─────────────────────────────────────────╮
    ├─────────────────────────────────────────┤
    │                Database                 │
    │ [Container: Relational Database Schema] │
    ├─────────────────────────────────────────┤
    │ Stores user registration information,   │
    │ hashed authentication credentials,      │
    │ access logs, etc.                       │
    ╰─────────────────────────────────────────╯
]],
  },
  {
    name = "c4 example 6",
    docs = { type = "c4", example = 6 },
    source = [[
C4Deployment
title Deployment Diagram for Internet Banking System - Live

Deployment_Node(mob, "Customer's mobile device", "Apple IOS or Android"){
    Container(mobile, "Mobile App", "Xamarin", "Provides a limited subset of the Internet Banking functionality to customers via their mobile device.")
}

Deployment_Node(comp, "Customer's computer", "Microsoft Windows or Apple macOS"){
    Deployment_Node(browser, "Web Browser", "Google Chrome, Mozilla Firefox,<br/> Apple Safari or Microsoft Edge"){
        Container(spa, "Single Page Application", "JavaScript and Angular", "Provides all of the Internet Banking functionality to customers via their web browser.")
    }
}

Deployment_Node(plc, "Big Bank plc", "Big Bank plc data center"){
    Deployment_Node(dn, "bigbank-api*** x8", "Ubuntu 16.04 LTS"){
        Deployment_Node(apache, "Apache Tomcat", "Apache Tomcat 8.x"){
            Container(api, "API Application", "Java and Spring MVC", "Provides Internet Banking functionality via a JSON/HTTPS API.")
        }
    }
    Deployment_Node(bb2, "bigbank-web*** x4", "Ubuntu 16.04 LTS"){
        Deployment_Node(apache2, "Apache Tomcat", "Apache Tomcat 8.x"){
            Container(web, "Web Application", "Java and Spring MVC", "Delivers the static content and the Internet Banking single page application.")
        }
    }
    Deployment_Node(bigbankdb01, "bigbank-db01", "Ubuntu 16.04 LTS"){
        Deployment_Node(oracle, "Oracle - Primary", "Oracle 12c"){
            ContainerDb(db, "Database", "Relational Database Schema", "Stores user registration information, hashed authentication credentials, access logs, etc.")
        }
    }
    Deployment_Node(bigbankdb02, "bigbank-db02", "Ubuntu 16.04 LTS") {
        Deployment_Node(oracle2, "Oracle - Secondary", "Oracle 12c") {
            ContainerDb(db2, "Database", "Relational Database Schema", "Stores user registration information, hashed authentication credentials, access logs, etc.")
        }
    }
}

Rel(mobile, api, "Makes API calls to", "json/HTTPS")
Rel(spa, api, "Makes API calls to", "json/HTTPS")
Rel_U(web, spa, "Delivers to the customer's web browser")
Rel(api, db, "Reads from and writes to", "JDBC")
Rel(api, db2, "Reads from and writes to", "JDBC")
Rel_R(db, db2, "Replicates data to")

UpdateRelStyle(spa, api, $offsetY="-40")
UpdateRelStyle(web, spa, $offsetY="-40")
UpdateRelStyle(api, db, $offsetY="-20", $offsetX="5")
UpdateRelStyle(api, db2, $offsetX="-40", $offsetY="-20")
UpdateRelStyle(db, db2, $offsetY="-10")
]],
    drawing = [[
                                                                                                        Deployment Diagram for Internet Banking System - Live
                                                        ┌─ Big Bank plc [Big Bank plc data center] ──────────────────────────────────────────────────┐
                                                        │                                                                                            │
                                                        │ ┌─ bigbank-web*** x4 [Ubuntu 16.04 LTS] ──────┐                                            │
                                                        │ │                                             │                                            │
                                                        │ │ ┌─ Apache Tomcat [Apache Tomcat 8.x] ─────┐ │                                            │
                                                        │ │ │                                         │ │                                            │
                                                        │ │ │ ┌─────────────────────────────────────┐ │ │                                            │
                                                        │ │ │ │           Web Application           │ │ │                                            │
                                                        │ │ │ │  [Container: Java and Spring MVC]   │ │ │                                            │
                                                        │ │ │ ├─────────────────────────────────────┤ │ │                                            │
                                                        │ │ │ │ Delivers the static content and the │ │ │                                            │
                                                        │ │ │ │ Internet Banking single page        │ │ │                                            │
                                                        │ │ │ │ application.                        │ │ │                                            │
                                                        │ │ │ └──────────────────┬──────────────────┘ │ │                                            │
                                                        │ │ │                    │                    │ │                                            │
                                                        │ │ └────────────────────│────────────────────┘ │                                            │
                                                        │ │                      │                      │                                            │
                                                        │ └──────────────────────│──────────────────────┘                                            │
                                                        │                        └─────────────────────────────────────────────────────────────────────────────────────────┐
                                                        │                                                                                            │                     │
                                                        │                                                                                            │   Delivers to the customer's web browser
                                                        │                                                                                            │                     └──────┐
                                                        │                                                                                            │                            │
                                                        │                                                                                            │   ┌────────────────────────│─ Customer's computer [Microsoft Windows or Apple macOS] ─────────────────────────┐
                                                        │                                                                                            │   │                        │                                                                                  │
┌─ Customer's mobile device [Apple IOS or Android] ─┐   │                                                                                            │   │ ┌──────────────────────│─ Web Browser [Google Chrome, Mozilla Firefox, Apple Safari or Microsoft Edge] ─┐ │
│                                                   │   │                                                                                            │   │ │                      ▼                                                                                │ │
│ ┌────────────────────────────────────┐            │   │                                                                                            │   │ │ ┌──────────────────────────────────────────┐                                                          │ │
│ │             Mobile App             │            │   │                                                                                            │   │ │ │         Single Page Application          │                                                          │ │
│ │        [Container: Xamarin]        │            │   │                                                                                            │   │ │ │   [Container: JavaScript and Angular]    │                                                          │ │
│ ├────────────────────────────────────┤            │   │                                                                                            │   │ │ ├──────────────────────────────────────────┤                                                          │ │
│ │ Provides a limited subset of the   │            │   │                                                                                            │   │ │ │ Provides all of the Internet Banking     │                                                          │ │
│ │ Internet Banking functionality to  │            │   │                                                                                            │   │ │ │ functionality to customers via their web │                                                          │ │
│ │ customers via their mobile device. │            │   │                                                                                            │   │ │ │ browser.                                 │                                                          │ │
│ └─────────────────┬──────────────────┘            │   │                                                                                            │   │ │ └────────────────────┬─────────────────────┘                                                          │ │
│                   │                               │   │                                                                                            │   │ │                      │                                                                                │ │
└───────────────────│───────────────────────────────┘   │                                                                                            │   │ └──────────────────────│────────────────────────────────────────────────────────────────────────────────┘ │
                    │                                   │                                                                                            │   │                        │                                                                                  │
                    │                                   │                                                                                            │   └────────────────────────│──────────────────────────────────────────────────────────────────────────────────┘
                    │                                   │                                                                                            │           ┌────────────────┘
                    │                                   │                                                                                            │           │
            Makes API calls to                          │                                                                                            │   Makes API calls to
               [json/HTTPS]                             │                                                                                            │      [json/HTTPS]
                    └──────────────────────────────────────────────────────────────┬─────────────────────────────────────────────────────────────────────────────┘
                                                        │                          │                                                                 │
                                                        │ ┌────────────────────────│─ bigbank-api*** x8 [Ubuntu 16.04 LTS] ─┐                        │
                                                        │ │                        │                                        │                        │
                                                        │ │ ┌──────────────────────│─ Apache Tomcat [Apache Tomcat 8.x] ─┐  │                        │
                                                        │ │ │                      ▼                                     │  │                        │
                                                        │ │ │ ┌─────────────────────────────────────────┐                │  │                        │
                                                        │ │ │ │             API Application             │                │  │                        │
                                                        │ │ │ │    [Container: Java and Spring MVC]     │                │  │                        │
                                                        │ │ │ ├─────────────────────────────────────────┤                │  │                        │
                                                        │ │ │ │ Provides Internet Banking functionality │                │  │                        │
                                                        │ │ │ │ via a JSON/HTTPS API.                   │                │  │                        │
                                                        │ │ │ └────────────────────┬────────────────────┘                │  │                        │
                                                        │ │ │                      │                                     │  │                        │
                                                        │ │ └──────────────────────│─────────────────────────────────────┘  │                        │
                                                        │ │                        │                                        │                        │
                                                        │ └────────────────────────│────────────────────────────────────────┘                        │
                                                        │             ┌────────────┴──┐                                                              │
                                                        │             │               │                                                              │
                                                        │  Reads from and writes to   │                                                              │
                                                        │           [JDBC]            │                                                              │
                                                        │             └────────────┐  └───────────────────────────────────────────────┐              │
                                                        │                          │                                                  │              │
                                                        │ ┌────────────────────────│─ bigbank-db01 [Ubuntu 16.04 LTS] ─┐              │              │
                                                        │ │                        │                                   │              │              │
                                                        │ │ ┌──────────────────────│─ Oracle - Primary [Oracle 12c] ─┐ │              │              │
                                                        │ │ │                      ▼                                 │ │              │              │
                                                        │ │ │ ╭─────────────────────────────────────────╮            │ │              │              │
                                                        │ │ │ ├─────────────────────────────────────────┤            │ │              │              │
                                                        │ │ │ │                Database                 │            │ │              │              │
                                                        │ │ │ │ [Container: Relational Database Schema] │            │ │   Reads from and writes to  │
                                                        │ │ │ ├─────────────────────────────────────────┤            │ │            [JDBC]           │
                                                        │ │ │ │ Stores user registration information,   │            │ │              │              │
                                                        │ │ │ │ hashed authentication credentials,      │            │ │              │              │
                                                        │ │ │ │ access logs, etc.                       │            │ │              │              │
                                                        │ │ │ ╰────────────────────┬────────────────────╯            │ │              │              │
                                                        │ │ │                      │                                 │ │              │              │
                                                        │ │ └──────────────────────│─────────────────────────────────┘ │              │              │
                                                        │ │                        │                                   │              │              │
                                                        │ └────────────────────────│───────────────────────────────────┘              │              │
                                                        │          ┌───────────────┘                                                  │              │
                                                        │          │            ┌─────────────────────────────────────────────────────┘              │
                                                        │          │            │                                                                    │
                                                        │  Replicates data to   │                                                                    │
                                                        │          └────────────┴──┐                                                                 │
                                                        │                          │                                                                 │
                                                        │ ┌────────────────────────│─ bigbank-db02 [Ubuntu 16.04 LTS] ───┐                           │
                                                        │ │                        │                                     │                           │
                                                        │ │ ┌──────────────────────│─ Oracle - Secondary [Oracle 12c] ─┐ │                           │
                                                        │ │ │                      ▼                                   │ │                           │
                                                        │ │ │ ╭─────────────────────────────────────────╮              │ │                           │
                                                        │ │ │ ├─────────────────────────────────────────┤              │ │                           │
                                                        │ │ │ │                Database                 │              │ │                           │
                                                        │ │ │ │ [Container: Relational Database Schema] │              │ │                           │
                                                        │ │ │ ├─────────────────────────────────────────┤              │ │                           │
                                                        │ │ │ │ Stores user registration information,   │              │ │                           │
                                                        │ │ │ │ hashed authentication credentials,      │              │ │                           │
                                                        │ │ │ │ access logs, etc.                       │              │ │                           │
                                                        │ │ │ ╰─────────────────────────────────────────╯              │ │                           │
                                                        │ │ │                                                          │ │                           │
                                                        │ │ └──────────────────────────────────────────────────────────┘ │                           │
                                                        │ │                                                              │                           │
                                                        │ └──────────────────────────────────────────────────────────────┘                           │
                                                        │                                                                                            │
                                                        └────────────────────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "c4 container shop",
    source = [[
C4Container
    title Online shop
    Person(buyer, "Buyer", "Looks for things and buys them.")
    System_Boundary(shop, "Shop") {
        Container(web, "Web shop", "Lua, LÖVE", "Shows what there is to buy, and takes the orders of everyone who wants one of them.")
        ContainerQueue(orders, "Orders", "AMQP")
        ContainerDb(stock, "Stock", "PostgreSQL", "What is left.")
    }
    System_Ext(post, "Post")
    Rel(buyer, web, "Orders with", "HTTPS")
    Rel_R(web, orders, "Sends to")
    BiRel(web, stock, "Counts", "SQL")
    Rel_Back(post, orders, "Tells")
    UpdateElementStyle(buyer, $bgColor="grey")
]],
    drawing = [[
                           Online shop
      ┌─────────────────────────────────┐
      │            «person»             │
      │              Buyer              │
      ├─────────────────────────────────┤
      │ Looks for things and buys them. │
      └────────────────┬────────────────┘
                       │
                       │
                  Orders with
                    [HTTPS]
                       │
                       │
┌─ Shop [SYSTEM] ──────│─────────────────────────────────────────┐
│                      ▼                                         │
│ ┌─────────────────────────────────────────┐                    │
│ │                Web shop                 │                    │
│ │         [Container: Lua, LÖVE]          │                    │
│ ├─────────────────────────────────────────┤                    │
│ │ Shows what there is to buy, and takes   │                    │
│ │ the orders of everyone who wants one of │                    │
│ │ them.                                   │                    │
│ └────────────────────┬────────────────────┘                    │
│                      │ ▲                                       │
│                      │ └────────────────────────┐              │
│                      │                          │              │
│                   Sends to                    Counts           │
│                      │                        [SQL]            │
│                      │                          │              │
│                      │                          │              │
│                      │                          ▼              │
│                      ▼             ╭─────────────────────────╮ │
│            ┌───────────────────┐   ├─────────────────────────┤ │
│            │      «queue»      │   │          Stock          │ │
│            │      Orders       │   │ [Container: PostgreSQL] │ │
│            │ [Container: AMQP] │   ├─────────────────────────┤ │
│            └─────────┬─────────┘   │ What is left.           │ │
│                      │             ╰─────────────────────────╯ │
│                      │                                         │
└──────────────────────│─────────────────────────────────────────┘
                       │
                       │
                     Tells
                       │
                       ▼
             ┌───────────────────┐
             │    «external»     │
             │       Post        │
             │ [Software System] │
             └───────────────────┘
]],
  },
  {
    name = "c4 numbered relations and an empty node",
    source = [[
C4Dynamic
    Person_Ext(user, "User")
    Deployment_Node(server, "Server", "Debian") {
        Node(empty, "Spare", "Debian", "Does nothing yet.") {
        }
        Component(api, "API", "Lua")
    }
    RelIndex(1, user, api, "Asks")
    RelIndex(2, api, user, "Answers")
    Rel(user, empty, "Looks at")
]],
    drawing = [[
                             ┌─────────────────────┐
                             │ «external» «person» │
                             │        User         │
                             └──────────┬──────────┘
                                        │ ▲
      ┌─────────────────────────────────┴─│────────────────────────────────┐
      │           ┌───────────────────────┘                                │
      │           │                                                        │
   1: Asks    2: Answers                                              3: Looks at
      │           │                                                        │
      └────┐ ┌────┘                                                        │
           │ │                                                             │
┌──────────│─│─────────────────────────────────────────────────────────────│─ Server [Debian] ─┐
│          │ │                                                             ▼                   │
│          ▼ │                                                   ┌───────────────────┐         │
│ ┌──────────┴───────┐                                           │       Spare       │         │
│ │       API        │                                           │     [Debian]      │         │
│ │ [Component: Lua] │                                           ├───────────────────┤         │
│ └──────────────────┘                                           │ Does nothing yet. │         │
│                                                                └───────────────────┘         │
│                                                                                              │
└──────────────────────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "architecture example 1",
    docs = { type = "architecture", example = 1 },
    source = [[
architecture
    group api(cloud)[API]

    service db(database)[Database] in api
    service disk1(disk)[Storage] in api
    service disk2(disk)[Storage] in api
    service server(server)[Server] in api

    db:L -- R:server
    disk1:T -- B:server
    disk2:T -- B:db
]],
    drawing = [[
┌─ API ─────────────────────────┐
│                               │
│                ╭────────────╮ │
│ ┌──────────┐   ├────────────┤ │
│ │  Server  ├───┤  Database  │ │
│ │ (server) │   │ (database) │ │
│ └────┬─────┘   ╰─────┬──────╯ │
│      │               │        │
│      │               │        │
│ ┌────┴────┐     ┌────┴────┐   │
│ │ Storage │     │ Storage │   │
│ │ (disk)  │     │ (disk)  │   │
│ └─────────┘     └─────────┘   │
│                               │
└───────────────────────────────┘
]],
  },
  {
    name = "architecture example 2",
    docs = { type = "architecture", example = 2 },
    source = [[
architecture
    group api(cloud)[API]
    service db1(database)[DB1] in api
    service db2(database)[DB2] in api
    service db3(database)[DB3] in api
    service mcp(server)[MCP] in api
    db1:R --> L:mcp
    db2:R --> L:mcp
    db3:R --> L:mcp
    align column db1 db2 db3
]],
    drawing = [[
┌─ API ─────────────────────────────┐
│                                   │
│ ╭────────────╮                    │
│ ├────────────┤                    │
│ │    DB1     ├──┐                 │
│ │ (database) │  │                 │
│ ╰────────────╯  │                 │
│                 │                 │
│ ╭────────────╮  │    ┌──────────┐ │
│ ├────────────┤  └───►│   MCP    │ │
│ │    DB2     ├──────►│ (server) │ │
│ │ (database) │    ┌─►│          │ │
│ ╰────────────╯    │  └──────────┘ │
│                   │               │
│ ╭────────────╮    │               │
│ ├────────────┤    │               │
│ │    DB3     ├────┘               │
│ │ (database) │                    │
│ ╰────────────╯                    │
│                                   │
└───────────────────────────────────┘
]],
  },
  {
    name = "architecture example 3",
    docs = { type = "architecture", example = 3 },
    source = [[
architecture
    service src1(server)[Source 1]
    service src2(server)[Source 2]
    service src3(server)[Source 3]
    service proc(server)[Processor]
    src1:B --> T:proc
    src2:B --> T:proc
    src3:B --> T:proc
    align row src1 src2 src3
]],
    drawing = [[
┌──────────┐    ┌──────────┐   ┌──────────┐
│ Source 1 │    │ Source 2 │   │ Source 3 │
│ (server) │    │ (server) │   │ (server) │
└────┬─────┘    └────┬─────┘   └────┬─────┘
     │               │              │
     └─────────────┐ │              │
                   │ │ ┌────────────┘
                   ▼ ▼ ▼
               ┌───────────┐
               │ Processor │
               │ (server)  │
               └───────────┘
]],
  },
  {
    name = "architecture example 4",
    docs = { type = "architecture", example = 4 },
    source = [[
architecture
    group sources(cloud)[Sources]
        service src_a(server)[Source A] in sources
        service src_b(server)[Source B] in sources
        service src_c(server)[Source C] in sources

    group storage(database)[Storage]
        service db_one(database)[DB One] in storage
        service db_two(database)[DB Two] in storage
        service db_three(database)[DB Three] in storage

    group output(disk)[Output]
        service brief(disk)[Brief] in output
        service analyst(server)[Analyst] in output
        service delivery(cloud)[Delivery] in output

    src_a:B --> T:db_one
    src_b:B --> T:db_two
    src_c:B --> T:db_three
    db_two:B --> T:brief
    brief:R --> L:analyst
    analyst:R --> L:delivery

    align row src_a src_b src_c
    align row db_one db_two db_three
    align row brief analyst delivery

    align column src_a db_one
    align column src_b db_two brief
    align column src_c db_three
]],
    drawing = [[
┌─ Sources ──────────────────────────────────────────┐
│                                                    │
│  ┌──────────┐       ┌──────────┐     ┌──────────┐  │
│  │ Source A │       │ Source B │     │ Source C │  │
│  │ (server) │       │ (server) │     │ (server) │  │
│  └────┬─────┘       └────┬─────┘     └────┬─────┘  │
│       │                  │                │        │
└───────│──────────────────│────────────────│────────┘
        │                  │                │
        │                  │                │
┌───────│─ Storage ────────│────────────────│────────┐
│       ▼                  ▼                ▼        │
│ ╭────────────╮     ╭────────────╮   ╭────────────╮ │
│ ├────────────┤     ├────────────┤   ├────────────┤ │
│ │   DB One   │     │   DB Two   │   │  DB Three  │ │
│ │ (database) │     │ (database) │   │ (database) │ │
│ ╰────────────╯     ╰─────┬──────╯   ╰────────────╯ │
│                          │                         │
└──────────────────────────│─────────────────────────┘
                           │
                           │
                   ┌───────│─ Output ─────────────────────────────────┐
                   │       ▼                                          │
                   │   ┌────────┐      ┌──────────┐      ┌──────────┐ │
                   │   │ Brief  ├─────►│ Analyst  ├─────►│ Delivery │ │
                   │   │ (disk) │      │ (server) │      │ (cloud)  │ │
                   │   └────────┘      └──────────┘      └──────────┘ │
                   │                                                  │
                   └──────────────────────────────────────────────────┘
]],
  },
  {
    name = "architecture example 5",
    docs = { type = "architecture", example = 5 },
    source = [[
architecture
    service left_disk(disk)[Disk]
    service top_disk(disk)[Disk]
    service bottom_disk(disk)[Disk]
    service top_gateway(internet)[Gateway]
    service bottom_gateway(internet)[Gateway]
    junction junctionCenter
    junction junctionRight

    left_disk:R -- L:junctionCenter
    top_disk:B -- T:junctionCenter
    bottom_disk:T -- B:junctionCenter
    junctionCenter:R -- L:junctionRight
    top_gateway:B -- T:junctionRight
    bottom_gateway:T -- B:junctionRight
]],
    drawing = [[
             ┌────────┐   ┌────────────┐
             │  Disk  │   │  Gateway   │
             │ (disk) │   │ (internet) │
             └───┬────┘   └─────┬──────┘
                 │              │
                 │              │
┌────────┐       │              │
│  Disk  ├───────┼──────────────┤
│ (disk) │       │              │
└────────┘       │              │
                 │              │
                 │              │
             ┌───┴────┐   ┌─────┴──────┐
             │  Disk  │   │  Gateway   │
             │ (disk) │   │ (internet) │
             └────────┘   └────────────┘
]],
  },
  {
    name = "architecture example 6",
    docs = { type = "architecture", example = 6 },
    source = [[
---
config:
  architecture:
    randomize: true
---
architecture
    group api(cloud)[API]
    service db(database)[Database] in api
    service server(server)[Server] in api
    db:R --> L:server
]],
    drawing = [[
┌─ API ─────────────────────────┐
│                               │
│ ╭────────────╮                │
│ ├────────────┤   ┌──────────┐ │
│ │  Database  ├──►│  Server  │ │
│ │ (database) │   │ (server) │ │
│ ╰────────────╯   └──────────┘ │
│                               │
└───────────────────────────────┘
]],
  },
  {
    name = "architecture example 7",
    docs = { type = "architecture", example = 7 },
    source = [[
---
config:
  architecture:
    idealEdgeLengthMultiplier: 3
---
architecture
    service a(server)[A]
    service b(server)[B]
    service c(server)[C]
    a:R --> L:b
    b:R --> L:c
]],
    drawing = [[
┌──────────┐   ┌──────────┐   ┌──────────┐
│    A     ├──►│    B     ├──►│    C     │
│ (server) │   │ (server) │   │ (server) │
└──────────┘   └──────────┘   └──────────┘
]],
  },
  {
    name = "architecture example 8",
    docs = { type = "architecture", example = 8 },
    source = [[
architecture
    group api(logos:aws-lambda)[API]

    service db(logos:aws-aurora)[Database] in api
    service disk1(logos:aws-glacier)[Storage] in api
    service disk2(logos:aws-s3)[Storage] in api
    service server(logos:aws-ec2)[Server] in api

    db:L -- R:server
    disk1:T -- B:server
    disk2:T -- B:db
]],
    drawing = [[
┌─ API ──────────────────────┐
│                            │
│  ┌────────┐   ┌──────────┐ │
│  │ Server ├───┤ Database │ │
│  └───┬────┘   └────┬─────┘ │
│      │             │       │
│      │             │       │
│ ┌────┴────┐   ┌────┴────┐  │
│ │ Storage │   │ Storage │  │
│ └─────────┘   └─────────┘  │
│                            │
└────────────────────────────┘
]],
  },
  {
    name = "architecture groups in a group, edges at their frames",
    source = [[
architecture-beta
    group vpc(cloud)[VPC]
    group public(cloud)[Public subnet] in vpc
    group private(cloud)[Private subnet] in vpc
    service user(internet)[User]
    service lb(server)[Load balancer] in public
    service web(server)[Web] in private
    service db(database)[Orders] in private
    user:R -[https]-> L:lb
    lb{group}:R <--> L:web{group}
    web:B --> T:db
    user:B --> L:db{group}
]],
    drawing = [[
                           ┌─ VPC ────────────────────────────────────────┐
                           │                                              │
                           │ ┌─ Public subnet ───┐   ┌─ Private subnet ─┐ │
                           │ │                   │   │                  │ │
┌────────────┐             │ │ ┌───────────────┐ │   │   ┌──────────┐   │ │
│    User    ├─── https ──────►│ Load balancer │ │◄─►│   │   Web    │   │ │
│ (internet) │             │ │ │   (server)    │ │   │   │ (server) │   │ │
└─────┬──────┘             │ │ └───────────────┘ │   │   └────┬─────┘   │ │
      │                    │ │                   │   │        │         │ │
      │                    │ └───────────────────┘   │        │         │ │
      │                    │                         │        │         │ │
      │                    │                         │        ▼         │ │
      │                    │                         │  ╭────────────╮  │ │
      │                    │                         │  ├────────────┤  │ │
      └─────────────────────────────────────────────►│  │   Orders   │  │ │
                           │                         │  │ (database) │  │ │
                           │                         │  ╰────────────╯  │ │
                           │                         │                  │ │
                           │                         └──────────────────┘ │
                           │                                              │
                           └──────────────────────────────────────────────┘
]],
  },
  {
    name = "architecture junction with four edges and heads",
    source = [[
architecture
    service gw(internet)[Gateway]
    service orders[Orders]
    service billing[Billing]
    service users[Users]
    junction center
    gw:R -- L:center
    orders:B <-- T:center
    center:R -[invoices]-> L:billing
    center:B --> T:users
]],
    drawing = [[
                 ┌────────┐
                 │ Orders │
                 └────────┘
                     ▲
                     │
                     │
┌────────────┐       │                     ┌─────────┐
│  Gateway   ├───────┼──────── invoices ──►│ Billing │
│ (internet) │       │                     └─────────┘
└────────────┘       │
                     │
                     │
                     ▼
                 ┌───────┐
                 │ Users │
                 └───────┘
]],
  },
  {
    name = "architecture sides that contradict each other",
    source = [[
architecture
    service a[A]
    service b[B]
    service c[C]
    a:R --> L:b
    b:R --> L:c
    c:R --> L:a
    a:L -- R:b
]],
    drawing = [[
  ┌─────────────────┐
  │                 │
  │  ┌───┐   ┌───┐  │  ┌───┐
  └──┤ A ├──►│ B ├──┘  │ C ├──┐
┌───►│   │   │   ├────►│   │  │
│    └───┘   └───┘     └───┘  │
│                             │
└─────────────────────────────┘
]],
  },
  {
    name = "usecase example 1",
    docs = { type = "usecase", example = 1 },
    source = [[
usecase
direction LR
actor Customer("Customer")
systemBoundary "Order system"
  Checkout("Place order")
end
Customer --> Checkout
]],
    drawing = [[
               ┌─ Order system ──┐
               │                 │
     ○         │ ╭─────────────╮ │
    ─┼─ ────────►( Place order ) │
    ╱ ╲        │ ╰─────────────╯ │
  Customer     │                 │
               └─────────────────┘
]],
  },
  {
    name = "usecase example 2",
    docs = { type = "usecase", example = 2 },
    source = [[
usecase
Customer --> Login
actor Customer
actor Admin("Main administrator")
Login("Sign in")
Report[Generate report]
"Reset password"
Admin --> Report
]],
    drawing = [[
          ○                  ╭─────────╮
         ─┼─ ───────────────►( Sign in )
         ╱ ╲                 ╰─────────╯
       Customer

          ○              ┌─────────────────┐
         ─┼─ ───────────►│ Generate report │
         ╱ ╲             └─────────────────┘
  Main administrator

  ╭────────────────╮
  ( Reset password )
  ╰────────────────╯
]],
  },
  {
    name = "usecase example 3",
    docs = { type = "usecase", example = 3 },
    source = [[
usecase
actor Normal("Normal actor")
actor Hollow("Hollow actor")@{ type: hollow }
actor Awesome("Awesome actor")@{ type: awesome }
actor Icon("Registered icon")@{ icon: "fa:user" }
actor Fallback("Missing icon fallback")@{ icon: "not-registered:user" }
Normal --> Manage
Hollow --> Manage
Awesome --> Manage
Icon --> Manage
Fallback --> Manage
]],
    drawing = [[
           ○
          ─┼─ ────────────┐
          ╱ ╲             │
      Normal actor        │
                          │
           ○              │
          ─┼─ ────────────┤
          ╱ ╲             │
      Hollow actor        │
                          │
            ○             │ ╭────────╮
           ─┼─ ───────────┼►( Manage )
           ╱ ╲            │ ╰────────╯
      Awesome actor       │
                          │
            ○             │
           ─┼─ ───────────┤
           ╱ ╲            │
     Registered icon      │
                          │
            ○             │
           ─┼─ ───────────┘
           ╱ ╲
  Missing icon fallback
]],
  },
  {
    name = "usecase example 4",
    docs = { type = "usecase", example = 4 },
    source = [[
usecase
actor SalesAgent("Sales agent")@{ business: true } <<Employee>>
actor Broker@{ type: hollow, business: true }
Quote("Prepare quote")@{ business: true } <<Core>>
Archive[Archive quote] <<Record>>
SalesAgent --> Quote
Broker --> Quote
Quote --> Archive
]],
    drawing = [[
       ○
      ─┼─
      ╱ ╲ ──────┐
  «Employee»    │ ╭───────────────╮   ┌───────────────┐
  Sales agent   ├►(    «Core»     )──►│   «Record»    │
                │ ( Prepare quote )   │ Archive quote │
      ○         │ ╰───────────────╯   └───────────────┘
     ─┼─ ───────┘
     ╱ ╲
    Broker
]],
  },
  {
    name = "usecase example 5",
    docs = { type = "usecase", example = 5 },
    source = [[
usecase
actor Analyst(*Analyst*)
Literal(**Literal markers**)
Priced[Costs 19.95 EUR — VAT included!]
Analyst -- files R&D report --> Literal
Analyst --> Priced
]],
    drawing = [[
      ○         ┌─────────────────────────────────┐
     ─┼─ ─────┬►│ Costs 19.95 EUR — VAT included! │
     ╱ ╲      │ └─────────────────────────────────┘
  *Analyst*   │                                       ╭─────────────────────╮
              └───────── files R&D report ───────────►( **Literal markers** )
                                                      ╰─────────────────────╯
]],
  },
  {
    name = "usecase example 7",
    docs = { type = "usecase", example = 7 },
    source = [[
usecase
%% Actors are declared explicitly.
actor User

%% Each relationship is a separate statement.
User --> Login
Login --> Dashboard
]],
    drawing = [[
   ○       ╭───────╮   ╭───────────╮
  ─┼─ ────►( Login )──►( Dashboard )
  ╱ ╲      ╰───────╯   ╰───────────╯
  User
]],
  },
  {
    name = "usecase example 8",
    docs = { type = "usecase", example = 8 },
    source = [[
usecase
systemBoundary sb1["Payment service"]@{ type: package }:::system
  actor Clerk("Payment clerk")
  Authorize("Authorize payment")
  Receipt[Create receipt]
end
Clerk --> Authorize
Authorize --> Receipt
classDef system stroke:#4b4b7a
]],
    drawing = [[
┌─ Payment service ──────────────────────────────────────────────┐
│                                                                │
│         ○           ╭───────────────────╮   ┌────────────────┐ │
│        ─┼─ ────────►( Authorize payment )──►│ Create receipt │ │
│        ╱ ╲          ╰───────────────────╯   └────────────────┘ │
│   Payment clerk                                                │
│                                                                │
└────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "usecase example 9",
    docs = { type = "usecase", example = 9 },
    source = [[
usecase
systemBoundary "Payment service"
  actor Clerk("Payment clerk")
  Authorize("Authorize payment")
end
Payment_service@{ type: package }
Clerk --> Authorize
]],
    drawing = [[
┌─ Payment service ─────────────────────────┐
│                                           │
│         ○           ╭───────────────────╮ │
│        ─┼─ ────────►( Authorize payment ) │
│        ╱ ╲          ╰───────────────────╯ │
│   Payment clerk                           │
│                                           │
└───────────────────────────────────────────┘
]],
  },
  {
    name = "usecase example 10",
    docs = { type = "usecase", example = 10 },
    source = [[
usecase
actor User
actor Support
Start
Finish
User --> Start
Start <-- Support
Start -- Finish
User --o Start
Start o-- Support
User --x Finish
Finish x-- Support
]],
    drawing = [[
                     ┌──────────────┐
                     │              │
           ╭───────╮ │┌────────────┐│
           (       )◄┘│            │└───── ○
   ○ ─────►( Start )○─┘ ╭────────╮ └───── ─┼─
  ─┼─ ────○(       )────( Finish )×────── ╱ ╲
  ╱ ╲ ───┐ ╰───────╯ ┌─×(        )      Support
  User   │           │  ╰────────╯
         └───────────┘
]],
  },
  {
    name = "usecase example 11",
    docs = { type = "usecase", example = 11 },
    source = [[
usecase
actor User
Login
User -- "include account details" --> Login
]],
    drawing = [[
   ○                                   ╭───────╮
  ─┼─ ───── include account details ──►( Login )
  ╱ ╲                                  ╰───────╯
  User
]],
  },
  {
    name = "usecase example 12",
    docs = { type = "usecase", example = 12 },
    source = [[
usecase
actor Admin
actor Person
Checkout
Payment
ApplyCoupon
Admin --|> Person
Checkout ..> : include Payment
ApplyCoupon ..> : extend Checkout
ApplyCoupon --|> Checkout
]],
    drawing = [[
       ○              ○
      ─┼─ ─────────▷ ─┼─
      ╱ ╲            ╱ ╲
     Admin          Person

╭─────────────╮                ╭──────────╮                 ╭─────────╮
( ApplyCoupon )┄┄┄ «extend» ┄┄►( Checkout )┄┄┄ «include» ┄┄►( Payment )
(             )─┐            ┌▷(          )                 ╰─────────╯
╰─────────────╯ └────────────┘ ╰──────────╯
]],
  },
  {
    name = "usecase example 13",
    docs = { type = "usecase", example = 13 },
    source = [[
usecase
actor Customer
Checkout
Payment
Customer opens@-- "starts checkout" ---> Checkout
Checkout payment@..> : include Payment
classDef emphasized stroke:#d33,stroke-width:3px
class opens,payment emphasized
style opens stroke:#06c,stroke-width:4px
opens@{ animation: fast }
payment@{ animate: false }
]],
    drawing = [[
     ○                             ╭──────────╮                 ╭─────────╮
    ─┼─ ─────── starts checkout ──►( Checkout )┄┄┄ «include» ┄┄►( Payment )
    ╱ ╲                            ╰──────────╯                 ╰─────────╯
  Customer
]],
  },
  {
    name = "usecase example 17",
    docs = { type = "usecase", example = 17 },
    source = [[
---
config:
  theme: redux-color
---
usecase
direction LR
actor Customer
systemBoundary Catalogue
  Browse("Browse catalogue")
end
systemBoundary Payment
  Checkout("Checkout")
end
Customer --> Browse
Browse --> Checkout
Checkout ..> : include Browse
]],
    drawing = [[
               ┌─ Catalogue ──────────┐                 ┌─ Payment ────┐
               │                      │                 │              │
     ○         │ ╭──────────────────╮ │                 │ ╭──────────╮ │
    ─┼─ ────────►( Browse catalogue )────────────────────►( Checkout ) │
    ╱ ╲        │ (                  )◄┄┄┐             ┌┄┄┄(          ) │
  Customer     │ ╰──────────────────╯ │ └┄ «include» ┄┘ │ ╰──────────╯ │
               │                      │                 │              │
               └──────────────────────┘                 └──────────────┘
]],
  },
  {
    name = "usecase example 18",
    docs = { type = "usecase", example = 18 },
    source = [[
---
config:
  theme: redux-color
  usecase:
    colorScheme: rotate
---
usecase
direction LR
actor Customer
actor Auditor
Browse("Browse catalogue")
Checkout("Checkout")
Customer --> Browse
Browse --> Checkout
Auditor --> Checkout
]],
    drawing = [[
                        ○
                       ─┼─ ─────────┐
                       ╱ ╲          │ ╭──────────╮
                     Auditor        ├►( Checkout )
                                    │ ╰──────────╯
     ○         ╭──────────────────╮ │
    ─┼─ ──────►( Browse catalogue )─┘
    ╱ ╲        ╰──────────────────╯
  Customer
]],
  },
  {
    name = "usecase example 19",
    docs = { type = "usecase", example = 19 },
    source = [[
---
config:
  usecase:
    actorFontSize: 16
    actorFontFamily: Arial
    actorFontWeight: bold
    usecaseFontSize: 14
    usecaseFontFamily: Georgia
    usecaseFontWeight: normal
    nodeSpacing: 60
    rankSpacing: 70
    diagramPadding: 24
    colorScheme: role
    useMaxWidth: false
---
usecase
direction LR
actor Customer
Browse("Browse catalog")
Customer --> Browse
]],
    drawing = [[
     ○         ╭────────────────╮
    ─┼─ ──────►( Browse catalog )
    ╱ ╲        ╰────────────────╯
  Customer
]],
  },
  {
    name = "usecase example 20",
    docs = { type = "usecase", example = 20 },
    source = [[
usecase
accTitle: Account access use cases
accDescr {
  A customer signs in and can reset a password.
  The diagram names the actor, use cases, and associations.
}
actor Customer
SignIn("Sign in")
Reset("Reset password")
Customer --> SignIn
Customer --> Reset
]],
    drawing = [[
                  ╭─────────╮
             ┌───►( Sign in )
     ○       │    ╰─────────╯
    ─┼─ ─────┤
    ╱ ╲      │ ╭────────────────╮
  Customer   └►( Reset password )
               ╰────────────────╯
]],
  },
  {
    name = "usecase relations of every kind",
    source = [[
usecase
actor Clerk
actor Manager("Shop manager")
systemBoundary shop[Shop]
  Sell(Sell goods)
  Pay(Take payment) <<Core>>
  Refund[Refund]
end
Manager --|> Clerk
Clerk -- at the till --> Sell
Manager --o Refund
Sell ..> : include Pay
Refund ..> : extend Sell
note for Manager "Refunds need a signature"
]],
    drawing = [[
             ○                       ○
            ─┼─ ──────────────────▷ ─┼─ ────┐
            ╱ ╲ ─────────────┐      ╱ ╲     └─ at the till ──┐
        Shop manager         │     Clerk                     │
             ┆               │                               │
┌──────────────────────────┐ │ ┌─ Shop ──────────────────────│─────────────────────────────────────────────────┐
│ Refunds need a signature │ │ │                             │                                                 │
└──────────────────────────┘ │ │ ┌────────┐ ┌┄┄ «extend» ┄┄┄┐│ ╭────────────╮ ┌┄ «include» ┄┐ ╭──────────────╮ │
                             └──○│ Refund ├┄┘               ┆└►( Sell goods )┄┘             └►(    «Core»    ) │
                               │ └────────┘                 └┄►(            )                 ( Take payment ) │
                               │                               ╰────────────╯                 ╰──────────────╯ │
                               │                                                                               │
                               └───────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "usecase top to bottom",
    source = [[
usecase
direction TB
actor Guest
actor Member
actor Admin
Member --|> Guest
Admin --|> Guest
Guest --> Browse
Member -- signs in --> Browse
Member --x Archive[Old orders]
Admin -- cleans up --- Archive
]],
    drawing = [[
            ○            ○
           ─┼─          ─┼─
           ╱ ╲          ╱ ╲
          Member       Admin
    ┌─────┘ │ └────┬─────┘ └─────────────────┐
    │       │      ▽                         │
    │       │      ○                         │
 signs in   │     ─┼─                    cleans up
    │       │     ╱ ╲                        │
    │       │    Guest                       │
    │       └──────│──────────────┐ ┌────────┘
    └──────────────┤              │ │
                   ▼              × │
               ╭────────╮   ┌───────┴────┐
               ( Browse )   │ Old orders │
               ╰────────╯   └────────────┘
]],
  },
  {
    name = "block example 1",
    docs = { type = "block", example = 1 },
    source = [[
block
columns 1
  db(("DB"))
  blockArrowId6<["&nbsp;&nbsp;&nbsp;"]>(down)
  block:ID
    A
    B["A wide one in the middle"]
    C
  end
  space
  D
  ID --> D
  C --> D
  style B fill:#969,stroke:#333,stroke-width:4px
]],
    drawing = [[
 ╭──────────────────────────────────────────────────────────────────────────────────────────────╮
(                                               DB                                               )
 ╰──────────────────────────────────────────────────────────────────────────────────────────────╯


┌────────────────────────────────────────────────────────────────────────────────────────────────┐
│                                                                                                │
└───────────────────────────────────────────────▼────────────────────────────────────────────────┘


┌────────────────────────────────────────────────────────────────────────────────────────────────┐
│                                                                                                │
│  ┌──────────────────────────┐    ┌──────────────────────────┐    ┌──────────────────────────┐  │
│  │            A             │    │ A wide one in the middle │    │            C             │  │
│  └──────────────────────────┘    └──────────────────────────┘    └────────────┬─────────────┘  │
│                                                                               │                │
└───────────────────────────────────────────────┬───────────────────────────────│────────────────┘
                                                │                               │
                                                │                               │
                                                │                               │
                                                │                               │
                                                │                               │
                                                │                               │
                                                ▼                               ▼
┌────────────────────────────────────────────────────────────────────────────────────────────────┐
│                                               D                                                │
└────────────────────────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "block example 2",
    docs = { type = "block", example = 2 },
    source = [[
block
  a b c
]],
    drawing = [[
┌───┐  ┌───┐  ┌───┐
│ a │  │ b │  │ c │
└───┘  └───┘  └───┘
]],
  },
  {
    name = "block example 3",
    docs = { type = "block", example = 3 },
    source = [[
block
  columns 3
  a b c d
]],
    drawing = [[
┌───┐  ┌───┐  ┌───┐
│ a │  │ b │  │ c │
└───┘  └───┘  └───┘

┌───┐
│ d │
└───┘
]],
  },
  {
    name = "block example 4",
    docs = { type = "block", example = 4 },
    source = [[
block
  columns 3
  a["A label"] b:2 c:2 d
]],
    drawing = [[
┌─────────┐  ┌──────────────────────┐
│ A label │  │          b           │
└─────────┘  └──────────────────────┘

┌──────────────────────┐  ┌─────────┐
│          c           │  │    d    │
└──────────────────────┘  └─────────┘
]],
  },
  {
    name = "block example 5",
    docs = { type = "block", example = 5 },
    source = [[
block
    block
      D
    end
    A["A: I am a wide one"]
]],
    drawing = [[
┌────────────────────┐  ┌────────────────────┐
│ ┌────────────────┐ │  │                    │
│ │       D        │ │  │ A: I am a wide one │
│ └────────────────┘ │  │                    │
└────────────────────┘  └────────────────────┘
]],
  },
  {
    name = "block example 6",
    docs = { type = "block", example = 6 },
    source = [[
block
  columns 3
  a:3
  block:group1:2
    columns 2
    h i j k
  end
  g
  block:group2:3
    %% columns auto (default)
    l m n o p q r
  end
]],
    drawing = [[
┌──────────────────────────────────────────────────┐
│                        a                         │
└──────────────────────────────────────────────────┘

┌────────────────────────────────┐  ┌──────────────┐
│ ┌────────────┐  ┌────────────┐ │  │              │
│ │     h      │  │     i      │ │  │              │
│ └────────────┘  └────────────┘ │  │              │
│                                │  │      g       │
│ ┌────────────┐  ┌────────────┐ │  │              │
│ │     j      │  │     k      │ │  │              │
│ └────────────┘  └────────────┘ │  │              │
└────────────────────────────────┘  └──────────────┘

┌──────────────────────────────────────────────────┐
│ ┌───┐  ┌───┐  ┌───┐  ┌───┐  ┌───┐  ┌───┐  ┌───┐  │
│ │ l │  │ m │  │ n │  │ o │  │ p │  │ q │  │ r │  │
│ └───┘  └───┘  └───┘  └───┘  └───┘  └───┘  └───┘  │
└──────────────────────────────────────────────────┘
]],
  },
  {
    name = "block example 7",
    docs = { type = "block", example = 7 },
    source = [[
block
  block
    columns 1
    a["A label"] b c d
  end
]],
    drawing = [[
┌─────────────┐
│ ┌─────────┐ │
│ │ A label │ │
│ └─────────┘ │
│             │
│ ┌─────────┐ │
│ │    b    │ │
│ └─────────┘ │
│             │
│ ┌─────────┐ │
│ │    c    │ │
│ └─────────┘ │
│             │
│ ┌─────────┐ │
│ │    d    │ │
│ └─────────┘ │
└─────────────┘
]],
  },
  {
    name = "block example 8",
    docs = { type = "block", example = 8 },
    source = [[
block
    id1("This is the text in the box")
]],
    drawing = [[
╭─────────────────────────────╮
│ This is the text in the box │
╰─────────────────────────────╯
]],
  },
  {
    name = "block example 9",
    docs = { type = "block", example = 9 },
    source = [[
block
    id1(["This is the text in the box"])
]],
    drawing = [[
╭─────────────────────────────╮
( This is the text in the box )
╰─────────────────────────────╯
]],
  },
  {
    name = "block example 10",
    docs = { type = "block", example = 10 },
    source = [=[
block
    id1[["This is the text in the box"]]
]=],
    drawing = [[
┌┬─────────────────────────────┬┐
││ This is the text in the box ││
└┴─────────────────────────────┴┘
]],
  },
  {
    name = "block example 11",
    docs = { type = "block", example = 11 },
    source = [[
block
    id1[("Database")]
]],
    drawing = [[
╭──────────╮
├──────────┤
│ Database │
╰──────────╯
]],
  },
  {
    name = "block example 12",
    docs = { type = "block", example = 12 },
    source = [[
block
    id1(("This is the text in the circle"))
]],
    drawing = [[
 ╭──────────────────────────────╮
( This is the text in the circle )
 ╰──────────────────────────────╯
]],
  },
  {
    name = "block example 14",
    docs = { type = "block", example = 14 },
    source = [[
block
    id1{"This is the text in the box"}
]],
    drawing = [[
╱─────────────────────────────╲
< This is the text in the box >
╲─────────────────────────────╱
]],
  },
  {
    name = "block example 15",
    docs = { type = "block", example = 15 },
    source = [[
block
    id1{{"This is the text in the box"}}
]],
    drawing = [[
 ╱───────────────────────────╲
< This is the text in the box >
 ╲───────────────────────────╱
]],
  },
  {
    name = "block example 18",
    docs = { type = "block", example = 18 },
    source = [[
block
  blockArrowId<["Label"]>(right)
  blockArrowId2<["Label"]>(left)
  blockArrowId3<["Label"]>(up)
  blockArrowId4<["Label"]>(down)
  blockArrowId5<["Label"]>(x)
  blockArrowId6<["Label"]>(y)
  blockArrowId7<["Label"]>(x, down)
]],
    drawing = [[
┌───────┐  ┌───────┐  ┌───▲───┐  ┌───────┐  ┌───────┐  ┌───▲───┐  ┌───────┐
│ Label ►  ◄ Label │  │ Label │  │ Label │  ◄ Label ►  │ Label │  ◄ Label ►
└───────┘  └───────┘  └───────┘  └───▼───┘  └───────┘  └───▼───┘  └───▼───┘
]],
  },
  {
    name = "block example 19",
    docs = { type = "block", example = 19 },
    source = [[
block
  columns 3
  a space b
  c   d   e
]],
    drawing = [[
┌───┐         ┌───┐
│ a │         │ b │
└───┘         └───┘

┌───┐  ┌───┐  ┌───┐
│ c │  │ d │  │ e │
└───┘  └───┘  └───┘
]],
  },
  {
    name = "block example 20",
    docs = { type = "block", example = 20 },
    source = [[
block
  ida space:3 idb idc
]],
    drawing = [[
┌─────┐                             ┌─────┐  ┌─────┐
│ ida │                             │ idb │  │ idc │
└─────┘                             └─────┘  └─────┘
]],
  },
  {
    name = "block example 21",
    docs = { type = "block", example = 21 },
    source = [[
block
  A space B
  A-->B
]],
    drawing = [[
┌───┐             ┌───┐
│ A ├────────────►│ B │
└───┘             └───┘
]],
  },
  {
    name = "block example 22",
    docs = { type = "block", example = 22 },
    source = [[
block
  A space:2 B
  A-- "X" -->B
]],
    drawing = [[
┌───┐                      ┌───┐
│ A ├───────── X ─────────►│ B │
└───┘                      └───┘
]],
  },
  {
    name = "block example 23",
    docs = { type = "block", example = 23 },
    source = [[
block
columns 1
  db(("DB"))
  blockArrowId6<["&nbsp;&nbsp;&nbsp;"]>(down)
  block:ID
    A
    B["A wide one in the middle"]
    C
  end
  space
  D
  ID --> D
  C --> D
  style B fill:#939,stroke:#333,stroke-width:4px
]],
    drawing = [[
 ╭──────────────────────────────────────────────────────────────────────────────────────────────╮
(                                               DB                                               )
 ╰──────────────────────────────────────────────────────────────────────────────────────────────╯


┌────────────────────────────────────────────────────────────────────────────────────────────────┐
│                                                                                                │
└───────────────────────────────────────────────▼────────────────────────────────────────────────┘


┌────────────────────────────────────────────────────────────────────────────────────────────────┐
│                                                                                                │
│  ┌──────────────────────────┐    ┌──────────────────────────┐    ┌──────────────────────────┐  │
│  │            A             │    │ A wide one in the middle │    │            C             │  │
│  └──────────────────────────┘    └──────────────────────────┘    └────────────┬─────────────┘  │
│                                                                               │                │
└───────────────────────────────────────────────┬───────────────────────────────│────────────────┘
                                                │                               │
                                                │                               │
                                                │                               │
                                                │                               │
                                                │                               │
                                                │                               │
                                                ▼                               ▼
┌────────────────────────────────────────────────────────────────────────────────────────────────┐
│                                               D                                                │
└────────────────────────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "block example 24",
    docs = { type = "block", example = 24 },
    source = [[
block
  id1 space id2
  id1("Start")-->id2("Stop")
  style id1 fill:#636,stroke:#333,stroke-width:4px
  style id2 fill:#bbf,stroke:#f66,stroke-width:2px,color:#fff,stroke-dasharray: 5 5
]],
    drawing = [[
╭───────╮                 ╭───────╮
│ Start ├────────────────►│ Stop  │
╰───────╯                 ╰───────╯
]],
  },
  {
    name = "block example 25",
    docs = { type = "block", example = 25 },
    source = [[
block
  A space B
  A-->B
  classDef blue fill:#6e6ce6,stroke:#333,stroke-width:4px;
  class A blue
  style B fill:#bbf,stroke:#f66,stroke-width:2px,color:#fff,stroke-dasharray: 5 5
]],
    drawing = [[
┌───┐             ┌───┐
│ A ├────────────►│ B │
└───┘             └───┘
]],
  },
  {
    name = "block example 26",
    docs = { type = "block", example = 26 },
    source = [[
block
  columns 3
  Frontend blockArrowId6<[" "]>(right) Backend
  space:2 down<[" "]>(down)
  Disk left<[" "]>(left) Database[("Database")]

  classDef front fill:#696,stroke:#333;
  classDef back fill:#969,stroke:#333;
  class Frontend front
  class Backend,Database back
]],
    drawing = [[
┌──────────┐  ┌──────────┐  ┌──────────┐
│ Frontend │  │          ►  │ Backend  │
└──────────┘  └──────────┘  └──────────┘

                            ┌──────────┐
                            │          │
                            └────▼─────┘

┌──────────┐  ┌──────────┐  ╭──────────╮
│   Disk   │  ◄          │  ├──────────┤
│          │  │          │  │ Database │
└──────────┘  └──────────┘  ╰──────────╯
]],
  },
  {
    name = "block example 27",
    docs = { type = "block", example = 27 },
    source = [[
block
  columns 3
  Start(("Start")) space:2
  down<[" "]>(down) space:2
  Decision{{"Make Decision"}} right<["Yes"]>(right) Process1["Process A"]
  downAgain<["No"]>(down) space r3<["Done"]>(down)
  Process2["Process B"] r2<["Done"]>(right) End(("End"))

  style Start fill:#969;
  style End fill:#696;
]],
    drawing = [[
 ╭─────────────╮
(     Start     )
 ╰─────────────╯

┌───────────────┐
│               │
└───────▼───────┘

 ╱─────────────╲   ┌───────────────┐  ┌───────────────┐
< Make Decision >  │      Yes      ►  │   Process A   │
 ╲─────────────╱   └───────────────┘  └───────────────┘

┌───────────────┐                     ┌───────────────┐
│      No       │                     │     Done      │
└───────▼───────┘                     └───────▼───────┘

┌───────────────┐  ┌───────────────┐   ╭─────────────╮
│   Process B   │  │     Done      ►  (      End      )
└───────────────┘  └───────────────┘   ╰─────────────╯
]],
  },
  {
    name = "block example 29",
    docs = { type = "block", example = 29 },
    source = [[
block
  A space B
  A --> B
]],
    drawing = [[
┌───┐             ┌───┐
│ A ├────────────►│ B │
└───┘             └───┘
]],
  },
  {
    name = "block example 30",
    docs = { type = "block", example = 30 },
    source = [[
block
  A
  style A fill#969;
]],
    drawing = [[
┌───┐
│ A │
└───┘
]],
  },
  {
    name = "block example 31",
    docs = { type = "block", example = 31 },
    source = [[
block
  A
  style A fill:#969,stroke:#333;
]],
    drawing = [[
┌───┐
│ A │
└───┘
]],
  },
  {
    name = "block diagram with spans, a space and a block with columns of its own",
    source = [[
block
  columns 3
  gateway["API gateway"]:3
  auth["Auth"] space block:data["Data"]
    columns 2
    db[("Main")] cache["Cache"]
    backup["Backup"]:2
  end
  log(["Log"]):2 jobs{{"Jobs"}}
]],
    drawing = [[
┌──────────────────────────────────────────────────────────────────────────┐
│                               API gateway                                │
└──────────────────────────────────────────────────────────────────────────┘

┌──────────────────────┐                            ┌─ Data ───────────────┐
│                      │                            │ ╭───────╮  ┌───────┐ │
│                      │                            │ ├───────┤  │ Cache │ │
│                      │                            │ │ Main  │  │       │ │
│         Auth         │                            │ ╰───────╯  └───────┘ │
│                      │                            │                      │
│                      │                            │ ┌──────────────────┐ │
│                      │                            │ │      Backup      │ │
│                      │                            │ └──────────────────┘ │
└──────────────────────┘                            └──────────────────────┘

╭────────────────────────────────────────────────╮   ╱────────────────────╲
(                      Log                       )  <         Jobs         >
╰────────────────────────────────────────────────╯   ╲────────────────────╱
]],
  },
  {
    name = "block diagram with links around blocks and into a frame",
    source = [[
---
title: Orders
---
block
  columns 3
  web["Web"] api["API"] queue(["Queue"])
  space:3
  block:store["Store"]:2
    db[("Orders")] log["Log"]
  end
  mail["Mail"]
  web -- "order" --> queue
  web <--> api
  api == "write" ==> db
  queue -.-> mail
  mail --x log
]],
    drawing = [[
                    Orders
      ┌───────────── order ─────────────┐
      │                                 ▼
┌─────┴─────┐    ┌───────────┐    ╭───────────╮
│    Web    │◄──►│    API    │    (   Queue   )
└───────────┘    └─────┬─────┘    ╰─────┬─────╯
                       ┃                ┆
                       ┃                ┆
                       ┃                ┆
                       ┃                ┆
                       ┃                ┆
                       ┃                ┆
         ┏━━━ write ━━━┛                ▼
┌─ Store ┃───────────────────┐    ┌───────────┐
│        ▼                   │    │           │
│  ╭────────╮    ┌────────┐  │    │           │
│  ├────────┤    │  Log   │×──────┤   Mail    │
│  │ Orders │    │        │  │    │           │
│  ╰────────╯    └────────┘  │    │           │
│                            │    │           │
└────────────────────────────┘    └───────────┘
]],
  },
  {
    name = "treeview example 1",
    docs = { type = "treeview", example = 1 },
    source = [[
treeView
    my-project/
        src/
            index.js
        package.json
        README.md
]],
    drawing = [[
my-project/
├── src/
│   └── index.js
├── package.json
└── README.md
]],
  },
  {
    name = "treeview example 2",
    docs = { type = "treeview", example = 2 },
    source = [[
treeView
    "my project"
        "folder with spaces"
            "file.js"
]],
    drawing = [[
my project
└── folder with spaces
    └── file.js
]],
  },
  {
    name = "treeview example 3",
    docs = { type = "treeview", example = 3 },
    source = [[
treeView
├── src/
│   ├── index.ts
│   └── utils.ts
├── package.json
└── README.md
]],
    drawing = [[
├── src/
│   ├── index.ts
│   └── utils.ts
├── package.json
└── README.md
]],
  },
  {
    name = "treeview example 4",
    docs = { type = "treeview", example = 4 },
    source = [[
treeView
├── src/
│   ├── App.tsx :::highlight icon(logos:react) ## main component
│   └── index.ts ## entry point
├── .env ## environment variables
├── Dockerfile
└── package.json
]],
    drawing = [[
├── src/
│   ├── App.tsx   main component
│   └── index.ts  entry point
├── .env          environment variables
├── Dockerfile
└── package.json
]],
  },
  {
    name = "treeview example 5",
    docs = { type = "treeview", example = 5 },
    source = [[
treeView
├── packages/
│   ├── mermaid/
│   │   ├── src/
│   │   │   ├── parser.ts
│   │   │   └── renderer.ts
│   │   └── package.json
│   └── parser/
│       └── src/
└── README.md
]],
    drawing = [[
├── packages/
│   ├── mermaid/
│   │   ├── src/
│   │   │   ├── parser.ts
│   │   │   └── renderer.ts
│   │   └── package.json
│   └── parser/
│       └── src/
└── README.md
]],
  },
  {
    name = "treeview example 6",
    docs = { type = "treeview", example = 6 },
    source = [[
treeView
    src/
        App.tsx :::highlight
        index.js
    package.json
]],
    drawing = [[
├── src/
│   ├── App.tsx
│   └── index.js
└── package.json
]],
  },
  {
    name = "treeview example 7",
    docs = { type = "treeview", example = 7 },
    source = [[
treeView
    src/
        index.js ## app entry point
        config.ts ## runtime configuration
    package.json ## project manifest
]],
    drawing = [[
├── src/
│   ├── index.js   app entry point
│   └── config.ts  runtime configuration
└── package.json   project manifest
]],
  },
  {
    name = "treeview example 8",
    docs = { type = "treeview", example = 8 },
    source = [[
---
config:
  treeView:
    showIcons: true
---
treeView
    src/
        index.js
    package.json
]],
    drawing = [[
├── src/
│   └── index.js
└── package.json
]],
  },
  {
    name = "treeview example 9",
    docs = { type = "treeview", example = 9 },
    source = [[
---
config:
  treeView:
    showIcons: true
    defaultIconPack: material-icon-theme
    filenameIcons:
      Dockerfile: docker
    extensionIcons:
      .ts: typescript
      .tsx: react-ts
      .txt: none
---
treeView
    src/
        App.tsx
        utils.ts
    Dockerfile
    notes.txt
    README.md
]],
    drawing = [[
├── src/
│   ├── App.tsx
│   └── utils.ts
├── Dockerfile
├── notes.txt
└── README.md
]],
  },
  {
    name = "treeview example 10",
    docs = { type = "treeview", example = 10 },
    source = [[
treeView
    src/
        App.tsx icon(logos:react)
        index.js
    package.json
]],
    drawing = [[
├── src/
│   ├── App.tsx
│   └── index.js
└── package.json
]],
  },
  {
    name = "treeview example 11",
    docs = { type = "treeview", example = 11 },
    source = [[
---
config:
  treeView:
    showIcons: true
---
treeView
    src/
        index.js icon(none)
    package.json
]],
    drawing = [[
├── src/
│   └── index.js
└── package.json
]],
  },
  {
    name = "treeview example 12",
    docs = { type = "treeview", example = 12 },
    source = [[
treeView
    my-project/
        src/
            App.tsx :::highlight icon(logos:react) ## main component
            index.js ## entry point
        .env ## environment variables
        Dockerfile
        package.json
]],
    drawing = [[
my-project/
├── src/
│   ├── App.tsx   main component
│   └── index.js  entry point
├── .env          environment variables
├── Dockerfile
└── package.json
]],
  },
  {
    name = "treeview example 13",
    docs = { type = "treeview", example = 13 },
    source = [[
treeView
    %% Generated files — do not edit
    src/
        generated/
        index.js
]],
    drawing = [[
src/
├── generated/
└── index.js
]],
  },
  {
    name = "treeview example 14",
    docs = { type = "treeview", example = 14 },
    source = [[
treeView
    "packages"
        "mermaid"
            "src"
        "parser"
]],
    drawing = [[
packages
├── mermaid
│   └── src
└── parser
]],
  },
  {
    name = "treeview example 15",
    docs = { type = "treeview", example = 15 },
    source = [[
treeView
    🚀 rocket-app/
        📦 packages/
            🎨 ui/
            🛠️ utils/
        🧪 tests/
        📝 README.md
        ⚙️ config.yaml
]],
    drawing = [[
🚀 rocket-app/
├── 📦 packages/
│   ├── 🎨 ui/
│   └── 🛠️ utils/
├── 🧪 tests/
├── 📝 README.md
└── ⚙️ config.yaml
]],
  },
  {
    name = "treeview example 16",
    docs = { type = "treeview", example = 16 },
    source = [[
---
config:
    treeView:
        rowIndent: 80
        lineThickness: 3
    themeVariables:
        treeView:
            labelFontSize: '20px'
            labelColor: '#FF0000'
            lineColor: '#00FF00'
---
treeView
    "packages"
        "mermaid"
            "src"
        "parser"
]],
    drawing = [[
packages
├── mermaid
│   └── src
└── parser
]],
  },
  {
    name = "treeview last child with children",
    source = [[
treeView
    docs/
        guide/
            install.md
            usage.md
        index.md
    lua/
        mermaid/
            init.lua
    LICENSE
    tests/
        unit/
            parser_spec.lua
]],
    drawing = [[
├── docs/
│   ├── guide/
│   │   ├── install.md
│   │   └── usage.md
│   └── index.md
├── lua/
│   └── mermaid/
│       └── init.lua
├── LICENSE
└── tests/
    └── unit/
        └── parser_spec.lua
]],
  },
  {
    name = "treeview from a listing below its folder",
    source = [[
---
title: The package
---
treeView
my-project/
┣━━ src/ ## 日本語 and more
┃   ┣━━ "main file.ts" :::highlight ## where it starts
┃   ┗━━ lib/
┃       ┗━━ a#35;b.ts icon(logos:typescript)
┃
┗━━ README.md ## read me first
]],
    drawing = [[
             The package
my-project/
├── src/              日本語 and more
│   ├── main file.ts  where it starts
│   └── lib/
│       └── a#b.ts
└── README.md         read me first
]],
  },
  {
    name = "mindmap example 1",
    docs = { type = "mindmap", example = 1 },
    source = [[
mindmap
  root((mindmap))
    Origins
      Long history
      ::icon(fa fa-book)
      Popularisation
        British popular psychology author Tony Buzan
    Research
      On effectiveness<br/>and features
      On Automatic creation
        Uses
            Creative techniques
            Strategic planning
            Argument mapping
    Tools
      Pen and paper
      Mermaid
]],
    drawing = [[
            ┌─ Origins ──┬─ Long history
            │            └─ Popularisation ────────── British popular psychology author Tony Buzan
 ╭───────╮  │
( mindmap )─┤            ┌─ On effectiveness
 ╰───────╯  ├─ Research ─┤  and features
            │            │                                                                          ┌─ Creative techniques
            │            └─ On Automatic creation ─── Uses ─────────────────────────────────────────┼─ Strategic planning
            └─ Tools ────┬─ Pen and paper                                                           └─ Argument mapping
                         └─ Mermaid
]],
  },
  {
    name = "mindmap example 3",
    docs = { type = "mindmap", example = 3 },
    source = [[
mindmap
Root
    A
      B
      C
]],
    drawing = [[
Root ─── A ─┬─ B
            └─ C
]],
  },
  {
    name = "mindmap example 4",
    docs = { type = "mindmap", example = 4 },
    source = [[
mindmap
    id[I am a square]
]],
    drawing = [[
┌───────────────┐
│ I am a square │
└───────────────┘
]],
  },
  {
    name = "mindmap example 5",
    docs = { type = "mindmap", example = 5 },
    source = [[
mindmap
    id(I am a rounded square)
]],
    drawing = [[
╭───────────────────────╮
│ I am a rounded square │
╰───────────────────────╯
]],
  },
  {
    name = "mindmap example 6",
    docs = { type = "mindmap", example = 6 },
    source = [[
mindmap
    id((I am a circle))
]],
    drawing = [[
 ╭─────────────╮
( I am a circle )
 ╰─────────────╯
]],
  },
  {
    name = "mindmap example 7",
    docs = { type = "mindmap", example = 7 },
    source = [[
mindmap
    id))I am a bang((
]],
    drawing = [[
╭─────────────╮
│ I am a bang │
╰─────────────╯
]],
  },
  {
    name = "mindmap example 8",
    docs = { type = "mindmap", example = 8 },
    source = [[
mindmap
    id)I am a cloud(
]],
    drawing = [[
╭──────────────╮
│ I am a cloud │
╰──────────────╯
]],
  },
  {
    name = "mindmap example 9",
    docs = { type = "mindmap", example = 9 },
    source = [[
mindmap
    id{{I am a hexagon}}
]],
    drawing = [[
 ╱──────────────╲
< I am a hexagon >
 ╲──────────────╱
]],
  },
  {
    name = "mindmap example 10",
    docs = { type = "mindmap", example = 10 },
    source = [[
mindmap
    I am the default shape
]],
    drawing = [[
I am the default shape
]],
  },
  {
    name = "mindmap example 11",
    docs = { type = "mindmap", example = 11 },
    source = [[
---
config:
  mindmap:
    colorBy: depth
---
mindmap
  root((mindmap))
    origins{{Origins}}
      history[Long history]
        Popularisation
        British popular psychology author Tony Buzan
    research{{Research}}
      uses[Uses]
        Creative techniques
]],
    drawing = [[
               ╱───────╲     ┌──────────────┐
 ╭───────╮  ┌─< Origins >────┤ Long history ├─┬─ Popularisation
( mindmap )─┤  ╲───────╱     └──────────────┘ └─ British popular psychology author Tony Buzan
 ╰───────╯  │  ╱────────╲    ┌──────┐
            └─< Research >───┤ Uses ├─────────── Creative techniques
               ╲────────╱    └──────┘
]],
  },
  {
    name = "mindmap example 12",
    docs = { type = "mindmap", example = 12 },
    source = [[
---
config:
  theme: base
  mindmap:
    colorBy: depth
  themeVariables:
    git0: '#374151'
    gitBranchLabel0: '#ffffff'
    cScaleLabel0: '#ffffff'
    cScale1: '#bfdbfe'
    cScaleLabel1: '#172554'
    cScale2: '#bbf7d0'
    cScaleLabel2: '#14532d'
    cScale3: '#fde68a'
    cScaleLabel3: '#451a03'
---
mindmap
  root((mindmap))
    origins{{Origins}}
      history[Long history]
        Popularisation
        British popular psychology author Tony Buzan
    research{{Research}}
      uses[Uses]
        Creative techniques
]],
    drawing = [[
               ╱───────╲     ┌──────────────┐
 ╭───────╮  ┌─< Origins >────┤ Long history ├─┬─ Popularisation
( mindmap )─┤  ╲───────╱     └──────────────┘ └─ British popular psychology author Tony Buzan
 ╰───────╯  │  ╱────────╲    ┌──────┐
            └─< Research >───┤ Uses ├─────────── Creative techniques
               ╲────────╱    └──────┘
]],
  },
  {
    name = "mindmap example 13",
    docs = { type = "mindmap", example = 13 },
    source = [[
mindmap
    Root
        A
        ::icon(fa fa-book)
        B(B)
        ::icon(fa fa-skull)
]],
    drawing = [[
      ┌─ A
Root ─┤ ╭───╮
      └─┤ B │
        ╰───╯
]],
  },
  {
    name = "mindmap example 14",
    docs = { type = "mindmap", example = 14 },
    source = [[
mindmap
    Root
        A[A]
        :::urgent large
        B(B)
        C
]],
    drawing = [[
        ┌───┐
      ┌─┤ A │
      │ └───┘
Root ─┤ ╭───╮
      ├─┤ B │
      │ ╰───╯
      └─ C
]],
  },
  {
    name = "mindmap example 16",
    docs = { type = "mindmap", example = 16 },
    source = [[
mindmap
Root
    A
        B
      C
]],
    drawing = [[
Root ─── A ─┬─ B
            └─ C
]],
  },
  {
    name = "mindmap example 17",
    docs = { type = "mindmap", example = 17 },
    source = [[
mindmap
    id1["`**Root** with
a second line
Unicode works too: 🤓`"]
      id2["`The dog in **the** hog... a *very long text* that wraps to a new line`"]
      id3[Regular labels still works]
]],
    drawing = [[
                            ┌────────────────────────────────────────┐
┌───────────────────────┐ ┌─┤ The dog in the hog... a very long text │
│       Root with       │ │ │        that wraps to a new line        │
│     a second line     ├─┤ └────────────────────────────────────────┘
│ Unicode works too: 🤓 │ │ ┌────────────────────────────┐
└───────────────────────┘ └─┤ Regular labels still works │
                            └────────────────────────────┘
]],
  },
  {
    name = "mindmap example 18",
    docs = { type = "mindmap", example = 18 },
    source = [[
---
config:
  layout: tidy-tree
---
mindmap
root((mindmap is a long thing))
  A
  B
  C
  D
]],
    drawing = [[
 ╭───────────────────────╮  ┌─ A
( mindmap is a long thing )─┼─ B
 ╰───────────────────────╯  ├─ C
                            └─ D
]],
  },
  {
    name = "a mindmap whose leaves leave their rows to the nodes below their siblings",
    source = [[
mindmap
  root((mindmap))
    Origins
    Research
      On effectiveness
      On automatic creation
    Tools
]],
    drawing = [[
 ╭───────╮  ┌─ Origins
( mindmap )─┼─ Research ─┬─ On effectiveness
 ╰───────╯  └─ Tools     └─ On automatic creation
]],
  },
  {
    name = "a mindmap with every shape and labels of two lines",
    source = [[
mindmap
  root[two<br/>lines]
    a((a<br/>circle))
      b{{a<br/>hexagon}}
        c))a bang((
        d)a cloud(
        e(rounded<br/>box)
    a text<br/>of two lines
    ((no id))
]],
    drawing = [[
                                           ╭────────╮
                                         ┌─┤ a bang │
                                         │ ╰────────╯
             ╭──────╮         ╱───────╲  │ ╭─────────╮
          ┌─(   a    )───────<    a    >─┼─┤ a cloud │
          │ ( circle )       < hexagon > │ ╰─────────╯
┌───────┐ │  ╰──────╯         ╲───────╱  │ ╭─────────╮
│  two  ├─┼─ a text                      └─┤ rounded │
│ lines │ │  of two lines                  │   box   │
└───────┘ │  ╭─────╮                       ╰─────────╯
          └─( no id )
             ╰─────╯
]],
  },
  {
    name = "a mindmap with a title and wide characters",
    source = [[
---
title: 計画
---
mindmap
  計画
    ["`**調査** と _設計_`"]
      実装
    試験
]],
    drawing = [[
              計画
        ┌──────────────┐
      ┌─┤ 調査 と 設計 ├─── 実装
計画 ─┤ └──────────────┘
      └─ 試験
]],
  },
  {
    name = "kanban example 1",
    docs = { type = "kanban", example = 1 },
    source = [[
kanban
  column1[Column Title]
    task1[Task Description]
]],
    drawing = [[
┌─ Column Title ───────────────────────────────────────────────────────────────┐
│┌────────────────────────────────────────────────────────────────────────────┐│
││ Task Description                                                           ││
│└────────────────────────────────────────────────────────────────────────────┘│
└──────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "kanban example 2",
    docs = { type = "kanban", example = 2 },
    source = [[
kanban
todo[Todo]
  id3[Update Database Function]@{ ticket: MC-2037, assigned: 'knsv', priority: 'High' }
]],
    drawing = [[
┌─ Todo ───────────────────────────────────────────────────────────────────────┐
│┌────────────────────────────────────────────────────────────────────────────┐│
││ Update Database Function                                                   ││
││ #MC-2037  @knsv  High                                                      ││
│└────────────────────────────────────────────────────────────────────────────┘│
└──────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "kanban example 3",
    docs = { type = "kanban", example = 3 },
    source = [[
---
config:
  kanban:
    ticketBaseUrl: 'https://mermaidchart.atlassian.net/browse/#TICKET#'
---
kanban
  Todo
    [Create Documentation]
    docs[Create Blog about the new diagram]
  [In progress]
    id6[Create renderer so that it works in all cases. We also add some extra text here for testing purposes. And some more just for the extra flare.]
  id9[Ready for deploy]
    id8[Design grammar]@{ assigned: 'knsv' }
  id10[Ready for test]
    id4[Create parsing tests]@{ ticket: MC-2038, assigned: 'K.Sveidqvist', priority: 'High' }
    id66[last item]@{ priority: 'Very Low', assigned: 'knsv' }
  id11[Done]
    id5[define getData]
    id2[Title of diagram is more than 100 chars when user duplicates diagram with 100 char]@{ ticket: MC-2036, priority: 'Very High'}
    id3[Update DB function]@{ ticket: MC-2037, assigned: knsv, priority: 'High' }

  id12[Can't reproduce]
    id3[Weird flickering in Firefox]
]],
    drawing = [[
┌─ Todo ───┐ ┌─ In ─────┐ ┌─ Ready ──┐ ┌─ Ready ──┐ ┌─ Done ───┐ ┌─ Can't ──┐
│          │ │  progre  │ │  for     │ │  for     │ │          │ │  reprod  │
│          │ │  ss      │ │  deploy  │ │  test    │ │          │ │  uce     │
│┌────────┐│ │┌────────┐│ │┌────────┐│ │┌────────┐│ │┌────────┐│ │┌────────┐│
││ Create ││ ││ Create ││ ││ Design ││ ││ Create ││ ││ define ││ ││ Weird  ││
││ Docume ││ ││ render ││ ││ gramma ││ ││ parsin ││ ││ getDat ││ ││ flicke ││
││ ntatio ││ ││ er so  ││ ││ r      ││ ││ g      ││ ││ a      ││ ││ ring   ││
││ n      ││ ││ that   ││ ││ @knsv  ││ ││ tests  ││ │└────────┘│ ││ in     ││
│└────────┘│ ││ it     ││ │└────────┘│ ││ #MC-20 ││ │┌────────┐│ ││ Firefo ││
│┌────────┐│ ││ works  ││ │          │ ││ 38     ││ ││ Title  ││ ││ x      ││
││ Create ││ ││ in all ││ │          │ ││ @K.Sve ││ ││ of     ││ │└────────┘│
││ Blog   ││ ││ cases. ││ │          │ ││ idqvis ││ ││ diagra ││ │          │
││ about  ││ ││ We     ││ │          │ ││ t      ││ ││ m is   ││ │          │
││ the    ││ ││ also   ││ │          │ ││ High   ││ ││ more   ││ │          │
││ new    ││ ││ add    ││ │          │ │└────────┘│ ││ than   ││ │          │
││ diagra ││ ││ some   ││ │          │ │┌────────┐│ ││ 100    ││ │          │
││ m      ││ ││ extra  ││ │          │ ││ last   ││ ││ chars  ││ │          │
│└────────┘│ ││ text   ││ │          │ ││ item   ││ ││ when   ││ │          │
│          │ ││ here   ││ │          │ ││ @knsv  ││ ││ user   ││ │          │
│          │ ││ for    ││ │          │ ││ Very   ││ ││ duplic ││ │          │
│          │ ││ testin ││ │          │ ││ Low    ││ ││ ates   ││ │          │
│          │ ││ g      ││ │          │ │└────────┘│ ││ diagra ││ │          │
│          │ ││ purpos ││ │          │ │          │ ││ m with ││ │          │
│          │ ││ es.    ││ │          │ │          │ ││ 100    ││ │          │
│          │ ││ And    ││ │          │ │          │ ││ char   ││ │          │
│          │ ││ some   ││ │          │ │          │ ││ #MC-20 ││ │          │
│          │ ││ more   ││ │          │ │          │ ││ 36     ││ │          │
│          │ ││ just   ││ │          │ │          │ ││ Very   ││ │          │
│          │ ││ for    ││ │          │ │          │ ││ High   ││ │          │
│          │ ││ the    ││ │          │ │          │ │└────────┘│ │          │
│          │ ││ extra  ││ │          │ │          │ │┌────────┐│ │          │
│          │ ││ flare. ││ │          │ │          │ ││ Update ││ │          │
│          │ │└────────┘│ │          │ │          │ ││ DB     ││ │          │
│          │ │          │ │          │ │          │ ││ functi ││ │          │
│          │ │          │ │          │ │          │ ││ on     ││ │          │
│          │ │          │ │          │ │          │ ││ #MC-20 ││ │          │
│          │ │          │ │          │ │          │ ││ 37     ││ │          │
│          │ │          │ │          │ │          │ ││ @knsv  ││ │          │
│          │ │          │ │          │ │          │ ││ High   ││ │          │
│          │ │          │ │          │ │          │ │└────────┘│ │          │
└──────────┘ └──────────┘ └──────────┘ └──────────┘ └──────────┘ └──────────┘
]],
  },
  {
    name = "kanban at the default width",
    source = [[
kanban
  todo[To do]
    docs[Write the documentation of the new option]
    site[Update the site]@{ ticket: 12, priority: Low }
  doing[In progress]
    draw["Draw kanban boards [again]"]@{ ticket: MC-31, assigned: 'knsv', priority: 'Very High' }
  done[Done]
    wrap[Wrap text to a width]@{ assigned: knsv }
    日本語のテキストを折り返す
]],
    drawing = [[
┌─ To do ────────────────┐ ┌─ In progress ──────────┐ ┌─ Done ─────────────────┐
│┌──────────────────────┐│ │┌──────────────────────┐│ │┌──────────────────────┐│
││ Write the            ││ ││ Draw kanban boards   ││ ││ Wrap text to a width ││
││ documentation of the ││ ││ [again]              ││ ││ @knsv                ││
││ new option           ││ ││ #MC-31  @knsv  Very  ││ │└──────────────────────┘│
│└──────────────────────┘│ ││ High                 ││ │┌──────────────────────┐│
│┌──────────────────────┐│ │└──────────────────────┘│ ││ 日本語のテキストを折 ││
││ Update the site      ││ │                        │ ││ り返す               ││
││ #12  Low             ││ │                        │ │└──────────────────────┘│
│└──────────────────────┘│ │                        │ │                        │
└────────────────────────┘ └────────────────────────┘ └────────────────────────┘
]],
  },
  {
    name = "kanban at a width of 40",
    width = 40,
    source = [[
kanban
  todo[To do]
    docs[Write the documentation of the new option]
    site[Update the site]@{ ticket: 12, priority: Low }
  doing[In progress]
    draw["Draw kanban boards [again]"]@{ ticket: MC-31, assigned: 'knsv', priority: 'Very High' }
  done[Done]
    wrap[Wrap text to a width]@{ assigned: knsv }
    日本語のテキストを折り返す
]],
    drawing = [[
┌─ To do ──┐ ┌─ In ─────┐ ┌─ Done ───┐
│          │ │  progre  │ │          │
│          │ │  ss      │ │          │
│┌────────┐│ │┌────────┐│ │┌────────┐│
││ Write  ││ ││ Draw   ││ ││ Wrap   ││
││ the    ││ ││ kanban ││ ││ text   ││
││ docume ││ ││ boards ││ ││ to a   ││
││ ntatio ││ ││ [again ││ ││ width  ││
││ n of   ││ ││ ]      ││ ││ @knsv  ││
││ the    ││ ││ #MC-31 ││ │└────────┘│
││ new    ││ ││ @knsv  ││ │┌────────┐│
││ option ││ ││ Very   ││ ││ 日本語 ││
│└────────┘│ ││ High   ││ ││ のテキ ││
│┌────────┐│ │└────────┘│ ││ ストを ││
││ Update ││ │          │ ││ 折り返 ││
││ the    ││ │          │ ││ す     ││
││ site   ││ │          │ │└────────┘│
││ #12    ││ │          │ │          │
││ Low    ││ │          │ │          │
│└────────┘│ │          │ │          │
└──────────┘ └──────────┘ └──────────┘
]],
  },
  {
    name = "kanban at a width of 120",
    width = 120,
    source = [[
kanban
  todo[To do]
    docs[Write the documentation of the new option]
    site[Update the site]@{ ticket: 12, priority: Low }
  doing[In progress]
    draw["Draw kanban boards [again]"]@{ ticket: MC-31, assigned: 'knsv', priority: 'Very High' }
  done[Done]
    wrap[Wrap text to a width]@{ assigned: knsv }
    日本語のテキストを折り返す
]],
    drawing = [[
┌─ To do ─────────────────────────────┐ ┌─ In progress ───────────────────────┐ ┌─ Done ──────────────────────────────┐
│┌───────────────────────────────────┐│ │┌───────────────────────────────────┐│ │┌───────────────────────────────────┐│
││ Write the documentation of the    ││ ││ Draw kanban boards [again]        ││ ││ Wrap text to a width              ││
││ new option                        ││ ││ #MC-31  @knsv  Very High          ││ ││ @knsv                             ││
│└───────────────────────────────────┘│ │└───────────────────────────────────┘│ │└───────────────────────────────────┘│
│┌───────────────────────────────────┐│ │                                     │ │┌───────────────────────────────────┐│
││ Update the site                   ││ │                                     │ ││ 日本語のテキストを折り返す        ││
││ #12  Low                          ││ │                                     │ │└───────────────────────────────────┘│
│└───────────────────────────────────┘│ │                                     │ │                                     │
└─────────────────────────────────────┘ └─────────────────────────────────────┘ └─────────────────────────────────────┘
]],
  },
  {
    name = "kanban with long titles and front matter",
    width = 30,
    source = [[
---
title: The board of the release that comes after this one
---
kanban
a[Waiting for a review]
b["Done<br>#quot;really#quot;"]
	t(A task) %% no comment
	:::urgent
	::icon(mdi:check)
	u@{
	  label: "Another } task"
	  assigned: Jane Doe
	}
a
]],
    drawing = [[
The board of the release that
    comes after this one
┌─ Waiting ──┐ ┌─ Done ─────┐
│  for a     │ │  "really"  │
│  review    │ │            │
│            │ │┌──────────┐│
│            │ ││ A task   ││
│            │ │└──────────┘│
│            │ │┌──────────┐│
│            │ ││ Another  ││
│            │ ││ } task   ││
│            │ ││ @Jane    ││
│            │ ││ Doe      ││
│            │ │└──────────┘│
└────────────┘ └────────────┘
]],
  },
  {
    name = "gitgraph example 1",
    docs = { type = "gitgraph", example = 1 },
    source = [[
---
title: Example Git diagram
---
gitGraph
   commit
   commit
   branch develop
   checkout develop
   commit
   commit
   checkout main
   merge develop
   commit
   commit
]],
    drawing = [[
       Example Git diagram
main     ●───●─┬───────┬─●───●───●
               │       │
develop        ╰─●───●─╯
]],
  },
  {
    name = "gitgraph example 2",
    docs = { type = "gitgraph", example = 2 },
    source = [[
gitGraph
   commit
   commit
   commit
]],
    drawing = [[
main  ●───●───●
]],
  },
  {
    name = "gitgraph example 3",
    docs = { type = "gitgraph", example = 3 },
    source = [[
gitGraph
   commit id: "Alpha"
   commit id: "Beta"
   commit id: "Gamma"
]],
    drawing = [[
main  ●──────●─────●
      Alpha  Beta  Gamma
]],
  },
  {
    name = "gitgraph example 4",
    docs = { type = "gitgraph", example = 4 },
    source = [[
gitGraph
   commit id: "Normal"
   commit
   commit id: "Reverse" type: REVERSE
   commit
   commit id: "Highlight" type: HIGHLIGHT
   commit
]],
    drawing = [[
main  ●───────●───✖────────●───■──────────●
      Normal      Reverse      Highlight
]],
  },
  {
    name = "gitgraph example 5",
    docs = { type = "gitgraph", example = 5 },
    source = [[
gitGraph
   commit
   commit id: "Normal" tag: "v1.0.0"
   commit
   commit id: "Reverse" type: REVERSE tag: "RC_1"
   commit
   commit id: "Highlight" type: HIGHLIGHT tag: "8.8.4"
   commit
]],
    drawing = [[
          [v1.0.0]      [RC_1]       [8.8.4]
main  ●───●─────────●───✖────────●───■──────────●
          Normal        Reverse      Highlight
]],
  },
  {
    name = "gitgraph example 6",
    docs = { type = "gitgraph", example = 6 },
    source = [[
gitGraph
   commit
   commit
   branch develop
   commit
   commit
   commit
]],
    drawing = [[
main     ●───●─╮
               │
develop        ╰─●───●───●
]],
  },
  {
    name = "gitgraph example 7",
    docs = { type = "gitgraph", example = 7 },
    source = [[
gitGraph
   commit
   commit
   branch develop
   commit
   commit
   commit
   checkout main
   commit
   commit
]],
    drawing = [[
main     ●───●─┬─────────────●───●
               │
develop        ╰─●───●───●
]],
  },
  {
    name = "gitgraph example 8",
    docs = { type = "gitgraph", example = 8 },
    source = [[
gitGraph
   commit
   commit
   branch develop
   commit
   commit
   commit
   checkout main
   commit
   commit
   merge develop
   commit
   commit
]],
    drawing = [[
main     ●───●─┬─────────────●───●─┬─●───●───●
               │                   │
develop        ╰─●───●───●─────────╯
]],
  },
  {
    name = "gitgraph example 9",
    docs = { type = "gitgraph", example = 9 },
    source = [[
gitGraph
   commit id: "1"
   commit id: "2"
   branch nice_feature
   checkout nice_feature
   commit id: "3"
   checkout main
   commit id: "4"
   checkout nice_feature
   branch very_nice_feature
   checkout very_nice_feature
   commit id: "5"
   checkout main
   commit id: "6"
   checkout nice_feature
   commit id: "7"
   checkout main
   merge nice_feature id: "customID" tag: "customTag" type: REVERSE
   checkout very_nice_feature
   commit id: "8"
   checkout main
   commit id: "9"
]],
    drawing = [[
                                               [customTag]
main               ●───●─┬─────●───────●─────┬─✖────────────────●
                   1   2 │     4       6     │ customID         9
                         │                   │
nice_feature             ╰─●─┬─────────────●─╯
                           3 │             7
                             │
very_nice_feature            ╰─────●────────────────────────●
                                   5                        8
]],
  },
  {
    name = "gitgraph example 10",
    docs = { type = "gitgraph", example = 10 },
    source = [[
gitGraph
    commit id: "ZERO"
    branch develop
    branch release
    commit id:"A"
    checkout main
    commit id:"ONE"
    checkout develop
    commit id:"B"
    checkout main
    merge develop id:"MERGE"
    commit id:"TWO"
    checkout release
    cherry-pick id:"MERGE" parent:"B"
    commit id:"THREE"
    checkout develop
    commit id:"C"
]],
    drawing = [[
main     ●────┬─────●──────┬─●─────┬─●
         ZERO │     ONE    │ MERGE ┆ TWO
              │            │       ╰┄┄┄┄┄╮
develop       ├──────────●─┴─────────────┆──────────────────────────────────────●
              │          B               ┆                                      C
              │                          ┆
              │                          ┆ [cherry-pick:MERGE|parent:B]
release       ╰─●────────────────────────┴─●─────────────────────────────●
                A                                                        THREE
]],
  },
  {
    name = "gitgraph example 11",
    docs = { type = "gitgraph", example = 11 },
    source = [[
---
config:
  logLevel: 'debug'
  theme: 'base'
  gitGraph:
    showBranches: false
---
      gitGraph
        commit
        branch hotfix
        checkout hotfix
        commit
        branch develop
        checkout develop
        commit id:"ash" tag:"abc"
        branch featureB
        checkout featureB
        commit type:HIGHLIGHT
        checkout main
        checkout hotfix
        commit type:NORMAL
        checkout develop
        commit type:REVERSE
        checkout featureB
        commit
        checkout main
        merge hotfix
        checkout featureB
        commit
        checkout develop
        branch featureA
        commit
        checkout develop
        merge hotfix
        checkout featureA
        commit
        checkout featureB
        commit
        checkout develop
        merge featureA
        branch release
        checkout release
        commit
        checkout main
        commit
        checkout release
        merge main
        checkout develop
        merge release
]],
    drawing = [[
main      ●─┬───────────────────────────┬─●───────────────────────────────●─╮
            │                           │                                   │
hotfix      ╰─●─┬─────────────●─────────┴───────────╮                       │
                │                                   │                       │
                │ [abc]                             │                       │
develop         ╰─●─────┬─────────✖─┬───────────────┴─●─────────┬─●─┬───────│───┬─●
                  ash   │           │                           │   │       │   │
                        │           │                           │   │       │   │
featureB                ╰─■─────────│─●───────●───────────────● │   │       │   │
                                    │                           │   │       │   │
featureA                            ╰─────────────●───────●─────╯   │       │   │
                                                                    │       │   │
release                                                             ╰─●─────┴─●─╯
]],
  },
  {
    name = "gitgraph example 12",
    docs = { type = "gitgraph", example = 12 },
    source = [[
---
config:
  logLevel: 'debug'
  theme: 'base'
  gitGraph:
    rotateCommitLabel: true
---
gitGraph
  commit id: "feat(api): ..."
  commit id: "a"
  commit id: "b"
  commit id: "fix(client): .extra long label.."
  branch c2
  commit id: "feat(modules): ..."
  commit id: "test(client): ..."
  checkout main
  commit id: "fix(api): ..."
  commit id: "ci: ..."
  branch b1
  commit
  branch b2
  commit
]],
    drawing = [[
main  ●───────────────●───●───●────────────────────────┬────────────────────────────────────────●──────────────●───────╮
      feat(api): ...  a   b   fix(client): .extra long │                                        fix(api): ...  ci: ... │
                              label..                  │                                                               │
                                                       │                                                               │
c2                                                     ╰─●───────────────────●                                         │
                                                         feat(modules): ...  test(client): ...                         │
                                                                                                                       │
b1                                                                                                                     ╰─●─╮
                                                                                                                           │
b2                                                                                                                         ╰─●
]],
  },
  {
    name = "gitgraph example 14",
    docs = { type = "gitgraph", example = 14 },
    source = [[
---
config:
  logLevel: 'debug'
  theme: 'base'
  gitGraph:
    showBranches: false
    showCommitLabel: false
---
      gitGraph
        commit
        branch hotfix
        checkout hotfix
        commit
        branch develop
        checkout develop
        commit id:"ash"
        branch featureB
        checkout featureB
        commit type:HIGHLIGHT
        checkout main
        checkout hotfix
        commit type:NORMAL
        checkout develop
        commit type:REVERSE
        checkout featureB
        commit
        checkout main
        merge hotfix
        checkout featureB
        commit
        checkout develop
        branch featureA
        commit
        checkout develop
        merge hotfix
        checkout featureA
        commit
        checkout featureB
        commit
        checkout develop
        merge featureA
        branch release
        checkout release
        commit
        checkout main
        commit
        checkout release
        merge main
        checkout develop
        merge release
]],
    drawing = [[
main      ●─┬─────────────────────────┬─●───────────────────────────────●─╮
            │                         │                                   │
hotfix      ╰─●─┬───────────●─────────┴───────────╮                       │
                │                                 │                       │
develop         ╰─●───┬─────────✖─┬───────────────┴─●─────────┬─●─┬───────│───┬─●
                  ash │           │                           │   │       │   │
                      │           │                           │   │       │   │
featureB              ╰─■─────────│─●───────●───────────────● │   │       │   │
                                  │                           │   │       │   │
featureA                          ╰─────────────●───────●─────╯   │       │   │
                                                                  │       │   │
release                                                           ╰─●─────┴─●─╯
]],
  },
  {
    name = "gitgraph example 16",
    docs = { type = "gitgraph", example = 16 },
    source = [[
---
config:
  logLevel: 'debug'
  theme: 'base'
  gitGraph:
    showBranches: true
    showCommitLabel: true
---
      gitGraph
      commit
      branch test1 order: 3
      branch test2 order: 2
      branch test3 order: 1
]],
    drawing = [[
main   ●

test3

test2

test1
]],
  },
  {
    name = "gitgraph example 17",
    docs = { type = "gitgraph", example = 17 },
    source = [[
---
config:
  logLevel: 'debug'
  theme: 'base'
  gitGraph:
    showBranches: true
    showCommitLabel: true
    mainBranchOrder: 2
---
      gitGraph
      commit
      branch test1 order: 3
      branch test2
      branch test3
      branch test4 order: 1
]],
    drawing = [[
main   ●

test2

test3

test4

test1
]],
  },
  {
    name = "gitgraph example 18",
    docs = { type = "gitgraph", example = 18 },
    source = [[
gitGraph LR:
   commit
   commit
   branch develop
   commit
   commit
   checkout main
   commit
   commit
   merge develop
   commit
   commit
]],
    drawing = [[
main     ●───●─┬─────────●───●─┬─●───●───●
               │               │
develop        ╰─●───●─────────╯
]],
  },
  {
    name = "gitgraph example 19",
    docs = { type = "gitgraph", example = 19 },
    source = [[
gitGraph TB:
   commit
   commit
   branch develop
   commit
   commit
   checkout main
   commit
   commit
   merge develop
   commit
   commit
]],
    drawing = [[
main  develop
●
│
●
├─────╮
│     ●
│     │
│     ●
│     │
●     │
│     │
●     │
├─────╯
●
│
●
│
●
]],
  },
  {
    name = "gitgraph example 20",
    docs = { type = "gitgraph", example = 20 },
    source = [[
gitGraph BT:
   commit
   commit
   branch develop
   commit
   commit
   checkout main
   commit
   commit
   merge develop
   commit
   commit
]],
    drawing = [[
●
│
●
│
●
├─────╮
●     │
│     │
●     │
│     │
│     ●
│     │
│     ●
├─────╯
●
│
●
main  develop
]],
  },
  {
    name = "gitgraph example 21",
    docs = { type = "gitgraph", example = 21 },
    source = [[
---
config:
  gitGraph:
    parallelCommits: false
---
gitGraph:
  commit
  branch develop
  commit
  commit
  checkout main
  commit
  commit
]],
    drawing = [[
main     ●─┬─────────●───●
           │
develop    ╰─●───●
]],
  },
  {
    name = "gitgraph example 25",
    docs = { type = "gitgraph", example = 25 },
    source = [[
---
config:
  logLevel: 'debug'
  theme: 'default'
---
      gitGraph
        commit type:HIGHLIGHT
        branch hotfix
        checkout hotfix
        commit
        branch develop
        checkout develop
        commit id:"ash" tag:"abc"
        branch featureB
        checkout featureB
        commit type:HIGHLIGHT
        checkout main
        checkout hotfix
        commit type:NORMAL
        checkout develop
        commit type:REVERSE
        checkout featureB
        commit
        checkout main
        merge hotfix
        checkout featureB
        commit
        checkout develop
        branch featureA
        commit
        checkout develop
        merge hotfix
        checkout featureA
        commit
        checkout featureB
        commit
        checkout develop
        merge featureA
        branch release
        checkout release
        commit
        checkout main
        commit
        checkout release
        merge main
        checkout develop
        merge release
]],
    drawing = [[
main      ■─┬───────────────────────────┬─●───────────────────────────────●─╮
            │                           │                                   │
hotfix      ╰─●─┬─────────────●─────────┴───────────╮                       │
                │                                   │                       │
                │ [abc]                             │                       │
develop         ╰─●─────┬─────────✖─┬───────────────┴─●─────────┬─●─┬───────│───┬─●
                  ash   │           │                           │   │       │   │
                        │           │                           │   │       │   │
featureB                ╰─■─────────│─●───────●───────────────● │   │       │   │
                                    │                           │   │       │   │
featureA                            ╰─────────────●───────●─────╯   │       │   │
                                                                    │       │   │
release                                                             ╰─●─────┴─●─╯
]],
  },
  {
    name = "gitgraph example 28",
    docs = { type = "gitgraph", example = 28 },
    source = [[
---
config:
  logLevel: 'debug'
  theme: 'classic'
---
       gitGraph
       commit
       branch develop
       commit tag:"v1.0.0"
       commit
       checkout main
       commit type: HIGHLIGHT
       commit
       merge develop
       commit
       branch featureA
       commit
]],
    drawing = [[
main      ●─┬───────────────■───●─┬─●───●─╮
            │                     │       │
            │ [v1.0.0]            │       │
develop     ╰─●─────────●─────────╯       │
                                          │
featureA                                  ╰─●
]],
  },
  {
    name = "gitgraph example 30",
    docs = { type = "gitgraph", example = 30 },
    source = [[
---
config:
  logLevel: 'debug'
  theme: 'classic'
  themeVariables:
    'gitBranchLabel0': '#ffffff'
    'gitBranchLabel1': '#ffffff'
    'gitBranchLabel2': '#ffffff'
    'gitBranchLabel3': '#ffffff'
    'gitBranchLabel4': '#ffffff'
    'gitBranchLabel5': '#ffffff'
    'gitBranchLabel6': '#ffffff'
    'gitBranchLabel7': '#ffffff'
    'gitBranchLabel8': '#ffffff'
    'gitBranchLabel9': '#ffffff'
---
  gitGraph
    checkout main
    branch branch1
    branch branch2
    branch branch3
    branch branch4
    branch branch5
    branch branch6
    branch branch7
    branch branch8
    branch branch9
    checkout branch1
    commit
]],
    drawing = [[
main

branch1  ●

branch2

branch3

branch4

branch5

branch6

branch7

branch8

branch9
]],
  },
  {
    name = "gitgraph from top to bottom",
    source = [[
gitGraph TB:
  commit id: "init"
  branch develop
  commit id: "add a parser"
  branch feature/tags order: 1
  commit id: "draw tags" type: HIGHLIGHT
  checkout develop
  merge feature/tags tag: "rc"
  checkout main
  cherry-pick id: "draw tags"
  merge develop id: "release" tag: "v1.0" tag: "stable"
]],
    drawing = [[
main                       develop          feature/tags
● init
├──────────────────────────╮
│                          ● add a parser
│                          ├────────────────╮
│                          │                ■ draw tags
│                          │              ╭┄┤
│                          ├────────────────╯
│                          ● [rc]         ┆
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄╯
● [cherry-pick:draw tags]  │
├──────────────────────────╯
● release [v1.0] [stable]
]],
  },
  {
    name = "gitgraph from bottom to top",
    source = [[
gitGraph BT:
  title Releases
  commit id: "one"
  branch hotfix
  commit id: "two" type: REVERSE tag: "bad"
  commit id: "three<br>over two lines"
  checkout main
  merge hotfix
  commit
]],
    drawing = [[
       Releases
●
│
●
├──────╮
│      │ three
│      ● over two lines
│      │
│      ✖ two [bad]
├──────╯
● one
main   hotfix
]],
  },
  {
    name = "gitgraph with lines that cross",
    source = [[
gitGraph
  commit id: "a"
  branch one
  commit id: "b"
  branch two
  commit id: "c"
  branch three
  commit id: "d"
  checkout one
  commit id: "e"
  checkout main
  cherry-pick id: "d"
  cherry-pick id: "b" tag: ""
  merge two
  checkout three
  merge main
  checkout one
  merge three tag: "all"
]],
    drawing = [[
                             [cherry-pick:d]
main   ●─┬─────────────────┬─●───────────────┬─●─┬─●─╮
       a │                 ┆                 ┆   │   │
         │     ╭┄┄┄┄┄┄┄┄┄┄┄┆┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄╯   │   │
         │     ┆           ┆                     │   │     [all]
one      ╰─●─┬─┴─────────●─┆─────────────────────│───│───┬─●
           b │           e ┆                     │   │   │
             │             ┆                     │   │   │
two          ╰───●─┬───────┆─────────────────────╯   │   │
                 c │       ┆                         │   │
                   │   ╭┄┄┄╯                         │   │
three              ╰─●─┴─────────────────────────────┴─●─╯
                     d
]],
  },
  {
    name = "ishikawa example 1",
    docs = { type = "ishikawa", example = 1 },
    source = [[
ishikawa
    Blurry Photo
    Process
        Out of focus
        Shutter speed too slow
        Protective film not removed
        Beautification filter applied
    User
        Shaky hands
    Equipment
        LENS
            Inappropriate lens
            Damaged lens
            Dirty lens
        SENSOR
            Damaged sensor
            Dirty sensor
    Environment
        Subject moved too quickly
        Too dark
]],
    drawing = [[
Process                                Equipment
   │                                       │
   ├─ Out of focus                         ├─ LENS
   ├─ Shutter speed too slow               │  ├─ Inappropriate lens
   ├─ Protective film not removed          │  ├─ Damaged lens
   ├─ Beautification filter applied        │  └─ Dirty lens
   │                                       ├─ SENSOR
   │                                       │  ├─ Damaged sensor
   │                                       │  └─ Dirty sensor             ┌──────────────┐
───┼───────────────────────────────────────┼─────────────────────────────►│ Blurry Photo │
   │                                       ├─ Subject moved too quickly   └──────────────┘
   ├─ Shaky hands                          ├─ Too dark
   │                                       │
 User                                 Environment
]],
  },
  {
    name = "an Ishikawa diagram with causes of two levels",
    source = [[
ishikawa
    Late delivery
    Methods
        No checklist
            Nobody owns it
            Old one is lost
        Rework
    People
        New team
            No training
                Budget cut
    Machines
        Printer fails
            Worn parts
    Materials
        Paper is late
            One supplier
]],
    drawing = [[
Methods                    Machines
   │                           │
   ├─ No checklist             ├─ Printer fails
   │  ├─ Nobody owns it        │  └─ Worn parts
   │  └─ Old one is lost       │
   ├─ Rework                   │                    ┌───────────────┐
───┼───────────────────────────┼───────────────────►│ Late delivery │
   ├─ New team                 │                    └───────────────┘
   │  └─ No training           ├─ Paper is late
   │     └─ Budget cut         │  └─ One supplier
   │                           │
People                     Materials
]],
  },
  {
    name = "an Ishikawa diagram with only an effect",
    source = [[
ishikawa
    Late delivery
]],
    drawing = [[
      ┌───────────────┐
─────►│ Late delivery │
      └───────────────┘
]],
  },
  {
    name = "an Ishikawa diagram with long labels, wide characters and styling",
    source = [[
ishikawa-beta 納期の遅れ<br/>50 %% of orders
  %% the people first
  人:::urgent
      経験不足
          "`**No** _training_`"
  A cause with a name that is too long for one line of the drawing ::icon(fa:clock)
    A sub-cause that says a lot about the reason and wraps too
      Why
    Next
  classDef urgent fill:#f96
  Method
]],
    drawing = [[
                   人                                          Method
                    │                                             │
                    ├─ 経験不足                                   │
                    │  └─ No training                             │     ┌─────────────────┐
────────────────────┼─────────────────────────────────────────────┴────►│   納期の遅れ    │
                    ├─ A sub-cause that says a lot about the            │ 50 %% of orders │
                    │  reason and wraps too                             └─────────────────┘
                    │  └─ Why
                    ├─ Next
                    │
A cause with a name that is too long for
         one line of the drawing
]],
  },
  {
    name = "timeline example 1",
    docs = { type = "timeline", example = 1 },
    source = [[
timeline
    title History of Social Media Platform
    2002 : LinkedIn
    2004 : Facebook
         : Google
    2005 : YouTube
    2006 : Twitter
]],
    drawing = [[
History of Social Media Platform
●─ 2002 ── LinkedIn
│
●─ 2004 ── Facebook
│          Google
│
●─ 2005 ── YouTube
│
●─ 2006 ── Twitter
]],
  },
  {
    name = "timeline example 2",
    docs = { type = "timeline", example = 2 },
    source = [[
timeline
    title History of Social Media Platform
    2002 : LinkedIn
    2004 : Facebook : Google
    2005 : YouTube
    2006 : Twitter
]],
    drawing = [[
History of Social Media Platform
●─ 2002 ── LinkedIn
│
●─ 2004 ── Facebook
│          Google
│
●─ 2005 ── YouTube
│
●─ 2006 ── Twitter
]],
  },
  {
    name = "timeline example 3",
    docs = { type = "timeline", example = 3 },
    source = [[
timeline
    title Timeline of Industrial Revolution
    section 17th-20th century
        Industry 1.0 : Machinery, Water power, Steam <br>power
        Industry 2.0 : Electricity, Internal combustion engine, Mass production
        Industry 3.0 : Electronics, Computers, Automation
    section 21st century
        Industry 4.0 : Internet, Robotics, Internet of Things
        Industry 5.0 : Artificial intelligence, Big data, 3D printing
]],
    drawing = [[
Timeline of Industrial Revolution

17th-20th century
●─ Industry 1.0 ── Machinery, Water power, Steam
│                  power
│
●─ Industry 2.0 ── Electricity, Internal combustion engine, Mass production
│
●─ Industry 3.0 ── Electronics, Computers, Automation

21st century
●─ Industry 4.0 ── Internet, Robotics, Internet of Things
│
●─ Industry 5.0 ── Artificial intelligence, Big data, 3D printing
]],
  },
  {
    name = "timeline example 4",
    docs = { type = "timeline", example = 4 },
    source = [[
timeline
        title England's History Timeline
        section Stone Age
          7600 BC : Britain's oldest known house was built in Orkney, Scotland
          6000 BC : Sea levels rise and Britain becomes an island.<br> The people who live here are hunter-gatherers.
        section Bronze Age
          2300 BC : People arrive from Europe and settle in Britain. <br>They bring farming and metalworking.
                  : New styles of pottery and ways of burying the dead appear.
          2200 BC : The last major building works are completed at Stonehenge.<br> People now bury their dead in stone circles.
                  : The first metal objects are made in Britain. Some other nice things happen. It is a good time to be alive.
]],
    drawing = [[
England's History Timeline

Stone Age
●─ 7600 BC ── Britain's oldest known house was built in Orkney, Scotland
│
●─ 6000 BC ── Sea levels rise and Britain becomes an island.
│             The people who live here are hunter-gatherers.

Bronze Age
●─ 2300 BC ── People arrive from Europe and settle in Britain.
│             They bring farming and metalworking.
│
│             New styles of pottery and ways of burying the dead appear.
│
●─ 2200 BC ── The last major building works are completed at Stonehenge.
│             People now bury their dead in stone circles.
│
│             The first metal objects are made in Britain. Some other nice
│             things happen. It is a good time to be alive.
]],
  },
  {
    name = "timeline example 5",
    docs = { type = "timeline", example = 5 },
    source = [[
timeline
        title MermaidChart 2023 Timeline
        section 2023 Q1 <br> Release Personal Tier
          Bullet 1 : sub-point 1a : sub-point 1b
               : sub-point 1c
          Bullet 2 : sub-point 2a : sub-point 2b
        section 2023 Q2 <br> Release XYZ Tier
          Bullet 3 : sub-point <br> 3a : sub-point 3b
               : sub-point 3c
          Bullet 4 : sub-point 4a : sub-point 4b
]],
    drawing = [[
MermaidChart 2023 Timeline

2023 Q1
Release Personal Tier
●─ Bullet 1 ── sub-point 1a
│              sub-point 1b
│              sub-point 1c
│
●─ Bullet 2 ── sub-point 2a
│              sub-point 2b

2023 Q2
Release XYZ Tier
●─ Bullet 3 ── sub-point
│              3a
│
│              sub-point 3b
│
│              sub-point 3c
│
●─ Bullet 4 ── sub-point 4a
│              sub-point 4b
]],
  },
  {
    name = "timeline example 6",
    docs = { type = "timeline", example = 6 },
    source = [[
timeline TD
  title MermaidChart 2023 Timeline
    section 2023 Q1 <br> Release Personal Tier
      Bullet 1 : sub-point 1a : sub-point 1b
      Bullet 2 : sub-point 2a : sub-point 2b
    section 2023 Q2 <br> Release XYZ Tier
      Bullet 3 : sub-point <br> 3a : sub-point 3b
      Bullet 4 : sub-point 4a : sub-point 4b
]],
    drawing = [[
MermaidChart 2023 Timeline

2023 Q1
Release Personal Tier
●─ Bullet 1 ── sub-point 1a
│              sub-point 1b
│
●─ Bullet 2 ── sub-point 2a
│              sub-point 2b

2023 Q2
Release XYZ Tier
●─ Bullet 3 ── sub-point
│              3a
│
│              sub-point 3b
│
●─ Bullet 4 ── sub-point 4a
│              sub-point 4b
]],
  },
  {
    name = "timeline example 7",
    docs = { type = "timeline", example = 7 },
    source = [[
    timeline
        title History of Social Media Platform
          2002 : LinkedIn
          2004 : Facebook : Google
          2005 : YouTube
          2006 : Twitter
]],
    drawing = [[
History of Social Media Platform
●─ 2002 ── LinkedIn
│
●─ 2004 ── Facebook
│          Google
│
●─ 2005 ── YouTube
│
●─ 2006 ── Twitter
]],
  },
  {
    name = "timeline example 8",
    docs = { type = "timeline", example = 8 },
    source = [[
---
config:
  timeline:
    disableMulticolor: true
---
    timeline
        title History of Social Media Platform
          2002 : LinkedIn
          2004 : Facebook : Google
          2005 : YouTube
          2006 : Twitter
]],
    drawing = [[
History of Social Media Platform
●─ 2002 ── LinkedIn
│
●─ 2004 ── Facebook
│          Google
│
●─ 2005 ── YouTube
│
●─ 2006 ── Twitter
]],
  },
  {
    name = "timeline example 9",
    docs = { type = "timeline", example = 9 },
    source = [[
---
config:
  logLevel: 'debug'
  theme: 'classic'
  themeVariables:
    cScale0: '#ff0000'
    cScaleLabel0: '#ffffff'
    cScale1: '#00ff00'
    cScale2: '#0000ff'
    cScaleLabel2: '#ffffff'
---
       timeline
        title History of Social Media Platform
          2002 : LinkedIn
          2004 : Facebook : Google
          2005 : YouTube
          2006 : Twitter
          2007 : Tumblr
          2008 : Instagram
          2010 : Pinterest
]],
    drawing = [[
History of Social Media Platform
●─ 2002 ── LinkedIn
│
●─ 2004 ── Facebook
│          Google
│
●─ 2005 ── YouTube
│
●─ 2006 ── Twitter
│
●─ 2007 ── Tumblr
│
●─ 2008 ── Instagram
│
●─ 2010 ── Pinterest
]],
  },
  {
    name = "timeline example 10",
    docs = { type = "timeline", example = 10 },
    source = [[
---
config:
  logLevel: 'debug'
  theme: 'base'
  timeline:
    disableMulticolor: true
---
    timeline
        title History of Social Media Platform
          2002 : LinkedIn
          2004 : Facebook : Google
          2005 : YouTube
          2006 : Twitter
          2007 : Tumblr
          2008 : Instagram
          2010 : Pinterest
]],
    drawing = [[
History of Social Media Platform
●─ 2002 ── LinkedIn
│
●─ 2004 ── Facebook
│          Google
│
●─ 2005 ── YouTube
│
●─ 2006 ── Twitter
│
●─ 2007 ── Tumblr
│
●─ 2008 ── Instagram
│
●─ 2010 ── Pinterest
]],
  },
  {
    name = "timeline example 11",
    docs = { type = "timeline", example = 11 },
    source = [[
---
config:
  logLevel: 'debug'
  theme: 'forest'
---
    timeline
        title History of Social Media Platform
          2002 : LinkedIn
          2004 : Facebook : Google
          2005 : YouTube
          2006 : Twitter
          2007 : Tumblr
          2008 : Instagram
          2010 : Pinterest
]],
    drawing = [[
History of Social Media Platform
●─ 2002 ── LinkedIn
│
●─ 2004 ── Facebook
│          Google
│
●─ 2005 ── YouTube
│
●─ 2006 ── Twitter
│
●─ 2007 ── Tumblr
│
●─ 2008 ── Instagram
│
●─ 2010 ── Pinterest
]],
  },
  {
    name = "timeline example 12",
    docs = { type = "timeline", example = 12 },
    source = [[
---
config:
  logLevel: 'debug'
  theme: 'dark'
---
    timeline
        title History of Social Media Platform
          2002 : LinkedIn
          2004 : Facebook : Google
          2005 : YouTube
          2006 : Twitter
          2007 : Tumblr
          2008 : Instagram
          2010 : Pinterest
]],
    drawing = [[
History of Social Media Platform
●─ 2002 ── LinkedIn
│
●─ 2004 ── Facebook
│          Google
│
●─ 2005 ── YouTube
│
●─ 2006 ── Twitter
│
●─ 2007 ── Tumblr
│
●─ 2008 ── Instagram
│
●─ 2010 ── Pinterest
]],
  },
  {
    name = "timeline example 13",
    docs = { type = "timeline", example = 13 },
    source = [[
---
config:
  logLevel: 'debug'
  theme: 'default'
---
    timeline
        title History of Social Media Platform
          2002 : LinkedIn
          2004 : Facebook : Google
          2005 : YouTube
          2006 : Twitter
          2007 : Tumblr
          2008 : Instagram
          2010 : Pinterest
]],
    drawing = [[
History of Social Media Platform
●─ 2002 ── LinkedIn
│
●─ 2004 ── Facebook
│          Google
│
●─ 2005 ── YouTube
│
●─ 2006 ── Twitter
│
●─ 2007 ── Tumblr
│
●─ 2008 ── Instagram
│
●─ 2010 ── Pinterest
]],
  },
  {
    name = "timeline example 14",
    docs = { type = "timeline", example = 14 },
    source = [[
---
config:
  logLevel: 'debug'
  theme: 'neutral'
---
    timeline
        title History of Social Media Platform
          2002 : LinkedIn
          2004 : Facebook : Google
          2005 : YouTube
          2006 : Twitter
          2007 : Tumblr
          2008 : Instagram
          2010 : Pinterest
]],
    drawing = [[
History of Social Media Platform
●─ 2002 ── LinkedIn
│
●─ 2004 ── Facebook
│          Google
│
●─ 2005 ── YouTube
│
●─ 2006 ── Twitter
│
●─ 2007 ── Tumblr
│
●─ 2008 ── Instagram
│
●─ 2010 ── Pinterest
]],
  },
  {
    name = "timeline with sections at 40",
    width = 40,
    source = [[
timeline LR
title A plan of the releases that come<br>after this one
Before : #quot;Idea#quot; : 100%% sure
section First half
Q1 : Write the parser, the layout and the documentation of the new type:::big
   : Release
January and February : 日本語のテキストを折り返すことができる長い出来事
section Second half
Q3
classDef big fill:#f00
]],
    drawing = [[
A plan of the releases that come
after this one
●─ Before ─────── "Idea"
│                 100%% sure

First half
●─ Q1 ─────────── Write the parser,
│                 the layout and
│                 the documentation
│                 of the new type
│
│                 Release
│
●─ January and ── 日本語のテキスト
│  February       を折り返すことが
│                 できる長い出来事

Second half
●─ Q3
]],
  },
  {
    name = "timeline TD with a title in the front matter",
    source = [[
---
title: Social media
---
timeline TD
    2002 : LinkedIn
    2004 : Facebook : Google %% and more
    style 2002 fill:#f00
]],
    drawing = [[
Social media
●─ 2002 ── LinkedIn
│
●─ 2004 ── Facebook
│          Google
]],
  },
  {
    name = "journey example 1",
    docs = { type = "journey", example = 1 },
    source = [[
journey
    title My working day
    section Go to work
      Make tea: 5: Me
      Go upstairs: 3: Me
      Do work: 1: Me, Cat
    section Go home
      Go downstairs: 5: Me
      Sit down: 5: Me
]],
    drawing = [[
 My working day
 Go to work
   Make tea        █████ 5  Me
   Go upstairs     ███   3  Me
   Do work         █     1  Me, Cat
 Go home
   Go downstairs   █████ 5  Me
   Sit down        █████ 5  Me
]],
  },
  {
    name = "journey with wide characters and no actors",
    source = [[
journey
  section 仕事に行く
    お茶を入れる: 5: 私, 猫
    Go upstairs: 3
    電車に乗る: 1: 私
]],
    drawing = [[
 仕事に行く
   お茶を入れる   █████ 5  私, 猫
   Go upstairs    ███   3
   電車に乗る     █     1  私
]],
  },
  {
    name = "journey in 40 cells",
    width = 40,
    source = [[
journey
  title A day that starts early and ends late at the office
  section Get ready
    Make tea for the whole family: 4: Me, The children
    Sit down: 2.5: Cat
]],
    drawing = [[
 A day that starts early and ends late
 at the office
 Get ready
   Make tea for   ████  4    Me, The
   the whole                 children
   family
   Sit down       ███   2.5  Cat
]],
  },
  {
    name = "packet example 1",
    docs = { type = "packet", example = 1 },
    source = [[
---
title: "TCP Packet"
---
packet
0-15: "Source Port"
16-31: "Destination Port"
32-63: "Sequence Number"
64-95: "Acknowledgment Number"
96-99: "Data Offset"
100-105: "Reserved"
106: "URG"
107: "ACK"
108: "PSH"
109: "RST"
110: "SYN"
111: "FIN"
112-127: "Window"
128-143: "Checksum"
144-159: "Urgent Pointer"
160-191: "(Options and Padding)"
192-255: "Data (variable length)"
]],
    drawing = [[
                           TCP Packet
 0                            15 16                           31
┌───────────────────────────────┬───────────────────────────────┐
│          Source Port          │       Destination Port        │
└───────────────────────────────┴───────────────────────────────┘
 32                                                           63
┌───────────────────────────────────────────────────────────────┐
│                        Sequence Number                        │
└───────────────────────────────────────────────────────────────┘
 64                                                           95
┌───────────────────────────────────────────────────────────────┐
│                     Acknowledgment Number                     │
└───────────────────────────────────────────────────────────────┘
 96   99 100        106 108 110  112                         127
┌───────┬───────────┬─┬─┬─┬─┬─┬─┬───────────────────────────────┐
│Data O…│ Reserved  │…│…│…│…│…│…│            Window             │
└───────┴───────────┴─┴─┴─┴─┴─┴─┴───────────────────────────────┘
 128                         143 144                         159
┌───────────────────────────────┬───────────────────────────────┐
│           Checksum            │        Urgent Pointer         │
└───────────────────────────────┴───────────────────────────────┘
 160                                                         191
┌───────────────────────────────────────────────────────────────┐
│                     (Options and Padding)                     │
└───────────────────────────────────────────────────────────────┘
 192                                                         255
┌────────────────────────────────────────────────────────────────
│                    Data (variable length)
└───────────────────────────────────────────────────────────────┐
                     Data (variable length)                     │
────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "packet example 2",
    docs = { type = "packet", example = 2 },
    source = [[
packet
title UDP Packet
+16: "Source Port"
+16: "Destination Port"
32-47: "Length"
48-63: "Checksum"
64-95: "Data (variable length)"
]],
    drawing = [[
                           UDP Packet
 0                            15 16                           31
┌───────────────────────────────┬───────────────────────────────┐
│          Source Port          │       Destination Port        │
└───────────────────────────────┴───────────────────────────────┘
 32                           47 48                           63
┌───────────────────────────────┬───────────────────────────────┐
│            Length             │           Checksum            │
└───────────────────────────────┴───────────────────────────────┘
 64                                                           95
┌───────────────────────────────────────────────────────────────┐
│                    Data (variable length)                     │
└───────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "packet example 3",
    docs = { type = "packet", example = 3 },
    source = [[
---
config:
  packet:
    showBits: true
    bitOrder: descending
    bitsPerRow: 16
---
packet
0-7: "DATA"
8-11: "TYPE"
12: "EN"
13-15: "RESERVED"
]],
    drawing = [[
 0             7 8      12 13 15
┌───────────────┬───────┬─┬─────┐
│     DATA      │ TYPE  │…│RESE…│
└───────────────┴───────┴─┴─────┘
]],
  },
  {
    name = "a packet in the smallest width",
    width = 33,
    source = [[
---
title: "TCP Packet"
---
packet
0-15: "Source Port"
16-31: "Destination Port"
32-63: "Sequence Number"
64-95: "Acknowledgment Number"
96-99: "Data Offset"
100-105: "Reserved"
106: "URG"
107: "ACK"
108: "PSH"
109: "RST"
110: "SYN"
111: "FIN"
112-127: "Window"
128-143: "Checksum"
144-159: "Urgent Pointer"
160-191: "(Options and Padding)"
192-255: "Data (variable length)"
]],
    drawing = [[
           TCP Packet
 0            15 16           31
┌───────────────┬───────────────┐
│  Source Port  │Destination Po…│
└───────────────┴───────────────┘
 32                           63
┌───────────────────────────────┐
│        Sequence Number        │
└───────────────────────────────┘
 64                           95
┌───────────────────────────────┐
│     Acknowledgment Number     │
└───────────────────────────────┘
 96  100 106 110 112         127
┌───┬─────┬┬┬┬┬┬┬───────────────┐
│Da…│Rese…│││││││    Window     │
└───┴─────┴┴┴┴┴┴┴───────────────┘
 128         143 144         159
┌───────────────┬───────────────┐
│   Checksum    │Urgent Pointer │
└───────────────┴───────────────┘
 160                         191
┌───────────────────────────────┐
│     (Options and Padding)     │
└───────────────────────────────┘
 192                         255
┌────────────────────────────────
│    Data (variable length)
└───────────────────────────────┐
     Data (variable length)     │
────────────────────────────────┘
]],
  },
  {
    name = "a packet with wide characters, long labels and styling",
    width = 40,
    source = [[
packet-beta 0-3: 'Version' %% on the line of the keyword
  title The "header" of a packet whose title is too long for one line
  %% the lengths
  +4: "`**IHL**`":::small
  +16: "長さ<br/>in bytes" %% 50 %% of it
  24-39: "Two rows"
  40: "a \"flag\"" ::icon(fa:flag)
  +60: "Data #amp; more, 50 %% of it"
  classDef small fill:#f96
  class IHL small
  style IHL fill:#f96
  click IHL "https://example.com"
]],
    drawing = [[
The "header" of a packet whose title is
         too long for one line
    0 3 4 7 8            23 24   39
   ┌───┬───┬───────────────┬────────
   │Ve…│IHL│ 長さ in bytes │Two ro…
   └───┴───┴───────────────┴────────
             41                 100
   ────────┬┬───────────────────────
    Two ro…││Data & more, 50 %% of…
   ────────┴┴───────────────────────
       Data & more, 50 %% of it
   ─────┬───────────────────────────
    Dat…│
   ─────┘
]],
  },
  {
    name = "cynefin example 1",
    docs = { type = "cynefin", example = 1 },
    source = [[
cynefin
title Optional Diagram Title

complex
"Item label"
"Another item"

complicated
"Expert analysis needed"

clear
"Known procedure"

chaotic
"Crisis response"

confusion
"Item of unknown domain"

complex --> complicated : "Pattern identified"
clear --> chaotic : "Complacency"
]],
    drawing = [[
                             Optional Diagram Title
┌─ Complex ──────────────────┐                    ┌─ Complicated ──────────────┐
│ - Item label               │ Pattern identified │ - Expert analysis needed   │
│ - Another item             ├───────────────────►│                            │
└────────────────────────────┘                    └────────────────────────────┘
                         ┌──────── Confusion ─────────┐
                         │ - Item of unknown domain   │
                         └────────────────────────────┘
┌─ Chaotic ──────────────────┐                    ┌─ Clear ────────────────────┐
│ - Crisis response          │    Complacency     │ - Known procedure          │
│                            │◄───────────────────┤                            │
└────────────────────────────┘                    └────────────────────────────┘
]],
  },
  {
    name = "cynefin example 2",
    docs = { type = "cynefin", example = 2 },
    source = [[
cynefin
  title Incident Response

  complex
    "Investigate root cause"
    "Run chaos experiment"

  complicated
    "Analyze performance data"
    "Expert review needed"

  clear
    "Restart service"
    "Apply known fix"

  chaotic
    "Page on-call immediately"

  confusion
    "Unknown failure mode"
]],
    drawing = [[
                               Incident Response
┌─ Complex ───────────────────────────┐  ┌─ Complicated ───────────────────────┐
│ - Investigate root cause            │  │ - Analyze performance data          │
│ - Run chaos experiment              │  │ - Expert review needed              │
└─────────────────────────────────────┘  └─────────────────────────────────────┘
                     ┌──────────── Confusion ─────────────┐
                     │ - Unknown failure mode             │
                     └────────────────────────────────────┘
┌─ Chaotic ───────────────────────────┐  ┌─ Clear ─────────────────────────────┐
│ - Page on-call immediately          │  │ - Restart service                   │
│                                     │  │ - Apply known fix                   │
└─────────────────────────────────────┘  └─────────────────────────────────────┘
]],
  },
  {
    name = "cynefin example 3",
    docs = { type = "cynefin", example = 3 },
    source = [[
cynefin
  title Strategy Categorization

  complex
    "Market research"

  complicated
    "Competitive analysis"

  clear
    "Standard pricing"

  chaotic
    "Crisis management"

  complex --> complicated : "Pattern identified"
  complicated --> clear : "Best practice codified"
  clear --> chaotic : "Complacency"
  chaotic --> complex : "Stabilized"
]],
    drawing = [[
                            Strategy Categorization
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
]],
  },
  {
    name = "cynefin example 4",
    docs = { type = "cynefin", example = 4 },
    source = [[
cynefin
  title Cynefin Framework

  complex
  complicated
  clear
  chaotic
]],
    drawing = [[
                               Cynefin Framework
┌─ Complex ───────────────────────────┐  ┌─ Complicated ───────────────────────┐
│                                     │  │                                     │
└─────────────────────────────────────┘  └─────────────────────────────────────┘
                     ┌──────────── Confusion ─────────────┐
                     │                                    │
                     └────────────────────────────────────┘
┌─ Chaotic ───────────────────────────┐  ┌─ Clear ─────────────────────────────┐
│                                     │  │                                     │
└─────────────────────────────────────┘  └─────────────────────────────────────┘
]],
  },
  {
    name = "cynefin example 5",
    docs = { type = "cynefin", example = 5 },
    source = [[
---
config:
  cynefin:
    width: 1000
    showDomainDescriptions: false
---
cynefin
  complex
    "Adaptive work"
]],
    drawing = [[
┌─ Complex ───────────────────────────┐  ┌─ Complicated ───────────────────────┐
│ - Adaptive work                     │  │                                     │
└─────────────────────────────────────┘  └─────────────────────────────────────┘
                     ┌──────────── Confusion ─────────────┐
                     │                                    │
                     └────────────────────────────────────┘
┌─ Chaotic ───────────────────────────┐  ┌─ Clear ─────────────────────────────┐
│                                     │  │                                     │
└─────────────────────────────────────┘  └─────────────────────────────────────┘
]],
  },
  {
    name = "cynefin example 6",
    docs = { type = "cynefin", example = 6 },
    source = [[
cynefin
  accTitle: Cynefin framework for software delivery decisions
  accDescr: A Cynefin map categorizing software tasks by complexity domain

  complex
    "New feature discovery"
]],
    drawing = [[
┌─ Complex ───────────────────────────┐  ┌─ Complicated ───────────────────────┐
│ - New feature discovery             │  │                                     │
└─────────────────────────────────────┘  └─────────────────────────────────────┘
                     ┌──────────── Confusion ─────────────┐
                     │                                    │
                     └────────────────────────────────────┘
┌─ Chaotic ───────────────────────────┐  ┌─ Clear ─────────────────────────────┐
│                                     │  │                                     │
└─────────────────────────────────────┘  └─────────────────────────────────────┘
]],
  },
  {
    name = "a cynefin diagram in 40 cells with styling and comments",
    width = 40,
    source = [[
cynefin: title Team "practices" %% it's a comment
complex "Probe the market with a small pilot" 'It\'s new'
complicated "`**Ask** an expert`"
chaotic:::hot "東京の障害対応"
  "Restore<br>service first" %% then learn
clear
complex --> complicated : "Codified"
complicated --> clear : "Best"
clear --> chaotic
clear --> complex : "New facts broke the old practice"
classDef hot fill:#f96
]],
    drawing = [[
            Team "practices"
┌─ Complex ─────┐      ┌─ Complicated ─┐
│ - Probe the   │      │ - Ask an      │
│   market with │      │   expert      │
│   a small     │      │               │
│   pilot       │      │               │
│ - It's new    │      │               │
└───────────────┘      └──────────────┬┘
            ┌─ Confusion ──┐          │
            │              │     Best │
            └──────────────┘          ▼
┌─ Chaotic ─────┐      ┌─ Clear ───────┐
│ - 東京の障害  │      │               │
│   対応        │      │               │
│ - Restore     │◄─────┤               │
│   service     │      │               │
│   first       │      │               │
└───────────────┘      └───────────────┘

Complex ──► Complicated: Codified
Clear ──► Complex: New facts broke the
                   old practice
]],
  },
  {
    name = "a cynefin diagram with transitions in both directions and a list",
    source = [[
cynefin-beta
  confusion
    "Which domain is it?"
  complex --> chaotic : "Loss of control"
  chaotic --> complex : "Stabilized"
  complicated --> clear : "Codified"
  complex --> complicated : "Pattern identified"
  complicated --> complex : "New facts"
  chaotic --> clear
  confusion --> complicated : "ask"
  chaotic --> confusion
  complex --> complicated : "Again"
  complex --> clear : "A shortcut that skips the analysis"
  clear --> clear : "not drawn"
]],
    drawing = [[
┌─ Complex ──────────────────┐                    ┌─ Complicated ──────────────┐
│                            │ Pattern identified │                            │
│                            ├───────────────────►│                            │
│                            │                    │                            │
│                            │     New facts      │                            │
│                            │◄───────────────────┤                            │
└─────────────┬──────────────┘                    └───────────────────────────┬┘
 ▲            │                                      ▲ ask                    │
 │            │                                      │                        │
 │            │ Loss of  ┌──────── Confusion ────────┴┐                       │
 │ Stabilized │ control  │ - Which domain is it?      │              Codified │
 │            │          └────────────────────────────┘                       │
 │            │           ▲                                                   │
 │            ▼           │                                                   ▼
┌┴ Chaotic ───────────────┴──┐                    ┌─ Clear ────────────────────┐
│                            │                    │                            │
│                            │                    │                            │
│                            ├───────────────────►│                            │
│                            │                    │                            │
│                            │                    │                            │
└────────────────────────────┘                    └────────────────────────────┘

Complex ──► Complicated: Again
Complex ──► Clear: A shortcut that skips the analysis
]],
  },
  {
    name = "json example 1",
    docs = { type = "json", example = 1 },
    source = [[
---
title: Service Manifest
---
json
direction LR
classDef accent fill:#fef3c7,stroke:#d97706

{
  "service": "checkout",
  "version": 3,
  "regions": ["us-east", "eu-west"],
  "retry": {
    "attempts": 3,
    "backoff": "250ms"
  },
  "database": {
    "engine": "postgres",
    "poolSize": 20
  }
}

class retry accent
]],
    drawing = [[
      Service Manifest
├── "service": "checkout"
├── "version": 3
├── "regions"
│   ├── [0]: "us-east"
│   └── [1]: "eu-west"
├── "retry"
│   ├── "attempts": 3
│   └── "backoff": "250ms"
└── "database"
    ├── "engine": "postgres"
    └── "poolSize": 20
]],
  },
  {
    name = "json example 3",
    docs = { type = "json", example = 3 },
    source = [[
json
database@{ view: collapsed }

{
  "app": "billing",
  "status": "healthy",
  "database": {
    "host": "db.internal",
    "port": 5432,
    "replicas": 3
  }
}
]],
    drawing = [[
├── "app": "billing"
├── "status": "healthy"
└── "database": {…} 3 keys
]],
  },
  {
    name = "json with nested values",
    source = [=[
json
%% our own
people[1].tags@{ view: collapsed }
{
  "people": [
    { "name": "Zo\u00eb \"Z\" 日本", "age": 41, "tags": [] },
    { "name": "Bob", "tags": ["a", { "b": null }], "ok": false }
  ],
  "note": "50 \" %% off, a text that is so long that it does not fit in a row, however wide the row may be",
  "empty": {},
  "matrix": [[1, -2.5e3], [true]]
} %% the end
style people fill:#f96
]=],
    drawing = [[
├── "people"
│   ├── [0]
│   │   ├── "name": "Zoë "Z" 日本"
│   │   ├── "age": 41
│   │   └── "tags": []
│   └── [1]
│       ├── "name": "Bob"
│       ├── "tags": […] 2 items
│       └── "ok": false
├── "note": "50 " %% off, a text that is so long that it does not fit in a row, however wide…"
├── "empty": {}
└── "matrix"
    ├── [0]
    │   ├── [0]: 1
    │   └── [1]: -2.5e3
    └── [1]
        └── [0]: true
]],
  },
  {
    name = "yaml example 2",
    docs = { type = "yaml", example = 2 },
    source = [[
yaml
direction LR

name: deploy-docs
on:
  push:
    branches:
      - develop
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - run: pnpm build
]],
    drawing = [[
├── "name": "deploy-docs"
├── "on"
│   └── "push"
│       └── "branches"
│           └── [0]: "develop"
└── "jobs"
    └── "build"
        ├── "runs-on": "ubuntu-latest"
        └── "steps"
            ├── [0]
            │   └── "uses": "actions/checkout@v4"
            └── [1]
                └── "run": "pnpm build"
]],
  },
  {
    name = "yaml with anchors and block scalars",
    source = [[
---
title: Services
---
yaml
%% our own
classDef hot fill:#f96
class services.db hot
services.cache@{ view: collapsed }
---
# The defaults
defaults: &defaults {restart: always, ports: [80, 443]}
services:
  db: &db
    <<: *defaults
    image: "postgres:16 \u65e5\u672c" # quoted
    healthy: ~
  replica: *db
  cache:
    size: 0x1F
    on: True
script: |
  make
  make test
note: >-
  one
  line
...
]],
    drawing = [[
               Services
├── "defaults"
│   ├── "restart": "always"
│   └── "ports"
│       ├── [0]: 80
│       └── [1]: 443
├── "services"
│   ├── "db"
│   │   ├── "<<"
│   │   │   ├── "restart": "always"
│   │   │   └── "ports"
│   │   │       ├── [0]: 80
│   │   │       └── [1]: 443
│   │   ├── "image": "postgres:16 日本"
│   │   └── "healthy": null
│   ├── "replica"
│   │   ├── "<<"
│   │   │   ├── "restart": "always"
│   │   │   └── "ports"
│   │   │       ├── [0]: 80
│   │   │       └── [1]: 443
│   │   ├── "image": "postgres:16 日本"
│   │   └── "healthy": null
│   └── "cache": {…} 2 keys
├── "script": "make make test "
└── "note": "one line"
]],
  },
  {
    name = "eventmodeling example 1",
    docs = { type = "eventmodeling", example = 1 },
    source = [[
eventmodeling

tf 01 ui CartUI
tf 02 cmd AddItem
tf 03 evt ItemAdded
]],
    drawing = [[
              │ ┌─────────┐
UI/Automation │ │ 01 ui   │
              │ │ CartUI  │
              │ └────┬────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │      │       ┌─────────┐
Command/Read  │      └──────►│ 02 cmd  │
Model         │              │ AddItem │
              │              └────┬────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │                   │       ┌───────────┐
Events        │                   └──────►│ 03 evt    │
              │                           │ ItemAdded │
              │                           └───────────┘
]],
  },
  {
    name = "eventmodeling example 2",
    docs = { type = "eventmodeling", example = 2 },
    source = [[
eventmodeling

tf 01 ui CartUI
tf 02 cmd AddItem { description: string }
tf 03 evt ItemAdded { description: string }
]],
    drawing = [[
              │ ┌─────────┐
UI/Automation │ │ 01 ui   │
              │ │ CartUI  │
              │ └────┬────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │      │       ┌─────────────────────┐
Command/Read  │      └──────►│ 02 cmd              │
Model         │              │ AddItem             │
              │              ├─────────────────────┤
              │              │ description: string │
              │              └──────────┬──────────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │                         │             ┌─────────────────────┐
Events        │                         └────────────►│ 03 evt              │
              │                                       │ ItemAdded           │
              │                                       ├─────────────────────┤
              │                                       │ description: string │
              │                                       └─────────────────────┘
]],
  },
  {
    name = "eventmodeling example 3",
    docs = { type = "eventmodeling", example = 3 },
    source = [[
eventmodeling

timeframe 01 ui CartUI
timeframe 02 command AddItem { description: string }
timeframe 03 event ItemAdded { description: string }
]],
    drawing = [[
              │ ┌─────────┐
UI/Automation │ │ 01 ui   │
              │ │ CartUI  │
              │ └────┬────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │      │       ┌─────────────────────┐
Command/Read  │      └──────►│ 02 cmd              │
Model         │              │ AddItem             │
              │              ├─────────────────────┤
              │              │ description: string │
              │              └──────────┬──────────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │                         │             ┌─────────────────────┐
Events        │                         └────────────►│ 03 evt              │
              │                                       │ ItemAdded           │
              │                                       ├─────────────────────┤
              │                                       │ description: string │
              │                                       └─────────────────────┘
]],
  },
  {
    name = "eventmodeling example 4",
    docs = { type = "eventmodeling", example = 4 },
    source = [=[
eventmodeling

tf 01 ui CartUI
tf 02 cmd AddItem [[AddItem01]]
tf 03 evt ItemAdded [[ItemAdded]]
tf 04 cmd AddItem [[AddItem02]]
tf 05 evt ItemAdded [[ItemAdded]]

data AddItem01 {
  description: 'john'
  image: 'avatar_john'
  price: 20.4
}

data AddItem02 {
  description: 'jack'
  image: 'avatar_jack'
  price: 12.5
}

data ItemAdded {
  description: string
  image: string
  price: number
}
]=],
    drawing = [[
              │ ┌─────────┐
UI/Automation │ │ 01 ui   │
              │ │ CartUI  │
              │ └────┬────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │      │       ┌──────────────────────┐
Command/Read  │      └──────►│ 02 cmd               │
Model         │              │ AddItem              │
              │              ├──────────────────────┤
              │              │ description: 'john'  │
              │              │ image: 'avatar_john' │
              │              │ price: 20.4          │
              │              └──────────┬───────────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │                         │              ┌─────────────────────┐
Events        │                         └─────────────►│ 03 evt              │
              │                                        │ ItemAdded           │
              │                                        ├─────────────────────┤
              │                                        │ description: string │
              │                                        │ image: string       │
              │                                        │ price: number       │
              │                                        └──────────┬──────────┘
              │                                                   └► 04

UI/Automation │
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │         03 ┐
              │            ▼
              │ ┌──────────────────────┐
Command/Read  │ │ 04 cmd               │
Model         │ │ AddItem              │
              │ ├──────────────────────┤
              │ │ description: 'jack'  │
              │ │ image: 'avatar_jack' │
              │ │ price: 12.5          │
              │ └──────────┬───────────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │            │              ┌─────────────────────┐
Events        │            └─────────────►│ 05 evt              │
              │                           │ ItemAdded           │
              │                           ├─────────────────────┤
              │                           │ description: string │
              │                           │ image: string       │
              │                           │ price: number       │
              │                           └─────────────────────┘
]],
  },
  {
    name = "eventmodeling example 5",
    docs = { type = "eventmodeling", example = 5 },
    source = [=[
eventmodeling

timeframe 01 ui CartUI
timeframe 02 command AddItem [[AddItem01]]
timeframe 03 event ItemAdded [[ItemAdded]]
timeframe 04 command AddItem [[AddItem02]]
timeframe 05 event ItemAdded [[ItemAdded]]

data AddItem01 {
  description: 'john'
  image: 'avatar_john'
  price: 20.4
}

data AddItem02 {
  description: 'jack'
  image: 'avatar_jack'
  price: 12.5
}

data ItemAdded {
  description: string
  image: string
  price: number
}
]=],
    drawing = [[
              │ ┌─────────┐
UI/Automation │ │ 01 ui   │
              │ │ CartUI  │
              │ └────┬────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │      │       ┌──────────────────────┐
Command/Read  │      └──────►│ 02 cmd               │
Model         │              │ AddItem              │
              │              ├──────────────────────┤
              │              │ description: 'john'  │
              │              │ image: 'avatar_john' │
              │              │ price: 20.4          │
              │              └──────────┬───────────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │                         │              ┌─────────────────────┐
Events        │                         └─────────────►│ 03 evt              │
              │                                        │ ItemAdded           │
              │                                        ├─────────────────────┤
              │                                        │ description: string │
              │                                        │ image: string       │
              │                                        │ price: number       │
              │                                        └──────────┬──────────┘
              │                                                   └► 04

UI/Automation │
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │         03 ┐
              │            ▼
              │ ┌──────────────────────┐
Command/Read  │ │ 04 cmd               │
Model         │ │ AddItem              │
              │ ├──────────────────────┤
              │ │ description: 'jack'  │
              │ │ image: 'avatar_jack' │
              │ │ price: 12.5          │
              │ └──────────┬───────────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │            │              ┌─────────────────────┐
Events        │            └─────────────►│ 05 evt              │
              │                           │ ItemAdded           │
              │                           ├─────────────────────┤
              │                           │ description: string │
              │                           │ image: string       │
              │                           │ price: number       │
              │                           └─────────────────────┘
]],
  },
  {
    name = "eventmodeling example 6",
    docs = { type = "eventmodeling", example = 6 },
    source = [[
eventmodeling

tf 01 ui CartUI
tf 02 cmd AddItem
tf 03 evt ItemAdded

rf 04 evt External.InventoryChanged
tf 05 pcr InventoryProcessor
tf 06 cmd ChangeInventory
tf 07 evt Cart.InventoryChanged
]],
    drawing = [[
              │ ┌─────────┐
UI/Automation │ │ 01 ui   │
              │ │ CartUI  │
              │ └────┬────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │      │       ┌─────────┐
Command/Read  │      └──────►│ 02 cmd  │
Model         │              │ AddItem │
              │              └────┬────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │                   │       ┌───────────┐
Events        │                   └──────►│ 03 evt    │
              │                           │ ItemAdded │
              │                           └───────────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │                                          ┌──────────────────┐
Stream:       │                                          │ 04 evt           │
External      │                                          │ InventoryChanged │
              │                                          └────────┬─────────┘
              │                                                   └► 05
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Stream: Cart  │

              │        04 ┐
              │           ▼
              │ ┌────────────────────┐
UI/Automation │ │ 05 pcr             │
              │ │ InventoryProcessor │
              │ └─────────┬──────────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │           │             ┌─────────────────┐
Command/Read  │           └────────────►│ 06 cmd          │
Model         │                         │ ChangeInventory │
              │                         └────────┬────────┘
              │                                  └► 07
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Events        │
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Stream:       │
External      │
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Stream: Cart  │

UI/Automation │
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Command/Read  │
Model         │
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Events        │
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Stream:       │
External      │
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │       06 ┐
              │          ▼
              │ ┌──────────────────┐
Stream: Cart  │ │ 07 evt           │
              │ │ InventoryChanged │
              │ └──────────────────┘
]],
  },
  {
    name = "eventmodeling example 7",
    docs = { type = "eventmodeling", example = 7 },
    source = [[
eventmodeling

timeframe 01 ui CartUI
timeframe 02 command AddItem
timeframe 03 event ItemAdded

resetframe 04 event External.InventoryChanged
timeframe 05 processor InventoryProcessor
timeframe 06 command ChangeInventory
timeframe 07 event Cart.InventoryChanged
]],
    drawing = [[
              │ ┌─────────┐
UI/Automation │ │ 01 ui   │
              │ │ CartUI  │
              │ └────┬────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │      │       ┌─────────┐
Command/Read  │      └──────►│ 02 cmd  │
Model         │              │ AddItem │
              │              └────┬────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │                   │       ┌───────────┐
Events        │                   └──────►│ 03 evt    │
              │                           │ ItemAdded │
              │                           └───────────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │                                          ┌──────────────────┐
Stream:       │                                          │ 04 evt           │
External      │                                          │ InventoryChanged │
              │                                          └────────┬─────────┘
              │                                                   └► 05
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Stream: Cart  │

              │        04 ┐
              │           ▼
              │ ┌────────────────────┐
UI/Automation │ │ 05 pcr             │
              │ │ InventoryProcessor │
              │ └─────────┬──────────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │           │             ┌─────────────────┐
Command/Read  │           └────────────►│ 06 cmd          │
Model         │                         │ ChangeInventory │
              │                         └────────┬────────┘
              │                                  └► 07
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Events        │
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Stream:       │
External      │
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Stream: Cart  │

UI/Automation │
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Command/Read  │
Model         │
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Events        │
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Stream:       │
External      │
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │       06 ┐
              │          ▼
              │ ┌──────────────────┐
Stream: Cart  │ │ 07 evt           │
              │ │ InventoryChanged │
              │ └──────────────────┘
]],
  },
  {
    name = "eventmodeling example 8",
    docs = { type = "eventmodeling", example = 8 },
    source = [[
eventmodeling

tf 01 evt ItemAdded
tf 02 ui OtherUI
rf 03 rmo CartItems ->> 01
]],
    drawing = [[
              │                ┌─────────┐
UI/Automation │      ┌────────►│ 02 ui   │
              │      │         │ OtherUI │
              │      │         └─────────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │      │                      ┌───────────┐
Command/Read  │      │ ┌───────────────────►│ 03 rmo    │
Model         │      │ │                    │ CartItems │
              │      │ │                    └───────────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄│┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │ ┌────┴─┴────┐
Events        │ │ 01 evt    │
              │ │ ItemAdded │
              │ └───────────┘
]],
  },
  {
    name = "eventmodeling example 9",
    docs = { type = "eventmodeling", example = 9 },
    source = [[
eventmodeling

rf 02 evt CartCreated
rf 03 evt ItemAdded
rf 04 evt ItemRemoved
rf 05 evt CartCleared
tf 01 rmo CartUI ->> 02 ->> 03 ->> 04 ->> 05
]],
    drawing = [[
Command/Read │
Model        │
┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
             │ ┌─────────────┐  ┌───────────┐  ┌─────────────┐  ┌─────────────┐
Events       │ │ 02 evt      │  │ 03 evt    │  │ 04 evt      │  │ 05 evt      │
             │ │ CartCreated │  │ ItemAdded │  │ ItemRemoved │  │ CartCleared │
             │ └──────┬──────┘  └─────┬─────┘  └──────┬──────┘  └──────┬──────┘
             │        └► 01           └► 01           └► 01            └► 01

             │   02 ┐
             │   03 ┤
             │   04 ┤
             │   05 ┤
             │      ▼
             │ ┌─────────┐
Command/Read │ │ 01 rmo  │
Model        │ │ CartUI  │
             │ └─────────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Events       │
]],
  },
  {
    name = "eventmodeling example 11",
    docs = { type = "eventmodeling", example = 11 },
    source = [[
eventmodeling

tf 03 evt ItemAdded
tf 02 rmo CartItems
tf 04 ui CartUI
]],
    drawing = [[
              │                               ┌─────────┐
UI/Automation │                      ┌───────►│ 04 ui   │
              │                      │        │ CartUI  │
              │                      │        └─────────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │                ┌─────┴─────┐
Command/Read  │       ┌───────►│ 02 rmo    │
Model         │       │        │ CartItems │
              │       │        └───────────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │ ┌─────┴─────┐
Events        │ │ 03 evt    │
              │ │ ItemAdded │
              │ └───────────┘
]],
  },
  {
    name = "eventmodeling example 12",
    docs = { type = "eventmodeling", example = 12 },
    source = [[
eventmodeling

tf 03 evt External.InventoryChanged
tf 02 pcr InventoryProcessor
tf 04 cmd ChangeInventory
tf 05 evt Cart.InventoryChanged
]],
    drawing = [[
              │                       ┌────────────────────┐
UI/Automation │          ┌───────────►│ 02 pcr             │
              │          │            │ InventoryProcessor │
              │          │            └─────────┬──────────┘
              │          │                      └► 04
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Command/Read  │          │
Model         │          │
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │ ┌────────┴─────────┐
Stream:       │ │ 03 evt           │
External      │ │ InventoryChanged │
              │ └──────────────────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Stream: Cart  │

UI/Automation │
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │       02 ┐
              │          ▼
              │ ┌─────────────────┐
Command/Read  │ │ 04 cmd          │
Model         │ │ ChangeInventory │
              │ └────────┬────────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Stream:       │          │
External      │          │
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │          │           ┌──────────────────┐
Stream: Cart  │          └──────────►│ 05 evt           │
              │                      │ InventoryChanged │
              │                      └──────────────────┘
]],
  },
  {
    name = "eventmodeling example 13",
    docs = { type = "eventmodeling", example = 13 },
    source = [[
eventmodeling

rf 01 evt Inventory.InventoryChanged
rf 02 evt External.InventoryChanged
]],
    drawing = [[
          │ ┌──────────────────┐
Stream:   │ │ 01 evt           │
Inventory │ │ InventoryChanged │
          │ └──────────────────┘
┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
          │                       ┌──────────────────┐
Stream:   │                       │ 02 evt           │
External  │                       │ InventoryChanged │
          │                       └──────────────────┘
]],
  },
  {
    name = "eventmodeling example 15",
    docs = { type = "eventmodeling", example = 15 },
    source = [[
---
config:
  layout: swimlane
---
eventmodeling

tf 01 ui CartUI
tf 02 cmd AddItem { description: string }
tf 03 evt ItemAdded { description: string }
]],
    drawing = [[
              │ ┌─────────┐
UI/Automation │ │ 01 ui   │
              │ │ CartUI  │
              │ └────┬────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │      │       ┌─────────────────────┐
Command/Read  │      └──────►│ 02 cmd              │
Model         │              │ AddItem             │
              │              ├─────────────────────┤
              │              │ description: string │
              │              └──────────┬──────────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │                         │             ┌─────────────────────┐
Events        │                         └────────────►│ 03 evt              │
              │                                       │ ItemAdded           │
              │                                       ├─────────────────────┤
              │                                       │ description: string │
              │                                       └─────────────────────┘
]],
  },
  {
    name = "eventmodeling in two bands",
    source = [[
eventmodeling
  tf 01 ui Cart
  tf 02 cmd AddItem
  tf 03 evt ItemAdded
  tf 04 rmo CartItems
  tf 05 ui Checkout
  tf 06 cmd PlaceOrder
  tf 07 evt OrderPlaced
  tf 08 rmo Orders
  tf 09 ui PayForm
  tf 10 cmd Pay
  tf 11 evt Paid
  tf 12 rmo Receipts
]],
    drawing = [[
              │ ┌─────────┐
UI/Automation │ │ 01 ui   │
              │ │ Cart    │
              │ └────┬────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │      │       ┌─────────┐                 ┌───────────┐
Command/Read  │      └──────►│ 02 cmd  │        ┌───────►│ 04 rmo    │
Model         │              │ AddItem │        │        │ CartItems │
              │              └────┬────┘        │        └─────┬─────┘
              │                   │             │              └► 05
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │                   │       ┌─────┴─────┐
Events        │                   └──────►│ 03 evt    │
              │                           │ ItemAdded │
              │                           └───────────┘

              │   04 ┐
              │      ▼
              │ ┌──────────┐
UI/Automation │ │ 05 ui    │
              │ │ Checkout │
              │ └────┬─────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │      │        ┌────────────┐                   ┌─────────┐
Command/Read  │      └───────►│ 06 cmd     │         ┌────────►│ 08 rmo  │
Model         │               │ PlaceOrder │         │         │ Orders  │
              │               └─────┬──────┘         │         └────┬────┘
              │                     │                │              └► 09
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │                     │         ┌──────┴──────┐
Events        │                     └────────►│ 07 evt      │
              │                               │ OrderPlaced │
              │                               └─────────────┘

              │   08 ┐
              │      ▼
              │ ┌─────────┐
UI/Automation │ │ 09 ui   │
              │ │ PayForm │
              │ └────┬────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │      │       ┌─────────┐               ┌──────────┐
Command/Read  │      └──────►│ 10 cmd  │       ┌──────►│ 12 rmo   │
Model         │              │ Pay     │       │       │ Receipts │
              │              └────┬────┘       │       └──────────┘
┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
              │                   │       ┌────┴────┐
Events        │                   └──────►│ 11 evt  │
              │                           │ Paid    │
              │                           └─────────┘
]],
  },
  {
    name = "eventmodeling with wide characters in 40 cells",
    width = 40,
    source = [=[
---
title: 注文の流れ
---
eventmodeling
  tf 01 ui Shop.Cart "カートに商品を入れます"
  tf 02 cmd Add { id: 1, name: "a name that wraps" }
  tf 03 evt Shop.Added [[Added]]
  tf 04 evt Shop.Counted ->> 01 ->> 02
  data Added {
    item:
      id: 1
      名前: 本
}
]=],
    drawing = [[
              注文の流れ
             │ ┌──────────────────────┐
UI/A: Shop   │ │ 01 ui                │
             │ │ Cart                 │
             │ ├──────────────────────┤
             │ │ カートに商品を入れま │
             │ │ す                   │
             │ └──────────┬───────────┘
             │            └► 02, 04
┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Command/Read │
Model        │
┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Stream: Shop │

UI/A: Shop   │
┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
             │         01 ┐
             │            ▼
             │ ┌──────────────────────┐
Command/Read │ │ 02 cmd               │
Model        │ │ Add                  │
             │ ├──────────────────────┤
             │ │ id: 1, name: "a name │
             │ │ that wraps"          │
             │ └──────────┬───────────┘
             │            └► 03, 04
┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Stream: Shop │

UI/A: Shop   │
┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Command/Read │
Model        │
┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
             │    02 ┐
             │       ▼
             │ ┌────────────┐
Stream: Shop │ │ 03 evt     │
             │ │ Added      │
             │ ├────────────┤
             │ │ item:      │
             │ │   id: 1    │
             │ │   名前: 本 │
             │ └────────────┘

UI/A: Shop   │
┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
Command/Read │
Model        │
┄┄┄┄┄┄┄┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
             │   01 ┐
             │   02 ┤
             │      ▼
             │ ┌─────────┐
Stream: Shop │ │ 04 evt  │
             │ │ Counted │
             │ └─────────┘
]],
  },
  {
    name = "railroad example 1",
    docs = { type = "railroad", example = 1 },
    source = [[
railroad-ebnf
title "Digit Definition"

digit = "0" | "1" | "2" | "3" | "4" | "5" | "6" | "7" | "8" | "9" ;
]],
    drawing = [[
  Digit Definition
digit ├──┬─ "0" ─┬──┤
         ├─ "1" ─┤
         ├─ "2" ─┤
         ├─ "3" ─┤
         ├─ "4" ─┤
         ├─ "5" ─┤
         ├─ "6" ─┤
         ├─ "7" ─┤
         ├─ "8" ─┤
         └─ "9" ─┘
]],
  },
  {
    name = "railroad example 2",
    docs = { type = "railroad", example = 2 },
    source = [[
railroad-ebnf
letter = "a" | "b" | "c" ;
identifier = letter ;
]],
    drawing = [[
letter     ├──┬─ "a" ─┬──┤
              ├─ "b" ─┤
              └─ "c" ─┘

              ┌────────┐
identifier ├──┤ letter ├──┤
              └────────┘
]],
  },
  {
    name = "railroad example 3",
    docs = { type = "railroad", example = 3 },
    source = [[
railroad-ebnf
greeting = "Hello" " " "World" ;
]],
    drawing = [[
greeting ├── "Hello" ─ " " ─ "World" ──┤
]],
  },
  {
    name = "railroad example 4",
    docs = { type = "railroad", example = 4 },
    source = [[
railroad-ebnf
sign = "+" | "-" ;
]],
    drawing = [[
sign ├──┬─ "+" ─┬──┤
        └─ "-" ─┘
]],
  },
  {
    name = "railroad example 5",
    docs = { type = "railroad", example = 5 },
    source = [[
railroad-ebnf
title "Optional Sign"

sign = "+" | "-" ;
number = sign? digit+ ;
digit = "0" | "1" | "2" | "3" | "4" | "5" | "6" | "7" | "8" | "9" ;
]],
    drawing = [[
             Optional Sign
sign   ├──┬─ "+" ─┬──┤
          └─ "-" ─┘

          ┌──────────┐
          │ ┌──────┐ │   ┌───────┐
number ├──┴─┤ sign ├─┴─┬─┤ digit ├─┬──┤
            └──────┘   │ └───────┘ │
                       └─────◄─────┘

digit  ├──┬─ "0" ─┬──┤
          ├─ "1" ─┤
          ├─ "2" ─┤
          ├─ "3" ─┤
          ├─ "4" ─┤
          ├─ "5" ─┤
          ├─ "6" ─┤
          ├─ "7" ─┤
          ├─ "8" ─┤
          └─ "9" ─┘
]],
  },
  {
    name = "railroad example 6",
    docs = { type = "railroad", example = 6 },
    source = [[
railroad-ebnf
title "Identifier with Repetition"

identifier = letter ( letter | digit | "_" )* ;
letter = "a" | "b" | "c" | "d" | "e" ;
digit = "0" | "1" | "2" ;
]],
    drawing = [[
          Identifier with Repetition
                         ┌────────────────┐
              ┌────────┐ │   ┌────────┐   │
identifier ├──┤ letter ├─┼─┬─┤ letter ├─┬─┼──┤
              └────────┘ │ │ └────────┘ │ │
                         │ │ ┌───────┐  │ │
                         │ ├─┤ digit ├──┤ │
                         │ │ └───────┘  │ │
                         │ └─ "_" ──────┘ │
                         └───────◄────────┘

letter     ├──┬─ "a" ─┬──┤
              ├─ "b" ─┤
              ├─ "c" ─┤
              ├─ "d" ─┤
              └─ "e" ─┘

digit      ├──┬─ "0" ─┬──┤
              ├─ "1" ─┤
              └─ "2" ─┘
]],
  },
  {
    name = "railroad example 7",
    docs = { type = "railroad", example = 7 },
    source = [[
railroad-ebnf
expression = term ( ( "+" | "-" ) term )* ;
term = "number" ;
]],
    drawing = [[
                       ┌────────────────────┐
              ┌──────┐ │           ┌──────┐ │
expression ├──┤ term ├─┼─┬─ "+" ─┬─┤ term ├─┼──┤
              └──────┘ │ └─ "-" ─┘ └──────┘ │
                       └─────────◄──────────┘

term       ├── "number" ──┤
]],
  },
  {
    name = "railroad example 8",
    docs = { type = "railroad", example = 8 },
    source = [[
railroad-ebnf
title "Arithmetic Expression Grammar"

expression = term ( ( "+" | "-" ) term )* ;
term = factor ( ( "*" | "/" ) factor )* ;
factor = number | "(" expression ")" ;
number = digit+ ;
digit = "0" | "1" | "2" | "3" | "4" | "5" | "6" | "7" | "8" | "9" ;
]],
    drawing = [[
           Arithmetic Expression Grammar
                       ┌────────────────────┐
              ┌──────┐ │           ┌──────┐ │
expression ├──┤ term ├─┼─┬─ "+" ─┬─┤ term ├─┼──┤
              └──────┘ │ └─ "-" ─┘ └──────┘ │
                       └─────────◄──────────┘

                         ┌──────────────────────┐
              ┌────────┐ │           ┌────────┐ │
term       ├──┤ factor ├─┼─┬─ "*" ─┬─┤ factor ├─┼──┤
              └────────┘ │ └─ "/" ─┘ └────────┘ │
                         └──────────◄───────────┘

                ┌────────┐
factor     ├──┬─┤ number ├─────────────────┬──┤
              │ └────────┘                 │
              │       ┌────────────┐       │
              └─ "(" ─┤ expression ├─ ")" ─┘
                      └────────────┘

                ┌───────┐
number     ├──┬─┤ digit ├─┬──┤
              │ └───────┘ │
              └─────◄─────┘

digit      ├──┬─ "0" ─┬──┤
              ├─ "1" ─┤
              ├─ "2" ─┤
              ├─ "3" ─┤
              ├─ "4" ─┤
              ├─ "5" ─┤
              ├─ "6" ─┤
              ├─ "7" ─┤
              ├─ "8" ─┤
              └─ "9" ─┘
]],
  },
  {
    name = "railroad example 9",
    docs = { type = "railroad", example = 9 },
    source = [[
railroad-ebnf
title "JSON Grammar"

json = element ;
element = object | array | string | number | "true" | "false" | "null" ;
object = "{" [ member ( "," member )* ] "}" ;
array = "[" [ element ( "," element )* ] "]" ;
member = string ":" element ;
]],
    drawing = [[
                         JSON Grammar
           ┌─────────┐
json    ├──┤ element ├──┤
           └─────────┘

             ┌────────┐
element ├──┬─┤ object ├─┬──┤
           │ └────────┘ │
           │ ┌───────┐  │
           ├─┤ array ├──┤
           │ └───────┘  │
           │ ┌────────┐ │
           ├─┤ string ├─┤
           │ └────────┘ │
           │ ┌────────┐ │
           ├─┤ number ├─┤
           │ └────────┘ │
           ├─ "true" ───┤
           ├─ "false" ──┤
           └─ "null" ───┘

                 ┌─────────────────────────────────┐
                 │            ┌──────────────────┐ │
                 │ ┌────────┐ │       ┌────────┐ │ │
object  ├── "{" ─┴─┤ member ├─┼─ "," ─┤ member ├─┼─┴─ "}" ──┤
                   └────────┘ │       └────────┘ │
                              └────────◄─────────┘

                 ┌───────────────────────────────────┐
                 │             ┌───────────────────┐ │
                 │ ┌─────────┐ │       ┌─────────┐ │ │
array   ├── "[" ─┴─┤ element ├─┼─ "," ─┤ element ├─┼─┴─ "]" ──┤
                   └─────────┘ │       └─────────┘ │
                               └─────────◄─────────┘

           ┌────────┐       ┌─────────┐
member  ├──┤ string ├─ ":" ─┤ element ├──┤
           └────────┘       └─────────┘
]],
  },
  {
    name = "railroad example 10",
    docs = { type = "railroad", example = 10 },
    source = [[
railroad-abnf
title "Email Address"

address = local-part "@" domain ;
local-part = 1*( ALPHA / DIGIT / "." / "-" ) ;
domain = label *( "." label ) ;
label = 1*( ALPHA / DIGIT / "-" ) ;
]],
    drawing = [[
                 Email Address
              ┌────────────┐       ┌────────┐
address    ├──┤ local-part ├─ "@" ─┤ domain ├──┤
              └────────────┘       └────────┘

                  ┌───────┐
local-part ├──┬─┬─┤ ALPHA ├─┬─┬──┤
              │ │ └───────┘ │ │
              │ │ ┌───────┐ │ │
              │ ├─┤ DIGIT ├─┤ │
              │ │ └───────┘ │ │
              │ ├─ "." ─────┤ │
              │ └─ "-" ─────┘ │
              └───────◄───────┘

                        ┌─────────────────┐
              ┌───────┐ │       ┌───────┐ │
domain     ├──┤ label ├─┼─ "." ─┤ label ├─┼──┤
              └───────┘ │       └───────┘ │
                        └────────◄────────┘

                  ┌───────┐
label      ├──┬─┬─┤ ALPHA ├─┬─┬──┤
              │ │ └───────┘ │ │
              │ │ ┌───────┐ │ │
              │ ├─┤ DIGIT ├─┤ │
              │ │ └───────┘ │ │
              │ └─ "-" ─────┘ │
              └───────◄───────┘
]],
  },
  {
    name = "railroad example 11",
    docs = { type = "railroad", example = 11 },
    source = [[
railroad-abnf
title "Phone Number"

phone = [ "+" country-code ] subscriber ;
country-code = 1*DIGIT ;
subscriber = 1*( DIGIT / "-" / " " ) ;
]],
    drawing = [[
                        Phone Number
                ┌────────────────────────┐
                │       ┌──────────────┐ │ ┌────────────┐
phone        ├──┴─ "+" ─┤ country-code ├─┴─┤ subscriber ├──┤
                        └──────────────┘   └────────────┘

                  ┌───────┐
country-code ├──┬─┤ DIGIT ├─┬──┤
                │ └───────┘ │
                └─────◄─────┘

                    ┌───────┐
subscriber   ├──┬─┬─┤ DIGIT ├─┬─┬──┤
                │ │ └───────┘ │ │
                │ ├─ "-" ─────┤ │
                │ └─ " " ─────┘ │
                └───────◄───────┘
]],
  },
  {
    name = "railroad example 12",
    docs = { type = "railroad", example = 12 },
    source = [[
railroad-peg
title "Calculator Grammar"

Expression <- Term (("+" / "-") Term)* ;
Term <- Factor (("*" / "/") Factor)* ;
Factor <- Number / "(" Expression ")" ;
Number <- Digit+ ;
Digit <- "0" / "1" / "2" / "3" / "4" / "5" / "6" / "7" / "8" / "9" ;
]],
    drawing = [[
                 Calculator Grammar
                       ┌────────────────────┐
              ┌──────┐ │           ┌──────┐ │
Expression ├──┤ Term ├─┼─┬─ "+" ─┬─┤ Term ├─┼──┤
              └──────┘ │ └─ "-" ─┘ └──────┘ │
                       └─────────◄──────────┘

                         ┌──────────────────────┐
              ┌────────┐ │           ┌────────┐ │
Term       ├──┤ Factor ├─┼─┬─ "*" ─┬─┤ Factor ├─┼──┤
              └────────┘ │ └─ "/" ─┘ └────────┘ │
                         └──────────◄───────────┘

                ┌────────┐
Factor     ├──┬─┤ Number ├─────────────────┬──┤
              │ └────────┘                 │
              │       ┌────────────┐       │
              └─ "(" ─┤ Expression ├─ ")" ─┘
                      └────────────┘

                ┌───────┐
Number     ├──┬─┤ Digit ├─┬──┤
              │ └───────┘ │
              └─────◄─────┘

Digit      ├──┬─ "0" ─┬──┤
              ├─ "1" ─┤
              ├─ "2" ─┤
              ├─ "3" ─┤
              ├─ "4" ─┤
              ├─ "5" ─┤
              ├─ "6" ─┤
              ├─ "7" ─┤
              ├─ "8" ─┤
              └─ "9" ─┘
]],
  },
  {
    name = "railroad example 13",
    docs = { type = "railroad", example = 13 },
    source = [[
railroad-peg
title "Identifiers (keywords excluded)"

Identifier <- !Keyword Letter Letter* ;
Keyword <- "if" / "else" / "while" ;
Letter <- "a" / "b" / "c" / "_" ;
]],
    drawing = [[
             Identifiers (keywords excluded)
                                         ┌────────────┐
                  ┌─────────┐ ┌────────┐ │ ┌────────┐ │
Identifier ├── ! ─┤ Keyword ├─┤ Letter ├─┼─┤ Letter ├─┼──┤
                  └─────────┘ └────────┘ │ └────────┘ │
                                         └─────◄──────┘

Keyword    ├──┬─ "if" ────┬──┤
              ├─ "else" ──┤
              └─ "while" ─┘

Letter     ├──┬─ "a" ─┬──┤
              ├─ "b" ─┤
              ├─ "c" ─┤
              └─ "_" ─┘
]],
  },
  {
    name = "railroad example 14",
    docs = { type = "railroad", example = 14 },
    source = [[
railroad
title Expression Grammar

expression = sequence(
    nonterminal("term"),
    zeroOrMore(sequence(
        choice(terminal("+"), terminal("-")),
        nonterminal("term")
    ))
) ;
term = sequence(
    nonterminal("factor"),
    zeroOrMore(sequence(
        choice(terminal("*"), terminal("/")),
        nonterminal("factor")
    ))
) ;
factor = choice(
    nonterminal("number"),
    sequence(terminal("("), nonterminal("expression"), terminal(")"))
) ;
number = oneOrMore(nonterminal("digit")) ;
digit = choice(terminal("0"), terminal("1"), terminal("2"), terminal("3"), terminal("4"), terminal("5"), terminal("6"), terminal("7"), terminal("8"), terminal("9")) ;
]],
    drawing = [[
                 Expression Grammar
                       ┌────────────────────┐
              ┌──────┐ │           ┌──────┐ │
expression ├──┤ term ├─┼─┬─ "+" ─┬─┤ term ├─┼──┤
              └──────┘ │ └─ "-" ─┘ └──────┘ │
                       └─────────◄──────────┘

                         ┌──────────────────────┐
              ┌────────┐ │           ┌────────┐ │
term       ├──┤ factor ├─┼─┬─ "*" ─┬─┤ factor ├─┼──┤
              └────────┘ │ └─ "/" ─┘ └────────┘ │
                         └──────────◄───────────┘

                ┌────────┐
factor     ├──┬─┤ number ├─────────────────┬──┤
              │ └────────┘                 │
              │       ┌────────────┐       │
              └─ "(" ─┤ expression ├─ ")" ─┘
                      └────────────┘

                ┌───────┐
number     ├──┬─┤ digit ├─┬──┤
              │ └───────┘ │
              └─────◄─────┘

digit      ├──┬─ "0" ─┬──┤
              ├─ "1" ─┤
              ├─ "2" ─┤
              ├─ "3" ─┤
              ├─ "4" ─┤
              ├─ "5" ─┤
              ├─ "6" ─┤
              ├─ "7" ─┤
              ├─ "8" ─┤
              └─ "9" ─┘
]],
  },
  {
    name = "railroad: every kind of expression, nested two deep",
    source = [[
railroad-ebnf
assignment = [ "let" | "var" ] name ( "." ( name | "#" index+ ) )* , { "?" } , "=" , ( value - "void" | ? any call ? )+ ;
]],
    drawing = [[
                                       ┌───────────────────────────────┐
              ┌─────────────┐ ┌──────┐ │         ┌──────┐              │ ┌───────┐           ┌───────┐
assignment ├──┴─┬─ "let" ─┬─┴─┤ name ├─┼─ "." ─┬─┤ name ├────────────┬─┼─┼─ "?" ─┼─ "=" ─┬─┬─┤ value ├─ - ─ "void" ─┬─┬──┤
                └─ "var" ─┘   └──────┘ │       │ └──────┘            │ │ └───◄───┘       │ │ └───────┘              │ │
                                       │       │         ┌───────┐   │ │                 │ └─ ? any call ? ─────────┘ │
                                       │       └─ "#" ─┬─┤ index ├─┬─┘ │                 └─────────────◄──────────────┘
                                       │               │ └───────┘ │   │
                                       │               └─────◄─────┘   │
                                       └───────────────◄───────────────┘
]],
  },
  {
    name = "railroad: the intermediate form with a title of the front matter, styling and wide characters",
    source = [[
---
title: 文法
---
railroad-beta
%% The same as [ '"' ] { 文字 } '"' | ? end ?
classDef quote fill:#eee
text:::quote = choice(
  sequence(optional(terminal('"')), zeroOrMore(nonterminal("文字")), terminal('"')),
  special("end") /* of the line */
) ;
click text "https://example.com"
]],
    drawing = [[
                   文法
                    ┌──────────┐
          ┌───────┐ │ ┌──────┐ │
text ├──┬─┴─ '"' ─┴─┼─┤ 文字 ├─┼─ '"' ─┬──┤
        │           │ └──────┘ │       │
        │           └────◄─────┘       │
        └─ ? end ? ────────────────────┘
]],
  },
  {
    name = "railroad: ABNF with counts, numeric values, more alternatives, comments and styling",
    source = [[
railroad-abnf-beta
; It's the "version" of a protocol; a comment.
version = "v" 1*3DIGIT *2( "." 1*DIGIT ) [ 2*tag ] %d13.10 ; a comment too
;
classDef name fill:#eee
tag:::name = %x61-7A / %x80-FF / 4HEX ;
HEX = DIGIT ;
hex =/ %x41-46 ;
style tag fill:#eee
]],
    drawing = [[
                               ┌─────────────────────┐ ┌─────────────┐
                   ┌───────┐   │         ┌───────┐   │ │   ┌─────┐   │
version ├── "v" ─┬─┤ DIGIT ├─┬─┼─ "." ─┬─┤ DIGIT ├─┬─┼─┴─┬─┤ tag ├─┬─┴─ "\r\n" ──┤
                 │ └───────┘ │ │       │ └───────┘ │ │   │ └─────┘ │
                 └─◄─ 1..3× ─┘ │       └─────◄─────┘ │   └─◄─ 2+× ─┘
                               └──────◄─ 0..2× ──────┘

tag     ├──┬─ [a-z] ─────┬──┤
           ├─ %x80-FF ───┤
           │   ┌─────┐   │
           └─┬─┤ HEX ├─┬─┘
             │ └─────┘ │
             └─◄─ 4× ──┘

             ┌───────┐
HEX     ├──┬─┤ DIGIT ├─┬──┤
           │ └───────┘ │
           └─ [A-F] ───┘
]],
  },
  {
    name = "railroad: PEG with predicates, classes of characters and a title of the front matter",
    source = [[
---
title: Strings
---
railroad-peg-beta
# A quote, and what is not one.
String <- '"' (Escape / !["\\] .)* '"' !. ;
Escape <- "\\" ([nrt"\\] / &"u" Unicode) ;
Unicode <- !("u" "{") "u" [0-9a-fA-F]+ ;
click String "https://example.com"
]],
    drawing = [[
                                     Strings
                 ┌─────────────────────────────────┐
                 │   ┌────────┐                    │
String  ├── '"' ─┼─┬─┤ Escape ├──────────────────┬─┼─ '"' ─ ! ─ any character ──┤
                 │ │ └────────┘                  │ │
                 │ └─ ! ─ ["\\] ─ any character ─┘ │
                 └────────────────◄────────────────┘

Escape  ├── "\\" ─┬─ [nrt"\\] ────────────┬──┤
                  │           ┌─────────┐ │
                  └─ & ─ "u" ─┤ Unicode ├─┘
                              └─────────┘

Unicode ├── ! ─ ( ─ "u" ─ "{" ─ ) ─ "u" ─┬─ [0-9a-fA-F] ─┬──┤
                                         └───────◄───────┘
]],
  },
  {
    name = "pie example 1",
    docs = { type = "pie", example = 1 },
    source = [[
pie title Pets adopted by volunteers
    "Dogs" : 386
    "Cats" : 85
    "Rats" : 15
]],
    drawing = [[
 Pets adopted by volunteers
 Dogs  ███████████████████████████████████████████████████████████████████ 79.4%
 Cats  ██████████████▊                                                     17.5%
 Rats  ██▋                                                                  3.1%
]],
  },
  {
    name = "pie example 2",
    docs = { type = "pie", example = 2 },
    source = [[
---
config:
  pie:
    textPosition: 0.5
    donutHole: 0.2
    highlightSlice: Potassium
  themeVariables:
    pieOuterStrokeWidth: "5px"
---
pie showData
    title Key elements in Product X
    "Calcium" : 42.96
    "Potassium" : 50.05
    "Magnesium" : 10.01
    "Iron" :  5
]],
    drawing = [[
 Key elements in Product X
 Calcium    ███████████████████████████████████████████████▎        39.8%  42.96
 Potassium  ███████████████████████████████████████████████████████ 46.3%  50.05
 Magnesium  ███████████                                              9.3%  10.01
 Iron       █████▌                                                   4.6%      5
]],
  },
  {
    name = "a narrow pie chart with long labels, a tiny slice and styling",
    width = 40,
    source = [[
---
title: Where the time of a whole working day goes
---
pie showData
    "Meetings and reviews" : 199.25
    "名前の長いスライス" : 100 %% wide
    "Tea" : 1.2
    classDef red fill:#f00
    "Rest" : 0.004 :::red
]],
    drawing = [[
 Where the time of a whole working day
 goes
 Meetings and…  ██████████ 66.3%  199.25
 名前の長いス…  █████      33.3%     100
 Tea            ▏           0.4%     1.2
 Rest           ▏          <0.1%   <0.01
]],
  },
  {
    name = "ZenUML example 1",
    docs = { type = "zenuml", example = 1 },
    source = [[
zenuml
    title Demo
    Alice->John: Hello John, how are you?
    John->Alice: Great!
    Alice->John: See you later!
]],
    drawing = [[
                Demo
┌───────┐                   ┌──────┐
│ Alice │                   │ John │
└───┬───┘                   └──┬───┘
    │                          │
    │ Hello John, how are you? │
    │─────────────────────────>│
    │          Great!          │
    │<─────────────────────────│
    │      See you later!      │
    │─────────────────────────>│
    │                          │
]],
  },
  {
    name = "ZenUML example 2",
    docs = { type = "zenuml", example = 2 },
    source = [[
zenuml
    title Declare participant (optional)
    Bob
    Alice
    Alice->Bob: Hi Bob
    Bob->Alice: Hi Alice
]],
    drawing = [[
Declare participant (optional)
     ┌─────┐   ┌───────┐
     │ Bob │   │ Alice │
     └──┬──┘   └───┬───┘
        │          │
        │  Hi Bob  │
        │<─────────│
        │ Hi Alice │
        │─────────>│
        │          │
]],
  },
  {
    name = "ZenUML example 3",
    docs = { type = "zenuml", example = 3 },
    source = [[
zenuml
    title Annotators
    @Actor Alice
    @Database Bob
    Alice->Bob: Hi Bob
    Bob->Alice: Hi Alice
]],
    drawing = [[
        Annotators
╭─────────╮  ┌────────────┐
│ «actor» │  │ «database» │
│  Alice  │  │    Bob     │
╰────┬────╯  └─────┬──────┘
     │             │
     │   Hi Bob    │
     │────────────>│
     │  Hi Alice   │
     │<────────────│
     │             │
]],
  },
  {
    name = "ZenUML example 4",
    docs = { type = "zenuml", example = 4 },
    source = [[
zenuml
    title Aliases
    A as Alice
    J as John
    A->J: Hello John, how are you?
    J->A: Great!
]],
    drawing = [[
              Aliases
┌───────┐                   ┌──────┐
│ Alice │                   │ John │
└───┬───┘                   └──┬───┘
    │                          │
    │ Hello John, how are you? │
    │─────────────────────────>│
    │          Great!          │
    │<─────────────────────────│
    │                          │
]],
  },
  {
    name = "ZenUML example 5",
    docs = { type = "zenuml", example = 5 },
    source = [[
zenuml
    title Sync message
    A.SyncMessage
    A.SyncMessage(with, parameters) {
      B.nestedSyncMessage()
    }
]],
    drawing = [[
                      Sync message
                              ┌───┐                 ┌───┐
                              │ A │                 │ B │
●                             └─┬─┘                 └─┬─┘
│                               │                     │
│          SyncMessage          │                     │
│──────────────────────────────►│                     │
│ SyncMessage(with, parameters) │                     │
│──────────────────────────────►┃                     │
│                               ┃ nestedSyncMessage() │
│                               ┃────────────────────►│
│                               ┃                     │
│◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┃                     │
│                               │                     │
]],
  },
  {
    name = "ZenUML example 6",
    docs = { type = "zenuml", example = 6 },
    source = [[
zenuml
    title Async message
    Alice->Bob: How are you?
]],
    drawing = [[
     Async message
┌───────┐       ┌─────┐
│ Alice │       │ Bob │
└───┬───┘       └──┬──┘
    │              │
    │ How are you? │
    │─────────────>│
    │              │
]],
  },
  {
    name = "ZenUML example 7",
    docs = { type = "zenuml", example = 7 },
    source = [[
zenuml
    new A1
    new A2(with, parameters)
]],
    drawing = [[
         ┌────┐             ┌────┐
         │ A1 │             │ A2 │
●        └─┬──┘             └─┬──┘
│          │                  │
│ «create» │                  │
│─────────►│                  │
│ «create» (with, parameters) │
│────────────────────────────►│
│          │                  │
]],
  },
  {
    name = "ZenUML example 8",
    docs = { type = "zenuml", example = 8 },
    source = [[
zenuml
    // 1. assign a variable from a sync message.
    a = A.SyncMessage()

    // 1.1. optionally give the variable a type
    SomeType a = A.SyncMessage()

    // 2. use return keyword
    A.SyncMessage() {
    return result
    }

    // 3. use @return or @reply annotator on an async message
    @return
    A->B: result
]],
    drawing = [[
                                        ┌───┐                                                ┌───┐
                                        │ A │                                                │ B │
  ●                                     └─┬─┘                                                └─┬─┘
  │                                       │                                                    │
┌─┴───────────────────────────────────────┴─┐                                                  │
│ 1. assign a variable from a sync message. │                                                  │
└─┬───────────────────────────────────────┬─┘                                                  │
  │             SyncMessage()             │                                                    │
  │──────────────────────────────────────►┃                                                    │
  │                   a                   ┃                                                    │
  │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┃                                                    │
  │                                       │                                                    │
┌─┴───────────────────────────────────────┴─┐                                                  │
│ 1.1. optionally give the variable a type  │                                                  │
└─┬───────────────────────────────────────┬─┘                                                  │
  │             SyncMessage()             │                                                    │
  │──────────────────────────────────────►┃                                                    │
  │                   a                   ┃                                                    │
  │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┃                                                    │
  │                                       │                                                    │
┌─┴───────────────────────────────────────┴─┐                                                  │
│           2. use return keyword           │                                                  │
└─┬───────────────────────────────────────┬─┘                                                  │
  │             SyncMessage()             │                                                    │
  │──────────────────────────────────────►┃                                                    │
  │                result                 ┃                                                    │
  │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┃                                                    │
  │                                       │                                                    │
  │                                     ┌─┴────────────────────────────────────────────────────┴─┐
  │                                     │ 3. use @return or @reply annotator on an async message │
  │                                     └─┬────────────────────────────────────────────────────┬─┘
  │                                       │                       result                       │
  │                                       │┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄►│
  │                                       │                                                    │
]],
  },
  {
    name = "ZenUML example 9",
    docs = { type = "zenuml", example = 9 },
    source = [[
zenuml
    title Reply message
    Client->A.method() {
      B.method() {
        if(condition) {
          return x1
          // return early
          @return
          A->Client: x11
        }
      }
      return x2
    }
]],
    drawing = [[
        Reply message
┌────────┐   ┌───┐      ┌───┐
│ Client │   │ A │      │ B │
└───┬────┘   └─┬─┘      └─┬─┘
    │          │          │
    │ method() │          │
    │─────────►┃          │
    │          ┃ method() │
    │          ┃─────────►┃
    │          ┃          ┃
┌─ alt [condition] ─────────┐
│   │          ┃    x1    ┃ │
│   │          ┃◄┄┄┄┄┄┄┄┄┄┃ │
│   │          ┃          ┃ │
│ ┌─┴──────────┴─┐        ┃ │
│ │ return early │        ┃ │
│ └─┬──────────┬─┘        ┃ │
│   │   x11    ┃          ┃ │
│   │◄┄┄┄┄┄┄┄┄┄┃          ┃ │
└───────────────────────────┘
    │          ┃          ┃
    │          ┃◄┄┄┄┄┄┄┄┄┄┃
    │    x2    ┃          │
    │◄┄┄┄┄┄┄┄┄┄┃          │
    │          │          │
]],
  },
  {
    name = "ZenUML example 10",
    docs = { type = "zenuml", example = 10 },
    source = [[
zenuml
    A.method() {
      B.nested_sync_method()
      B->C: nested async message
    }
]],
    drawing = [[
         ┌───┐                  ┌───┐                  ┌───┐
         │ A │                  │ B │                  │ C │
●        └─┬─┘                  └─┬─┘                  └─┬─┘
│          │                      │                      │
│ method() │                      │                      │
│─────────►┃                      │                      │
│          ┃ nested_sync_method() │                      │
│          ┃─────────────────────►│                      │
│          ┃                      │ nested async message │
│          ┃                      │─────────────────────>│
│          ┃                      │                      │
│◄┄┄┄┄┄┄┄┄┄┃                      │                      │
│          │                      │                      │
]],
  },
  {
    name = "ZenUML example 11",
    docs = { type = "zenuml", example = 11 },
    source = [[
zenuml
    // a comment on a participant will not be rendered
    BookService
    // a comment on a message.
    // **Markdown** is supported.
    BookService.getBook()
]],
    drawing = [[
                 ┌─────────────┐
                 │ BookService │
  ●              └──────┬──────┘
  │                     │
┌─┴─────────────────────┴─┐
│ a comment on a message. │
│ Markdown is supported.  │
└─┬─────────────────────┬─┘
  │      getBook()      │
  │────────────────────►│
  │                     │
]],
  },
  {
    name = "ZenUML example 12",
    docs = { type = "zenuml", example = 12 },
    source = [[
zenuml
    Alice->John: Hello John, how are you?
    while(true) {
      John->Alice: Great!
    }
]],
    drawing = [[
┌───────┐                   ┌──────┐
│ Alice │                   │ John │
└───┬───┘                   └──┬───┘
    │                          │
    │ Hello John, how are you? │
    │─────────────────────────>│
    │                          │
  ┌─ loop [true] ────────────────┐
  │ │          Great!          │ │
  │ │<─────────────────────────│ │
  └──────────────────────────────┘
    │                          │
]],
  },
  {
    name = "ZenUML example 13",
    docs = { type = "zenuml", example = 13 },
    source = [[
zenuml
    Alice->Bob: Hello Bob, how are you?
    if(is_sick) {
      Bob->Alice: Not so good :(
    } else {
      Bob->Alice: Feeling fresh like a daisy
    }
]],
    drawing = [[
┌───────┐                     ┌─────┐
│ Alice │                     │ Bob │
└───┬───┘                     └──┬──┘
    │                            │
    │  Hello Bob, how are you?   │
    │───────────────────────────>│
    │                            │
  ┌─ alt [is_sick] ────────────────┐
  │ │       Not so good :(       │ │
  │ │<───────────────────────────│ │
  ├┄ else ┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┤
  │ │ Feeling fresh like a daisy │ │
  │ │<───────────────────────────│ │
  └────────────────────────────────┘
    │                            │
]],
  },
  {
    name = "ZenUML example 14",
    docs = { type = "zenuml", example = 14 },
    source = [[
zenuml
    Alice->Bob: Hello Bob, how are you?
    Bob->Alice: Not so good :(
    opt {
      Bob->Alice: Thanks for asking
    }
]],
    drawing = [[
┌───────┐                  ┌─────┐
│ Alice │                  │ Bob │
└───┬───┘                  └──┬──┘
    │                         │
    │ Hello Bob, how are you? │
    │────────────────────────>│
    │     Not so good :(      │
    │<────────────────────────│
    │                         │
  ┌─ opt ───────────────────────┐
  │ │    Thanks for asking    │ │
  │ │<────────────────────────│ │
  └─────────────────────────────┘
    │                         │
]],
  },
  {
    name = "ZenUML example 15",
    docs = { type = "zenuml", example = 15 },
    source = [[
zenuml
    par {
        Alice->Bob: Hello guys!
        Alice->John: Hello guys!
    }
]],
    drawing = [[
┌───────┐      ┌─────┐  ┌──────┐
│ Alice │      │ Bob │  │ John │
└───┬───┘      └──┬──┘  └──┬───┘
    │             │        │
  ┌─ par ────────────────────┐
  │ │ Hello guys! │        │ │
  │ │────────────>│        │ │
  │ │ Hello guys! │        │ │
  │ │─────────────────────>│ │
  └──────────────────────────┘
    │             │        │
]],
  },
  {
    name = "ZenUML example 16",
    docs = { type = "zenuml", example = 16 },
    source = [[
zenuml
    try {
      Consumer->API: Book something
      API->BookingService: Start booking process
    } catch {
      API->Consumer: show failure
    } finally {
      API->BookingService: rollback status
    }
]],
    drawing = [[
┌──────────┐       ┌─────┐            ┌────────────────┐
│ Consumer │       │ API │            │ BookingService │
└────┬─────┘       └──┬──┘            └───────┬────────┘
     │                │                       │
   ┌─ try ──────────────────────────────────────┐
   │ │ Book something │                       │ │
   │ │───────────────>│                       │ │
   │ │                │ Start booking process │ │
   │ │                │──────────────────────>│ │
   ├┄ catch ┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┤
   │ │  show failure  │                       │ │
   │ │<───────────────│                       │ │
   ├┄ finally ┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┤
   │ │                │    rollback status    │ │
   │ │                │──────────────────────>│ │
   └────────────────────────────────────────────┘
     │                │                       │
]],
  },
  {
    name = "ZenUML calls with activations, and blocks in a block",
    source = [[
zenuml
  title Checkout
  @Actor Client
  @Database Orders as "Orders DB"
  // Place an order
  Client->Shop.checkout(cart) {
    if (cart.isEmpty()) {
      return "nothing to buy"
    } else {
      for (item in cart) {
        Stock.reserve(item)
      }
      id = Orders.insert(cart)
    }
    receipt = new Receipt(id)
    return receipt
  }
]],
    drawing = [[
                                  Checkout
╭─────────╮  ┌────────────┐    ┌──────┐       ┌───────┐  ┌─────────────────┐
│ «actor» │  │ «database» │    │ Shop │       │ Stock │  │ receipt:Receipt │
│ Client  │  │ Orders DB  │    │      │       │       │  │                 │
╰────┬────╯  └─────┬──────┘    └──┬───┘       └───┬───┘  └────────┬────────┘
     │             │              │               │               │
   ┌─┴─────────────┴──────────────┴─┐             │               │
   │         Place an order         │             │               │
   └─┬─────────────┬──────────────┬─┘             │               │
     │ checkout(cart)             │               │               │
     │───────────────────────────►┃               │               │
     │             │              ┃               │               │
   ┌─ alt [cart.isEmpty()] ───────────────────────────────┐       │
   │ │             nothing to buy ┃               │       │       │
   │ │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┃               │       │       │
   ├┄ else ┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┤       │
   │ │             │              ┃               │       │       │
   │ │             │            ┌─ loop [item in cart] ─┐ │       │
   │ │             │            │ ┃ reserve(item) │     │ │       │
   │ │             │            │ ┃──────────────►│     │ │       │
   │ │             │            └───────────────────────┘ │       │
   │ │             │ insert(cart) ┃               │       │       │
   │ │             ┃◄─────────────┃               │       │       │
   │ │             ┃      id      ┃               │       │       │
   │ │             ┃┄┄┄┄┄┄┄┄┄┄┄┄┄►┃               │       │       │
   └──────────────────────────────────────────────────────┘       │
     │             │              ┃ «create» (id) │               │
     │             │              ┃──────────────────────────────►┃
     │             │              ┃               │       receipt ┃
     │             │              ┃◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┃
     │             │      receipt ┃               │               │
     │◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┃               │               │
     │             │              │               │               │
]],
  },
  {
    name = "ZenUML in wide characters, with styling",
    source = [[
zenuml
  classDef hot fill:#f96
  顧客 as "お客様"
  顧客:::hot->Café: 注文<br>#quot;two#quot;
  Café.準備() {
    try { 厨房.調理() } catch (Error) { Café->顧客: ごめん } finally { log() }
  }
]],
    drawing = [[
   ┌────────┐  ┌──────┐  ┌──────┐
   │ お客様 │  │ Café │  │ 厨房 │
●  └───┬────┘  └──┬───┘  └──┬───┘
│      │          │         │
│      │   注文   │         │
│      │  "two"   │         │
│      │─────────>│         │
│ 準備()          │         │
│────────────────►┃         │
│      │          ┃         │
│    ┌─ try ──────────────────┐
│    │ │          ┃ 調理()  │ │
│    │ │          ┃────────►│ │
│    ├┄ catch [Error] ┄┄┄┄┄┄┄┄┤
│    │ │  ごめん  ┃         │ │
│    │ │<─────────┃         │ │
│    ├┄ finally ┄┄┄┄┄┄┄┄┄┄┄┄┄┄┤
│    │ │          ┃ log()   │ │
│    │ │          ┃───┐     │ │
│    │ │          ┃◄──┘     │ │
│    └────────────────────────┘
│      │          ┃         │
│◄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┃         │
│      │          │         │
]],
  },
  {
    name = "gantt example 1",
    docs = { type = "gantt", example = 1 },
    source = [[
gantt
    title A Gantt Diagram
    dateFormat YYYY-MM-DD
    section Section
        A task          :a1, 2014-01-01, 30d
        Another task    :after a1, 20d
    section Another
        Task in Another :2014-01-12, 12d
        another task    :24d
]],
    drawing = [[
 A Gantt Diagram
 Section
   A task           ████████████████████████████████████
   Another task                                         ████████████████████████
 Another
   Task in Another               ███████████████
   another task                                 ████████████████████████████
                    ┌────────────────────────────────────┬──────────────────────
                    2014-01-01                           2014-02-01
]],
  },
  {
    name = "gantt example 2",
    docs = { type = "gantt", example = 2 },
    source = [[
gantt
    dateFormat  YYYY-MM-DD
    title       Adding GANTT diagram functionality to mermaid
    excludes    weekends
    %% (`excludes` accepts specific dates in YYYY-MM-DD format, days of the week ("sunday") or "weekends", but not the word "weekdays".)

    section A section
    Completed task            :done,    des1, 2014-01-06,2014-01-08
    Active task               :active,  des2, 2014-01-09, 3d
    Future task               :         des3, after des2, 5d
    Future task2              :         des4, after des3, 5d

    section Critical tasks
    Completed task in the critical line :crit, done, 2014-01-06,24h
    Implement parser and jison          :crit, done, after des1, 2d
    Create tests for parser             :crit, active, 3d
    Future task in critical line        :crit, 5d
    Create tests for renderer           :2d
    Add to mermaid                      :until isadded
    Functionality added                 :milestone, isadded, 2014-01-25, 0d

    section Documentation
    Describe gantt syntax               :active, a1, after des1, 3d
    Add gantt diagram to demo page      :after a1  , 20h
    Add another diagram to demo page    :doc1, after a1  , 48h

    section Last section
    Describe gantt syntax               :after doc1, 3d
    Add gantt diagram to demo page      :20h
    Add another diagram to demo page    :48h
]],
    drawing = [[
 Adding GANTT diagram functionality to mermaid
 A section
   Completed task                ░░░░
   Active task                         ▓▓▓▓▓▓▓▓▓▓▓
   Future task                                    ███████████████
   Future task2                                                  ███████████████
 Critical tasks
   Completed task in the         ▒▒
   critical line
   Implement parser and jison        ▒▒▒▒▒
   Create tests for parser                ▒▒▒▒▒▒▒▒▒▒
   Future task in critical line                     ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒
   Create tests for renderer                                       ████
   Add to mermaid                                                      ███
   Functionality added                                                    ◆
 Documentation
   Describe gantt syntax             ▓▓▓▓▓▓▓
   Add gantt diagram to demo                    ██
   page
   Add another diagram to demo                  ████
   page
 Last section
   Describe gantt syntax                            ███████
   Add gantt diagram to demo                                   ██
   page
   Add another diagram to demo                                   ████
   page
                                 ─────────────┬──────────────┬──────────────┬───
                                              2014-01-12     2014-01-19

 █ task   ▓ active   ▒ critical   ░ done   ◆ milestone
]],
  },
  {
    name = "gantt example 3",
    docs = { type = "gantt", example = 3 },
    source = [[
gantt
    apple :a, 2017-07-20, 1w
    banana :crit, b, 2017-07-23, 1d
    cherry :active, c, after b a, 1d
    kiwi   :d, 2017-07-20, until b c
]],
    drawing = [[
 apple   ██████████████████████████████████████████████████████████████
 banana                             ▒▒▒▒▒▒▒▒▒
 cherry                                                                ▓▓▓▓▓▓▓▓▓
 kiwi    ███████████████████████████
         ─────────┬─────────────────┬────────────────┬─────────────────┬────────
                  2017-07-21        2017-07-23       2017-07-25       2017-07-27

 █ task   ▓ active   ▒ critical
]],
  },
  {
    name = "gantt example 4",
    docs = { type = "gantt", example = 4 },
    source = [[
gantt
    title A Gantt Diagram Excluding Fri - Sat weekends
    dateFormat YYYY-MM-DD
    excludes weekends
    weekend friday
    section Section
        A task          :a1, 2024-01-01, 30d
        Another task    :after a1, 20d
]],
    drawing = [[
 A Gantt Diagram Excluding Fri - Sat weekends
 Section
   A task        ██████████████████████████████████████
   Another task                                        █████████████████████████
                 ┌───────────────────────────┬─────────────────────────┬────────
                 2024-01-01                  2024-02-01               2024-03-01
]],
  },
  {
    name = "gantt example 5",
    docs = { type = "gantt", example = 5 },
    source = [[
gantt
    dateFormat HH:mm
    axisFormat %H:%M
    Initial milestone : milestone, m1, 17:49, 2m
    Task A : 10m
    Task B : 5m
    Final milestone : milestone, m2, 18:08, 4m
]],
    drawing = [[
 Initial milestone     ◆
 Task A                  ██████████████████████████
 Task B                                            █████████████
 Final milestone                                                           ◆
                    ───┬────────────┬────────────┬────────────┬────────────┬────
                       17:50        17:55        18:00        18:05        18:10

 █ task   ◆ milestone
]],
  },
  {
    name = "gantt example 7",
    docs = { type = "gantt", example = 7 },
    source = [[
gantt
  title A Gantt Diagram
  dateFormat   YYYY-MM-DD
  axisFormat   %m-%d
  tickInterval 1week
  weekday      monday
  excludes     weekends

  section Section
  A task           : a1, 2022-10-01, 30d
  Another task     : after a1, 20d
  section Another
  Task in sec      : 2022-10-20, 12d
  another task     : 24d
]],
    drawing = [[
 A Gantt Diagram
 Section
   A task        █████████████████████████████████████
   Another task                                       ██████████████████████████
 Another
   Task in sec                    ███████████████
   another task                                    █████████████████████████████
                 ──┬─────┬──────┬─────┬─────┬──────┬─────┬──────┬─────┬─────┬───
                   10-03 10-10  10-17 10-24 10-31  11-07 11-14  11-21 11-28
]],
  },
  {
    name = "gantt example 8",
    docs = { type = "gantt", example = 8 },
    source = [[
---
displayMode: compact
---
gantt
    title A Gantt Diagram
    dateFormat  YYYY-MM-DD

    section Section
    A task           :a1, 2014-01-01, 30d
    Another task     :a2, 2014-01-20, 25d
    Another one      :a3, 2014-02-10, 20d
]],
    drawing = [[
 A Gantt Diagram
 Section
   A task        ████████████████████████████████
   Another task                      ██████████████████████████
   Another one                                             █████████████████████
                 ┌────────────────────────────────┬────────────────────────────┐
                 2014-01-01                       2014-02-01          2014-03-01
]],
  },
  {
    name = "gantt example 9",
    docs = { type = "gantt", example = 9 },
    source = [[
gantt
    title A Gantt Diagram
    %% This is a comment
    dateFormat YYYY-MM-DD
    section Section
        A task          :a1, 2014-01-01, 30d
        Another task    :after a1, 20d
    section Another
        Task in Another :2014-01-12, 12d
        another task    :24d
]],
    drawing = [[
 A Gantt Diagram
 Section
   A task           ████████████████████████████████████
   Another task                                         ████████████████████████
 Another
   Task in Another               ███████████████
   another task                                 ████████████████████████████
                    ┌────────────────────────────────────┬──────────────────────
                    2014-01-01                           2014-02-01
]],
  },
  {
    name = "a narrow gantt chart with every kind of task, excluded days and styling",
    width = 40,
    source = [[
---
title: Release plan
---
gantt
    dateFormat DD.MM.YYYY
    axisFormat %d %b
    excludes weekends, 01.05.2025
    todayMarker off
    classDef late fill:#f00
    Collect the wishes of everyone :done, wishes, 22.04.2025, 3d
    section Build #amp; test
    設計と実装 :active, build, after wishes, 5d %% five working days
    Fix what is found:::late :crit, 2d
    section Release
    Announce it :news, after build, until out
    Released :milestone, out, 12.05.2025, 0d
    click news href "https://example.com"
]],
    drawing = [[
 Release plan
   Collect the  ░░░
   wishes of
   everyone
 Build & test
   設計と実装      ▓▓▓▓▓▓▓▓▓
   Fix what is                ▒▒
   found
 Release
   Announce it                ██████████
   Released                           ◆
                ┌──────────────────────┐
                22 Apr            14 May

 █ task   ▓ active   ▒ critical   ░ done
 ◆ milestone
]],
  },
  {
    name = "a gantt chart of times, with a task after a later one and a tick interval",
    width = 60,
    source = [[
gantt
    title A morning
    dateFormat HH:mm
    axisFormat %-I:%M %p
    tickInterval 30minute
    Stand-up :09:15, 15m
    Review :review, after standup, 1.5h
    Mail :standup, 09:30, 30m
    Lunch :active, 12:00, 45m
]],
    drawing = [[
 A morning
 Stand-up  ████
 Review               █████████████████████
 Mail          ███████
 Lunch                                            ▓▓▓▓▓▓▓▓▓▓
           ────┬──────┬──────┬──────┬──────┬──────┬──────┬──
               9:30 AM       10:30 AM      11:30 AM 12:30 PM

 █ task   ▓ active
]],
  },
  {
    name = "quadrant example 1",
    docs = { type = "quadrant", example = 1 },
    source = [[
quadrantChart
    title Reach and engagement of campaigns
    x-axis Low Reach --> High Reach
    y-axis Low Engagement --> High Engagement
    quadrant-1 We should expand
    quadrant-2 Need to promote
    quadrant-3 Re-evaluate
    quadrant-4 May be improved
    Campaign A: [0.3, 0.6]
    Campaign B: [0.45, 0.23]
    Campaign C: [0.57, 0.69]
    Campaign D: [0.78, 0.34]
    Campaign E: [0.40, 0.34]
    Campaign F: [0.35, 0.78]
]],
    drawing = [[
                       Reach and engagement of campaigns
      High ┌─────────────────────────────────┬─────────────────────────────────┐
Engagement │         Need to promote         │        We should expand         │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │            Campaign F ●         │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │    ● Campaign C                 │
           │                                 │                                 │
           │                                 │                                 │
           │                    ● Campaign A │                                 │
           │                                 │                                 │
           │                                 │                                 │
           ├─────────────────────────────────┼─────────────────────────────────┤
           │           Re-evaluate           │         May be improved         │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │               Campaign E ●      │                  ● Campaign D   │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                   Campaign B ●  │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
       Low │                                 │                                 │
Engagement └─────────────────────────────────┴─────────────────────────────────┘
           Low Reach                                                  High Reach
]],
  },
  {
    name = "quadrant example 2",
    docs = { type = "quadrant", example = 2 },
    source = [[
quadrantChart
    title This is a sample example
]],
    drawing = [[
                            This is a sample example
┌──────────────────────────────────────┬──────────────────────────────────────┐
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
├──────────────────────────────────────┼──────────────────────────────────────┤
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
│                                      │                                      │
└──────────────────────────────────────┴──────────────────────────────────────┘
]],
  },
  {
    name = "quadrant example 3",
    docs = { type = "quadrant", example = 3 },
    source = [[
---
config:
  quadrantChart:
    chartWidth: 400
    chartHeight: 400
  themeVariables:
    quadrant1TextFill: "ff0000"
---
quadrantChart
  x-axis Urgent --> Not Urgent
  y-axis Not Important --> "Important ❤"
  quadrant-1 Plan
  quadrant-2 Do
  quadrant-3 Delegate
  quadrant-4 Delete
]],
    drawing = [[
Important ┌─────────────────────────────────┬─────────────────────────────────┐
        ❤ │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          │               Do                │              Plan               │
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          ├─────────────────────────────────┼─────────────────────────────────┤
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          │            Delegate             │             Delete              │
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
          │                                 │                                 │
      Not │                                 │                                 │
Important └─────────────────────────────────┴─────────────────────────────────┘
          Urgent                                                     Not Urgent
]],
  },
  {
    name = "quadrant example 4",
    docs = { type = "quadrant", example = 4 },
    source = [[
quadrantChart
  title Reach and engagement of campaigns
  x-axis Low Reach --> High Reach
  y-axis Low Engagement --> High Engagement
  quadrant-1 We should expand
  quadrant-2 Need to promote
  quadrant-3 Re-evaluate
  quadrant-4 May be improved
  Campaign A: [0.9, 0.0] radius: 12
  Campaign B:::class1: [0.8, 0.1] color: #ff3300, radius: 10
  Campaign C: [0.7, 0.2] radius: 25, color: #00ff33, stroke-color: #10f0f0
  Campaign D: [0.6, 0.3] radius: 15, stroke-color: #00ff0f, stroke-width: 5px ,color: #ff33f0
  Campaign E:::class2: [0.5, 0.4]
  Campaign F:::class3: [0.4, 0.5] color: #0000ff
  classDef class1 color: #109060
  classDef class2 color: #908342, radius : 10, stroke-color: #310085, stroke-width: 10px
  classDef class3 color: #f00fff, radius : 10
]],
    drawing = [[
                       Reach and engagement of campaigns
      High ┌─────────────────────────────────┬─────────────────────────────────┐
Engagement │         Need to promote         │        We should expand         │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           ├────────────── Campaign F ●──────┼─────────────────────────────────┤
           │           Re-evaluate           │         May be improved         │
           │                                 │                                 │
           │                                 ● Campaign E                      │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │      ● Campaign D               │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │            ● Campaign C         │
           │                                 │                                 │
           │                                 │                                 │
           │                                 │                   ● Campaign B  │
           │                                 │                                 │
           │                                 │                                 │
       Low │                                 │               Campaign A ●      │
Engagement └─────────────────────────────────┴─────────────────────────────────┘
           Low Reach                                                  High Reach
]],
  },
  {
    name = "a quadrant chart with points close to each other",
    source = [[
---
title: 優先順位
---
quadrantChart
    x-axis Cheap
    y-axis Useless --> Useful
    quadrant-1 "Later<br>(maybe)"
    quadrant-2 "`**Now**`"
    Same cell: [0.2, 0.7]
    Same cell too: [0.201, 0.7]
    Above the title: [0.7, 1]
    On the line: [0.6, 0.5]
    Beside it: [0.64, 0.5]
    "検索: 改善": [0.7, 0.1]
]],
    drawing = [[
                                    優先順位
 Useful ┌──────────────────────────────────┬──────────────────────────────────┐
        │               Now                │             ● Above the title    │
        │                                  │              Later               │
        │                                  │             (maybe)              │
        │                                  │                                  │
        │                                  │                                  │
        │                                  │                                  │
        │                                  │                                  │
        │                                  │                                  │
        │                                  │                                  │
        │             ●1                   │                                  │
        │                                  │                                  │
        │                                  │                                  │
        │                                  │                                  │
        │                                  │                                  │
        │                                  │                                  │
        │                                  │                                  │
        ├──────────────────────────── On the line ●──● Beside it ─────────────┤
        │                                  │                                  │
        │                                  │                                  │
        │                                  │                                  │
        │                                  │                                  │
        │                                  │                                  │
        │                                  │                                  │
        │                                  │                                  │
        │                                  │                                  │
        │                                  │                                  │
        │                                  │                                  │
        │                                  │                                  │
        │                                  │                                  │
        │                                  │             ● 検索: 改善         │
        │                                  │                                  │
        │                                  │                                  │
        │                                  │                                  │
Useless └──────────────────────────────────┴──────────────────────────────────┘
        Cheap

1  Same cell [0.2, 0.7]
   Same cell too [0.2, 0.7]
]],
  },
  {
    name = "xychart example 1",
    docs = { type = "xychart", example = 1 },
    source = [[
xychart
    title "Sales Revenue"
    x-axis [jan, feb, mar, apr, may, jun, jul, aug, sep, oct, nov, dec]
    y-axis "Revenue (in $)" 4000 --> 11000
    bar [5000, 6000, 7500, 8200, 9500, 10500, 11000, 10200, 9200, 8500, 7000, 6000]
    line [5000, 6000, 7500, 8200, 9500, 10500, 11000, 10200, 9200, 8500, 7000, 6000]
]],
    drawing = [[
 Sales Revenue
 Revenue (in $)
 11000 ┐                                    ╭██●██╮
       │                              ╭▇▇●▇▇╯█████╰▁▁●▁▁╮
 10000 ┤                              │█████ █████ █████│
       │                        ╭▅▅●▅▅╯█████ █████ █████│
  9000 ┤                        │█████ █████ █████ █████╰▇▇●▇▇╮
       │                        │█████ █████ █████ █████ █████╰▂▂●▂▂╮
  8000 ┤                  ╭▅▅●▅▅╯█████ █████ █████ █████ █████ █████│
       │                  │█████ █████ █████ █████ █████ █████ █████│
       │            ╭██●██╯█████ █████ █████ █████ █████ █████ █████│
  7000 ┤            │█████ █████ █████ █████ █████ █████ █████ █████╰▇▇●▇▇╮
       │            │█████ █████ █████ █████ █████ █████ █████ █████ █████│
  6000 ┤      ╭▅▅●▅▅╯█████ █████ █████ █████ █████ █████ █████ █████ █████╰▅▅●▅▅
       │      │█████ █████ █████ █████ █████ █████ █████ █████ █████ █████ █████
  5000 ┤ ▂▂●▂▂╯█████ █████ █████ █████ █████ █████ █████ █████ █████ █████ █████
       │ █████ █████ █████ █████ █████ █████ █████ █████ █████ █████ █████ █████
       │ █████ █████ █████ █████ █████ █████ █████ █████ █████ █████ █████ █████
  4000 ┴───┬─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┬──
          jan   feb   mar   apr   may   jun   jul   aug   sep   oct   nov   dec
]],
  },
  {
    name = "xychart example 2",
    docs = { type = "xychart", example = 2 },
    source = [[
xychart
  title "An Example Chart"
  x-axis ["90d", "60d", "30d", "7d", "1d", "Current"]
  y-axis "Seconds" 0 --> 198.2
  line "avg" [48.1, 41.5, 45.7, 72.8, 67.7, 59.9]
  line "p50" [38.2, 36.8, 39.7, 54.5, 49.0, 38.4]
  line "p95" [112.2, 75.3, 103.0, 177.0, 180.2, 109.4]
]],
    drawing = [[
 An Example Chart
 Seconds
     │
     │                                        ╭─■───────────■─────────╮
     │                                        │                       │
 150 ┤                                        │                       │
     │                                        │                       │
     │                                        │                       │
     │                                        │                       │
 100 ┤      ■─────────╮           ╭─■─────────╯                       ╰─■
     │                │           │
     │                ╰─■─────────╯
     │                                ╭─────────●───────────●─╮
     │                                │   ╭─────◆─────╮       ╰─────────●
  50 ┤      ◆─────╮─────●─────╭─────◆─────╯           ╰─────◆───────────◆
     │            ╰─────◆─────╯
     │
     │
   0 ┴──────┬───────────┬───────────┬───────────┬───────────┬───────────┬─────
           90d         60d         30d          7d          1d       Current
 ● avg   ◆ p50   ■ p95
]],
  },
  {
    name = "xychart example 3",
    docs = { type = "xychart", example = 3 },
    source = [[
xychart
    line [+1.3, .6, 2.4, -.34]
]],
    drawing = [[
     │                                    ╭────────●────────╮
     │                                    │                 │
   2 ┤                                    │                 │
     │                                    │                 │
     │                                    │                 │
 1.5 ┤                                    │                 │
     │         ●────────╮                 │                 │
     │                  │                 │                 │
   1 ┤                  │                 │                 │
     │                  │                 │                 │
     │                  ╰────────●────────╯                 │
 0.5 ┤                                                      │
     │                                                      │
     │                                                      │
   0 ┤                                                      │
     │                                                      ╰────────●
     └─────────┬─────────────────┬─────────────────┬─────────────────┬────────
               1                 2                 3                 4
]],
  },
  {
    name = "xychart example 4",
    docs = { type = "xychart", example = 4 },
    source = [[
---
config:
  themeVariables:
    xyChart:
      plotColorPalette: '#000000, #0000FF, #00FF00, #FF0000'
---
xychart
title "Different Colors in xyChart"
x-axis "categoriesX" ["Category 1", "Category 2", "Category 3", "Category 4"]
y-axis "valuesY" 0 --> 50
%% Black line
line [10,20,30,40]
%% Blue bar
bar [20,30,25,35]
%% Green bar
bar [15,25,20,30]
%% Red line
line [5,15,25,35]
]],
    drawing = [[
 Different Colors in xyChart
 valuesY
 50 ┐
    │
    │
 40 ┤                                                     ╭────────●
    │                                                     │ ╭▂▂▂▂▂▂◆
    │                                                     │ │███████
 30 ┤                    ▅▅▅▅▅▅▅        ╭────────●────────╯ │███████▅▅▅▅▅▅▅
    │                    ███████        │                   │███████▓▓▓▓▓▓▓
    │                    ███████▓▓▓▓▓▓▓ │ ╭██████◆──────────╯███████▓▓▓▓▓▓▓
 20 ┤  ▃▃▃▃▃▃▃        ╭────────●────────╯ │███████▃▃▃▃▃▃▃    ███████▓▓▓▓▓▓▓
    │  ███████        │  ███████▓▓▓▓▓▓▓   │███████▓▓▓▓▓▓▓    ███████▓▓▓▓▓▓▓
    │  ███████▆▆▆▆▆▆▆ │ ╭──────◆──────────╯███████▓▓▓▓▓▓▓    ███████▓▓▓▓▓▓▓
 10 ┤  ██████●────────╯ │███████▓▓▓▓▓▓▓    ███████▓▓▓▓▓▓▓    ███████▓▓▓▓▓▓▓
    │  ███████▓▓▓▓▓▓▓   │███████▓▓▓▓▓▓▓    ███████▓▓▓▓▓▓▓    ███████▓▓▓▓▓▓▓
    │  ██████◆──────────╯███████▓▓▓▓▓▓▓    ███████▓▓▓▓▓▓▓    ███████▓▓▓▓▓▓▓
    │  ███████▓▓▓▓▓▓▓    ███████▓▓▓▓▓▓▓    ███████▓▓▓▓▓▓▓    ███████▓▓▓▓▓▓▓
  0 ┴────────┬─────────────────┬─────────────────┬─────────────────┬─────────
         Category 1        Category 2        Category 3        Category 4
                                   categoriesX
 ● line 1   █ bar 1   ▓ bar 2   ◆ line 2
]],
  },
  {
    name = "xychart example 5",
    docs = { type = "xychart", example = 5 },
    source = [[
---
config:
    xyChart:
        showDataLabel: true
---
xychart
    title "Genres in top 100 book survey of 2025"
    x-axis [comedy, romance, mystery, crime, "non fiction", other]
    y-axis "Number of Books" 0 --> 30
    bar [12,2,20,25,17,24]
]],
    drawing = [[
 Genres in top 100 book survey of 2025
 Number of Books
 30 ┐
    │
 25 ┤                                      ▃▃▃▃▃▃▃▃▃
    │                                      █████████               ▆▆▆▆▆▆▆▆▆
    │                                      █████████               █████████
 20 ┤                          ▅▅▅▅▅▅▅▅▅   █████████               █████████
    │                          █████████   █████████   ▁▁▁▁▁▁▁▁▁   █████████
    │                          █████████   █████████   █████████   █████████
 15 ┤                          █████████   █████████   █████████   █████████
    │  ▃▃▃▃▃▃▃▃▃               █████████   █████████   █████████   █████████
 10 ┤  █████████               █████████   █████████   █████████   █████████
    │  █████████               █████████   █████████   █████████   █████████
    │  █████████               █████████   █████████   █████████   █████████
  5 ┤  █████████               █████████   █████████   █████████   █████████
    │  █████████   ▁▁▁▁▁▁▁▁▁   █████████   █████████   █████████   █████████
    │  █████████   █████████   █████████   █████████   █████████   █████████
  0 ┴──────┬───────────┬───────────┬───────────┬───────────┬───────────┬─────
         comedy     romance     mystery      crime    non fiction    other
]],
  },
  {
    name = "xychart example 6",
    docs = { type = "xychart", example = 6 },
    source = [[
---
config:
    xyChart:
        showDataLabel: true
        showDataLabelOutsideBar: true
---
xychart
    title "Genres in top 100 book survey of 2025"
    x-axis [comedy, romance, mystery, crime, "non fiction", other]
    y-axis "Number of Books" 0 --> 30
    bar [12,2,20,25,17,24]
]],
    drawing = [[
 Genres in top 100 book survey of 2025
 Number of Books
 30 ┐
    │
 25 ┤                                      ▃▃▃▃▃▃▃▃▃
    │                                      █████████               ▆▆▆▆▆▆▆▆▆
    │                                      █████████               █████████
 20 ┤                          ▅▅▅▅▅▅▅▅▅   █████████               █████████
    │                          █████████   █████████   ▁▁▁▁▁▁▁▁▁   █████████
    │                          █████████   █████████   █████████   █████████
 15 ┤                          █████████   █████████   █████████   █████████
    │  ▃▃▃▃▃▃▃▃▃               █████████   █████████   █████████   █████████
 10 ┤  █████████               █████████   █████████   █████████   █████████
    │  █████████               █████████   █████████   █████████   █████████
    │  █████████               █████████   █████████   █████████   █████████
  5 ┤  █████████               █████████   █████████   █████████   █████████
    │  █████████   ▁▁▁▁▁▁▁▁▁   █████████   █████████   █████████   █████████
    │  █████████   █████████   █████████   █████████   █████████   █████████
  0 ┴──────┬───────────┬───────────┬───────────┬───────────┬───────────┬─────
         comedy     romance     mystery      crime    non fiction    other
]],
  },
  {
    name = "xychart example 9",
    docs = { type = "xychart", example = 9 },
    source = [[
---
config:
    xyChart:
        width: 900
        height: 600
        showDataLabel: true
    themeVariables:
        xyChart:
            titleColor: "#ff0000"
---
xychart
    title "Sales Revenue"
    x-axis [jan, feb, mar, apr, may, jun, jul, aug, sep, oct, nov, dec]
    y-axis "Revenue (in $)" 4000 --> 11000
    bar [5000, 6000, 7500, 8200, 9500, 10500, 11000, 10200, 9200, 8500, 7000, 6000]
    line [5000, 6000, 7500, 8200, 9500, 10500, 11000, 10200, 9200, 8500, 7000, 6000]
]],
    drawing = [[
 Sales Revenue
 Revenue (in $)
 11000 ┐                                    ╭██●██╮
       │                              ╭▇▇●▇▇╯█████╰▁▁●▁▁╮
 10000 ┤                              │█████ █████ █████│
       │                        ╭▅▅●▅▅╯█████ █████ █████│
  9000 ┤                        │█████ █████ █████ █████╰▇▇●▇▇╮
       │                        │█████ █████ █████ █████ █████╰▂▂●▂▂╮
  8000 ┤                  ╭▅▅●▅▅╯█████ █████ █████ █████ █████ █████│
       │                  │█████ █████ █████ █████ █████ █████ █████│
       │            ╭██●██╯█████ █████ █████ █████ █████ █████ █████│
  7000 ┤            │█████ █████ █████ █████ █████ █████ █████ █████╰▇▇●▇▇╮
       │            │█████ █████ █████ █████ █████ █████ █████ █████ █████│
  6000 ┤      ╭▅▅●▅▅╯█████ █████ █████ █████ █████ █████ █████ █████ █████╰▅▅●▅▅
       │      │█████ █████ █████ █████ █████ █████ █████ █████ █████ █████ █████
  5000 ┤ ▂▂●▂▂╯█████ █████ █████ █████ █████ █████ █████ █████ █████ █████ █████
       │ █████ █████ █████ █████ █████ █████ █████ █████ █████ █████ █████ █████
       │ █████ █████ █████ █████ █████ █████ █████ █████ █████ █████ █████ █████
  4000 ┴───┬─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┬──
          jan   feb   mar   apr   may   jun   jul   aug   sep   oct   nov   dec
]],
  },
  {
    name = "a horizontal XY chart with bars both ways, a clipped one, a line and styling",
    width = 48,
    source = [[
xychart-beta horizontal %% a comment
    title "Stock<br>by fruit"
    x-axis Fruit [apples, "very long pears indeed", "梨"]
    y-axis Boxes -5 --> 20
    bar "2023" [3, -4, 40]
    bar "2024" [5.5, -0.1, 12] :::red
    line average [1, 2, -3]
    classDef red fill:#f00;
    click apples "https://example.com"
]],
    drawing = [[
 Stock by fruit
 Fruit
                  │
           apples ┤      █●█▌
                  │      ▓│▓▓▓▓▍
                  │       ╰╮
 very long pears… ┤ ▐████  ●
                  │     ▕  │
                  │  ╭─────╯
               梨 ┤  ●   ███████████████████████
                  │      ▓▓▓▓▓▓▓▓▓▓▓▓▓▊
                  └┬────┬─────┬─────┬─────┬────┐
                   -5   0     5     10    15  20
                               Boxes
 █ 2023   ▓ 2024   ● average
]],
  },
  {
    name = "an XY chart with two lines of different lengths over a range of numbers",
    width = 40,
    source = [[
---
title: Population
---
xychart
    x-axis Year 1990 --> 2020
    line [1, 2, 3, 2, 1, 5, 6, 7, 8, 9, 10, 3, 4]
    line "expected" [5, 3]
]],
    drawing = [[
 Population
 10 ┐                    ╭●╮
    │                  ╭●╯ │
    │                  │   │
  8 ┤                ╭●╯   │
    │                │     │
    │              ╭●╯     │
    │              │       │
  6 ┤            ╭●╯       │
    │ ◆─────────●───────╮  │
    │          │        │  │
  4 ┤          │        │  │ ╭●
    │          │        │  │ │
    │    ╭●╮   │        ╰───●─◆
    │    │ │   │
  2 ┤  ╭●╯ ╰●╮ │
    │ ●╯     ╰●╯
    └─┬─────┬─────┬─────┬─────┐
     1990 1997.5 2005 2012.5 2020
                Year
 ● line 1   ◆ expected
]],
  },
  {
    name = "a narrow XY chart with cut categories and bars below zero",
    width = 40,
    source = [[
xychart
    accTitle: Profit
    x-axis [spring, summer, autumn, "the winter"]
    bar "north" [3, -4, 1.5, -0.01]
    bar "south" [-1, 2.25, 0, 4]
]],
    drawing = [[
  4 ┐                            ▓▓▓
    │                            ▓▓▓
  3 ┤ ███                        ▓▓▓
    │ ███        ▄▄▄             ▓▓▓
  2 ┤ ███        ▓▓▓             ▓▓▓
    │ ███        ▓▓▓  ███        ▓▓▓
  1 ┤ ███        ▓▓▓  ███        ▓▓▓
    │ ███        ▓▓▓  ███        ▓▓▓
  0 ┤    ▓▓▓  ███             ▔▔▔
    │    ▓▓▓  ███
 -1 ┤         ███
    │         ███
 -2 ┤         ███
    │         ███
 -3 ┤         ███
    │         ███
 -4 ┴───┬───────┬───────┬───────┬────
      spring  summer  autumn the wi…
 █ north   ▓ south
]],
  },
  {
    name = "radar example 1",
    docs = { type = "radar", example = 1 },
    source = [[
---
title: "Grades"
---
radar
  axis m["Math"], s["Science"], e["English"]
  axis h["History"], g["Geography"], a["Art"]
  curve a["Alice"]{85, 90, 80, 70, 75, 90}
  curve b["Bob"]{70, 75, 85, 80, 90, 85}

  max 100
  min 0
]],
    drawing = [[
 Grades                                                          █ Alice   ▓ Bob
 Math       ███████████████████████████████████████████████████████▎          85
            ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▌                    70
 Science    ██████████████████████████████████████████████████████████▌       90
            ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▊                 75
 English    ████████████████████████████████████████████████████              80
            ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▎          85
 History    █████████████████████████████████████████████▌                    70
            ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓              80
 Geography  ████████████████████████████████████████████████▊                 75
            ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▌       90
 Art        ██████████████████████████████████████████████████████████▌       90
            ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▎          85
]],
  },
  {
    name = "radar example 2",
    docs = { type = "radar", example = 2 },
    source = [[
radar
  title Restaurant Comparison
  axis food["Food Quality"], service["Service"], price["Price"]
  axis ambiance["Ambiance"]

  curve a["Restaurant A"]{4, 3, 2, 4}
  curve b["Restaurant B"]{3, 4, 3, 3}
  curve c["Restaurant C"]{2, 3, 4, 2}
  curve d["Restaurant D"]{2, 2, 4, 3}

  graticule polygon
  max 5
]],
    drawing = [[
 Restaurant Comparison
 █ Restaurant A   ▓ Restaurant B   ▒ Restaurant C   ░ Restaurant D
 Food Quality  ██████████████████████████████████████████████████▍             4
               ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▊                          3
               ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▎                                      2
               ░░░░░░░░░░░░░░░░░░░░░░░░░▎                                      2
 Service       █████████████████████████████████████▊                          3
               ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▍             4
               ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▊                          3
               ░░░░░░░░░░░░░░░░░░░░░░░░░▎                                      2
 Price         █████████████████████████▎                                      2
               ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▊                          3
               ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▍             4
               ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▍             4
 Ambiance      ██████████████████████████████████████████████████▍             4
               ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▊                          3
               ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▎                                      2
               ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▊                          3
]],
  },
  {
    name = "radar example 3",
    docs = { type = "radar", example = 3 },
    source = [[
---
config:
  radar:
    axisScaleFactor: 0.25
    curveTension: 0.1
  themeVariables:
    cScale0: "#FF0000"
    cScale1: "#00FF00"
    cScale2: "#0000FF"
    radar:
      curveOpacity: 0
---
radar
  axis A, B, C, D, E
  curve c1{1,2,3,4,5}
  curve c2{5,4,3,2,1}
  curve c3{3,3,3,3,3}
]],
    drawing = [[
 █ c1   ▓ c2   ▒ c3
 A  ██████████████▊                                                            1
    ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓ 5
    ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▍                              3
 B  █████████████████████████████▋                                             2
    ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▎               4
    ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▍                              3
 C  ████████████████████████████████████████████▍                              3
    ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▍                              3
    ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▍                              3
 D  ███████████████████████████████████████████████████████████▎               4
    ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▋                                             2
    ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▍                              3
 E  ██████████████████████████████████████████████████████████████████████████ 5
    ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▊                                                            1
    ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▍                              3
]],
  },
  {
    name = "a radar chart in 40 cells, with five curves and labels that wrap",
    width = 40,
    source = [[
radar-beta:
  title Languages compared
  axis speed["Speed of the programs"], tools["Tools"]
  curve a["Lua"]{speed: 6.5, tools: 5}, b["Go"]{tools: 9, speed: 8}
  curve c["Rust"]{9.75, 9}
  curve d["Ruby"]{4, 7}
  curve e["C"]{10, 6}
  showLegend false
  min 2
]],
    drawing = [[
 Languages compared
 █ Lua   ▓ Go   ▒ Rust   ░ Ruby   █ C
 Speed of the  ███████████▎          6.5
 programs      ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓         8
               ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▍ 9.75
               ░░░░░                   4
               ████████████████████   10
 Tools         ███████▌                5
               ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▌      9
               ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▌      9
               ░░░░░░░░░░░░▌           7
               ██████████              6
]],
  },
  {
    name = "wardley example 1",
    docs = { type = "wardley", example = 1 },
    source = [[
wardley
title Tea Shop Value Chain

anchor Business [0.95, 0.63]
component Cup of Tea [0.79, 0.61]
component Tea [0.63, 0.81]
component Hot Water [0.52, 0.80]
component Kettle [0.43, 0.35]
component Power [0.10, 0.70]

Business -> Cup of Tea
Cup of Tea -> Tea
Cup of Tea -> Hot Water
Hot Water -> Kettle
Kettle -> Power

evolve Kettle 0.62
evolve Power 0.89

note "Standardising power allows Kettles to evolve faster" [0.30, 0.49]
]],
    drawing = [[
                              Tea Shop Value Chain
▲ Visibility
┌──────────────────────────────────────────────────────────────────────────────┐
│                                                                              │
│                                               ┌─■ Business                   │
│                                               │                              │
│                                               │                              │
│                                               │                              │
│                                               │                              │
│                                               ● Cup of Tea                   │
│                                               │          │                   │
│                                               │          │                   │
│                                               │          │                   │
│                                               │          │                   │
│                                               │          └────● Tea          │
│                                               │                              │
│                                               │                              │
│                                               └──────────────● Hot Water     │
│                                                              │               │
│                                                              │               │
│                    Kettle ●┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄►             │               │
│                         │ │                                  │               │
│                         │ └──────────────────────────────────┘               │
│                         │                                                    │
│                         │            Standardising power allows              │
│                         │            Kettles to evolve faster                │
│                         │                                                    │
│                         │                                                    │
│                         │                                                    │
│                         │                                                    │
│                         └──────────────────────Power ●┄┄┄┄┄┄┄┄┄┄┄┄┄┄►        │
│                                                                              │
│                                                                              │
└───────────────────┬───────────────────┬──────────────────┬───────────────────┘
       Genesis          Custom Built          Product            Commodity
                                                                     Evolution ►
]],
  },
  {
    name = "wardley example 2",
    docs = { type = "wardley", example = 2 },
    source = [[
wardley
title Your Map Title
size [1100, 600]
]],
    drawing = [[
                                 Your Map Title
▲ Visibility
┌──────────────────────────────────────────────────────────────────────────────┐
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
└───────────────────┬───────────────────┬──────────────────┬───────────────────┘
       Genesis          Custom Built          Product            Commodity
                                                                     Evolution ►
]],
  },
  {
    name = "wardley example 3",
    docs = { type = "wardley", example = 3 },
    source = [[
wardley
title Coordinate Examples

component Infrastructure [0.30, 0.20]        %% Low visibility, low evolution
component Product [0.70, 0.60]               %% High visibility, mid evolution
component User Need [0.90, 0.95]             %% High visibility, high evolution
]],
    drawing = [[
                              Coordinate Examples
▲ Visibility
┌──────────────────────────────────────────────────────────────────────────────┐
│                                                                              │
│                                                                              │
│                                                                User Need ●   │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                              ● Product                       │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│               ● Infrastructure                                               │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
└───────────────────┬───────────────────┬──────────────────┬───────────────────┘
       Genesis          Custom Built          Product            Commodity
                                                                     Evolution ►
]],
  },
  {
    name = "wardley example 4",
    docs = { type = "wardley", example = 4 },
    source = [[
wardley
title Components

component API [0.60, 0.70]
component Database [0.40, 0.85] label [-50, 10]
component "Custom Service" [0.55, 0.35]
]],
    drawing = [[
                                   Components
▲ Visibility
┌──────────────────────────────────────────────────────────────────────────────┐
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                      ● API                   │
│                           ● Custom Service                                   │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                  ● Database  │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
└───────────────────┬───────────────────┬──────────────────┬───────────────────┘
       Genesis          Custom Built          Product            Commodity
                                                                     Evolution ►
]],
  },
  {
    name = "wardley example 5",
    docs = { type = "wardley", example = 5 },
    source = [[
wardley
title Hyphenated Names

component real-time processing [0.55, 0.40]
component end-user [0.90, 0.95]

end-user -> real-time processing
]],
    drawing = [[
                                Hyphenated Names
▲ Visibility
┌──────────────────────────────────────────────────────────────────────────────┐
│                                                                              │
│                                                                              │
│                                                                 end-user ●   │
│                                                                          │   │
│                                                                          │   │
│                                                                          │   │
│                                                                          │   │
│                                                                          │   │
│                                                                          │   │
│                                                                          │   │
│                                                                          │   │
│                                                                          │   │
│                                                                          │   │
│                               ● real-time processing─────────────────────┘   │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
└───────────────────┬───────────────────┬──────────────────┬───────────────────┘
       Genesis          Custom Built          Product            Commodity
                                                                     Evolution ►
]],
  },
  {
    name = "wardley example 6",
    docs = { type = "wardley", example = 6 },
    source = [[
wardley
title Anchors

anchor Customer [0.90, 0.95]
anchor Business [0.85, 0.90]

component Service [0.70, 0.75]

Customer -> Service
Business -> Service
]],
    drawing = [[
                                    Anchors
▲ Visibility
┌──────────────────────────────────────────────────────────────────────────────┐
│                                                                              │
│                                                                              │
│                                                                 Customer ■   │
│                                                                          │   │
│                                                          ┌──Business ■   │   │
│                                                          │               │   │
│                                                          │               │   │
│                                                          │               │   │
│                                                          │               │   │
│                                                          ● Service───────┘   │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
└───────────────────┬───────────────────┬──────────────────┬───────────────────┘
       Genesis          Custom Built          Product            Commodity
                                                                     Evolution ►
]],
  },
  {
    name = "wardley example 7",
    docs = { type = "wardley", example = 7 },
    source = [[
wardley
title Inertia

component Legacy System [0.45, 0.40] (inertia)
component New Platform [0.65, 0.45]

Legacy System -> New Platform
]],
    drawing = [[
                                    Inertia
▲ Visibility
┌──────────────────────────────────────────────────────────────────────────────┐
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                   ● New Platform                             │
│                                   │                                          │
│                                   │                                          │
│                                   │                                          │
│                                   │                                          │
│                                   │                                          │
│                               ● Legacy System (inertia)                      │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
└───────────────────┬───────────────────┬──────────────────┬───────────────────┘
       Genesis          Custom Built          Product            Commodity
                                                                     Evolution ►
]],
  },
  {
    name = "wardley example 8",
    docs = { type = "wardley", example = 8 },
    source = [[
wardley
title Sourcing Strategy

anchor Customer [0.80, 0.95]
component Custom App [0.45, 0.85] (build)
component Off-the-shelf Tool [0.85, 0.65] (buy)
component Managed Service [0.60, 0.40] (outsource)
component Cloud Platform [0.95, 0.25] (market)

Customer -> Custom App
Custom App -> Off-the-shelf Tool
Custom App -> Managed Service
Off-the-shelf Tool -> Cloud Platform
]],
    drawing = [[
                               Sourcing Strategy
▲ Visibility
┌──────────────────────────────────────────────────────────────────────────────┐
│                                                                              │
│                   ● Cloud Platform (market)──────┐                           │
│                                                  │                           │
│                                                  │                           │
│                                                  ● Off-the-shelf Tool (buy)  │
│                                                             │   Customer ■   │
│                                                             │    │           │
│                                                             │    │           │
│                                                             │    │           │
│                                                             │    │           │
│                                                             │    │           │
│                                                             │    │           │
│                               ● Managed Service (outsource) │    │           │
│                                               │             │    │           │
│                                               │             │    │           │
│                                               │             │    │           │
│                                               Custom App (build) ●           │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
└───────────────────┬───────────────────┬──────────────────┬───────────────────┘
       Genesis          Custom Built          Product            Commodity
                                                                     Evolution ►
]],
  },
  {
    name = "wardley example 9",
    docs = { type = "wardley", example = 9 },
    source = [[
wardley
title Link Types

component User [0.90, 0.95]
component App [0.75, 0.75]
component API [0.60, 0.60]
component Cache [0.65, 0.45]
component Database [0.15, 0.80]

User -> App
App +> API
API -> Database
API +<> Cache
Cache +'backup'> Database
]],
    drawing = [[
                                   Link Types
▲ Visibility
┌──────────────────────────────────────────────────────────────────────────────┐
│                                                                              │
│                                                                              │
│                                                          ┌──────────User ●   │
│                                                          │                   │
│                                                          │                   │
│                                                          │                   │
│                                                          │                   │
│                                              ┌───────────● App               │
│                                              │                               │
│                                              │                               │
│                                   ● Cache─────── backup ─────┐               │
│                                   ▲          ▼               │               │
│                                   └─────────►● API           │               │
│                                              │               │               │
│                                              │               │               │
│                                              │               │               │
│                                              │               │               │
│                                              │               │               │
│                                              │               │               │
│                                              │               │               │
│                                              │               │               │
│                                              │               │               │
│                                              │               │               │
│                                              │               │               │
│                                              │               ▼               │
│                                              └───────────────● Database      │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
└───────────────────┬───────────────────┬──────────────────┬───────────────────┘
       Genesis          Custom Built          Product            Commodity
                                                                     Evolution ►
]],
  },
  {
    name = "wardley example 10",
    docs = { type = "wardley", example = 10 },
    source = [[
wardley
title Evolution

component Database [0.40, 0.50]
component API [0.55, 0.60]

Database -> API

evolve Database 0.75
evolve API 0.80
]],
    drawing = [[
                                   Evolution
▲ Visibility
┌──────────────────────────────────────────────────────────────────────────────┐
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                       ┌──API ●┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄►               │
│                                       │                                      │
│                                       │                                      │
│                                       │                                      │
│                                       │                                      │
│                              Database ●┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄►                   │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
└───────────────────┬───────────────────┬──────────────────┬───────────────────┘
       Genesis          Custom Built          Product            Commodity
                                                                     Evolution ►
]],
  },
  {
    name = "wardley example 11",
    docs = { type = "wardley", example = 11 },
    source = [[
wardley
title Pipeline Evolution

component Database [0.40, 0.60]

pipeline Database {
  component "File System" [0.25]
  component "SQL DB" [0.50]
  component "NoSQL" [0.70]
  component "Cloud DB" [0.85]
}
]],
    drawing = [[
                               Pipeline Evolution
▲ Visibility
┌──────────────────────────────────────────────────────────────────────────────┐
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                              ● Database                      │
│                  ┌─ Database ─────────────────────────────────────────────┐  │
│                  │                                                        │  │
│                  │ ● File System      ● SQL DB      ● NoSQL    ● Cloud DB │  │
│                  │                                                        │  │
│                  └────────────────────────────────────────────────────────┘  │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
└────────────────────┬──────────────────┬─────────────────┬────────────────────┘
       Genesis           Custom Built         Product           Commodity
                                                                     Evolution ►
]],
  },
  {
    name = "wardley example 12",
    docs = { type = "wardley", example = 12 },
    source = [[
wardley
title Custom Stages

evolution Unmodelled -> Divergent -> Convergent -> Modelled

component Raw Data [0.15, 0.20]
component Analysis [0.45, 0.50]
component Reports [0.75, 0.70]
]],
    drawing = [[
                                 Custom Stages
▲ Visibility
┌──────────────────────────────────────────────────────────────────────────────┐
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                      ● Reports               │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                       ● Analysis                             │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│               ● Raw Data                                                     │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
└───────────────────┬───────────────────┬──────────────────┬───────────────────┘
     Unmodelled           Divergent          Convergent          Modelled
                                                                     Evolution ►
]],
  },
  {
    name = "wardley example 13",
    docs = { type = "wardley", example = 13 },
    source = [[
wardley
title Dual Label Stages

evolution Genesis / Concept -> Custom / Emerging -> Product / Converging -> Commodity / Accepted

component Novel Idea [0.05, 0.20]
component Custom Solution [0.35, 0.50]
component Product [0.65, 0.70]
component Utility [0.95, 0.90]
]],
    drawing = [[
                               Dual Label Stages
▲ Visibility
┌──────────────────────────────────────────────────────────────────────────────┐
│                                                                              │
│                                                              Utility ●       │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                      ● Product               │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                       ● Custom Solution                      │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│               ● Novel Idea                                                   │
│                                                                              │
└───────────────────┬───────────────────┬──────────────────┬───────────────────┘
  Genesis / Concept   Custom / Emerging      Product /          Commodity /
                                             Converging          Accepted
                                                                     Evolution ►
]],
  },
  {
    name = "wardley example 14",
    docs = { type = "wardley", example = 14 },
    source = [[
wardley
title Custom Widths

evolution Genesis@0.2 -> Custom@0.4 -> Product@0.75 -> Commodity@1.0

component Novel [0.75, 0.15]
component Bespoke [0.70, 0.35]
component Product [0.65, 0.65]
component Utility [0.60, 0.90]
]],
    drawing = [[
                                 Custom Widths
▲ Visibility
┌──────────────────────────────────────────────────────────────────────────────┐
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│           ● Novel                                                            │
│                                                                              │
│                           ● Bespoke                                          │
│                                                  ● Product                   │
│                                                                              │
│                                                              Utility ●       │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
└───────────────┬───────────────┬──────────────────────────┬───────────────────┘
     Genesis         Custom               Product                Commodity
                                                                     Evolution ►
]],
  },
  {
    name = "wardley example 15",
    docs = { type = "wardley", example = 15 },
    source = [[
wardley
title Notes

component API [0.60, 0.70]
component Database [0.40, 0.50]

API -> Database

note "Critical decision point" [0.65, 0.55]
note "High risk area" [0.40, 0.35]
]],
    drawing = [[
                                     Notes
▲ Visibility
┌──────────────────────────────────────────────────────────────────────────────┐
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                          Critical decision point             │
│                                                                              │
│                                       ┌──────────────● API                   │
│                                       │                                      │
│                                       │                                      │
│                                       │                                      │
│                                       │                                      │
│                                       │                                      │
│                                       ● Database                             │
│                           High risk area                                     │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
└───────────────────┬───────────────────┬──────────────────┬───────────────────┘
       Genesis          Custom Built          Product            Commodity
                                                                     Evolution ►
]],
  },
  {
    name = "wardley example 16",
    docs = { type = "wardley", example = 16 },
    source = [[
wardley
title Annotations

component API [0.60, 0.70]
component Cache [0.50, 0.55]
component Database [0.40, 0.40]

API -> Cache
Cache -> Database

annotations [0.10, 0.90]
annotation 1,[0.60, 0.65] "Critical component"
annotation 2,[0.50, 0.50] "Performance layer"
annotation 3,[0.40, 0.35] "Data persistence"
]],
    drawing = [[
                                  Annotations
▲ Visibility
┌──────────────────────────────────────────────────────────────────────────────┐
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                  [1]                         │
│                                          ┌───────────● API                   │
│                                          │                                   │
│                                          │                                   │
│                               ┌──────────● Cache                             │
│                               │       [2]                                    │
│                               │                                              │
│                          [3]  ● Database                                     │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
└───────────────────┬───────────────────┬──────────────────┬───────────────────┘
       Genesis          Custom Built          Product            Commodity
                                                                     Evolution ►

[1]  Critical component [0.6, 0.65]
[2]  Performance layer [0.5, 0.5]
[3]  Data persistence [0.4, 0.35]
]],
  },
  {
    name = "wardley example 18",
    docs = { type = "wardley", example = 18 },
    source = [[
wardley
title Custom Size
size [800, 1000]
]],
    drawing = [[
                                  Custom Size
▲ Visibility
┌──────────────────────────────────────────────────────────────────────────────┐
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
└───────────────────┬───────────────────┬──────────────────┬───────────────────┘
       Genesis          Custom Built          Product            Commodity
                                                                     Evolution ►
]],
  },
  {
    name = "a narrow wardley map with two pipelines, movements, links of every kind and styling",
    width = 60,
    source = [[
---
title: Kettles
---
wardley-beta
  %% styling draws nothing
  classDef hot fill:#f96
  evolution New@0.3 -> Known@0.7 -> "Bought, or #quot;rented#quot;"@1.0
  anchor User [0.98, 0.7]
  component Tea [0.8, 0.6]:::hot (build)
  component Kettle [0.55, 0.3] label [-20, 10] inertia
  component Power [0.2, 0.5]
  component Gas [0.18, 0.5]
  pipeline Kettle {
    component Stove [0.15]
    component Electric [0.55]
    component Smart [0.6]
  }
  pipeline Power {
    component Coal [0.4]
    component Solar [0.6]
  }
  User +> Tea
  Tea +'boils'> Electric
  Kettle -.-> Power; needs
  Gas +<> Stove
  evolve Power 0.9
  evolve Kettle_Stove 0.05
  style Tea fill:#fff
  click Tea "https://example.com"
  note "Smart kettles need an app" [0.9, 0.05]
  annotation 1,[0.4, 0.9] "A crowded market"
]],
    drawing = [[
                          Kettles
▲ Visibility
┌──────────────────────────────────────────────────────────┐
│                                       ■ User             │
│                                       │                  │
│    Smart kettles need an              │                  │
│    app                                ▼                  │
│                                  ● Tea (build)           │
│                                    │                     │
│                                    │                     │
│                                    │                     │
│                                  boils                   │
│   ┌┄┄┄┄┄┄┄┄┄┄┄┄┄┄● Kettle (inertia)│                     │
│   ┆    ┌─ Kettle (inertia) ────────│─────┐               │
│   ┆    │                        ┌──┘     │               │
│   ┆◄┄┄┄┄┄● Stove     Electric ●◄┘● Smart │               │
│ needs  │ ▲                               │               │
│   ┆    └─│───────────────────────────────┘               │
│   ┆      │                                               │
│   ┆      │                                       [1]     │
│   └┄┄┄┄┄┄│┄┄┄┄┄┄┄┄┄┄┄┄Power ●┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄►       │
│          │          ┌─ Power ────────────┐               │
│          │          │                    │               │
│          │          │ ● Coal     ● Solar │               │
│          │          │                    │               │
│          │          └────────────────────┘               │
│          │                                               │
│          └─────────────────►● Gas                        │
└──────────────────┬────────────────────┬──────────────────┘
        New                Known             Bought, or
                                              "rented"
                                                 Evolution ►

[1]  A crowded market [0.4, 0.9]
]],
  },
  {
    name = "a wardley map with wide characters and components on one cell",
    width = 44,
    source = [[
wardley
title 茶店
anchor "お客様" [0.95, 0.5]
component "お茶" [0.7, 0.6] (market)
component "お湯" [0.7, 0.62]
component Water [0.3, 0.8]
component Tap [0.3, 0.8]
"お客様" -> "お茶"
"お客様" -> "お湯"
"お湯" -> Water
Tap -> "お茶"
note "水は どこにでも ある" [0.3, 0.1]
]],
    drawing = [[
                    茶店
▲ Visibility
┌──────────────────────────────────────────┐
│                     ■ お客様             │
│                     │    │               │
│                     │    │               │
│                     │    │               │
│           お茶 (market) ●● お湯          │
│                         ││               │
│                         └───────┐        │
│                          │      │        │
│                          │      │        │
│                          │      │        │
│                          │      │        │
│    水は どこにでも       └──────●1       │
│    ある                                  │
│                                          │
│                                          │
│                                          │
└──────────┬──────────┬─────────┬──────────┘
  Genesis     Custom    Product  Commodity
              Built
                                 Evolution ►

1  Water [0.3, 0.8]
   Tap [0.3, 0.8]
お湯 -> Water
Tap -> お茶
]],
  },
  {
    name = "treemap example 1",
    docs = { type = "treemap", example = 1 },
    source = [[
treemap
"Section 1"
    "Leaf 1.1": 12
    "Section 1.2"
      "Leaf 1.2.1": 12
"Section 2"
    "Leaf 2.1": 20
    "Leaf 2.2": 25
]],
    drawing = [[
┌─ Section 2 ────────────────────────────────────┐┌─ Section 1 ────────────────┐
│┌──────────────────────────────────────────────┐││┌──────────────────────────┐│
││                                              ││││                          ││
││                                              ││││                          ││
││                                              ││││                          ││
││                                              ││││                          ││
││                                              ││││                          ││
││                                              ││││                          ││
││                                              ││││         Leaf 1.1         ││
││                                              ││││            12            ││
││                   Leaf 2.2                   ││││                          ││
││                      25                      ││││                          ││
││                                              ││││                          ││
││                                              ││││                          ││
││                                              ││││                          ││
││                                              ││││                          ││
││                                              ││││                          ││
││                                              │││└──────────────────────────┘│
││                                              │││┌─ Section 1.2 ────────────┐│
││                                              ││││┌────────────────────────┐││
││                                              │││││                        │││
│└──────────────────────────────────────────────┘││││                        │││
│┌──────────────────────────────────────────────┐││││                        │││
││                                              │││││                        │││
││                                              │││││                        │││
││                                              │││││                        │││
││                                              │││││                        │││
││                                              │││││       Leaf 1.2.1       │││
││                                              │││││           12           │││
││                   Leaf 2.1                   │││││                        │││
││                      20                      │││││                        │││
││                                              │││││                        │││
││                                              │││││                        │││
││                                              │││││                        │││
││                                              │││││                        │││
││                                              │││││                        │││
││                                              │││││                        │││
││                                              ││││└────────────────────────┘││
│└──────────────────────────────────────────────┘││└──────────────────────────┘│
└────────────────────────────────────────────────┘└────────────────────────────┘
]],
  },
  {
    name = "treemap example 2",
    docs = { type = "treemap", example = 2 },
    source = [[
treemap
"Category A"
    "Item A1": 10
    "Item A2": 20
"Category B"
    "Item B1": 15
    "Item B2": 25
]],
    drawing = [[
┌─ Category B ─────────────────────────────────────────────────────────────────┐
│┌───────────────────────────────────────────────┐┌───────────────────────────┐│
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                    Item B2                    ││          Item B1          ││
││                      25                       ││            15             ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
│└───────────────────────────────────────────────┘└───────────────────────────┘│
└──────────────────────────────────────────────────────────────────────────────┘
┌─ Category A ─────────────────────────────────────────────────────────────────┐
│┌──────────────────────────────────────────────────┐┌────────────────────────┐│
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
││                     Item A2                      ││        Item A1         ││
││                        20                        ││           10           ││
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
│└──────────────────────────────────────────────────┘└────────────────────────┘│
└──────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "treemap example 3",
    docs = { type = "treemap", example = 3 },
    source = [[
treemap
"Products"
    "Electronics"
        "Phones": 50
        "Computers": 30
        "Accessories": 20
    "Clothing"
        "Men's": 40
        "Women's": 40
]],
    drawing = [[
┌─ Products ───────────────────────────────────────────────────────────────────┐
│┌─ Electronics ───────────────────────────┐┌─ Clothing ──────────────────────┐│
││┌───────────────────────────────────────┐││┌───────────────────────────────┐││
│││                                       ││││                               │││
│││                                       ││││                               │││
│││                                       ││││                               │││
│││                                       ││││                               │││
│││                                       ││││                               │││
│││                                       ││││                               │││
│││                                       ││││                               │││
│││                Phones                 ││││             Men's             │││
│││                  50                   ││││              40               │││
│││                                       ││││                               │││
│││                                       ││││                               │││
│││                                       ││││                               │││
│││                                       ││││                               │││
│││                                       ││││                               │││
│││                                       ││││                               │││
│││                                       ││││                               │││
││└───────────────────────────────────────┘││└───────────────────────────────┘││
││┌───────────────────────┐┌──────────────┐││┌───────────────────────────────┐││
│││                       ││              ││││                               │││
│││                       ││              ││││                               │││
│││                       ││              ││││                               │││
│││                       ││              ││││                               │││
│││                       ││              ││││                               │││
│││                       ││              ││││                               │││
│││                       ││              ││││                               │││
│││       Computers       ││ Accessories  ││││            Women's            │││
│││          30           ││      20      ││││              40               │││
│││                       ││              ││││                               │││
│││                       ││              ││││                               │││
│││                       ││              ││││                               │││
│││                       ││              ││││                               │││
│││                       ││              ││││                               │││
│││                       ││              ││││                               │││
│││                       ││              ││││                               │││
││└───────────────────────┘└──────────────┘││└───────────────────────────────┘││
│└─────────────────────────────────────────┘└─────────────────────────────────┘│
└──────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "treemap example 4",
    docs = { type = "treemap", example = 4 },
    source = [[
treemap
"Section 1"
    "Leaf 1.1": 12
    "Section 1.2":::class1
      "Leaf 1.2.1": 12
"Section 2"
    "Leaf 2.1": 20:::class1
    "Leaf 2.2": 25
    "Leaf 2.3": 12

classDef class1 fill:#991b1b,color:#ffffff,stroke:#f59e0b;
]],
    drawing = [[
┌─ Section 2 ────────────────────────────────────────┐┌─ Section 1 ────────────┐
│┌───────────────────────────────────────┐┌─────────┐││┌──────────────────────┐│
││                                       ││         ││││                      ││
││                                       ││         ││││                      ││
││                                       ││         ││││                      ││
││                                       ││         ││││                      ││
││                                       ││         ││││                      ││
││                                       ││         ││││                      ││
││                                       ││         ││││       Leaf 1.1       ││
││                                       ││         ││││          12          ││
││               Leaf 2.2                ││         ││││                      ││
││                  25                   ││         ││││                      ││
││                                       ││         ││││                      ││
││                                       ││         ││││                      ││
││                                       ││         ││││                      ││
││                                       ││         ││││                      ││
││                                       ││         ││││                      ││
││                                       ││         │││└──────────────────────┘│
││                                       ││         │││┌─ Section 1.2 ────────┐│
││                                       ││Leaf 2.3 ││││┌────────────────────┐││
││                                       ││   12    │││││                    │││
│└───────────────────────────────────────┘│         │││││                    │││
│┌───────────────────────────────────────┐│         │││││                    │││
││                                       ││         │││││                    │││
││                                       ││         │││││                    │││
││                                       ││         │││││                    │││
││                                       ││         │││││                    │││
││                                       ││         │││││     Leaf 1.2.1     │││
││                                       ││         │││││         12         │││
││               Leaf 2.1                ││         │││││                    │││
││                  20                   ││         │││││                    │││
││                                       ││         │││││                    │││
││                                       ││         │││││                    │││
││                                       ││         │││││                    │││
││                                       ││         │││││                    │││
││                                       ││         │││││                    │││
││                                       ││         │││││                    │││
││                                       ││         ││││└────────────────────┘││
│└───────────────────────────────────────┘└─────────┘││└──────────────────────┘│
└────────────────────────────────────────────────────┘└────────────────────────┘
]],
  },
  {
    name = "treemap example 5",
    docs = { type = "treemap", example = 5 },
    source = [[
treemap
"Main"
    "A": 20
    "B":::important
        "B1": 10
        "B2": 15
    "C": 5

classDef important fill:#f96,stroke:#333,stroke-width:2px;
]],
    drawing = [[
┌─ Main ───────────────────────────────────────────────────────────────────────┐
│┌─ B ───────────────────────────────────┐┌───────────────────────────────────┐│
││┌─────────────────────────────────────┐││                                   ││
│││                                     │││                                   ││
│││                                     │││                                   ││
│││                                     │││                                   ││
│││                                     │││                                   ││
│││                                     │││                                   ││
│││                                     │││                                   ││
│││                                     │││                                   ││
│││                                     │││                                   ││
│││                                     │││                                   ││
│││                 B2                  │││                                   ││
│││                 15                  │││                                   ││
│││                                     │││                                   ││
│││                                     │││                 A                 ││
│││                                     │││                20                 ││
│││                                     │││                                   ││
│││                                     │││                                   ││
│││                                     │││                                   ││
│││                                     │││                                   ││
│││                                     │││                                   ││
│││                                     │││                                   ││
││└─────────────────────────────────────┘││                                   ││
││┌─────────────────────────────────────┐││                                   ││
│││                                     │││                                   ││
│││                                     │││                                   ││
│││                                     │││                                   ││
│││                                     │││                                   ││
│││                                     │││                                   ││
│││                 B1                  ││└───────────────────────────────────┘│
│││                 10                  ││┌───────────────────────────────────┐│
│││                                     │││                                   ││
│││                                     │││                                   ││
│││                                     │││                 C                 ││
│││                                     │││                 5                 ││
│││                                     │││                                   ││
││└─────────────────────────────────────┘││                                   ││
│└───────────────────────────────────────┘└───────────────────────────────────┘│
└──────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "treemap example 6",
    docs = { type = "treemap", example = 6 },
    source = [[
---
config:
    theme: 'forest'
---
treemap
"Category A"
    "Item A1": 10
    "Item A2": 20
"Category B"
    "Item B1": 15
    "Item B2": 25
]],
    drawing = [[
┌─ Category B ─────────────────────────────────────────────────────────────────┐
│┌───────────────────────────────────────────────┐┌───────────────────────────┐│
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                    Item B2                    ││          Item B1          ││
││                      25                       ││            15             ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
│└───────────────────────────────────────────────┘└───────────────────────────┘│
└──────────────────────────────────────────────────────────────────────────────┘
┌─ Category A ─────────────────────────────────────────────────────────────────┐
│┌──────────────────────────────────────────────────┐┌────────────────────────┐│
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
││                     Item A2                      ││        Item A1         ││
││                        20                        ││           10           ││
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
│└──────────────────────────────────────────────────┘└────────────────────────┘│
└──────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "treemap example 7",
    docs = { type = "treemap", example = 7 },
    source = [[
---
config:
  treemap:
    diagramPadding: 200
---
treemap
"Category A"
    "Item A1": 10
    "Item A2": 20
"Category B"
    "Item B1": 15
    "Item B2": 25
]],
    drawing = [[
┌─ Category B ─────────────────────────────────────────────────────────────────┐
│┌───────────────────────────────────────────────┐┌───────────────────────────┐│
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                    Item B2                    ││          Item B1          ││
││                      25                       ││            15             ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
│└───────────────────────────────────────────────┘└───────────────────────────┘│
└──────────────────────────────────────────────────────────────────────────────┘
┌─ Category A ─────────────────────────────────────────────────────────────────┐
│┌──────────────────────────────────────────────────┐┌────────────────────────┐│
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
││                     Item A2                      ││        Item A1         ││
││                        20                        ││           10           ││
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
││                                                  ││                        ││
│└──────────────────────────────────────────────────┘└────────────────────────┘│
└──────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "treemap example 8",
    docs = { type = "treemap", example = 8 },
    source = [[
---
config:
  treemap:
    valueFormat: '$0,0'
---
treemap
"Budget"
    "Operations"
        "Salaries": 700000
        "Equipment": 200000
        "Supplies": 100000
    "Marketing"
        "Advertising": 400000
        "Events": 100000
]],
    drawing = [[
┌─ Budget ─────────────────────────────────────────────────────────────────────┐
│┌─ Operations ────────────────────────────────────┐┌─ Marketing ─────────────┐│
││┌───────────────────────────────────────────────┐││┌───────────────────────┐││
│││                                               ││││                       │││
│││                                               ││││                       │││
│││                                               ││││                       │││
│││                                               ││││                       │││
│││                                               ││││                       │││
│││                                               ││││                       │││
│││                                               ││││                       │││
│││                                               ││││                       │││
│││                                               ││││                       │││
│││                                               ││││                       │││
│││                   Salaries                    ││││                       │││
│││                    700000                     ││││                       │││
│││                                               ││││      Advertising      │││
│││                                               ││││        400000         │││
│││                                               ││││                       │││
│││                                               ││││                       │││
│││                                               ││││                       │││
│││                                               ││││                       │││
│││                                               ││││                       │││
│││                                               ││││                       │││
│││                                               ││││                       │││
│││                                               ││││                       │││
│││                                               ││││                       │││
││└───────────────────────────────────────────────┘│││                       │││
││┌───────────────────────────────┐┌──────────────┐│││                       │││
│││                               ││              ││││                       │││
│││                               ││              ││││                       │││
│││                               ││              │││└───────────────────────┘││
│││           Equipment           ││   Supplies   │││┌───────────────────────┐││
│││            200000             ││    100000    ││││                       │││
│││                               ││              ││││        Events         │││
│││                               ││              ││││        100000         │││
│││                               ││              ││││                       │││
│││                               ││              ││││                       │││
││└───────────────────────────────┘└──────────────┘││└───────────────────────┘││
│└─────────────────────────────────────────────────┘└─────────────────────────┘│
└──────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "treemap example 9",
    docs = { type = "treemap", example = 9 },
    source = [[
---
config:
  treemap:
    valueFormat: '.1%'
---
treemap
"Market Share"
    "Company A": 0.35
    "Company B": 0.25
    "Company C": 0.15
    "Others": 0.25
]],
    drawing = [[
┌─ Market Share ───────────────────────────────────────────────────────────────┐
│┌────────────────────────────────────────────┐┌──────────────────────────────┐│
││                                            ││                              ││
││                                            ││                              ││
││                                            ││                              ││
││                                            ││                              ││
││                                            ││                              ││
││                                            ││                              ││
││                                            ││                              ││
││                                            ││                              ││
││                                            ││                              ││
││                 Company A                  ││          Company B           ││
││                    0.35                    ││             0.25             ││
││                                            ││                              ││
││                                            ││                              ││
││                                            ││                              ││
││                                            ││                              ││
││                                            ││                              ││
││                                            ││                              ││
││                                            ││                              ││
││                                            ││                              ││
││                                            ││                              ││
││                                            ││                              ││
│└────────────────────────────────────────────┘└──────────────────────────────┘│
│┌───────────────────────────────────────────────┐┌───────────────────────────┐│
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                    Others                     ││         Company C         ││
││                     0.25                      ││           0.15            ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
││                                               ││                           ││
│└───────────────────────────────────────────────┘└───────────────────────────┘│
└──────────────────────────────────────────────────────────────────────────────┘
]],
  },
  {
    name = "treemap with a list and wide characters",
    source = [[
treemap
title 売上
"国内"
  "東京"
    "Books and magazines": 4,000
    "Toys": 1500
  "大阪": 900
"Overseas"
  "Postcards of all kinds": 30
  "Stamps": 20
]],
    drawing = [[
                                      売上
┌─ 国内 ──────────────────────────────────────────────────────────────────┐┌1──┐
│┌─ 東京 ────────────────────────────────────────────────────────────────┐││┌─┐│
││┌──────────────────────────────────────────────────┐┌─────────────────┐││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││2││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││ ││
│││               Books and magazines                ││      Toys       │││││ ││
│││                      4,000                       ││      1500       │││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 ││││└─┘│
│││                                                  ││                 ││││┌─┐│
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││ ││
│││                                                  ││                 │││││3││
││└──────────────────────────────────────────────────┘└─────────────────┘││││ ││
│└───────────────────────────────────────────────────────────────────────┘│││ ││
│┌───────────────────────────────────────────────────────────────────────┐│││ ││
││                                 大阪                                  ││││ ││
││                                  900                                  ││││ ││
││                                                                       ││││ ││
│└───────────────────────────────────────────────────────────────────────┘││└─┘│
└─────────────────────────────────────────────────────────────────────────┘└───┘

1  Overseas
2  Postcards of all kinds: 30
3  Stamps: 20
]],
  },
  {
    name = "venn example 1",
    docs = { type = "venn", example = 1 },
    source = [[
venn
  title "Team overlap"
  set Frontend
  set Backend
  union Frontend,Backend["APIs"]
]],
    drawing = [[
 Team overlap
 ┌ Frontend ─────────────────┐
 ├ Backend ──────────────────┤
 ├ Frontend ∩ Backend: APIs ─┤
 └───────────────────────────┘
]],
  },
  {
    name = "venn example 2",
    docs = { type = "venn", example = 2 },
    source = [[
venn
  set A["Alpha"]
  set B["Beta"]
  union A,B["AB"]
]],
    drawing = [[
 ┌ Alpha ────────────┐
 ├ Beta ─────────────┤
 ├ Alpha ∩ Beta: AB ─┤
 └───────────────────┘
]],
  },
  {
    name = "venn example 3",
    docs = { type = "venn", example = 3 },
    source = [[
venn
  set Desirable
  set Feasible
  set Viable
  union Desirable,Feasible,Viable["Innovation"]
]],
    drawing = [[
 ┌ Desirable ─────────────────────────────────┐
 ├ Feasible ──────────────────────────────────┤
 ├ Viable ────────────────────────────────────┤
 ├ Desirable ∩ Feasible ∩ Viable: Innovation ─┤
 └────────────────────────────────────────────┘
]],
  },
  {
    name = "venn example 4",
    docs = { type = "venn", example = 4 },
    source = [[
venn
  set A["Alpha"]:20
  set B["Beta"]:12
  union A,B["AB"]:3
]],
    drawing = [[
 ┌ Alpha (20) ───────────┐
 ├ Beta (12) ────────────┤
 ├ Alpha ∩ Beta: AB (3) ─┤
 └───────────────────────┘
]],
  },
  {
    name = "venn example 5",
    docs = { type = "venn", example = 5 },
    source = [[
venn
  set A["Frontend"]
    text A1["React"]
    text A2["Design Systems"]
  set B["Backend"]
    text B1["API"]
  union A,B["Shared"]
    text AB1["OpenAPI"]
]],
    drawing = [[
 ┌ Frontend ───────────────────┐
 │ React, Design Systems       │
 ├ Backend ────────────────────┤
 │ API                         │
 ├ Frontend ∩ Backend: Shared ─┤
 │ OpenAPI                     │
 └─────────────────────────────┘
]],
  },
  {
    name = "venn example 6",
    docs = { type = "venn", example = 6 },
    source = [[
venn
  set A["Alpha"]:20
    text A1["React"]
    text A2["Design Systems"]
  set B["Beta"]:12
  union A,B["AB"]:3
  style A fill:#ff6b6b
  style A,B color:#333
  style A1 color:red
]],
    drawing = [[
 ┌ Alpha (20) ───────────┐
 │ React, Design Systems │
 ├ Beta (12) ────────────┤
 ├ Alpha ∩ Beta: AB (3) ─┤
 └───────────────────────┘
]],
  },
  {
    name = "venn at a width of 40",
    width = 40,
    source = [[
venn
  title Skills of a product team that has a long name
  set F["Frontend"]
    text F1["React"]
    text F2["Design Systems"]
    text F3["Accessibility"]
  set B["Backend"]:12
    text B1["API"]
  set D["Data"]
  union F,B["Shared"]:3
    text FB1["OpenAPI"]
  union F,B,D["Everything together"]
]],
    drawing = [[
 Skills of a product team that has a
 long name
 ┌ Frontend ───────────────────────┐
 │ React, Design Systems,          │
 │ Accessibility                   │
 ├ Backend (12) ───────────────────┤
 │ API                             │
 ├ Data ───────────────────────────┤
 ├ Frontend ∩ Backend: Shared (3) ─┤
 │ OpenAPI                         │
 ├ Frontend ∩ Backend ∩ Data: ─────┤
 │ Everything together             │
 └─────────────────────────────────┘
]],
  },
  {
    name = "sankey example 1",
    docs = { type = "sankey", example = 1 },
    source = [[
---
config:
  sankey:
    showValues: false
---
sankey

Agricultural 'waste',Bio-conversion,124.729
Bio-conversion,Liquid,0.597
Bio-conversion,Losses,26.862
Bio-conversion,Solid,280.322
Bio-conversion,Gas,81.144
Biofuel imports,Liquid,35
Biomass imports,Solid,35
Coal imports,Coal,11.606
Coal reserves,Coal,63.965
Coal,Solid,75.571
District heating,Industry,10.639
District heating,Heating and cooling - commercial,22.505
District heating,Heating and cooling - homes,46.184
Electricity grid,Over generation / exports,104.453
Electricity grid,Heating and cooling - homes,113.726
Electricity grid,H2 conversion,27.14
Electricity grid,Industry,342.165
Electricity grid,Road transport,37.797
Electricity grid,Agriculture,4.412
Electricity grid,Heating and cooling - commercial,40.858
Electricity grid,Losses,56.691
Electricity grid,Rail transport,7.863
Electricity grid,Lighting & appliances - commercial,90.008
Electricity grid,Lighting & appliances - homes,93.494
Gas imports,Ngas,40.719
Gas reserves,Ngas,82.233
Gas,Heating and cooling - commercial,0.129
Gas,Losses,1.401
Gas,Thermal generation,151.891
Gas,Agriculture,2.096
Gas,Industry,48.58
Geothermal,Electricity grid,7.013
H2 conversion,H2,20.897
H2 conversion,Losses,6.242
H2,Road transport,20.897
Hydro,Electricity grid,6.995
Liquid,Industry,121.066
Liquid,International shipping,128.69
Liquid,Road transport,135.835
Liquid,Domestic aviation,14.458
Liquid,International aviation,206.267
Liquid,Agriculture,3.64
Liquid,National navigation,33.218
Liquid,Rail transport,4.413
Marine algae,Bio-conversion,4.375
Ngas,Gas,122.952
Nuclear,Thermal generation,839.978
Oil imports,Oil,504.287
Oil reserves,Oil,107.703
Oil,Liquid,611.99
Other waste,Solid,56.587
Other waste,Bio-conversion,77.81
Pumped heat,Heating and cooling - homes,193.026
Pumped heat,Heating and cooling - commercial,70.672
Solar PV,Electricity grid,59.901
Solar Thermal,Heating and cooling - homes,19.263
Solar,Solar Thermal,19.263
Solar,Solar PV,59.901
Solid,Agriculture,0.882
Solid,Thermal generation,400.12
Solid,Industry,46.477
Thermal generation,Electricity grid,525.531
Thermal generation,Losses,787.129
Thermal generation,District heating,79.329
Tidal,Electricity grid,9.452
UK land based bioenergy,Bio-conversion,182.01
Wave,Electricity grid,19.013
Wind,Electricity grid,289.366
]],
    drawing = [[
 Agricultural 'waste'    ──► Bio-conversion             ██▍              124.729
 Bio-conversion          ──► Liquid                     ▏                  0.597
                         ──► Losses                     ▌                 26.862
                         ──► Solid                      █████▍           280.322
                         ──► Gas                        █▌                81.144
 Biofuel imports         ──► Liquid                     ▋                 35.000
 Biomass imports         ──► Solid                      ▋                 35.000
 Coal imports            ──► Coal                       ▎                 11.606
 Coal reserves           ──► Coal                       █▎                63.965
 Coal                    ──► Solid                      █▌                75.571
 District heating        ──► Industry                   ▎                 10.639
                         ──► Heating and cooling - co…  ▍                 22.505
                         ──► Heating and cooling - ho…  ▉                 46.184
 Electricity grid        ──► Over generation / exports  ██               104.453
                         ──► Heating and cooling - ho…  ██▏              113.726
                         ──► H2 conversion              ▌                 27.140
                         ──► Industry                   ██████▌          342.165
                         ──► Road transport             ▊                 37.797
                         ──► Agriculture                ▏                  4.412
                         ──► Heating and cooling - co…  ▊                 40.858
                         ──► Losses                     █▏                56.691
                         ──► Rail transport             ▏                  7.863
                         ──► Lighting & appliances -…   █▊                90.008
                         ──► Lighting & appliances -…   █▊                93.494
 Gas imports             ──► Ngas                       ▊                 40.719
 Gas reserves            ──► Ngas                       █▋                82.233
 Gas                     ──► Heating and cooling - co…  ▏                  0.129
                         ──► Losses                     ▏                  1.401
                         ──► Thermal generation         ██▉              151.891
                         ──► Agriculture                ▏                  2.096
                         ──► Industry                   ▉                 48.580
 Geothermal              ──► Electricity grid           ▏                  7.013
 H2 conversion           ──► H2                         ▍                 20.897
                         ──► Losses                     ▏                  6.242
 H2                      ──► Road transport             ▍                 20.897
 Hydro                   ──► Electricity grid           ▏                  6.995
 Liquid                  ──► Industry                   ██▎              121.066
                         ──► International shipping     ██▌              128.690
                         ──► Road transport             ██▋              135.835
                         ──► Domestic aviation          ▎                 14.458
                         ──► International aviation     ███▉             206.267
                         ──► Agriculture                ▏                  3.640
                         ──► National navigation        ▋                 33.218
                         ──► Rail transport             ▏                  4.413
 Marine algae            ──► Bio-conversion             ▏                  4.375
 Ngas                    ──► Gas                        ██▍              122.952
 Nuclear                 ──► Thermal generation         ████████████████ 839.978
 Oil imports             ──► Oil                        █████████▋       504.287
 Oil reserves            ──► Oil                        ██               107.703
 Oil                     ──► Liquid                     ███████████▋     611.990
 Other waste             ──► Solid                      █▏                56.587
                         ──► Bio-conversion             █▌                77.810
 Pumped heat             ──► Heating and cooling - ho…  ███▋             193.026
                         ──► Heating and cooling - co…  █▍                70.672
 Solar PV                ──► Electricity grid           █▏                59.901
 Solar Thermal           ──► Heating and cooling - ho…  ▍                 19.263
 Solar                   ──► Solar Thermal              ▍                 19.263
                         ──► Solar PV                   █▏                59.901
 Solid                   ──► Agriculture                ▏                  0.882
                         ──► Thermal generation         ███████▋         400.120
                         ──► Industry                   ▉                 46.477
 Thermal generation      ──► Electricity grid           ██████████       525.531
                         ──► Losses                     ███████████████  787.129
                         ──► District heating           █▌                79.329
 Tidal                   ──► Electricity grid           ▏                  9.452
 UK land based bioenergy ──► Bio-conversion             ███▌             182.010
 Wave                    ──► Electricity grid           ▍                 19.013
 Wind                    ──► Electricity grid           █████▌           289.366
 ───────────────────────────────────────────────────────────────────────────────
 Totals                                    in       out
 Agricultural 'waste'                   0.000   124.729
 Bio-conversion                       388.924   388.925
 Liquid                               647.587   647.587
 Losses                               878.325     0.000
 Solid                                447.480   447.479
 Gas                                  204.096   204.097
 Biofuel imports                        0.000    35.000
 Biomass imports                        0.000    35.000
 Coal imports                           0.000    11.606
 Coal                                  75.571    75.571
 Coal reserves                          0.000    63.965
 District heating                      79.329    79.328
 Industry                             568.927     0.000
 Heating and cooling - commercial     134.164     0.000
 Heating and cooling - homes          372.199     0.000
 Electricity grid                     917.271   918.607
 Over generation / exports            104.453     0.000
 H2 conversion                         27.140    27.139
 Road transport                       194.529     0.000
 Agriculture                           11.030     0.000
 Rail transport                        12.276     0.000
 Lighting & appliances - commercial    90.008     0.000
 Lighting & appliances - homes         93.494     0.000
 Gas imports                            0.000    40.719
 Ngas                                 122.952   122.952
 Gas reserves                           0.000    82.233
 Thermal generation                  1391.989  1391.989
 Geothermal                             0.000     7.013
 H2                                    20.897    20.897
 Hydro                                  0.000     6.995
 International shipping               128.690     0.000
 Domestic aviation                     14.458     0.000
 International aviation               206.267     0.000
 National navigation                   33.218     0.000
 Marine algae                           0.000     4.375
 Nuclear                                0.000   839.978
 Oil imports                            0.000   504.287
 Oil                                  611.990   611.990
 Oil reserves                           0.000   107.703
 Other waste                            0.000   134.397
 Pumped heat                            0.000   263.698
 Solar PV                              59.901    59.901
 Solar Thermal                         19.263    19.263
 Solar                                  0.000    79.164
 Tidal                                  0.000     9.452
 UK land based bioenergy                0.000   182.010
 Wave                                   0.000    19.013
 Wind                                   0.000   289.366
]],
  },
  {
    name = "sankey example 2",
    docs = { type = "sankey", example = 2 },
    source = [[
sankey

%% source,target,value
Electricity grid,Over generation / exports,104.453
Electricity grid,Heating and cooling - homes,113.726
Electricity grid,H2 conversion,27.14
]],
    drawing = [[
 Electricity grid ──► Over generation / exports    ███████████████████▎  104.453
                  ──► Heating and cooling - homes  █████████████████████ 113.726
                  ──► H2 conversion                █████                  27.140
 ───────────────────────────────────────────────────────────────────────────────
 Totals                            in      out
 Electricity grid               0.000  245.319
 Over generation / exports    104.453    0.000
 Heating and cooling - homes  113.726    0.000
 H2 conversion                 27.140    0.000
]],
  },
  {
    name = "sankey example 3",
    docs = { type = "sankey", example = 3 },
    source = [[
sankey

Bio-conversion,Losses,26.862

Bio-conversion,Solid,280.322

Bio-conversion,Gas,81.144
]],
    drawing = [[
 Bio-conversion ──► Losses  ████▎                                         26.862
                ──► Solid   ████████████████████████████████████████████ 280.322
                ──► Gas     ████████████▊                                 81.144
 ───────────────────────────────────────────────────────────────────────────────
 Totals               in      out
 Bio-conversion    0.000  388.328
 Losses           26.862    0.000
 Solid           280.322    0.000
 Gas              81.144    0.000
]],
  },
  {
    name = "sankey example 4",
    docs = { type = "sankey", example = 4 },
    source = [[
sankey

Pumped heat,"Heating and cooling, homes",193.026
Pumped heat,"Heating and cooling, commercial",70.672
]],
    drawing = [[
 Pumped heat ──► Heating and cooling, homes       ██████████████████████ 193.026
             ──► Heating and cooling, commercial  ████████                70.672
 ───────────────────────────────────────────────────────────────────────────────
 Totals                                in      out
 Pumped heat                        0.000  263.698
 Heating and cooling, homes       193.026    0.000
 Heating and cooling, commercial   70.672    0.000
]],
  },
  {
    name = "sankey example 5",
    docs = { type = "sankey", example = 5 },
    source = [[
sankey

Pumped heat,"Heating and cooling, ""homes""",193.026
Pumped heat,"Heating and cooling, ""commercial""",70.672
]],
    drawing = [[
 Pumped heat ──► Heating and cooling, "homes"       ████████████████████ 193.026
             ──► Heating and cooling, "commercial"  ███████▍              70.672
 ───────────────────────────────────────────────────────────────────────────────
 Totals                                  in      out
 Pumped heat                          0.000  263.698
 Heating and cooling, "homes"       193.026    0.000
 Heating and cooling, "commercial"   70.672    0.000
]],
  },
  {
    name = "sankey example 6",
    docs = { type = "sankey", example = 6 },
    source = [[
---
config:
  sankey:
    showValues: false
    labelStyle: outlined
---
sankey

Electricity grid,Heating and cooling - homes,113.726
Electricity grid,Industry,342.165
Electricity grid,Losses,56.691
]],
    drawing = [[
 Electricity grid ──► Heating and cooling - homes  ███████               113.726
                  ──► Industry                     █████████████████████ 342.165
                  ──► Losses                       ███▌                   56.691
 ───────────────────────────────────────────────────────────────────────────────
 Totals                            in      out
 Electricity grid               0.000  512.582
 Heating and cooling - homes  113.726    0.000
 Industry                     342.165    0.000
 Losses                        56.691    0.000
]],
  },
  {
    name = "sankey example 7",
    docs = { type = "sankey", example = 7 },
    source = [[
---
config:
  sankey:
    showValues: false
    nodeWidth: 15
    nodePadding: 20
---
sankey

Electricity grid,Heating and cooling - homes,113.726
Electricity grid,Industry,342.165
Electricity grid,Losses,56.691
]],
    drawing = [[
 Electricity grid ──► Heating and cooling - homes  ███████               113.726
                  ──► Industry                     █████████████████████ 342.165
                  ──► Losses                       ███▌                   56.691
 ───────────────────────────────────────────────────────────────────────────────
 Totals                            in      out
 Electricity grid               0.000  512.582
 Heating and cooling - homes  113.726    0.000
 Industry                     342.165    0.000
 Losses                        56.691    0.000
]],
  },
  {
    name = "sankey example 8",
    docs = { type = "sankey", example = 8 },
    source = [[
---
config:
  sankey:
    showValues: false
    nodeColors:
      Electricity grid: "#4e79a7"
      Industry: "#e15759"
      Losses: "#bab0ab"
---
sankey

Electricity grid,Heating and cooling - homes,113.726
Electricity grid,Industry,342.165
Electricity grid,Losses,56.691
]],
    drawing = [[
 Electricity grid ──► Heating and cooling - homes  ███████               113.726
                  ──► Industry                     █████████████████████ 342.165
                  ──► Losses                       ███▌                   56.691
 ───────────────────────────────────────────────────────────────────────────────
 Totals                            in      out
 Electricity grid               0.000  512.582
 Heating and cooling - homes  113.726    0.000
 Industry                     342.165    0.000
 Losses                        56.691    0.000
]],
  },
  {
    name = "a sankey diagram with wide characters and names that are cut",
    width = 40,
    source = [[
sankey-beta
%% exports of tea, in tonnes
京都,"東京, 大阪",40.5
京都,"The ""Tea"" House",12.25
Shizuoka,"東京, 大阪",96
Shizuoka,Lost on the way there,0
]],
    drawing = [[
 京都     ──► 東京, 大阪    ██▌    40.50
          ──► The "Tea" H…  ▊      12.25
 Shizuoka ──► 東京, 大阪    ██████ 96.00
          ──► Lost on the…          0.00
 ───────────────────────────────────────
 Totals                     in    out
 京都                     0.00  52.75
 東京, 大阪             136.50   0.00
 The "Tea" House         12.25   0.00
 Shizuoka                 0.00  96.00
 Lost on the way there    0.00   0.00
]],
  },
}

-- Each text above ends with a line break, so that its closing bracket has a line of its own.
for _, sample in ipairs(samples) do
  sample.source = sample.source:gsub("\n$", "")
  sample.drawing = sample.drawing:gsub("\n$", "")
end

return samples
