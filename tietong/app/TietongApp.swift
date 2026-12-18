import SwiftUI

@main
struct TietongApp: App {
    @State private var selectedTab = 0
    init() {
        // 启动即本地解压/解析离线时刻数据包并建索引（不联网）
        _ = OfflineData.shared
    }
    var body: some Scene {
        WindowGroup {
            // 底部 Tab 栏保持系统原生，iOS 26 自动为液态玻璃底栏
            TabView(selection: $selectedTab) {
                TrainQueryView()
                    .tabItem { Label("车次", systemImage: "tram.fill") }
                    .tag(0)
                RoutingQueryView()
                    .tabItem { Label("交路", systemImage: "arrow.triangle.branch") }
                    .tag(1)
                PlanMapView()
                    .tabItem { Label("规划图", systemImage: "map") }
                    .tag(2)
                StationMapView()
                    .tabItem { Label("地图", systemImage: "mappin.and.ellipse") }
                    .tag(3)
                AboutView()
                    .tabItem { Label("关于", systemImage: "info.circle") }
                    .tag(4)
            }
            .onReceive(NotificationCenter.default.publisher(for: .ttMapSetStation)) { _ in
                selectedTab = 0
            }
            .onReceive(NotificationCenter.default.publisher(for: .ttMapShowTrain)) { _ in
                selectedTab = 3
            }
        }
    }
}
