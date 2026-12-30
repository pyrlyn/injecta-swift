---
title: Review notes (Dec 27)
tags:
  - injecta-swift
  - reference
---

# Review notes (Dec 27)

Third review pass over `main` at `34f7ed4`. Covered: the runtime (`Once`, `Lazy`, `LocalLazy`),
`InjectaGraph`, every reader in `InjectaSyntax`, the macros and `injecta-check`. Bugs found in the same
pass are fixed in a separate pull request (backticked names, keyword labels, optional `var`s, shared
annotations). These notes are not bugs.

## Readers

- `Sources/InjectaSyntax/Container.swift` and `Injectable.swift`: members inside `#if` blocks
  (`IfConfigDeclSyntax`) are not read. An entry declared under `#if DEBUG` is silently not an entry, and
  an initializer under `#if` is not counted, so `@Injectable` may fall back to the memberwise
  initializer or to the "only initializer". Either read the active clauses or report a problem
  ("Injecta does not read declarations inside #if").
- `Container.swift` `isEager` and `Provision.init`: the argument is classified by its text suffix
  (`hasSuffix("eager")`, `hasSuffix("transient")`). `@Singleton(mode)` with `let mode = Build.eager`
  is silently lazy. Suggest accepting only `.lazy` / `.eager` (and the qualified forms) and reporting
  anything else.
- `Model.swift` `lowerFirst`: `makeURLSession` provides `uRLSession`. Swift's convention would be
  `urlSession`. Either lower the leading acronym or document the rule next to "`makeCore` provides
  `core`".
- `Model.swift` `escapedIdentifier`: the list holds non-keywords (`type`) and misses `await`; harmless
  today, but a generated keyword set from SwiftSyntax's `Keyword` would not drift.

## Graph

- `Sources/InjectaGraph/Graph.swift` `cycles`: the comment says "each elementary cycle once", but a
  coloured DFS reports one cycle per back edge, not every elementary cycle (two cycles that share a
  tree path can show as one). Detection is correct; the comment overstates it.

## Tests

- No test covers a `Once` cell under contention (several tasks calling `get` on an unbuilt cell). A
  `withTaskGroup` test that counts `make` calls would pin the "built at most once" promise.
