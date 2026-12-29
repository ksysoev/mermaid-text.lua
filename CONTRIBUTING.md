# Contributing

## Development

See the Development section of the [README](README.md) for the setup and the tasks: `mise run fmt`, `mise run lint`,
`mise run test` and `mise run test-portable`.

`lua/` is plain Lua that runs the same on Lua 5.1, LuaJIT and Lua 5.4: `mise run lint` fails when a module there uses
the `vim` global. The specs and the scripts run in Neovim and may use it.

### Tests

There are two ways to run tests, and CI runs both, on Linux and macOS:

- **In Neovim**: `mise run test` runs every spec, `tests/test_*.lua`, with
  [mini.test](https://github.com/nvim-mini/mini.test) in headless Neovim; `mise run test tests/test_layout.lua` runs
  one. It takes the `nvim` on `PATH`, or the one `$MERMAID_TEXT_NVIM_BIN` names.
- **On a plain Lua**: `mise run test-portable` runs `tests/measure_portable.lua`, `tests/diagrams_portable.lua` and
  `tests/readme_portable.lua` on each target Lua, with no Neovim and no test framework. `mise run test-portable:lua5.1`,
  `test-portable:luajit` and `test-portable:lua5.4` run them on one. mise installs an interpreter on its first run, and
  builds Lua 5.1 and 5.4 from source, which needs a C compiler and `make`, and on Linux the headers of readline
  (`libreadline-dev` on Debian and Ubuntu). With a Lua of your own: `lua tests/diagrams_portable.lua`, from the
  repository root.

Both draw the diagrams of `tests/diagram_samples.lua` and compare them with the drawings there. To add a diagram, add
its source with an empty `drawing`, run a portable test, check the drawing it prints (its lines after `+ `) and paste
it in. A text that the default measure and Neovim measure differently does not belong there, but in
`tests/measure_samples.lua`.

Both also run the README's Lua examples as written, and compare what each prints with the `text` block that follows it.
An example that uses `vim` runs in Neovim only. A block that is a table, such as a plugin spec, does not run:
the specs only check that it is valid Lua.

### Documentation

`docs/support.md` lists every diagram type of Mermaid. A change that adds a type updates its row:
`tests/test_support.lua` fails when the rows marked as drawn are not the types of `lua/mermaid_text/init.lua`. A change
that a user of the package can notice adds a line to `CHANGELOG.md`.

## Adding a diagram type

A diagram type is a module `lua/mermaid_text/types/<name>.lua`, listed in `M.TYPES` of `lua/mermaid_text/init.lua`. It
returns a table (`mermaid_text.Type`):

| Field | What |
| --- | --- |
| `name` | The type's name, also its key in `opts.limits` |
| `keywords` | The words its diagrams start with. Leave out the `-beta` form of a keyword: it is read for every type |
| `limits` | Its size limits by name, with their defaults |
| `draw(source, measure, limits, width)` | Returns a canvas (`lua/mermaid_text/canvas.lua`), or nil and an error |

`types/flowchart.lua` is the example to copy. The parser and the layout are modules of their own, in
`lua/mermaid_text/`. A type whose diagrams are nodes and edges fills the model of `graph.lua` and returns
`draw(graph, measure, limits, source.title)` of `graph_limits.lua`, which checks its size, lays it out with `layout.lua`
and puts the title.

**The source** is read before `draw` gets it (`lua/mermaid_text/source.lua`). `source.lines` has every line of the
diagram, the one with the keyword included, and an index in it is the line number of an error. Front matter,
`%%{...}%%` directives, `%%` comments, `accTitle` and `accDescr` are blank there: a parser has no code for them.
A statement around a directive of several lines is one line, the last of them.
The types that `source.lua` lists as skipping comments and directives themselves are the exception, such as JSON, YAML
and ZenUML diagrams. Such a parser takes the end of a directive from `Text.after_comment()` or `Text.after_directive()`
(`lua/mermaid_text/text.lua`), and does not look for `}%%` itself.
A type whose texts may go on over several lines leaves the lines of `source.left_out` out of them, by their numbers: they
are blank in `source.lines`, but were none in the text.
`source.title` is the title of the front matter, or nil. `graph_limits.draw()` puts it for a type that draws a graph.
Any other type that shows it calls `canvas:title(source.title)` last, which puts it above the drawing. A title of
several lines, such as one that `Text.wrap()` gave, goes to it as a list in one call, never line by line: each call
moves all that is drawn. The title counts in a limit on rows or columns.

**The width**, `opts.width`, is for the scaled types only: those whose drawing has no size of its own, such as columns that
share a width, a table or lists of long texts. Such a drawing is fitted to it and is never wider, its title included, and
its texts wrap with `Text.wrap()`.
When the width is too small, the error is `errors.too_large()` with the width that is needed. The README lists these types
under [Width](README.md#width). Any other type leaves the argument out.

**The parser** starts with the keyword's line, and compares the word with `Source.is_keyword()`, so that the `-beta`
form passes. When the type's grammar in Mermaid has `\s` between words, the parser takes its white space from
`lua/mermaid_text/blanks.lua`, which has every character of it, and the keyword goes into `BLANK_WORDS` of the source's
reader. It returns errors, made by `lua/mermaid_text/errors.lua`, and never throws one:

- `errors.not_supported(what, lnum)` for syntax that Mermaid draws and this package does not;
- `errors.cannot_parse(text, measure, lnum)` for text it does not know, quoted in the message;
- `errors.too_large(message)` for a diagram over one of the `limits`;
- `errors.at_line(errors.syntax(message), lnum)` for any other mistake.

Styling (`classDef`, `style`, `click`, ...) is read and ignored, without an error.

**The specs:**

- `tests/test_<name>.lua` has the specs of the parser and the layout, and `tests/test_errors.lua` gets a line for each
  kind of error.
- Every example of the type's page in Mermaid's documentation is drawn, or is expected to be `unsupported` for a reason.
  `tests/test_docs.lua` checks both for each type in `M.TYPES`. Number the page's examples in their order, from 1.
  - One that is drawn goes into `tests/diagram_samples.lua` with its drawing (see [Tests](#tests)) and
    `docs = { type = "<name>", example = <number> }`. One that repeats another may be left out.
  - Any other goes into the list that `tests/docs/<name>.lua` returns, as `{ "<number>", { <its lines> }, "<message>" }`,
    where the message is the whole one of the error. The file must exist, also when the list is empty. `<number>` may
    also be a range or a list, as in `23-71` and `5, 106`.
  - With the page's number of examples in `TOTALS` of `tests/test_docs.lua`, the spec also fails when an example is in
    neither place, or is there twice. None may be left out then.

**The documentation:** the type's row in `docs/support.md`, its limits in the README, its modules in `docs/design.md`,
and a line in `CHANGELOG.md` (see [Documentation](#documentation)).

## Releasing

A tag is a release, and the tag is the only version: no file but `CHANGELOG.md` holds one (the rockspec is generated).
`.github/workflows/release.yml` runs on a pushed `v*` tag.

- **Before a release**, check that `CHANGELOG.md` on `main` has a section for the version.
- **Cut a release**: tag a commit of `main` whose CI ran, and push the tag. CI runs on the last commit of each push to
  `main` only, so tag one of those.

  ```sh
  git tag vX.Y.Z <commit>
  git push origin vX.Y.Z
  ```

  This publishes the rock `mermaid-text.lua X.Y.Z` to luarocks.org, with
  [luarocks-tag-release](https://github.com/lumen-oss/luarocks-tag-release): `lua/` as its modules. Then it creates a
  GitHub Release with generated notes.
- **Cut a pre-release**: a tag `vX.Y.Z-<pre>`, such as `v1.2.0-rc.1`, makes a GitHub pre-release only, no rock.
- **The gate** is the job Check, which runs `scripts/release.sh` (tested by `tests/test_release.lua`). Nothing is
  published unless the tag is one of the two forms above (SemVer), its commit is on `main`, and CI succeeded for that
  commit on `main`. While that CI is running, the gate waits, an hour at most. It catches mistakes, not abuse: a tag
  runs the workflow and the script of its own commit, and tags are not protected. To run a check by hand:

  ```sh
  export GH_REPO=ksysoev/mermaid-text.lua
  sh scripts/release.sh classify vX.Y.Z
  sh scripts/release.sh on-main <commit>
  sh scripts/release.sh ci <full commit SHA>
  ```

- **Re-run a failed release** from the run's page ("Re-run failed jobs") or with `gh run rerun <run-id> --failed`. It
  is safe at any point: a version luarocks.org has and a GitHub Release that exists are skipped. When the gate stopped
  because CI failed for a reason other than the commit, re-run CI first.
- **A published rock cannot be replaced.** Fix a mistake with the next patch version. Don't move the tag.
- **The secret** `LUX_API_KEY`, a luarocks.org API key of the rock's owner, is in the GitHub environment `luarocks`,
  which allows only `v*` tags. Only the job LuaRocks, which uploads the rock, uses that environment.
  The workflow's actions are pinned by commit, but luarocks-tag-release itself calls two actions by version tag
  (`luarocks/gh-actions-lua`, `lumen-oss/gh-actions-lux`): if one of them is compromised, replace the key.
- **The rock's description** is `.github/extra.rockspec`. luarocks.org fills the module's page from the first upload
  only: a later change reaches https://luarocks.org/modules/ksysoev/mermaid-text.lua by hand, pasted into the
  module's Edit form. The first upload fills the page itself.
- **Pull requests** that change the workflow, the script, the description or `lua/` run the job Rock (test mode): it
  builds the rock as version 0.0.0 and installs it locally, with no upload and no secret. Its step "Generate rockspec"
  prints the rockspec. Lux drops a description it cannot read without failing, so read it there after a change.

Dependabot (`.github/dependabot.yml`) proposes updates of the workflows' actions weekly, in one pull request, a week
after a version is released.
