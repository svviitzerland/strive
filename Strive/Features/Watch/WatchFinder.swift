import SwiftUI

/// Finding and pairing the watch, used by the welcome page and the Watch tab: an illustration that pulses while
/// searching, the watches nearby as cards, and one button.
struct WatchFinder: View {
    @ObservedObject var link: WatchLink
    @AppStorage(PairingMethod.watchMACKey) private var watchMAC = ""
    @State private var macDraft = ""
    @State private var pulse = false

    private var searching: Bool { link.isScanning || link.isConnecting || link.busy != nil }
    private var watches: [FoundDevice] { link.devices.filter(\.looksHuawei) }

    var body: some View {
        VStack(spacing: 28) {
            illustration
            VStack(spacing: 8) {
                Text(title).font(.title2.weight(.semibold)).foregroundStyle(Theme.ink)
                Text(subtitle).font(.subheadline).foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 24)
            if link.connectedName == nil && !link.isConnecting && !watches.isEmpty {
                VStack(spacing: 10) {
                    ForEach(watches) { device in
                        Button { link.connect(device) } label: {
                            HStack(spacing: 14) {
                                IconBadge(icon: "applewatch.side.right", color: Theme.teal, size: 40)
                                Text(device.name).font(.headline).foregroundStyle(Theme.ink)
                                Spacer()
                                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.secondaryText)
                            }
                            .card(padding: 14)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            action
        }
        .onAppear { if link.connectedName == nil && !link.isScanning && link.devices.isEmpty { link.startScan() } }
        .onAppear { pulse = true }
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

    private var title: String {
        if link.busy != nil || link.isConnecting { return "Connecting…" }
        if link.connectedName != nil { return "Almost there" }
        return "Connect your watch"
    }

    private var subtitle: String {
        if case .failed = link.pairingStage { return "Pairing didn't finish. Try again." }
        if link.connectedName != nil && link.busy == nil { return "Tap Pair and accept on your watch." }
        return "Your health, workouts and apps, all from your Huawei watch."
    }

    private var illustration: some View {
        ZStack {
            ForEach(0..<3) { ring in
                Circle()
                    .fill(Theme.teal.opacity(0.07 + Double(ring) * 0.05))
                    .frame(width: 220 - CGFloat(ring) * 56, height: 220 - CGFloat(ring) * 56)
                    .scaleEffect(searching && pulse ? 1.06 : 1)
                    .animation(searching ? .easeInOut(duration: 1.2).repeatForever().delay(Double(ring) * 0.15) : .default,
                               value: pulse && searching)
            }
            Image(systemName: "applewatch")
                .font(.system(size: 54, weight: .light))
                .foregroundStyle(Theme.teal)
        }
        .frame(height: 230)
    }

    @ViewBuilder private var action: some View {
        if link.busy != nil || link.isConnecting {
            ProgressView().tint(Theme.teal).frame(height: 52)
        } else if link.connectedName != nil && link.huaweiChannelReady {
            Button("Pair") { link.pair() }.buttonStyle(.pill)
        } else {
            Button(link.isScanning ? "Searching…" : "Find my watch") { link.startScan() }
                .buttonStyle(.pill)
                .disabled(link.isScanning)
        }
    }
}

/// The first page while no watch has been set up.
struct WelcomeView: View {
    @ObservedObject var link: WatchLink
    let skip: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            HStack(spacing: 10) {
                Image(systemName: "bolt.heart.fill").foregroundStyle(Theme.teal)
                Text("Strive").font(.title3.weight(.semibold)).foregroundStyle(Theme.ink)
            }
            .padding(.top, 16)
            Spacer()
            WatchFinder(link: link)
            Spacer()
            Button("Not now", action: skip)
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity)
        .page()
    }
}
