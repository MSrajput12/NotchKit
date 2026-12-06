import SwiftUI

struct HomeView: View {
    @ObservedObject var music = MusicModel.shared
    @ObservedObject var calendar = CalendarModel.shared
    @ObservedObject var focus = FocusModel.shared
    @ObservedObject var store = Store.shared
    @ObservedObject var settings = Settings.shared

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        return h < 12 ? "Good morning" : h < 17 ? "Good afternoon" : "Good evening"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(greeting) · \(Date().formatted(date: .complete, time: .omitted))").font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 8) {
                Card(title: "Now playing") {
                    if let t = music.track {
                        Text(t.title).font(.callout.bold()).lineLimit(1)
                        Text(t.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        HStack {
                            IconButton(symbol: "backward.fill", label: "Previous") { music.previous() }
                            IconButton(symbol: t.playing ? "pause.fill" : "play.fill", label: "Play or pause") { music.playPause() }
                            IconButton(symbol: "forward.fill", label: "Next") { music.next() }
                        }
                    } else {
                        Text("Nothing playing in Music or Spotify").font(.caption).foregroundStyle(.secondary)
                    }
                }
                Card(title: "Next event") {
                    if !calendar.authorized {
                        Button("Allow Calendar") { calendar.requestAccess() }
                    } else if let e = calendar.events.first(where: { $0.endDate > Date() && !$0.isAllDay }) {
                        Text(e.title ?? "Event").font(.callout.bold()).lineLimit(2)
                        Text(e.startDate, style: .time).font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text("Nothing else today").font(.caption).foregroundStyle(.secondary)
                    }
                }
                Card(title: "Focus") {
                    Text(Logic.clock(focus.remaining)).font(.title2.monospacedDigit())
                    Button(focus.running ? "Pause" : "Start") { focus.toggle() }
                }
                Card(title: "Today") {
                    let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
                    let p = Logic.dayProgress(minuteNow: (c.hour ?? 0) * 60 + (c.minute ?? 0),
                                              startMinute: settings.workStart, endMinute: settings.workEnd)
                    Text("\(Int(p * 100))% of workday").font(.caption)
                    ProgressView(value: p)
                    Text("\(store.data.todos.filter { !$0.done }.count) tasks open").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .onAppear { calendar.refresh() }
    }
}
