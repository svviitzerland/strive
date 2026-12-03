import SwiftUI

// The Watch tab: the watch at a glance and what you can do with it. Without a paired watch it shows the finder.
struct WatchView: View {
    @ObservedObject var link: WatchLink
    @EnvironmentObject private var store: StriveStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if link.isPaired {
                        WatchHero(link: link)
                        actions
                        more
                    } else {
                        WatchFinder(link: link).padding(.top, 24)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
            }
            .page()
            .navigationTitle("Watch")
        }
    }

    /// Integrations whose watch app is on the watch; the others have nothing to show.
    private func installed<T: WatchIntegration>(_ type: T.Type) -> T? {
        link.integrations.lazy.compactMap { $0 as? T }.first { integration in
            link.installedApps.contains { integration.watchPackages.contains($0.package) }
        }
    }

    private var actions: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
            Tile(title: "Apps", subtitle: "\(link.installedApps.count) installed", icon: "square.grid.2x2.fill", color: Theme.sky) {
                List { InstallView(link: link, show: .apps) }.page().navigationTitle("Apps")
            }
            Tile(title: "Watch faces", subtitle: "Photo or .hwt", icon: "clock.fill", color: Theme.orange) {
                List { InstallView(link: link, show: .faces) }.page().navigationTitle("Watch faces")
            }
            Tile(title: "Music", subtitle: "Songs and speaker", icon: "music.note", color: Theme.coral) {
                List {
                    MusicSection(link: link)
                    WatchSpeakerSection(speaker: link.speaker)
                }
                .page()
                .navigationTitle("Music")
            }
            if let spotify = installed(SpotifyIntegration.self) {
                Tile(title: "Spotify", subtitle: "On your wrist", icon: "headphones", color: Theme.teal) {
                    List { spotify.sections() }.page().navigationTitle("Spotify")
                }
            }
        }
        // The tiles above depend on what's installed, so read the list once per connection
        .task(id: link.isPaired) {
            for _ in 0..<20 where link.isPaired && !link.installedAppsLoaded {
                link.loadInstalledAppsOnce()
                try? await Task.sleep(for: .seconds(1.5))
            }
        }
    }

    private var more: some View {
        VStack(spacing: 0) {
            Row(title: "Data", icon: "externaldrive.fill", color: Theme.sky,
                value: !StriveConfig.hasBackend ? "Not set up" : store.error != nil ? "Error" : "Connected") { DataStatusView() }
            Divider().overlay(Theme.hairline).padding(.leading, 64)
            Row(title: "Log", icon: "list.bullet", color: Theme.secondaryText) { LogView(link: link) }
        }
        .card(padding: 4)
    }
}

/// The watch with its battery as a ring around it; tap it for its details.
private struct WatchHero: View {
    @ObservedObject var link: WatchLink

    var body: some View {
        VStack(spacing: 16) {
            NavigationLink { WatchAboutView(link: link) } label: { ring }
                .buttonStyle(.plain)
            VStack(spacing: 6) {
                Text(link.connectedName ?? "Watch").font(.title2.weight(.semibold)).foregroundStyle(Theme.ink)
                HStack(spacing: 6) {
                    Circle().fill(Theme.teal).frame(width: 7, height: 7)
                    Text("Connected").font(.subheadline).foregroundStyle(Theme.secondaryText)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
        .card(padding: 0)
    }

    private var ring: some View {
        ZStack {
            Circle().fill(Theme.teal.opacity(0.07)).padding(-14)
            Circle().stroke(Theme.teal.opacity(0.15), lineWidth: 10)
            Circle()
                .trim(from: 0, to: Double(link.battery ?? 0) / 100)
                .stroke(Theme.teal, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.8), value: link.battery)
            VStack(spacing: 4) {
                Image(systemName: "applewatch").font(.system(size: 34, weight: .light)).foregroundStyle(Theme.teal)
                Text(link.battery.map { "\($0)%" } ?? "–").font(.metric(16)).foregroundStyle(Theme.ink).monospacedDigit()
            }
        }
        .frame(width: 130, height: 130)
        .contentShape(Circle())
    }
}

private struct Tile<Destination: View>: View {
    let title: String
    let subtitle: String
    let icon: String
    let color: Color
    @ViewBuilder let destination: () -> Destination

    var body: some View {
        NavigationLink(destination: destination) {
            VStack(alignment: .leading, spacing: 16) {
                IconBadge(icon: icon, color: color, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(Theme.ink)
                    Text(subtitle).font(.caption).foregroundStyle(Theme.secondaryText)
                }
            }
            .card(padding: 16)
        }
        .buttonStyle(.plain)
    }
}

private struct Row<Destination: View>: View {
    let title: String
    let icon: String
    let color: Color
    var value: String? = nil
    @ViewBuilder let destination: () -> Destination

    var body: some View {
        NavigationLink(destination: destination) {
            HStack(spacing: 14) {
                IconBadge(icon: icon, color: color, size: 36)
                Text(title).foregroundStyle(Theme.ink)
                Spacer()
                if let value { Text(value).font(.subheadline).foregroundStyle(Theme.secondaryText) }
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.secondaryText)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
