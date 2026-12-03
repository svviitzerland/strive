import SwiftUI

// Which database this build talks to and whether it answers. There is no sign-in: the project comes from
// config/local.env at build time (README › "Your data").
struct DataStatusView: View {
    @EnvironmentObject private var store: StriveStore

    var body: some View {
        List {
            if let url = StriveConfig.supabaseURL {
                Section {
                    LabeledContent("Project", value: url.host() ?? url.absoluteString)
                    if store.loading {
                        HStack { ProgressView(); Text("Loading…") }
                    } else if let error = store.error {
                        Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                    } else if let updated = store.updated {
                        Label("Loaded \(updated.formatted(date: .omitted, time: .shortened)) · \(store.workouts.count) workouts in 60 days",
                              systemImage: "checkmark.circle")
                            .foregroundStyle(Theme.readiness)
                    }
                    Button("Reload") { Task { await store.refresh() } }
                }
            } else {
                Section {
                    Text("No database in this build")
                } footer: {
                    Text("Add yours in config/local.env (see the README).")
                }
            }
        }
        .navigationTitle("Data")
    }
}
