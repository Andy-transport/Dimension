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
    /// white 为 true 时返回白色版：原图按 alpha 染成纯白（放到深色卡面上用），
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

    /// 把图片按自身 alpha 染成纯白：形状与半透明边缘保留，颜色全换白色。
    /// 原图若是不透明矩形，结果就是一整块白色——素材本身无透明通道时无可避免。
    static func whiteTinted(_ image: UIImage) -> UIImage {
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
    /// 白色版：图标染白，底衬深色才看得见；原版保持原来的浅底。
    var white: Bool = false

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
                    .foregroundColor(white ? .white.opacity(0.5) : .secondary.opacity(0.35))
            } else {
                ProgressView().controlSize(.small)
            }
        }
        // 图标内留边、等比缩放不拉伸，宽幅 logo 不贴格边
        .padding(4)
        .frame(width: size, height: size)
        // 染色玻璃格：白色版深色染色衬托白色图标，原版蓝色微染浅格
        .facetGlassSurface(cornerRadius: 10, interactive: true,
                           tint: white ? Color.black.opacity(0.55)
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
