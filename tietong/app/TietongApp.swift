import SwiftUI

@main
struct TietongApp: App {
    init() {
        // 启动即本地解压/解析离线时刻数据包并建索引（不联网）
        _ = OfflineData.shared
    }
    var body: some Scene {
        WindowGroup {
            // 底部 Tab 栏保持系统原生，iOS 26 自动为液态玻璃底栏
            TabView {
                TrainQueryView()
                    .tabItem { Label("车次", systemImage: "tram.fill") }
                RoutingQueryView()
                    .tabItem { Label("交路", systemImage: "arrow.triangle.branch") }
                PlanMapView()
                    .tabItem { Label("规划图", systemImage: "map") }
                AboutView()
                    .tabItem { Label("关于", systemImage: "info.circle") }
            }
        }
    }
}
