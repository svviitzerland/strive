import SwiftUI

struct MealSheet: View {
    @EnvironmentObject private var store: StriveStore
    @Environment(\.dismiss) private var dismiss
    @State private var description = ""
    @State private var type = "lunch"
    @State private var kcal = ""
    @State private var protein = ""
    @State private var carbs = ""
    @State private var fat = ""
    @State private var error: String?

    private let types = ["breakfast", "lunch", "dinner", "snack", "pre_workout", "post_workout", "drink"]

    var body: some View {
        NavigationStack {
            Form {
                TextField("What did you eat?", text: $description)
                Picker("Meal", selection: $type) {
                    ForEach(types, id: \.self) { Text($0.replacingOccurrences(of: "_", with: " ").capitalized).tag($0) }
                }
                Section("Macros") {
                    row("Calories", $kcal, "kcal")
                    row("Protein", $protein, "g")
                    row("Carbs", $carbs, "g")
                    row("Fat", $fat, "g")
                }
                if let error { Text(error).foregroundStyle(.red).font(.footnote) }
            }
            .navigationTitle("Add meal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }
                        .disabled(description.isEmpty || Double.parse(kcal) == nil)
                }
            }
        }
    }

    private func row(_ title: String, _ value: Binding<String>, _ unit: String) -> some View {
        HStack {
            Text(title)
            TextField("0", text: value).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
            Text(unit).foregroundStyle(.secondary)
        }
    }

    private func save() async {
        do {
            try await store.addMeal(NewMeal(mealType: type, description: description, calories: Double.parse(kcal) ?? 0,
                                            proteinG: Double.parse(protein) ?? 0, carbsG: Double.parse(carbs) ?? 0,
                                            fatG: Double.parse(fat) ?? 0))
            dismiss()
        } catch {
            self.error = StriveStore.describe(error)
        }
    }
}
