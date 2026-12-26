---
title: CI
tags:
  - injecta-swift
  - guide
---

# CI

The GitHub Actions workflows are generated from CUE, the same way as in
[pyrlyn/cox](https://github.com/pyrlyn/cox) (`ci/ci.cue`, `scripts/ci_gen.py`, `mise run ci:gen` / `mise run ci:check`).

| File | Role |
| --- | --- |
| `ci/ci.cue` | Source of truth for every workflow (`workflows.<name>`) |
| `scripts/ci_gen.py` | Writes `.github/workflows/<name>.yml` from `workflows.<name>` (standard library only) |
| `scripts/test_ci_gen.py` | Unit tests of the generator (no network, no `cue`) |
| `mise.toml` | Pins CUE 0.18.0 and defines the `ci:*` tasks |
| `.github/workflows/ci.yml` | Generated: `CI` (ci-config, then Linux Swift 6.4, then macOS Xcode 27) |
| `.github/workflows/ci-command.yml` | Generated: `CI command` (runs `CI` when someone comments `/ci`) |
| `.github/workflows/compatibility.yml` | Generated: `Older Swift compatibility` (manual, Swift 6.2.4 and 6.3.3) |

## How it works

- Each key of `workflows` in `ci/ci.cue` becomes `.github/workflows/<key>.yml`. The generator
  puts a `# Generated from ci/*.cue ...` header on top.
- `CI` runs on pushes to `main` and once for a pull request: when it is opened, reopened or marked
  ready for review. Drafts and later pushes start nothing.
- The jobs run in order, and a failed job stops the rest: `ci-config`, then `Linux (Swift 6.4)` in
  the `swift:6.4.4-noble` container, then `macOS (Xcode 27)` on the `xcode-27` runner. The last two
  each run `swift build` and `swift test`.
- Comment `/ci`, `run ci` or `запусти ci` on a pull request to run `CI` for its last commit. This
  needs write access. GitHub does not count such a run on the pull request, so the `manual-result`
  job copies its result to the commit as a status.
- The new `ci-config` job installs the CUE pinned in `mise.toml` with `jdx/mise-action`, runs
  `mise run ci:check` and the generator tests. It fails when a committed workflow differs from what
  the CUE produces, when a generated workflow is missing, or when a workflow exists that is not
  defined in CUE. A hand edit of the YAML therefore cannot pass unnoticed.
- `Older Swift compatibility` stays manual (`workflow_dispatch`).

## Regenerate

```sh
mise install          # once: installs the pinned cue
# edit ci/ci.cue
mise run ci:gen       # rewrite .github/workflows/*.yml
mise run ci:check     # verify; exits 1 on drift
git add ci .github/workflows
```

Commit the CUE sources and the regenerated YAML together.

## Enable or disable a job

- Disable a job: in `ci/ci.cue`, remove the job from `jobs` (or comment it out), then run
  `mise run ci:gen`. To keep the definition for later, move it to a hidden field such as
  `_disabled: { ... }`; hidden fields are not exported.
- Enable it again: put the job back under `jobs` and regenerate.
- Remove a whole workflow: delete its `workflows.<name>` entry and regenerate. `ci:gen` deletes a
  stale file only if it carries the generated header; `ci:check` reports any other leftover file.
- Run the manual compatibility workflow: Actions, "Older Swift compatibility", "Run workflow", or
  `gh workflow run compatibility.yml --ref <branch>`.

## Test

```sh
mise run ci:check       # generated YAML matches ci/*.cue
mise run ci:test-gen    # generator unit tests
mise exec -- cue vet -c ./ci   # CUE syntax and constraints
```

On a pull request, the `ci-config` job runs the first two. To see the drift check fail, edit a
generated YAML file by hand and run `mise run ci:check`; it prints the diff and exits 1.

## Limitations

- `cue` must be on `PATH` (through mise). `ci_gen.py` shells out to `cue export`.
- The drift check compares text, so a formatting-only change of the YAML also counts as drift.
  Always regenerate instead of editing the YAML.
- The build jobs still use `actions/checkout@v4`, as before the migration. Only the `ci-config`
  job pins its actions by commit.
- No job sets `timeout-minutes`; the GitHub default applies, as before.
- The CUE file has no schema constraints beyond CUE itself; mistakes in field names surface as a
  failing workflow run or in actionlint if you run it locally.
