import SwiftUI
import Charts

// Health tab: live heart rate plus what the watch measured (today's activity, heart rate and SpO2 over 24 hours)
struct VitalsSections: View {
    @ObservedObject var link: WatchLink

    private var heartSamples: [(Date, Int)] {
        link.healthSamples.compactMap { s in s.heartRate.flatMap { $0 > 0 && $0 < 250 ? (s.time, $0) : nil } }
    }
    // Gaps over 15 minutes (watch off the wrist) split the line instead of drawing a straight bridge
    private var heartSegments: [(time: Date, bpm: Int, segment: Int)] {
        var segment = 0
        var previous: Date?
        return heartSamples.map { time, bpm in
            if let previous, time.timeIntervalSince(previous) > 15 * 60 { segment += 1 }
            previous = time
            return (time, bpm, segment)
        }
    }
    private var spo2Samples: [(Date, Int)] {
        link.healthSamples.compactMap { s in s.spo2.flatMap { $0 >= 70 && $0 <= 100 ? (s.time, $0) : nil } }
    }
    private var restingHeartRate: Int? { link.healthSamples.last { ($0.restingHeartRate ?? 0) > 0 }?.restingHeartRate }

    var body: some View {
        HeartRateSection(link: link)

        Section {
            if let totals = link.healthTotals {
                HStack {
                    tile("Steps", "\(totals.steps)", "shoeprints.fill", Theme.steps)
                    tile("Calories", "\(totals.calories >= 10_000 ? totals.calories / 1000 : totals.calories)", "flame.fill", Theme.move)
                    tile("km", String(format: "%.1f", Double(totals.distance) / 1000), "location.fill", Theme.sky)
                }
            } else {
                placeholder
            }
        } header: {
            Text("Today")
        }

        Section {
            if link.sleepSegments.isEmpty {
                placeholder
            } else {
                let total = link.sleepSegments.reduce(0.0) { $0 + $1.end.timeIntervalSince($1.start) }
                let deep = link.sleepSegments.filter { $0.type == 0x07 }.reduce(0.0) { $0 + $1.end.timeIntervalSince($1.start) }
                HStack(alignment: .firstTextBaseline) {
                    Text(Self.hours(total)).font(.metric(34)).foregroundStyle(Theme.ink).monospacedDigit()
                    Spacer()
                    Text("Deep \(Self.hours(deep)) · \(Int(deep / max(total, 1) * 100))%")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Chart(link.sleepSegments, id: \.start) { segment in
                    RectangleMark(xStart: .value("", segment.start), xEnd: .value("", segment.end),
                                  y: .value("", Self.stageName(segment.type)))
                        .foregroundStyle(Self.stageColor(segment.type))
                }
                .chartYScale(domain: ["Light", "Deep"] + Set(link.sleepSegments.map { Self.stageName($0.type) })
                    .subtracting(["Light", "Deep"]).sorted())
                .frame(height: 110)
            }
        } header: {
            Text("Sleep")
        }

        Section {
            if heartSamples.isEmpty {
                placeholder
            } else {
                summary(heartSamples.map(\.1), unit: "BPM", extra: restingHeartRate.map { "Resting \($0)" })
                Chart(heartSegments, id: \.time) { point in
                    LineMark(x: .value("", point.time), y: .value("BPM", point.bpm), series: .value("", point.segment))
                        .foregroundStyle(Theme.heart)
                        .interpolationMethod(.monotone)
                }
                .chartYScale(domain: ((heartSamples.map(\.1).min() ?? 40) - 10)...((heartSamples.map(\.1).max() ?? 120) + 10))
                .frame(height: 140)
            }
        } header: {
            Text("Heart rate · 24 h")
        }

        Section {
            if spo2Samples.isEmpty {
                placeholder
            } else {
                summary(spo2Samples.map(\.1), unit: "%", extra: nil)
                Chart(spo2Samples, id: \.0) { time, value in
                    PointMark(x: .value("", time), y: .value("%", value))
                        .foregroundStyle(Theme.oxygen)
                }
                .chartYScale(domain: 85...100)
                .frame(height: 120)
            }
        } header: {
            Text("Blood oxygen · 24 h")
        } footer: {
            Text(footerText)
        }
    }

    private var footerText: String {
        if link.healthLoading { return "Reading from the watch…" }
        if let error = link.healthError { return error }
        if let updated = link.healthUpdated {
            return "Updated \(updated.formatted(date: .omitted, time: .shortened))"
        }
        return ""
    }

    @ViewBuilder private var placeholder: some View {
        if link.healthLoading {
            HStack { ProgressView(); Text("Reading from the watch…").foregroundStyle(.secondary) }
        } else {
            Text("No data yet").foregroundStyle(.secondary)
        }
    }

    private func tile(_ title: String, _ value: String, _ icon: String, _ color: Color) -> some View {
        VStack(spacing: 8) {
            IconBadge(icon: icon, color: color, size: 36)
            Text(value).font(.metric(20)).foregroundStyle(Theme.ink).monospacedDigit()
            Text(title).font(.caption).foregroundStyle(Theme.secondaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }

    private func summary(_ values: [Int], unit: String, extra: String?) -> some View {
        let average = values.reduce(0, +) / max(values.count, 1)
        return HStack(alignment: .firstTextBaseline) {
            Text("\(values.last ?? 0)").font(.metric(34)).foregroundStyle(Theme.ink).monospacedDigit()
            Text(unit).foregroundStyle(.secondary)
            Spacer()
            VStack(alignment: .trailing) {
                Text("min \(values.min() ?? 0) · avg \(average) · max \(values.max() ?? 0)")
                if let extra { Text(extra) }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    static func stageName(_ type: UInt8) -> String {
        switch type {
        case 0x06: "Light"
        case 0x07: "Deep"
        default: String(format: "0x%02X", type)
        }
    }

    static func stageColor(_ type: UInt8) -> Color {
        switch type {
        case 0x06: Theme.sleep.opacity(0.5)
        case 0x07: Theme.sleep
        default: .gray
        }
    }

    static func hours(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds / 60)
        return "\(minutes / 60)h \(minutes % 60)m"
    }
}
