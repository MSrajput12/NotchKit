<p align="center">
  <img src="NotchKit/Resources/Assets.xcassets/AppIcon.appiconset/icon_512x512@2x.png" alt="NotchKit" width="128" height="128">
</p>

<h1 align="center">NotchKit</h1>

<p align="center"><b>Turn your MacBook notch into a Dynamic Island-style hub.</b></p>

<p align="center">
  <img alt="license" src="https://img.shields.io/badge/license-MIT-blue">
  <img alt="macOS" src="https://img.shields.io/badge/macOS-14%2B-lightgrey">
  <img alt="Swift" src="https://img.shields.io/badge/Swift-SwiftUI-orange">
</p>

<p align="center">
  <a href="https://github.com/MSrajput12/NotchKit/releases/latest"><b>⬇️ Download the latest release</b></a>
</p>

---

NotchKit turns the camera notch into a small control center. Hover over the notch and it expands into a dashboard with your music, notes, snippets, files, clipboard history, calendar, timers, system stats and more. Move the mouse away and it folds back into the notch.

Everything runs on your Mac. There are no accounts and no analytics. The few features that use the internet are optional and listed under [Privacy](#privacy).

<!--
Add a screenshot or short demo here once you have one:
<p align="center"><img src="docs/screenshots/home.png" width="720"></p>
-->

> [!NOTE]
> **Early release (0.1.0).** NotchKit was built and tried on a MacBook Air. Some parts have only been exercised lightly, so expect rough edges. Please report problems under [Issues](https://github.com/MSrajput12/NotchKit/issues). See [What is not included yet](#what-is-not-included-yet).

## Installation

**Requirements:** macOS 14 Sonoma or later. Apple Silicon recommended.

1. Download `NotchKit.dmg` from the [latest release](https://github.com/MSrajput12/NotchKit/releases/latest).
2. Open the `.dmg` and drag **NotchKit** into **Applications**.
3. Open NotchKit. A small icon appears in the menu bar, and the island sits around the notch.

### If macOS says "Apple could not verify NotchKit is free of malware"

NotchKit is not notarized by Apple (that needs a paid developer account), so macOS blocks the first launch. This does not mean the app is harmful. The full source code is in this repository.

**Do not click "Move to Trash".** Click **Done**, then use one of these:

**Option 1: Terminal**

```bash
xattr -dr com.apple.quarantine /Applications/NotchKit.app
open /Applications/NotchKit.app
```

**Option 2: System Settings**

1. Open NotchKit once and click **Done**.
2. Go to **System Settings → Privacy & Security**.
3. Scroll down, find the message about NotchKit and click **Open Anyway**.
4. Enter your password and click **Open**.

## Using NotchKit

| Action | What happens |
|---|---|
| Move the cursor to the notch | The island opens after a short delay |
| Move away | It closes after a grace period |
| Click the pin | Keeps it open |
| Press **Esc** | Closes it |
| Drag a file toward the notch | The File Shelf opens and accepts the drop |
| Menu bar icon | Open, pause or resume the island, Settings, Quit |

The icon row at the bottom switches between modules.

## Modules

| Module | What it does |
|---|---|
| **Home** | Now playing, next event, focus timer and workday progress at a glance |
| **Music** | Apple Music and Spotify: artwork, seek bar, play/pause/skip, volume, shuffle, repeat, favourite (Apple Music), open the player |
| **Snippets** | Saved text you copy with one click. Categories, icons, favourites, search, duplicate, drag text into other apps, most-used first |
| **Notes** | Searchable notes that save as you type, with pin and copy. Shortcut to open Apple Notes |
| **Shelf** | Hold files while you move between apps. Thumbnails, open, reveal in Finder, copy, move, ZIP, extract, share, AirDrop, convert images to PNG |
| **Clipboard** | Opt-in history of text, images and files. Search, pin, limit, privacy pause, clear all |
| **Mirror** | Live camera preview, mirror toggle, camera picker, size slider, framing guide, microphone level test, meeting notes and shortcuts to Zoom, Teams, WhatsApp, FaceTime and Google Meet |
| **Calendar** | Upcoming events and reminders. Add and complete reminders. Open Calendar |
| **Focus** | Pomodoro timer with short and long breaks, custom length, session history, streak, a water counter and a breathing break. The countdown shows next to the notch while running |
| **To-Do** | Tasks with priority, category, due date and search |
| **System** | CPU graph, memory, network speed, battery and disk space |
| **Apps** | Search and launch installed apps. Right-click to favourite |
| **Windows** | Snap the front window to halves, corners or fill the screen |
| **Colour** | Pick any colour on screen. HEX, RGB and HSL copy, history, favourites, copy palette |
| **Developer** | Small terminal, project shortcuts (Finder, Terminal, Cursor, VS Code) and star/issue counts for a public GitHub repo |
| **Weather** | Optional forecast and a world clock |

## Settings

Open from the gear icon or the menu bar.

- **General:** enable or pause the island, open on hover or click, launch at login, hover and close delay, height, corner radius, accent colour, workday hours, clipboard limit
- **Animation:** open and close speed from slow to fast. Turned off automatically if macOS Reduce Motion is on
- **Appearance:** opacity, blur and background colour of the expanded island. The collapsed notch always stays solid black so it blends with the hardware notch
- **Modules:** show, hide and reorder modules. The island is exactly as wide as its icon row
- **Privacy:** shows which permissions are granted, with a shortcut to the right System Settings pane
- **Data:** export, import, reset settings, delete all data

## Permissions

NotchKit asks only when you use the matching feature.

| Permission | Why |
|---|---|
| Camera | Live preview in Mirror. Stops when you leave the tab, close the island, lock or sleep |
| Microphone | Level meter in Mirror, only if you press *Test microphone* |
| Calendars and Reminders | Show events, show, add and complete reminders |
| Automation | Read and control Apple Music and Spotify |
| Accessibility | Move other apps' windows for window snapping |
| Notifications | Alert when a focus timer finishes |

## Privacy

- Your snippets, notes, tasks, shelf list, colours and history stay in `~/Library/Application Support/NotchKit/`. Settings are stored in macOS preferences.
- **Clipboard history is off by default.** When on, items are saved locally in a plain, unencrypted file. NotchKit skips items that password managers mark as private, and a few known password-manager apps, but not every app marks its secrets. Use *Privacy* pause or *Clear all* at any time.
- The File Shelf stores references to your files, not copies. Originals are never deleted.
- NotchKit connects to the internet only for these optional things:
  - **Weather:** the city you type is sent to Open-Meteo. Off until you turn it on.
  - **GitHub card:** fetches public repository info for the repo you enter. No token is stored.
  - **Spotify artwork:** downloads the cover image Spotify provides.
- The mini terminal runs a command only when you press Run, and asks first for common destructive commands. That check is a pattern match, not a security boundary. Do not run commands you do not understand.
- The island hides and the camera stops when the Mac sleeps or locks. NotchKit cannot appear on the Lock Screen.

## What is not included yet

- Notifications and quick reply (macOS has no public API for reading other apps' notifications)
- Translator and AI assistant
- Volume and brightness HUD
- Bluetooth device battery, GPU and temperature
- Support for YouTube, VLC, Plex or browser media, and lyrics
- Profiles, global keyboard shortcuts, light theme, custom window-snap zones
- GitLab and Bitbucket, pull request and CI status

## Building from source

**Prerequisites:** macOS 14 or later, Xcode 16 or later.

```bash
git clone https://github.com/MSrajput12/NotchKit.git
cd NotchKit
open NotchKit.xcodeproj
```

Press **Cmd + R** in Xcode to run.

To build a `.dmg` yourself:

```bash
chmod +x scripts/make-dmg.sh
./scripts/make-dmg.sh
```

The result is `build/NotchKit.dmg`. To run the logic tests (geometry, timer formatting, storage):

```bash
./scripts/test.sh
```

### Project layout

```
NotchKit/
├─ App/            app entry, menu bar, sleep/lock handling
├─ Core/           settings, notch geometry, shared logic
├─ DynamicIsland/  window, hover tracking, expand/collapse
├─ DesignSystem/   shared buttons, cards, blur view
├─ Modules/        one file per feature (Music, Shelf, Camera, …)
├─ Persistence/    local data store with backup and recovery
├─ Settings/       settings window
└─ Resources/      app icon
```

## Troubleshooting

| Problem | Fix |
|---|---|
| Island is not visible | Click the menu bar icon and choose **Pause / Resume Island**, and check *Enable Dynamic Island* in Settings |
| Music tab is empty | Open Apple Music or Spotify, press **Allow access** in the Music tab, or enable NotchKit under **System Settings → Privacy & Security → Automation** |
| Window snapping is greyed out | Add NotchKit under **Privacy & Security → Accessibility**. If it is already listed, remove it and add it again |
| Calendar or Reminders empty | Press **Allow Calendar** or **Allow Reminders**, or enable them in Privacy & Security |
| Permissions stop working after an update | Reset them: `tccutil reset All com.notchkit.app`, then open the app again |
| On a Mac without a notch | A small black bar appears at the top centre instead of the notch |

## Contributing

Bug reports, ideas and feature requests are welcome in [Issues](https://github.com/MSrajput12/NotchKit/issues).

## License

[MIT](LICENSE)
