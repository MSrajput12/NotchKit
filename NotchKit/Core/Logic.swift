import Foundation

enum Logic {
    static func clock(_ seconds: Double) -> String {
        let s = max(0, Int(seconds.rounded()))
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
                         : String(format: "%d:%02d", s / 60, s % 60)
    }

    /// Fraction of the working day that has passed, 0...1.
    static func dayProgress(minuteNow: Int, startMinute: Int, endMinute: Int) -> Double {
        guard endMinute > startMinute else { return 0 }
        return min(1, max(0, Double(minuteNow - startMinute) / Double(endMinute - startMinute)))
    }

    static func isDestructive(_ command: String) -> Bool {
        let pattern = #"(^|[;&|]\s*|\bsudo\s+)(rm|rmdir|dd|mkfs\S*|diskutil|shutdown|reboot|kill|killall|pkill|mv|chmod|chown)\b|>|\bgit\s+(reset|clean|push)\b|\bfind\b.*-delete"#
        return command.range(of: pattern, options: .regularExpression) != nil
    }

    static func hsl(r: Double, g: Double, b: Double) -> (h: Int, s: Int, l: Int) {
        let mx = max(r, g, b), mn = min(r, g, b), d = mx - mn
        let l = (mx + mn) / 2
        var h = 0.0, s = 0.0
        if d > 0 {
            s = d / (1 - abs(2 * l - 1))
            if mx == r { h = ((g - b) / d).truncatingRemainder(dividingBy: 6) }
            else if mx == g { h = (b - r) / d + 2 }
            else { h = (r - g) / d + 4 }
            h *= 60
            if h < 0 { h += 360 }
        }
        return (Int(h.rounded()), Int((s * 100).rounded()), Int((l * 100).rounded()))
    }
}
