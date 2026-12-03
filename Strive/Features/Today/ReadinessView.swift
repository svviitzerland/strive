import SwiftUI
import Charts

// Detail pages behind the dashboard dials and tiles. Each explains what the number is made of.

struct ReadinessView: View {
    let scores: DayScores
    @EnvironmentObject private var history: DailyHistory

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Dial(progress: scores.readiness.map { Double($0) / 100 }, value: scores.readiness.map { "\($0)%" } ?? "–",
                     unit: nil, caption: "Readiness", color: scores.readiness.map(Theme.readinessColor) ?? Theme.readiness, size: 180)
                    .padding(.vertical, 8)
                HStack(spacing: 10) {
                    MetricTile(title: "Resting HR", value: scores.restingHR.map(String.init) ?? "–", unit: "bpm",
                               icon: "heart.fill", color: Theme.heart,
                               footnote: scores.baselineHR.map { "14-day baseline \($0)" } ?? "Baseline after 3 days")
                    MetricTile(title: "Sleep", value: scores.sleepMinutes.map(Format.hoursMinutes) ?? "–",
                               icon: "bed.double.fill", color: Theme.sleep, footnote: "Need 8:00")
                }
                history30(\.readiness, color: Theme.readiness, title: "Readiness · 30 days")
                ExplainCard(text: "Resting heart rate vs. your 14-day baseline, plus last night's sleep.")
            }
            .padding(16)
        }
        .background(Theme.background)
        .navigationTitle("Readiness")
    }

    private func history30(_ path: KeyPath<DayRecord, Int?>, color: Color, title: String) -> some View {
        HistoryChart(title: title, points: history.last(30).compactMap { record in record[keyPath: path].map { (record.day, Double($0)) } },
                     color: color)
    }
}
