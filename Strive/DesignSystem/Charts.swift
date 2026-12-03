import SwiftUI
import Charts

/// Today's heart rate as a smooth area.
struct HeartChart: View {
    let samples: [HealthData.Sample]

    var body: some View {
        let beats = samples.compactMap { s in s.heartRate.flatMap { $0 > 30 && $0 < 230 ? (s.time, $0) : nil } }
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(text: "Heart rate", trailing: beats.isEmpty ? nil : "max \(beats.map(\.1).max()!) bpm")
            if beats.isEmpty {
                EmptyNote(text: "No heart rate yet today", icon: "heart")
            } else {
                Chart(beats, id: \.0) { time, bpm in
                    AreaMark(x: .value("", time), y: .value("bpm", bpm))
                        .foregroundStyle(LinearGradient(colors: [Theme.heart.opacity(0.25), Theme.heart.opacity(0)],
                                                        startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.catmullRom)
                    LineMark(x: .value("", time), y: .value("bpm", bpm))
                        .foregroundStyle(Theme.heart)
                        .lineStyle(StrokeStyle(lineWidth: 2.2))
                        .interpolationMethod(.catmullRom)
                }
                .chartYScale(domain: ((beats.map(\.1).min() ?? 50) - 10)...((beats.map(\.1).max() ?? 120) + 10))
                .softAxes()
                .frame(height: 160)
            }
        }
        .card()
    }
}

/// A day-by-day history as a smooth area with the latest point marked, like a statistics screen.
struct HistoryChart: View {
    let title: String
    let points: [(String, Double)]
    let color: Color

    var body: some View {
        if points.count >= 2 {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(text: title)
                Chart {
                    ForEach(points, id: \.0) { day, value in
                        AreaMark(x: .value("", String(day.suffix(5))), y: .value("", value))
                            .foregroundStyle(LinearGradient(colors: [color.opacity(0.28), color.opacity(0)],
                                                            startPoint: .top, endPoint: .bottom))
                            .interpolationMethod(.catmullRom)
                        LineMark(x: .value("", String(day.suffix(5))), y: .value("", value))
                            .foregroundStyle(color)
                            .lineStyle(StrokeStyle(lineWidth: 2.5))
                            .interpolationMethod(.catmullRom)
                    }
                    if let last = points.last {
                        PointMark(x: .value("", String(last.0.suffix(5))), y: .value("", last.1))
                            .symbol { Circle().strokeBorder(color, lineWidth: 3).background(Circle().fill(Theme.card)).frame(width: 14, height: 14) }
                    }
                }
                .chartXAxis(.hidden)
                .softAxes()
                .frame(height: 150)
            }
            .card()
        }
    }
}

/// One line of context under a detail page.
struct ExplainCard: View {
    let text: String
    var body: some View {
        HStack(spacing: 12) {
            IconBadge(icon: "info", color: Theme.accent, size: 32)
            Text(text).font(.footnote).foregroundStyle(Theme.secondaryText)
        }
        .card(padding: 14)
    }
}

extension View {
    /// Quiet y axis labels on the leading side, no grid noise.
    func softAxes() -> some View {
        chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { _ in
                AxisGridLine().foregroundStyle(Theme.hairline)
                AxisValueLabel().foregroundStyle(Theme.secondaryText)
            }
        }
    }
}
