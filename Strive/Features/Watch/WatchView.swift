import SwiftUI

// The Watch tab: the watch at a glance, pairing when needed, and what you can do with it.
struct WatchView: View {
    @ObservedObject var link: WatchLink
    @EnvironmentObject private var store: StriveStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    WatchHero(link: link)
                    if link.isPaired {
                        actions
                    } else {
                        PairingCard(link: link)
                    }
                    more
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .background(Theme.background)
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
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            Tile(title: "Apps", icon: "square.grid.2x2.fill", color: Theme.strain) {
                List { InstallView(link: link, show: .apps) }.navigationTitle("Apps")
            }
            Tile(title: "Watch faces", icon: "clock.fill", color: Theme.sleep) {
                List { InstallView(link: link, show: .faces) }.navigationTitle("Watch faces")
            }
            Tile(title: "Music", icon: "music.note", color: Theme.move) {
                List {
                    MusicSection(link: link)
                    WatchSpeakerSection(speaker: link.speaker)
                }
                .navigationTitle("Music")
            }
            if let spotify = installed(SpotifyIntegration.self) {
                Tile(title: "Spotify", icon: "headphones", color: Theme.steps) {
                    List { spotify.sections() }.navigationTitle("Spotify")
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
            Row(title: "Data", icon: "externaldrive",
                value: !StriveConfig.hasBackend ? "Not set up" : store.error != nil ? "Error" : "Connected") { DataStatusView() }
            Divider().overlay(Theme.hairline).padding(.leading, 48)
            Row(title: "Log", icon: "list.bullet.rectangle") { LogView(link: link) }
        }
        .card(padding: 0)
    }
}

/// The watch with its battery as a ring around it.
private struct WatchHero: View {
    @ObservedObject var link: WatchLink

    private var status: (text: String, color: Color) {
        if link.isPaired { return ("Connected", Theme.readiness) }
        if link.busy != nil || link.isConnecting { return ("Connecting…", Theme.protein) }
        if link.connectedName != nil { return ("Ready to pair", Theme.protein) }
        return ("Not connected", Theme.secondaryText)
    }

    var body: some View {
        VStack(spacing: 14) {
            NavigationLink { WatchAboutView(link: link) } label: { ring }
                .buttonStyle(.plain)
                .disabled(link.connectedName == nil && !link.hasSavedPairing)
            VStack(spacing: 4) {
                Text(link.connectedName ?? "No watch").font(.title2.weight(.bold))
                HStack(spacing: 6) {
                    Circle().fill(status.color).frame(width: 7, height: 7)
                    Text(status.text).font(.subheadline).foregroundStyle(Theme.secondaryText)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .card(padding: 0)
    }

    private var ring: some View {
        ZStack {
            Circle().stroke(Theme.hairline, lineWidth: 8)
            Circle()
                .trim(from: 0, to: Double(link.battery ?? 0) / 100)
                .stroke(Theme.readiness, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.8), value: link.battery)
            VStack(spacing: 2) {
                Image(systemName: "applewatch.side.right").font(.system(size: 34))
                    .foregroundStyle(link.isPaired ? .white : Theme.secondaryText)
                if let battery = link.battery, link.isPaired {
                    Text("\(battery)%").font(.metric(15, weight: .semibold)).foregroundStyle(Theme.secondaryText)
                }
            }
        }
        .frame(width: 120, height: 120)
        .contentShape(Circle())
    }
}

/// Find the watch, then pair: nothing else to decide.
private struct PairingCard: View {
    @ObservedObject var link: WatchLink
    @AppStorage(PairingMethod.watchMACKey) private var watchMAC = ""
    @State private var macDraft = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let busy = link.busy {
                HStack(spacing: 10) { ProgressView(); Text(busy).foregroundStyle(Theme.secondaryText) }
            } else if link.connectedName != nil && link.huaweiChannelReady {
                Button { link.pair() } label: {
                    Label("Pair", systemImage: "link").frame(maxWidth: .infinity).fontWeight(.semibold)
                }
                .buttonStyle(.borderedProminent).controlSize(.large)
                if case .failed(let reason) = link.pairingStage {
                    Text(reason).font(.caption).foregroundStyle(Theme.heart).lineLimit(3)
                }
            } else if link.connectedName == nil && !link.isConnecting {
                Button { link.startScan() } label: {
                    Label(link.isScanning ? "Searching…" : "Find watch", systemImage: "dot.radiowaves.left.and.right")
                        .frame(maxWidth: .infinity).fontWeight(.semibold)
                }
                .buttonStyle(.borderedProminent).controlSize(.large)
                .disabled(link.isScanning)
                ForEach(link.devices.filter(\.looksHuawei)) { device in
                    Button { link.connect(device) } label: {
                        HStack {
                            Image(systemName: "applewatch").foregroundStyle(Theme.readiness)
                            Text(device.name).foregroundStyle(.white)
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Theme.secondaryText)
                        }
                        .padding(12)
                        .background(Theme.cardRaised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            } else {
                HStack(spacing: 10) { ProgressView(); Text("Connecting…").foregroundStyle(Theme.secondaryText) }
            }
        }
        .card()
        .onAppear { if link.connectedName == nil && !link.isScanning && link.devices.isEmpty { link.startScan() } }
        // Older watches pair without HiChain and need the MAC, which iPhones can't read
        .alert("Watch MAC address", isPresented: $link.needsWatchMAC) {
            TextField("AA:BB:CC:DD:EE:FF", text: $macDraft)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
            Button("Pair") {
                if let mac = LegacyPairing.normalizedMAC(macDraft) { watchMAC = mac; link.pair() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("On the watch: Settings → About.")
        }
        .onChange(of: link.needsWatchMAC) { _, asking in
            if asking { macDraft = watchMAC.isEmpty ? (link.advertisedMACForConnectedWatch ?? "") : watchMAC }
        }
    }
}

private struct Tile<Destination: View>: View {
    let title: String
    let icon: String
    let color: Color
    @ViewBuilder let destination: () -> Destination

    var body: some View {
        NavigationLink(destination: destination) {
            VStack(alignment: .leading, spacing: 18) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(color)
                    .frame(width: 40, height: 40)
                    .background(color.opacity(0.15), in: Circle())
                Text(title).font(.headline).foregroundStyle(.white)
            }
            .card()
        }
        .buttonStyle(.plain)
    }
}

private struct Row<Destination: View>: View {
    let title: String
    let icon: String
    var value: String? = nil
    @ViewBuilder let destination: () -> Destination

    var body: some View {
        NavigationLink(destination: destination) {
            HStack(spacing: 14) {
                Image(systemName: icon).frame(width: 20).foregroundStyle(Theme.secondaryText)
                Text(title).foregroundStyle(.white)
                Spacer()
                if let value { Text(value).font(.subheadline).foregroundStyle(Theme.secondaryText) }
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.secondaryText)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
