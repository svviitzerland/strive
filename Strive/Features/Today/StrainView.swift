import SwiftUI
import Charts

struct StrainView: View {
    let scores: DayScores
    @EnvironmentObject private var link: WatchLink
    @EnvironmentObject private var history: DailyHistory

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Dial(progress: scores.strain.map { $0 / 21 }, value: scores.strain.map { String(format: "%.1f", $0) } ?? "–",
                     unit: "of 21", caption: "Strain", color: Theme.strain, size: 180)
                    .padding(.vertical, 8)
                HeartChart(samples: link.healthSamples.filter { Calendar.current.isDateInToday($0.time) })
                HistoryChart(title: "Strain · 30 days",
                             points: history.last(30).compactMap { r in r.strain.map { (r.day, $0) } }, color: Theme.strain)
                ExplainCard(text: "Rest day 4–7 · lifting 10–14 · hard effort 16+")
            }
            .padding(16)
        }
        .background(Theme.background)
        .navigationTitle("Strain")
    }
}
