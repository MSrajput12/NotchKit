import SwiftUI
import ServiceManagement
import UniformTypeIdentifiers
import AppKit
import AVFoundation
import EventKit
import ApplicationServices

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettings().tabItem { Label("General", systemImage: "gear") }
            ModuleSettings().tabItem { Label("Modules", systemImage: "square.grid.2x2") }
            PrivacySettings().tabItem { Label("Privacy", systemImage: "hand.raised") }
            DataSettings().tabItem { Label("Data", systemImage: "externaldrive") }
        }
        .frame(width: 540, height: 640)
        .padding()
    }
}

private struct GeneralSettings: View {
    @ObservedObject var s = Settings.shared
    @State private var loginItem = SMAppService.mainApp.status == .enabled
    @State private var loginError = ""

    var body: some View {
        Form {
            Toggle("Enable Dynamic Island", isOn: $s.enabled)
            Toggle("Open on click instead of hover", isOn: $s.clickToOpen)
            Toggle("Launch at login", isOn: Binding(get: { loginItem }, set: { on in
                do {
                    if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                    loginError = ""
                } catch { loginError = error.localizedDescription }
                loginItem = SMAppService.mainApp.status == .enabled
            }))
            if !loginError.isEmpty { Text(loginError).foregroundStyle(.red) }
            slider("Hover delay (s)", $s.hoverDelay, 0...1)
            slider("Close delay (s)", $s.closeDelay, 0.1...2)
            Text("Island width follows the tab bar, so hiding modules makes it narrower.").font(.caption).foregroundStyle(.secondary)
            Section("Animation") {
                HStack {
                    Text("Slow"); Slider(value: $s.animationSpeed, in: 0.5...2.0); Text("Fast")
                    Text(String(format: "%.1fx", s.animationSpeed)).monospacedDigit().frame(width: 40)
                }
                Text("Controls how fast the island opens and closes. Reduce Motion in macOS turns it off.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Appearance") {
                slider("Opacity", $s.bgOpacity, 0.1...1)
                slider("Blur", $s.blurAmount, 0...1)
                ColorPicker("Background colour", selection: Binding(
                    get: { s.bgColor }, set: { s.bgColorHex = NSColor($0).hexString }), supportsOpacity: false)
                Button("Reset appearance") {
                    s.bgOpacity = 1; s.blurAmount = 0; s.bgColorHex = "#000000"; s.cornerRadius = 28; s.animationSpeed = 1
                }
                Text("The collapsed notch always stays solid black so it blends with the hardware notch.").font(.caption).foregroundStyle(.secondary)
            }
            slider("Expanded height", $s.expandedHeight, 220...380)
            slider("Live indicator width", $s.compactExtra, 80...220)
            slider("Corner radius", $s.cornerRadius, 12...40)
            Picker("Accent", selection: $s.accentName) {
                ForEach(Settings.accents.keys.sorted(), id: \.self) { Text($0.capitalized).tag($0) }
            }
            Stepper("Workday starts \(s.workStart / 60):00", value: $s.workStart, in: 0...1380, step: 60)
            Stepper("Workday ends \(s.workEnd / 60):00", value: $s.workEnd, in: 60...1440, step: 60)
            Stepper("Clipboard history limit \(s.clipboardLimit)", value: $s.clipboardLimit, in: 10...200, step: 10)
        }
    }

    private func slider(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        HStack {
            Slider(value: value, in: range) { Text(title) }
            Text(String(format: range.upperBound > 5 ? "%.0f" : "%.2f", value.wrappedValue)).monospacedDigit().frame(width: 40)
        }
    }
}

private struct ModuleSettings: View {
    @ObservedObject var s = Settings.shared
    var body: some View {
        let enabled = s.modules.filter { $0 != .home }
        List {
            Section("Shown (use arrows to reorder)") {
                ForEach(enabled) { m in
                    HStack {
                        Label(m.title, systemImage: m.symbol)
                        Spacer()
                        Button("↑") { move(m, -1) }.disabled(enabled.first == m)
                        Button("↓") { move(m, 1) }.disabled(enabled.last == m)
                        Button("Hide") { s.modules = s.modules.filter { $0 != m } }
                    }
                }
            }
            Section("Hidden") {
                ForEach(ModuleID.allCases.filter { !s.modules.contains($0) }) { m in
                    HStack {
                        Label(m.title, systemImage: m.symbol)
                        Spacer()
                        Button("Show") { s.modules = s.modules + [m] }
                    }
                }
            }
        }
    }
    private func move(_ m: ModuleID, _ delta: Int) {
        var list = s.modules
        guard let i = list.firstIndex(of: m), list.indices.contains(i + delta), i + delta > 0 else { return }
        list.swapAt(i, i + delta)
        s.modules = list
    }
}

private struct PrivacySettings: View {
    @State private var tick = 0

    var body: some View {
        Form {
            row("Camera", status(AVCaptureDevice.authorizationStatus(for: .video) == .authorized), "Privacy_Camera", "Mirror preview")
            row("Microphone", status(AVCaptureDevice.authorizationStatus(for: .audio) == .authorized), "Privacy_Microphone", "Mic level test")
            row("Calendar", status(EKEventStore.authorizationStatus(for: .event) == .fullAccess), "Privacy_Calendars", "Upcoming events")
            row("Reminders", status(EKEventStore.authorizationStatus(for: .reminder) == .fullAccess), "Privacy_Reminders", "Reminder list")
            row("Accessibility", status(AXIsProcessTrusted()), "Privacy_Accessibility", "Window snapping")
            row("Automation", "Asked per app", "Privacy_Automation", "Music and Spotify control")
            Button("Refresh status") { tick += 1 }
        }
        .id(tick)
    }
    private func status(_ ok: Bool) -> String { ok ? "Granted" : "Not granted" }
    private func row(_ name: String, _ state: String, _ pane: String, _ why: String) -> some View {
        HStack {
            VStack(alignment: .leading) { Text(name); Text(why).font(.caption).foregroundStyle(.secondary) }
            Spacer()
            Text(state).foregroundStyle(.secondary)
            Button("Open") { openSystemSettings(pane) }
        }
    }
}

private struct DataSettings: View {
    @State private var message = ""
    var body: some View {
        Form {
            Text("Snippets, notes, tasks, shelf, colours and history are stored in ~/Library/Application Support/NotchKit.")
            Button("Export data…") {
                let p = NSSavePanel()
                p.nameFieldStringValue = "NotchKit-backup.json"
                if p.runModal() == .OK, let url = p.url {
                    do { try Store.shared.export(to: url); message = "Exported" } catch { message = error.localizedDescription }
                }
            }
            Button("Import data…") {
                let p = NSOpenPanel()
                p.allowedContentTypes = [.json]
                if p.runModal() == .OK, let url = p.url,
                   confirm("Replace all current data?", "Export first if you want to keep it.", action: "Import") {
                    do { try Store.shared.importData(from: url); message = "Imported" } catch { message = "Not a NotchKit backup" }
                }
            }
            Button("Reset all settings…") {
                if confirm("Reset settings?", "Your data is not deleted.", action: "Reset") { Settings.shared.reset() }
            }
            Button("Delete all data…", role: .destructive) {
                if confirm("Delete all NotchKit data?", "This cannot be undone.", action: "Delete") {
                    Store.shared.data = AppData()
                    ClipboardModel.shared.clips = []
                    Store.shared.saveNow()
                    Store.shared.saveNow() // second save also overwrites the backup
                    message = "Deleted"
                }
            }
            Text(message).foregroundStyle(.secondary)
        }
    }
}
