import SwiftUI
import PhotosUI
import UIKit

// MARK: - 动车组图标（原创矢量，SwiftUI Canvas 原生绘制，无图片资源）
// 只用车型外观的事实特征（鼻型、风挡、色带颜色）区分家族；
// 不画国铁/厂家 logo，不描摹任何现成插画。

enum EMUFamily: String, CaseIterable {
    case crh1 = "CRH1"
    case crh2 = "CRH2"
    case crh3 = "CRH3"
    case crh5 = "CRH5"
    case crh6 = "CRH6"
    case crh380 = "CRH380"
    case cr400af = "CR400AF"
    case cr400bf = "CR400BF"
    case cr300af = "CR300AF"
    case cr300bf = "CR300BF"
    case cj = "CJ"
    case generic = "通用动车组"

    /// modelName 前缀匹配（最长前缀优先）：
    /// CR400AF-A / CR400AF5033 -> CR400AF；CRH2A -> CRH2；CRH380AL -> CRH380；
    /// CJ6 / CJ1 -> CJ；匹配不上 -> 通用动车组（不空白）。
    static func match(_ model: String) -> EMUFamily {
        let s = model.uppercased()
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: " ", with: "")
        let ordered: [EMUFamily] = [.cr400af, .cr400bf, .cr300af, .cr300bf,
                                    .crh380, .crh1, .crh2, .crh3, .crh5, .crh6, .cj]
        for family in ordered where s.hasPrefix(family.rawValue) {
            return family
        }
        return .generic
    }

    /// 鼻型：尖长 / 鸭嘴 / 钝圆（事实特征的概括）
    enum Nose { case pointed, duckbill, blunt }
    var nose: Nose {
        switch self {
        case .cr400af, .cr400bf, .crh380, .crh3: return .pointed
        case .crh2, .cr300af, .cr300bf: return .duckbill
        case .crh1, .crh5, .crh6, .cj, .generic: return .blunt
        }
    }

    /// 色带颜色（车型外观事实特征）
    var stripe: Color {
        switch self {
        case .cr400af, .cr300af: return .red
        case .cr400bf, .cr300bf: return Color(red: 0.72, green: 0.53, blue: 0.16) // 金色带
        case .crh380, .crh3: return .blue
        case .crh2: return Color(red: 0.10, green: 0.35, blue: 0.75)
        case .crh1: return Color(red: 0.05, green: 0.55, blue: 0.60)
        case .crh5: return Color(red: 0.15, green: 0.45, blue: 0.85)
        case .crh6: return .orange
        case .cj: return Color(red: 0.85, green: 0.30, blue: 0.20)
        case .generic: return .gray
        }
    }
}

/// 动车组侧面小图标：车身 + 鼻型 + 风挡 + 车窗带 + 色带 + 转向架。
/// 深浅色自适应（车身随 colorScheme），尺寸克制，放在液态玻璃卡面上不挤压文字。
struct EMUIconView: View {
    var model: String
    var width: CGFloat = 56
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var customStore = EMUCustomIconStore.shared

    var body: some View {
        let family = EMUFamily.match(model)
        // 用户本地自选图优先（aspectFill 圆角裁剪），没有则自画矢量
        if let custom = customStore.image(for: family) {
            Image(uiImage: custom)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: width, height: width * 0.40)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .accessibilityLabel("\(family.rawValue) 自定义图标")
        } else {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let bodyTop = h * 0.16
            let bodyBottom = h * 0.78
            let left = w * 0.03
            // 鼻尖位置随鼻型变化
            let noseX: CGFloat
            let noseY: CGFloat
            switch family.nose {
            case .pointed: noseX = w * 0.99; noseY = h * 0.66
            case .duckbill: noseX = w * 0.97; noseY = h * 0.72
            case .blunt: noseX = w * 0.93; noseY = h * 0.60
            }
            let roofEndX = family.nose == .blunt ? w * 0.78 : w * 0.62

            // 车身轮廓（原创概括线条）
            var body = Path()
            body.move(to: CGPoint(x: left, y: bodyBottom))
            body.addLine(to: CGPoint(x: left, y: bodyTop + h * 0.08))
            body.addQuadCurve(to: CGPoint(x: left + w * 0.06, y: bodyTop),
                              control: CGPoint(x: left, y: bodyTop))
            body.addLine(to: CGPoint(x: roofEndX, y: bodyTop))
            body.addQuadCurve(to: CGPoint(x: noseX, y: noseY),
                              control: CGPoint(x: w * 0.90, y: bodyTop + h * 0.06))
            body.addQuadCurve(to: CGPoint(x: noseX - w * 0.05, y: bodyBottom),
                              control: CGPoint(x: noseX, y: bodyBottom))
            body.closeSubpath()

            let bodyFill: Color = scheme == .dark
                ? Color(white: 0.82) : Color(white: 0.98)
            ctx.fill(body, with: .color(bodyFill))
            ctx.stroke(body, with: .color(Color.primary.opacity(0.45)), lineWidth: 1)

            // 车窗带 + 前风挡
            let winY = h * 0.30, winH = h * 0.16
            let winRect = CGRect(x: left + w * 0.05, y: winY,
                                 width: roofEndX - left - w * 0.02, height: winH)
            ctx.fill(Path(roundedRect: winRect, cornerRadius: winH * 0.35),
                     with: .color(Color(red: 0.16, green: 0.24, blue: 0.36)))
            var shield = Path()
            shield.move(to: CGPoint(x: roofEndX + w * 0.03, y: winY))
            shield.addQuadCurve(to: CGPoint(x: noseX - w * 0.07, y: noseY - h * 0.04),
                                control: CGPoint(x: w * 0.88, y: winY))
            shield.addLine(to: CGPoint(x: roofEndX + w * 0.03, y: winY + winH))
            shield.closeSubpath()
            ctx.fill(shield, with: .color(Color(red: 0.16, green: 0.24, blue: 0.36)))

            // 色带（沿车身下部，鼻部上挑）
            var stripe = Path()
            let stripeY = h * 0.60
            stripe.move(to: CGPoint(x: left, y: stripeY))
            stripe.addLine(to: CGPoint(x: w * 0.72, y: stripeY))
            stripe.addQuadCurve(to: CGPoint(x: noseX - w * 0.02, y: noseY - h * 0.02),
                                control: CGPoint(x: w * 0.88, y: stripeY))
            stripe.addLine(to: CGPoint(x: noseX - w * 0.05, y: bodyBottom - h * 0.04))
            stripe.addLine(to: CGPoint(x: left, y: bodyBottom - h * 0.04))
            stripe.closeSubpath()
            ctx.fill(stripe, with: .color(family.stripe.opacity(0.92)))

            // 车门线（两道，概括）
            for fx in [0.16, 0.52] {
                var door = Path()
                door.move(to: CGPoint(x: w * fx, y: winY))
                door.addLine(to: CGPoint(x: w * fx, y: bodyBottom - h * 0.04))
                ctx.stroke(door, with: .color(Color.primary.opacity(0.28)), lineWidth: 0.8)
            }

            // 转向架（两个深色块 + 轮点）
            for fx in [0.18, 0.68] {
                let bogie = CGRect(x: w * fx, y: bodyBottom + h * 0.02,
                                   width: w * 0.16, height: h * 0.09)
                ctx.fill(Path(roundedRect: bogie, cornerRadius: 2),
                         with: .color(Color.primary.opacity(0.55)))
            }
            // 轨道线
            var rail = Path()
            rail.move(to: CGPoint(x: left, y: h * 0.96))
            rail.addLine(to: CGPoint(x: w * 0.97, y: h * 0.96))
            ctx.stroke(rail, with: .color(Color.primary.opacity(0.30)), lineWidth: 1)
        }
        .frame(width: width, height: width * 0.40)
        .accessibilityLabel("\(family.rawValue) 动车组图标")
        }
    }
}

// MARK: - 自定义动车组图标（用户本地欣赏：自选图片，只存本机，不上传）
// 包内不预置任何第三方插画；用户从相册为每个家族选图，存 App 本地容器
// (Application Support/EMUCustomIcons/)，显示优先本地图、没有则自画矢量，可单删恢复。

final class EMUCustomIconStore: ObservableObject {
    static let shared = EMUCustomIconStore()
    @Published private(set) var version = 0
    private var cache: [String: UIImage] = [:]

    private var dir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory,
                                            in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let d = base.appendingPathComponent("EMUCustomIcons", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    private func fileURL(_ family: EMUFamily) -> URL {
        dir.appendingPathComponent(family.rawValue + ".img")
    }

    func hasCustom(_ family: EMUFamily) -> Bool {
        FileManager.default.fileExists(atPath: fileURL(family).path)
    }

    func image(for family: EMUFamily) -> UIImage? {
        if let cached = cache[family.rawValue] { return cached }
        guard let data = try? Data(contentsOf: fileURL(family)),
              let img = UIImage(data: data) else { return nil }
        cache[family.rawValue] = img
        return img
    }

    func save(_ data: Data, for family: EMUFamily) {
        try? data.write(to: fileURL(family), options: .atomic)
        cache.removeValue(forKey: family.rawValue)
        version += 1
    }

    func remove(_ family: EMUFamily) {
        try? FileManager.default.removeItem(at: fileURL(family))
        cache.removeValue(forKey: family.rawValue)
        version += 1
    }
}

/// 「自定义动车组图标」设置页：逐家族选图/删除，本地保存
struct CustomEMUIconsView: View {
    @ObservedObject private var store = EMUCustomIconStore.shared
    @State private var pickingFamily: EMUFamily? = nil
    @State private var pickerItem: PhotosPickerItem? = nil
    @State private var showPicker = false

    var body: some View {
        List {
            Section {
                Text("为每个车型家族从相册选一张自己的图片，只存这台设备本地、不上传；没有自选图时显示自画矢量图标，删除即可恢复。")
                    .font(.caption).foregroundColor(.secondary)
            }
            .listRowBackground(Color.clear.ttGlassCard(cornerRadius: 12))
            Section("车型家族") {
                ForEach(EMUFamily.allCases, id: \.rawValue) { family in
                    HStack(spacing: 12) {
                        EMUIconView(model: family == .generic ? "" : family.rawValue, width: 56)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(family.rawValue).bold()
                            Text(store.hasCustom(family) ? "已用自选图（本地）" : "自画矢量图标")
                                .font(.caption).foregroundColor(.secondary)
                        }
                        Spacer()
                        Button(store.hasCustom(family) ? "换图" : "选图") {
                            pickingFamily = family
                            showPicker = true
                        }
                        .ttGlassButton()
                        if store.hasCustom(family) {
                            Button("删除", role: .destructive) {
                                store.remove(family)
                            }
                            .ttGlassButton()
                        }
                    }
                    .listRowBackground(Color.clear.ttGlassCard(cornerRadius: 12))
                }
            }
        }
        .scrollContentBackground(.hidden)
        .navigationTitle("自定义动车组图标")
        .navigationBarTitleDisplayMode(.inline)
        .photosPicker(isPresented: $showPicker, selection: $pickerItem,
                      matching: .images)
        .onChange(of: pickerItem) { item in
            guard let item = item, let family = pickingFamily else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    await MainActor.run { store.save(data, for: family) }
                }
                await MainActor.run { pickerItem = nil }
            }
        }
    }
}
