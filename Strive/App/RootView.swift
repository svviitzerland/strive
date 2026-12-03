import SwiftUI

struct RootView: View {
    @EnvironmentObject private var link: WatchLink
    @EnvironmentObject private var store: StriveStore

    enum Tab: Hashable { case today, fitness, nutrition, watch }
    @State private var tab: Tab = .today

    var body: some View {
        TabView(selection: $tab) {
            TodayView(openWatch: { tab = .watch })
                .tabItem { Label("Today", systemImage: "circle.circle") }
                .tag(Tab.today)
            FitnessView()
                .tabItem { Label("Fitness", systemImage: "figure.strengthtraining.traditional") }
                .tag(Tab.fitness)
            NutritionView()
                .tabItem { Label("Nutrition", systemImage: "fork.knife") }
                .tag(Tab.nutrition)
            WatchView(link: link)
                .tabItem { Label("Watch", systemImage: "applewatch.side.right") }
                .tag(Tab.watch)
        }
        // Read the watch as soon as the saved pairing completes, and the database at launch
        .onChange(of: link.isPaired) { _, paired in if paired { link.loadHealth() } }
        .task { await store.refresh() }
    }
}
