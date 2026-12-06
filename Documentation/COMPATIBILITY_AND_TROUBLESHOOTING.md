# APIs
NSScreen safe areas, NSPanel, NSAppleScript, AVFoundation, EventKit full access (macOS 14), ServiceManagement,
Accessibility (AXUIElement), NSColorSampler, QuickLookThumbnailing, IOKit power sources, Mach host statistics.
No private frameworks. One exception to "documented only": screen lock is detected with the undocumented
`com.apple.screenIsLocked` distributed notification. The app is not sandboxed.

# Limitations
- Nothing is shown on the Lock Screen.
- On displays without a notch, a small black bar covers the middle of the menu bar.
- Ad-hoc signing means permissions may need re-granting after each rebuild.
- The destructive-command check is a pattern match, not a security boundary.
- Clipboard history is stored unencrypted; apps that do not mark secrets will have them recorded.
- A focus session that ends while the app is closed is not counted.

# Troubleshooting
- Island missing: check the menu bar icon → Pause / Resume.
- Music empty: System Settings → Privacy & Security → Automation → NotchKit.
- Snapping disabled: remove and re-add NotchKit under Accessibility.
- Build error: copy the full compiler output and send it back to be fixed.
- Xcode cannot open the project: use scripts/build.sh instead.
