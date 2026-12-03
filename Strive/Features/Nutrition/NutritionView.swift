import SwiftUI

// Food for today against the targets in the profile, meals and supplements, and quick logging.
struct NutritionView: View {
    @EnvironmentObject private var store: StriveStore
    @State private var addingMeal = false
    @State private var addingSupplement: NewSupplement?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !store.available {
                        EmptyNote(text: "No database in this build.", icon: "externaldrive.badge.xmark").card()
                    } else {
                        summary
                        supplementsCard
                        mealsCard
                    }
                }
                .padding(16)
            }
            .background(Theme.background)
            .refreshable { await store.refresh() }
            .navigationTitle("Nutrition")
            .toolbar {
                Button("Add meal", systemImage: "plus") { addingMeal = true }.disabled(!store.available)
            }
            .sheet(isPresented: $addingMeal) { MealSheet() }
            .sheet(item: $addingSupplement) { SupplementSheet(draft: $0) }
        }
    }

    private var summary: some View {
        let eaten = store.eatenToday, target = store.targets
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 20) {
                Rings(rings: [.init(progress: eaten.calories / max(target.calories, 1), color: Theme.move),
                              .init(progress: eaten.protein / max(target.protein, 1), color: Theme.protein),
                              .init(progress: eaten.carbs / max(target.carbs, 1), color: Theme.carbs)],
                      size: 110, width: 12)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(Int(eaten.calories))").font(.metric(40)).monospacedDigit()
                    Text("of \(Int(target.calories)) kcal").font(.subheadline).foregroundStyle(Theme.secondaryText)
                }
            }
            ProgressBar(title: "Protein", value: eaten.protein, target: target.protein, unit: "g", color: Theme.protein)
            ProgressBar(title: "Carbs", value: eaten.carbs, target: target.carbs, unit: "g", color: Theme.carbs)
            ProgressBar(title: "Fat", value: eaten.fat, target: target.fat, unit: "g", color: Theme.fat)
        }
        .card(padding: 18)
    }

    private var supplementsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "Supplements")
            HStack(spacing: 10) {
                quick("Whey", "drop.fill", NewSupplement(name: "Whey protein", doseAmount: 1, doseUnit: "scoop",
                                                          calories: 120, proteinG: 24, carbsG: 3, fatG: 1.5))
                quick("Creatine", "bolt.fill", NewSupplement(name: "Creatine monohydrate", doseAmount: 5, doseUnit: "g",
                                                             calories: 0, proteinG: 0, carbsG: 0, fatG: 0))
            }
            ForEach(store.supplements) { item in
                HStack {
                    Text(item.name).font(.subheadline)
                    Spacer()
                    Text(item.takenAt.formatted(date: .omitted, time: .shortened)).font(.caption).foregroundStyle(Theme.secondaryText)
                }
            }
        }
        .card()
    }

    private func quick(_ title: String, _ icon: String, _ draft: NewSupplement) -> some View {
        let taken = store.supplements.contains { $0.name == draft.name }
        return Button { addingSupplement = draft } label: {
            Label(title, systemImage: taken ? "checkmark.circle.fill" : icon)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(taken ? Theme.readiness.opacity(0.2) : Theme.cardRaised, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }

    private var mealsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "Meals", trailing: "\(store.meals.count) today")
            if store.meals.isEmpty {
                EmptyNote(text: "Nothing logged yet today.", icon: "fork.knife")
            }
            ForEach(store.meals) { meal in
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(meal.description).font(.subheadline.weight(.semibold))
                        Text("P \(Int(meal.proteinG)) · C \(Int(meal.carbsG)) · F \(Int(meal.fatG))")
                            .font(.caption.monospacedDigit()).foregroundStyle(Theme.secondaryText)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 3) {
                        Text("\(Int(meal.calories)) kcal").font(.subheadline.monospacedDigit())
                        Text(meal.eatenAt.formatted(date: .omitted, time: .shortened)).font(.caption).foregroundStyle(Theme.secondaryText)
                    }
                }
                .contextMenu {
                    Button("Delete", systemImage: "trash", role: .destructive) { Task { try? await store.deleteMeal(meal) } }
                }
            }
        }
        .card()
    }
}
