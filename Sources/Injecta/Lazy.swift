// A dependency read on first use. Holding `Lazy<T>` (or `() -> T`) instead of `T` is how a
// singleton escapes a captive transient and how two entries break a cycle: the graph does not
// count either as an edge. Do not read `.value` from the initializer that received it;
// that re-enters the singleton cell while it is still being built.
//
// Two types, so the compiler checks which isolation may read the value: `Lazy` can be shared and
// its factory is `@Sendable`; `LocalLazy` stays where it was made and takes any factory.

/// A value built on first read and then kept, readable from any isolation.
///
/// The cell is the same `Once` a singleton uses, so the first read is safe from several tasks at
/// once. `Lazy` is `Sendable` exactly when `Value` is, and its factory is `@Sendable`, so the
/// container it reads from must be `Sendable` and not isolated to a global actor. In a
/// `@MainActor` (or non-`Sendable`) container use `LocalLazy`.
public struct Lazy<Value> {
  fileprivate final class Cell {
    let once = Once<Value>()
    let make: @Sendable () -> Value

    init(_ make: @escaping @Sendable () -> Value) { self.make = make }
  }

  private let cell: Cell

  public init(_ make: @escaping @Sendable () -> Value) {
    cell = Cell(make)
  }

  /// The value, built the first time this is read.
  public var value: Value { cell.once.get(cell.make) }
}

extension Lazy: Sendable where Value: Sendable {}
extension Lazy.Cell: Sendable where Value: Sendable {}

/// A value built on first read and then kept, readable only in the isolation that holds it.
///
/// Never `Sendable`, so its factory may be isolated (the entries of a `@MainActor` container) and
/// `Value` need not be `Sendable`. The compiler rejects passing it to another isolation.
public struct LocalLazy<Value> {
  private final class Cell {
    let once = Once<Value>()
    let make: () -> Value

    init(_ make: @escaping () -> Value) { self.make = make }
  }

  private let cell: Cell

  public init(_ make: @escaping () -> Value) {
    cell = Cell(make)
  }

  /// The value, built the first time this is read.
  public var value: Value { cell.once.get(cell.make) }
}

@available(*, unavailable, message: "LocalLazy stays in one isolation; use Lazy to share a value")
extension LocalLazy: Sendable {}
