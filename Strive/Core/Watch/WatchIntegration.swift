import SwiftUI

// Something built on the watch link that talks to a watch app or the watch's music screen (Spotify, navigation).
// The core does the Bluetooth connection, pairing, installing apps and messaging; integrations are listed in
// WatchIntegrations.all below.
@MainActor
protocol WatchIntegration: AnyObject {
    // Packages of the watch apps it talks to (incoming messages are routed by these)
    var watchPackages: [String] { get }
    // Whether this integration drives the watch's built-in music screen (service 0x25); at most one integration
    var ownsMusicScreen: Bool { get }

    func attach(to host: WatchIntegrationHost)
    func watchPaired()
    func connectionLost()
    // A JSON message from a watch app; return true if handled
    func handle(_ message: [String: Any], from package: String) async -> Bool
    func musicScreenOpened()
    func musicButton(_ button: MusicControl.Button?, volume: Int?)
    // Its settings, shown under Device → Phone features
    func sections() -> AnyView
}

extension WatchIntegration {
    var ownsMusicScreen: Bool { false }
    func watchPaired() {}
    func connectionLost() {}
    func musicScreenOpened() {}
    func musicButton(_ button: MusicControl.Button?, volume: Int?) {}
    func sections() -> AnyView { AnyView(EmptyView()) }
}

// What integrations can use from the core
@MainActor
protocol WatchIntegrationHost: AnyObject {
    var isPaired: Bool { get }
    // Bridge for messaging a watch app (the package must belong to a .bin bundled in the app)
    func bridge(for package: String) -> WatchAppBridge?
    // The two lines, play/pause icon and volume (percent) on the watch's built-in music screen
    func showOnMusicScreen(top: String, main: String, playing: Bool, volumePercent: Int)
    // A vibrating notification on the watch
    func notify(title: String, text: String)
    // Phone audio through the watch speaker (rings the watch; see WatchSpeaker)
    var speaker: WatchSpeaker { get }
    // Events from the watch wake the app in the background; this asks iOS for time until the work is done
    func inBackground(_ name: String, _ work: @escaping () async -> Void)
    func log(_ kind: LogKind, _ text: String)
}

@MainActor
enum WatchIntegrations {
    static func all() -> [WatchIntegration] {
        [SpotifyIntegration(), NavigationIntegration()]
    }
}
