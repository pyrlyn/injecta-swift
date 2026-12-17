// MARK: - Needle 0.25 (Uber): compile-time DI. A root component exposes singletons through
// `shared { }` (cached per component, guarded by a lock) and transients as plain computed
// properties that build a new value on every access. The generator writes
// `NeedleGenerated.swift` (committed), which registers the component's dependency provider;
// `registerProviderFactories()` must run before the first component is created.

import NeedleFoundation

final class NeedleApp: BootstrapComponent {
  let config: Config
  init(config: Config) {
    self.config = config
    super.init()
  }

  var logger: any Logger { shared { ConsoleLogger(level: 2) } }
  var db: Database { shared { Database(config: config, logger: logger) } }
  var cache: Cache { shared { Cache(config: config) } }
  var repo: UserRepo { UserRepo(db: db, logger: logger) }
  var service: UserService { UserService(repo: repo, cache: cache, logger: logger) }
  var handler: Handler { Handler(service: service, config: config) }

  var l0: L0 { L0(config: config) }
  var l1: L1 { L1(l0: l0) }
  var l2: L2 { L2(l1: l1) }
  var l3: L3 { L3(l2: l2) }
  var l4: L4 { L4(l3: l3) }
  var l5: L5 { L5(l4: l4) }
  var l6: L6 { L6(l5: l5) }
  var l7: L7 { L7(l6: l6) }
  var l8: L8 { L8(l7: l7) }
  var l9: L9 { L9(l8: l8) }
  var l10: L10 { L10(l9: l9) }
}
