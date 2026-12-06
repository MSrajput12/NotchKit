import Foundation
import Combine

struct Snippet: Codable, Identifiable, Equatable {
    var id = UUID()
    var title = ""
    var content = ""
    var category = "General"
    var icon = "💬"
    var favorite = false
    var created = Date()
    var lastUsed: Date?
    var uses = 0
}

struct Note: Codable, Identifiable, Equatable {
    var id = UUID()
    var text = ""
    var pinned = false
    var updated = Date()
}

struct TodoItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var title = ""
    var done = false
    var priority = 1
    var due: Date?
    var category = ""
}

struct ShelfItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var bookmark: Data
    var name: String
    var added = Date()
}

struct ColorEntry: Codable, Identifiable, Equatable {
    var id = UUID()
    var r: Double
    var g: Double
    var b: Double
    var favorite = false
}

struct AppData: Codable {
    var version = 1
    var snippets: [Snippet] = []
    var notes: [Note] = []
    var todos: [TodoItem] = []
    var shelf: [ShelfItem] = []
    var colors: [ColorEntry] = []
    var favoriteApps: [String] = []
    var projects: [String] = []
    var focusSessions: [Date] = []
    var water: [String: Int] = [:]
}

/// Local JSON database with atomic writes and a one-step backup.
final class Store: ObservableObject {
    static let shared = Store()
    @Published var data: AppData { didSet { scheduleSave() } }
    @Published var lastError: String?

    private let url: URL
    private var pending: DispatchWorkItem?

    init(directory: URL? = nil) {
        let dir = directory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("NotchKit", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("data.json")
        var loaded = Store.read(url)
        if loaded == nil, FileManager.default.fileExists(atPath: url.path) {
            // Keep the unreadable file for manual recovery, then fall back to the backup.
            let bad = dir.appendingPathComponent("data.corrupt-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.copyItem(at: url, to: bad)
            loaded = Store.read(url.appendingPathExtension("bak"))
        }
        data = loaded ?? AppData()
    }

    static func read(_ url: URL) -> AppData? {
        guard let raw = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(AppData.self, from: raw)
    }

    private func scheduleSave() {
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.saveNow() }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
    }

    func saveNow() {
        pending?.cancel()
        do {
            let raw = try JSONEncoder().encode(data)
            let bak = url.appendingPathExtension("bak")
            if FileManager.default.fileExists(atPath: url.path) {
                try? FileManager.default.removeItem(at: bak)
                try? FileManager.default.copyItem(at: url, to: bak)
            }
            try raw.write(to: url, options: .atomic)
        } catch {
            lastError = "Could not save: \(error.localizedDescription)"
        }
    }

    func export(to target: URL) throws { try JSONEncoder().encode(data).write(to: target, options: .atomic) }

    func importData(from source: URL) throws {
        data = try JSONDecoder().decode(AppData.self, from: Data(contentsOf: source))
    }
}
