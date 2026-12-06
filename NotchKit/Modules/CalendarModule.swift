import EventKit
import SwiftUI
import AppKit

final class CalendarModel: ObservableObject {
    static let shared = CalendarModel()
    private let store = EKEventStore()
    @Published var events: [EKEvent] = []
    @Published var reminders: [EKReminder] = []
    @Published var authorized = EKEventStore.authorizationStatus(for: .event) == .fullAccess
    @Published var remindersAuthorized = EKEventStore.authorizationStatus(for: .reminder) == .fullAccess

    init() {
        NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in self?.refresh() }
    }

    func requestAccess() {
        if EKEventStore.authorizationStatus(for: .event) == .denied { openSystemSettings("Privacy_Calendars"); return }
        store.requestFullAccessToEvents { ok, _ in DispatchQueue.main.async { self.authorized = ok; self.refresh() } }
    }

    func requestReminders() {
        if EKEventStore.authorizationStatus(for: .reminder) == .denied { openSystemSettings("Privacy_Reminders"); return }
        store.requestFullAccessToReminders { ok, _ in DispatchQueue.main.async { self.remindersAuthorized = ok; self.refresh() } }
    }

    func refresh() {
        if authorized {
            let start = Calendar.current.startOfDay(for: Date())
            let end = Calendar.current.date(byAdding: .day, value: 2, to: start) ?? start
            events = store.events(matching: store.predicateForEvents(withStart: start, end: end, calendars: nil))
                .filter { $0.endDate > Date() }.sorted { $0.startDate < $1.startDate }
        }
        if remindersAuthorized {
            let p = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
            store.fetchReminders(matching: p) { list in DispatchQueue.main.async { self.reminders = list ?? [] } }
        }
    }

    func complete(_ r: EKReminder) {
        r.isCompleted = true
        do { try store.save(r, commit: true) } catch { IslandState.shared.flash(error.localizedDescription) }
        refresh()
    }

    func addReminder(_ title: String) {
        guard let list = store.defaultCalendarForNewReminders() else { IslandState.shared.flash("No reminder list"); return }
        let r = EKReminder(eventStore: store)
        r.title = title
        r.calendar = list
        do { try store.save(r, commit: true) } catch { IslandState.shared.flash(error.localizedDescription) }
        refresh()
    }
}

struct CalendarView: View {
    @ObservedObject var model = CalendarModel.shared
    @State private var newReminder = ""

    var body: some View {
        HStack(spacing: 8) {
            Card(title: "Today and tomorrow") {
                if !model.authorized {
                    Text("Needed to show your events.").font(.caption)
                    Button("Allow Calendar") { model.requestAccess() }
                } else if model.events.isEmpty {
                    Text("No upcoming events").font(.caption).foregroundStyle(.secondary)
                } else {
                    ScrollView {
                        ForEach(Array(model.events.enumerated()), id: \.offset) { _, e in
                            HStack {
                                Capsule().fill(Color(nsColor: e.calendar.color)).frame(width: 3, height: 30)
                                VStack(alignment: .leading) {
                                    Text(e.title ?? "Event").font(.caption.bold()).lineLimit(1)
                                    HStack(spacing: 4) {
                                        Text(e.startDate, format: .dateTime.weekday().hour().minute())
                                        if e.startDate > Date() { Text("· in"); Text(e.startDate, style: .relative) }
                                        if let l = e.location, !l.isEmpty { Text("· \(l)") }
                                    }.font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                            }
                        }
                    }
                }
            }
            Card(title: "Reminders") {
                if !model.remindersAuthorized {
                    Button("Allow Reminders") { model.requestReminders() }
                } else {
                    TextField("New reminder, then Return", text: $newReminder).textFieldStyle(.roundedBorder)
                        .onSubmit { if !newReminder.isEmpty { model.addReminder(newReminder); newReminder = "" } }
                    ScrollView {
                        ForEach(model.reminders, id: \.calendarItemIdentifier) { r in
                            HStack {
                                IconButton(symbol: "circle", label: "Complete") { model.complete(r) }
                                Text(r.title ?? "").font(.caption).lineLimit(1)
                                Spacer()
                            }
                        }
                    }
                }
                HStack {
                    Button("Refresh") { model.refresh() }
                    Button("Open Calendar") { NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Calendar.app")) }
                }.controlSize(.small)
            }
        }
        .onAppear { model.refresh() }
    }
}
