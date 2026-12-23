import Injecta
import Testing

/// Not `Sendable`: a container that is not `Sendable` may hold it.
@Injectable
final class MutableStore {
  var count = 0
}

@Container(localOverrides: true)
final class NonSendableGraph {
  @Singleton var store: MutableStore
  @Provides(.singleton) func makeDefault(store: MutableStore) -> Int { store.count }
}

@Suite("QA sweep regressions")
struct RegressionTests {
  @Test func aNonSendableSingletonCompilesInAContainerThatIsNotSendable() {
    let graph = NonSendableGraph()
    graph.store.count = 2
    #expect(graph.store === graph.store)
    var overrides = NonSendableGraph.Overrides()
    let replacement = MutableStore()
    replacement.count = 7
    overrides.store = replacement
    #expect(NonSendableGraph(overrides: overrides).store.count == 7)
  }

  @Test func onlyCheckedOverridesConformToSendable() {
    #expect(isSendable(AppGraph.Overrides.self))
    #expect(!isSendable(NonSendableGraph.Overrides.self))
  }

  @Test func aProviderNamedAfterAKeywordGeneratesAUsableEntry() {
    #expect(NonSendableGraph().default == 0)
  }
}
