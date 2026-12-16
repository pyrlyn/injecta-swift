# Keep in step with Package.swift: the platforms, and `version`, which must equal the git tag SwiftPM
# resolves. The pod is named after the repository; the module is `Injecta`, as in SwiftPM.
Pod::Spec.new do |s|
  s.name = 'InjectaSwift'
  s.module_name = 'Injecta'
  s.version = '0.1.0'
  s.summary = 'Compile-time dependency injection for Swift: macros, graph checks, near hand-written speed.'
  s.description = <<-DESC
    Declare a container with @Container and mark the types it builds @Injectable. Macros write the
    wiring as ordinary initializer calls; a checker reports missing entries, cycles and captive
    dependencies at compile time. There is no registry on the resolve path.
  DESC
  s.homepage = 'https://github.com/pyrlyn/injecta-swift'
  s.license = { :type => 'All rights reserved', :text => 'Copyright 2026 pyrlyn. No license has been granted yet.' }
  s.author = 'pyrlyn'
  s.source = { :git => 'https://github.com/pyrlyn/injecta-swift.git', :tag => s.version.to_s }

  s.swift_versions = ['6.0']
  s.osx.deployment_target = '15.0'
  s.ios.deployment_target = '18.0'
  s.tvos.deployment_target = '18.0'
  s.watchos.deployment_target = '11.0'
  s.visionos.deployment_target = '2.0'

  # One module: a pod cannot contain two, so `InjectaGraph` is compiled into `Injecta`.
  s.source_files = 'Sources/{Injecta,InjectaGraph}/**/*.swift'

  # CocoaPods cannot build macros, so the pod builds them with SwiftPM, which needs the whole
  # package: it refuses a manifest whose targets (tests included) are missing on disk.
  s.preserve_paths = 'Package.swift', 'Package.resolved', 'Sources/**/*', 'Plugins/**/*', 'Tests/**/*', 'CocoaPods/*'
  tools = '${PODS_CONFIGURATION_BUILD_DIR}/InjectaSwiftTools'
  s.script_phase = {
    :name => 'Build Injecta macros',
    :script => '"${PODS_TARGET_SRCROOT}/CocoaPods/build-tools.sh"',
    :execution_position => :before_compile,
    :input_files => ['Sources', 'Package.swift', 'Package.resolved'].map { |path| "${PODS_TARGET_SRCROOT}/#{path}" },
    :output_files => ["#{tools}/InjectaMacros", "#{tools}/injecta-check"],
  }
  load_macros = { 'OTHER_SWIFT_FLAGS' => "$(inherited) -load-plugin-executable \"#{tools}/InjectaMacros#InjectaMacros\"" }
  s.user_target_xcconfig = load_macros
  s.pod_target_xcconfig = load_macros.merge(
    # SwiftPM writes outside the phase's declared outputs (its scratch directory and caches).
    'ENABLE_USER_SCRIPT_SANDBOXING' => 'NO',
    # `Sources` is a directory: without this only its own timestamp would count as a change.
    'USE_RECURSIVE_SCRIPT_INPUTS_IN_SCRIPT_PHASES' => 'YES'
  )

  # The tests that need no build-tool plugin: they prove the macros load and expand in a pod.
  s.test_spec 'Tests' do |tests|
    tests.source_files = 'Tests/InjectaNoPluginTests/**/*.swift'
    # A debug expansion checks `self is Type.Needs`, and the compiler warns when the conformance is
    # visible. `pod lib lint` counts that as a failure.
    tests.pod_target_xcconfig = { 'SWIFT_SUPPRESS_WARNINGS' => 'YES' }
  end
end
