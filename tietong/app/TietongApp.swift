import SwiftUI

@main
struct TietongApp: App {
    @State private var selectedTab = 0
    @State private var showSplash = true
    @State private var splashOpacity = 1.0
    @State private var dataReady = false
    var body: some Scene {
        WindowGroup {
            ZStack {
            if dataReady {
            // 底部 Tab 栏保持系统原生，iOS 26 自动为液态玻璃底栏
            // 数据就绪后才构建 TabView，且先在不透明开屏下构建完成再淡出开屏，
            // 不做双层交叉淡入，避免开屏闪/跳
            RootTabView(selectedTab: $selectedTab)
            }
            if showSplash {
                // 开屏：浅色白底 / 深色黑底（systemBackground），图标居中，下方英文名 TrackGo
                // 与系统 LaunchScreen 像素级一致，消除切换闪跳：
                // - 忽略安全区按全屏绝对定位（旧版 VStack 在安全区内居中再 offset，
                //   与 LaunchScreen 全屏居中差约 12.5pt，切换时图标/文字上跳）
                // - 图标中心 = 全屏中心 y-36，96x96；文字框高 34，中心 = 全屏中心 y+45
                //   （= 图标底 +16 间距 + 半框高），与 storyboard 约束逐项相同
                // - 图标用烘焙圆角透明角的 SplashIcon.png，LaunchScreen 与此处共用同一文件
                //   （旧版 LaunchScreen 方角、此处圆角裁切，形状闪变）
                GeometryReader { geo in
                    ZStack {
                        Color(.systemBackground)
                        if let icon = UIImage(named: UIApplication.shared.alternateIconName.map { "Splash" + String($0.dropFirst(7)) } ?? "SplashIcon") ?? UIImage(named: "SplashIcon") {
                            Image(uiImage: icon)
                                .resizable()
                                .frame(width: 96, height: 96)
                                .position(x: geo.size.width / 2, y: geo.size.height / 2 - 36)
                        }
                        Text("TrackGo")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundColor(.primary)
                            .frame(width: 200, height: 34)
                            .position(x: geo.size.width / 2, y: geo.size.height / 2 + 45)
                    }
                }
                .ignoresSafeArea()
                .opacity(splashOpacity)
                .zIndex(1)
            }
            }
            .task {
                // 重活全放后台：离线包 gunzip/JSON 解析/建索引、坐标表、全国线网段生成，
                // 不阻塞主线程。开屏最短停留约 0.6 秒，数据慢时等数据就绪再进主页。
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
                // 先让 TabView 在不透明开屏下构建并完成首帧布局（无动画、不交叉淡入），
                // 再只淡出开屏一层，淡完移除（此时已全透明，移除无闪烁）
                dataReady = true
                try? await Task.sleep(for: .milliseconds(80))
                withAnimation(.easeOut(duration: 0.25)) {
                    splashOpacity = 0
                }
                try? await Task.sleep(for: .milliseconds(300))
                showSplash = false
            }
        }
    }
}


// 底栏/iPad 顶栏选中实心、未选中空心：深色选中白、浅色选中黑，文字系统默认不变色
// （车次蓝车头例外，选中蓝/未选中白）。
// (27) 在 View 层读 colorScheme 后文字已随深浅变白/变黑，但交路选中图标仍看不见：
// 真根因是交路符号的 .fill 变体不存在（arrow.triangle.branch 无填充版），
// Image(systemName:) 静默渲染为空，选中格只剩黑底。其余 tab 的 .fill 符号均存在。
// 修法：交路选中/未选中都用存在的 arrow.triangle.branch，选中加粗（.black 字重）
// 区分实心感，颜色由 tint 深白/浅黑控制，与文字一致。

extension Notification.Name { static let ttCustomTrainIconChanged = Notification.Name("ttCustomTrainIconChanged") }

enum CustomTrainIcon {
    static var dir: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0] }
    static var selectedURL: URL { dir.appendingPathComponent("custom-train-icon-selected.png") }
    static var unselectedURL: URL { dir.appendingPathComponent("custom-train-icon-unselected.png") }
    static func image(selected: Bool) -> UIImage? {
        let url = selected ? selectedURL : unselectedURL
        guard let data = try? Data(contentsOf: url), let img = UIImage(data: data) else { return nil }
        // 定尺寸：无论存图多大，统一重绘为 28pt@3x，防底栏被撑爆挤压其他 tab
        let fmt = UIGraphicsImageRendererFormat.default(); fmt.scale = 3
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 28, height: 28), format: fmt)
        let sized = renderer.image { _ in img.draw(in: CGRect(x: 0, y: 0, width: 28, height: 28)) }
        // 选中黑、未选中灰（旧存图读取时同样转换）
        return tinted(sized, selected: selected) ?? sized
    }
    static func save(_ source: UIImage) {
        // 中心裁方、缩到 180；选中=原图，未选中=去色提亮版
        let side = min(source.size.width, source.size.height)
        let crop = CGRect(x: (source.size.width - side) / 2, y: (source.size.height - side) / 2, width: side, height: side)
        guard let cg = source.cgImage?.cropping(to: crop) else { return }
        let square = UIImage(cgImage: cg)
        let fmt = UIGraphicsImageRendererFormat.default(); fmt.scale = 3
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 28, height: 28), format: fmt)
        let sel = renderer.image { _ in square.draw(in: CGRect(x: 0, y: 0, width: 28, height: 28)) }
        if let black = tinted(sel, selected: true) { try? black.pngData()?.write(to: selectedURL) }
        if let gray = tinted(sel, selected: false) { try? gray.pngData()?.write(to: unselectedURL) }
        NotificationCenter.default.post(name: .ttCustomTrainIconChanged, object: nil)
    }
    static func reset() {
        try? FileManager.default.removeItem(at: selectedURL)
        try? FileManager.default.removeItem(at: unselectedURL)
        NotificationCenter.default.post(name: .ttCustomTrainIconChanged, object: nil)
    }
    private static func tinted(_ img: UIImage, selected: Bool) -> UIImage? {
        guard let cg = img.cgImage else { return nil }
        let w = cg.width, h = cg.height
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let a = Double(pixels[i + 3]) / 255.0
            if a > 0 {
                let lum = 0.299 * Double(pixels[i]) + 0.587 * Double(pixels[i + 1]) + 0.114 * Double(pixels[i + 2])
                let v = UInt8(min(255, selected ? (lum / a) * 0.30 : (lum / a) * 0.45 + 140) * a)
                pixels[i] = v; pixels[i + 1] = v; pixels[i + 2] = v
            }
        }
        guard let out = ctx.makeImage() else { return nil }
        return UIImage(cgImage: out, scale: img.scale, orientation: .up)
    }
}

struct RootTabView: View {
    @State private var iconRefresh = 0
    @Binding var selectedTab: Int
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        TabView(selection: $selectedTab) {
            TrainQueryView()
                .tabItem { Label { Text("车次") } icon: { Group { if let custom = CustomTrainIcon.image(selected: selectedTab == 0) { Image(uiImage: custom).resizable().scaledToFit().frame(width: 28, height: 28).clipped() } else { Image(selectedTab == 0 ? "TrainTabIcon" : "TrainTabIconWhite").resizable().scaledToFit().frame(width: 28, height: 28) } }.id(iconRefresh) } }
                .tag(0)
            RoutingQueryView()
                .tabItem { Label { Text("交路") } icon: { Image(systemName: "arrow.triangle.branch").fontWeight(selectedTab == 1 ? .black : .regular) } }
                .tag(1)
            PlanMapView()
                .tabItem { Label("规划图", systemImage: selectedTab == 2 ? "map.fill" : "map") }
                .tag(2)
            StationMapView()
                .tabItem { Label("地图", systemImage: selectedTab == 3 ? "mappin.circle.fill" : "mappin.and.ellipse") }
                .tag(3)
            AboutView()
                .tabItem { Label("关于", systemImage: selectedTab == 4 ? "info.circle.fill" : "info.circle") }
                .tag(4)
        }
        .tint(colorScheme == .dark ? Color.white : Color.black)
        .ttSidebarAdaptable()
        .onReceive(NotificationCenter.default.publisher(for: .ttCustomTrainIconChanged)) { _ in iconRefresh += 1 }
        .onReceive(NotificationCenter.default.publisher(for: .ttMapSetStation)) { _ in
            selectedTab = 0
        }
        .onReceive(NotificationCenter.default.publisher(for: .ttMapShowTrain)) { _ in
            selectedTab = 3
        }
        .onReceive(NotificationCenter.default.publisher(for: .ttOpenRouting)) { _ in
            selectedTab = 1
        }
    }
}

extension View {
    // Duo 展开 / iPad 宽屏底栏转系统原生侧栏（iOS 18+），折叠外屏与 iPhone 保持底栏
    @ViewBuilder
    func ttSidebarAdaptable() -> some View {
        if #available(iOS 18.0, *) {
            self.tabViewStyle(.sidebarAdaptable)
        } else {
            self
        }
    }
}
