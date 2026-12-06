# NotchKit 0.1.0

Native Swift/SwiftUI notch utility for macOS 14+.

**Status: source only. It has NOT been compiled or run.** It was written on Linux, where AppKit and SwiftUI do not exist.
Only a Swift syntax parse was done. Expect that the first build may report errors.

## Build
Option A (no Xcode): `xcode-select --install` once, then
```
./scripts/test.sh
./scripts/build.sh
open build/NotchKit.app
```
Option B: open `NotchKit.xcodeproj` in Xcode 16 or newer and press Run. The project file was hand written and has not been opened in Xcode.

Option C: push this folder to a GitHub repository; `.github/workflows/build.yml` builds it on a macOS runner and uploads the app.

VS Code: open the folder and run the scripts in its terminal.

## Install
Drag `build/NotchKit.app` to /Applications. Launch it from there, then enable Launch at login in Settings.
The app is ad-hoc signed. A copy downloaded from elsewhere (e.g. GitHub Actions) is blocked at first:
System Settings → Privacy & Security → Open Anyway.

## Use
Hover the notch to open; drag files to it for the shelf; Esc closes; the pin keeps it open. Menu bar icon: Open, Pause, Settings, Quit.
Terminal projects and meeting buttons appear only for what is installed or added.
