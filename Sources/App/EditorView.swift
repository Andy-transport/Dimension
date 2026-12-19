//
//  EditorView.swift
//  Vitrea
//
//  原生卡面编辑器（Vitrea，MIT）：
//  画布 1536×969 → 相册背景（Facet 白框裁剪）→ 在线素材 + 文字图层 →
//  所见即所得导出 → Facet 钱包卡列表更换卡面。
//

import SwiftUI
import PhotosUI
import UIKit

// MARK: - 清单模型

struct StickerItem: Codable {
    let category: String
    let name: String
    let file: String
    /// 素材清单里记录的高宽比（h/w），在线图未到之前就能按真实比例摆放
    let aspect: Double?
    /// 生成白色版（本地生成，不在清单里）：只给清单里没有白色版的 logo 补一个，
    /// 图标本身变白、背景透明，放到深色卡面上用；已有白色版的不重复生成。
    var isWhiteVariant: Bool = false

    /// 清单里已有的白色版（name 含「白色」或 file 含 -white）。
    var isManifestWhite: Bool {
        name.contains("白色") || file.contains("-white.")
    }

    /// 是否要走白色化渲染：生成版 + 清单已有白色版。
    /// 清单白色版 SVG 直接渲染出来是黑色形状（真机实测），必须渲染后
    /// 按形状 alpha 染成纯白，否则深色格/深色卡面上是黑图。
    var needsWhiteRendering: Bool { isWhiteVariant || isManifestWhite }

    enum CodingKeys: String, CodingKey { case category, name, file, aspect }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        category = try c.decode(String.self, forKey: .category)
        name = try c.decode(String.self, forKey: .name)
        file = try c.decode(String.self, forKey: .file)
        aspect = try c.decodeIfPresent(Double.self, forKey: .aspect)
        isWhiteVariant = false
    }

    init(category: String, name: String, file: String, aspect: Double?, isWhiteVariant: Bool = false) {
        self.category = category
        self.name = name
        self.file = file
        self.aspect = aspect
        self.isWhiteVariant = isWhiteVariant
    }

    /// 面板/无障碍显示名；白色版带后缀，筛选搜原名或「白色」都能找到。
    var displayName: String {
        isWhiteVariant ? name + " 白色版" : name
    }

    /// 列表身份：名称 + 缓存 key，避免 ForEach id 冲突。
    var listID: String { name + "|" + cacheKey }

    /// 缓存 key：白色化渲染（生成版/清单白色版）带 #white 后缀，
    /// 与同 file 的原图、黑色版分开，互不串图。
    var cacheKey: String {
        StickerService.cacheKey(file: file, white: needsWhiteRendering)
    }

    var whiteVariant: StickerItem {
        StickerItem(category: category, name: name, file: file,
                    aspect: aspect, isWhiteVariant: true)
    }

    /// 同一 logo 的归组 key：file 去掉变体后缀（-color/-white/-black/-gold/
    /// -silver/-color-on-dark），再去掉版本/工艺尾巴（-v2、-chrome、-metal、
    /// -keyline、-sticker、-navy 等只是同一形状换了颜色或质感，白色版已有
    /// 时不该再生成一个一模一样的白色剪影）。
    var logoKey: String {
        var stem = (file as NSString).deletingPathExtension
        for suffix in ["-color-on-dark", "-color", "-white", "-black", "-gold", "-silver"] {
            if stem.hasSuffix(suffix) {
                stem = String(stem.dropLast(suffix.count))
                break
            }
        }
        let finish: Set<String> = ["chrome", "metal", "keyline", "sticker", "navy"]
        while true {
            let parts = stem.split(separator: "-").map(String.init)
            guard let last = parts.last, parts.count > 1 else { break }
            let isVersion = last.hasPrefix("v") && last.dropFirst().allSatisfy(\.isNumber)
            let isFinishNumber = last.allSatisfy(\.isNumber) && finish.contains(parts[parts.count - 2])
            guard finish.contains(last) || isVersion || isFinishNumber else { break }
            stem = parts.dropLast().joined(separator: "-")
        }
        return stem
    }

    /// 名称归组 key：去掉纯颜色变体括号（白色/黑色/深色底/金色/银色），
    /// 保留形状描述（标志/校徽/带文字等）。file 命名对不上时靠它兜底，
    /// 避免同一个 logo 已有白色版还重复生成。
    var nameKey: String {
        var result = name
        for variant in ["（白色）", "（黑色）", "（深色底）", "（金色）", "（银色）"] {
            result = result.replacingOccurrences(of: variant, with: "")
        }
        return result
    }

    /// 清单展开：原有素材全部保留、顺序不变；只给没有白色版的 logo
    /// 在它那组素材后面补一个生成白色版。已有白色版的 logo（包括它的
    /// 彩色/黑色/金银/工艺版本）一律不生成，避免重复。
    static func expandedWithGeneratedWhite(_ list: [StickerItem]) -> [StickerItem] {
        let whiteLogoKeys = Set(list.filter(\.isManifestWhite).map(\.logoKey))
        let whiteNameKeys = Set(list.filter(\.isManifestWhite).map(\.nameKey))

        var groups: [String: [StickerItem]] = [:]
        var lastIndexOfGroup: [String: Int] = [:]
        for (index, item) in list.enumerated() {
            groups[item.logoKey, default: []].append(item)
            lastIndexOfGroup[item.logoKey] = index
        }

        var expanded: [StickerItem] = []
        expanded.reserveCapacity(list.count + 16)
        for (index, item) in list.enumerated() {
            expanded.append(item)
            guard lastIndexOfGroup[item.logoKey] == index,
                  let group = groups[item.logoKey],
                  !group.contains(where: \.isManifestWhite),
                  !whiteLogoKeys.contains(item.logoKey),
                  !group.contains(where: { whiteNameKeys.contains($0.nameKey) })
            else { continue }
            // 用彩色版作生成源（深色底版是给深底调的，不作源）
            let source = group.first(where: { $0.file.hasSuffix("-color.svg") }) ?? group[0]
            expanded.append(source.whiteVariant)
        }
        return expanded
    }
}

enum BgKind: Equatable {
    case empty
    case photo
}

enum ElementKind: Equatable {
    /// white 为 true 时画布与导出都用生成白色版（图标变白、背景透明），编辑行为与原版一致。
    case sticker(file: String, aspect: CGFloat, white: Bool)
    case text(content: String)
}

struct CanvasElement: Identifiable {
    let id = UUID()
    var kind: ElementKind
    var center: CGPoint = CGPoint(x: 0.5, y: 0.5)  // 画布单位坐标
    var baseWidth: CGFloat = 0.30                    // 相对画布宽度
    var scale: CGFloat = 1
    var rotation: Double = 0
    var fontSize: CGFloat = 0.055                    // 相对画布高度
    var color: String = "#FFFFFF"
    var weight: Int = 2                              // 0...3
}

// MARK: - 编辑器主视图

struct EditorView: View {
    @EnvironmentObject var model: AppModel

    enum ToolPanel { case background, sticker, text }

    @State private var panel: ToolPanel = .background
    @State private var bgImage: UIImage?
    @State private var elements: [CanvasElement] = []
    @State private var selectedID: UUID?

    @State private var stickers: [StickerItem] = []
    /// 清单展开后的列表：原有 4405 条全保留，只给没有白色版的 logo 补生成版
    /// （预计算避免每次渲染/拖抽屉重算）
    @State private var expandedStickers: [StickerItem] = []
    @State private var stickerCategory = "network"
    @State private var stickerFilter = ""
    @State private var stickerCache: [String: UIImage] = [:]

    @State private var photoItem: PhotosPickerItem?

    // 裁切流程：选完照片弹 Facet 式「裁剪与预览」白框 sheet，确认后才成为背景
    @State private var cropPayload: CropPayload?
    // 写入流程：导出 PNG 后弹 Facet 钱包卡列表
    @State private var pendingPNG: Data?
    @State private var showWallet = false

    struct CropPayload: Identifiable {
        let id = UUID()
        let image: UIImage
    }

    @State private var textContent = "CARD"
    @State private var textColor = "#FFFFFF"
    @State private var textSize = 0.055
    @State private var textWeight = 2

    // 底部抽屉档位：收起可正常操作，上滑展开看更多素材，下滑收回。
    @State private var drawerExpanded = false
    @State private var drawerDragOffset: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 10) {
                topBar
                canvasArea
                inspector
                toolDrawer(availableHeight: geo.size.height)
            }
            .padding(.horizontal, 14)
            .padding(.top, 6)
            // 始终为底部安全区（Home 指示条 / Tab 栏）留出余量，避免工具面板文字与之重合
            .padding(.bottom, 20 + geo.safeAreaInsets.bottom)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .onChange(of: photoItem) { item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let img = ImageEngine.safeImageFromData(data, maxDimension: 2560) {
                        // 弹 Facet 白框裁剪 sheet，确认后才成为背景
                        cropPayload = CropPayload(image: img)
                    }
                    photoItem = nil
                }
            }
            .task { loadManifests() }
        }
        .background(
            LinearGradient(
                colors: [Color(uiColor: EyeCareTheme.dynamicBackground), Color(uiColor: EyeCareTheme.dynamicCard)],
                startPoint: .top, endPoint: .bottom
            ).ignoresSafeArea()
        )
        // Facet 白框裁剪：白框即 1536×969 裁剪范围，确认后回编辑器作背景
        .sheet(item: $cropPayload) { payload in
            SkinPreviewSheet(card: nil, image: payload.image, confirmTitle: "确认") { png in
                if let img = UIImage(data: png) {
                    bgImage = img
                }
            }
        }
        .navigationTitle("制作卡面")
        .eyeCareList()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        // Facet 钱包更换：选卡写入（自动备份），详情可还原
        .sheet(isPresented: $showWallet) {
            NavigationStack {
                WalletCardTool(pendingPNG: pendingPNG)
            }
        }
    }

    // MARK: 顶栏

    private var topBar: some View {
        HStack(spacing: 10) {
            Spacer()
            GlassButton(title: "写入", systemImage: "bolt.fill", style: .primary, enabled: bgImage != nil) {
                exportAndWrite()
            }
        }
    }

    // MARK: 画布（与卡面实际尺寸 1536×969 完全一致的框）

    private var canvasArea: some View {
        GeometryReader { g in
            // 关键：按可用空间把画布缩放到「能放下的最大卡面尺寸」再渲染，
            // 不能再用固定的 1536×969（那会把整页撑爆、把工具面板挤出屏幕）。
            let size = cardFitSize(in: g.size)
            ZStack {
                CanvasArt(width: size.width, height: size.height,
                          bgImage: bgImage,
                          stickerCache: stickerCache,
                          elements: elements, selectedID: selectedID,
                          onSelect: { selectedID = $0 },
                          onMove: { id, point in update(id) { $0.center = point } },
                          onPinch: { id, scale in
                              update(id) { $0.scale = max(0.3, min(5, $0.scale * scale)) }
                          })
                .frame(width: size.width, height: size.height)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.12), radius: 16, y: 8)

                if bgImage == nil {
                    VStack(spacing: 6) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.title2)
                        Text("先在下方「背景」里从相册选一张图片")
                            .font(.caption)
                    }
                    .foregroundColor(.secondary)
                }
            }
            .frame(width: size.width, height: size.height)
            .frame(width: g.size.width, height: g.size.height)   // 在可用区内居中
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// 在给定区域内，求 1536:969 卡面能放下的最大尺寸（等比缩放）
    private func cardFitSize(in available: CGSize) -> CGSize {
        let ratio = 1536.0 / 969.0
        guard available.width > 1, available.height > 1 else {
            return CGSize(width: 320, height: 320 / ratio)
        }
        let byWidth = CGSize(width: available.width, height: available.width / ratio)
        if byWidth.height <= available.height { return byWidth }
        return CGSize(width: available.height * ratio, height: available.height)
    }

    private func update(_ id: UUID, _ work: (inout CanvasElement) -> Void) {
        guard let idx = elements.firstIndex(where: { $0.id == id }) else { return }
        work(&elements[idx])
    }

    private func removeBackground() {
        bgImage = nil
    }

    /// 重新进入白框裁切（基于当前已裁好的背景再调整）
    private func reCrop() {
        guard let bgImage else { return }
        cropPayload = CropPayload(image: bgImage)
    }

    // MARK: 选中元素检查器

    @ViewBuilder
    private var inspector: some View {
        if let id = selectedID, let idx = elements.firstIndex(where: { $0.id == id }) {
            GlassContainer(tier: .regular, cornerRadius: 18) {
                VStack(spacing: 8) {
                    HStack {
                        Label("已选中", systemImage: "hand.point.up.left.fill")
                            .font(.caption.weight(.semibold))
                        Spacer()
                        Button {
                            elements.remove(at: idx)
                            selectedID = nil
                        } label: {
                            Label("删除", systemImage: "trash.fill")
                                .font(.caption).foregroundColor(.orange)
                        }
                    }
                    .foregroundColor(.primary)

                    HStack {
                        Text("大小").font(.caption2)
                        Slider(value: Binding(
                            get: { elements.indices.contains(idx) ? elements[idx].scale : 1 },
                            set: { elements[idx].scale = $0 }
                        ), in: 0.3...3)
                        Text("旋转").font(.caption2)
                        Slider(value: Binding(
                            get: { elements.indices.contains(idx) ? elements[idx].rotation : 0 },
                            set: { elements[idx].rotation = $0 }
                        ), in: -90...90)
                    }
                    .foregroundColor(.primary)

                    if case .text = elements[idx].kind {
                        TextField("文字内容", text: Binding(
                            get: {
                                if case .text(let c) = elements[idx].kind { return c }
                                return ""
                            },
                            set: { nv in elements[idx].kind = .text(content: nv) }
                        ))
                        .font(.caption)
                        .textFieldStyle(.plain)
                        .foregroundColor(.primary)
                        .padding(8)
                        .facetGlassSurface(cornerRadius: 10, interactive: false,
                                           tint: Color.accentColor.opacity(0.06))

                        HStack {
                            Text("字号").font(.caption2)
                            Slider(value: Binding(
                                get: { elements.indices.contains(idx) ? elements[idx].fontSize : 0.055 },
                                set: { elements[idx].fontSize = $0 }
                            ), in: 0.02...0.2)
                            colorDot(elements[idx].color)
                        }
                        .foregroundColor(.primary)
                    }
                }
                .padding(12)
            }
        }
    }

    // MARK: 底部抽屉（制作过程，可上滑展开）

    /// 抽屉总高 = 把手头 30 + 切换胶囊 34 + 间距 16 + 内容 + 上下内边距 20。
    /// 展开总高封顶屏高 66%，画布始终可见（靠 cardFitSize 收缩，不被盖住）。
    private func drawerHeight(availableHeight: CGFloat) -> CGFloat {
        let collapsed: CGFloat = (panel == .sticker ? 252 : 178) + 100
        let expanded = min((panel == .sticker ? 452 : 278) + 100,
                           availableHeight * 0.66)
        let base = drawerExpanded ? expanded : collapsed
        // 拖动中跟手，夹在两档之间
        return min(max(base - drawerDragOffset, collapsed), expanded)
    }

    private func toolDrawer(availableHeight: CGFloat) -> some View {
        FacetGlassContainer(spacing: 8) {
            VStack(spacing: 8) {
                drawerHandle
                HStack(spacing: 8) {
                    panelButton(.background, "背景", "photo.on.rectangle")
                    panelButton(.sticker, "素材", "lanyardcard.fill")
                    panelButton(.text, "格式·文字", "textformat")
                    Spacer(minLength: 0)
                }
                Group {
                    switch panel {
                    case .background: backgroundPanel
                    case .sticker:    stickerPanel
                    case .text:       textPanel
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 12)
            .frame(height: drawerHeight(availableHeight: availableHeight))
            // 抽屉卡片本体：蓝色微染的单层原生液态玻璃
            .facetGlassSurface(cornerRadius: 28,
                               tint: Color.accentColor.opacity(0.08))
        }
        .animation(.spring(response: 0.38, dampingFraction: 0.86), value: drawerExpanded)
        .animation(.easeInOut(duration: 0.25), value: panel)
    }

    /// 把手区：只有这里响应抽屉拖动，网格滚动与分类横滑在内容区互不打架。
    private var drawerHandle: some View {
        VStack(spacing: 4) {
            Capsule()
                .fill(Color.secondary.opacity(0.45))
                .frame(width: 36, height: 5)
            HStack(spacing: 6) {
                Image(systemName: "slider.horizontal.3")
                Text("制作过程")
                    .font(.caption2.weight(.semibold))
                Spacer()
                Image(systemName: drawerExpanded ? "chevron.down" : "chevron.up")
                    .font(.caption2.weight(.semibold))
            }
            .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
                drawerExpanded.toggle()
            }
        }
        .gesture(
            DragGesture(minimumDistance: 8)
                .onChanged { value in
                    drawerDragOffset = min(max(value.translation.height, -260), 260)
                }
                .onEnded { value in
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
                        if value.translation.height < -60 {
                            drawerExpanded = true
                        } else if value.translation.height > 60 {
                            drawerExpanded = false
                        }
                        drawerDragOffset = 0
                    }
                }
        )
        .accessibilityLabel(drawerExpanded ? "收起制作面板" : "展开制作面板")
    }

    private func panelButton(_ p: ToolPanel, _ title: String, _ icon: String) -> some View {
        let selected = panel == p
        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { panel = p }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                Text(title).font(.caption.weight(.semibold))
            }
            .foregroundColor(.primary)
            .padding(.horizontal, 12).padding(.vertical, 8)
            // 染色玻璃胶囊：选中蓝色染色，未选中轻微中性微染
            .facetGlassCapsule(tint: selected
                               ? Color.accentColor.opacity(0.45)
                               : Color.accentColor.opacity(0.06))
        }
        .buttonStyle(.plain)
    }

    // MARK: 背景面板（只保留从相册选择背景）

    private var backgroundPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            PhotosPicker(selection: $photoItem, matching: .images) {
                Label("从相册选择背景", systemImage: "photo.on.rectangle")
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .facetGlassSurface(cornerRadius: 14, interactive: true,
                                       tint: Color.accentColor.opacity(0.65))
            }
            .buttonStyle(.plain)

            HStack(spacing: 10) {
                if let bgImage {
                    Image(uiImage: bgImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 84, height: 53)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    Text("已选好背景，可继续添加素材与文字")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Spacer()
                    Button { reCrop() } label: {
                        Label("重新裁切", systemImage: "crop.rotate")
                            .font(.caption2).foregroundColor(.accentColor)
                    }
                    Button { removeBackground() } label: {
                        Label("移除", systemImage: "xmark")
                            .font(.caption2).foregroundColor(.orange)
                    }
                } else {
                    Text("卡面尺寸 1536 × 969，建议选横向图片，在白框里拖动缩放裁切填满。")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    // MARK: 素材面板

    private var stickerPanel: some View {
        VStack(spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(categoryList, id: \.self) { cat in
                        Button { stickerCategory = cat } label: {
                            Text(categoryName(cat))
                                .font(.caption2.weight(.medium))
                                .foregroundColor(.primary)
                                .padding(.horizontal, 10).padding(.vertical, 5)
                                .facetGlassCapsule(tint: stickerCategory == cat
                                                   ? Color.accentColor.opacity(0.45)
                                                   : Color.accentColor.opacity(0.06))
                        }
                        .buttonStyle(.plain)
                    }
                }
                // 尾部留边：最后一个 chip 能完整滚出右缘淡出区，不像被切掉
                .padding(.trailing, 18)
            }
            .dimensionScrollBounceHorizontal()
            // 右缘渐隐提示还能横向滚动（选中态仍是原来的浅蓝胶囊）
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0),
                        .init(color: .black, location: 0.93),
                        .init(color: .clear, location: 1),
                    ],
                    startPoint: .leading, endPoint: .trailing)
            )

            TextField("筛选素材", text: $stickerFilter)
                .font(.caption)
                .textFieldStyle(.plain)
                .foregroundColor(.primary)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .facetGlassCapsule(interactive: false,
                                   tint: Color.accentColor.opacity(0.06))

            let items = filteredStickers
            if items.isEmpty {
                VStack(spacing: 6) {
                    if stickers.isEmpty {
                        ProgressView()
                        Text("素材清单加载中…").font(.caption2).foregroundColor(.secondary)
                    } else if stickerFilter.trimmingCharacters(in: .whitespaces).isEmpty {
                        Text("这个分类暂时没有素材").font(.caption2).foregroundColor(.secondary)
                    } else {
                        Text("没有找到匹配的素材").font(.caption2).foregroundColor(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                // 密度：46pt 格 + 6 间距，素材页 252 高下约露三整行；
                // 白色图标（清单已有白色版+生成版）深底衬托，其余浅底，一眼可辨。
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 46), spacing: 6)], spacing: 6) {
                        ForEach(items, id: \.listID) { item in
                            Button { addSticker(item) } label: {
                                RemoteStickerImage(file: item.file, size: 46,
                                                   white: item.needsWhiteRendering,
                                                   darkTile: item.needsWhiteRendering)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(item.displayName)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .dimensionScrollBounce()
            }
        }
    }

    private var categoryList: [String] {
        // 只显示清单里真有素材的分类（当前清单没有 car/车标，避免点进去一直转圈）；
        // 以后清单新增分类会自动出现，顺序保持原来的排法。
        let preferred = ["network", "bank", "transit", "tier", "airline", "car", "school", "other"]
        guard !stickers.isEmpty else { return preferred }
        let present = Set(stickers.map(\.category))
        return preferred.filter { present.contains($0) }
            + present.subtracting(preferred).sorted()
    }

    private func categoryName(_ c: String) -> String {
        ["network": "卡组织", "bank": "银行", "transit": "交通卡", "tier": "卡等级",
         "airline": "航司", "car": "车标", "school": "学校", "other": "其他"][c] ?? c
    }

    private var filteredStickers: [StickerItem] {
        // 原有素材全部保留；生成白色版只补没有白色版的 logo，不改清单。
        let expanded = expandedStickers.filter { $0.category == stickerCategory }
        var f = stickerFilter.trimmingCharacters(in: .whitespaces)
        guard !f.isEmpty else { return expanded }
        // 搜索同义词：清单里叫「北京一卡通」，搜全称也能命中那组（含白色版），
        // 列表里不放重复的别名格子。
        for (alias, canonical) in [("北京市政交通一卡通", "北京一卡通"),
                                   ("北京市政一卡通", "北京一卡通"),
                                   ("市政交通一卡通", "北京一卡通")] {
            f = f.replacingOccurrences(of: alias, with: canonical)
        }
        // 搜原名原版+白色版都出；搜「白色」只出白色版。
        return expanded.filter { $0.displayName.localizedCaseInsensitiveContains(f) }
    }

    private func addSticker(_ item: StickerItem) {
        let aspect = CGFloat(item.aspect ?? 0.6)
        let element = CanvasElement(
            kind: .sticker(file: item.file, aspect: aspect, white: item.needsWhiteRendering),
            baseWidth: 0.28
        )
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
            elements.append(element)
            selectedID = element.id
        }
        // 在线取回素材后写入缓存（白色版用自己的 key），画布随即显示
        Task {
            if let img = await StickerService.shared.loadSticker(item.file, white: item.needsWhiteRendering) {
                stickerCache[item.cacheKey] = img
                if let idx = elements.firstIndex(where: { $0.id == element.id }) {
                    elements[idx].kind = .sticker(file: item.file,
                                                  aspect: img.size.height / max(img.size.width, 1),
                                                  white: item.needsWhiteRendering)
                }
            }
        }
    }

    // MARK: 文字面板

    private var textPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("输入文字", text: $textContent)
                .font(.subheadline)
                .textFieldStyle(.plain)
                .foregroundColor(.primary)
                .padding(10)
                .facetGlassSurface(cornerRadius: 12, interactive: false,
                                   tint: Color.accentColor.opacity(0.06))

            HStack {
                Text("字号").font(.caption2)
                Slider(value: $textSize, in: 0.02...0.18)
            }
            .foregroundColor(.primary)

            HStack(spacing: 8) {
                ForEach(["#FFFFFF", "#000000", "#FFD166", "#EF476F", "#06D6A0", "#118AB2"], id: \.self) { hex in
                    Circle()
                        .fill(Color(hex: hex))
                        .frame(width: 26, height: 26)
                        .overlay(Circle().stroke(textColor == hex ? Color.accentColor : Color.primary.opacity(0.3), lineWidth: 2))
                        .onTapGesture { textColor = hex }
                }
            }

            Picker("", selection: $textWeight) {
                Text("常规").tag(0)
                Text("中等").tag(1)
                Text("加粗").tag(2)
                Text("特粗").tag(3)
            }
            .pickerStyle(.segmented)

            GlassButton(title: "添加文字", systemImage: "plus", fullWidth: true) {
                let element = CanvasElement(
                    kind: .text(content: textContent),
                    fontSize: textSize, color: textColor, weight: textWeight
                )
                withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                    elements.append(element)
                    selectedID = element.id
                }
            }
        }
    }

    // MARK: 导出

    @MainActor
    private func exportAndWrite() {
        guard let source = bgImage else { return }
        // 先把背景压成不透明底图，避免透明区域在部分机型上被渲染成杂色
        let base = ImageEngine.makeOpaqueFill(source, size: CGSize(width: 1536, height: 969))
        let art = CanvasArt(width: 1536, height: 969,
                            bgImage: base,
                            stickerCache: stickerCache,
                            elements: elements, selectedID: nil,
                            onSelect: { _ in }, onMove: { _, _ in }, onPinch: { _, _ in })
            .frame(width: 1536, height: 969)

        let renderer = ImageRenderer(content: art)
        renderer.scale = 1
        guard let img = renderer.uiImage, let png = img.pngData() else { return }
        // 交给 Facet 钱包更换流程：弹卡列表，选卡写入（自动备份）
        pendingPNG = png
        showWallet = true
    }

    // MARK: 清单加载（仅 JSON 清单嵌入，素材图全部在线加载）

    private func loadManifests() {
        guard stickers.isEmpty else { return }
        if let list = StickerService.loadManifest("stickers", as: [StickerItem].self) {
            stickers = list
            expandedStickers = StickerItem.expandedWithGeneratedWhite(list)
        }
    }
}

// MARK: - 画布渲染（交互 & 导出共用，WYSIWYG）

struct CanvasArt: View {
    let width: CGFloat
    let height: CGFloat
    let bgImage: UIImage?
    let stickerCache: [String: UIImage]
    let elements: [CanvasElement]
    let selectedID: UUID?
    let onSelect: (UUID?) -> Void
    let onMove: (UUID, CGPoint) -> Void
    let onPinch: (UUID, CGFloat) -> Void

    var body: some View {
        ZStack {
            background
            ForEach(elements) { el in
                elementView(el)
            }
        }
        .frame(width: width, height: height)
        .clipped()
        .contentShape(Rectangle())
        .onTapGesture { onSelect(nil) }
    }

    // MARK: 背景（只能是相册图片）

    @ViewBuilder
    private var background: some View {
        if let bgImage {
            Image(uiImage: bgImage)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: width, height: height)
                .clipped()
        } else {
            Color(uiColor: .secondarySystemBackground)
        }
    }

    // MARK: 元素

    private func elementView(_ el: CanvasElement) -> some View {
        let w = width * el.baseWidth * el.scale
        let selected = el.id == selectedID

        return Group {
            switch el.kind {
            case .sticker(let file, _, let white):
                // 画布与导出共用同一份缓存图，白色版导出即白色（WYSIWYG）
                if let img = stickerCache[StickerService.cacheKey(file: file, white: white)] {
                    Image(uiImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                }
            case .text(let content):
                Text(content)
                    .font(.system(size: height * el.fontSize * el.scale,
                                  weight: fontWeight(el.weight)))
                    .foregroundColor(Color(hex: el.color))
                    .lineLimit(1)
                    .minimumScaleFactor(0.3)
            }
        }
        .frame(width: w, height: nil)
        .rotationEffect(.degrees(el.rotation))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(selected ? Color.accentColor : .clear,
                              style: StrokeStyle(lineWidth: 1.5, dash: [5]))
        )
        .position(x: el.center.x * width, y: el.center.y * height)
        .gesture(
            DragGesture()
                .onChanged { v in
                    let x = min(max(v.location.x / width, 0), 1)
                    let y = min(max(v.location.y / height, 0), 1)
                    onMove(el.id, CGPoint(x: x, y: y))
                }
        )
        .simultaneousGesture(
            MagnificationGesture()
                .onChanged { scale in onPinch(el.id, scale) }
        )
        .onTapGesture { onSelect(el.id) }
    }

    private func fontWeight(_ raw: Int) -> Font.Weight {
        switch raw {
        case 0: return .regular
        case 1: return .medium
        case 3: return .black
        default: return .bold
        }
    }
}

// MARK: - 辅助

extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        if s.count == 6 { s += "FF" }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        self.init(.sRGB,
                  red: Double((v >> 24) & 0xFF) / 255,
                  green: Double((v >> 16) & 0xFF) / 255,
                  blue: Double((v >> 8) & 0xFF) / 255,
                  opacity: Double(v & 0xFF) / 255)
    }
}

private func colorDot(_ hex: String) -> some View {
    Circle()
        .fill(Color(hex: hex))
        .frame(width: 22, height: 22)
        .overlay(Circle().stroke(.primary.opacity(0.3), lineWidth: 1))
}

// MARK: - iOS 16 兼容（scrollBounceBehavior 是 iOS 17+）
private extension View {
    @ViewBuilder
    func dimensionScrollBounce() -> some View {
        if #available(iOS 17.0, *) {
            self.scrollBounceBehavior(.basedOnSize)
        } else {
            self
        }
    }

    @ViewBuilder
    func dimensionScrollBounceHorizontal() -> some View {
        if #available(iOS 17.0, *) {
            self.scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        } else {
            self
        }
    }
}
