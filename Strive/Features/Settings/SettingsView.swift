import SwiftUI

/// Opened from the avatar on Today: who you are and how Strive looks.
struct SettingsView: View {
    @EnvironmentObject private var store: StriveStore
    @AppStorage(Appearance.storageKey) private var appearance = Appearance.system.rawValue
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let profile = store.profile {
                    Section {
                        HStack(spacing: 14) {
                            Text(String(profile.name?.prefix(1) ?? "S"))
                                .font(.title2.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(width: 52, height: 52)
                                .background(Theme.teal, in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text(profile.name ?? "You").font(.headline).foregroundStyle(Theme.ink)
                                Text("\(Int(store.targets.calories)) kcal · \(Int(store.targets.protein)) g protein")
                                    .font(.caption).foregroundStyle(Theme.secondaryText)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                Section("Appearance") {
                    Picker("Appearance", selection: $appearance) {
                        ForEach(Appearance.allCases) { Text($0.title).tag($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
            }
            .page()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
