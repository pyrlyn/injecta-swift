---
title: Build and test
tags:
  - injecta-swift
  - guide
---

# Build and test

How to build, test and measure the package, and what CI runs. The pinned tools are listed in
[toolchain.md](../toolchain.md).

## Toolchain

| Tool | Version | Source of the pin |
| --- | --- | --- |
| Swift tools version | 6.2 | `Package.swift` |
| Swift, macOS | Xcode 27 / Swift 6.4 | `toolchain.md`, the `xcode-27` CI runner |
| Swift, Linux | `swift:6.4.4-noble` container | `ci/ci.cue` |
| swift-syntax | from 604.0.0 | `Package.swift` |
| CUE | 0.18.0 | `mise.toml` |
| CocoaPods | 1.17.0 | `toolchain.md` |

`mise install` installs CUE only. The Swift toolchain comes from Xcode on macOS or from the Swift
container image on Linux.

## Build and test

```sh
swift build
swift test
```

`swift test` runs every test target, including the macro expansion tests and the docs-freshness
test. The test targets are listed in [[Modules#Tests]].

[AGENTS.md](../AGENTS.md) requires `swift build` and `swift test` before work is called done, and
a benchmark run for changes to the generated getters or to `Once`.

## Generated documentation

`llms.txt` and `llms-full.txt` are generated from `GUIDE.md` and `AGENTS.md` by
[Tests/InjectaTests/DocsTests.swift](../Tests/InjectaTests/DocsTests.swift). The same test fails
when the committed files are stale.

```sh
INJECTA_BLESS=1 swift test --filter DocsTests
```

> [!warning]
> Run this after every change to `GUIDE.md` or `AGENTS.md`. `llms-full.txt` embeds both files
> whole, and `llms.txt` lists the `##` headings of `GUIDE.md`. For the same reason `GUIDE.md`
> carries no frontmatter.

## CocoaPods

After a change to `InjectaSwift.podspec`, `Package.swift` or `CocoaPods/`:

```sh
pod lib lint InjectaSwift.podspec
```

The podspec repeats the platforms of `Package.swift`, and its version must equal the git tag;
change them together.

## Benchmarks

```sh
cd Benchmarks && ./measure.sh
```

`measure.sh` runs `di-bench`, then builds each `size-*` executable as a clean release build in
its own scratch directory, and writes `Benchmarks/results/<date>.md`. It uses `sysctl` and
`stat -f`, so it runs on macOS only. The README gives the duration as about 8 minutes.

To regenerate the Needle wiring after changing it (the generator is the Homebrew formula
`needle`):

```sh
brew install needle && Benchmarks/needle-generate.sh
```

To redraw the charts from the newest results file:

```sh
python3 -m venv .charts-venv
.charts-venv/bin/pip install -r Benchmarks/charts/requirements.txt
.charts-venv/bin/python Benchmarks/charts/injecta_charts.py
```

## CI workflow tasks

The workflows are generated from `ci/ci.cue`; never edit the YAML by hand. The tasks come from
`mise.toml`:

```sh
mise run ci:gen        # regenerate .github/workflows/*.yml from ci/*.cue
mise run ci:check      # fail when the committed YAML differs
mise run ci:test-gen   # unit tests of the generator
```

Details are in [[ci|CI workflows]].

## What CI runs

Defined in [ci/ci.cue](../ci/ci.cue).

**CI** (`ci.yml`), on pushes to `main` and once for a pull request: when it is opened, reopened or
marked ready for review. Drafts and later pushes start nothing; a `/ci` comment runs it for the last
commit (see [[ci|CI workflows]]). The jobs run in this order, and a failed job stops the rest:

| Job | Runner | Steps |
| --- | --- | --- |
| `ci-config` | `ubuntu-latest` | `mise run ci:check`, `mise run ci:test-gen` |
| `Linux (Swift 6.4)` | `ubuntu-latest`, container `swift:6.4.4-noble` | `swift build`, `swift test`, then a build of the benchmark products `size-manual`, `size-injecta`, `size-factory`, `size-swinject`, `size-dependencies` and `size-needle` |
| `macOS (Xcode 27)` | `xcode-27` | `swift build`, `swift test`, `brew install needle`, `./Benchmarks/needle-generate.sh --check`, `swift build --package-path Benchmarks` |

The Linux job does not build `di-bench` or `size-resolver`: the comment in `ci/ci.cue` records
that Resolver 1.5.1 does not compile on Linux.

**Older Swift compatibility** (`compatibility.yml`), started manually: `swift build` and
`swift test` in the `swift:6.2.4-noble` and `swift:6.3.3-noble` containers.

No workflow runs `pod lib lint` or the benchmarks.

## Commits

[AGENTS.md](../AGENTS.md) asks for Conventional Commits in English, with the human as the only
author.
