# Contributing

## Development

See the Development section of the [README](README.md): `mise run fmt`, `mise run lint` and `mise run test`.

## Releasing

A tag is a release, and the tag is the only version: no file in the repository holds one (the rockspec is generated).
`.github/workflows/release.yml` runs on a pushed `v*` tag.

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
