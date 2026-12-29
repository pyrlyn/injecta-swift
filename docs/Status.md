---
title: Status
release_status: in-development
tags:
  - injecta-swift
  - status
---

> [!WARNING]
> **In development.** This project has no stable release yet.

# Installation

The available integration is source-based, directly from [GitHub](https://github.com/pyrlyn/injecta-swift).
There is no tagged release yet; `main` is an experimental, moving branch. Pin a reviewed commit for
reproducible builds.

Swift Package Manager:

```swift
dependencies: [
  .package(url: "https://github.com/pyrlyn/injecta-swift.git", branch: "main")
],
targets: [
  .target(
    name: "App",
    dependencies: [.product(name: "Injecta", package: "injecta-swift")],
    plugins: [.plugin(name: "InjectaCheckPlugin", package: "injecta-swift")]
  )
]
```

CocoaPods (the pod is `InjectaSwift`, the module is `Injecta`; it is not on the CocoaPods trunk):

```ruby
pod 'InjectaSwift', :git => 'https://github.com/pyrlyn/injecta-swift.git', :branch => 'main'
```

The pod builds its macros from source with SwiftPM during the first build, so that build needs
network access. CocoaPods has no build-tool plugins: [GUIDE.md](https://github.com/pyrlyn/injecta-swift/blob/main/GUIDE.md) ("CocoaPods") shows the
script phase that replaces `InjectaCheckPlugin`.
