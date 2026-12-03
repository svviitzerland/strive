import SwiftUI
import Charts

struct WorkoutRow: View {
    let workout: Workout
    @EnvironmentObject private var store: StriveStore

    var body: some View {
        HStack(spacing: 14) {
            VStack(spacing: 0) {
                Text(workout.startedAt.formatted(.dateTime.day())).font(.metric(22))
                Text(workout.startedAt.formatted(.dateTime.month(.abbreviated)).uppercased()).font(.caption2.weight(.bold))
                    .foregroundStyle(Theme.secondaryText)
            }
            .frame(width: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(workout.title).font(.headline).lineLimit(1)
                HStack(spacing: 10) {
                    if let duration = workout.duration { Label("\(Int(duration / 60)) min", systemImage: "clock") }
                    Label("\(store.sets(of: workout).count) sets", systemImage: "list.number")
                    Label(String(format: "%.1f t", store.volume(of: workout) / 1000), systemImage: "scalemass")
                }
                .font(.caption)
                .foregroundStyle(Theme.secondaryText)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(Theme.secondaryText)
        }
        .card(padding: 12)
    }
}

struct WorkoutDetailView: View {
    let workout: Workout
    @EnvironmentObject private var store: StriveStore

    var body: some View {
        let sets = store.sets(of: workout)
        let grouped = Dictionary(grouping: sets, by: \.exerciseId).sorted {
            ($0.value.first?.exerciseOrder ?? 0) < ($1.value.first?.exerciseOrder ?? 0)
        }
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    MetricTile(title: "Duration", value: workout.duration.map { "\(Int($0 / 60))" } ?? "–", unit: "min",
                               icon: "clock", color: Theme.strain)
                    MetricTile(title: "Volume", value: String(format: "%.0f", store.volume(of: workout)), unit: "kg",
                               icon: "scalemass", color: Theme.protein)
                }
                ForEach(grouped, id: \.key) { exerciseId, rows in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(store.exercises[exerciseId]?.name ?? "Exercise \(exerciseId)").font(.headline)
                        ForEach(rows.sorted { $0.setOrder < $1.setOrder }) { set in
                            HStack {
                                Text(set.setType == "warmup" ? "W" : "\(set.setOrder)")
                                    .font(.caption.weight(.bold)).frame(width: 22)
                                    .foregroundStyle(set.setType == "warmup" ? .yellow : Theme.secondaryText)
                                Text("\(set.weightKg.map { String(format: "%g", $0) } ?? "–") kg × \(set.reps.map(String.init) ?? "–")")
                                    .monospacedDigit()
                                Spacer()
                                if let rir = set.rir { Text("RIR \(String(format: "%g", rir))").font(.caption).foregroundStyle(Theme.secondaryText) }
                            }
                            .font(.subheadline)
                        }
                    }
                    .card()
                }
            }
            .padding(16)
        }
        .background(Theme.background)
        .navigationTitle(workout.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
