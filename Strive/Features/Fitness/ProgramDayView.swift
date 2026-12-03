import SwiftUI
import Charts

struct ProgramDayView: View {
    let day: ProgramDay
    @EnvironmentObject private var store: StriveStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(store.plan(for: day)) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(store.exercises[item.exerciseId]?.name ?? "Exercise").font(.headline)
                        Text("\(item.sets) × \(item.repMin)–\(item.repMax) · RIR \(item.targetRir) · rest \(item.restSeconds / 60):\(String(format: "%02d", item.restSeconds % 60))")
                            .font(.subheadline.monospacedDigit()).foregroundStyle(Theme.strain)
                        if let last = store.lastSet(of: item.exerciseId) {
                            Text("Last: \(String(format: "%g", last.weightKg ?? 0)) kg × \(last.reps ?? 0)")
                                .font(.caption).foregroundStyle(Theme.secondaryText)
                        }
                        if let notes = item.notes { Text(notes).font(.caption).foregroundStyle(Theme.secondaryText) }
                    }
                    .card(padding: 14)
                }
                NavigationLink { WorkoutLoggerView(day: day) } label: {
                    Label("Start \(day.name)", systemImage: "play.fill")
                        .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(Theme.strain, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(.white)
                }
            }
            .padding(16)
        }
        .background(Theme.background)
        .navigationTitle(day.name)
    }
}
