import SwiftUI

// Recording a session: the day's exercises with their planned sets, pre-filled from the last time, a tick per set and
// a rest timer. Only ticked sets are saved.
struct WorkoutLoggerView: View {
    let day: ProgramDay
    @EnvironmentObject private var store: StriveStore
    @Environment(\.dismiss) private var dismiss

    struct Entry: Identifiable {
        let id = UUID()
        let exerciseId: Int
        var weight: String
        var reps: String
        var rir: String
        var done = false
    }

    @State private var entries: [Entry] = []
    @State private var started = Date()
    @State private var restEnds: Date?
    @State private var saving = false
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    HStack {
                        Label(Format.clock(context.date.timeIntervalSince(started)), systemImage: "stopwatch")
                            .font(.metric(20)).monospacedDigit()
                        Spacer()
                        if let restEnds, restEnds > context.date {
                            Label("Rest \(Format.clock(restEnds.timeIntervalSince(context.date)))", systemImage: "hourglass")
                                .font(.metric(20)).monospacedDigit().foregroundStyle(Theme.readiness)
                        }
                    }
                    .card(padding: 14)
                }
                ForEach(store.plan(for: day)) { item in exerciseCard(item) }
                if let error { Text(error).font(.footnote).foregroundStyle(.red) }
            }
            .padding(16)
        }
        .background(Theme.background)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(day.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button(saving ? "Saving…" : "Finish") { Task { await finish() } }
                .fontWeight(.bold)
                .disabled(saving || !entries.contains(where: \.done))
        }
        .onAppear(perform: prepare)
    }

    private func exerciseCard(_ item: ProgramExercise) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(store.exercises[item.exerciseId]?.name ?? "Exercise").font(.headline)
                Spacer()
                Text("\(item.repMin)–\(item.repMax) · RIR \(item.targetRir)").font(.caption.monospacedDigit()).foregroundStyle(Theme.strain)
            }
            HStack {
                Text("SET").frame(width: 30, alignment: .leading)
                Text("KG").frame(maxWidth: .infinity)
                Text("REPS").frame(maxWidth: .infinity)
                Text("RIR").frame(width: 44)
                Spacer().frame(width: 34)
            }
            .font(.caption2.weight(.bold))
            .foregroundStyle(Theme.secondaryText)
            ForEach(Array(entries.enumerated()).filter { $0.element.exerciseId == item.exerciseId }, id: \.element.id) { offset, entry in
                let number = entries[..<offset].filter { $0.exerciseId == item.exerciseId }.count + 1
                HStack {
                    Text("\(number)").font(.subheadline.weight(.bold)).frame(width: 30, alignment: .leading)
                    field($entries[offset].weight, placeholder: "kg").frame(maxWidth: .infinity)
                    field($entries[offset].reps, placeholder: "\(item.repMax)").frame(maxWidth: .infinity)
                    field($entries[offset].rir, placeholder: "\(item.targetRir)").frame(width: 44)
                    Button {
                        entries[offset].done.toggle()
                        if entries[offset].done { restEnds = Date().addingTimeInterval(TimeInterval(item.restSeconds)) }
                    } label: {
                        Image(systemName: entry.done ? "checkmark.circle.fill" : "circle")
                            .font(.title2)
                            .foregroundStyle(entry.done ? Theme.readiness : Theme.secondaryText)
                    }
                    .frame(width: 34)
                }
            }
            Button("Add set", systemImage: "plus") {
                let last = entries.last { $0.exerciseId == item.exerciseId }
                let index = (entries.lastIndex { $0.exerciseId == item.exerciseId } ?? entries.count - 1) + 1
                entries.insert(Entry(exerciseId: item.exerciseId, weight: last?.weight ?? "", reps: last?.reps ?? "", rir: ""), at: index)
            }
            .font(.caption.weight(.semibold))
        }
        .card(padding: 14)
    }

    private func field(_ text: Binding<String>, placeholder: String) -> some View {
        TextField(placeholder, text: text)
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.center)
            .font(.body.monospacedDigit())
            .padding(.vertical, 7)
            .background(Theme.cardRaised, in: RoundedRectangle(cornerRadius: 8))
    }

    private func prepare() {
        guard entries.isEmpty else { return }
        started = Date()
        for item in store.plan(for: day) {
            let last = store.lastSet(of: item.exerciseId)
            for _ in 0..<item.sets {
                entries.append(Entry(exerciseId: item.exerciseId,
                                     weight: last?.weightKg.map { String(format: "%g", $0) } ?? "",
                                     reps: "", rir: ""))
            }
        }
    }

    private func finish() async {
        saving = true
        defer { saving = false }
        let done = entries.filter(\.done).map { entry in
            (exerciseId: entry.exerciseId, weight: Double.parse(entry.weight), reps: Int(entry.reps), rir: Double.parse(entry.rir))
        }
        do {
            try await store.saveWorkout(title: day.name, day: day, started: started, sets: done)
            dismiss()
        } catch {
            self.error = StriveStore.describe(error)
        }
    }
}
