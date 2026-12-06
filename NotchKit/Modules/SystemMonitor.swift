import SwiftUI
import Darwin
import IOKit.ps

final class SystemModel: ObservableObject {
    @Published var cpu = 0.0
    @Published var cpuHistory: [Double] = []
    @Published var memUsed: UInt64 = 0
    @Published var down = 0.0
    @Published var up = 0.0
    @Published var battery: Int?
    @Published var charging = false
    @Published var diskFree: Int64 = 0
    @Published var diskTotal: Int64 = 0
    let memTotal = ProcessInfo.processInfo.physicalMemory
    private var timer: Timer?
    private var lastTicks: (busy: Double, total: Double)?
    private var lastNet: (rx: UInt64, tx: UInt64, at: Date)?

    func start() {
        sample()
        timer?.invalidate()
        let interval: Double = ProcessInfo.processInfo.isLowPowerModeEnabled ? 5 : 2
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in self?.sample() }
    }
    func stop() { timer?.invalidate(); timer = nil; lastTicks = nil; lastNet = nil }

    private func sample() { sampleCPU(); sampleMemory(); sampleNetwork(); sampleBattery(); sampleDisk() }

    private func sampleCPU() {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return }
        let t = info.cpu_ticks
        let busy = Double(t.0) + Double(t.1) + Double(t.3)
        let total = busy + Double(t.2)
        if let last = lastTicks, total > last.total {
            cpu = max(0, min(1, (busy - last.busy) / (total - last.total)))
            cpuHistory = Array((cpuHistory + [cpu]).suffix(40))
        }
        lastTicks = (busy, total)
    }

    private func sampleMemory() {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return }
        let pages = UInt64(stats.active_count) + UInt64(stats.wire_count) + UInt64(stats.compressor_page_count)
        memUsed = pages * UInt64(getpagesize())
    }

    private func sampleNetwork() {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return }
        defer { freeifaddrs(list) }
        var rx: UInt64 = 0, tx: UInt64 = 0
        var p = list
        while let cur = p {
            let name = String(cString: cur.pointee.ifa_name)
            if name.hasPrefix("en"), let addr = cur.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_LINK),
               let data = cur.pointee.ifa_data {
                let d = data.assumingMemoryBound(to: if_data.self).pointee
                rx += UInt64(d.ifi_ibytes); tx += UInt64(d.ifi_obytes)
            }
            p = cur.pointee.ifa_next
        }
        let now = Date()
        if let last = lastNet, rx >= last.rx, tx >= last.tx {
            let dt = max(0.1, now.timeIntervalSince(last.at))
            down = Double(rx - last.rx) / dt
            up = Double(tx - last.tx) / dt
        }
        lastNet = (rx, tx, now)
    }

    private func sampleBattery() {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return }
        for s in sources {
            guard let d = IOPSGetPowerSourceDescription(info, s)?.takeUnretainedValue() as? [String: Any],
                  let current = d[kIOPSCurrentCapacityKey] as? Int, let max = d[kIOPSMaxCapacityKey] as? Int, max > 0 else { continue }
            battery = current * 100 / max
            charging = (d[kIOPSIsChargingKey] as? Bool) ?? false
        }
    }

    private func sampleDisk() {
        let v = try? URL(fileURLWithPath: "/").resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey])
        diskTotal = Int64(v?.volumeTotalCapacity ?? 0)
        diskFree = v?.volumeAvailableCapacityForImportantUsage ?? 0
    }
}

struct SystemView: View {
    @StateObject private var m = SystemModel()
    private func bytes(_ v: Int64) -> String { ByteCountFormatter.string(fromByteCount: v, countStyle: .file) }

    var body: some View {
        HStack(spacing: 8) {
            Card(title: "CPU") {
                Text("\(Int(m.cpu * 100))%").font(.title2.monospacedDigit())
                GeometryReader { g in
                    Path { p in
                        for (i, v) in m.cpuHistory.enumerated() {
                            let pt = CGPoint(x: g.size.width * Double(i) / 39, y: g.size.height * (1 - v))
                            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                        }
                    }.stroke(Color.accentColor, lineWidth: 1.5)
                }
            }
            Card(title: "Memory") {
                Text(ByteCountFormatter.string(fromByteCount: Int64(m.memUsed), countStyle: .memory)).font(.title3)
                ProgressView(value: min(1, Double(m.memUsed) / Double(m.memTotal)))
                Text("of " + ByteCountFormatter.string(fromByteCount: Int64(m.memTotal), countStyle: .memory)).font(.caption)
            }
            Card(title: "Network") {
                Text("↓ \(bytes(Int64(m.down)))/s")
                Text("↑ \(bytes(Int64(m.up)))/s")
            }
            Card(title: "Battery and disk") {
                Text(m.battery.map { "🔋 \($0)%\(m.charging ? " charging" : "")" } ?? "No battery")
                if m.diskTotal > 0 {
                    ProgressView(value: min(1, max(0, 1 - Double(m.diskFree) / Double(m.diskTotal))))
                    Text("\(bytes(m.diskFree)) free").font(.caption)
                }
            }
        }
        .onAppear { m.start() }
        .onDisappear { m.stop() }
    }
}
