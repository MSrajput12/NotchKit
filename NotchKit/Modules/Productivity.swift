import SwiftUI
import AppKit
import UserNotifications

/// Pomodoro. The end date is persisted, so a running timer survives relaunch and sleep.
final class FocusModel: ObservableObject {
    static let shared = FocusModel()
    @Published var remaining: Double = 25 * 60
    @Published var running = false
    @Published var minutes = 25
    @Published var isFocus = true
    private var end: Date?
    private var timer: Timer?
    private let d = UserDefaults.standard

    init() {
        if let saved = d.object(forKey: "focusEnd") as? Date, saved > Date() {
            end = saved
            isFocus = d.bool(forKey: "focusIsFocus")
            minutes = max(1, d.integer(forKey: "focusMinutes"))
            remaining = saved.timeIntervalSinceNow
            running = true
            tickEverySecond()
        }
    }

    func select(minutes: Int, focus: Bool) {
        reset()
        self.minutes = minutes
        isFocus = focus
        remaining = Double(minutes * 60)
    }

    func toggle() {
        if running {
            remaining = max(0, end?.timeIntervalSinceNow ?? remaining)
            halt()
        } else {
            if remaining <= 0 { remaining = Double(minutes * 60) }
            end = Date().addingTimeInterval(remaining)
            running = true
            d.set(end, forKey: "focusEnd")
            d.set(isFocus, forKey: "focusIsFocus")
            d.set(minutes, forKey: "focusMinutes")
            notify(after: remaining)
            tickEverySecond()
        }
    }

    func reset() { halt(); remaining = Double(minutes * 60) }

    private func halt() {
        running = false
        end = nil
        timer?.invalidate()
        d.removeObject(forKey: "focusEnd")
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["focus"])
    }

    private func tickEverySecond() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self, let end = self.end else { return }
            self.remaining = max(0, end.timeIntervalSinceNow)
            if self.remaining <= 0 {
                if self.isFocus { Store.shared.data.focusSessions.append(Date()) }
                self.running = false
                self.end = nil
                self.timer?.invalidate()
                self.d.removeObject(forKey: "focusEnd")
                NSSound(named: "Glass")?.play()
                IslandState.shared.flash("Timer finished")
            }
        }
    }

    private func notify(after seconds: Double) {
        let center = UNUserNotificationCenter.current()
        let focus = isFocus
        center.requestAuthorization(options: [.alert, .sound]) { ok, _ in
            guard ok, seconds > 1 else { return }
            let c = UNMutableNotificationContent()
            c.title = focus ? "Focus session complete" : "Break is over"
            c.sound = .default
            center.add(UNNotificationRequest(identifier: "focus", content: c,
                                             trigger: UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)))
        }
    }

    /// Consecutive days, ending today or yesterday, with at least one session.
    var streak: Int {
        let cal = Calendar.current
        let days = Set(Store.shared.data.focusSessions.map { cal.startOfDay(for: $0) })
        var day = cal.startOfDay(for: Date())
        if !days.contains(day) { day = cal.date(byAdding: .day, value: -1, to: day) ?? day }
        var n = 0
        while days.contains(day), let previous = cal.date(byAdding: .day, value: -1, to: day) { n += 1; day = previous }
        return n
    }
}

struct FocusView: View {
    @ObservedObject var focus = FocusModel.shared
    @ObservedObject var store = Store.shared
    @ObservedObject var settings = Settings.shared
    @State private var custom = 45

    private var todayKey: String { Date().formatted(.iso8601.year().month().day()) }

    var body: some View {
        HStack(spacing: 8) {
            Card(title: focus.isFocus ? "Focus timer" : "Break") {
                Text(Logic.clock(focus.remaining)).font(.system(size: 34, weight: .semibold).monospacedDigit())
                ProgressView(value: min(1, max(0, 1 - focus.remaining / Double(focus.minutes * 60))))
                HStack {
                    Button(focus.running ? "Pause" : "Start") { focus.toggle() }
                    Button("Reset") { focus.reset() }
                }
                HStack {
                    Button("25") { focus.select(minutes: 25, focus: true) }
                    Button("Short 5") { focus.select(minutes: 5, focus: false) }
                    Button("Long 15") { focus.select(minutes: 15, focus: false) }
                }.controlSize(.small)
                Stepper("Custom \(custom) min", value: $custom, in: 1...180).font(.caption)
                    .onChange(of: custom) { focus.select(minutes: custom, focus: true) }
            }
            Card(title: "History") {
                let today = store.data.focusSessions.filter { Calendar.current.isDateInToday($0) }.count
                Text("\(today) sessions today")
                Text("\(focus.streak)-day streak").foregroundStyle(.secondary)
                ScrollView {
                    ForEach(store.data.focusSessions.suffix(20).reversed(), id: \.self) {
                        Text($0.formatted(date: .abbreviated, time: .shortened)).font(.caption2)
                    }
                }
            }
            Card(title: "Water and breathing") {
                let count = store.data.water[todayKey] ?? 0
                Gauge(value: Double(min(count, settings.waterTarget)), in: 0...Double(max(1, settings.waterTarget)), label: {
                    Text("💧")
                }, currentValueLabel: {
                    Text("\(count)")
                })
                .gaugeStyle(.accessoryCircular)
                HStack {
                    Button("+1 glass") { store.data.water[todayKey] = count + 1 }
                    Button("−1") { store.data.water[todayKey] = max(0, count - 1) }
                }
                Stepper("Target \(settings.waterTarget)", value: $settings.waterTarget, in: 1...20).font(.caption)
                Button("2-minute breathing break") { focus.select(minutes: 2, focus: false); focus.toggle() }.controlSize(.small)
            }
        }
    }
}

struct TodoView: View {
    @ObservedObject var store = Store.shared
    @State private var title = ""
    @State private var category = ""
    @State private var priority = 1
    @State private var query = ""
    @State private var editing: UUID?
    @State private var hasDue = false
    @State private var due = Date()

    private var shown: [TodoItem] {
        store.data.todos.filter { query.isEmpty || "\($0.title) \($0.category)".localizedCaseInsensitiveContains(query) }
            .sorted { ($0.done ? 0 : 1, $0.priority) > ($1.done ? 0 : 1, $1.priority) }
    }

    var body: some View {
        VStack(spacing: 5) {
            HStack {
                TextField("Task", text: $title).onSubmit(save)
                TextField("Category", text: $category).frame(width: 90)
                Picker("", selection: $priority) { Text("Low").tag(0); Text("Med").tag(1); Text("High").tag(2) }.frame(width: 80)
                Toggle("Due", isOn: $hasDue)
                if hasDue { DatePicker("", selection: $due, displayedComponents: .date).frame(width: 100) }
                Button(editing == nil ? "Add" : "Save", action: save).disabled(title.isEmpty)
            }.textFieldStyle(.roundedBorder)
            TextField("Search tasks", text: $query).textFieldStyle(.roundedBorder)
            ScrollView {
                ForEach(shown) { t in
                    HStack {
                        IconButton(symbol: t.done ? "checkmark.circle.fill" : "circle", label: "Toggle done") {
                            if let i = store.data.todos.firstIndex(where: { $0.id == t.id }) { store.data.todos[i].done.toggle() }
                        }
                        Text(t.title).strikethrough(t.done)
                        if t.priority == 2 { Text("High").font(.caption2).foregroundStyle(.red) }
                        Text(t.category).font(.caption2).foregroundStyle(.secondary)
                        Spacer()
                        if let d = t.due { Text(d, style: .date).font(.caption2).foregroundStyle(.secondary) }
                        IconButton(symbol: "pencil", label: "Edit") {
                            editing = t.id; title = t.title; category = t.category; priority = t.priority
                            hasDue = t.due != nil; due = t.due ?? Date()
                        }
                        IconButton(symbol: "trash", label: "Delete") { store.data.todos.removeAll { $0.id == t.id } }
                    }
                }
            }
        }
    }

    private func save() {
        guard !title.isEmpty else { return }
        var item = store.data.todos.first { $0.id == editing } ?? TodoItem()
        item.title = title; item.category = category; item.priority = priority; item.due = hasDue ? due : nil
        if let i = store.data.todos.firstIndex(where: { $0.id == item.id }) { store.data.todos[i] = item }
        else { store.data.todos.append(item) }
        editing = nil; title = ""; category = ""; priority = 1; hasDue = false
    }
}
