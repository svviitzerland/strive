import SwiftUI

// Features tab: songs for the watch's own music player
struct MusicSection: View {
    @ObservedObject var link: WatchLink
    @State private var pickingMusic = false

    var body: some View {
        Section {
            if let status = link.musicUploadStatus {
                StatusCard(state: .working, title: "Uploading music", detail: status, progress: link.watchAppProgress)
            }
            Button { pickingMusic = true } label: {
                Label("Add songs", systemImage: "plus")
            }
            .disabled(link.busy != nil)
            if let storage = link.musicStorage {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Songs on the watch")
                        Spacer()
                        Text("\(storage.songs) / \(storage.maxSongs)").foregroundStyle(.secondary).monospacedDigit()
                    }
                    ProgressView(value: Double(min(storage.songs, storage.maxSongs)), total: Double(max(storage.maxSongs, 1)))
                    Text("\(storage.freeMB) MB free").font(.caption).foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            } else {
                Button { link.loadMusicStorage() } label: {
                    Label("Check storage", systemImage: "internaldrive")
                }
                .disabled(link.busy != nil)
            }
        } header: {
            HStack {
                Text("On the watch")
                Spacer()
                if link.musicStorage != nil {
                    Button { link.loadMusicStorage() } label: { Image(systemName: "arrow.clockwise") }
                        .disabled(link.busy != nil)
                        .accessibilityLabel("Refresh")
                }
            }
        }
        .fileImporter(isPresented: $pickingMusic, allowedContentTypes: [.audio], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { link.uploadMusic(urls) }
        }
    }
}
