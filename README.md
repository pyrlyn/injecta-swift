> [!WARNING]
> **In development.** This project has no stable release yet.

<h1><picture><source media="(prefers-color-scheme: dark)" srcset="assets/logo-dark.svg"><img src="assets/logo.svg" width="32" height="32" align="absmiddle" alt=""></picture> Injecta (Swift)</h1>

Compile-time dependency injection for Swift 6. You declare a container with `@Container` and
mark the types it builds `@Injectable`. The macros then write the wiring as ordinary initializer
calls, so reading an entry is a property read. A build-tool plugin checks the whole graph across
files. It reports a missing entry, a dependency cycle or a scope violation as a compile error at
the line that causes it. This is the Swift counterpart of the Rust crate `injecta`.

Status: experimental, no tagged release yet. Developed with Xcode 27 / Swift 6.4. The SwiftPM manifest declares
tools version 6.2; the pinned SwiftSyntax 604 dependency and full package compatibility with
Swift 6.2 and 6.3 are checked separately by the manually triggered Older Swift compatibility
workflow. The manifest floor alone does not establish that those toolchains can build the package.
Deployment targets: macOS 15, iOS 18, tvOS 18, watchOS 11 or visionOS 2.

## Installation

The available integration is source-based, directly from [GitHub](https://github.com/pyrlyn/injecta-swift).
There is no tagged release yet; `main` is an experimental, moving branch. Pin a reviewed commit for
reproducible builds. See also the [installation status](docs/Status.md).

Swift Package Manager:

```swift
dependencies: [
  .package(url: "https://github.com/pyrlyn/injecta-swift.git", branch: "main")
],
targets: [
  .target(
    name: "App",
    dependencies: [.product(name: "Injecta", package: "injecta-swift")],
    plugins: [.plugin(name: "InjectaCheckPlugin", package: "injecta-swift")]
  )
]
```

CocoaPods (the pod is `InjectaSwift`, the module is `Injecta`; it is not on the CocoaPods trunk):

```ruby
pod 'InjectaSwift', :git => 'https://github.com/pyrlyn/injecta-swift.git', :branch => 'main'
```

The pod builds its macros from source with SwiftPM during the first build, so that build needs
network access. CocoaPods has no build-tool plugins: [GUIDE.md](GUIDE.md) ("CocoaPods") shows the
script phase that replaces `InjectaCheckPlugin`.

```swift
import Injecta

@Injectable
final class Database: Sendable {
  init(config: Config, logger: any Logger) { ... }
}

@Injectable
struct UserRepo: Sendable {
  let db: Database
  let logger: any Logger
}

@Container
final class AppGraph: Sendable {
  let config: Config                                         // init input
  @Provides(.singleton) func makeLogger() -> any Logger { ConsoleLogger() }
  @Singleton var db: Database                                // one per container, lazy
  @Transient var repo: UserRepo                              // new on every read
}

let graph = AppGraph(config: Config())
let repo = graph.repo                                        // UserRepo(db: graph.db, logger: graph.logger)

// Tests and previews: replace any entry, no global state.
let test = AppGraph(config: .test, overrides: .init(logger: SilentLogger()))
```

## Why

- **No hot-path machinery.** A singleton read is one acquiring atomic load. A transient read is
  the initializer call plus a branch for overrides. There is no type-keyed registry, dictionary,
  lock (after the first build) or task-local lookup.
- **Errors at compile time.** Missing entries, cycles, misuse of attributes and captive
  dependencies (a singleton holding a transient, reported as a warning) are diagnosed by the
  macros within a container and by the plugin across files.
- **Little boilerplate.** You write one attribute per type and one line per entry. You don't
  write a registration, a key type or a property wrapper at the use site.
- **Swift 6 native.** Works under strict concurrency, with `Sendable` containers and `@MainActor`
  containers for UI models (isolated conformances, SE-0470).
- **Scopes as types.** A child container (session, request, window) takes its parent as an input
  and forwards entries with `@Forward`.

Docs:

- [docs/Home.md](docs/Home.md): the documentation map (an Obsidian vault; overview, architecture,
  modules, build).
- [GUIDE.md](GUIDE.md): the full guide.
- [TESTING.md](TESTING.md): test-only overrides, deterministic stubs and spies.
- [AGENTS.md](AGENTS.md): rules for coding agents. `CLAUDE.md` is a symlink to it.
- [llms.txt](llms.txt) and [llms-full.txt](llms-full.txt): generated from GUIDE.md and AGENTS.md
  by `INJECTA_BLESS=1 swift test --filter DocsTests`. A test fails if they go stale.

## Package layout

| Target | Kind | Role |
| --- | --- | --- |
| `Injecta` | library | Runtime (`Once`, `Container`, `Injectable`, `Provision`) and the macro declarations |
| `InjectaTesting` | optional test library | Validate required overrides before construction; record calls and stub results |
| `InjectaGraph` | library | Graph model and checks (missing, cycle, captive), DOT export; no dependencies |
| `InjectaSyntax` | library (internal use) | Reads declarations into the model; used by `injecta-check` |
| `InjectaMacros` | macro | `@Injectable`, `@Inject`, `@Container`, `@Singleton`, `@Transient`, `@Provides`, `@Forward`; compiles the same reader via the `Reader` symlink |
| `injecta-check` | executable | Whole-target checks and generated `Needs` conformances |
| `InjectaCheckPlugin` | build-tool plugin | Runs `injecta-check` in SwiftPM and Xcode builds |
| `InjectaSwift.podspec`, `CocoaPods/` | pod | `Injecta` and `InjectaGraph` as one module, and the scripts that build and run the host tools |
| `Benchmarks/` | separate package | Comparison harness; never a dependency of the library |

## Comparison with other frameworks

![Resolve time per operation, Injecta and other Swift DI libraries](Benchmarks/charts/resolve-time.svg)

![Stripped binary size, Injecta and other Swift DI libraries](Benchmarks/charts/binary-size.svg)

### What is compared

| Framework | Version | How it resolves | In the benchmark |
| --- | --- | --- | --- |
| hand-written (`manual`) | — | Init calls written by hand; singletons built in `init` | yes (baseline) |
| Injecta | this package | Macro-generated init calls; `Once` per singleton | yes |
| [swift-dependencies](https://github.com/pointfreeco/swift-dependencies) | 1.17.2 | `@Dependency` reads `DependencyValues` from a task-local; keys cached per type | yes |
| [Factory](https://github.com/hmlongco/Factory) | 3.7.1 (`FactoryKit`) | Computed `Factory<T>` properties on a container; scope caches keyed by factory | yes |
| [Swinject](https://github.com/Swinject/Swinject) | 2.10.0 | Runtime registry keyed by type (and name); `synchronize()` for thread safety | yes |
| [Resolver](https://github.com/hmlongco/Resolver) | 1.5.1 | Runtime registry keyed by type, locked; deprecated by its author in favour of Factory | yes |
| [Needle](https://github.com/uber/needle) | 0.25.1 (`NeedleFoundation`) | Generated dependency providers from an external generator; components per scope, `shared { }` for singletons | yes |

**How Needle is measured.** Needle has two parts. `NeedleFoundation` is the runtime and comes
from SwiftPM (0.25.1, the latest release). The code generator is a separate command-line tool
that is not available through SwiftPM; it is installed with the Homebrew formula `needle`
(0.25.1). Needle's generator package pins swift-syntax 510 up to the next major version, which
can't resolve in one SwiftPM graph with the swift-syntax 604 that Injecta needs, so the
generator is not a SwiftPM plugin here.

- `Benchmarks/Sources/di-bench/NeedleWiring.swift` and `Benchmarks/Sources/size-needle/main.swift`
  declare a `BootstrapComponent` in Needle's documented style: singletons are
  `shared { }` properties, transients are plain computed properties.
- `Benchmarks/needle-generate.sh` runs `needle generate` for both targets and writes
  `NeedleGenerated.swift` next to each of them. The generated files register the component's
  dependency provider and are committed, because the generator is macOS-only (Homebrew) and the
  Linux CI job can't run it. The macOS job builds the whole benchmark package; it installs
  `needle` with Homebrew and fails when a committed generated file differs from a fresh run
  (`needle-generate.sh --check`).
  The Linux job builds the benchmark products that compile on Linux, including `size-needle`.
  Resolver 1.5.1 does not compile on Linux (`pthread_mutexattr_settype` takes `Int32` there), so
  `di-bench` and `size-resolver` are built on macOS only; the benchmarks themselves are macOS-only
  (`measure.sh` uses `sysctl` and `stat -f`).
- `registerProviderFactories()` runs once before the first component is created, as a Needle app
  does at startup. Cold start creates a new root component and builds the first graph.
- Needle has no runtime override scope, so *override scope + graph* is `n/a` for Needle.
- To regenerate after changing the Needle wiring: `brew install needle && Benchmarks/needle-generate.sh`.

Other libraries that were compared on design but not benchmarked:

- [SafeDI](https://github.com/dfed/SafeDI): compile-time graph via macros and a plugin; the
  closest design.
- [Cleanse](https://github.com/square/Cleanse): archived.
- [Weaver](https://github.com/scribd/Weaver) and [Knit](https://github.com/cashapp/knit):
  generators.

### How the benchmarks work

- **Graph.** Every library wires the same graph from `Benchmarks/Sources/di-bench/Model.swift`:
  - singletons `Config`, `Logger` (`any Logger`), `Database` and `Cache`;
  - transients `UserRepo`, `UserService` and `Handler`;
  - a chain of eleven structs `L0`…`L10`.

  Each library is used in the style its documentation shows (`Benchmarks/Sources/di-bench/Wiring.swift`,
  `ResolverWiring.swift`,
  `NeedleWiring.swift`). swift-dependencies has no transient providers, so its transients are
  init calls that read `@Dependency` values, the way an app writes them.
- **Timing (`di-bench`).**
  - Release build. Each case runs a loop of N operations once to warm up, then 15 timed runs with
    `ContinuousClock`, and reports the median nanoseconds per operation.
  - Every operation feeds a checksum into a non-inlined sink, so the optimizer can't drop the work.
  - The concurrent case runs 8 threads with `DispatchQueue.concurrentPerform` (9 runs, median),
    each with its own cache-line-padded sink.
  - Swinject uses `synchronize()` there, its documented thread-safe resolver.
  - `n/a` means the library has no equivalent operation in its documented API.
- **Cases.**
  - *singleton (cached)*: read an already-built singleton.
  - *graph*: build a `Handler` (3 transients over 3 singletons).
  - *chain*: build `L10` through 10 transient levels.
  - *cold start*: create a new container and build the first `Handler`.
  - *override scope*: create a scope that replaces the logger, then build a `Handler`. For
    Injecta that's `Overrides` plus a new container; for swift-dependencies it's `withDependencies`.
  - *8 threads*: the graph case from 8 threads at once, per operation.
- **Size and build time.**
  - For each library, `measure.sh` builds an executable (`Benchmarks/Sources/size-*`) that wires
    the singletons and transients and prints one checksum.
  - Each build is a clean release build in its own scratch directory, after `swift package
    resolve`, so the time is compilation, not download.
  - The binary is copied and `strip`ped before measuring.
  - For Injecta it then touches only Injecta's own sources and rebuilds. That separates
    Injecta's compile time from swift-syntax's, and it counts the swift-syntax object files.
- **Allocations.** Not measured.
- **Reproduce.**

  ```sh
  cd Benchmarks && ./measure.sh   # about 8 minutes; writes results/<date>.md
  ```

### Results

Run 2026-12-16 23:37 EET on an Apple M3 Max (16 cores) with Xcode 27.3 / Swift 6.4.4
(swiftlang-6.4.4.3.6), with the comparison frameworks updated and Needle added. The machine was
busy: load average 30.9 before and 27.9 after on 16 cores. Absolute numbers will vary between
runs. Raw output: [Benchmarks/results/2026-12-16.md](Benchmarks/results/2026-12-16.md). The
previous run, [Benchmarks/results/2026-10-08.md](Benchmarks/results/2026-10-08.md), is kept.

**Resolve time** (ns per operation, median of 15 runs, release):

| case | manual | Injecta | swift-dependencies | Factory | Swinject | Resolver | Needle |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| singleton (cached) | 0.8 | 4.4 | 537 | 570 | 632 | 136 | 70.0 |
| graph (3 transients + 3 singletons) | 12.5 | 27.4 | 3177 | 3545 | 4822 | 1387 | 330 |
| chain of 10 transients | 0.8 | 4.0 | n/a | 2258 | 7995 | 1627 | 0.9 |
| cold start (new container + first graph) | 37.2 | 437 | n/a | 4193 | 15680 | 7072 | 3216 |
| override scope + graph | n/a | 428 | 2962 | n/a | n/a | n/a | n/a |
| graph, 8 threads at once (per op) | 417 | 536 | 9795 | 9789 | 7205 | 2805 | 918 |

Notes on what these numbers mean:

- The *chain* row for manual, Injecta and Needle is far below the cost of building eleven
  values. All three chains are plain struct initializers (Needle's transients are computed
  properties that call them), and the optimizer flattens them. The row shows that Injecta's
  generated wiring is as transparent to the optimizer as hand-written code.
- *Cold start* for Injecta includes allocating the container class and one `Once` (atomic plus
  mutex) per singleton. Hand-written code builds its singletons as plain stored properties.
  Needle's cold start includes creating the root component, which looks up its dependency
  provider in the registry under a lock, and building the singletons on first use.
- A cached Needle singleton takes a recursive lock inside `shared { }` on every read, which is
  why it is slower than Injecta's single atomic load.
- In the *8 threads* row, manual and Injecta are dominated by reference-count traffic on the
  shared singletons, which every library pays as well.

**Clean release build time and stripped binary size** of the `size-*` executables:

| library | stripped size (bytes) | delta vs manual (bytes) | clean build (s) |
| --- | ---: | ---: | ---: |
| manual | 52,520 | 0 | 6 |
| Injecta | 112,512 | 59,992 | 151 |
| — Injecta's own modules only (rebuild after touching its sources) | | | 6 |
| Factory | 239,840 | 187,320 | 11 |
| Swinject | 190,336 | 137,816 | 8 |
| Resolver | 141,456 | 88,936 | 9 |
| swift-dependencies | 702,304 | 649,784 | 13 |
| Needle | 99,736 | 47,216 | 9 |

**Injecta's build time is dominated by swift-syntax. This was verified, not assumed.**

- The clean Injecta build compiled 234 swift-syntax object files from source: 20 swift-syntax
  targets, including `SwiftSyntax`, `SwiftParser`, `SwiftSyntaxMacros` and `SwiftCompilerPlugin`.
- Rebuilding only Injecta's own modules, after touching their sources, took 6 s. That's the
  same as the hand-written baseline's whole clean build.
- So most of the 151 s are swift-syntax.
- It's a one-time cost per clean build or CI cache miss. Incremental builds don't recompile
  swift-syntax.
- SwiftPM documents prebuilt swift-syntax for macros (`--enable-experimental-prebuilts`, the
  default). Even so, SwiftPM 6.4's default build system (`swiftbuild`) compiled it from source
  here, even after the macro target was changed to depend on swift-syntax products directly.
  Whether `--build-system native` uses the prebuilt was not checked.
- The swift-dependencies row uses only the `Dependencies` product. Its `@DependencyClient`
  macros (`DependenciesMacros`) also depend on swift-syntax and were not measured.
- Needle's clean build time does not include running the generator; the generated code is
  committed.

**Charts.** The two charts at the top of this section are drawn from
[Benchmarks/results/2026-12-16.md](Benchmarks/results/2026-12-16.md) (the newest results file)
with [pyrlyn-charts](https://github.com/pyrlyn/benchcharts), the shared Pyrlyn benchmark chart
library, the same way zgc, zhttpd and zjit draw theirs. Injecta is the accent bar, the other
libraries are gray. To regenerate them after a new `Benchmarks/measure.sh` run:

```sh
python3 -m venv .charts-venv
.charts-venv/bin/pip install -r Benchmarks/charts/requirements.txt
.charts-venv/bin/python Benchmarks/charts/injecta_charts.py            # newest results file
.charts-venv/bin/python Benchmarks/charts/injecta_charts.py Benchmarks/results/<date>.md
```

The script writes `Benchmarks/charts/resolve-time.{svg,png}` and `Benchmarks/charts/binary-size.{svg,png}`;
`--no-png` skips the PNGs. Limitations: the axes are linear, so manual and Injecta bars are short next
to the runtime containers; ratio badges compare Injecta with manual (or with the first other library
that has a value); clean build time is in the table only.

### Summary

- **Resolve time.** Compared with hand-written code, Injecta took about 2.2× as long for the
  graph, 5× for the chain and a cached singleton (4.4 ns vs 0.8 ns), 12× for a cold start
  and 1.3× under 8 threads.
- **Versus the fastest runtime library per case.** Injecta was 31× faster for a cached
  singleton (Resolver), 51× for the graph (Resolver), 9.6× for a cold start (Factory) and 5.2×
  under 8 threads (Resolver).
- **Versus swift-dependencies.** Injecta was 122× faster for a cached singleton, 116× for the
  graph and 6.9× for an override scope.
- **Versus Needle.** Injecta was 16× faster for a cached singleton, 12× for the graph, 7.4× for
  a cold start and 1.7× under 8 threads. On the chain both are plain initializer calls (4.0 ns
  and 0.9 ns). Needle has no override scope.
- **Binary size.** Needle's binary was the smallest of the libraries (99,736 bytes), Injecta's
  the second smallest (112,512 bytes). Injecta's size grew from 95,376 bytes in the 2026-10-08
  run; main changed in between (PR #6 reworked `Lazy`).
- **Build cost.** Injecta pays for that with swift-syntax compile time on clean builds. The
  runtime containers have no such cost; swift-dependencies has it too as soon as an app uses
  its macros.
- **Scale.** For an app with a handful of services that resolves at launch, every library here
  is fast enough. The difference matters for resolves on hot paths and for per-request or
  per-session scopes created often.

## Development

```sh
swift test                                        # all tests, including macro expansion tests
INJECTA_BLESS=1 swift test --filter DocsTests     # regenerate llms.txt and llms-full.txt
cd Benchmarks && ./measure.sh                     # benchmarks
```

GitHub Actions (`.github/workflows/ci.yml`) runs `swift build` and `swift test` on Linux
(Swift 6.4), then on macOS (Xcode 27). The test run includes the docs-freshness check. A pull request
starts it once, when it is opened or marked ready for review; a `/ci` comment runs it again.
The workflows are generated from CUE (`ci/cue`); the `ci-config` job fails when the
committed YAML drifts from it. See [docs/ci.md](docs/ci.md) for how to regenerate and test them.

Project files: `plan.md` (tasks), `todo.md`, `done.md`, `roadmap.md`, `ideas.md`,
`toolchain.md`.
