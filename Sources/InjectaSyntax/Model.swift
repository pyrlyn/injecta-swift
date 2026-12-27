// What Injecta's attributes mean, read from one declaration's syntax. The macros read one
// declaration at a time; `injecta-check` reads every file of a target and joins the results, so
// both report the same rule with the same words.

import InjectaGraph
import SwiftSyntax

/// A rule broken at `node`. The macros turn it into a diagnostic, `injecta-check` into a
/// `file:line:column: error:` line.
public struct Problem: Error, CustomStringConvertible {
  public enum Severity: Sendable { case error, warning }
  public var message: String
  public var node: Syntax
  public var severity: Severity

  public init(_ message: String, at node: some SyntaxProtocol, severity: Severity = .error) {
    (self.message, self.node, self.severity) = (message, Syntax(node), severity)
  }

  public var description: String { message }
}

/// How a dependency is passed. Everything but `.direct` is resolved later, so the graph does not
/// treat it as an edge.
public enum DependencyWrap: Sendable {
  case direct, lazy, localLazy, factory
}

/// A value a type or a provider needs: the argument label is the name the container must provide.
public struct Dependency {
  public var label: String
  /// The entry's type. For `Lazy<T>`, `LocalLazy<T>` and `() -> T` this is `T`, which is what
  /// the container stores.
  public var type: String
  public var wrap: DependencyWrap
  /// The factory was written `@Sendable () -> T`, so the generated closure is `@Sendable`.
  public var sendableFactory: Bool
  public var node: Syntax

  public init(
    label: String, type: String, node: Syntax, wrap: DependencyWrap = .direct,
    sendableFactory: Bool = false
  ) {
    (self.label, self.type, self.wrap, self.sendableFactory, self.node) =
      (label, type, wrap, sendableFactory, node)
  }

  /// Read later: not a cycle edge and not a captive capture.
  public var deferred: Bool { wrap != .direct }

  /// Whether the generated closure is `@Sendable`, so what it captures must be `Sendable`.
  public var capturesSendably: Bool { wrap == .lazy || sendableFactory }

  /// `Lazy` reads its entry from any isolation, which a global-actor declaration cannot offer.
  /// Reported here because the compiler would point into the macro expansion instead.
  func isolationProblem(in globalActor: String?) -> Problem? {
    guard let globalActor, wrap == .lazy else { return nil }
    return Problem(
      "`Lazy<\(type)>` is read from any isolation, but '\(label)' belongs to @\(globalActor): use "
        + "`LocalLazy<\(type)>`", at: node)
  }
}

/// The attribute names Injecta reacts to, without a module qualifier.
public enum Attribute {
  public static let injectable = "Injectable"
  public static let inject = "Inject"
  public static let container = "Container"
  public static let singleton = "Singleton"
  public static let transient = "Transient"
  public static let forward = "Forward"
  public static let provides = "Provides"
}

extension AttributeListSyntax {
  /// The attribute named `name` (`@Injecta.Singleton` counts as `Singleton`).
  public func attribute(_ name: String) -> AttributeSyntax? {
    for element in self {
      guard case .attribute(let attribute) = element else { continue }
      if attribute.simpleName == name { return attribute }
    }
    return nil
  }

  /// The first global actor among the attributes (`@MainActor`), recognised by the `Actor`
  /// suffix: a macro cannot resolve names, and every global actor in practice follows it.
  public var globalActor: String? {
    for element in self {
      guard case .attribute(let attribute) = element else { continue }
      let name = attribute.attributeName.trimmedDescription
      if name.hasSuffix("Actor") { return name }
    }
    return nil
  }
}

extension PatternBindingListSyntax {
  /// The written type of each binding: its own annotation or, in `let a, b: Int`, the annotation
  /// of the next binding that has one (Swift applies it to the names before it). `nil` when the
  /// type is inferred.
  public var annotatedTypes: [TypeSyntax?] {
    var types: [TypeSyntax?] = []
    var carried: TypeSyntax?
    for binding in reversed() {
      if let type = binding.typeAnnotation?.type {
        carried = type
      } else if binding.initializer != nil || binding.accessorBlock != nil {
        carried = nil
      }
      types.append(binding.typeAnnotation?.type ?? carried)
    }
    return types.reversed()
  }
}

extension AttributeSyntax {
  public var simpleName: String {
    let full = attributeName.trimmedDescription
    return full.split(separator: ".").last.map(String.init) ?? full
  }
}

extension DeclModifierListSyntax {
  /// The access level to repeat on generated members, with its trailing space (`"public "`).
  /// `open` becomes `public`; `private`/`fileprivate` become internal, since generated members
  /// are read from other declarations.
  public var accessPrefix: String {
    for modifier in self {
      switch modifier.name.tokenKind {
      case .keyword(.public), .keyword(.open): return "public "
      case .keyword(.package): return "package "
      default: continue
      }
    }
    return ""
  }

  public func contains(_ keyword: Keyword) -> Bool {
    contains { $0.name.tokenKind == .keyword(keyword) }
  }
}

/// `name` as it can appear in generated code: unchanged when written in backticks already,
/// in backticks when it is a keyword (`default`, `repeat`), otherwise unchanged.
public func escapedIdentifier(_ name: String) -> String {
  guard !name.hasPrefix("`") else { return name }
  let keywords: Set<String> = [
    "associatedtype", "borrowing", "case", "catch", "class", "consuming", "continue", "default",
    "defer", "deinit", "do", "else", "enum", "extension", "fallthrough", "false", "fileprivate",
    "for", "func", "guard", "if", "import", "in", "init", "inout", "internal", "is", "let", "nil",
    "operator", "private", "protocol", "public", "repeat", "rethrows", "return", "self", "Self",
    "static", "struct", "subscript", "super", "switch", "throw", "throws", "true", "try", "type",
    "typealias", "var", "where", "while", "as", "break", "Any",
  ]
  return keywords.contains(name) ? "`" + name + "`" : name
}

/// `name` without the backticks of a raw identifier, for building a new identifier from it.
public func bareIdentifier(_ name: String) -> String {
  name.hasPrefix("`") && name.hasSuffix("`") ? String(name.dropFirst().dropLast()) : name
}

public func lowerFirst(_ text: some StringProtocol) -> String {
  text.prefix(1).lowercased() + text.dropFirst()
}
