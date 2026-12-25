import Injecta
import Testing

/// Not `Sendable`: a container that is not `Sendable` may hold it.
@Injectable
final class MutableStore {
  var count = 0
}

@Container
final class NonSendableGraph {
  @Singleton var store: MutableStore
  @Provides(.singleton) func makeDefault(store: MutableStore) -> Int { store.count }
}

@Suite("QA sweep regressions")
struct RegressionTests {
  @Test func aNonSendableSingletonCompilesInAContainerThatIsNotSendable() {
    let graph = NonSendableGraph()
    graph.store.count = 2
    let first = graph.store
    let second = graph.store
    #expect(first === second)
    var overrides = NonSendableGraph.Overrides()
    let replacement = MutableStore()
    replacement.count = 7
    overrides.store = replacement
    #expect(NonSendableGraph(overrides: overrides).store.count == 7)
  }

  @Test func aProviderNamedAfterAKeywordGeneratesAUsableEntry() {
    #expect(NonSendableGraph().default == 0)
  }
}
