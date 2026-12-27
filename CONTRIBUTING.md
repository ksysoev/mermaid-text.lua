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
An example that uses `vim` runs in Neovim only.

### Documentation

`docs/support.md` lists every diagram type of Mermaid. A change that adds a type updates its row:
`tests/test_support.lua` fails when the rows marked as drawn are not the types of `lua/mermaid_text/init.lua`. A change
that a user of the package can notice adds a line to `CHANGELOG.md`.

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
