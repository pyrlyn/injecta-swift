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
// (workflows."ci-command"). GitHub does not count such a run on the pull request, so `manual-result`
// copies its result to the commit.
package ci

// Third-party actions of the build jobs stay on the major-version tags they used before the CUE migration,
// so the generated workflows keep the same behaviour. The ci-config job pins by commit, as in cox and cargo-slim.
_checkout: "actions/checkout@v4"
_actions: {
	checkout: "actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1" // v7.0.1
	mise:     "jdx/mise-action@7e2b3c3d1450331892809a84e22e30e3f52c1e92"  // v5.5.0
}

// The shared workflows of pyrlyn/ci for the comment command and the result of a manual run.
_shared: {
	command: "pyrlyn/ci/.github/workflows/ci-command.yml@\(_sharedCommit)"
	report:  "pyrlyn/ci/.github/workflows/ci-report.yml@\(_sharedCommit)"
}
_sharedCommit: "6ef9d2e4bb1b1e1bcd3b33fad962d0de7e29d106"

// The build and test steps shared by every Swift job.
_swiftSteps: [
	{uses: _checkout},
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
		pull_request: types: ["opened", "reopened", "ready_for_review"]
		workflow_dispatch: {}
	}
	permissions: contents: "read"
	// A push gets its own group, so every commit on main gets a run. A pull request and the manual runs
	// on its branch share a group, so a new run replaces the old one.
	concurrency: {
		group:                "ci-${{ github.event_name == 'push' && github.sha || github.event.pull_request.head.label || format('{0}:{1}', github.repository_owner, github.ref_name) }}"
		"cancel-in-progress": "${{ github.event_name != 'push' }}"
	}
	jobs: {
		"ci-config": {
			name:      "ci-config"
			if:        "github.event_name != 'pull_request' || !github.event.pull_request.draft"
			"runs-on": "ubuntu-latest"
			steps: [
				{uses: _actions.checkout},
				{
					name: "Install the tools pinned in mise.toml"
					uses: _actions.mise
				},
				{
					name: "Check that the generated workflows are current"
					run:  "mise run ci:check"
				},
				{
					name: "Test the workflow generator"
					run:  "mise run ci:test-gen"
				},
			]
		}
		macos: {
			name:      "macOS (Xcode 27)"
			needs:     "linux"
			"runs-on": "xcode-27"
			steps: [
				{uses: _checkout},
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
				{uses: _checkout},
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
		"manual-result": {
			name:  "manual result"
			needs: ["ci-config", "linux", "macos"]
			if:    "always() && github.event_name == 'workflow_dispatch'"
			permissions: statuses: "write"
			uses: _shared.report
			with: needs: "${{ toJSON(needs) }}"
		}
	}
}

// Comment `/ci`, `run ci` or `запусти ci` on a pull request to run ci.yml for its last commit. Needs
// write access to the repository. GitHub starts this workflow from the default branch. The shared
// workflow checks the author's access and never runs code of the pull request.
workflows: "ci-command": {
	name: "CI command"
	on: issue_comment: types: ["created"]
	permissions: {}
	// One group per comment, so that a later comment never drops the command.
	concurrency: {
		group:                "ci-command-${{ github.event.comment.id }}"
		"cancel-in-progress": true
	}
	jobs: command: {
		permissions: {
			actions:         "write"
			contents:        "read"
			"pull-requests": "write"
			statuses:        "write"
		}
		uses: _shared.command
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
