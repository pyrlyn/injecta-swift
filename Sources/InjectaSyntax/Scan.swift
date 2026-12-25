// Every Injecta declaration in a set of files, for `injecta-check`: the whole-target view a
// macro cannot have.

import InjectaGraph
import SwiftSyntax

/// What one target declares.
public struct TargetScan {
  public struct Located<Value> {
    public var value: Value
    public var file: String
    public var converter: SourceLocationConverter
  }

  /// Keyed by the type's qualified name (`M2.Repo`), so nested types that share a simple name
  /// stay apart.
  public var injectables: [String: Located<InjectableModel>] = [:]
  public var containers: [Located<ContainerModel>] = []

  public init() {}

  /// Adds the declarations of one parsed file.
  public mutating func add(_ tree: SourceFileSyntax, file: String) {
    let converter = SourceLocationConverter(fileName: file, tree: tree)
    let visitor = DeclarationVisitor(viewMode: .sourceAccurate)
    visitor.walk(tree)
    for (decl, path) in visitor.injectables {
      if let model = InjectableReader.read(decl).0 {
        injectables[path] = Located(value: model, file: file, converter: converter)
      }
    }
    for decl in visitor.containers {
      if let model = ContainerReader.read(decl).0 {
        containers.append(Located(value: model, file: file, converter: converter))
      }
    }
  }

  /// The needs of an auto-wired type, when this target declares it. `Module.Type` matches `Type`,
  /// and a nested type matches by the trailing components of its qualified name (`M2.Repo`).
  /// A simple name that several nested types share is ambiguous and matches none of them.
  /// Deferred needs (`Lazy<T>`, `() -> T`) are listed apart from the edges.
  public func needs(of type: String) -> (edges: [String], deferred: [String])? {
    let written = type.split(separator: ".").map(String.init)
    var candidates = injectables.filter { key, _ in
      let declared = key.split(separator: ".").map(String.init)
      if declared.count >= written.count {
        return Array(declared.suffix(written.count)) == written
      }
      // The written name carries a module (or other) prefix the declaration does not have.
      return Array(written.suffix(declared.count)) == declared
    }
    if candidates.count > 1, let exact = injectables[type] {
      candidates = [type: exact]
    }
    guard candidates.count == 1, let dependencies = candidates.values.first?.value.dependencies
    else { return nil }
    return (
      edges: dependencies.filter { !$0.deferred }.map(\.label),
      deferred: dependencies.filter(\.deferred).map(\.label))
  }

  /// One diagnostic line per problem only the whole target reveals (the macro already reports
  /// the rest): `path:line:column: error: injecta: message`.
  public func diagnostics() -> [(line: String, isError: Bool)] {
    var lines: [(String, Bool)] = []
    for container in containers {
      let local = Set(container.value.problems().map(key))
      for problem in container.value.problems(autoWired: needs(of:)) where !local.contains(key(problem)) {
        let location = problem.node.startLocation(converter: container.converter)
        let severity = problem.severity == .error ? "error" : "warning"
        lines.append((
          "\(container.file):\(location.line):\(location.column): \(severity): injecta: "
            + "\(container.value.name): \(problem.message)",
          problem.severity == .error
        ))
      }
    }
    return lines
  }

  /// The `Needs` conformance of every auto-wired type, one line each: what `@Container` cannot
  /// add itself. A `@MainActor` container gets an isolated conformance (SE-0470).
  public func conformances() -> [String] {
    var lines: [String] = []
    for container in containers {
      let isolation = container.value.globalActor.map { "@\($0) " } ?? ""
      var seen: Set<String> = []
      for entry in container.value.entries where entry.isAutoWired && seen.insert(entry.type).inserted {
        lines.append("extension \(container.value.name): \(isolation)\(entry.type).Needs {}")
      }
    }
    return lines
  }

  private func key(_ problem: Problem) -> String {
    "\(problem.node.position.utf8Offset):\(problem.message)"
  }
}

private final class DeclarationVisitor: SyntaxVisitor {
  /// Each injectable with its qualified name (`Outer.Inner`).
  var injectables: [(decl: any DeclGroupSyntax, path: String)] = []
  var containers: [any DeclGroupSyntax] = []
  private var scope: [String] = []

  private func sort(_ decl: some DeclGroupSyntax, name: TokenSyntax) {
    if decl.attributes.attribute(Attribute.injectable) != nil {
      let path = (scope + [name.trimmedDescription]).joined(separator: ".")
      injectables.append((decl, path))
    }
    if decl.attributes.attribute(Attribute.container) != nil { containers.append(decl) }
  }

  private func enter(_ name: some StringProtocol) -> SyntaxVisitorContinueKind {
    scope.append(String(name))
    return .visitChildren
  }

  override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
    sort(node, name: node.name)
    return enter(node.name.trimmedDescription)
  }
  override func visitPost(_ node: StructDeclSyntax) { scope.removeLast() }

  override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
    sort(node, name: node.name)
    return enter(node.name.trimmedDescription)
  }
  override func visitPost(_ node: ClassDeclSyntax) { scope.removeLast() }

  override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
    sort(node, name: node.name)
    return enter(node.name.trimmedDescription)
  }
  override func visitPost(_ node: ActorDeclSyntax) { scope.removeLast() }

  override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
    enter(node.name.trimmedDescription)
  }
  override func visitPost(_ node: EnumDeclSyntax) { scope.removeLast() }

  override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
    enter(node.extendedType.trimmedDescription)
  }
  override func visitPost(_ node: ExtensionDeclSyntax) { scope.removeLast() }
}
