import SwiftUI
import Charts

// Training: the active program, consistency, and every workout with its sets. Replaces Hevy.
struct FitnessView: View {
    @EnvironmentObject private var store: StriveStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !store.available {
                        EmptyNote(text: "No database in this build.", icon: "externaldrive.badge.xmark").card()
                    } else {
                        consistency
                        program
                        recent
                    }
                    if let error = store.error {
                        Label(error, systemImage: "exclamationmark.triangle").font(.footnote).foregroundStyle(.orange).card()
                    }
                }
                .padding(16)
            }
            .page()
            .refreshable { await store.refresh() }
            .navigationTitle("Fitness")
        }
    }

    private var consistency: some View {
        let weeks = store.weeklyCounts()
        let target = max(store.days.count, 3)
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "Consistency", trailing: "goal \(target)/week")
            Chart(weeks, id: \.start) { week in
                BarMark(x: .value("Week", week.start, unit: .weekOfYear), y: .value("Workouts", week.count))
                    .foregroundStyle(week.count >= target ? Theme.teal.gradient : Theme.teal.opacity(0.35).gradient)
                    .cornerRadius(5)
                RuleMark(y: .value("Goal", target))
                    .foregroundStyle(Theme.secondaryText.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
            .chartYAxis(.hidden)
            .frame(height: 110)
        }
        .card()
    }

    @ViewBuilder private var program: some View {
        if let program = store.program {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(text: program.name)
                if let description = program.description {
                    Text(description).font(.footnote).foregroundStyle(Theme.secondaryText)
                }
                ForEach(store.days) { day in
                    NavigationLink { ProgramDayView(day: day) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(day.name).font(.headline)
                                Text(store.plan(for: day).compactMap { store.exercises[$0.exerciseId]?.name }.prefix(3).joined(separator: " · "))
                                    .font(.caption).foregroundStyle(Theme.secondaryText).lineLimit(1)
                            }
                            Spacer()
                            if day.id == store.nextDay?.id {
                                Text("Next").font(.caption.weight(.semibold)).padding(.horizontal, 10).padding(.vertical, 4)
                                    .foregroundStyle(Theme.orange)
                                    .background(Theme.orange.opacity(0.13), in: Capsule())
                            }
                            Image(systemName: "chevron.right").foregroundStyle(Theme.secondaryText)
                        }
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                    if day.id != store.days.last?.id { Divider().overlay(Theme.hairline) }
                }
            }
            .card()
        }
    }

    private var recent: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "History", trailing: "\(store.workouts.count) in 60 days")
            ForEach(store.workouts) { workout in
                NavigationLink { WorkoutDetailView(workout: workout) } label: { WorkoutRow(workout: workout) }
                    .buttonStyle(.plain)
            }
        }
    }
}
