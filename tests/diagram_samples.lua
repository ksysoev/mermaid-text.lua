-- Diagrams with their expected drawings, in plain Lua: read by tests/test_diagrams.lua, which draws them in
-- Neovim, and by tests/diagrams_portable.lua, which draws them on any Lua. One set of expectations for both.
--
-- The drawings are made with the default measure (lua/mermaid_text/measure.lua), and are the same with
-- Neovim's. A text the two measure differently does not belong here: see tests/measure_samples.lua.
--
-- The examples are those of Mermaid's documentation (https://mermaid.js.org/syntax/flowchart.html,
-- https://mermaid.js.org/syntax/sequenceDiagram.html, https://mermaid.js.org/syntax/requirementDiagram.html,
-- https://mermaid.js.org/syntax/entityRelationshipDiagram.html, https://mermaid.js.org/syntax/swimlanes.html and
-- https://mermaid.js.org/syntax/architecture.html, MIT) that use only syntax this package draws. They
-- are copied as they are on the page, numbered in the page's order, without the indentation of the page's
-- code block. The other diagrams are our own.

---@class mermaid_text.test.DiagramSample
---@field name string
---@field docs? { type: string, example: integer } the example of a documentation page it is, for tests/test_docs.lua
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
    name = "flowchart example 88",
    docs = { type = "flowchart", example = 88 },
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
    name = "flowchart example 89",
    docs = { type = "flowchart", example = 89 },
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
    name = "flowchart example 90",
    docs = { type = "flowchart", example = 90 },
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
    name = "flowchart example 91",
    docs = { type = "flowchart", example = 91 },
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
    name = "flowchart example 92",
    docs = { type = "flowchart", example = 92 },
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
    name = "flowchart example 93",
    docs = { type = "flowchart", example = 93 },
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
    name = "flowchart example 94",
    docs = { type = "flowchart", example = 94 },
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
    name = "flowchart example 96",
    docs = { type = "flowchart", example = 96 },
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
    name = "flowchart example 97",
    docs = { type = "flowchart", example = 97 },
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
    name = "flowchart example 98",
    docs = { type = "flowchart", example = 98 },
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
    name = "flowchart example 106",
    docs = { type = "flowchart", example = 106 },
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
    name = "flowchart example 107",
    docs = { type = "flowchart", example = 107 },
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
    name = "flowchart example 112",
    docs = { type = "flowchart", example = 112 },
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
    name = "flowchart example 117",
    docs = { type = "flowchart", example = 117 },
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
    name = "flowchart example 118",
    docs = { type = "flowchart", example = 118 },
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
    name = "flowchart example 119",
    docs = { type = "flowchart", example = 119 },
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
    name = "flowchart example 87",
    docs = { type = "flowchart", example = 87 },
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
    name = "flowchart example 123",
    docs = { type = "flowchart", example = 123 },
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
}

-- Each text above ends with a line break, so that its closing bracket has a line of its own.
for _, sample in ipairs(samples) do
  sample.source = sample.source:gsub("\n$", "")
  sample.drawing = sample.drawing:gsub("\n$", "")
end

return samples
