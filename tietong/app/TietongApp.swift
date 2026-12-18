import SwiftUI

@main
struct TietongApp: App {
    @State private var selectedTab = 0
    @State private var showSplash = true
    init() {
        // 启动即本地解压/解析离线时刻数据包并建索引（不联网）
        _ = OfflineData.shared
    }
    var body: some Scene {
        WindowGroup {
            ZStack {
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
            if showSplash {
                // 开屏：浅色白底 / 深色黑底（systemBackground），图标居中，下方英文名 TrackGo
                // 与系统 LaunchScreen 同版式衔接，停留约 1 秒淡出进主页，无广告无跳转
                ZStack {
                    Color(.systemBackground).ignoresSafeArea()
                    VStack(spacing: 16) {
                        if let icon = UIImage(named: "AppIcon1024") {
                            Image(uiImage: icon)
                                .resizable()
                                .frame(width: 96, height: 96)
                                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        }
                        Text("TrackGo")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundColor(.primary)
                    }
                    .offset(y: -36)
                }
                .transition(.opacity)
                .zIndex(1)
            }
            }
            .task {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                withAnimation(.easeOut(duration: 0.3)) { showSplash = false }
            }
        }
    }
}
