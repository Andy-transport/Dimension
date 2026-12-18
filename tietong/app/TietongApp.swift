import SwiftUI

@main
struct TietongApp: App {
    @State private var selectedTab = 0
    @State private var showSplash = true
    @State private var dataReady = false
    var body: some Scene {
        WindowGroup {
            ZStack {
            if dataReady {
            // 底部 Tab 栏保持系统原生，iOS 26 自动为液态玻璃底栏
            // 数据就绪后才构建 TabView，避免开屏期间主页构建与解析抢主线程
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
            .transition(.opacity)
            }
            if showSplash {
                // 开屏：浅色白底 / 深色黑底（systemBackground），图标居中，下方英文名 TrackGo
                // 与系统 LaunchScreen 同版式衔接；后台预加载离线数据，就绪后淡出进主页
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
                // 重活全放后台：离线包 gunzip/JSON 解析/建索引、坐标表、全国线网段生成，
                // 不阻塞主线程，开屏首帧与淡出动画保持流畅。开屏最短停留约 0.6 秒，
                // 数据慢时等数据就绪再进主页，不人为拖满 1 秒。
                let start = ContinuousClock.now
                await Task.detached(priority: .userInitiated) {
                    _ = OfflineData.shared
                    _ = RailNetwork.coordsByIdx
                    _ = RailNetwork.segments
                }.value
                let elapsed = ContinuousClock.now - start
                let minSplash: Duration = .milliseconds(600)
                if elapsed < minSplash {
                    try? await Task.sleep(for: minSplash - elapsed)
                }
                withAnimation(.easeOut(duration: 0.25)) {
                    dataReady = true
                    showSplash = false
                }
            }
        }
    }
}
