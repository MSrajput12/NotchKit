import AppKit
import SwiftUI

struct Clip: Identifiable, Codable, Equatable {
    var id = UUID()
    var text: String?
    var image: Data?
    var files: [String]?
    var pinned = false
    var date = Date()
}

/// Opt-in clipboard history, stored locally in its own file.
final class ClipboardModel: ObservableObject {
    static let shared = ClipboardModel()
    @Published var clips: [Clip] = [] { didSet { save() } }
    @Published var privacy = false
    private var timer: Timer?
    private var lastCount = NSPasteboard.general.changeCount
    private let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("NotchKit/clipboard.json")
    private let excluded: Set<String> = ["com.agilebits.onepassword7", "com.1password.1password", "com.bitwarden.desktop",
                                         "com.apple.keychainaccess", "com.apple.Passwords"]

    init() {
        if let d = try? Data(contentsOf: url), let c = try? JSONDecoder().decode([Clip].self, from: d) { clips = c }
        if Settings.shared.clipboardOn { start() }
    }

    func setEnabled(_ on: Bool) {
        Settings.shared.clipboardOn = on
        if on { start() } else { timer?.invalidate(); timer = nil }
    }

    private func start() {
        lastCount = NSPasteboard.general.changeCount
        timer?.invalidate()
        // macOS has no clipboard-change notification, so a light changeCount check is required.
        timer = Timer.scheduledTimer(withTimeInterval: 0.8, repeats: true) { [weak self] _ in self?.check() }
        timer?.tolerance = 0.3
    }

    private func check() {
        let pb = NSPasteboard.general
        guard pb.changeCount != lastCount else { return }
        lastCount = pb.changeCount
        guard !privacy else { return }
        let types = pb.types?.map(\.rawValue) ?? []
        if types.contains("org.nspasteboard.ConcealedType") || types.contains("org.nspasteboard.TransientType") { return }
        if let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier, excluded.contains(front) { return }

        var clip = Clip()
        if let files = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !files.isEmpty {
            clip.files = files.map(\.path)
        } else if let s = pb.string(forType: .string), !s.isEmpty, s.utf8.count < 200_000 {
            clip.text = s
        } else if let data = pb.data(forType: .png) ?? pb.data(forType: .tiff), data.count < 4_000_000 {
            clip.image = data
        } else { return }

        let pinned = clips.contains { $0.pinned && $0.text == clip.text && $0.image == clip.image && $0.files == clip.files }
        if pinned { return }
        var next = clips.filter { !($0.text == clip.text && $0.image == clip.image && $0.files == clip.files) }
        next.insert(clip, at: 0)
        var unpinned = 0
        clips = next.filter { c in
            if c.pinned { return true }
            unpinned += 1
            return unpinned <= Settings.shared.clipboardLimit
        }
    }

    func copy(_ c: Clip) {
        let pb = NSPasteboard.general
        pb.clearContents()
        if let t = c.text { pb.setString(t, forType: .string) }
        else if let f = c.files { pb.writeObjects(f.map { URL(fileURLWithPath: $0) as NSURL }) }
        else if let d = c.image, let img = NSImage(data: d) { pb.writeObjects([img]) }
        lastCount = pb.changeCount
        IslandState.shared.flash("Copied")
    }

    private func save() {
        guard let d = try? JSONEncoder().encode(clips) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? d.write(to: url, options: .atomic)
    }
}

struct ClipboardView: View {
    @ObservedObject var model = ClipboardModel.shared
    @ObservedObject var settings = Settings.shared
    @State private var query = ""

    private var shown: [Clip] {
        model.clips.filter { c in
            query.isEmpty || (c.text ?? c.files?.joined(separator: " ") ?? "").localizedCaseInsensitiveContains(query)
        }.sorted { ($0.pinned ? 1 : 0, $0.date) > ($1.pinned ? 1 : 0, $1.date) }
    }

    var body: some View {
        if !settings.clipboardOn {
            VStack(spacing: 8) {
                Text("Clipboard history is off. When on, NotchKit saves what you copy to a file on this Mac only. Items marked private by password managers are skipped, but not every app marks them.")
                    .font(.callout).multilineTextAlignment(.center)
                Button("Turn on history") { model.setEnabled(true) }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 6) {
                HStack {
                    TextField("Search clipboard", text: $query).textFieldStyle(.roundedBorder)
                    Toggle("Privacy", isOn: $model.privacy).toggleStyle(.switch).controlSize(.mini)
                    Button("Turn off") { model.setEnabled(false) }
                    Button("Clear all") {
                        if confirm("Clear all clipboard history?", "Pinned items are removed too.", action: "Clear") { model.clips = [] }
                    }
                }
                if shown.isEmpty { EmptyHint(symbol: "doc.on.clipboard", text: "Copy something to see it here.") }
                else {
                    ScrollView(.horizontal) {
                        LazyHStack(spacing: 8) { ForEach(shown) { cell($0) } }
                    }
                }
            }
        }
    }

    private func cell(_ c: Clip) -> some View {
        VStack(alignment: .leading) {
            HStack {
                Text(c.image != nil ? "Image" : c.files != nil ? "Files" : (c.text?.hasPrefix("http") == true ? "Link" : "Text"))
                    .font(.caption2.bold()).foregroundStyle(.secondary)
                Spacer()
                IconButton(symbol: c.pinned ? "pin.fill" : "pin", label: "Pin", size: 10) {
                    if let i = model.clips.firstIndex(where: { $0.id == c.id }) { model.clips[i].pinned.toggle() }
                }
                IconButton(symbol: "trash", label: "Delete", size: 10) { model.clips.removeAll { $0.id == c.id } }
            }
            Group {
                if let d = c.image, let img = NSImage(data: d) { Image(nsImage: img).resizable().scaledToFit() }
                else { Text(c.text ?? c.files?.map { ($0 as NSString).lastPathComponent }.joined(separator: "\n") ?? "").font(.caption) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .clipped().contentShape(Rectangle())
            .onTapGesture { model.copy(c) }
        }
        .padding(8).frame(width: 150)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
    }
}
