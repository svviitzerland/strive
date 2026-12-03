import SwiftUI

@main
struct StriveApp: App {
    @StateObject private var link = WatchLink()
    @StateObject private var store = StriveStore()
    @StateObject private var history = DailyHistory()
    @AppStorage(Appearance.storageKey) private var appearance = Appearance.system.rawValue

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(link)
                .environmentObject(store)
                .environmentObject(history)
                .preferredColorScheme((Appearance(rawValue: appearance) ?? .system).colorScheme)
                .tint(Theme.accent)
                // A place shared from Apple Maps (Extensions/Share): turns on the watch, the drive in Apple Maps
                .onOpenURL { url in
                    guard let destination = NavigationIntegration.destination(from: url) else { return }
                    link.integrations.compactMap { $0 as? NavigationIntegration }.first?.start(to: destination)
                }
        }
    }
}
