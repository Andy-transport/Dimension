import SwiftUI

// MARK: - 大幅削减玻璃（用户 2026-12-18 真机反馈「不要这么多玻璃」）
// 只保留：底栏系统玻璃（TabView 原生）、主按钮（.glassProminent）、小胶囊/小圆钮（.glass / glassCapsule）。
// 其余卡片与页面底全实色：浅灰分组底 + 白卡（深色黑底 + 深灰卡），选中/对错用实色描边+浅填充。

extension View {
    /// 实色卡片面（用户 2026-12-18「不要这么多玻璃」：大面积卡片改实色）。
    /// 浅色纯白、深色深灰（secondarySystemGroupedBackground）；tint 非空为选中/对错：
    /// 浅色填充 + 实色描边区分，不靠玻璃染色。
    func glassSurface(cornerRadius: CGFloat = 16, tint: Color? = nil, interactive: Bool = false) -> some View {
        self.background {
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(tint.map { $0.opacity(0.12) } ?? Color(uiColor: .secondarySystemGroupedBackground))
        }
        .overlay {
            if let tint {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(tint, lineWidth: 1.5)
            }
        }
    }

    /// 小胶囊保留系统原生单层液态玻璃（知识点胶囊、状态小标签等小控件）。
    @ViewBuilder
    func glassCapsule(tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            if let tint {
                self.glassEffect(interactive ? .regular.tint(tint).interactive() : .regular.tint(tint),
                                 in: Capsule())
            } else {
                self.glassEffect(interactive ? .regular.interactive() : .regular, in: Capsule())
            }
        } else {
            self.background {
                Capsule().fill(tint.map { $0.opacity(0.18) } ?? Color(uiColor: .secondarySystemGroupedBackground))
            }
        }
    }

    /// ABCD 选项卡：系统原生单层液态玻璃（用户 2026-12-18「ABCD改成液态玻璃」）。
    /// iOS 26 用 glassEffect（选中/对错染色+描边），低版本系统材质回退；其他卡片维持实色。
    @ViewBuilder
    func optionGlassSurface(cornerRadius: CGFloat = 14, tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(tint.map { interactive ? .regular.tint($0.opacity(0.35)).interactive() : .regular.tint($0.opacity(0.35)) }
                                 ?? (interactive ? .regular.interactive() : .regular),
                             in: RoundedRectangle(cornerRadius: cornerRadius))
                .overlay {
                    if let tint {
                        RoundedRectangle(cornerRadius: cornerRadius)
                            .strokeBorder(tint, lineWidth: 2)
                    }
                }
        } else {
            self.background {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(.regularMaterial)
                    .overlay {
                        if let tint {
                            RoundedRectangle(cornerRadius: cornerRadius).fill(tint.opacity(0.16))
                        }
                    }
            }
            .overlay {
                if let tint {
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(tint, lineWidth: 2)
                }
            }
        }
    }

    /// 刷题工具格：等宽小格玻璃面（图标+短标签），深浅色文字走 primary。
    @ViewBuilder
    func toolGlassCell(active: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(active ? .regular.tint(.accentColor.opacity(0.35)).interactive()
                                    : .regular.interactive(),
                             in: RoundedRectangle(cornerRadius: 14))
        } else {
            self.background {
                RoundedRectangle(cornerRadius: 14)
                    .fill(.regularMaterial)
                    .overlay {
                        if active {
                            RoundedRectangle(cornerRadius: 14).fill(Color.accentColor.opacity(0.16))
                        }
                    }
            }
        }
    }

    /// 页面底：系统设置式浅灰分组底（深色模式黑底），去掉蓝紫渐变晕染。
    func appGlassBackground() -> some View {
        background { Color(uiColor: .systemGroupedBackground).ignoresSafeArea() }
    }
}

/// 玻璃按钮：prominent 用染色玻璃（.glassProminent），普通用 .glass；低版本 bordered 回退。
struct GlassButton<Label: View>: View {
    var prominent: Bool = false
    var tint: Color = .accentColor
    var action: () -> Void
    @ViewBuilder var label: () -> Label

    var body: some View {
        if #available(iOS 26.0, *) {
            if prominent {
                Button(action: action, label: label)
                    .buttonStyle(.glassProminent)
                    .tint(tint)
            } else {
                Button(action: action, label: label)
                    .buttonStyle(.glass)
            }
        } else {
            if prominent {
                Button(action: action, label: label)
                    .buttonStyle(.borderedProminent)
                    .tint(tint)
            } else {
                Button(action: action, label: label)
                    .buttonStyle(.bordered)
            }
        }
    }
}

extension View {
    /// 给已有 Button 套玻璃样式（保留原 label 与布局）。
    @ViewBuilder
    func glassButtonStyle(prominent: Bool = false, tint: Color = .accentColor) -> some View {
        if #available(iOS 26.0, *) {
            if prominent {
                self.buttonStyle(.glassProminent).tint(tint)
            } else {
                self.buttonStyle(.glass)
            }
        } else {
            if prominent {
                self.buttonStyle(.borderedProminent).tint(tint)
            } else {
                self.buttonStyle(.bordered)
            }
        }
    }
}

// MARK: - 原卷真实图显示（白底卡、点图放大，深色不反色）
enum FigureLoader {
    static func image(named name: String) -> UIImage? {
        guard !name.isEmpty else { return nil }
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        if let url = Bundle.main.url(forResource: base, withExtension: ext, subdirectory: "figures"),
           let img = UIImage(contentsOfFile: url.path) { return img }
        if let path = Bundle.main.path(forResource: name, ofType: nil, inDirectory: "figures") {
            return UIImage(contentsOfFile: path)
        }
        return nil
    }
}

struct QuestionFigureView: View {
    let question: Question
    @State private var zoomed = false
    var body: some View {
        if question.figure.hasPrefix("mock-diagram:") {
            VStack(spacing: 6) {
                MockDiagramView(kind: String(question.figure.dropFirst("mock-diagram:".count)))
                    .frame(height: 200)
                Text("模拟卷图（原生绘制示意，非真题原图）")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(10)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 14))
        } else if let img = FigureLoader.image(named: question.figure) {
            Button { zoomed = true } label: {
                VStack(spacing: 6) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 420)
                    Label("原卷图 · 点图放大", systemImage: "magnifyingglass")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .padding(10)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .sheet(isPresented: $zoomed) {
                FigureZoomView(image: img, title: question.metaLine)
            }
        } else if !question.figure.isEmpty {
            Label("原卷图文件缺失（\(question.figure)），待补", systemImage: "photo.badge.exclamationmark")
                .font(.footnote).foregroundStyle(.orange)
        }
    }
}

struct FigureZoomView: View {
    let image: UIImage
    var title: String
    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    var body: some View {
        NavigationStack {
            ZStack {
                Color.white.ignoresSafeArea()
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(scale)
                    .offset(offset)
                    .gesture(MagnificationGesture()
                        .onChanged { v in scale = min(max(lastScale * v, 1), 6) }
                        .onEnded { _ in lastScale = scale })
                    .gesture(DragGesture()
                        .onChanged { v in
                            offset = CGSize(width: lastOffset.width + v.translation.width,
                                            height: lastOffset.height + v.translation.height)
                        }
                        .onEnded { _ in lastOffset = offset })
                    .onTapGesture(count: 2) {
                        withAnimation {
                            scale = scale > 1 ? 1 : 2.5
                            lastScale = scale
                            offset = .zero; lastOffset = .zero
                        }
                    }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("关闭") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button("还原") { scale = 1; lastScale = 1; offset = .zero; lastOffset = .zero }
                }
            }
        }
    }
}

// 模拟卷原生示意图（函数图/电路/图表/地图示意，数据以题干文字为准）
struct MockDiagramView: View {
    let kind: String
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let axis = Path { p in
                p.move(to: CGPoint(x: 36, y: 12)); p.addLine(to: CGPoint(x: 36, y: h - 28))
                p.move(to: CGPoint(x: 36, y: h - 28)); p.addLine(to: CGPoint(x: w - 16, y: h - 28))
            }
            ctx.stroke(axis, with: .color(.gray), lineWidth: 1.2)
            switch kind {
            case "circuit":
                var wire = Path()
                wire.move(to: CGPoint(x: 60, y: h - 40))
                wire.addLine(to: CGPoint(x: 60, y: 40))
                wire.addLine(to: CGPoint(x: w - 70, y: 40))
                wire.addLine(to: CGPoint(x: w - 70, y: h - 40))
                wire.addLine(to: CGPoint(x: 60, y: h - 40))
                ctx.stroke(wire, with: .color(.black), lineWidth: 2)
                ctx.stroke(Path(ellipseIn: CGRect(x: w / 2 - 26, y: 14, width: 52, height: 52)),
                           with: .color(.black), lineWidth: 2)
                ctx.draw(Text("A").font(.headline).foregroundColor(.black),
                         at: CGPoint(x: w / 2, y: 40))
                ctx.draw(Text("电源").font(.caption).foregroundColor(.black),
                         at: CGPoint(x: 60, y: h - 18))
                ctx.draw(Text("电阻/用电器").font(.caption).foregroundColor(.black),
                         at: CGPoint(x: w - 70, y: h - 18))
            case "map":
                for i in 0..<5 {
                    var line = Path()
                    let y = 30 + CGFloat(i) * (h - 70) / 4
                    line.move(to: CGPoint(x: 30, y: y))
                    line.addCurve(to: CGPoint(x: w - 30, y: y + (i % 2 == 0 ? 18 : -18)),
                                  control1: CGPoint(x: w * 0.35, y: y - 26),
                                  control2: CGPoint(x: w * 0.65, y: y + 26))
                    ctx.stroke(line, with: .color(.brown.opacity(0.7)), lineWidth: 1.4)
                }
                ctx.draw(Text("N ↑").font(.headline).foregroundColor(.black),
                         at: CGPoint(x: w - 36, y: 24))
                ctx.draw(Text("示意等高线/区域（方位与数据以题干为准）").font(.caption).foregroundColor(.gray),
                         at: CGPoint(x: w / 2, y: h - 14))
            case "chart":
                let values: [CGFloat] = [0.35, 0.62, 0.48, 0.85, 0.70]
                let bw = (w - 90) / CGFloat(values.count)
                for (i, v) in values.enumerated() {
                    let bh = (h - 70) * v
                    let rect = CGRect(x: 52 + CGFloat(i) * bw, y: h - 28 - bh,
                                      width: bw * 0.58, height: bh)
                    ctx.fill(Path(rect), with: .color(.blue.opacity(0.65)))
                }
                ctx.draw(Text("数据以题干表格为准").font(.caption).foregroundColor(.gray),
                         at: CGPoint(x: w / 2, y: 16))
            default: // function
                var curve = Path()
                for i in 0...60 {
                    let t = CGFloat(i) / 60
                    let x = 40 + t * (w - 70)
                    let y = h - 34 - (sin(t * .pi * 1.6) * 0.5 + t * 0.55 + 0.18) * (h - 80)
                    if i == 0 { curve.move(to: CGPoint(x: x, y: y)) }
                    else { curve.addLine(to: CGPoint(x: x, y: y)) }
                }
                ctx.stroke(curve, with: .color(.blue), lineWidth: 2.4)
                ctx.draw(Text("y").font(.headline).foregroundColor(.black), at: CGPoint(x: 24, y: 18))
                ctx.draw(Text("x").font(.headline).foregroundColor(.black), at: CGPoint(x: w - 18, y: h - 18))
            }
        }
        .background(Color.white)
    }
}
