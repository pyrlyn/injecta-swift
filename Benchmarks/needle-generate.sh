#!/bin/sh
# Regenerates the Needle provider code committed in Sources/di-bench/NeedleGenerated.swift and
# Sources/size-needle/NeedleGenerated.swift with the Needle generator (brew install needle).
# The generated files are committed because the generator is not available through SwiftPM and
# has no Linux build, so Linux builds compile the committed output.
# --check regenerates into a temporary directory and fails if a committed file differs (CI).
set -eu
cd "$(dirname "$0")"
if ! command -v needle >/dev/null 2>&1; then
  echo "needle generator not found: brew install needle" >&2
  exit 1
fi
check=0
[ "${1:-}" = "--check" ] && check=1
status=0
tmp=$(mktemp -d)
for dir in Sources/di-bench Sources/size-needle; do
  if [ "$check" = 1 ]; then
    needle generate "$tmp/NeedleGenerated.swift" "$dir" >/dev/null
    if ! diff -u "$dir/NeedleGenerated.swift" "$tmp/NeedleGenerated.swift"; then
      echo "$dir/NeedleGenerated.swift is stale; run Benchmarks/needle-generate.sh" >&2
      status=1
    fi
  else
    needle generate "$dir/NeedleGenerated.swift" "$dir"
  fi
done
rm -rf "$tmp"
exit "$status"
