import BenchModel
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
}

registerProviderFactories()
print(NeedleApp(config: benchConfig).handler.checksum)
