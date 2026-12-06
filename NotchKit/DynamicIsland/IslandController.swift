import AppKit
import SwiftUI
import Combine

final class IslandPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    // Allow the panel to sit over the menu bar / notch.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

final class IslandState: ObservableObject {
    static let shared = IslandState()
    @Published var expanded = false
    @Published var pinned = false
    @Published var module: ModuleID = .home
    @Published var dropTargeted = false
    @Published var notchSize = CGSize(width: 200, height: 32)
    @Published var compactSize = CGSize(width: 200, height: 32)
    @Published var expandedSize = CGSize(width: 680, height: 292)
    @Published var hasNotch = false
    @Published var toast: String?
    /// True while a system dialog or picker is open, so the island does not collapse under it.
    var holdOpen = false

    func flash(_ message: String) {
        toast = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [weak self] in
            if self?.toast == message { self?.toast = nil }
        }
    }
}

/// Owns the panel. The window is only ever as large as what is drawn, so it never swallows other clicks.
final class IslandController {
    private let state = IslandState.shared
    private let panel: IslandPanel
    private var monitors: [Any] = []
    private var openWork: DispatchWorkItem?
    private var closeWork: DispatchWorkItem?
    private var bag = Set<AnyCancellable>()
    private var suspended = false
    private var windowBig = false
    private var shrinkWork: DispatchWorkItem?
    private var notch = CGRect.zero
    private var screenFrame = CGRect.zero
    private var dragCount = NSPasteboard(name: .drag).changeCount

    init() {
        panel = IslandPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.hidesOnDeactivate = false
        let host = FirstMouseHost(rootView: IslandView(onTap: { [weak self] in self?.open(pinned: false) },
                                                      onClose: { [weak self] in self?.close() }))
        host.sizingOptions = []
        panel.contentView = host

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in self?.refresh() }
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .leftMouseUp]
        if let m = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] in self?.mouse($0) }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] e in self?.mouse(e); return e }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] e -> NSEvent? in
            guard let self, e.window === self.panel else { return e }
            if e.keyCode == 53 { self.close(); return nil }
            return e
        }) { monitors.append(m) }

        state.$dropTargeted.removeDuplicates().sink { [weak self] targeted in
            guard targeted else { return }
            DispatchQueue.main.async { self?.state.module = .shelf; self?.open(pinned: false) }
        }.store(in: &bag)
        // Compact width depends on whether something live is showing.
        MusicModel.shared.$track.receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.layout() }.store(in: &bag)
        FocusModel.shared.$running.receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.layout() }.store(in: &bag)
        Settings.shared.objectWillChange.receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.layout() }.store(in: &bag)
        refresh()
    }

    func refresh() {
        // Prefer the built-in notched display; otherwise the primary screen.
        guard let screen = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? NSScreen.screens.first else { return }
        let menuHeight = max(24, screen.frame.maxY - screen.visibleFrame.maxY)
        let result = NotchGeometry.notchRect(screen: screen.frame, topInset: screen.safeAreaInsets.top,
                                             leftAreaWidth: screen.auxiliaryTopLeftArea?.width,
                                             rightAreaWidth: screen.auxiliaryTopRightArea?.width,
                                             fallbackWidth: 190, fallbackHeight: menuHeight)
        notch = result.rect
        screenFrame = screen.frame
        state.notchSize = notch.size
        state.hasNotch = result.hasNotch
        layout()
    }

    private var compactSize: CGSize {
        let live = MusicModel.shared.track != nil || FocusModel.shared.running
        return CGSize(width: notch.width + (live ? Settings.shared.compactExtra : 0), height: notch.height)
    }

    private func layout() {
        guard Settings.shared.enabled, !suspended else { panel.orderOut(nil); return }
        let expandedSize = CGSize(width: Settings.shared.panelWidth, height: Settings.shared.expandedHeight + notch.height)
        if state.expandedSize != expandedSize { state.expandedSize = expandedSize }
        if state.compactSize != compactSize { state.compactSize = compactSize }
        // The window stays large while the SwiftUI shape animates, so open and close are never cut off.
        let size = (state.expanded || windowBig) ? expandedSize : compactSize
        panel.setFrame(NotchGeometry.panelFrame(size: size, notch: notch, screen: screenFrame), display: true)
        panel.orderFrontRegardless()
    }

    private func mouse(_ event: NSEvent) {
        guard Settings.shared.enabled, !suspended else { return }
        if event.type == .leftMouseUp { dragCount = NSPasteboard(name: .drag).changeCount }
        let p = NSEvent.mouseLocation
        let zone = CGRect(x: notch.minX - 8, y: notch.minY - 4, width: notch.width + 16, height: notch.height + 8)
        let inside = state.expanded ? panel.frame.insetBy(dx: -12, dy: -12).contains(p) : zone.contains(p)

        if inside {
            closeWork?.cancel(); closeWork = nil
            guard !state.expanded else { return }
            // A changed drag pasteboard during a drag means something is really being dragged.
            let dragging = event.type == .leftMouseDragged && NSPasteboard(name: .drag).changeCount != dragCount
            if dragging { state.module = .shelf; open(pinned: false); return }
            guard !Settings.shared.clickToOpen, openWork == nil else { return }
            let work = DispatchWorkItem { [weak self] in self?.open(pinned: false) }
            openWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + Settings.shared.hoverDelay, execute: work)
        } else {
            openWork?.cancel(); openWork = nil
            let typing = panel.isKeyWindow && panel.firstResponder is NSTextView
            guard state.expanded, !state.pinned, !state.holdOpen, !typing,
                  event.type != .leftMouseDragged, closeWork == nil else { return }
            let work = DispatchWorkItem { [weak self] in self?.close() }
            closeWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + Settings.shared.closeDelay, execute: work)
        }
    }

    func open(pinned: Bool) {
        guard Settings.shared.enabled, !suspended else { return }
        openWork = nil
        if pinned { state.pinned = true }
        if !Settings.shared.modules.contains(state.module) { state.module = .home }
        shrinkWork?.cancel(); shrinkWork = nil
        windowBig = true
        state.expanded = true
        layout()
        MusicModel.shared.refresh()
    }

    func close() {
        closeWork?.cancel(); closeWork = nil
        state.pinned = false
        state.expanded = false
        CameraModel.shared.stop()
        // Never let a later hover switch the camera back on by itself.
        if state.module == .camera { state.module = .home }
        panel.makeFirstResponder(nil)
        // Shrink the window only after the closing animation has finished.
        shrinkWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.state.expanded else { return }
            self.windowBig = false
            self.layout()
        }
        shrinkWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Settings.shared.animationDuration + 0.05, execute: work)
    }

    func suspend() { close(); suspended = true; layout() }
    func resume() { suspended = false; refresh() }

    deinit { monitors.forEach(NSEvent.removeMonitor) }
}

/// Lets the first click act on a button instead of only focusing the panel.
final class FirstMouseHost<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
