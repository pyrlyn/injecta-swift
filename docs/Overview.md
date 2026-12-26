---
title: Overview
tags:
  - injecta-swift
  - overview
---

# Overview

Injecta is a compile-time dependency injection library for Swift 6. You declare a container as a
`@Container final class`, mark the types it builds `@Injectable`, and read entries as properties.
Macros write the wiring as ordinary initializer calls, and a build-tool plugin checks the whole
graph of a target across files. A missing entry or a dependency cycle is a compile error at the
line that causes it; a singleton that captures a transient is a warning.

The Swift package is named `Injecta`. The repository is `injecta-swift`, and the CocoaPods pod is
`InjectaSwift` (its module is still `Injecta`).

## Who it is for

Swift applications and libraries that want dependency injection without a runtime registry:

- apps with one container per lifetime (the app, a session, a request, a window);
- code under Swift 6 strict concurrency, with `Sendable` containers or `@MainActor` containers;
- tests and previews that replace entries through the generated `Overrides` struct instead of a
  second container.

The user-facing documentation is the [[GUIDE|guide]] and the [[TESTING|test helpers]] note.

## Current state

The README describes the package as experimental. The repository has no git tag; the podspec
declares version `0.1.0`, and [done.md](../done.md) records that it is not tagged and not on the
CocoaPods trunk. Both installation routes in the README point at the `main` branch.

What exists today, as recorded in [done.md](../done.md) and present in the sources:

- the macros `@Injectable`, `@Inject`, `@Container`, `@Singleton`, `@Transient`, `@Provides` and
  `@Forward`;
- the runtime: the `Once` singleton cell, `Lazy` and `LocalLazy`, the `Container` and `Injectable`
  protocols;
- deferred dependencies (`Lazy<T>`, `LocalLazy<T>`, `() -> T`), which are not graph edges;
- the graph model and its checks (missing entry, cycle, captive transient) with DOT export;
- `injecta-check` and `InjectaCheckPlugin`, which check a whole target and generate the `Needs`
  conformances;
- a debug-build trap that names the plugin when a `Needs` conformance is missing;
- the `InjectaTesting` product;
- installation through SwiftPM and CocoaPods;
- CI on macOS and Linux, and a comparison benchmark package.

Open tasks in [plan.md](../plan.md):

- T2: try Injecta on the app-wide services of the Cox desktop app;
- T5: a documented pattern and helper for async or throwing inputs;
- T8: find out which build systems use the prebuilt swift-syntax in clean builds.

> [!note]
> `plan.md` also lists T7 (Linux support) and T9 (Needle in the benchmarks) as open. The CI
> definition in `ci/cue/ci.cue` already builds and tests the package in a Linux container, and the
> benchmark package already includes Needle.

[roadmap.md](../roadmap.md) states that nothing is approved beyond `plan.md`.
[ideas.md](../ideas.md) holds unapproved ideas.

## Platforms and toolchain

- Deployment targets (from `Package.swift`): macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2.
  `AtomicLazyReference` and `Mutex` from the `Synchronization` module set that floor, according
  to the manifest.
- The manifest declares Swift tools version 6.2. The package is developed with Xcode 27 and
  Swift 6.4; Swift 6.2 and 6.3 are checked only by a manually triggered workflow. See [[Build]].

## Dependencies and related projects

- The only package dependency is
  [swift-syntax](https://github.com/swiftlang/swift-syntax) (from `604.0.0`), used by the macros
  and by `injecta-check`.
- The README calls this package the Swift counterpart of the Rust crate `injecta`.
- The CI workflows are generated from CUE the same way as in
  [pyrlyn/cox](https://github.com/pyrlyn/cox); see [[ci|CI workflows]].
- The benchmark charts are drawn with `pyrlyn-charts`
  ([pyrlyn/benchcharts](https://github.com/pyrlyn/benchcharts)), pinned in
  [Benchmarks/charts/requirements.txt](../Benchmarks/charts/requirements.txt).
- The benchmark package depends on the libraries Injecta is compared with (swift-dependencies,
  Factory, Swinject, Resolver, Needle). It is a separate package and never a dependency of the
  library.
