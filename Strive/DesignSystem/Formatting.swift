import Foundation

enum Format {
    /// 452 → "7:32"
    static func hoursMinutes(_ minutes: Int) -> String { "\(minutes / 60):" + String(format: "%02d", minutes % 60) }

    /// Elapsed or remaining time: "4:05", or "1:02:09" past an hour.
    static func clock(_ seconds: TimeInterval) -> String {
        let s = max(Int(seconds), 0)
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }
}

extension Double {
    /// Accepts "72,5" as well as "72.5" (Indonesian keyboards type a comma).
    static func parse(_ text: String) -> Double? {
        Double(text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
    }
}
