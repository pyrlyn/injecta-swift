---
title: Remaining work
tags:
  - injecta-swift
  - reference
---

# Remaining work

As of 2026-12-31 the library works from source: the macros, the runtime, the graph checker, the
build plugin, `InjectaTesting` and the SwiftPM and CocoaPods routes are in `main`, and CI passes on
Linux and macOS. There is no tagged release. What is left is a first release, a clear answer on clean
build time, a trial in a real app and a few reader gaps. [plan.md](../plan.md) stays the task
list; this note adds what the reviews found and puts it in order.

## P1: needed for a first release

- [ ] **Publish 0.1.0.** Give users a version to pin instead of the moving `main` branch. Done when
  the tag `0.1.0` exists, matches the version in [InjectaSwift.podspec](../InjectaSwift.podspec),
  and the README, [[Status]] and [[Build]] name it. Before the tag, the manual
  [Older Swift compatibility](https://github.com/pyrlyn/injecta-swift/actions/workflows/compatibility.yml)
  workflow, which has no runs yet, passes or the supported Swift versions are narrowed, and
  `pod lib lint` passes, because no workflow runs it. Source: [[Overview#Current state]],
  [[Build#What CI runs]].
- [ ] **Clean build time per build system (T8).** A clean release build compiles swift-syntax from
  source and takes minutes. Done when the README states the measured time for `swiftbuild`,
  `--build-system native` and Xcode, and says which one gets the prebuilt swift-syntax. Source:
  [plan.md](../plan.md), task T8.
- [ ] **Trial in a real app (T2).** Wire the app-wide services of the Cox desktop app and compare
  lines, build time and test ergonomics. Done when both versions build and their tests pass.
  Source: [plan.md](../plan.md), task T2.

## P2: planned scope

- [ ] **Async and throwing inputs (T5).** A documented pattern and helper for values that must be
  built before the container. Done when [[GUIDE]] shows it and a test covers it. Source:
  [plan.md](../plan.md), task T5.
- [ ] **No silent misreads in the readers.** Members inside `#if` are skipped, and the lifetime
  argument is recognised by the end of its text, so `@Singleton(mode)` is silently lazy. Done when
  both cases work or give an error with a fix, each with a test. Source:
  [[2026-12-27-review-notes#Readers|Review notes: readers]].

## P3: polish

- [ ] **Entry names for leading acronyms.** `makeURLSession` provides `uRLSession`. Done when the
  name follows the Swift convention or the guide states the rule. Source:
  [[2026-12-27-review-notes#Readers|Review notes: readers]].
- [ ] **Small corrections.** Keyword list of `escapedIdentifier` and the comment on `cycles`
  in [Graph.swift](../Sources/InjectaGraph/Graph.swift). Source: [[2026-12-27-review-notes|Review notes]].
- [ ] **Bring the task files up to date.** T7 (Linux) and T9 (Needle) are still listed as open in
  [plan.md](../plan.md) and [todo.md](../todo.md), but Linux tests run in CI and the README tables have a
  Needle column. [toolchain.md](../toolchain.md) names the 6.4.0 Linux image while CI uses 6.4.4. Done
  when the files agree with the code.

## In progress

- [#20](https://github.com/pyrlyn/injecta-swift/pull/20): CUE 0.18.1. Its macOS job never got a
  machine, so the macOS result is still missing.
- [#25](https://github.com/pyrlyn/injecta-swift/pull/25): site generator 1.4.0.

> [!note]
> A manual `/ci` run can post "All jobs passed" although a macOS job was abandoned without a
> machine: this repository still calls the reporter from before
> [pyrlyn/ci#11](https://github.com/pyrlyn/ci/pull/11). Read the run itself until the pinned
> revision moves.

Ideas that nobody has approved stay in [ideas.md](../ideas.md).
