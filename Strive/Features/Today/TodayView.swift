import SwiftUI
import Charts

// The dashboard: how ready you are, how much you've done, last night's sleep, then today's training and food.
struct TodayView: View {
    @EnvironmentObject private var link: WatchLink
    @EnvironmentObject private var store: StriveStore
    @EnvironmentObject private var history: DailyHistory
    let openWatch: () -> Void

    @State private var scores = DayScores()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    dials
                    coachLine
                    trainingCard
                    nutritionCard
                    activityCard
                    vitals
                    trend
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Theme.background)
            .refreshable { await reload() }
            .navigationBarHidden(true)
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

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide)).uppercased())
                    .font(.caption.weight(.bold))
                    .tracking(1)
                    .foregroundStyle(Theme.secondaryText)
                Text(greeting).font(.largeTitle.weight(.bold))
            }
            Spacer()
            Button(action: openWatch) { watchPill }
                .buttonStyle(.plain)
        }
        .padding(.top, 12)
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        let name = store.profile?.name.map { ", \($0)" } ?? ""
        switch hour {
        case 4..<11: return "Morning\(name)"
        case 11..<17: return "Afternoon\(name)"
        default: return "Evening\(name)"
        }
    }

    private var watchPill: some View {
        HStack(spacing: 6) {
            Circle().fill(link.isPaired ? Theme.readiness : (link.isConnecting ? .yellow : .gray)).frame(width: 7, height: 7)
            Image(systemName: "applewatch")
            if let battery = link.battery, link.isPaired { Text("\(battery)%").monospacedDigit() }
            if link.healthLoading { ProgressView().controlSize(.mini) }
        }
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Theme.cardRaised, in: Capsule())
    }

    // MARK: Dials

    private var dials: some View {
        HStack(alignment: .top) {
            NavigationLink { ReadinessView(scores: scores) } label: {
                Dial(progress: scores.readiness.map { Double($0) / 100 },
                     value: scores.readiness.map { "\($0)%" } ?? "–", unit: nil, caption: "Readiness",
                     color: scores.readiness.map(Theme.readinessColor) ?? Theme.readiness)
            }
            Spacer()
            NavigationLink { StrainView(scores: scores) } label: {
                Dial(progress: scores.strain.map { $0 / 21 },
                     value: scores.strain.map { String(format: "%.1f", $0) } ?? "–", unit: nil, caption: "Strain",
                     color: Theme.strain)
            }
            Spacer()
            NavigationLink { SleepView() } label: {
                Dial(progress: scores.sleepMinutes.map { Double($0) / DayScores.sleepNeedMinutes },
                     value: scores.sleepMinutes.map(Format.hoursMinutes) ?? "–", unit: nil, caption: "Sleep",
                     color: Theme.sleep)
            }
        }
        .buttonStyle(.plain)
        .card(padding: 18)
    }

    // One sentence that ties readiness to today's plan
    private var coachLine: some View {
        Group {
            if let text = coachText {
                Label(text, systemImage: "sparkle")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, 4)
            }
        }
    }

    private var coachText: String? {
        let session = store.trainedToday.map { "\($0.title) done — recover well." }
            ?? store.nextDay.map { "Next up: \($0.name)." }
        guard let readiness = scores.readiness else {
            return link.isPaired ? session : "Connect your watch to see today's readiness."
        }
        let advice: String
        switch readiness {
        case 67...: advice = "You're recovered. A good day to push."
        case 34..<67: advice = "Moderately recovered. Train, but keep a rep in reserve."
        default: advice = "Low readiness. Go lighter or prioritise sleep."
        }
        return [advice, session].compactMap { $0 }.joined(separator: " ")
    }

    // MARK: Training

    private var trainingCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(text: "Training", trailing: store.program?.name)
            if !store.available {
                connectDataNote
            } else if let done = store.trainedToday {
                NavigationLink { WorkoutDetailView(workout: done) } label: { WorkoutRow(workout: done) }
                    .buttonStyle(.plain)
            } else if let day = store.nextDay {
                let plan = store.plan(for: day)
                VStack(alignment: .leading, spacing: 4) {
                    Text(day.name).font(.title2.weight(.bold))
                    Text("\(plan.count) exercises · \(plan.reduce(0) { $0 + $1.sets }) sets")
                        .font(.subheadline).foregroundStyle(Theme.secondaryText)
                }
                NavigationLink { WorkoutLoggerView(day: day) } label: {
                    Label("Start workout", systemImage: "play.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Theme.strain, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(.white)
                }
            } else {
                EmptyNote(text: "No active program.")
            }
        }
        .card()
    }

    private var connectDataNote: some View {
        Button(action: openWatch) {
            EmptyNote(text: "Add your database to see training and food.",
                      icon: "person.crop.circle.badge.plus")
        }
        .buttonStyle(.plain)
    }

    // MARK: Nutrition

    private var nutritionCard: some View {
        let eaten = store.eatenToday, target = store.targets
        return VStack(alignment: .leading, spacing: 12) {
            SectionTitle(text: "Nutrition")
            if store.available {
                HStack(spacing: 18) {
                    Rings(rings: [.init(progress: eaten.calories / max(target.calories, 1), color: Theme.move),
                                  .init(progress: eaten.protein / max(target.protein, 1), color: Theme.protein)],
                          size: 78, width: 10)
                    VStack(alignment: .leading, spacing: 4) {
                        let left = Int(target.calories - eaten.calories)
                        Text(left >= 0 ? "\(left)" : "+\(-left)").font(.metric(30)).monospacedDigit()
                        Text(left >= 0 ? "kcal left of \(Int(target.calories))" : "kcal over target")
                            .font(.caption).foregroundStyle(Theme.secondaryText)
                        Text("Protein \(Int(eaten.protein)) / \(Int(target.protein)) g")
                            .font(.caption.weight(.semibold)).foregroundStyle(Theme.protein)
                    }
                }
            } else {
                connectDataNote
            }
        }
        .card()
    }

    // MARK: Activity

    private var activityCard: some View {
        let totals = link.healthTotals
        return VStack(alignment: .leading, spacing: 12) {
            SectionTitle(text: "Activity")
            if let totals {
                HStack(spacing: 18) {
                    Rings(rings: [.init(progress: Double(totals.steps) / 10_000, color: Theme.steps),
                                  .init(progress: Double(totals.calories) / 600, color: Theme.move)],
                          size: 78, width: 10)
                    HStack(spacing: 22) {
                        stat("\(totals.steps)", "steps", Theme.steps)
                        stat("\(totals.calories)", "active kcal", Theme.move)
                        stat(String(format: "%.1f", Double(totals.distance) / 1000), "km", .white)
                    }
                }
            } else {
                EmptyNote(text: link.isPaired ? "Pull down to read the watch." : "Watch not connected.", icon: "applewatch.slash")
            }
        }
        .card()
    }

    private func stat(_ value: String, _ label: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.metric(22)).monospacedDigit().foregroundStyle(color)
            Text(label).font(.caption2).foregroundStyle(Theme.secondaryText)
        }
    }

    // MARK: Vitals

    private var vitals: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "Vitals")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                NavigationLink { VitalsView() } label: {
                    MetricTile(title: "Resting HR", value: scores.restingHR.map(String.init) ?? "–", unit: "bpm",
                               icon: "heart.fill", color: Theme.heart,
                               footnote: scores.baselineHR.map { "Baseline \($0)" })
                }
                NavigationLink { VitalsView() } label: {
                    MetricTile(title: "Heart rate", value: scores.averageHR.map(String.init) ?? "–", unit: "avg",
                               icon: "waveform.path.ecg", color: Theme.heart,
                               footnote: scores.maxHR.map { "Max \($0) today" })
                }
                NavigationLink { VitalsView() } label: {
                    MetricTile(title: "Blood oxygen", value: scores.spo2.map(String.init) ?? "–", unit: "%",
                               icon: "lungs.fill", color: Theme.oxygen)
                }
                NavigationLink { BodyView() } label: {
                    MetricTile(title: "Weight", value: store.latestWeight?.weightKg.map { String(format: "%.1f", $0) } ?? "–",
                               unit: "kg", icon: "scalemass.fill", color: Theme.weight,
                               footnote: store.latestWeight.map { $0.measuredAt.formatted(.relative(presentation: .named)) })
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Trend

    @ViewBuilder private var trend: some View {
        let days = history.last(7)
        if days.count >= 2 {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(text: "Last 7 days")
                Chart {
                    ForEach(days) { day in
                        if let readiness = day.readiness {
                            BarMark(x: .value("Day", String(day.day.suffix(2))), y: .value("Readiness", readiness))
                                .foregroundStyle(Theme.readinessColor(readiness).gradient)
                                .cornerRadius(5)
                        }
                        if let strain = day.strain {
                            LineMark(x: .value("Day", String(day.day.suffix(2))), y: .value("Strain ×5", strain * 100 / 21))
                                .foregroundStyle(Theme.strain)
                                .symbol(.circle)
                        }
                    }
                }
                .chartYScale(domain: 0...100)
                .chartYAxis(.hidden)
                .frame(height: 140)
                HStack(spacing: 14) {
                    Label("Readiness", systemImage: "square.fill").foregroundStyle(Theme.readiness)
                    Label("Strain", systemImage: "circle.fill").foregroundStyle(Theme.strain)
                }
                .font(.caption2)
            }
            .card()
        }
    }
}
