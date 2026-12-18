import SwiftUI

@main
struct TietongApp: App {
    @StateObject private var stationStore = StationStore()
    var body: some Scene {
        WindowGroup {
            // 底部 Tab 栏保持系统原生，iOS 26 自动为液态玻璃底栏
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
