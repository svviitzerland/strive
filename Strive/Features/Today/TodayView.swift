import SwiftUI

// The dashboard: the week, today's three rings (readiness, strain, sleep), activity with its curve through the day,
// then training, food and vitals.
struct TodayView: View {
    @EnvironmentObject private var link: WatchLink
    @EnvironmentObject private var store: StriveStore
    @EnvironmentObject private var history: DailyHistory
    let openWatch: () -> Void

    @State private var scores = DayScores()
    @State private var day = Date()
    @State private var showingSettings = false

    private var isToday: Bool { Calendar.current.isDateInToday(day) }
    /// A past day comes from the phone's own record of it.
    private var record: DayRecord? {
        let key = Self.dayKey.string(from: day)
        return history.last(14).first { $0.day == key }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    WeekStrip(selection: $day) { date in
                        let key = Self.dayKey.string(from: date)
                        return history.last(14).contains { $0.day == key && $0.readiness != nil }
                    }
                    ringsCard
                    if isToday {
                        coach
                        activity
                        trainingCard
                        nutritionCard
                        vitals
                    } else if let steps = record?.steps {
                        StatRow(icon: "shoeprints.fill", color: Theme.steps, value: "\(steps)", unit: "steps", caption: "Steps")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
            }
            .page()
            .refreshable { await reload() }
            .toolbar(.hidden, for: .navigationBar)
            .task { recompute() }
            .onChange(of: link.healthUpdated) { _, _ in recompute() }
            .onChange(of: store.profile?.birthYear) { _, _ in recompute() }
        }
    }

    private func reload() async {
        link.loadHealth()
        await store.refresh()
        // loadHealth runs on its own task: wait for it so the spinner means something
        for _ in 0..<40 where link.healthLoading { try? await Task.sleep(for: .milliseconds(250)) }
        recompute()
    }

    private func recompute() {
        scores = ScoreBuilder.build(link: link, history: history, birthYear: store.profile?.birthYear)
    }

    private static let dayKey: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    // MARK: Header

    private var header: some View {
        HStack {
            Button { showingSettings = true } label: {
                Text(String(store.profile?.name?.prefix(1) ?? "S"))
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(Theme.teal, in: Circle())
            }
            .buttonStyle(.plain)
            .sheet(isPresented: $showingSettings) { SettingsView() }
            Spacer()
            Text(isToday ? "Today, \(day.formatted(.dateTime.month(.wide).day()))"
                         : day.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                .font(.title3)
                .foregroundStyle(Theme.ink)
            Spacer()
            Button(action: openWatch) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "applewatch")
                        .font(.title2)
                        .foregroundStyle(link.isPaired ? Theme.teal : Theme.secondaryText)
                        .frame(width: 48, height: 48)
                    Circle()
                        .fill(link.isPaired ? Theme.teal : Theme.orange)
                        .frame(width: 9, height: 9)
                        .offset(x: -8, y: 8)
                }
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 8)
    }

    // MARK: Rings

    private var shown: (readiness: Int?, strain: Double?, sleep: Int?) {
        isToday ? (scores.readiness, scores.strain, scores.sleepMinutes)
                : (record?.readiness, record?.strain, record?.sleepMinutes)
    }

    private var ringsCard: some View {
        let values = shown
        return HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 18) {
                NavigationLink { ReadinessView(scores: scores) } label: {
                    legend("heart.circle.fill", "Readiness", values.readiness.map { "\($0)%" }, Theme.readiness)
                }
                NavigationLink { StrainView(scores: scores) } label: {
                    legend("flame.fill", "Strain", values.strain.map { String(format: "%.1f", $0) }, Theme.strain)
                }
                NavigationLink { SleepView() } label: {
                    legend("moon.fill", "Sleep", values.sleep.map(Format.hoursMinutes), Theme.sleep)
                }
            }
            .buttonStyle(.plain)
            Spacer(minLength: 0)
            Rings(rings: [.init(progress: Double(values.readiness ?? 0) / 100, color: Theme.readiness),
                          .init(progress: (values.strain ?? 0) / 21, color: Theme.strain),
                          .init(progress: Double(values.sleep ?? 0) / DayScores.sleepNeedMinutes, color: Theme.sleep)],
                  size: 150, width: 16, gap: 5)
        }
        .padding(.vertical, 6)
        .card()
    }

    private func legend(_ icon: String, _ title: String, _ value: String?, _ color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.title3).foregroundStyle(color).frame(width: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.subheadline).foregroundStyle(Theme.ink)
                Text(value ?? "–").font(.metric(17)).foregroundStyle(Theme.secondaryText).monospacedDigit()
            }
        }
    }

    // One sentence that ties readiness to today's plan
    @ViewBuilder private var coach: some View {
        if let text = coachText {
            HStack(spacing: 12) {
                IconBadge(icon: "sparkles", color: Theme.teal, size: 34)
                Text(text).font(.subheadline).foregroundStyle(Theme.ink)
            }
            .card(padding: 14)
        }
    }

    private var coachText: String? {
        let session = store.trainedToday.map { "\($0.title) done. Recover well." }
            ?? store.nextDay.map { "Next up: \($0.name)." }
        guard let readiness = scores.readiness else { return link.isPaired ? session : nil }
        let advice: String
        switch readiness {
        case 67...: advice = "You're recovered, a good day to push."
        case 34..<67: advice = "Train, but keep a rep in reserve."
        default: advice = "Go lighter today and sleep early."
        }
        return [advice, session].compactMap { $0 }.joined(separator: " ")
    }

    // MARK: Activity

    /// Today's samples summed per hour, for the sparklines.
    private func hourly(_ value: (HealthData.Sample) -> Int?) -> [Double] {
        let calendar = Calendar.current
        var buckets = [Double](repeating: 0, count: calendar.component(.hour, from: Date()) + 1)
        for sample in link.healthSamples where calendar.isDateInToday(sample.time) {
            if let v = value(sample) { buckets[min(calendar.component(.hour, from: sample.time), buckets.count - 1)] += Double(v) }
        }
        // Cumulative reads as "how the day built up", which is what the curve should show
        return buckets.reduce(into: []) { $0.append(($0.last ?? 0) + $1) }
    }

    @ViewBuilder private var activity: some View {
        if let totals = link.healthTotals {
            VStack(spacing: 12) {
                StatRow(icon: "shoeprints.fill", color: Theme.steps, value: "\(totals.steps)", unit: "steps",
                        caption: String(format: "%.1f km", Double(totals.distance) / 1000), trend: hourly { $0.steps })
                StatRow(icon: "flame.fill", color: Theme.move, value: "\(totals.calories)", unit: "kcal",
                        caption: "Active calories", trend: hourly { $0.calories })
            }
        }
    }

    // MARK: Training

    private var trainingCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(text: "Training", trailing: store.program?.name)
            if !store.available {
                EmptyNote(text: "Add your database to see training", icon: "dumbbell")
            } else if let done = store.trainedToday {
                NavigationLink { WorkoutDetailView(workout: done) } label: { WorkoutRow(workout: done) }
                    .buttonStyle(.plain)
            } else if let day = store.nextDay {
                let plan = store.plan(for: day)
                HStack(spacing: 14) {
                    IconBadge(icon: "dumbbell.fill", color: Theme.sky, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(day.name).font(.headline).foregroundStyle(Theme.ink)
                        Text("\(plan.count) exercises · \(plan.reduce(0) { $0 + $1.sets }) sets")
                            .font(.caption).foregroundStyle(Theme.secondaryText)
                    }
                }
                NavigationLink { WorkoutLoggerView(day: day) } label: { Label("Start workout", systemImage: "play.fill") }
                    .buttonStyle(.pill)
            } else {
                EmptyNote(text: "No active program", icon: "dumbbell")
            }
        }
        .card()
    }

    // MARK: Nutrition

    @ViewBuilder private var nutritionCard: some View {
        if store.available {
            let eaten = store.eatenToday, target = store.targets
            let left = Int(target.calories - eaten.calories)
            HStack(spacing: 18) {
                Rings(rings: [.init(progress: eaten.calories / max(target.calories, 1), color: Theme.move),
                              .init(progress: eaten.protein / max(target.protein, 1), color: Theme.teal)],
                      size: 76, width: 9)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Nutrition").font(.caption).foregroundStyle(Theme.secondaryText)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(left >= 0 ? "\(left)" : "+\(-left)").font(.metric(26)).foregroundStyle(Theme.ink).monospacedDigit()
                        Text(left >= 0 ? "kcal left" : "kcal over").font(.subheadline).foregroundStyle(Theme.ink)
                    }
                    Text("Protein \(Int(eaten.protein)) of \(Int(target.protein)) g").font(.caption).foregroundStyle(Theme.teal)
                }
                Spacer()
            }
            .card()
        }
    }

    // MARK: Vitals

    private var vitals: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(text: "Vitals")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                NavigationLink { VitalsView() } label: {
                    MetricTile(title: "Resting heart rate", value: scores.restingHR.map(String.init) ?? "–", unit: "bpm",
                               icon: "heart.fill", color: Theme.heart, footnote: scores.baselineHR.map { "Baseline \($0)" })
                }
                NavigationLink { VitalsView() } label: {
                    MetricTile(title: "Heart rate", value: scores.averageHR.map(String.init) ?? "–", unit: "avg",
                               icon: "waveform.path.ecg", color: Theme.heart, footnote: scores.maxHR.map { "Max \($0)" })
                }
                NavigationLink { VitalsView() } label: {
                    MetricTile(title: "Blood oxygen", value: scores.spo2.map(String.init) ?? "–", unit: "%",
                               icon: "drop.fill", color: Theme.oxygen)
                }
                NavigationLink { BodyView() } label: {
                    MetricTile(title: "Weight", value: store.latestWeight?.weightKg.map { String(format: "%.1f", $0) } ?? "–",
                               unit: "kg", icon: "scalemass.fill", color: Theme.ink,
                               footnote: store.latestWeight.map { $0.measuredAt.formatted(.relative(presentation: .named)) })
                }
            }
            .buttonStyle(.plain)
        }
    }
}
