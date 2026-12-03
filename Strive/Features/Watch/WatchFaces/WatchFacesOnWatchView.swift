import SwiftUI

// Install tab → Watch faces → On the watch: lists the faces on the watch and deletes them (frees slots when the
// watch reports "too many watch faces", error 0x222E4)
struct WatchFacesOnWatchView: View {
    @ObservedObject var link: WatchLink
    @State private var pendingDelete: WatchFaceService.Installed?

    var body: some View {
        List {
            if let status = link.faceListStatus {
                Section {
                    StatusCard(state: StatusCard.State(status.ok), title: status.text, detail: status.hint)
                }
            }
            Section {
                if !link.watchFacesLoaded {
                    HStack { ProgressView(); Text("Reading the watch faces…").foregroundStyle(.secondary) }
                } else if link.watchFacesOnWatch.isEmpty {
                    Text("The watch listed no watch faces.").foregroundStyle(.secondary)
                } else {
                    ForEach(link.watchFacesOnWatch, id: \.name) { face in
                        row(face)
                    }
                }
            } header: {
                Text(link.watchFacesLoaded ? "On the watch (\(link.watchFacesOnWatch.count))"
                                           : "On the watch")
            }
        }
        .navigationTitle("On the watch")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button { link.loadWatchFacesOnWatch() } label: { Image(systemName: "arrow.clockwise") }
                .disabled(link.busy != nil)
                .accessibilityLabel("Refresh")
        }
        .task { if !link.watchFacesLoaded { link.loadWatchFacesOnWatch() } }
        .confirmationDialog("Delete this watch face?",
                            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                            titleVisibility: .visible, presenting: pendingDelete) { face in
            Button("Delete \(link.watchFaceTitle(face))", role: .destructive) {
                link.deleteWatchFace(face)
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("It is removed from the watch. To get it back you install it again.")
        }
    }

    // Cover by watch face title: the bundled faces and those in the HuaSideload folder
    private var covers: [String: UIImage] {
        var map = WatchFaceCatalog.coversByTitle
        for face in link.documentFaces { if let title = face.title, let cover = face.cover { map[title] = cover } }
        return map
    }

    private func row(_ face: WatchFaceService.Installed) -> some View {
        HStack(spacing: 12) {
            Group {
                // Faces installed from this app have their cover on the phone; the watch sends no preview
                if let cover = covers[link.watchFaceTitle(face)] {
                    Image(uiImage: cover).resizable().scaledToFill()
                } else {
                    Image(systemName: "clock").font(.title2).foregroundStyle(.secondary)
                }
            }
            .frame(width: 52, height: 52)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(face.isCurrent ? Color.accentColor : .clear, lineWidth: 3))
            VStack(alignment: .leading, spacing: 2) {
                Text(link.watchFaceTitle(face)).lineLimit(1)
                Text(details(face)).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: 8)
            if link.deletingFace == face.fileName {
                ProgressView()
            } else if !face.isCurrent {
                Button(role: .destructive) { pendingDelete = face } label: { Image(systemName: "trash") }
                    .buttonStyle(.borderless)
                    .disabled(link.busy != nil)
                    .accessibilityLabel("Delete")
            }
        }
        .padding(.vertical, 2)
    }

    private func details(_ face: WatchFaceService.Installed) -> String {
        var parts: [String] = []
        if face.isCurrent { parts.append("In use") }
        if face.isFactory { parts.append("Built-in") }
        if link.watchFaceTitles[face.name] != nil { parts.append(face.name) }
        if !face.version.isEmpty { parts.append(face.version) }
        return parts.joined(separator: " · ")
    }
}
