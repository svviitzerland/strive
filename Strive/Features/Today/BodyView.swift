import SwiftUI
import Charts

struct BodyView: View {
    @EnvironmentObject private var store: StriveStore
    @State private var adding = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                let points = store.body.compactMap { m in m.weightKg.map { (m.measuredAt, $0) } }
                if points.isEmpty {
                    EmptyNote(text: "No weigh-ins yet.", icon: "scalemass").card()
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionTitle(text: "Weight", trailing: String(format: "%.1f kg", points.last!.1))
                        Chart(points, id: \.0) { date, kg in
                            LineMark(x: .value("", date), y: .value("kg", kg)).foregroundStyle(Theme.weight)
                            PointMark(x: .value("", date), y: .value("kg", kg)).foregroundStyle(Theme.weight)
                        }
                        .chartYScale(domain: (points.map(\.1).min()! - 2)...(points.map(\.1).max()! + 2))
                        .frame(height: 180)
                    }
                    .card()
                }
                if let goal = store.profile?.goal {
                    ExplainCard(text: "Goal: \(goal)")
                }
            }
            .padding(16)
        }
        .background(Theme.background)
        .navigationTitle("Body")
        .toolbar { Button("Log weight", systemImage: "plus") { adding = true }.disabled(!store.available) }
        .sheet(isPresented: $adding) { WeightSheet() }
    }
}

struct WeightSheet: View {
    @EnvironmentObject private var store: StriveStore
    @Environment(\.dismiss) private var dismiss
    @State private var weight = ""
    @State private var waist = ""
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                TextField("Weight (kg)", text: $weight).keyboardType(.decimalPad)
                TextField("Waist (cm, optional)", text: $waist).keyboardType(.decimalPad)
                if let error { Text(error).foregroundStyle(.red).font(.footnote) }
            }
            .navigationTitle("Log weight")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task {
                            do {
                                try await store.addWeight(Double.parse(weight) ?? 0, waist: Double.parse(waist))
                                dismiss()
                            } catch { self.error = StriveStore.describe(error) }
                        }
                    }
                    .disabled(Double.parse(weight) == nil)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: Shared pieces
