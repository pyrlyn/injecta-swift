import Injecta
import Testing

private final class Mutable { var count = 0 }

// Overload resolution answers "is this Sendable" at compile time: the constrained overload wins
// only when the conformance exists. A lost or over-broad conformance flips the answer.
private func isSendable<T: Sendable>(_: T.Type) -> Bool { true }
private func isSendable<T>(_: T.Type) -> Bool { false }

@MainActor
@Injectable
final class SidebarModel {
  let settings: LocalLazy<SettingsModel>
  init(settings: LocalLazy<SettingsModel>) { self.settings = settings }
}

@MainActor
@Container
final class LocalLazyGraph {
  let logger: any Logger
  @Singleton var settings: SettingsModel
  @Singleton var sidebar: SidebarModel
  @Provides(.singleton) func makeTitle(settings: LocalLazy<SettingsModel>) -> String { settings.value.title }
}

@Suite("Lazy")
struct LazyTests {
  @Test func lazyIsSendableOnlyWhenItsValueIs() {
    #expect(isSendable(Lazy<Int>.self))
    #expect(!isSendable(Lazy<Mutable>.self))
  }

  @Test func concurrentFirstReadsBuildTheValueOnce() async {
    let counter = Counter()
    let lazy = Lazy { counter.bump() }
    let values = await withTaskGroup(of: Int.self) { group in
      for _ in 0..<64 { group.addTask { lazy.value } }
      return await group.reduce(into: Set<Int>()) { $0.insert($1) }
    }
    #expect(values == [1])
    #expect(counter.count == 1)
  }

  @Test func localLazyKeepsANonSendableValue() {
    let lazy = LocalLazy { Mutable() }
    lazy.value.count += 1
    #expect(lazy.value.count == 1)
  }

  @MainActor
  @Test func aMainActorContainerPassesLocalLazy() {
    let graph = LocalLazyGraph(logger: ConsoleLogger(level: 1))
    #expect(graph.sidebar.settings.value === graph.settings)
    #expect(graph.title == "Settings")
    #expect(LocalLazyGraph.injectaGraph.node(named: "sidebar")?.deferred == ["settings"])
  }
}
