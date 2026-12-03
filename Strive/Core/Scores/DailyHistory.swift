import Foundation

/// One stored line per day, so baselines and trends survive the watch forgetting its history.
struct DayRecord: Codable, Identifiable {
    var id: String { day }
    let day: String          // yyyy-MM-dd
    var restingHR: Int?
    var sleepMinutes: Int?
    var strain: Double?
    var readiness: Int?
    var steps: Int?
}

@MainActor
final class DailyHistory: ObservableObject {
    @Published private(set) var records: [DayRecord] = []
    private let key = "StriveDailyHistory"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([DayRecord].self, from: data) {
            records = saved
        }
    }

    static func dayKey(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter.string(from: date)
    }

    func save(_ record: DayRecord) {
        records.removeAll { $0.day == record.day }
        records.append(record)
        records.sort { $0.day < $1.day }
        if records.count > 400 { records.removeFirst(records.count - 400) }
        if let data = try? JSONEncoder().encode(records) { UserDefaults.standard.set(data, forKey: key) }
    }

    /// Median resting heart rate of the 14 days before today.
    func baselineRestingHR(before day: String) -> Int? {
        let values = records.filter { $0.day < day }.suffix(14).compactMap(\.restingHR).sorted()
        guard values.count >= 3 else { return nil }
        return values[values.count / 2]
    }

    func last(_ count: Int) -> [DayRecord] { Array(records.suffix(count)) }
}
