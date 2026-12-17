#!/bin/bash
# check.sh OUTPUT.swift SOURCE_DIRECTORY... : what `InjectaCheckPlugin` does in SwiftPM, as a script
# phase of a CocoaPods app target (GUIDE.md, "CocoaPods"). OUTPUT.swift must be in the target.
set -euo pipefail

if [ "$#" -lt 2 ]; then
  echo "error: injecta: usage: check.sh OUTPUT.swift SOURCE_DIRECTORY..." >&2
  exit 2
fi
output="$1"
shift

# An array, not xargs: the checker must see every file in one run, and xargs may split the list.
files=()
while IFS= read -r -d '' file; do
  files+=("$file")
done < <(find "$@" -name Pods -prune -o -type f -name '*.swift' ! -path "$output" -print0 | sort -z)
if [ "${#files[@]}" -eq 0 ]; then
  echo "error: injecta: no Swift files in: $*" >&2
  exit 2
fi

"${PODS_CONFIGURATION_BUILD_DIR}/InjectaSwiftTools/injecta-check" "$output" "${files[@]}"
