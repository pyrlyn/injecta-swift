#!/bin/sh
# Build phase of the InjectaSwift pod: builds the macro plugin and `injecta-check` for the host with
# SwiftPM and puts them where the xcconfigs in InjectaSwift.podspec look for them.
set -eu

# Shared by every platform and configuration, so swift-syntax is built once per build directory.
scratch="${PODS_BUILD_DIR}/InjectaSwiftPackage"
tools="${PODS_CONFIGURATION_BUILD_DIR}/InjectaSwiftTools"

# Xcode exports the app's SDK and build settings; inherited, they would make SwiftPM target the
# device instead of this Mac.
swift_build() {
  env -i PATH="$PATH" HOME="$HOME" ${DEVELOPER_DIR:+DEVELOPER_DIR="$DEVELOPER_DIR"} \
    xcrun --sdk macosx swift build --configuration release \
    --package-path "$PODS_TARGET_SRCROOT" --scratch-path "$scratch" \
    --disable-automatic-resolution "$@"
}

# The macro target has no product of its own (`--product InjectaMacros` fails in Swift 6.4);
# building the library builds it.
swift_build --product Injecta
swift_build --product injecta-check
bin="$(swift_build --show-bin-path)"

mkdir -p "$tools"
cp -f "$bin/InjectaMacros" "$bin/injecta-check" "$tools/"
