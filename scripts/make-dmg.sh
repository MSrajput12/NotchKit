#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

rm -rf build/xc build/dmg build/NotchKit.dmg
xcodebuild -project NotchKit.xcodeproj -target NotchKit -configuration Release \
  SYMROOT="$PWD/build/xc" CODE_SIGN_IDENTITY=- ENABLE_HARDENED_RUNTIME=NO build

APP="build/xc/Release/NotchKit.app"
[ -d "$APP" ] || { echo "Build failed: $APP not found"; exit 1; }

mkdir -p build/dmg
cp -R "$APP" build/dmg/
ln -s /Applications build/dmg/Applications
hdiutil create -volname "NotchKit" -srcfolder build/dmg -ov -format UDZO build/NotchKit.dmg
echo "Done: build/NotchKit.dmg"
