import SwiftUI

/// A WHOOP-style dial: thick arc on a dim track, the value in the middle, a caption underneath.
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
                Circle()
                    .stroke(color.opacity(0.16), style: StrokeStyle(lineWidth: size * 0.085, lineCap: .round))
                Circle()
                    .trim(from: 0, to: shown)
                    .stroke(color, style: StrokeStyle(lineWidth: size * 0.085, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: color.opacity(0.45), radius: 6)
                VStack(spacing: 0) {
                    Text(value)
                        .font(.metric(size * 0.27))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    if let unit {
                        Text(unit).font(.caption2.weight(.semibold)).foregroundStyle(Theme.secondaryText)
                    }
                }
                .padding(.horizontal, size * 0.14)
            }
            .frame(width: size, height: size)
            Text(caption.uppercased())
                .font(.caption2.weight(.bold))
                .tracking(1.2)
                .foregroundStyle(color)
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

/// Concentric activity rings in the Apple Fitness manner (outermost first).
struct Rings: View {
    struct Ring { let progress: Double; let color: Color }
    let rings: [Ring]
    var size: CGFloat = 88
    var width: CGFloat = 11

    var body: some View {
        ZStack {
            ForEach(rings.indices, id: \.self) { index in
                let inset = CGFloat(index) * (width + 3)
                let ring = rings[index]
                ZStack {
                    Circle().stroke(ring.color.opacity(0.18), lineWidth: width)
                    Circle()
                        .trim(from: 0, to: min(ring.progress, 1))
                        .stroke(ring.color, style: StrokeStyle(lineWidth: width, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .padding(inset + width / 2)
            }
        }
        .frame(width: size, height: size)
        .animation(.spring(response: 0.9, dampingFraction: 0.85), value: rings.map(\.progress))
    }
}

/// Small label + big value, for grids of vitals.
struct MetricTile: View {
    let title: String
    let value: String
    var unit: String? = nil
    var icon: String
    var color: Color
    var footnote: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(color)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(.metric(26)).monospacedDigit()
                if let unit { Text(unit).font(.caption.weight(.semibold)).foregroundStyle(Theme.secondaryText) }
            }
            if let footnote {
                Text(footnote).font(.caption2).foregroundStyle(Theme.secondaryText)
            }
        }
        .card(padding: 14)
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
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(Int(value.rounded())) / \(Int(target)) \(unit)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Theme.secondaryText)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(color.opacity(0.16))
                    Capsule().fill(color)
                        .frame(width: proxy.size.width * min(value / max(target, 1), 1))
                }
            }
            .frame(height: 8)
        }
    }
}

/// Section title used on the dashboards (bigger and tighter than List headers).
struct SectionTitle: View {
    let text: String
    var trailing: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text).font(.title3.weight(.bold))
            Spacer()
            if let trailing {
                Text(trailing).font(.caption).foregroundStyle(Theme.secondaryText)
            }
        }
        .padding(.top, 8)
    }
}

/// Placeholder shown inside a card when a source has nothing to show yet.
struct EmptyNote: View {
    let text: String
    var icon = "circle.dashed"

    var body: some View {
        Label(text, systemImage: icon)
            .font(.subheadline)
            .foregroundStyle(Theme.secondaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
