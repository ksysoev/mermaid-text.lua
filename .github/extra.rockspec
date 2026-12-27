-- The description of every mermaid-text.lua rockspec. The release workflow (.github/workflows/release.yml) passes
-- this file to luarocks-tag-release as its `template`, and Lux merges it over the rockspec the action
-- generates. Lux takes `description` as a whole: this table replaces the generated one, so summary, license
-- and homepage are here too. Keep the summary equal to the GitHub repository's description and the homepage
-- to its website. Never set `version` or `source` here: the action generates them.
--
-- luarocks.org fills a module's page from the first rockspec uploaded only. A later change to the text below
-- reaches https://luarocks.org/modules/ksysoev/mermaid-text.lua by hand: paste `detailed` (and the labels) into the
-- module's Edit form there. This file is the source of truth for both.
--
-- `detailed` is plain text: luarocks.org renders blank lines as paragraphs and does not parse Markdown.
--
-- Lux ignores a `description` it cannot read (a bad URL, a wrong type) and keeps the generated one, without
-- failing: after a change here, read the rockspec the Rock (test mode) job prints (step "Generate rockspec"),
-- not only its status.

-- Lux's default is 3.1, which LuaRocks before 3.12 refuses ("unknown rockspec format").
rockspec_format = "3.0"

description = {
  summary = "Draw Mermaid diagrams as text, in pure Lua: the source of a diagram in, lines of box-drawing characters out.",
  detailed = [[
mermaid-text.lua draws Mermaid diagrams as text: the source of a diagram goes in, and lines of box-drawing characters come out. No browser, no Node.js, no external program.

Features:
- Flowcharts, sequence, ZenUML, state, class, entity relationship, requirement, swimlane, agentflow, C4, use case, architecture, block, treeView, Ishikawa (fishbone), packet and cynefin diagrams, mindmaps, kanban boards, git graphs, timelines, user journeys, JSON and YAML documents, event models, railroad diagrams, pie charts, gantt charts, quadrant charts, XY charts, radar charts, treemaps, Wardley maps, Venn diagrams and sankey diagrams.
- Rows as plain strings, and as runs marked node, text or edge for the host to color.

Requirements: Lua 5.1, LuaJIT or Lua 5.4. No dependencies.

Install: luarocks install mermaid-text.lua

Documentation and source: https://github.com/ksysoev/mermaid-text.lua
Issues: https://github.com/ksysoev/mermaid-text.lua/issues]],
  license = "MIT",
  homepage = "https://ksysoev.github.io/mermaid-text.lua/",
  issues_url = "https://github.com/ksysoev/mermaid-text.lua/issues",
  maintainer = "Kirill Sysoev <k.sysoev@me.com>",
  labels = { "mermaid", "diagram" },
}
