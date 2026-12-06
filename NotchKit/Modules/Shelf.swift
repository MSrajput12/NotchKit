import AppKit
import SwiftUI
import QuickLookThumbnailing
import UniformTypeIdentifiers

/// Holds references (bookmarks) to files. Originals are never moved or deleted unless "Move to…" is chosen.
final class ShelfModel: ObservableObject {
    static let shared = ShelfModel()
    private let store = Store.shared

    func url(for item: ShelfItem) -> URL? {
        var stale = false
        return try? URL(resolvingBookmarkData: item.bookmark, bookmarkDataIsStale: &stale)
    }

    func add(_ url: URL) {
        guard let bookmark = try? url.bookmarkData() else { IslandState.shared.flash("Could not add file"); return }
        if store.data.shelf.contains(where: { self.url(for: $0)?.path == url.path }) { return }
        store.data.shelf.append(ShelfItem(bookmark: bookmark, name: url.lastPathComponent))
    }

    func accept(_ providers: [NSItemProvider]) -> Bool {
        for p in providers {
            _ = p.loadObject(ofClass: URL.self) { url, _ in
                if let url, url.isFileURL { DispatchQueue.main.async { self.add(url) } }
            }
        }
        IslandState.shared.module = .shelf
        return !providers.isEmpty
    }

    private func runTool(_ path: String, _ args: [String], done: String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        p.terminationHandler = { proc in
            DispatchQueue.main.async { IslandState.shared.flash(proc.terminationStatus == 0 ? done : "Operation failed") }
        }
        do { try p.run() } catch { IslandState.shared.flash(error.localizedDescription) }
    }

    private func chooseFolder() -> URL? {
        whileHoldingOpen {
            let panel = NSOpenPanel()
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.canCreateDirectories = true
            panel.level = .popUpMenu
            return panel.runModal() == .OK ? panel.url : nil
        }
    }

    private func unique(_ url: URL) -> URL {
        var candidate = url
        var n = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            let base = url.deletingPathExtension().lastPathComponent
            candidate = url.deletingLastPathComponent().appendingPathComponent("\(base) \(n)")
            if !url.pathExtension.isEmpty { candidate.appendPathExtension(url.pathExtension) }
            n += 1
        }
        return candidate
    }

    func zip(_ urls: [URL]) {
        guard !urls.isEmpty, let folder = chooseFolder() else { return }
        // Stage copies so files from different folders land in one archive.
        let fm = FileManager.default
        let stage = fm.temporaryDirectory.appendingPathComponent("Archive-\(UUID().uuidString)")
        do {
            try fm.createDirectory(at: stage, withIntermediateDirectories: true)
            for u in urls { try fm.copyItem(at: u, to: unique(stage.appendingPathComponent(u.lastPathComponent))) }
        } catch { IslandState.shared.flash(error.localizedDescription); return }
        runTool("/usr/bin/ditto", ["-c", "-k", "--sequesterRsrc", stage.path,
                                   unique(folder.appendingPathComponent("Archive.zip")).path], done: "ZIP created")
    }

    func extract(_ url: URL) {
        guard let folder = chooseFolder() else { return }
        let target = unique(folder.appendingPathComponent(url.deletingPathExtension().lastPathComponent))
        runTool("/usr/bin/ditto", ["-x", "-k", url.path, target.path], done: "Extracted")
    }

    func toPNG(_ url: URL) {
        guard let folder = chooseFolder() else { return }
        let target = unique(folder.appendingPathComponent(url.deletingPathExtension().lastPathComponent + ".png"))
        runTool("/usr/bin/sips", ["-s", "format", "png", url.path, "--out", target.path], done: "Converted to PNG")
    }

    func move(_ item: ShelfItem) {
        guard let source = url(for: item), let folder = chooseFolder() else { return }
        let target = unique(folder.appendingPathComponent(source.lastPathComponent))
        do {
            try FileManager.default.moveItem(at: source, to: target)
            store.data.shelf.removeAll { $0.id == item.id }
            add(target)
        } catch { IslandState.shared.flash(error.localizedDescription) }
    }

    func share(_ urls: [URL], airDrop: Bool) {
        guard !urls.isEmpty else { return }
        if airDrop {
            NSApp.activate(ignoringOtherApps: true)
            NSSharingService(named: .sendViaAirDrop)?.perform(withItems: urls)
        } else if let view = NSApp.windows.first(where: { $0 is IslandPanel })?.contentView {
            IslandState.shared.pinned = true
            NSSharingServicePicker(items: urls).show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
        }
    }
}

struct Thumbnail: View {
    let url: URL
    @State private var image: NSImage?
    var body: some View {
        Image(nsImage: image ?? NSWorkspace.shared.icon(forFile: url.path))
            .resizable().scaledToFit()
            .task(id: url) {
                let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: 64, height: 64),
                                                           scale: 2, representationTypes: .thumbnail)
                image = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).nsImage
            }
    }
}

struct ShelfView: View {
    @ObservedObject var store = Store.shared
    @ObservedObject var state = IslandState.shared
    @State private var selection = Set<UUID>()
    private let model = ShelfModel.shared

    private var selectedURLs: [URL] {
        store.data.shelf.filter { selection.isEmpty || selection.contains($0.id) }.compactMap { model.url(for: $0) }
    }

    var body: some View {
        VStack(spacing: 6) {
            if store.data.shelf.isEmpty {
                EmptyHint(symbol: "tray.and.arrow.down", text: "Drag files onto the notch to hold them here.")
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) { ForEach(store.data.shelf) { cell($0) } }
                }
                HStack {
                    Text(selection.isEmpty ? "Actions apply to all" : "\(selection.count) selected").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("Copy") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.writeObjects(selectedURLs as [NSURL])
                        state.flash("Copied")
                    }
                    Button("ZIP…") { model.zip(selectedURLs) }
                    Button("Share") { model.share(selectedURLs, airDrop: false) }
                    Button("AirDrop") { model.share(selectedURLs, airDrop: true) }
                    Button("Clear shelf") { store.data.shelf.removeAll(); selection.removeAll() }
                }
            }
        }
        .padding(4)
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [6]))
            .foregroundStyle(Color.accentColor).opacity(state.dropTargeted ? 1 : 0))
    }

    @ViewBuilder private func cell(_ item: ShelfItem) -> some View {
        let url = model.url(for: item)
        VStack(spacing: 3) {
            if let url { Thumbnail(url: url).frame(width: 64, height: 56) }
            else { Image(systemName: "questionmark.folder").font(.largeTitle).frame(width: 64, height: 56) }
            Text(item.name).font(.caption).lineLimit(1)
            Text(url.map(detail) ?? "Missing").font(.system(size: 9)).foregroundStyle(.secondary)
            Text(item.added, style: .date).font(.system(size: 9)).foregroundStyle(.secondary)
        }
        .frame(width: 96).padding(6)
        .background(selection.contains(item.id) ? Color.accentColor.opacity(0.35) : Color.white.opacity(0.07),
                    in: RoundedRectangle(cornerRadius: 10))
        .onTapGesture(count: 2) { if let url { NSWorkspace.shared.open(url) } }
        .onTapGesture { if selection.remove(item.id) == nil { selection.insert(item.id) } }
        .onDrag { url.flatMap { NSItemProvider(contentsOf: $0) } ?? NSItemProvider() }
        .contextMenu {
            if let url {
                Button("Open") { NSWorkspace.shared.open(url) }
                Button("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                Button("Move to…") { model.move(item) }
                if url.pathExtension.lowercased() == "zip" { Button("Extract…") { model.extract(url) } }
                if UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true {
                    Button("Convert to PNG…") { model.toPNG(url) }
                }
            }
            Button("Remove from shelf") { store.data.shelf.removeAll { $0.id == item.id }; selection.remove(item.id) }
        }
    }

    private func detail(_ url: URL) -> String {
        let v = try? url.resourceValues(forKeys: [.fileSizeKey, .isDirectoryKey])
        if v?.isDirectory == true { return "Folder" }
        let size = ByteCountFormatter.string(fromByteCount: Int64(v?.fileSize ?? 0), countStyle: .file)
        return "\(url.pathExtension.uppercased()) · \(size)"
    }
}
