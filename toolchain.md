# Toolchain

| Program | How to install | Why here | Source |
| --- | --- | --- | --- |
| Xcode 27 / Swift 6.4 | Mac App Store | Build, test, macros | https://developer.apple.com/xcode/ |
| Swift 6.4.0 Linux | `swift:6.4.0-noble` | CI on Ubuntu 24.04 | https://hub.docker.com/_/swift |
| CocoaPods 1.17.0 | `brew install cocoapods` | `pod lib lint` of `InjectaSwift.podspec` | https://github.com/CocoaPods/CocoaPods |
| CUE 0.18.0 | `mise install` (pinned in `mise.toml`) | Generate `.github/workflows/*.yml` from `ci/ci.cue` (docs/ci.md) | https://cuelang.org/ |

## CI

`.github/workflows/ci.yml` runs `swift build` and `swift test` (docs freshness is `DocsTests`)
on the `xcode-27` GitHub-hosted runner and in `swift:6.4.0-noble`.
Both workflow files are generated from `ci/ci.cue` (`mise run ci:gen`); the `ci-config` job checks
that the committed YAML is current (see [docs/ci.md](docs/ci.md)). `macos-latest` is the macOS 26
image and its default Xcode is 26, so the macOS job does not use that label.

## SwiftPM

| Package | Where | Source | Why here |
| --- | --- | --- | --- |
| swift-syntax 604 | local | https://github.com/swiftlang/swift-syntax | Macros and the `injecta-check` parser. Measured 2026-10-08: SwiftPM 6.4 (`swiftbuild`) compiled it from source, about 194 s of a 202 s clean release build (README, "Comparison") |

## SwiftPM (Benchmarks/ only, never a library dependency)

| Package | Where | Source | Why here |
| --- | --- | --- | --- |
| swift-dependencies 1.17.2 | local | https://github.com/pointfreeco/swift-dependencies | Comparison (the version Cox pins) |
| Factory 3.7.1 | local | https://github.com/hmlongco/Factory | Comparison |
| Swinject 2.10.0 | local | https://github.com/Swinject/Swinject | Comparison |
| Resolver 1.5.1 | local | https://github.com/hmlongco/Resolver | Comparison (deprecated upstream, still shipped by apps) |
| Needle 0.25.1 (`NeedleFoundation`) | local | https://github.com/uber/needle | Comparison (Uber); runtime from SwiftPM |
| needle 0.25.1 (Homebrew formula) | Homebrew, macOS | https://github.com/uber/needle | Needle code generator; its output is committed in `Benchmarks/Sources/*/NeedleGenerated.swift` |
