#!/bin/bash
# Builds NotchKit.app with the Command Line Tools only (full Xcode not required).
set -euo pipefail
cd "$(dirname "$0")/.."
APP=build/NotchKit.app
rm -rf "$APP" build/AppIcon.iconset
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/AppIcon.iconset
swiftc -O -swift-version 5 -target "$(uname -m)-apple-macos14.0" -sdk "$(xcrun --show-sdk-path)" \
  $(find NotchKit -name '*.swift') -o "$APP/Contents/MacOS/NotchKit"
cp NotchKit/Resources/Assets.xcassets/AppIcon.appiconset/*.png build/AppIcon.iconset/
iconutil -c icns build/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"
cp Config/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - --options runtime --entitlements Config/NotchKit.entitlements "$APP"
echo "Built $APP"
