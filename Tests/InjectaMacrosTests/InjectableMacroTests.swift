import InjectaMacros
import SwiftSyntaxMacros
import SwiftSyntaxMacrosTestSupport
import XCTest

let macros: [String: Macro.Type] = [
  "Injectable": InjectableMacro.self,
  "Inject": InjectMacro.self,
  "Container": ContainerMacro.self,
  "Singleton": SingletonMacro.self,
  "Transient": TransientMacro.self,
  "Forward": ForwardMacro.self,
  "Provides": ProvidesMacro.self,
]

final class InjectableMacroTests: XCTestCase {
  func testAnOptionalVarIsNotANeedOfTheMemberwiseInitializer() {
    let expanded = expand(
      """
      @Injectable
      struct Screen {
        let store: Store
        var delegate: (any ScreenDelegate)?
        var tracker: Tracker!
        let title: String?
      }
      """
    ).filter { !$0.isWhitespace }
    XCTAssertTrue(expanded.contains("injectaDependencies:[String]=[\"store\",\"title\"]"), expanded)
    XCTAssertTrue(expanded.contains("self.init(store:needs.store,title:needs.title)"), expanded)
    XCTAssertFalse(expanded.contains("delegate:(anyScreenDelegate)?{get}"), expanded)
  }

  func testOneAnnotationForSeveralPropertiesCoversEachOfThem() {
    let expanded = expand(
      """
      @Injectable
      struct Pair {
        let first, second: Store
      }
      """
    ).filter { !$0.isWhitespace }
    XCTAssertTrue(expanded.contains("injectaDependencies:[String]=[\"first\",\"second\"]"), expanded)
    XCTAssertTrue(expanded.contains("varfirst:Store{get}"), expanded)
  }

  func testAKeywordLabelIsEscapedInTheNeedsProtocol() {
    let expanded = expand(
      """
      @Injectable
      struct Screen {
        init(default: Store) {}
      }
      """
    ).filter { !$0.isWhitespace }
    XCTAssertTrue(expanded.contains("var`default`:Store{get}"), expanded)
    XCTAssertTrue(expanded.contains("injectaDependencies:[String]=[\"default\"]"), expanded)
    XCTAssertTrue(expanded.contains("self.init(default:needs.default)"), expanded)
  }

  func testAStructUsesItsMemberwiseInitializerWithoutDefaultedProperties() {
    assertExpansion(
      """
      @Injectable
      public struct Repo {
        let db: Database
        var retries = 3
      }
      """,
      """
        public struct Repo {
          let db: Database
          var retries = 3
        }

        extension Repo: Injecta.Injectable {
          /// What the container must provide to build `Repo`. A container conforms
          /// through `@Container`; a missing entry is a "does not conform to `Needs`" error.
          public protocol Needs {
            var db: Database { get }
          }

          public static let injectaDependencies: [String] = ["db"]

          public static let injectaDeferred: [String] = []

          public init(injecting needs: some Needs) {
            self.init(db: needs.db)
          }
        }
        """)
  }

  func testAMainActorClassUsesTheMarkedInitializerAndANonisolatedLabelList() {
    assertExpansion(
      """
      @MainActor @Injectable
      final class Store {
        @Inject init(client: any Client, cwd: String, locale: Locale = .current) {}
        init() {}
      }
      """,
      """
        @MainActor
        final class Store {
          init(client: any Client, cwd: String, locale: Locale = .current) {}
          init() {}
        }

        extension Store: Injecta.Injectable {
          /// What the container must provide to build `Store`. A container conforms
          /// through `@Container`; a missing entry is a "does not conform to `Needs`" error.
          protocol Needs {
            var client: any Client { get }
            var cwd: String { get }
          }

          nonisolated static let injectaDependencies: [String] = ["client", "cwd"]

          nonisolated static let injectaDeferred: [String] = []

          convenience init(injecting needs: some Needs) {
            self.init(client: needs.client, cwd: needs.cwd)
          }
        }
        """)
  }

  func testLazyAndFactoryParametersAreWrappedAndNotEdges() {
    assertExpansion(
      """
      @Injectable
      final class Cache {
        init(clock: @escaping @Sendable () -> Clock, later: Lazy<Clock>, name: String) {}
      }
      """,
      """
        final class Cache {
          init(clock: @escaping @Sendable () -> Clock, later: Lazy<Clock>, name: String) {}
        }

        extension Cache: Injecta.Injectable {
          /// What the container must provide to build `Cache`. A container conforms
          /// through `@Container`; a missing entry is a "does not conform to `Needs`" error.
          protocol Needs: Sendable {
            var clock: Clock { get }
            var later: Clock { get }
            var name: String { get }
          }

          static let injectaDependencies: [String] = ["name"]

          static let injectaDeferred: [String] = ["clock", "later"]

          convenience init<Source: Needs & Sendable>(injecting needs: Source) {
            self.init(clock: { @Sendable in needs.clock }, later: Injecta.Lazy { needs.later }, name: needs.name)
          }
        }
        """)
  }

  func testLazyAloneRequiresASendableSource() {
    let expanded = expand("@Injectable final class Left { init(right: Lazy<Right>) {} }")
    XCTAssertTrue(expanded.contains("protocol Needs: Sendable"), expanded)
    XCTAssertTrue(expanded.contains("<Source: Needs & Sendable>(injecting needs: Source)"), expanded)
  }

  func testLocalLazyIsDeferredWithoutASendableSource() {
    let expanded = expand(
      "@MainActor @Injectable final class Holder { init(model: LocalLazy<Model>) {} }")
    let squeezed = expanded.filter { !$0.isWhitespace }
    XCTAssertTrue(squeezed.contains("self.init(model:Injecta.LocalLazy{needs.model})"), expanded)
    XCTAssertTrue(squeezed.contains("varmodel:Model{get}"), expanded)
    XCTAssertTrue(expanded.contains("injectaDeferred: [String] = [\"model\"]"), expanded)
    XCTAssertFalse(expanded.contains("Needs: Sendable"), expanded)
  }

  func testLazyInAGlobalActorTypeIsAnError() {
    XCTAssertEqual(
      expandDiagnostics("@MainActor @Injectable final class Holder { init(model: Lazy<Model>) {} }"),
      ["`Lazy<Model>` is read from any isolation, but 'model' belongs to @MainActor: use `LocalLazy<Model>`"])
  }

  func testTwoUnmarkedInitializersAreAnError() {
    assertMacroExpansion(
      """
      @Injectable
      final class Store {
        init(a: Int) {}
        init(b: Int) {}
      }
      """,
      expandedSource: """
        final class Store {
          init(a: Int) {}
          init(b: Int) {}
        }
        """,
      diagnostics: [
        DiagnosticSpec(
          message: "this type has 2 initializers; mark the one the container calls with @Inject",
          line: 2, column: 19)
      ],
      macros: macros, indentationWidth: .spaces(2))
  }

  func testAThrowingInitializerAndAnUnlabeledParameterAreErrors() {
    assertMacroExpansion(
      """
      @Injectable
      struct Client {
        init(_ url: String) throws {}
      }
      """,
      expandedSource: """
        struct Client {
          init(_ url: String) throws {}
        }
        """,
      diagnostics: [
        DiagnosticSpec(
          message: "an injected initializer cannot be async or throw: build the value first and pass it to the container's init as an input",
          line: 3, column: 23),
        DiagnosticSpec(
          message: "an injected parameter needs an argument label: the label is the container entry it is read from",
          line: 3, column: 8),
      ],
      macros: macros, indentationWidth: .spaces(2))
  }
}
