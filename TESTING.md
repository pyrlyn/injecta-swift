---
title: Test helpers
tags:
  - injecta-swift
  - guide
---

# Test helpers

Add the `InjectaTesting` product to your test target only. Keep using the real
container and its generated `Overrides`; no service locator, process-wide
mock state or changes to production resolution are needed.

```swift
import InjectaTesting
import Testing

@Test(arguments: ["alpha", "beta"])
func eachCaseHasItsOwnNetwork(answer: String) throws {
  let calls = Spy<String>()
  let reply: @Sendable (String) -> String = Stub.returning(answer)
  var overrides = AppGraph.Overrides()
  overrides.network = FakeNetwork { path in
    calls.record(path)
    return reply(path)
  }

  let graph = try makeTestContainer(
    overrides: overrides,
    requiring: [.init("network", \.network)]
  ) { AppGraph(overrides: $0) }

  #expect(graph.network.fetch("/status") == answer)
  #expect(calls.calls == ["/status"])
}
```

List the production effects the test must substitute, including inherited services
before constructing a parent graph. Only those named entries are checked; unlisted
entries still use their ordinary providers. Requirements accept both singleton values
and transient factory overrides. Missing entries throw `MissingTestOverrides` with
their names before the construction closure runs, including eager providers. An
override pointing to a real service is still considered present: the helper validates
presence, not effects.

`Stub.returning` supplies the same value per call; `Stub.resolving` supplies a fixed
success or throws a fixed error. Create a fresh `Spy` per test. Snapshots are safe to
read across tasks, but the order of concurrent calls is whichever reaches the recorder
first. Avoid asserting a concurrent call order unless your fixture imposes it.

See [the executable example](Tests/InjectaTestingTests/InjectaTestingTests.swift)
for an eager-provider guard and independent parameterized cases.
