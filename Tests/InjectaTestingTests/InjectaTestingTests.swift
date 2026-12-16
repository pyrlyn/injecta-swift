import Injecta
import InjectaTesting
import Testing

protocol Fetching: Sendable {
  func fetch(_ path: String) -> String
}

private struct FakeNetwork: Fetching {
  let reply: @Sendable (String) -> String
  let spy: Spy<String>

  func fetch(_ path: String) -> String {
    spy.record(path)
    return reply(path)
  }
}

@Container
final class TestingGraph: Sendable {
  let realStarts: Spy<String>

  @Provides(.eagerSingleton) func makeNetwork(realStarts: Spy<String>) -> any Fetching {
    realStarts.record("network")
    return FakeNetwork(reply: Stub.returning("production"), spy: Spy())
  }
}

@Test func missingOverrideIsReportedBeforeEagerWork() {
  let starts = Spy<String>()
  do {
    _ = try makeTestContainer(
      overrides: TestingGraph.Overrides(),
      requiring: [.init("network", \.network)]
    ) { TestingGraph(realStarts: starts, overrides: $0) }
    Issue.record("Should not construct the container")
  } catch {
    #expect((error as? MissingTestOverrides)?.names == ["network"])
  }
  #expect(starts.calls.isEmpty)
}

@Test(arguments: ["alpha", "beta"])
func parallelCasesUseTheirOwnStubAndSpy(answer: String) throws {
  let spy = Spy<String>()
  let starts = Spy<String>()
  var overrides = TestingGraph.Overrides()
  overrides.network = FakeNetwork(reply: Stub.returning(answer), spy: spy)
  let graph = try makeTestContainer(
    overrides: overrides,
    requiring: [.init("network", \.network)]
  ) { TestingGraph(realStarts: starts, overrides: $0) }

  #expect(graph.network.fetch("/\(answer)") == answer)
  #expect(spy.calls == ["/\(answer)"])
  #expect(starts.calls.isEmpty)
}

@Test func concurrentCallsAreNotLost() async {
  let spy = Spy<Int>()
  await withTaskGroup(of: Void.self) { group in
    for input in 0..<64 { group.addTask { spy.record(input) } }
  }
  #expect(spy.calls.sorted() == Array(0..<64))
}

private enum FixtureError: Error { case offline }

@Test func throwingStubReturnsTheConfiguredFailure() {
  let stub: @Sendable (Int) throws -> String = Stub.resolving(.failure(FixtureError.offline))
  #expect(throws: FixtureError.offline) { try stub(0) }
}

@MainActor
@Container
final class PreviewTestingGraph {
  @Provides(.transient) func makeLabel() -> String { "production" }
}

@MainActor
@Test func mainActorTransientUsesTheTestFactory() throws {
  var overrides = PreviewTestingGraph.Overrides()
  overrides.label = { "preview" }
  let graph = try makeTestContainer(
    overrides: overrides,
    requiring: [.init("label", \.label)]
  ) { PreviewTestingGraph(overrides: $0) }

  #expect(graph.label == "preview")
}
