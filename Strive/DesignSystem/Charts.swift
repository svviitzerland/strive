import SwiftUI
import Charts

struct HeartChart: View {
    let samples: [HealthData.Sample]

    var body: some View {
        let beats = samples.compactMap { s in s.heartRate.flatMap { $0 > 30 && $0 < 230 ? (s.time, $0) : nil } }
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(text: "Heart rate today", trailing: beats.isEmpty ? nil : "max \(beats.map(\.1).max()!)")
            if beats.isEmpty {
                EmptyNote(text: "No heart rate recorded yet today.", icon: "heart")
            } else {
                Chart(beats, id: \.0) { time, bpm in
                    AreaMark(x: .value("", time), y: .value("bpm", bpm))
                        .foregroundStyle(LinearGradient(colors: [Theme.heart.opacity(0.45), .clear], startPoint: .top, endPoint: .bottom))
                    LineMark(x: .value("", time), y: .value("bpm", bpm)).foregroundStyle(Theme.heart)
                }
                .frame(height: 150)
            }
        }
        .card()
    }
}

struct HistoryChart: View {
    let title: String
    let points: [(String, Double)]
    let color: Color

    var body: some View {
        if points.count >= 2 {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(text: title)
                Chart(points, id: \.0) { day, value in
                    BarMark(x: .value("", String(day.suffix(5))), y: .value("", value))
                        .foregroundStyle(color.gradient)
                        .cornerRadius(3)
                }
                .chartXAxis(.hidden)
                .frame(height: 120)
            }
            .card()
        }
    }
}

struct ExplainCard: View {
    let text: String
    var body: some View {
        Label(text, systemImage: "info.circle")
            .font(.footnote)
            .foregroundStyle(Theme.secondaryText)
            .card()
    }
}
