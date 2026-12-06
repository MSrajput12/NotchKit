# Feature report
"Written" means code exists. Nothing has been compiled or tested on a Mac.

## Written
- Island: notch detection, fallback bar on notchless screens, hover with delays, click-to-open, pin, Esc, drag-to-shelf, display changes, Reduce Motion
- Music and Spotify: metadata, artwork, transport, seek, volume, shuffle, repeat, favourite (Music only)
- Snippets; plain-text notes; to-do with priority, category, due date
- Camera mirror, device picker, mic meter, framing guide, meeting notes and app shortcuts
- Calendar events, reminders (list, add, complete), workday percentage
- Pomodoro with history and streak, water counter, breathing-break timer
- File shelf: thumbnails, open, reveal, copy, move, ZIP, extract, share, AirDrop, PNG conversion
- Opt-in clipboard history (text, image, files, pin, search, limit, pause)
- CPU, memory, network, battery, disk
- App launcher with favourites; window snapping; colour picker
- Mini terminal (confirmation for common destructive patterns), project shortcuts, public GitHub repo summary
- Optional weather (Open-Meteo, free for non-commercial use) and world clock
- Settings, module show/hide/reorder, launch at login, export/import/reset

## Partial
- Home is a fixed four-card layout. No resizable or saved widget layouts.
- Appearance: accent and corner radius only. Dark only.
- Developer: no tokens, pull requests, CI status, GitLab or Bitbucket.
- Waveform is a decorative indicator, not audio analysis.
- Apple Notes: open only. Shortcuts: run via the terminal (`shortcuts list`, `shortcuts run "Name"`).
- Camera: no lighting analysis.

## Not implemented
- Notifications and quick reply (no public API to read other apps' notifications); voice dictation
- Translator / AI assistant
- Volume and brightness HUD
- Bluetooth devices and batteries; GPU and temperature
- YouTube, VLC, Plex, browser media; lyrics
- Profiles, global keyboard shortcuts, custom snap zones, performance modes, Liquid Glass/blur, light theme
- Rich text, recent apps, launcher drag ordering, temporary-shelf option, custom app-exclusion list, break reminders

## Permissions
Camera, Microphone, Calendars, Reminders, Automation (Music/Spotify), Accessibility (snapping), Notifications (timer).
macOS may also ask for folder access when the terminal or shelf touches protected folders.

## Not tested (all need a Mac; notch alignment needs a notched MacBook)
Every item in the QA list: hover, drag and drop, media, camera, calendar, sleep/wake, lock, external displays, login item, memory and CPU use.
