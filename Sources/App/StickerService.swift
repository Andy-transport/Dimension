//
//  StickerService.swift
//  Vitrea
//
//  卡面素材（贴纸）全部走在线加载，来自 cardart.cc/maker。
//  站点素材现为 SVG，iOS 不认矢量数据，故下载后就地栅格化并缓存（内存 + 磁盘）。
//

import UIKit
import SwiftUI

final class StickerService {
    static let shared = StickerService()

    /// 素材在线地址（可通过 UserDefaults 覆盖，方便换源）
    private var baseURL: String {
        UserDefaults.standard.string(forKey: "stickerBaseURL")
            ?? "https://cardart.cc/maker/"
    }

    /// 栅格化结果缓存（SVG 解析有成本，避免每次滚动重复解码）
    /// 原版与白色版各占一条，故上限翻倍。
    private let rasterCache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 600
        return c
    }()

    /// 缓存 key：白色版与原版分开，避免串图。
    static func cacheKey(file: String, white: Bool) -> String {
        white ? file + "#white" : file
    }

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        // 与清理服务共用同一实例：CleanerService 需要拿到它才能清空响应与磁盘
        cfg.urlCache = AppHTTPCache.stickers
        cfg.requestCachePolicy = .returnCacheDataElseLoad
        cfg.timeoutIntervalForRequest = 25
        cfg.httpMaximumConnectionsPerHost = 8
        return URLSession(configuration: cfg)
    }()

    private init() {}

    /// 贴纸的远程 URL
    func stickerURL(for file: String) -> URL? {
        let trimmed = file.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        let base = baseURL.hasSuffix("/") ? baseURL : baseURL + "/"
        return URL(string: base + trimmed)
    }

    /// 加载贴纸图：在线取回 → SVG 就地栅格化 → 缓存。失败返回 nil。
    /// white 为 true 时返回白色版：图标本身变纯白、背景透明（放到深色卡面上用），
    /// 与原版分开缓存，互不影响。
    func loadSticker(_ file: String, white: Bool = false, targetWidth: CGFloat = 512) async -> UIImage? {
        let key = Self.cacheKey(file: file, white: white)
        if let cached = rasterCache.object(forKey: key as NSString) { return cached }
        if white {
            guard let original = await loadSticker(file, targetWidth: targetWidth) else { return nil }
            let tinted = Self.whiteTinted(original)
            rasterCache.setObject(tinted, forKey: key as NSString)
            return tinted
        }
        guard let url = stickerURL(for: file) else { return nil }

        do {
            let (data, _) = try await session.data(from: url)
            let image: UIImage?
            if file.lowercased().hasSuffix(".svg") {
                image = SVGRenderer.image(from: data, targetWidth: targetWidth)
            } else {
                image = UIImage(data: data)
            }
            if let image {
                rasterCache.setObject(image, forKey: file as NSString)
            }
            return image
        } catch {
            return nil
        }
    }

    /// 生成白色版：图标本身变纯白、背景透明。
    ///
    /// 不能简单按 alpha 染白——很多素材是白底不透明图（SVG 里带白色背景矩形），
    /// 按 alpha 染会得到一整块白色矩形。逐像素推导图标的 alpha：
    /// - 白底/彩底徽章：先定背景色（边框主导色；边框透明但图内有大片白色+彩色
    ///   图标时背景为白），像素与背景色的距离决定不透明度——背景变透明，
    ///   非背景的图标部分变纯白，浅灰文字经曲线增强后仍看得见，
    ///   近白像素直接归零不留灰雾，抗锯齿边缘保留半透明过渡。
    /// - 透明底素材（图标本身白色/浅色或彩色）：保留原 alpha 形状染白，
    ///   透明区不填色，白色图标在深色底衬上可见。
    /// - 彩色图标：只取形状，白色剪影，不留彩色、不成块。
    static func whiteTinted(_ image: UIImage) -> UIImage {
        guard let cg = image.cgImage, cg.width > 0, cg.height > 0 else {
            return alphaTintedWhite(image)
        }
        let w = cg.width, h = cg.height
        let space = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
            | CGBitmapInfo.byteOrder32Big.rawValue
        // 缓冲区由 context 自己持有，makeImage 的快照不依赖外部数组存活
        guard let ctx = CGContext(data: nil, width: w, height: h,
                                  bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: space, bitmapInfo: bitmapInfo),
              let raw = ctx.data else {
            return alphaTintedWhite(image)
        }
        let pixels = raw.assumingMemoryBound(to: UInt8.self)
        // 不要翻转 CTM：CGContext 画 CGImage 时 Quartz 已处理行序，
        // bitmap 内存首行即图顶行，makeImage 按此解释；额外 translate+scale(-1)
        // 会把图上下镜像（1.1.2 白色素材全倒置的根因）。
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))

        // 第一遍统计：不透明像素里白色/非白各占多少，边框是什么样
        var opaque = 0, whiteish = 0, ink = 0
        var borderTotal = 0, borderTransparent = 0, borderOpaque = 0
        var borderColors: [Int: (count: Int, r: Double, g: Double, b: Double)] = [:]
        for y in 0..<h {
            for x in 0..<w {
                let i = (y * w + x) * 4
                let a = Double(pixels[i + 3]) / 255
                let isBorder = x == 0 || y == 0 || x == w - 1 || y == h - 1
                if isBorder { borderTotal += 1 }
                if a < 0.05 {
                    if isBorder { borderTransparent += 1 }
                    continue
                }
                // 去预乘，拿到真实颜色
                let r = min(1, Double(pixels[i]) / 255 / a)
                let g = min(1, Double(pixels[i + 1]) / 255 / a)
                let b = min(1, Double(pixels[i + 2]) / 255 / a)
                if a > 0.5 {
                    opaque += 1
                    let darkness = 1 - min(r, g, b)
                    if darkness < 0.08 { whiteish += 1 }
                    if darkness > 0.08 { ink += 1 }
                }
                if isBorder {
                    borderOpaque += 1
                    // 量化后找边框主导色（背景通常铺满四边）
                    let key = (Int(r * 15) << 8) | (Int(g * 15) << 4) | Int(b * 15)
                    var entry = borderColors[key] ?? (0, 0, 0, 0)
                    entry.count += 1; entry.r += r; entry.g += g; entry.b += b
                    borderColors[key] = entry
                }
            }
        }
        guard opaque > 0 else { return image }

        // 决定背景色；nil 表示透明底、只按 alpha 形状染白
        var background: (r: Double, g: Double, b: Double)?
        let borderMostlyTransparent = borderTotal > 0
            && Double(borderTransparent) / Double(borderTotal) > 0.6
        if borderMostlyTransparent {
            // 边框透明但图内既有大片白色又有彩色图标：白色是背景矩形，不是图标
            if Double(whiteish) / Double(opaque) > 0.05
                && Double(ink) / Double(opaque) > 0.05 {
                background = (1, 1, 1)
            }
        } else if let dominant = borderColors.values.max(by: { $0.count < $1.count }),
                  // 边框没有明显主导色（logo 贴边）时不猜背景，避免把图标当背景抹掉；
                  // 此时图内大片白色+彩色图标仍按白底处理
                  Double(dominant.count) / Double(max(1, borderOpaque)) > 0.5
                    || (Double(whiteish) / Double(opaque) > 0.05
                        && Double(ink) / Double(opaque) > 0.05) {
            let dominantIsBackground =
                Double(dominant.count) / Double(max(1, borderOpaque)) > 0.5
            let bg = dominantIsBackground
                ? (r: dominant.r / Double(dominant.count),
                   g: dominant.g / Double(dominant.count),
                   b: dominant.b / Double(dominant.count))
                : (r: 1.0, g: 1.0, b: 1.0)
            // 整图几乎全是白色（白色图标铺满）：按形状染白，别把图标当背景抹掉
            let allWhiteLogo = 1 - min(bg.r, bg.g, bg.b) < 0.08
                && Double(ink) / Double(opaque) < 0.01
            if !allWhiteLogo { background = bg }
        }

        // 第二遍：写白色像素，alpha 由形状/距背景距离决定
        for idx in stride(from: 0, to: w * h * 4, by: 4) {
            let a = Double(pixels[idx + 3]) / 255
            var outAlpha = a
            if let bg = background, a >= 0.05 {
                let r = min(1, Double(pixels[idx]) / 255 / a)
                let g = min(1, Double(pixels[idx + 1]) / 255 / a)
                let b = min(1, Double(pixels[idx + 2]) / 255 / a)
                let dist = max(abs(r - bg.r), abs(g - bg.g), abs(b - bg.b))
                // 近背景（dist<0.06）归零去灰雾；dist>=0.25 全不透明；
                // 中间用幂曲线抬升，浅灰/浅色部分也看得见
                let t = min(1, max(0, (dist - 0.06) / 0.19))
                outAlpha = a * pow(t, 0.7)
            }
            let v = UInt8((outAlpha * 255).rounded())
            pixels[idx] = v; pixels[idx + 1] = v; pixels[idx + 2] = v
            pixels[idx + 3] = v
        }

        guard let out = ctx.makeImage() else { return alphaTintedWhite(image) }
        return UIImage(cgImage: out, scale: image.scale, orientation: .up)
    }

    /// 兜底：按原图 alpha 染白（拿不到像素数据时用）。
    private static func alphaTintedWhite(_ image: UIImage) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { ctx in
            let rect = CGRect(origin: .zero, size: image.size)
            image.draw(in: rect)
            ctx.cgContext.setBlendMode(.sourceIn)
            UIColor.white.setFill()
            ctx.fill(rect)
        }
    }

    /// 加载贴纸清单与材质清单（嵌入在 App 内，仅几百 KB）
    static func loadManifest<T: Decodable>(_ name: String, as type: T.Type) -> T? {
        guard let path = Bundle.main.path(forResource: name, ofType: "json", inDirectory: "Manifests"),
              let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}

// MARK: - 贴纸图片视图（在线加载 + 占位）

struct RemoteStickerImage: View {
    let file: String
    var size: CGFloat = 58
    /// 白色化渲染：生成版与清单已有白色版都传 true——清单白色版 SVG
    /// 直接渲染是黑色形状，须渲染后按形状 alpha 染成纯白。
    var white: Bool = false
    /// 格子深色底衬：白色图标（生成版或清单已有白色版）才看得见；默认跟随 white。
    var darkTile: Bool? = nil

    private var useDarkTile: Bool { darkTile ?? white }

    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
            } else if failed {
                Image(systemName: "photo")
                    .font(.caption)
                    .foregroundColor(useDarkTile ? .white.opacity(0.5) : .secondary.opacity(0.35))
            } else {
                ProgressView().controlSize(.small)
            }
        }
        // 图标内留边、等比缩放不拉伸，宽幅 logo 不贴格边
        .padding(4)
        .frame(width: size, height: size)
        // 染色玻璃格：白色图标深色染色衬托，原版蓝色微染浅格
        .facetGlassSurface(cornerRadius: 10, interactive: true,
                           tint: useDarkTile ? Color.black.opacity(0.55)
                                             : Color.accentColor.opacity(0.06))
        .task(id: StickerService.cacheKey(file: file, white: white)) {
            if let cached = StickerService.shared.cached(file, white: white) { image = cached; return }
            image = nil
            failed = false
            if let img = await StickerService.shared.loadSticker(file, white: white) {
                image = img
            } else {
                failed = true
            }
        }
    }
}

extension StickerService {
    /// 已栅格化的贴纸（用于视图重建时秒显）；白色版查自己的 key。
    func cached(_ file: String, white: Bool = false) -> UIImage? {
        rasterCache.object(forKey: Self.cacheKey(file: file, white: white) as NSString)
    }

    /// 释放栅格化内存缓存（清理页调用；磁盘缓存由 CleanerService 处理）
    func purgeMemory() {
        rasterCache.removeAllObjects()
    }
}
