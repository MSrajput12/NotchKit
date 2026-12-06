import AppKit
import SwiftUI
import ApplicationServices

struct LauncherView: View {
    @ObservedObject var store = Store.shared
    @State private var apps: [URL] = []
    @State private var query = ""

    private var shown: [URL] {
        let list = apps.filter { query.isEmpty || $0.lastPathComponent.localizedCaseInsensitiveContains(query) }
        let favs = Set(store.data.favoriteApps)
        return list.filter { favs.contains($0.path) } + list.filter { !favs.contains($0.path) }
    }

    var body: some View {
        VStack {
            TextField("Search apps (Return opens the first)", text: $query).textFieldStyle(.roundedBorder)
                .onSubmit { if let first = shown.first { launch(first) } }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 70))], spacing: 8) {
                    ForEach(shown, id: \.path) { url in
                        Button { launch(url) } label: {
                            VStack(spacing: 2) {
                                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 34, height: 34)
                                Text((store.data.favoriteApps.contains(url.path) ? "★ " : "") + url.deletingPathExtension().lastPathComponent)
                                    .font(.caption2).lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                        .padding(4).hoverHighlight()
                        .contextMenu {
                            Button(store.data.favoriteApps.contains(url.path) ? "Remove favourite" : "Add favourite") {
                                if let i = store.data.favoriteApps.firstIndex(of: url.path) { store.data.favoriteApps.remove(at: i) }
                                else { store.data.favoriteApps.append(url.path) }
                            }
                        }
                    }
                }
            }
        }
        .onAppear(perform: load)
    }

    private func load() {
        let folders: [String] = ["/Applications", "/System/Applications", "/System/Applications/Utilities", NSHomeDirectory() + "/Applications"]
        var found: [URL] = []
        for folder in folders {
            let url = URL(fileURLWithPath: folder)
            let items = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? []
            found.append(contentsOf: items)
        }
        let appsOnly: [URL] = found.filter { $0.pathExtension == "app" }
        apps = appsOnly.sorted { (a: URL, b: URL) -> Bool in
            a.lastPathComponent.localizedCaseInsensitiveCompare(b.lastPathComponent) == .orderedAscending
        }
    }

    private func launch(_ url: URL) { NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) }
}

enum SnapZone: String, CaseIterable, Identifiable {
    case left = "Left half", right = "Right half", top = "Top half", bottom = "Bottom half"
    case topLeft = "Top left", topRight = "Top right", bottomLeft = "Bottom left", bottomRight = "Bottom right", full = "Fill"
    var id: String { rawValue }
    /// Unit rect with a top-left origin, matching the Accessibility coordinate space.
    var unit: CGRect {
        switch self {
        case .left: return CGRect(x: 0, y: 0, width: 0.5, height: 1)
        case .right: return CGRect(x: 0.5, y: 0, width: 0.5, height: 1)
        case .top: return CGRect(x: 0, y: 0, width: 1, height: 0.5)
        case .bottom: return CGRect(x: 0, y: 0.5, width: 1, height: 0.5)
        case .topLeft: return CGRect(x: 0, y: 0, width: 0.5, height: 0.5)
        case .topRight: return CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5)
        case .bottomLeft: return CGRect(x: 0, y: 0.5, width: 0.5, height: 0.5)
        case .bottomRight: return CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)
        case .full: return CGRect(x: 0, y: 0, width: 1, height: 1)
        }
    }
}

enum WindowSnapper {
    static func snap(_ zone: SnapZone) {
        guard AXIsProcessTrusted() else { IslandState.shared.flash("Accessibility permission needed"); return }
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              let screen = NSScreen.main, let primary = NSScreen.screens.first else { return }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXFocusedWindowAttribute as CFString, &ref) == .success,
              let value = ref else { IslandState.shared.flash("No window to move"); return }
        let window = value as! AXUIElement
        let v = screen.visibleFrame
        let top = primary.frame.maxY - v.maxY
        var origin = CGPoint(x: v.minX + zone.unit.minX * v.width, y: top + zone.unit.minY * v.height)
        var size = CGSize(width: zone.unit.width * v.width, height: zone.unit.height * v.height)
        if let p = AXValueCreate(.cgPoint, &origin) { AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, p) }
        if let s = AXValueCreate(.cgSize, &size) { AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, s) }
        IslandState.shared.flash("\(app.localizedName ?? "Window"): \(zone.rawValue)")
    }
}

struct WindowsView: View {
    @State private var trusted = AXIsProcessTrusted()
    var body: some View {
        VStack(spacing: 8) {
            if !trusted {
                Text("Moving other apps' windows needs Accessibility permission. Grant it, then reopen this tab.").font(.caption)
                HStack {
                    Button("Open Accessibility Settings") { openSystemSettings("Privacy_Accessibility") }
                    Button("Check again") { trusted = AXIsProcessTrusted() }
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) {
                ForEach(SnapZone.allCases) { zone in
                    Button(zone.rawValue) { WindowSnapper.snap(zone) }.disabled(!trusted)
                }
            }
        }
        .onAppear { trusted = AXIsProcessTrusted() }
    }
}
