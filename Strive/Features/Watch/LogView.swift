import SwiftUI
import UIKit

// Everything the watch link did, newest first; what to send when something goes wrong.
struct LogView: View {
    @ObservedObject var link: WatchLink
    @State private var copied = false

    var body: some View {
        List { logSection }
            .navigationTitle("Log")
    }

    private var logSection: some View {
        Section {
            ForEach(link.log.reversed()) { LogRow(entry: $0, text: link.display($0.text)) }
        } header: {
            HStack {
                Text("Newest first")
                Spacer()
                Button("Clear", systemImage: "trash") { link.clearLog() }
                    .labelStyle(.iconOnly)
                    .disabled(link.log.isEmpty)
                Button(copied ? "Copied" : "Copy") {
                    UIPasteboard.general.string = link.logText
                    copied = true
                    Task {
                        try? await Task.sleep(for: .seconds(2))
                        copied = false
                    }
                }
                ShareLink(item: link.logText) { Image(systemName: "square.and.arrow.up") }
            }
            .textCase(nil)
        }
    }
}

private struct LogRow: View {
    let entry: LogEntry
    let text: String

    var body: some View {
        Text(text)
            .font(.system(.caption, design: .monospaced))
            .foregroundStyle(color)
            .textSelection(.enabled)
    }

    private var color: Color {
        switch entry.kind {
        case .info: return .primary
        case .sent: return Theme.sky
        case .received: return .purple
        case .success: return .green
        case .error: return .red
        }
    }
}
