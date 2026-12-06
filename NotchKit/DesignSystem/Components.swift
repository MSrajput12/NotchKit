import SwiftUI
import AppKit

struct Card<Content: View>: View {
    var title: String?
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title { Text(title.uppercased()).font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary) }
            content
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.08)))
    }
}

struct IconButton: View {
    let symbol: String
    let label: String
    var size: CGFloat = 13
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: size))
                .frame(minWidth: 28, minHeight: 28)
                .background(hover ? Color.white.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.12), value: hover)
        .help(label).accessibilityLabel(label)
    }
}

/// Default look for text buttons inside the island: visible fill that brightens on hover and press.
struct IslandButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        IslandButtonBody(configuration: configuration)
    }
}

struct IslandButtonBody: View {
    let configuration: ButtonStyle.Configuration
    @State private var hover = false
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        configuration.label
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Color.white.opacity(configuration.isPressed ? 0.3 : hover ? 0.2 : 0.1),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .foregroundStyle(.tint)
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .opacity(enabled ? 1 : 0.4)
            .onHover { hover = $0 }
            .animation(.easeOut(duration: 0.12), value: hover)
    }
}

struct HoverHighlight: ViewModifier {
    var radius: CGFloat
    @State private var hover = false
    func body(content: Content) -> some View {
        content
            .background(hover ? Color.white.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .onHover { hover = $0 }
            .animation(.easeOut(duration: 0.12), value: hover)
    }
}
extension View { func hoverHighlight(_ radius: CGFloat = 8) -> some View { modifier(HoverHighlight(radius: radius)) } }

struct VisualEffect: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .hudWindow
        v.blendingMode = .behindWindow
        v.state = .active
        v.appearance = NSAppearance(named: .darkAqua)
        return v
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

struct EmptyHint: View {
    let symbol: String
    let text: String
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).font(.title2)
            Text(text).font(.callout).multilineTextAlignment(.center)
        }
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

enum Clipboard {
    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        IslandState.shared.flash("Copied")
    }
}

func openSystemSettings(_ pane: String) {
    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") { NSWorkspace.shared.open(url) }
}

/// Runs a modal panel or alert without the island collapsing underneath it.
func whileHoldingOpen<T>(_ body: () -> T) -> T {
    IslandState.shared.holdOpen = true
    defer { IslandState.shared.holdOpen = false }
    NSApp.activate(ignoringOtherApps: true)
    return body()
}

func confirm(_ title: String, _ detail: String, action: String) -> Bool {
    whileHoldingOpen {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = detail
        a.addButton(withTitle: action)
        a.addButton(withTitle: "Cancel")
        a.window.level = .popUpMenu
        return a.runModal() == .alertFirstButtonReturn
    }
}
