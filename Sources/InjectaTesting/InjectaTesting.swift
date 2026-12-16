import Synchronization

/// A named, type-checked requirement on the generated Overrides value of a container.
public struct RequiredOverride<Overrides> {
  public let name: String
  private let isPresent: (Overrides) -> Bool

  public init<Value>(_ name: String, _ field: KeyPath<Overrides, Value?>) {
    self.name = name
    isPresent = { $0[keyPath: field] != nil }
  }

  fileprivate func isMissing(from overrides: Overrides) -> Bool { !isPresent(overrides) }
}

/// Construction is refused before any eager provider runs.
public struct MissingTestOverrides: Error, Equatable, CustomStringConvertible {
  public let names: [String]
  public var description: String { "Missing test overrides: " + names.joined(separator: ", ") }
}

/// Validate only entries named by the test; the ordinary Injecta container stays unchanged.
public func makeTestContainer<Overrides, Container>(
  overrides: Overrides,
  requiring requirements: [RequiredOverride<Overrides>],
  make: (Overrides) throws -> Container
) throws -> Container {
  var missing = Set<String>()
  let names = requirements.filter { $0.isMissing(from: overrides) }
    .map(\.name).filter { missing.insert($0).inserted }
  guard names.isEmpty else { throw MissingTestOverrides(names: names) }
  return try make(overrides)
}

/// Deterministic closure stubs, with no shared state between tests.
public enum Stub {
  public static func returning<Input, Output: Sendable>(
    _ output: Output
  ) -> @Sendable (Input) -> Output {
    { _ in output }
  }

  public static func resolving<Input, Output: Sendable, Failure: Error>(
    _ result: Result<Output, Failure>
  ) -> @Sendable (Input) throws -> Output {
    { _ in try result.get() }
  }
}

/// Per-test, thread-safe recording. Snapshots are ordered by the moment each call is recorded.
public final class Spy<Call: Sendable>: Sendable {
  private let recorded = Mutex<[Call]>([])

  public init() {}
  public var calls: [Call] { recorded.withLock { $0 } }

  public func record(_ call: Call) {
    recorded.withLock { $0.append(call) }
  }
}
