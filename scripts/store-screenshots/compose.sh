#!/bin/zsh
#
# Draws the App Store frames from captured screens.
#
#   scripts/store-screenshots/compose.sh <captures-dir> <output-dir> [folder ...]
#
# Compiled for Mac Catalyst together with the app's own stamp, postmark and
# palette files, so those are the app's drawing, not a copy of it.

set -euo pipefail
here=${0:A:h}
app=${here:h:h}/StayInTouch/StayInTouch
sdk=$(xcrun --sdk macosx --show-sdk-path)
support=$sdk/System/iOSSupport
build=$(mktemp -d "${TMPDIR:-/tmp}/kit-compose.XXXXXX")
trap 'rm -rf "$build"' EXIT

xcrun --sdk macosx swiftc -swift-version 5 -target "$(uname -m)-apple-ios26.0-macabi" -sdk "$sdk" \
  -Fsystem "$support/System/Library/Frameworks" -I "$support/usr/lib/swift" -L "$support/usr/lib/swift" \
  "$here"/compose/*.swift "$app/Shared/Palette.swift" "$app/Shared/Color+Hex.swift" "$app/Shared/AppGroup.swift" \
  "$app"/Shared/Stamp/*.swift -o "$build/compose"
"$build/compose" "$@"
