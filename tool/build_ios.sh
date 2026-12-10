#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "An iOS build requires macOS and Xcode. Run this script on a Mac."
  exit 1
fi
xcodebuild -version
flutter pub get
if [[ "${1:-}" == "--archive" ]]; then
  # First set the Bundle Identifier and signing Team in ios/Runner.xcworkspace.
  flutter build ipa --release --obfuscate --split-debug-info=build/symbols/ios
else
  flutter build ios --release --no-codesign --obfuscate --split-debug-info=build/symbols/ios
fi
