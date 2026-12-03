import SwiftUI

struct RootView: View {
    @EnvironmentObject private var link: WatchLink
    @EnvironmentObject private var store: StriveStore

    enum Tab: Hashable { case today, fitness, nutrition, watch }
    @State private var tab: Tab = .today
    // The welcome page shows until a watch is set up, unless the user chose "Not now"
    @AppStorage("StriveHasWatch") private var hasWatch = WatchLink.hasKnownWatch
    @AppStorage("StriveWelcomeSkipped") private var welcomeSkipped = false

    var body: some View {
        Group {
            if hasWatch || welcomeSkipped {
                tabs
            } else {
                WelcomeView(link: link) { withAnimation { welcomeSkipped = true } }
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut, value: hasWatch)
        // Read the watch as soon as pairing completes, and the database at launch
        .onChange(of: link.isPaired) { _, paired in
            if paired { hasWatch = true; link.loadHealth() }
        }
        .task { await store.refresh() }
    }

    private var tabs: some View {
        TabView(selection: $tab) {
            TodayView(openWatch: { tab = .watch })
                .tabItem { Label("Today", systemImage: "heart.text.square.fill") }
                .tag(Tab.today)
            FitnessView()
                .tabItem { Label("Fitness", systemImage: "figure.run") }
                .tag(Tab.fitness)
            NutritionView()
                .tabItem { Label("Nutrition", systemImage: "fork.knife") }
                .tag(Tab.nutrition)
            WatchView(link: link)
                .tabItem { Label("Watch", systemImage: "applewatch") }
                .tag(Tab.watch)
        }
    }
}
