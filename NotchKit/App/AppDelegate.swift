import AppKit
import SwiftUI
import Combine

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var island: IslandController!
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        installEditMenu()
        island = IslandController()
        _ = ClipboardModel.shared
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "rectangle.topthird.inset.filled", accessibilityDescription: "NotchKit")
        let menu = NSMenu()
        add(menu, "Open NotchKit", #selector(openIsland))
        add(menu, "Pause / Resume Island", #selector(togglePause))
        add(menu, "Settings…", #selector(openSettings))
        menu.addItem(.separator())
        add(menu, "Quit NotchKit", #selector(quit))
        statusItem.menu = menu
        NotificationCenter.default.addObserver(self, selector: #selector(openSettings), name: .openSettings, object: nil)

        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(self, selector: #selector(suspend), name: NSWorkspace.willSleepNotification, object: nil)
        ws.addObserver(self, selector: #selector(suspend), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        ws.addObserver(self, selector: #selector(resume), name: NSWorkspace.didWakeNotification, object: nil)
        ws.addObserver(self, selector: #selector(resume), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        // Screen lock has no public AppKit notification; these distributed names are widely used but undocumented.
        let dc = DistributedNotificationCenter.default()
        dc.addObserver(self, selector: #selector(suspend), name: Notification.Name("com.apple.screenIsLocked"), object: nil)
        dc.addObserver(self, selector: #selector(resume), name: Notification.Name("com.apple.screenIsUnlocked"), object: nil)
    }

    /// Accessory apps have no visible menu, but Cmd-C/V/X/A still need one to work in text fields.
    private func installEditMenu() {
        let main = NSMenu()
        let item = NSMenuItem()
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        item.submenu = edit
        main.addItem(item)
        NSApp.mainMenu = main
    }

    private func add(_ menu: NSMenu, _ title: String, _ action: Selector) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
    }

    @objc private func openIsland() { island.open(pinned: true) }
    @objc private func togglePause() { Settings.shared.enabled.toggle(); island.refresh() }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func suspend() { CameraModel.shared.stop(); island.suspend() }
    @objc private func resume() { island.resume(); MusicModel.shared.refresh() }

    @objc func openSettings() {
        island.close()
        if settingsWindow == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView()))
            w.title = "NotchKit Settings"
            w.styleMask = [.titled, .closable, .miniaturizable]
            w.isReleasedWhenClosed = false
            w.center()
            settingsWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    func applicationWillTerminate(_ notification: Notification) {
        CameraModel.shared.stop()
        Store.shared.saveNow()
    }
}

extension Notification.Name {
    static let openSettings = Notification.Name("NotchKit.openSettings")
}
