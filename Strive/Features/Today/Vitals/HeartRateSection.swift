import SwiftUI

// Features tab: live heart rate from the watch, one pulse per heartbeat
struct HeartRateSection: View {
    @ObservedObject var link: WatchLink

    var body: some View {
        Section {
            HStack(spacing: 16) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(Theme.heart)
                    .symbolEffect(.bounce, value: link.heartBeatCount)
                VStack(alignment: .leading, spacing: 2) {
                    Text(link.heartRate.map(String.init) ?? "--")
                        .font(.metric(48))
                        .foregroundStyle(Theme.ink)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(.default, value: link.heartRate)
                    Text(statusText).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 4)

            Button(link.heartStreaming ? "Stop" : "Start live heart rate",
                   systemImage: link.heartStreaming ? "stop.fill" : "waveform.path.ecg") {
                link.setHeartStreaming(!link.heartStreaming)
            }
        } header: {
            Text("Live heart rate")
        }
    }

    private var statusText: String {
        guard link.heartStreaming else { return "BPM · stopped" }
        if let rr = link.lastRR { return "BPM · last beat gap \(rr) ms" }
        return "BPM · waiting for the watch…"
    }
}
