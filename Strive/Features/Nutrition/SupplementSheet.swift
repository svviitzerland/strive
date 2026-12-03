import SwiftUI

extension NewSupplement: Identifiable {
    var id: String { name }
}

/// Confirms a supplement before logging, with the amounts editable (labels differ between brands).
struct SupplementSheet: View {
    @EnvironmentObject private var store: StriveStore
    @Environment(\.dismiss) private var dismiss
    @State var draft: NewSupplement
    @State private var amount = ""
    @State private var kcal = ""
    @State private var protein = ""
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section(draft.name) {
                    HStack { Text("Amount"); TextField("", text: $amount).keyboardType(.decimalPad).multilineTextAlignment(.trailing); Text(draft.doseUnit ?? "") }
                    HStack { Text("Calories"); TextField("", text: $kcal).keyboardType(.decimalPad).multilineTextAlignment(.trailing); Text("kcal") }
                    HStack { Text("Protein"); TextField("", text: $protein).keyboardType(.decimalPad).multilineTextAlignment(.trailing); Text("g") }
                }
                if let error { Text(error).foregroundStyle(.red).font(.footnote) }
            }
            .navigationTitle("Log supplement")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Log") { Task { await save() } } }
            }
            .onAppear {
                amount = draft.doseAmount.map { String(format: "%g", $0) } ?? ""
                kcal = String(format: "%g", draft.calories)
                protein = String(format: "%g", draft.proteinG)
            }
        }
        .presentationDetents([.medium])
    }

    private func save() async {
        var item = draft
        let factor = (Double.parse(amount) ?? 1) / max(draft.doseAmount ?? 1, 0.0001)
        item.doseAmount = Double.parse(amount)
        item.calories = Double.parse(kcal) ?? draft.calories
        item.proteinG = Double.parse(protein) ?? draft.proteinG
        item.carbsG = draft.carbsG * factor
        item.fatG = draft.fatG * factor
        do {
            try await store.addSupplement(item)
            dismiss()
        } catch {
            self.error = StriveStore.describe(error)
        }
    }
}
