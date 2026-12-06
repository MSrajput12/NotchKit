import AppKit
import SwiftUI

final class TerminalModel: ObservableObject {
    static let shared = TerminalModel()
    @Published var output = ""
    @Published var busy = false
    private var process: Process?

    /// Runs one non-interactive command, only when the user presses Run.
    func run(_ command: String, in directory: String) {
        guard !busy, !command.isEmpty else { return }
        if Logic.isDestructive(command),
           !confirm("Run a command that may change or delete things?", command, action: "Run") { return }
        let p = Process()
        let pipe = Pipe()
        p.executableURL = URL(fileURLWithPath: "/bin/zsh")
        p.arguments = ["-c", command]
        p.currentDirectoryURL = URL(fileURLWithPath: directory)
        p.standardOutput = pipe
        p.standardError = pipe
        p.standardInput = FileHandle.nullDevice
        output += "$ \(command)\n"
        do { try p.run() } catch { output += error.localizedDescription + "\n"; return }
        process = p
        busy = true
        DispatchQueue.global().async {
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            DispatchQueue.main.async {
                self.output = String((self.output + String(decoding: data, as: UTF8.self)).suffix(20_000))
                self.busy = false
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 30) { if p.isRunning { p.terminate() } }
    }
    func stop() { process?.terminate() }
}

struct RepoInfo: Decodable {
    let full_name: String
    let open_issues_count: Int
    let stargazers_count: Int
    let html_url: String
}

struct DeveloperView: View {
    @ObservedObject var term = TerminalModel.shared
    @ObservedObject var store = Store.shared
    @State private var command = ""
    @State private var project: String = NSHomeDirectory()
    @AppStorage("repo") private var repo = ""
    @State private var repoStatus = ""
    @State private var repoURL: URL?

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                ScrollView {
                    Text(term.output.isEmpty ? "Runs non-interactive zsh commands (30 s limit)." : term.output)
                        .font(.system(size: 10, design: .monospaced)).textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }.defaultScrollAnchor(.bottom)
                HStack {
                    TextField("Command", text: $command).textFieldStyle(.roundedBorder).onSubmit(run)
                    Button(term.busy ? "Stop" : "Run") { term.busy ? term.stop() : run() }
                    IconButton(symbol: "doc.on.doc", label: "Copy output") { Clipboard.copy(term.output) }
                    IconButton(symbol: "trash", label: "Clear") { term.output = "" }
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack { Text("Projects").font(.caption.bold()); Spacer(); Button("Add…", action: addProject) }
                ScrollView {
                    ForEach(store.data.projects, id: \.self) { path in
                        HStack {
                            Button((path as NSString).lastPathComponent) { project = path }
                                .buttonStyle(.plain).foregroundStyle(project == path ? Color.accentColor : .white)
                            Spacer()
                            Menu("Open") {
                                Button("Finder") { NSWorkspace.shared.open(URL(fileURLWithPath: path)) }
                                Button("Terminal (run claude there for Claude Code)") { open(path, with: "com.apple.Terminal") }
                                Button("Cursor") { open(path, with: "com.todesktop.230313mzl4w4u92") }
                                Button("VS Code") { open(path, with: "com.microsoft.VSCode") }
                                Button("Remove from list") { store.data.projects.removeAll { $0 == path } }
                            }.frame(width: 70)
                        }
                    }
                }
                TextField("GitHub owner/repo, then Return", text: $repo).textFieldStyle(.roundedBorder).onSubmit(fetchRepo)
                HStack {
                    Text(repoStatus).font(.caption2).lineLimit(2)
                    if let u = repoURL { Button("Open") { NSWorkspace.shared.open(u) } }
                }
            }.frame(width: 240)
        }.controlSize(.small)
    }

    private func run() { term.run(command, in: project) }

    private func addProject() {
        let url: URL? = whileHoldingOpen {
            let p = NSOpenPanel()
            p.canChooseDirectories = true
            p.canChooseFiles = false
            p.level = .popUpMenu
            return p.runModal() == .OK ? p.url : nil
        }
        if let path = url?.path, !store.data.projects.contains(path) { store.data.projects.append(path) }
    }

    private func open(_ path: String, with bundleID: String) {
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            IslandState.shared.flash("App not installed"); return
        }
        NSWorkspace.shared.open([URL(fileURLWithPath: path)], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
    }

    /// Public repositories only; no token is stored.
    private func fetchRepo() {
        repoURL = nil
        guard repo.split(separator: "/").count == 2,
              let url = URL(string: "https://api.github.com/repos/\(repo)") else { repoStatus = "Use owner/repo"; return }
        repoStatus = "Loading…"
        URLSession.shared.dataTask(with: url) { data, _, error in
            let info = data.flatMap { try? JSONDecoder().decode(RepoInfo.self, from: $0) }
            DispatchQueue.main.async {
                if let info {
                    repoStatus = "★ \(info.stargazers_count) · \(info.open_issues_count) open issues + PRs"
                    repoURL = URL(string: info.html_url)
                } else {
                    repoStatus = error?.localizedDescription ?? "Not found, private, or rate limited"
                }
            }
        }.resume()
    }
}
