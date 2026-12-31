---
title: Injecta (Swift) documentation
tags:
  - injecta-swift
  - moc
---

# Injecta (Swift) documentation

Injecta is compile-time dependency injection for Swift 6. This note is the map of the vault: the
repository root is the vault, and every note is listed here.

## Start here

- [[Status|Installation and release status]]: SwiftPM and CocoaPods integration from GitHub source.
- [[Overview]]: what Injecta is, who it is for, and what works today.
- [README](../README.md): installation, the comparison with other frameworks and the measured
  benchmark results.

## Using Injecta

- [[GUIDE|Guide]]: the full user guide (entries, injectable types, scopes, lazy dependencies,
  overrides, concurrency, the plugin, CocoaPods, compile-time errors, limits).
- [[TESTING|Test helpers]]: the `InjectaTesting` product (required overrides, stubs, spies).
- [AGENTS.md](../AGENTS.md): the short rules for writing application code with Injecta, and the
  rules for changing the package.

## How it is built

- [[Architecture]]: the compile-time pipeline, the generated code and the design decisions.
- [[Modules]]: every target, script and test target, with its entry points.

## Working on the package

- [[Build]]: toolchain, build, test, benchmarks and what CI runs.
- [[ci|CI workflows]]: how the GitHub Actions workflows are generated from CUE.
- [[2026-12-27-review-notes|Review notes (Dec 27)]]: remarks from the third code review.
- [toolchain.md](../toolchain.md): the pinned tools and packages.

## Plans

- [[remaining-work|Remaining work]]: what is left before and after a first release, in order.
- [plan.md](../plan.md): open tasks.
- [todo.md](../todo.md) and [done.md](../done.md): the task lists.
- [roadmap.md](../roadmap.md) and [ideas.md](../ideas.md).

## Generated files

`llms.txt` and `llms-full.txt` at the repository root are generated from `GUIDE.md` and
`AGENTS.md`; see [[Build#Generated documentation]].
