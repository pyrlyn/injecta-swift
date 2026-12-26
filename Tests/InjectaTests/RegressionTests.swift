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

/// `overrides` is not an init parameter here, so the generated `init` has no second one.
@Container
final class OverridesConstantGraph {
  let overrides: Int = 3
  @Provides(.singleton) func makeTwice(overrides: Int) -> Int { overrides * 2 }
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

  @Test func onlyCheckedOverridesConformToSendable() {
    #expect(isSendable(AppGraph.Overrides.self))
    #expect(!isSendable(NonSendableGraph.Overrides.self))
  }

  @Test func aProviderNamedAfterAKeywordGeneratesAUsableEntry() {
    #expect(NonSendableGraph().default == 0)
  }

  @Test func aConstantNamedOverridesDoesNotCollideWithTheInit() {
    #expect(OverridesConstantGraph().twice == 6)
  }
}
