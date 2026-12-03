import SwiftUI
import Charts

/// An icon in a softly tinted circle, the app's one way of showing an icon next to a value.
struct IconBadge: View {
    let icon: String
    let color: Color
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.13), in: Circle())
    }
}

/// A single ring with the value in the middle (detail pages).
struct Dial: View {
    let progress: Double?          // 0...1, nil when there is no data yet
    let value: String
    let unit: String?
    let caption: String
    let color: Color
    var size: CGFloat = 104

    @State private var shown: Double = 0

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle().stroke(color.opacity(0.14), lineWidth: size * 0.09)
                Circle()
                    .trim(from: 0, to: shown)
                    .stroke(color, style: StrokeStyle(lineWidth: size * 0.09, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text(value)
                        .font(.metric(size * 0.26))
                        .foregroundStyle(Theme.ink)
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    if let unit {
                        Text(unit).font(.caption).foregroundStyle(Theme.secondaryText)
                    }
                }
                .padding(.horizontal, size * 0.16)
            }
            .frame(width: size, height: size)
            Text(caption).font(.subheadline).foregroundStyle(Theme.secondaryText)
        }
        .onAppear { animate() }
        .onChange(of: progress) { _, _ in animate() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(caption) \(value) \(unit ?? "")")
    }

    private func animate() {
        withAnimation(.spring(response: 0.9, dampingFraction: 0.85)) { shown = min(max(progress ?? 0, 0), 1) }
    }
}

/// Concentric rings, outermost first, each on a pale track of its own colour.
struct Rings: View {
    struct Ring { let progress: Double; let color: Color }
    let rings: [Ring]
    var size: CGFloat = 88
    var width: CGFloat = 11
    var gap: CGFloat = 4

    var body: some View {
        ZStack {
            ForEach(rings.indices, id: \.self) { index in
                let ring = rings[index]
                ZStack {
                    Circle().stroke(ring.color.opacity(0.15), lineWidth: width)
                    Circle()
                        .trim(from: 0, to: min(max(ring.progress, 0), 1))
                        .stroke(ring.color, style: StrokeStyle(lineWidth: width, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .padding(CGFloat(index) * (width + gap) + width / 2)
            }
        }
        .frame(width: size, height: size)
        .animation(.spring(response: 0.9, dampingFraction: 0.85), value: rings.map(\.progress))
    }
}

/// A small smooth line for a card's corner.
struct Sparkline: View {
    let values: [Double]
    let color: Color

    var body: some View {
        if values.count >= 2 {
            Chart(values.indices, id: \.self) { index in
                AreaMark(x: .value("", index), y: .value("", values[index]))
                    .foregroundStyle(LinearGradient(colors: [color.opacity(0.25), color.opacity(0)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.catmullRom)
                LineMark(x: .value("", index), y: .value("", values[index]))
                    .foregroundStyle(color)
                    .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
                    .interpolationMethod(.catmullRom)
            }
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .chartYScale(domain: (values.min() ?? 0)...max((values.max() ?? 1), (values.min() ?? 0) + 1))
        }
    }
}

/// A card row: icon, a big value with its unit, a caption, and optionally a sparkline on the right.
struct StatRow: View {
    let icon: String
    let color: Color
    let value: String
    var unit: String? = nil
    let caption: String
    var trend: [Double] = []

    var body: some View {
        HStack(spacing: 14) {
            IconBadge(icon: icon, color: color, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value).font(.metric(26)).foregroundStyle(Theme.ink).monospacedDigit()
                    if let unit { Text(unit).font(.subheadline).foregroundStyle(Theme.ink) }
                }
                Text(caption).font(.caption).foregroundStyle(Theme.secondaryText)
            }
            Spacer(minLength: 8)
            Sparkline(values: trend, color: color)
                .frame(width: 88, height: 38)
        }
        .card(padding: 16)
    }
}

/// Icon, value and label for a two-column grid. All tiles have the same height.
struct MetricTile: View {
    let title: String
    let value: String
    var unit: String? = nil
    var icon: String
    var color: Color
    var footnote: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            IconBadge(icon: icon, color: color, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(value).font(.metric(24)).foregroundStyle(Theme.ink).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.7)
                    if let unit { Text(unit).font(.caption).foregroundStyle(Theme.secondaryText) }
                }
                Text(title).font(.caption).foregroundStyle(Theme.secondaryText)
                // Always reserve the line, so tiles side by side stay the same size
                Text(footnote ?? " ").font(.caption2).foregroundStyle(Theme.secondaryText).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 16)
    }
}

/// Horizontal progress bar with label and "x / target".
struct ProgressBar: View {
    let title: String
    let value: Double
    let target: Double
    let unit: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(title).font(.subheadline).foregroundStyle(Theme.ink)
                Spacer()
                Text("\(Int(value.rounded())) / \(Int(target)) \(unit)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Theme.secondaryText)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(color.opacity(0.14))
                    Capsule().fill(color)
                        .frame(width: proxy.size.width * min(value / max(target, 1), 1))
                }
            }
            .frame(height: 8)
        }
    }
}

/// Section title on the dashboards.
struct SectionTitle: View {
    let text: String
    var trailing: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text).font(.title3.weight(.semibold)).foregroundStyle(Theme.ink)
            Spacer()
            if let trailing {
                Text(trailing).font(.subheadline).foregroundStyle(Theme.secondaryText)
            }
        }
    }
}

/// Placeholder shown inside a card when a source has nothing to show yet.
struct EmptyNote: View {
    let text: String
    var icon = "circle.dashed"

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(icon: icon, color: Theme.secondaryText, size: 36)
            Text(text).font(.subheadline).foregroundStyle(Theme.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Mon…Sun of this week, today highlighted, a dot under days with a record. Tapping picks a day.
struct WeekStrip: View {
    @Binding var selection: Date
    var marked: (Date) -> Bool = { _ in false }

    private var days: [Date] {
        let calendar = Calendar.current
        let start = calendar.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(days, id: \.self) { day in
                let selected = Calendar.current.isDate(day, inSameDayAs: selection)
                let future = day > Date()
                Button { selection = day } label: {
                    VStack(spacing: 8) {
                        Text(day.formatted(.dateTime.weekday(.abbreviated)))
                            .font(.caption)
                            .foregroundStyle(selected ? .white : Theme.secondaryText)
                        Text(day.formatted(.dateTime.day()))
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(selected ? Theme.orange : Theme.ink)
                            .frame(width: 30, height: 30)
                            .background(selected ? Color.white : .clear, in: Circle())
                        Circle()
                            .fill(marked(day) && !selected ? Theme.orange : .clear)
                            .frame(width: 5, height: 5)
                    }
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity)
                    .background(selected ? Theme.orange : .clear, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(future)
                .opacity(future ? 0.45 : 1)
            }
        }
        .animation(.spring(duration: 0.35), value: selection)
    }
}

/// Daily / Weekly / Monthly style pills.
struct PillPicker<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 10) {
            ForEach(options, id: \.0) { value, title in
                Button { selection = value } label: {
                    Text(title)
                        .font(.subheadline)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .foregroundStyle(selection == value ? Theme.accent : Theme.secondaryText)
                        .background(selection == value ? Theme.accent.opacity(0.13) : Theme.fill, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .animation(.spring(duration: 0.3), value: selection)
    }
}
