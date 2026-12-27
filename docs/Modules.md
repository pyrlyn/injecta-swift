---
title: Modules
tags:
  - injecta-swift
  - module
---

# Modules

The targets of the `Injecta` package ([Package.swift](../Package.swift)), the CocoaPods packaging,
the benchmark package and the CI tooling. How they work together is in [[Architecture]].

| Target | Kind | Product |
| --- | --- | --- |
| `Injecta` | library | yes |
| `InjectaTesting` | library | yes |
| `InjectaGraph` | library | yes |
| `InjectaSyntax` | library | no (internal) |
| `InjectaMacros` | macro | no |
| `injecta-check` | executable | yes |
| `InjectaCheckPlugin` | build-tool plugin | yes |

## InjectaGraph

The dependency graph of one container as data, and the checks on it. No dependencies.

- Source: [Sources/InjectaGraph/Graph.swift](../Sources/InjectaGraph/Graph.swift).
- Types: `Lifetime`, `Node`, `Issue`, `Graph`.
- Entry points: `Graph.issues()`, `Graph.describe()`, `Graph.dot()`, `Graph.node(named:)`.
- `Issue.description` holds the user-facing text of the missing, cycle and captive messages.

## InjectaSyntax

Reads Injecta's attributes from SwiftSyntax declarations into a model. Used by `injecta-check`
as a library target and compiled into the macro target through the
`Sources/InjectaMacros/Reader` symlink.

- [Model.swift](../Sources/InjectaSyntax/Model.swift): `Problem`, `Dependency`, `DependencyWrap`,
  the `Attribute` names, and helpers on attribute and modifier lists (`globalActor`,
  `accessPrefix`).
- [Shape.swift](../Sources/InjectaSyntax/Shape.swift): `DependencyShape.read`, which classifies a
  parameter type as direct, `Lazy<T>`, `LocalLazy<T>` or a `() -> T` factory.
- [Injectable.swift](../Sources/InjectaSyntax/Injectable.swift): `InjectableReader.read`, which
  picks the injected initializer (the one marked `@Inject`, else the only one, else a struct's
  memberwise initializer) and returns an `InjectableModel`.
- [Container.swift](../Sources/InjectaSyntax/Container.swift): `ContainerReader.read`, which
  turns the members of a `@Container` class into `Entry` values and a `ContainerModel`;
  `ContainerModel.graph(autoWired:)` and `ContainerModel.problems(autoWired:)`.
- [Scan.swift](../Sources/InjectaSyntax/Scan.swift): `TargetScan`, the whole-target view
  (`add(_:file:)`, `diagnostics()`, `conformances()`).
- Depends on: `InjectaGraph`, `SwiftSyntax`.

## InjectaMacros

The compiler plugin that implements the macros.

- [Plugin.swift](../Sources/InjectaMacros/Plugin.swift): `InjectaPlugin`, the list of macros.
- [InjectableMacro.swift](../Sources/InjectaMacros/InjectableMacro.swift): `InjectableMacro` and
  `InjectMacro`.
- [ContainerMacro.swift](../Sources/InjectaMacros/ContainerMacro.swift): `ContainerMacro`.
- [EntryMacros.swift](../Sources/InjectaMacros/EntryMacros.swift): `SingletonMacro`,
  `TransientMacro`, `ProvidesMacro`, `ForwardMacro`.
- [Diagnostics.swift](../Sources/InjectaMacros/Diagnostics.swift): turns `Problem` values into
  compiler diagnostics.
- `Reader`: a symlink to `Sources/InjectaSyntax`.
- Depends on: `InjectaGraph` and the swift-syntax products `SwiftSyntax`, `SwiftSyntaxBuilder`,
  `SwiftSyntaxMacros`, `SwiftCompilerPlugin`, `SwiftDiagnostics`.

> [!warning]
> Do not add a target dependency from `InjectaMacros` on `InjectaSyntax`. The symlink exists so
> that the macro does not depend on a library target that imports swift-syntax; see
> [[Architecture#Design decisions]].

## Injecta

The library applications import: the macro declarations and the runtime.

- [Injecta.swift](../Sources/Injecta/Injecta.swift): the macro declarations, the `Injectable` and
  `Container` protocols, the `Provision` and `Build` enums, `missingPluginMessage(_:)` and
  `missingPlugin(_:)`. Re-exports `InjectaGraph` (except in the CocoaPods build).
- [Once.swift](../Sources/Injecta/Once.swift): `Once<Value>`, the singleton cell (`get`, `seed`,
  `isBuilt`).
- [Lazy.swift](../Sources/Injecta/Lazy.swift): `Lazy<Value>` and `LocalLazy<Value>`.
- Depends on: `InjectaGraph`, `InjectaMacros`.

## InjectaTesting

Optional helpers for test targets. No dependencies on the other targets.

- Source: [Sources/InjectaTesting/InjectaTesting.swift](../Sources/InjectaTesting/InjectaTesting.swift).
- `makeTestContainer(overrides:requiring:make:)` throws `MissingTestOverrides` before the
  container is constructed when a listed override is absent.
- `RequiredOverride` names one field of a container's `Overrides`.
- `Stub.returning` and `Stub.resolving` build closure stubs; `Spy` records calls behind a mutex.
- Usage: [[TESTING|Test helpers]].

## injecta-check

The command-line checker: `injecta-check OUTPUT.swift FILE.swift...`.

- Source: [Sources/injecta-check/main.swift](../Sources/injecta-check/main.swift).
- Prints diagnostics on standard output, writes the `Needs` conformances to `OUTPUT.swift`.
- Exit status: 0 without errors, 1 when a problem is an error or the output cannot be written,
  2 when no output path is given.
- Depends on: `InjectaSyntax`, `InjectaGraph`, `SwiftParser`, `SwiftSyntax`.

## InjectaCheckPlugin

The build-tool plugin that runs `injecta-check` before a target compiles.

- Source: [Plugins/InjectaCheckPlugin/plugin.swift](../Plugins/InjectaCheckPlugin/plugin.swift).
- Implements `BuildToolPlugin` for SwiftPM and `XcodeBuildToolPlugin` for Xcode targets.
- Output file: `InjectaGraphCheck_<target>.swift` in the plugin work directory.
- Depends on: `injecta-check`.

## CocoaPods packaging

- [InjectaSwift.podspec](../InjectaSwift.podspec): compiles `Sources/Injecta` and
  `Sources/InjectaGraph` into one module named `Injecta`, and loads the macro plugin with
  `-load-plugin-executable`. Its test spec compiles `Tests/InjectaNoPluginTests`.
- [CocoaPods/build-tools.sh](../CocoaPods/build-tools.sh): the pod's script phase. Builds the
  `Injecta` and `injecta-check` products for the host with SwiftPM and copies `InjectaMacros` and
  `injecta-check` into `InjectaSwiftTools` in the build directory.
- [CocoaPods/check.sh](../CocoaPods/check.sh): the script phase an app target adds in place of
  the plugin. Usage: `check.sh OUTPUT.swift SOURCE_DIRECTORY...`. It skips `Pods` directories.

The setup for an app is in the [[GUIDE#CocoaPods|guide]].

## Benchmarks

A separate package, `InjectaBenchmarks` ([Benchmarks/Package.swift](../Benchmarks/Package.swift)),
that depends on this package by path and on the compared libraries at exact versions.

- `di-bench`: times resolution for every library on one graph.
- `BenchModel` and the `size-*` executables: the same graph wired with one library each, for
  binary size and clean build time.
- [Benchmarks/measure.sh](../Benchmarks/measure.sh): runs everything and writes
  `Benchmarks/results/<date>.md`.
- [Benchmarks/needle-generate.sh](../Benchmarks/needle-generate.sh): runs the Needle generator;
  `--check` fails when a committed `NeedleGenerated.swift` differs from a fresh run.
- [Benchmarks/charts/injecta_charts.py](../Benchmarks/charts/injecta_charts.py): draws the two
  charts in the README from a results file.

The method and the results are in the [README](../README.md).

## Tests

| Test target | Covers | Plugin attached |
| --- | --- | --- |
| `InjectaGraphTests` | The graph checks | no |
| `InjectaSyntaxTests` | The whole-target scan | no |
| `InjectaMacrosTests` | Macro expansions and diagnostic messages | no |
| `InjectaTests` | Resolution, lifetimes, scopes, overrides, main-actor containers, deferred dependencies, introspection, `Once`, `Lazy`, and docs freshness | yes |
| `InjectaTestingTests` | The `InjectaTesting` helpers | yes |
| `InjectaNoPluginTests` | The debug trap and hand-written conformances when the plugin is not attached | no |

[Tests/InjectaTests/Fixtures.swift](../Tests/InjectaTests/Fixtures.swift) holds the example
containers the tests use: an app graph, a request scope and a main-actor graph.

## CI tooling

- [ci/cue/](../ci/cue): the source of the GitHub Actions workflows, on top of
  [pyrlyn/ci](https://github.com/pyrlyn/ci).
- [ci/cue/gen.sh](../ci/cue/gen.sh): fetches pyrlyn/ci at the pinned commit and generates the YAML.
- [mise.toml](../mise.toml): pins CUE and defines the `ci:*` tasks.

See [[ci|CI workflows]].
