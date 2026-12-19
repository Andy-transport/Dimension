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
                        if let icon = UIImage(contentsOfFile: FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("custom-app-icon.png").path)
                            ?? UIImage(named: UIApplication.shared.alternateIconName.map { "Splash" + String($0.dropFirst(7)) } ?? "SplashIcon") ?? UIImage(named: "SplashIcon") {
                            Image(uiImage: icon)
                                .resizable()
                                .frame(width: 96, height: 96)
                                .clipShape(RoundedRectangle(cornerRadius: 21))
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
// （车次默认车头：选中与未选中同图，浅色黑、深色白）。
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
        // 选中与未选中同图：始终读选中图并渲染黑色线条；
        // 旧版未选中灰图不再使用，更新后未选中也与选中一致。
        _ = selected
        guard let data = try? Data(contentsOf: selectedURL), let img = UIImage(data: data) else { return nil }
        // 抠图去底、仅保留线条：选中/未选中均为黑色线条，底透明。
        // 旧版整图压暗的黑块存图读取时同样提取线条恢复。
        return lineIcon(img, selected: true)
    }
    static func save(_ source: UIImage) {
        // 中心裁方后高分辨率提取线条，存 28pt@3x 透明底线条图
        let side = min(source.size.width, source.size.height)
        let crop = CGRect(x: (source.size.width - side) / 2, y: (source.size.height - side) / 2, width: side, height: side)
        guard let cg = source.cgImage?.cropping(to: crop) else { return }
        let square = UIImage(cgImage: cg)
        let fmt = UIGraphicsImageRendererFormat.default(); fmt.scale = 3; fmt.opaque = false
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 84, height: 84), format: fmt)
        let big = renderer.image { _ in square.draw(in: CGRect(x: 0, y: 0, width: 84, height: 84)) }
        if let black = lineIcon(big, selected: true), let data = black.pngData() {
            try? data.write(to: selectedURL)
            // 未选中与选中同图，兼容旧文件位置也写同一张。
            try? data.write(to: unselectedURL)
        }
        NotificationCenter.default.post(name: .ttCustomTrainIconChanged, object: nil)
    }
    static func reset() {
        try? FileManager.default.removeItem(at: selectedURL)
        try? FileManager.default.removeItem(at: unselectedURL)
        NotificationCenter.default.post(name: .ttCustomTrainIconChanged, object: nil)
    }

    // 线条提取：边缘梯度 + 局部暗线，背景（边框主色）距离做前景掩膜，
    // 输出透明底、黑色线条。已是透明线条图则只换色。
    private static func lineIcon(_ img: UIImage, selected: Bool) -> UIImage? {
        guard let cg0 = img.cgImage else { return nil }
        let n = cg0.width >= 168 ? 252 : 84
        let fmt = UIGraphicsImageRendererFormat.default(); fmt.scale = 1; fmt.opaque = false
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: n, height: n), format: fmt)
        let sized = renderer.image { _ in img.draw(in: CGRect(x: 0, y: 0, width: n, height: n)) }
        guard let cg = sized.cgImage else { return nil }
        let w = cg.width, h = cg.height
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        let count = w * h
        var r = [Double](repeating: 0, count: count)
        var g = [Double](repeating: 0, count: count)
        var b = [Double](repeating: 0, count: count)
        var aIn = [Double](repeating: 0, count: count)
        var transparent = 0
        for i in 0..<count {
            let a = Double(pixels[i * 4 + 3]) / 255.0
            aIn[i] = a
            if a < 0.5 { transparent += 1 }
            if a > 0.001 {
                r[i] = min(255, Double(pixels[i * 4]) / a)
                g[i] = min(255, Double(pixels[i * 4 + 1]) / a)
                b[i] = min(255, Double(pixels[i * 4 + 2]) / a)
            }
        }
        var alpha = [Double](repeating: 0, count: count)
        if Double(transparent) / Double(count) > 0.25 {
            // 已抠好的透明线条图：保留 alpha 形状，只换线条颜色
            alpha = aIn
            return render(alpha: alpha, w: w, selected: selected, boost: false)
        }
        var lum = (0..<count).map { 0.299 * r[$0] + 0.587 * g[$0] + 0.114 * b[$0] }
        // 旧黑块/灰块存图对比度被压扁：动态范围太窄时先拉伸恢复
        let sorted = lum.sorted()
        let lo = sorted[Int(Double(count - 1) * 0.02)]
        let hi = sorted[Int(Double(count - 1) * 0.98)]
        if hi - lo < 170 && hi > lo {
            for i in 0..<count {
                r[i] = min(255, max(0, (r[i] - lo) / (hi - lo) * 255))
                g[i] = min(255, max(0, (g[i] - lo) / (hi - lo) * 255))
                b[i] = min(255, max(0, (b[i] - lo) / (hi - lo) * 255))
                lum[i] = 0.299 * r[i] + 0.587 * g[i] + 0.114 * b[i]
            }
        }
        // 背景色 = 边框像素中位数
        var borderIdx: [Int] = []
        for x in 0..<w { for y in [0, 1, 2, h - 3, h - 2, h - 1] { borderIdx.append(y * w + x) } }
        for y in 0..<h { for x in [0, 1, 2, w - 3, w - 2, w - 1] { borderIdx.append(y * w + x) } }
        func median(_ vals: [Double]) -> Double { let s = vals.sorted(); return s[s.count / 2] }
        let bgR = median(borderIdx.map { r[$0] })
        let bgG = median(borderIdx.map { g[$0] })
        let bgB = median(borderIdx.map { b[$0] })
        let radius = max(2, n / 28)
        let blur = boxBlur(lum, w: w, h: h, radius: radius)
        var fg = [Double](repeating: 0, count: count)
        for i in 0..<count {
            let d = ((r[i] - bgR) * (r[i] - bgR) + (g[i] - bgG) * (g[i] - bgG) + (b[i] - bgB) * (b[i] - bgB)).squareRoot()
            fg[i] = min(1, max(0, (d - 18) / 60))
        }
        let fgBlur = boxBlur(fg, w: w, h: h, radius: radius)
        for y in 0..<h {
            for x in 0..<w {
                let i = y * w + x
                var gx = 0.0, gy = 0.0, cgx = 0.0, cgy = 0.0
                if x > 0 && x < w - 1 {
                    gx = (lum[i + 1] - lum[i - 1]) / 2
                    cgx = max(abs(r[i + 1] - r[i - 1]), abs(g[i + 1] - g[i - 1]), abs(b[i + 1] - b[i - 1])) / 2
                }
                if y > 0 && y < h - 1 {
                    gy = (lum[i + w] - lum[i - w]) / 2
                    cgy = max(abs(r[i + w] - r[i - w]), abs(g[i + w] - g[i - w]), abs(b[i + w] - b[i - w])) / 2
                }
                let grad = max((gx * gx + gy * gy).squareRoot(),
                               (cgx * cgx + cgy * cgy).squareRoot() * 0.8)
                let edge = min(1, max(0, (grad - 10) / 55))
                let local = min(1, max(0, (blur[i] - lum[i] - 10) / 50))
                let mask = min(1, fgBlur[i] * 2.2)
                var v = max(edge, local) * mask
                v = max(v, local * min(1, max(0, (90 - lum[i]) / 60)))
                alpha[i] = v
            }
        }
        return render(alpha: alpha, w: w, selected: selected, boost: true)
    }

    private static func boxBlur(_ src: [Double], w: Int, h: Int, radius: Int) -> [Double] {
        // 积分图盒式模糊，边缘钳制
        var integral = [Double](repeating: 0, count: (w + 1) * (h + 1))
        for y in 0..<h {
            var rowSum = 0.0
            for x in 0..<w {
                rowSum += src[y * w + x]
                integral[(y + 1) * (w + 1) + x + 1] = integral[y * (w + 1) + x + 1] + rowSum
            }
        }
        var out = [Double](repeating: 0, count: w * h)
        for y in 0..<h {
            let y0 = max(0, y - radius), y1 = min(h, y + radius + 1)
            for x in 0..<w {
                let x0 = max(0, x - radius), x1 = min(w, x + radius + 1)
                let sum = integral[y1 * (w + 1) + x1] - integral[y0 * (w + 1) + x1]
                    - integral[y1 * (w + 1) + x0] + integral[y0 * (w + 1) + x0]
                out[y * w + x] = sum / Double((x1 - x0) * (y1 - y0))
            }
        }
        return out
    }

    private static func render(alpha: [Double], w: Int, selected: Bool, boost: Bool) -> UIImage? {
        // 下采样到 84px（28pt@3x），线条单色、底透明（预乘）
        let out = 84
        let factor = max(1, w / out)
        var pixels = [UInt8](repeating: 0, count: out * out * 4)
        let gray: Double = selected ? 0 : 140
        for y in 0..<out {
            for x in 0..<out {
                var sum = 0.0, cnt = 0
                for dy in 0..<factor {
                    for dx in 0..<factor {
                        let sx = min(w - 1, x * factor + dx), sy = min(w - 1, y * factor + dy)
                        sum += alpha[sy * w + sx]; cnt += 1
                    }
                }
                var a = sum / Double(cnt)
                if boost { a = 1 - pow(1 - a, 1.8) }
                let i = (y * out + x) * 4
                let v = UInt8(min(255, gray * a))
                pixels[i] = v; pixels[i + 1] = v; pixels[i + 2] = v
                pixels[i + 3] = UInt8(min(255, a * 255))
            }
        }
        guard let ctx = CGContext(data: &pixels, width: out, height: out, bitsPerComponent: 8,
                                  bytesPerRow: out * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let cg = ctx.makeImage() else { return nil }
        return UIImage(cgImage: cg, scale: 3, orientation: .up)
    }
}

struct RootTabView: View {
    @State private var iconRefresh = 0
    @Binding var selectedTab: Int
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        TabView(selection: $selectedTab) {
            TrainQueryView()
                .tabItem { Label { Text("车次") } icon: { Group { if let custom = CustomTrainIcon.image(selected: selectedTab == 0) { Image(uiImage: custom).resizable().scaledToFit().frame(width: 28, height: 28).clipped() } else { Image(colorScheme == .dark ? "TrainTabIconWhite" : "TrainTabIconBlack").resizable().scaledToFit().frame(width: 28, height: 28) } }.id(iconRefresh) } }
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
