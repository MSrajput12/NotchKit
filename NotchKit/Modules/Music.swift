import AppKit
import SwiftUI
import ApplicationServices

struct Track: Equatable {
    var app: String
    var title: String
    var artist: String
    var album: String
    var duration: Double
    var position: Double
    var playing: Bool
}

/// Apple Music and Spotify via their AppleScript dictionaries. NSAppleScript runs on the main thread only.
final class MusicModel: ObservableObject {
    static let shared = MusicModel()
    @Published var track: Track?
    @Published var artwork: NSImage?
    @Published var volume: Double = 50
    @Published var error: String?
    private var artKey = ""
    private var timer: Timer?
    private let players = [("Music", "com.apple.Music"), ("Spotify", "com.spotify.client")]

    init() {
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didTerminateApplicationNotification,
                                                          object: nil, queue: .main) { [weak self] _ in self?.refresh() }
        let dc = DistributedNotificationCenter.default()
        for name in ["com.apple.Music.playerInfo", "com.spotify.client.PlaybackStateChanged"] {
            dc.addObserver(forName: Notification.Name(name), object: nil, queue: .main) { [weak self] _ in self?.refresh() }
        }
    }

    func startPolling() {
        refresh()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.refresh() }
    }
    func stopPolling() { timer?.invalidate(); timer = nil }

    private func running() -> [String] {
        players.filter { !NSRunningApplication.runningApplications(withBundleIdentifier: $0.1).isEmpty }.map(\.0)
    }

    private func run(_ source: String) -> (result: NSAppleEventDescriptor?, code: Int, message: String) {
        var err: NSDictionary?
        let result = NSAppleScript(source: source)?.executeAndReturnError(&err)
        if let err {
            return (nil, err[NSAppleScript.errorNumber] as? Int ?? 0, err[NSAppleScript.errorMessage] as? String ?? "Unknown error")
        }
        return (result, 0, "")
    }

    /// Shows the macOS Automation prompt (or reports the current state) for each running player.
    func requestPermission() {
        let ids = players.filter { p in running().contains(p.0) }.map(\.1)
        guard !ids.isEmpty else { error = "Open Apple Music or Spotify first, then press Allow access."; return }
        DispatchQueue.global().async {
            var failure: String?
            for id in ids {
                let target = NSAppleEventDescriptor(bundleIdentifier: id)
                let status = AEDeterminePermissionToAutomateTarget(target.aeDesc, typeWildCard, typeWildCard, true)
                if status != noErr { failure = "Permission for \(id) not granted (code \(status))." }
            }
            DispatchQueue.main.async { self.error = failure; self.refresh() }
        }
    }

    func refresh() {
        var best: Track?
        var problem: String?
        for app in running() {
            // Every field is optional: streaming tracks often have no duration, radio has no album.
            let script = """
            tell application "\(app)"
                if player state is stopped then return ""
                set s to ASCII character 31
                set n to ""
                set a to ""
                set b to ""
                set d to 0
                set p to 0
                set v to 50
                try
                    set n to name of current track
                end try
                try
                    set a to artist of current track
                end try
                try
                    set b to album of current track
                end try
                try
                    set d to (duration of current track) as integer
                end try
                if d is 0 then
                    try
                        set d to (finish of current track) as integer
                    end try
                end if
                try
                    set p to (player position) as integer
                end try
                try
                    set v to sound volume
                end try
                return n & s & a & s & b & s & (d as text) & s & (p as text) & s & (player state as text) & s & (v as text)
            end tell
            """
            let r = run(script)
            if r.code != 0 {
                problem = "\(app): \(r.message) (code \(r.code))"
                continue
            }
            let f = (r.result?.stringValue ?? "").components(separatedBy: "\u{1F}")
            guard f.count == 7 else { continue }
            let t = Track(app: app, title: f[0], artist: f[1], album: f[2], duration: (Double(f[3]) ?? 0) / (app == "Spotify" ? 1000 : 1),
                          position: Double(f[4]) ?? 0, playing: f[5] == "playing")
            if best == nil || (t.playing && best?.playing == false) {
                best = t
                volume = Double(f[6]) ?? 50
            }
        }
        loadArtwork(best)
        if track != best { track = best }
        error = best == nil ? problem : nil
    }

    private func loadArtwork(_ t: Track?) {
        let key = t.map { $0.app + $0.title + $0.album } ?? ""
        guard key != artKey else { return }
        artKey = key
        artwork = nil
        guard let t else { return }
        if t.app == "Music" {
            let r = run("tell application \"Music\" to return data of artwork 1 of current track")
            if let data = r.result?.data, let img = NSImage(data: data) { artwork = img }
        } else {
            let r = run("tell application \"Spotify\" to return artwork url of current track")
            guard let s = r.result?.stringValue, let url = URL(string: s) else { return }
            URLSession.shared.dataTask(with: url) { data, _, _ in
                guard let data, let img = NSImage(data: data) else { return }
                DispatchQueue.main.async { if self.track?.title == t.title { self.artwork = img } }
            }.resume()
        }
    }

    private func command(_ body: String) {
        guard let app = track?.app, running().contains(app) else { return }
        _ = run("tell application \"\(app)\" to \(body)")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.refresh() }
    }
    func playPause() { command("playpause") }
    func next() { command("next track") }
    func previous() { command("previous track") }
    func seek(_ s: Double) { command("set player position to \(Int(s))") }
    func setVolume(_ v: Double) { volume = v; command("set sound volume to \(Int(v))") }
    func toggleShuffle() {
        command(track?.app == "Spotify" ? "set shuffling to not shuffling" : "set shuffle enabled to not shuffle enabled")
    }
    func toggleRepeat() {
        guard let app = track?.app else { return }
        if app == "Spotify" { command("set repeating to not repeating"); return }
        guard running().contains(app) else { return }
        _ = run("""
        tell application "Music"
            if song repeat is off then
                set song repeat to all
            else
                set song repeat to off
            end if
        end tell
        """)
    }
    func favorite() { command("set favorited of current track to true") }
    func openPlayer() {
        guard let app = track?.app, let id = players.first(where: { $0.0 == app })?.1,
              let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}

struct MusicView: View {
    @ObservedObject var music = MusicModel.shared
    @State private var scrub: Double?

    var body: some View {
        Group {
            if let t = music.track {
                HStack(spacing: 14) {
                    Group {
                        if let art = music.artwork { Image(nsImage: art).resizable().scaledToFill() }
                        else { Image(systemName: "music.note").font(.largeTitle).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.white.opacity(0.1)) }
                    }
                    .frame(width: 130, height: 130).clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(t.title).font(.headline).lineLimit(1)
                        Text("\(t.artist) — \(t.album)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        Slider(value: Binding(get: { scrub ?? min(t.position, t.duration) }, set: { scrub = $0 }),
                               in: 0...max(1, t.duration)) { editing in
                            if !editing, let s = scrub { music.seek(s); scrub = nil }
                        }
                        HStack {
                            Text(Logic.clock(scrub ?? t.position)); Spacer(); Text("-" + Logic.clock(t.duration - (scrub ?? t.position)))
                        }.font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                        HStack(spacing: 14) {
                            IconButton(symbol: "shuffle", label: "Toggle shuffle") { music.toggleShuffle() }
                            IconButton(symbol: "backward.fill", label: "Previous", size: 17) { music.previous() }
                            IconButton(symbol: t.playing ? "pause.fill" : "play.fill", label: "Play or pause", size: 22) { music.playPause() }
                            IconButton(symbol: "forward.fill", label: "Next", size: 17) { music.next() }
                            IconButton(symbol: "repeat", label: "Toggle repeat") { music.toggleRepeat() }
                            if t.app == "Music" { IconButton(symbol: "heart", label: "Favourite") { music.favorite() } }
                            Spacer()
                            Image(systemName: "speaker.wave.2")
                            Slider(value: Binding(get: { music.volume }, set: { music.setVolume($0) }), in: 0...100).frame(width: 90)
                            IconButton(symbol: "arrow.up.forward.app", label: "Open \(t.app)") { music.openPlayer() }
                        }
                    }
                }
            } else {
                VStack(spacing: 8) {
                    EmptyHint(symbol: "music.note", text: music.error ?? "Play something in Apple Music or Spotify.")
                    HStack {
                        Button("Allow access") { music.requestPermission() }
                        Button("Open Automation settings") { openSystemSettings("Privacy_Automation") }
                        Button("Retry") { music.refresh() }
                    }.controlSize(.small)
                }
            }
        }
        .onAppear { music.startPolling() }
        .onDisappear { music.stopPolling() }
    }
}
