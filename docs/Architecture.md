---
title: Architecture
tags:
  - injecta-swift
  - architecture
---

# Architecture

Injecta does its work at compile time. Two tools read the same Swift declarations: the macros,
which see one declaration at a time, and `injecta-check`, which sees every Swift file of a target.
Both use the same reader and the same graph checks. At run time only a small library remains: the
singleton cell and two lazy wrappers.

The targets are described one by one in [[Modules]].

## Components

```mermaid
flowchart TD
  src["Target sources<br/>@Container, @Injectable"]

  subgraph compile["Compile time"]
    macros["InjectaMacros<br/>compiler plugin"]
    plugin["InjectaCheckPlugin<br/>build-tool plugin"]
    check["injecta-check<br/>executable"]
    reader["InjectaSyntax<br/>reader"]
    model["InjectaGraph<br/>model and checks"]
  end

  conformances["InjectaGraphCheck_&lt;target&gt;.swift<br/>Needs conformances"]
  expanded["Expanded members<br/>init, Overrides, getters, injectaGraph"]
  binary["Compiled target"]
  runtime["Injecta runtime<br/>Once, Lazy, LocalLazy"]

  src --> macros
  src --> plugin
  plugin --> check
  check --> reader
  macros -->|"Reader symlink"| reader
  reader --> model
  macros --> expanded
  check --> conformances
  expanded --> binary
  conformances --> binary
  binary --> runtime
```

## Compile-time flow

1. **The plugin runs first.** `InjectaCheckPlugin` creates one build command per target. It runs
   `injecta-check` with an output path in the plugin work directory
   (`InjectaGraphCheck_<target>.swift`) followed by every Swift source file of the target.
2. **`injecta-check` scans the target.** It parses each file with `SwiftParser` and collects
   every `@Injectable` struct, class or actor and every `@Container` class into a `TargetScan`.
   For each container it builds the graph with the needs of the auto-wired types filled in, and
   prints the problems as `path:line:column: error: injecta: ...` lines (or `warning:`).
   It prints only the problems that a single declaration cannot reveal; the macro already
   reports the rest. It exits with status 1 when any problem is an error.
3. **`injecta-check` writes the generated file.** The file holds one line per auto-wired type of
   each container: `extension <Container>: <Type>.Needs {}`. A container with a global actor
   gets an isolated conformance (`extension UIGraph: @MainActor Model.Needs {}`). The file is
   rewritten only when its content changes, so an unchanged target is not recompiled.
4. **The macros expand.** Each macro reads its own declaration with the same reader and reports
   the problems visible there as compiler diagnostics at the offending node.

## What the macros generate

| Macro | Generated code |
| --- | --- |
| `@Injectable` | An extension with a nested `Needs` protocol (one `var` per injected label), `injectaDependencies`, `injectaDeferred`, and `init(injecting:)`, which calls the chosen initializer with values read from a `Needs` value. Adds the `Injectable` conformance. |
| `@Inject` | Nothing. It marks the initializer `@Injectable` uses. |
| `@Container` | The `Overrides` struct, the stored `_injectaOverrides`, `init(<inputs>, overrides:)`, the static `injectaGraph`, and the `Container` conformance. |
| `@Singleton` | A getter that reads a `Once` cell, and the cell itself as the peer `_injecta_<name>`. |
| `@Transient` | A getter that calls the override closure when one is set, and otherwise builds a new value. |
| `@Provides` | The entry property named after the `make<Name>` function. A singleton provider also gets a `Once` cell; a transient provider checks the override first. |
| `@Forward` | A getter that returns `parent.<name>`. |

The generated `init` assigns the inputs, stores the overrides, seeds each overridden singleton
into its cell, checks the `Needs` conformances (debug builds only), and then reads every eager
singleton.

An auto-wired entry is built with `Type(injecting: self)`: the container conforms to
`Type.Needs`, so the initializer reads its arguments from the container's own properties. A
deferred dependency is passed as `Lazy { needs.x }`, `LocalLazy { needs.x }` or a closure
`{ needs.x }` instead of the value.

### Debug and release builds

In a debug build an auto-wired getter casts `self` to `Type.Needs` and traps with
`missingPluginMessage` when the cast fails, and the container `init` runs the same check for every
auto-wired type. In a release build the getter keeps the static call `Type(injecting: self)`, so
a missing conformance is a compile error and the resolve path has no cast.

## Run-time resolve path

- A singleton getter calls `Once.get`. `Once` holds an atomic pointer to a boxed value and a
  mutex. A read is one acquiring atomic load; the mutex is taken only while the value is first
  built or seeded.
- A transient getter loads the override field, branches, and calls the initializer or provider.
- An override of a singleton is written into the cell during `init` (`Once.seed`), so the real
  provider never runs and reads cost the same as without an override.
- `Lazy` and `LocalLazy` each wrap a `Once` and a factory closure.

There is no type-keyed registry, dictionary or task-local on this path. The measured numbers are
in the [README](../README.md).

## The graph model

`InjectaGraph` describes a container as a list of nodes. A node has a name, a lifetime (`input`,
`singleton`, `transient` or `forward`), the type as written, its dependencies (edges) and its
deferred needs. `Graph.issues()` returns:

- `missing`: a dependency or deferred need with no entry of that name (error);
- `cycle`: each elementary cycle once, found by depth-first search over the edges (error);
- `captive`: a singleton whose edge points at a transient (warning).

Deferred needs must exist but are not edges, so they neither close a cycle nor capture a
transient. The same graph is available at run time as `<Container>.injectaGraph`, with
`describe()` and `dot()` for inspection.

## Design decisions

- **The plugin generates the `Needs` conformances.** A macro may only add conformances that its
  declaration lists up front, so `@Container` cannot add one per auto-wired type. `injecta-check`
  writes them for the whole target instead.
- **One reader, two consumers.** `InjectaSyntax` turns declarations into the model for both the
  macros and `injecta-check`, so both apply the same rules with the same messages. Graph rules
  live in `InjectaGraph` and syntax rules in `InjectaSyntax`; the macros and the checker only
  translate problems into diagnostics.
- **The macro target compiles the reader through a symlink.** `Sources/InjectaMacros/Reader`
  points at `Sources/InjectaSyntax`. The comment in `Package.swift` gives the reason: a macro
  that depends on a library target importing swift-syntax makes SwiftPM build swift-syntax from
  source instead of using the prebuilt (measured there as 186 s versus 15 s for a clean release
  build).
- **Containers are final classes.** `Once` is noncopyable so that it is stored inside the
  container object and not as a separate allocation; every holder of the container must share
  the same cells.
- **Names connect entries, not types.** An argument label of an initializer or provider is the
  name of the entry it reads. Two entries of the same type are allowed.
- **No async or throwing providers.** The readers reject them; such values are built before the
  container and passed in as inputs.
- **Global actors are recognised by name.** A macro cannot resolve names, so an attribute whose
  name ends in `Actor` is treated as a global actor.
- **Two lazy types.** `Lazy` has a `@Sendable` factory and is `Sendable` when its value is;
  `LocalLazy` takes any factory and is never `Sendable`. The reader reports `Lazy<T>` inside a
  global-actor declaration and suggests `LocalLazy<T>`.
- **`injecta-check` fails open on unreadable files.** It prints a warning and continues, leaving
  the error to the compiler.
- **The pod is one module.** A pod cannot contain two modules, so the podspec compiles
  `InjectaGraph` into `Injecta`, and `Sources/Injecta/Injecta.swift` skips the re-export of
  `InjectaGraph` when `COCOAPODS` is defined.

## Known limits

The [[GUIDE#Limits|guide]] lists the user-visible limits. One follows directly from the design: a
cycle that goes through a hand-written computed property is not visible to the checks, because
the reader records such a member as an input with no dependencies.
