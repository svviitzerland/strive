import SwiftUI
import UIKit

// The watch's details, its UDID (for signing your own watch apps) and forgetting it.
struct WatchAboutView: View {
    @ObservedObject var link: WatchLink
    @State private var confirmingForget = false

    var body: some View {
        List {
            Section {
                if let battery = link.battery { LabeledContent("Battery", value: "\(battery)%") }
                ForEach(link.watchInfo, id: \.self) { Text(link.display($0)).font(.callout) }
            }
            if let udid = link.developerUDID ?? link.watchUDID {
                Section("Developer") {
                    Button { UIPasteboard.general.string = udid } label: {
                        LabeledContent("UDID") {
                            Text(link.revealIdentity ? udid : String(repeating: "•", count: 12)).font(.caption.monospaced())
                        }
                    }
                    .foregroundStyle(.primary)
                    Toggle("Show", isOn: $link.revealIdentity)
                }
            }
            if link.hasSavedPairing {
                Section {
                    Button("Forget this watch", role: .destructive) { confirmingForget = true }
                }
            }
        }
        .navigationTitle(link.connectedName ?? "Watch")
        .confirmationDialog("Forget this watch?", isPresented: $confirmingForget, titleVisibility: .visible) {
            Button("Forget", role: .destructive) { link.forgetPairing() }
        } message: {
            Text("You'll pair it again from the start.")
        }
    }
}
