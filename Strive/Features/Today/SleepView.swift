import SwiftUI
import Charts

struct SleepView: View {
    @EnvironmentObject private var link: WatchLink
    @EnvironmentObject private var history: DailyHistory

    private var night: [HealthData.SleepSegment] { Metrics.lastNight(link.sleepSegments) }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                let total = Int(night.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) } / 60)
                let deep = Int(night.filter { $0.type == 0x07 }.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) } / 60)
                Dial(progress: Double(total) / DayScores.sleepNeedMinutes, value: night.isEmpty ? "–" : Format.hoursMinutes(total),
                     unit: "of 8:00", caption: "Sleep", color: Theme.sleep, size: 180)
                    .padding(.vertical, 8)
                if night.isEmpty {
                    EmptyNote(text: "No sleep recorded last night.", icon: "moon.zzz")
                        .card()
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle(text: "Stages",
                                     trailing: "\(night.first!.start.formatted(date: .omitted, time: .shortened)) – \(night.last!.end.formatted(date: .omitted, time: .shortened))")
                        Chart(night, id: \.start) { segment in
                            RectangleMark(xStart: .value("", segment.start), xEnd: .value("", segment.end),
                                          y: .value("", segment.type == 0x07 ? "Deep" : segment.type == 0x06 ? "Light" : "Other"))
                                .foregroundStyle(segment.type == 0x07 ? Theme.sleep : Theme.sleep.opacity(0.5))
                                .cornerRadius(3)
                        }
                        .chartYScale(domain: ["Light", "Deep", "Other"])
                        .frame(height: 120)
                        HStack {
                            MetricTile(title: "Deep", value: Format.hoursMinutes(deep), icon: "moon.fill", color: Theme.sleep,
                                       footnote: "\(Int(Double(deep) / Double(max(total, 1)) * 100))% of the night")
                            MetricTile(title: "Light", value: Format.hoursMinutes(total - deep), icon: "moon", color: Theme.sleep.opacity(0.7))
                        }
                    }
                    .card()
                }
                HistoryChart(title: "Sleep · 30 days (hours)",
                             points: history.last(30).compactMap { r in r.sleepMinutes.map { (r.day, Double($0) / 60) } },
                             color: Theme.sleep)
            }
            .padding(16)
        }
        .background(Theme.background)
        .navigationTitle("Sleep")
    }
}
