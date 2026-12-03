import SwiftUI
import Charts

/// The full watch readings (heart rate, SpO2, live heart rate) — the former Health tab.
struct VitalsView: View {
    @EnvironmentObject private var link: WatchLink

    var body: some View {
        List { VitalsSections(link: link) }
            .page()
            .refreshable { link.loadHealth() }
            .navigationTitle("Vitals")
    }
}
