import SwiftUI

private struct GeoResponse: Decodable {
    struct Place: Decodable { let name: String; let latitude: Double; let longitude: Double }
    let results: [Place]?
}
private struct Forecast: Decodable {
    struct Current: Decodable { let temperature_2m: Double; let weather_code: Int }
    struct Daily: Decodable { let time: [String]; let temperature_2m_max: [Double]; let temperature_2m_min: [Double]; let weather_code: [Int] }
    let current: Current
    let daily: Daily
}

struct WeatherView: View {
    @ObservedObject var settings = Settings.shared
    @State private var forecast: Forecast?
    @State private var place = ""
    @State private var error = ""

    private func symbol(_ code: Int) -> String {
        switch code {
        case 0: return "sun.max.fill"
        case 1...3: return "cloud.sun.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51...67, 80...82: return "cloud.rain.fill"
        case 71...77, 85, 86: return "cloud.snow.fill"
        default: return "cloud.bolt.rain.fill"
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            Card(title: "Weather") {
                if !settings.weatherOn {
                    Text("Sends only the city name you type to open-meteo.com.").font(.caption)
                    Button("Turn on weather") { settings.weatherOn = true; Task { await load() } }
                } else {
                    TextField("City, then Return", text: $settings.city).textFieldStyle(.roundedBorder)
                        .onSubmit { Task { await load() } }
                    if let f = forecast {
                        Label("\(place)  \(Int(f.current.temperature_2m.rounded()))°C", systemImage: symbol(f.current.weather_code)).font(.title3)
                        HStack(spacing: 12) {
                            ForEach(0..<min(4, f.daily.time.count, f.daily.weather_code.count), id: \.self) { i in
                                VStack {
                                    Text(String(f.daily.time[i].suffix(5))).font(.caption2)
                                    Image(systemName: symbol(f.daily.weather_code[i]))
                                    Text("\(Int(f.daily.temperature_2m_max[i]))°/\(Int(f.daily.temperature_2m_min[i]))°").font(.caption2)
                                }
                            }
                        }
                    }
                    Text(error).font(.caption2).foregroundStyle(.red)
                    Button("Turn off") { settings.weatherOn = false; forecast = nil }.controlSize(.small)
                }
            }
            Card(title: "World clock") {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    ForEach(["Asia/Kolkata", "Asia/Dubai", "Europe/London", "America/New_York"], id: \.self) { id in
                        HStack {
                            Text(id.split(separator: "/").last.map { $0.replacingOccurrences(of: "_", with: " ") } ?? id)
                            Spacer()
                            Text(time(context.date, id)).monospacedDigit()
                        }.font(.caption)
                    }
                }
            }
        }
        .task { if settings.weatherOn { await load() } }
    }

    private func time(_ date: Date, _ zone: String) -> String {
        let f = DateFormatter()
        f.timeStyle = .short
        f.timeZone = TimeZone(identifier: zone)
        return f.string(from: date)
    }

    @MainActor private func load() async {
        error = ""
        var geo = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        geo.queryItems = [URLQueryItem(name: "name", value: settings.city), URLQueryItem(name: "count", value: "1")]
        do {
            let (gd, _) = try await URLSession.shared.data(from: geo.url!)
            guard let p = try JSONDecoder().decode(GeoResponse.self, from: gd).results?.first else { error = "City not found"; return }
            let url = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(p.latitude)&longitude=\(p.longitude)&current=temperature_2m,weather_code&daily=weather_code,temperature_2m_max,temperature_2m_min&timezone=auto")!
            let (fd, _) = try await URLSession.shared.data(from: url)
            forecast = try JSONDecoder().decode(Forecast.self, from: fd)
            place = p.name
        } catch {
            self.error = error.localizedDescription
        }
    }
}
