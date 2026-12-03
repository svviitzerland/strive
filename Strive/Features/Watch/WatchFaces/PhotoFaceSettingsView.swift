import SwiftUI

// Layout of the Gallery face, applied to the photo already on the watch. Values found by trying them on a GT 3 SE.
struct PhotoFaceSettingsView: View {
    @ObservedObject var link: WatchLink
    @State private var draft: PhotoWatchFace.Settings?

    // Face style 6 shows the photo only; the style before hiding comes back when the time is shown again
    static let photoOnlyStyle = PhotoWatchFace.photoOnlyStyle
    @AppStorage("photoFaceVisibleStyle") private var visibleStyle = 4

    private static let layouts: [(Int, String)] = [
        (1, "Time on top"),
        (2, "Time at the bottom"),
        (3, "Time on top, value at the bottom"),
    ]
    private static let values: [(Int, String, String)] = [
        (8, "Nothing", "minus"),
        (1, "Steps", "figure.walk"),
        (2, "Stand", "figure.stand"),
        (3, "Exercise", "stopwatch"),
        (4, "Heart rate", "heart"),
        (5, "Stress", "waveform.path"),
        (6, "Calories", "flame"),
        (7, "Battery", "battery.75percent"),
    ]

    var body: some View {
        List {
            if let current = draft {
                Section("Show") {
                    row("Photo with the time", icon: "clock", selected: current.style != Self.photoOnlyStyle) {
                        update { if $0.style == Self.photoOnlyStyle { $0.style = visibleStyle } }
                    }
                    row("Photo only", icon: "photo", selected: current.style == Self.photoOnlyStyle) {
                        update {
                            if $0.style != Self.photoOnlyStyle { visibleStyle = $0.style }
                            $0.style = Self.photoOnlyStyle
                        }
                    }
                }
                if current.style != Self.photoOnlyStyle {
                    Section("Layout") {
                        ForEach(Self.layouts, id: \.0) { value, title in
                            row(title, icon: nil, selected: current.photo.layout == value) { update { $0.photo.layout = value } }
                        }
                    }
                    Section("Time style") {
                        // Face style 1...5 change how the time looks; 0 is refused, 6 and up hide it (photo only)
                        ForEach(1..<6, id: \.self) { value in
                            row("Style \(value)", icon: nil, selected: current.style == value) {
                                visibleStyle = value
                                update { $0.style = value }
                            }
                        }
                    }
                    Section("Shown with the time") {
                        ForEach(Self.values, id: \.0) { value, title, icon in
                            row(title, icon: icon, selected: current.valueType == value) { update { $0.valueType = value } }
                        }
                    }
                }
                if current.photoNames.isEmpty {
                    Text("Send a photo first.").foregroundStyle(.secondary)
                }
            } else {
                HStack { ProgressView(); Text("Reading from the watch…").foregroundStyle(.secondary) }
            }
        }
        .navigationTitle("Face layout")
        .disabled(link.busy != nil && draft != nil)
        .onAppear {
            if let current = link.photoFaceSettings { draft = current }
            link.loadPhotoFaceSettings()
        }
        .onChange(of: link.photoFaceSettings) { _, new in if let new { draft = new } }
    }

    // Changes take effect on the watch right away
    private func update(_ change: (inout PhotoWatchFace.Settings) -> Void) {
        guard var settings = draft, !settings.photoNames.isEmpty else { return }
        change(&settings)
        settings.photo.portrait = 0   // anything else brings back the factory photo
        draft = settings
        link.applyPhotoFaceSettings(settings)
    }

    private func row(_ title: String, icon: String?, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                if let icon { Image(systemName: icon).frame(width: 24).foregroundStyle(.secondary) }
                Text(title).foregroundStyle(.primary)
                Spacer()
                if selected { Image(systemName: "checkmark").foregroundStyle(.tint).fontWeight(.semibold) }
            }
        }
    }
}
