import SwiftUI
import AppKit

struct SnippetsView: View {
    @ObservedObject var store = Store.shared
    @State private var query = ""
    @State private var draft: Snippet?

    private var shown: [Snippet] {
        store.data.snippets
            .filter { query.isEmpty || "\($0.title) \($0.content) \($0.category)".localizedCaseInsensitiveContains(query) }
            .sorted { ($0.favorite ? 1 : 0, $0.uses) > ($1.favorite ? 1 : 0, $1.uses) }
    }

    var body: some View {
        if draft != nil { editor } else { list }
    }

    private var list: some View {
        VStack(spacing: 6) {
            HStack {
                TextField("Search snippets", text: $query).textFieldStyle(.roundedBorder)
                Button("New") { draft = Snippet() }
            }
            if shown.isEmpty { EmptyHint(symbol: "text.bubble", text: "No snippets. Press New to add one.") }
            else {
                ScrollView {
                    ForEach(shown) { s in
                        HStack {
                            Button { use(s) } label: {
                                HStack {
                                    Text(s.icon)
                                    VStack(alignment: .leading) {
                                        Text(s.title).font(.callout.bold())
                                        Text("\(s.category) · \(s.content)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                    Spacer()
                                }.contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .hoverHighlight()
                            .draggable(s.content)
                            IconButton(symbol: s.favorite ? "star.fill" : "star", label: "Favourite") { update(s) { $0.favorite.toggle() } }
                            IconButton(symbol: "pencil", label: "Edit") { draft = s }
                            IconButton(symbol: "plus.square.on.square", label: "Duplicate") {
                                var c = s; c.id = UUID(); c.title += " copy"; c.uses = 0; c.created = Date()
                                store.data.snippets.append(c)
                            }
                            IconButton(symbol: "trash", label: "Delete") {
                                if confirm("Delete “\(s.title)”?", "This cannot be undone.", action: "Delete") {
                                    store.data.snippets.removeAll { $0.id == s.id }
                                }
                            }
                        }
                        .padding(6)
                        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
        }
    }

    private var editor: some View {
        let b = Binding(get: { draft ?? Snippet() }, set: { draft = $0 })
        return VStack(spacing: 6) {
            HStack {
                TextField("Icon", text: b.icon).frame(width: 44)
                TextField("Title", text: b.title)
                TextField("Category", text: b.category).frame(width: 120)
            }.textFieldStyle(.roundedBorder)
            // Select part of the text and press Cmd-C to copy just that selection.
            TextEditor(text: b.content).font(.body).scrollContentBackground(.hidden)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            HStack {
                Spacer()
                Button("Cancel") { draft = nil }
                Button("Save") {
                    guard let s = draft else { return }
                    if let i = store.data.snippets.firstIndex(where: { $0.id == s.id }) { store.data.snippets[i] = s }
                    else { store.data.snippets.append(s) }
                    draft = nil
                }
                .disabled(b.wrappedValue.title.isEmpty || b.wrappedValue.content.isEmpty)
            }
        }
    }

    private func update(_ s: Snippet, _ change: (inout Snippet) -> Void) {
        if let i = store.data.snippets.firstIndex(where: { $0.id == s.id }) { change(&store.data.snippets[i]) }
    }
    private func use(_ s: Snippet) {
        Clipboard.copy(s.content)
        update(s) { $0.uses += 1; $0.lastUsed = Date() }
    }
}

struct NotesView: View {
    @ObservedObject var store = Store.shared
    @State private var selected: UUID?
    @State private var query = ""

    private var shown: [Note] {
        store.data.notes.filter { query.isEmpty || $0.text.localizedCaseInsensitiveContains(query) }
            .sorted { ($0.pinned ? 1 : 0, $0.updated) > ($1.pinned ? 1 : 0, $1.updated) }
    }

    var body: some View {
        HStack(spacing: 8) {
            VStack {
                HStack {
                    TextField("Search", text: $query).textFieldStyle(.roundedBorder)
                    IconButton(symbol: "square.and.pencil", label: "New note") {
                        let n = Note(); store.data.notes.append(n); selected = n.id
                    }
                }
                Button("Open Apple Notes") { NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Notes.app")) }
                    .controlSize(.small)
                ScrollView {
                    ForEach(shown) { n in
                        Button { selected = n.id } label: {
                            HStack {
                                if n.pinned { Image(systemName: "pin.fill").font(.caption2) }
                                Text(n.text.isEmpty ? "New note" : n.text).lineLimit(1)
                                Spacer()
                            }
                            .padding(5)
                            .background(selected == n.id ? Color.white.opacity(0.16) : .clear, in: RoundedRectangle(cornerRadius: 8))
                            .contentShape(Rectangle())
                        }.buttonStyle(.plain).hoverHighlight()
                    }
                }
            }.frame(width: 200)

            if let i = store.data.notes.firstIndex(where: { $0.id == selected }) {
                let note = store.data.notes[i]
                VStack {
                    // Binding by id, so deleting a note can never index out of range.
                    TextEditor(text: Binding(
                        get: { store.data.notes.first { $0.id == note.id }?.text ?? "" },
                        set: { v in
                            if let j = store.data.notes.firstIndex(where: { $0.id == note.id }) {
                                store.data.notes[j].text = v; store.data.notes[j].updated = Date()
                            }
                        }))
                    .font(.body).scrollContentBackground(.hidden)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                    HStack {
                        Spacer()
                        Button(note.pinned ? "Unpin" : "Pin") {
                            if let j = store.data.notes.firstIndex(where: { $0.id == note.id }) { store.data.notes[j].pinned.toggle() }
                        }
                        Button("Copy") { Clipboard.copy(note.text) }
                        Button("Delete", role: .destructive) {
                            if confirm("Delete this note?", "This cannot be undone.", action: "Delete") {
                                selected = nil; store.data.notes.removeAll { $0.id == note.id }
                            }
                        }
                    }
                }
            } else {
                EmptyHint(symbol: "note.text", text: "Select or create a note. Notes save automatically.")
            }
        }
    }
}
