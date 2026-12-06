import SwiftUI
import AppKit

enum ModuleID: String, CaseIterable, Identifiable, Codable {
    case home, music, snippets, notes, shelf, clipboard, camera, calendar, focus, todo, system, launcher, windows, color, developer, weather
    var id: String { rawValue }
    var title: String {
        switch self {
        case .home: return "Home"
        case .music: return "Music"
        case .snippets: return "Snippets"
        case .notes: return "Notes"
        case .shelf: return "Shelf"
        case .clipboard: return "Clipboard"
        case .camera: return "Mirror"
        case .calendar: return "Calendar"
        case .focus: return "Focus"
        case .todo: return "To-Do"
        case .system: return "System"
        case .launcher: return "Apps"
        case .windows: return "Windows"
        case .color: return "Colour"
        case .developer: return "Developer"
        case .weather: return "Weather"
        }
    }
    var symbol: String {
        switch self {
        case .home: return "square.grid.2x2.fill"
        case .music: return "music.note"
        case .snippets: return "text.bubble"
        case .notes: return "note.text"
        case .shelf: return "tray.and.arrow.down"
        case .clipboard: return "doc.on.clipboard"
        case .camera: return "camera"
        case .calendar: return "calendar"
        case .focus: return "timer"
        case .todo: return "checklist"
        case .system: return "cpu"
        case .launcher: return "app.badge"
        case .windows: return "macwindow.on.rectangle"
        case .color: return "eyedropper"
        case .developer: return "chevron.left.forwardslash.chevron.right"
        case .weather: return "cloud.sun"
        }
    }
}

final class Settings: ObservableObject {
    static let shared = Settings()
    private let d = UserDefaults.standard

    static let defaults: [String: Any] = [
        "enabled": true, "hoverDelay": 0.12, "closeDelay": 0.45, "expandedWidth": 680.0, "expandedHeight": 260.0,
        "compactExtra": 120.0, "cornerRadius": 28.0, "clickToOpen": false, "accent": "blue",
        "animSpeed": 1.0, "bgOpacity": 1.0, "blurAmount": 0.0, "bgColor": "#000000", "workStart": 540, "workEnd": 1080, "clipboardOn": false, "clipboardLimit": 50, "weatherOn": false,
        "city": "Surat", "waterTarget": 8
    ]

    init() { d.register(defaults: Settings.defaults) }

    private func put(_ value: Any, _ key: String) { objectWillChange.send(); d.set(value, forKey: key) }

    static let tabWidth: CGFloat = 34
    static let tabSpacing: CGFloat = 6
    static let sidePadding: CGFloat = 18
    /// The island is exactly as wide as its tab bar (never narrower than 520).
    var panelWidth: Double {
        let n = CGFloat(modules.count)
        return Double(max(520, n * Settings.tabWidth + (n - 1) * Settings.tabSpacing + 2 * Settings.sidePadding))
    }
    /// 0.5 (slow) ... 2.0 (fast); 1.0 is the default.
    var animationSpeed: Double { get { max(0.25, d.double(forKey: "animSpeed")) } set { put(newValue, "animSpeed") } }
    var springResponse: Double { 0.45 / animationSpeed }
    /// Time after which a spring of this response has visually settled.
    var animationDuration: Double { springResponse * 1.7 }
    var bgOpacity: Double { get { d.double(forKey: "bgOpacity") } set { put(newValue, "bgOpacity") } }
    var blurAmount: Double { get { d.double(forKey: "blurAmount") } set { put(newValue, "blurAmount") } }
    var bgColorHex: String { get { d.string(forKey: "bgColor") ?? "#000000" } set { put(newValue, "bgColor") } }
    var bgColor: Color { Color(nsColor: NSColor(hex: bgColorHex)) }

    var enabled: Bool { get { d.bool(forKey: "enabled") } set { put(newValue, "enabled") } }
    var hoverDelay: Double { get { d.double(forKey: "hoverDelay") } set { put(newValue, "hoverDelay") } }
    var closeDelay: Double { get { d.double(forKey: "closeDelay") } set { put(newValue, "closeDelay") } }
    var expandedWidth: Double { get { d.double(forKey: "expandedWidth") } set { put(newValue, "expandedWidth") } }
    var expandedHeight: Double { get { d.double(forKey: "expandedHeight") } set { put(newValue, "expandedHeight") } }
    var compactExtra: Double { get { d.double(forKey: "compactExtra") } set { put(newValue, "compactExtra") } }
    var cornerRadius: Double { get { d.double(forKey: "cornerRadius") } set { put(newValue, "cornerRadius") } }
    var clickToOpen: Bool { get { d.bool(forKey: "clickToOpen") } set { put(newValue, "clickToOpen") } }
    var accentName: String { get { d.string(forKey: "accent") ?? "blue" } set { put(newValue, "accent") } }
    var workStart: Int { get { d.integer(forKey: "workStart") } set { put(newValue, "workStart") } }
    var workEnd: Int { get { d.integer(forKey: "workEnd") } set { put(newValue, "workEnd") } }
    var clipboardOn: Bool { get { d.bool(forKey: "clipboardOn") } set { put(newValue, "clipboardOn") } }
    var clipboardLimit: Int { get { d.integer(forKey: "clipboardLimit") } set { put(newValue, "clipboardLimit") } }
    var weatherOn: Bool { get { d.bool(forKey: "weatherOn") } set { put(newValue, "weatherOn") } }
    var city: String { get { d.string(forKey: "city") ?? "" } set { put(newValue, "city") } }
    var waterTarget: Int { get { d.integer(forKey: "waterTarget") } set { put(newValue, "waterTarget") } }

    static let accents: [String: Color] = ["blue": .blue, "purple": .purple, "pink": .pink, "orange": .orange, "green": .green]
    var accent: Color { Settings.accents[accentName] ?? .blue }

    /// Enabled modules in user order. Home is always first.
    var modules: [ModuleID] {
        get {
            guard let raw = d.stringArray(forKey: "modules") else { return ModuleID.allCases }
            let list = raw.compactMap(ModuleID.init(rawValue:)).filter { $0 != .home }
            return [.home] + list
        }
        set { put(newValue.map(\.rawValue), "modules") }
    }

    func reset() {
        for key in Array(Settings.defaults.keys) + ["modules"] { d.removeObject(forKey: key) }
        objectWillChange.send()
    }
}

extension NSColor {
    convenience init(hex: String) {
        var v: UInt64 = 0
        Scanner(string: hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))).scanHexInt64(&v)
        self.init(srgbRed: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
    }
    var hexString: String {
        let c = usingColorSpace(.sRGB) ?? self
        return String(format: "#%02X%02X%02X", Int((c.redComponent * 255).rounded()), Int((c.greenComponent * 255).rounded()), Int((c.blueComponent * 255).rounded()))
    }
}
