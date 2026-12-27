// The GitHub Actions workflows of injecta-swift. `.github/workflows/<name>.yml` is generated from
// `workflows.<name>` by `mise run ci:gen`; `mise run ci:check` (also run by the ci-config job) fails when
// the two differ. Edit this file, never the YAML.
//
// Build and test on the toolchains this package is developed with.
// macOS: the `xcode-27` runner. `macos-latest` is the macOS 26 image and ships Xcode 26, not 27.
// Linux: the official Swift 6.4.4 image (Ubuntu 24.04). `swift test` includes DocsTests,
// which fails when llms.txt or llms-full.txt drift from GUIDE.md and AGENTS.md.
//
// Order of CI: the check of the generated workflows, then Linux, then macOS. A failed job stops the
// rest. A pull request starts CI once, when it is opened or marked ready for review; drafts and later
// pushes start nothing. Comment `/ci` or `run ci` on the pull request to run it for the last commit
// (ci-command.cue). GitHub does not count such a run on the pull request, so `manual-result`
// copies its result to the commit.
package ci

import (
	"github.com/pyrlyn/ci/pipeline"
	shared "github.com/pyrlyn/ci/steps"
)

// The build and test steps shared by every Swift job.
_swiftSteps: [
	{uses: shared.#Actions.checkout.ref},
	{
		name: "Toolchain"
		run:  "swift --version"
	},
	{
		name: "Build"
		run:  "swift build"
	},
	{
		name: "Test"
		run:  "swift test"
	},
]

workflows: ci: {
	name: "CI"
	on: {
		push: branches:      ["main"]
		pull_request: types: pipeline.#PullRequestTypes
		workflow_dispatch: {}
	}
	permissions: contents: "read"
	// A push gets its own group, so every commit on main gets a run.
	concurrency: pipeline.#Concurrency & {#push: "sha", "cancel-in-progress": "${{ github.event_name != 'push' }}"}
	jobs: {
		"ci-config": pipeline.#Generated & {name: "ci-config"}
		macos: {
			name:      "macOS (Xcode 27)"
			needs:     "linux"
			"runs-on": "xcode-27"
			steps: [
				{uses: shared.#Actions.checkout.ref},
				{
					name: "Toolchain"
					run:  "xcodebuild -version && swift --version"
				},
				{
					name: "Build"
					run:  "swift build"
				},
				{
					name: "Test"
					run:  "swift test"
				},
				{
					name: "Needle generator (Homebrew)"
					run:  "brew install needle && needle version"
				},
				{
					name: "Needle generated code is up to date"
					run:  "./Benchmarks/needle-generate.sh --check"
				},
				{
					name: "Build benchmarks"
					run:  "swift build --package-path Benchmarks"
				},
			]
		}
		linux: {
			name:      "Linux (Swift 6.4)"
			needs:     "ci-config"
			"runs-on": "ubuntu-latest"
			container: "swift:6.4.4-noble"
			steps: [
				{uses: shared.#Actions.checkout.ref},
				{
					name: "Toolchain"
					run:  "swift --version"
				},
				{
					name: "Build"
					run:  "swift build"
				},
				{
					name: "Test"
					run:  "swift test"
				},
				{
					// The Needle generator has no Linux build; the generated Needle code is committed.
					// Resolver 1.5.1 does not compile on Linux (pthread_mutexattr_settype takes Int32 there),
					// so the Resolver targets (di-bench, size-resolver) are built on macOS only.
					name: "Build benchmarks"
					run:  "for product in size-manual size-injecta size-factory size-swinject size-dependencies size-needle; do swift build --package-path Benchmarks --product \"$product\" || exit 1; done"
				},
			]
		}
		"manual-result": pipeline.#ManualResult & {needs: ["ci-config", "linux", "macos"]}
	}
}

workflows: compatibility: {
	name: "Older Swift compatibility"
	on: workflow_dispatch: {}
	permissions: contents: "read"
	jobs: linux: {
		name:      "Linux (Swift ${{ matrix.swift }})"
		"runs-on": "ubuntu-latest"
		strategy: {
			"fail-fast": false
			matrix: swift: ["6.2.4", "6.3.3"]
		}
		container: "swift:${{ matrix.swift }}-noble"
		steps:     _swiftSteps
	}
}
