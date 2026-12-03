import AVFoundation
import CallKit
import SwiftUI

struct WatchSpeakerSection: View {
    @ObservedObject var speaker: WatchSpeaker

    var body: some View {
        Section {
            switch speaker.state {
            case .idle:
                Button(speaker.buttonTitle?() ?? "Play through the watch", systemImage: "speaker.wave.2") { speaker.ring() }
                    .fontWeight(.semibold)
            case .ringing:
                Label("Answer on the watch", systemImage: "phone.arrow.down.left")
                Button("Cancel", role: .destructive) { speaker.stop() }
            case .playing:
                Label("The watch speaker is on", systemImage: "speaker.wave.2.fill").foregroundStyle(.green)
                Button("End", role: .destructive) { speaker.stop() }
            }
            if speaker.onMicToggled != nil {
                Toggle("Mic button on the watch changes the song", isOn: $speaker.micGestures)
                    .disabled(speaker.state != .idle)
            }
            if let status = speaker.status, speaker.state == .idle {
                Text(status).font(.callout).foregroundStyle(.secondary)
            }
        } header: {
            Text("Speaker")
        }
    }
}
