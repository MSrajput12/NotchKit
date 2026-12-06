import SwiftUI
import UniformTypeIdentifiers

struct IslandView: View {
    @ObservedObject var store = Store.shared
    @ObservedObject var state = IslandState.shared
    @ObservedObject var settings = Settings.shared
    @ObservedObject var music = MusicModel.shared
    @ObservedObject var focus = FocusModel.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let onTap: () -> Void
    let onClose: () -> Void

    private var animation: Animation? {
        reduceMotion ? nil : .spring(response: settings.springResponse, dampingFraction: 0.84)
    }

    private var shape: UnevenRoundedRectangle {
        let r = state.expanded ? settings.cornerRadius : 10
        return UnevenRoundedRectangle(bottomLeadingRadius: r, bottomTrailingRadius: r, style: .continuous)
    }

    var body: some View {
        ZStack(alignment: .top) {
            if state.expanded {
                ZStack {
                    if settings.blurAmount > 0 { VisualEffect().opacity(settings.blurAmount) }
                    settings.bgColor.opacity(settings.bgOpacity)
                }
            } else {
                Color.black   // compact stays solid so it blends with the physical notch
            }
            if state.expanded {
                expanded
                    .frame(width: state.expandedSize.width, height: state.expandedSize.height, alignment: .top)
                    .transition(reduceMotion ? .identity : .opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
            } else {
                compact
            }
        }
        .frame(width: state.expanded ? state.expandedSize.width : state.compactSize.width,
               height: state.expanded ? state.expandedSize.height : state.compactSize.height)
        .clipShape(shape)
        .animation(animation, value: state.expanded)
        .animation(animation, value: state.compactSize)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)
        .tint(settings.accent)
        .buttonStyle(IslandButtonStyle())
        .onDrop(of: [UTType.fileURL], isTargeted: $state.dropTargeted) { providers in
            ShelfModel.shared.accept(providers)
        }
    }

    private var compact: some View {
        HStack {
            if let art = music.artwork, music.track != nil {
                Image(nsImage: art).resizable().frame(width: 20, height: 20).clipShape(RoundedRectangle(cornerRadius: 5))
            } else if music.track != nil {
                Image(systemName: "music.note")
            }
            Spacer(minLength: state.notchSize.width)
            if focus.running {
                Text(Logic.clock(focus.remaining)).font(.system(size: 11, weight: .semibold).monospacedDigit()).foregroundStyle(.orange)
            } else if music.track?.playing == true {
                // A decorative playback indicator; it does not analyse audio.
                Image(systemName: "waveform").symbolEffect(.variableColor.iterative, isActive: !reduceMotion).foregroundStyle(settings.accent)
            }
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Open NotchKit")
        .accessibilityAddTraits(.isButton)
    }

    private var expanded: some View {
        VStack(spacing: 8) {
            HStack {
                Text(state.module.title).font(.headline)
                Spacer()
                if let toast = store.lastError ?? state.toast { Text(toast).font(.caption).foregroundStyle(.green).lineLimit(1) }
                Spacer()
                IconButton(symbol: state.pinned ? "pin.fill" : "pin", label: "Pin open") { state.pinned.toggle() }
                IconButton(symbol: "gearshape", label: "Settings") { NotificationCenter.default.post(name: .openSettings, object: nil) }
                IconButton(symbol: "xmark", label: "Close", action: onClose)
            }
            .frame(height: max(24, state.notchSize.height))

            content.frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack(spacing: Settings.tabSpacing) {
                ForEach(settings.modules) { m in
                    ModuleTab(module: m, selected: state.module == m) { select(m) }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, Settings.sidePadding)
        .padding(.bottom, 10)
        .foregroundStyle(.white)
    }

    private func select(_ m: ModuleID) {
        if state.module == .camera && m != .camera { CameraModel.shared.stop() }
        state.module = m
    }

    @ViewBuilder private var content: some View {
        switch state.module {
        case .home: HomeView()
        case .music: MusicView()
        case .snippets: SnippetsView()
        case .notes: NotesView()
        case .shelf: ShelfView()
        case .clipboard: ClipboardView()
        case .camera: CameraView()
        case .calendar: CalendarView()
        case .focus: FocusView()
        case .todo: TodoView()
        case .system: SystemView()
        case .launcher: LauncherView()
        case .windows: WindowsView()
        case .color: ColorView()
        case .developer: DeveloperView()
        case .weather: WeatherView()
        }
    }
}

struct ModuleTab: View {
    let module: ModuleID
    let selected: Bool
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            Image(systemName: module.symbol).font(.system(size: 14))
                .frame(width: Settings.tabWidth, height: 30)
                .background(selected ? Color.white.opacity(0.22) : hover ? Color.white.opacity(0.13) : .clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.12), value: hover)
        .help(module.title).accessibilityLabel(module.title)
    }
}
