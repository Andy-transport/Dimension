import SwiftUI

@main
struct TietongApp: App {
    @StateObject private var stationStore = StationStore()
    var body: some Scene {
        WindowGroup {
            TabView {
                TrainQueryView()
                    .tabItem { Label("车次", systemImage: "tram.fill") }
                RoutingQueryView()
                    .tabItem { Label("交路", systemImage: "arrow.triangle.branch") }
                AboutView()
                    .tabItem { Label("关于", systemImage: "info.circle") }
            }
            .environmentObject(stationStore)
        }
    }
}
