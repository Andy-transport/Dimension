import SwiftUI
import PhotosUI

// MARK: - 列车型号检索（离线自有事实表，纯文字无图片）
// 数据为公开事实（型号/制造商/速度/编组/定员）逐项整理随包，不联网、不搬运第三方站点原文与图片。
// 本批收录主力型号，覆盖率如实标注；未核实字段留空不编造。

struct TrainModel: Identifiable, Hashable {
    var name: String          // 型号，如 CR400AF
    var category: String      // 复兴号 / 和谐号 / 城际市域
    var maker: String         // 制造商
    var opSpeed: Int          // 运营速度 km/h
    var designSpeed: Int?     // 设计速度 km/h
    var formation: String     // 编组，如 8辆编组
    var powerConfig: String?  // 动力配置，如 4M4T
    var capacity: Int?        // 定员（人），随席位布局可能不同
    var note: String?         // 一句说明（自有表述）
    var id: String { name }

    var paramLine: String {
        var parts = ["\(opSpeed) km/h", formation]
        if let p = powerConfig { parts.append(p) }
        if let c = capacity { parts.append("定员 \(c) 人") }
        return parts.joined(separator: " · ")
    }
}

enum TrainModelData {
    static let coverageNote = "本批收录主力动车组型号 36 型，长尾型号后续批次补充；参数为公开事实整理，定员随席位布局可能不同，未核实字段留空。"

    static let all: [TrainModel] = [
        // 复兴号
        .init(name: "CR400AF", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: 576,
              note: "复兴号中国标准动车组，时速350公里级。"),
        .init(name: "CR400AF-A", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "16辆长编组", powerConfig: "8M8T", capacity: 1193,
              note: "CR400AF 的16辆长编组型。"),
        .init(name: "CR400AF-Z", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "智能动车组，配智能座舱等设施。"),
        .init(name: "CR400BF", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: 576,
              note: "复兴号中国标准动车组，时速350公里级。"),
        .init(name: "CR400BF-A", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "16辆长编组", powerConfig: "8M8T", capacity: 1193,
              note: "CR400BF 的16辆长编组型。"),
        .init(name: "CR400BF-Z", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "智能动车组，配智能座舱等设施。"),
        .init(name: "CR300AF", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "4M4T", capacity: 613,
              note: "复兴号时速250公里级动车组。"),
        .init(name: "CR300BF", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "4M4T", capacity: 613,
              note: "复兴号时速250公里级动车组。"),
        .init(name: "CR200J", category: "复兴号", maker: "中车大连/大同/株洲等（动力集中型）",
              opSpeed: 160, designSpeed: 160, formation: "动力集中编组", powerConfig: nil, capacity: nil,
              note: "复兴号动力集中型动车组（绿巨人），编组辆数随交路调整。"),
        // 和谐号 380 系列
        .init(name: "CRH380A", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 380, formation: "8辆编组", powerConfig: "6M2T", capacity: 494,
              note: "新一代高速动车组。"),
        .init(name: "CRH380AL", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 380, formation: "16辆长编组", powerConfig: "14M2T", capacity: 1061,
              note: "CRH380A 的16辆长编组型。"),
        .init(name: "CRH380B", category: "和谐号", maker: "中车长春轨道客车股份有限公司/中车唐山机车车辆有限公司",
              opSpeed: 350, designSpeed: 380, formation: "8辆编组", powerConfig: "4M4T", capacity: 556,
              note: "新一代高速动车组。"),
        .init(name: "CRH380BL", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 380, formation: "16辆长编组", powerConfig: "8M8T", capacity: 1005,
              note: "CRH380B 的16辆长编组型。"),
        .init(name: "CRH380CL", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 380, formation: "16辆长编组", powerConfig: nil, capacity: nil,
              note: "新一代高速动车组长编组型。"),
        .init(name: "CRH380D", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 380, formation: "8辆编组", powerConfig: "4M4T", capacity: 557,
              note: "新一代高速动车组。"),
        // 和谐号 CRH1
        .init(name: "CRH1A", category: "和谐号", maker: "青岛四方庞巴迪铁路运输设备有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "5M3T", capacity: 668,
              note: "和谐号动车组。"),
        .init(name: "CRH1A-A", category: "和谐号", maker: "青岛四方庞巴迪铁路运输设备有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "5M3T", capacity: nil,
              note: "CRH1A 的改进型。"),
        .init(name: "CRH1B", category: "和谐号", maker: "青岛四方庞巴迪铁路运输设备有限公司",
              opSpeed: 250, designSpeed: 250, formation: "16辆长编组", powerConfig: "10M6T", capacity: 1299,
              note: "CRH1 系列16辆长编组型。"),
        .init(name: "CRH1E", category: "和谐号", maker: "青岛四方庞巴迪铁路运输设备有限公司",
              opSpeed: 250, designSpeed: 250, formation: "16辆长编组", powerConfig: "10M6T", capacity: 618,
              note: "卧铺动车组。"),
        // 和谐号 CRH2
        .init(name: "CRH2A", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "4M4T", capacity: 610,
              note: "和谐号动车组。"),
        .init(name: "CRH2B", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "16辆长编组", powerConfig: "8M8T", capacity: 1230,
              note: "CRH2 系列16辆长编组型。"),
        .init(name: "CRH2C", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "8辆编组", powerConfig: "6M2T", capacity: 610,
              note: "时速350公里级动车组。"),
        .init(name: "CRH2E", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "16辆长编组", powerConfig: "8M8T", capacity: nil,
              note: "卧铺动车组。"),
        // 和谐号 CRH3 / CRH5
        .init(name: "CRH3A", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "和谐号动车组。"),
        .init(name: "CRH3C", category: "和谐号", maker: "中车唐山机车车辆有限公司",
              opSpeed: 350, designSpeed: 350, formation: "8辆编组", powerConfig: "4M4T", capacity: 556,
              note: "时速350公里级动车组。"),
        .init(name: "CRH5A", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "5M3T", capacity: 622,
              note: "和谐号动车组，耐寒设计。"),
        .init(name: "CRH5E", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "16辆长编组", powerConfig: nil, capacity: nil,
              note: "卧铺动车组。"),
        .init(name: "CRH5G", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "5M3T", capacity: nil,
              note: "耐高寒抗风沙型动车组。"),
        // 城际市域
        .init(name: "CRH6A", category: "城际市域", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 200, designSpeed: 200, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "城际动车组。"),
        .init(name: "CRH6A-A", category: "城际市域", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 200, designSpeed: 200, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "CRH6A 的4辆短编组型。"),
        .init(name: "CRH6F", category: "城际市域", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 160, designSpeed: 160, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "城际动车组。"),
        .init(name: "CRH6F-A", category: "城际市域", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 160, designSpeed: 160, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "CRH6F 的4辆短编组型。"),
        .init(name: "CJ1", category: "城际市域", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 160, designSpeed: 160, formation: "4辆编组", powerConfig: nil, capacity: nil,
              note: "城际动车组。"),
        .init(name: "CJ2", category: "城际市域", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 160, designSpeed: 160, formation: "4辆编组", powerConfig: nil, capacity: nil,
              note: "城际动车组。"),
        .init(name: "CJ5", category: "城际市域", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 160, designSpeed: 160, formation: "4辆编组", powerConfig: nil, capacity: nil,
              note: "城际动车组。"),
        .init(name: "CJ6", category: "城际市域", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 160, designSpeed: 160, formation: "4辆编组", powerConfig: nil, capacity: nil,
              note: "城际动车组。"),
    ]

    static let categories = ["复兴号", "和谐号", "城际市域"]

    /// 输入完整车组号（如 CR400AF-2033 / CRH2A2001）提取型号：最长前缀匹配
    static func model(forEmu input: String) -> TrainModel? {
        let s = input.uppercased().replacingOccurrences(of: " ", with: "")
        return all.filter { s.hasPrefix($0.name) }
            .sorted { $0.name.count > $1.name.count }.first
    }

    static func isEmuNumber(_ input: String) -> Bool {
        let s = input.uppercased().replacingOccurrences(of: " ", with: "")
        // 型号后跟 -数字 或直接数字结尾
        guard let m = model(forEmu: s) else { return false }
        let rest = String(s.dropFirst(m.name.count))
        let digits = rest.hasPrefix("-") ? String(rest.dropFirst()) : rest
        return !digits.isEmpty && digits.allSatisfy { $0.isNumber }
    }
}


enum TrainModelHistory {
    static let key = "ttModelHistory"
    static func all() -> [String] { UserDefaults.standard.stringArray(forKey: key) ?? [] }
    static func record(_ name: String) {
        var list = all().filter { $0 != name }; list.insert(name, at: 0)
        UserDefaults.standard.set(Array(list.prefix(30)), forKey: key)
    }
    static func clear() { UserDefaults.standard.removeObject(forKey: key) }
}
enum TrainModelImage {
    static var dir: URL {
        let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("model-images", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    static func url(_ name: String) -> URL { dir.appendingPathComponent(name + ".jpg") }
    static func image(_ name: String) -> UIImage? {
        guard let data = try? Data(contentsOf: url(name)) else { return nil }
        return UIImage(data: data)
    }
    static func save(_ img: UIImage, name: String) {
        let maxSide: CGFloat = 1600
        let scale = min(1, maxSide / max(img.size.width, img.size.height))
        let size = CGSize(width: img.size.width * scale, height: img.size.height * scale)
        let out = UIGraphicsImageRenderer(size: size).image { _ in img.draw(in: CGRect(origin: .zero, size: size)) }
        try? out.jpegData(compressionQuality: 0.85)?.write(to: url(name))
    }
    static func remove(_ name: String) { try? FileManager.default.removeItem(at: url(name)) }
}
struct TrainModelHistoryView: View {
    @State private var names = TrainModelHistory.all()
    var body: some View {
        List {
            if names.isEmpty {
                Text("暂无历史记录").foregroundColor(.secondary)
            }
            ForEach(names, id: \.self) { name in
                if let m = TrainModelData.all.first(where: { $0.name == name }) {
                    NavigationLink { TrainModelDetailView(model: m, emuNumber: nil) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(m.name).font(.headline)
                            Text(m.paramLine).font(.caption).foregroundColor(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("历史记录")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("清空", role: .destructive) { TrainModelHistory.clear(); names = [] }
                    .disabled(names.isEmpty)
            }
        }
        .onAppear { names = TrainModelHistory.all() }
    }
}

// MARK: - 车型检索页（轻地铁「车型检索」同款形态，纯文字）

struct TrainModelListView: View {
    @State private var search = ""

    private var filtered: [TrainModel] {
        let q = search.trimmingCharacters(in: .whitespaces).uppercased()
        if q.isEmpty { return TrainModelData.all }
        return TrainModelData.all.filter {
            $0.name.uppercased().contains(q) || $0.maker.contains(search) || $0.category.contains(search)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // 顶部搜索框（液态玻璃单层）
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                    TextField("搜型号或车组号，如 CR400AF / CRH2A2001", text: $search)
                        .autocapitalization(.allCharacters)
                        .disableAutocorrection(true)
                    if !search.isEmpty {
                        Button { search = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                .ttGlassCard(cornerRadius: 12)

                // 完整车组号：提取型号直达详情并可查运用
                if TrainModelData.isEmuNumber(search),
                   let m = TrainModelData.model(forEmu: search) {
                    NavigationLink {
                        TrainModelDetailView(model: m,
                                             emuNumber: search.trimmingCharacters(in: .whitespaces).uppercased())
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(search.trimmingCharacters(in: .whitespaces).uppercased())
                                    .font(.headline)
                                Text("车型 \(m.name) · 点进看参数与近期运用")
                                    .font(.subheadline).foregroundColor(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption).foregroundColor(.secondary)
                        }
                        .padding()
                        .ttSolidCard()
                    }
                    .buttonStyle(.plain)
                }

                ForEach(TrainModelData.categories, id: \.self) { cat in
                    let rows = filtered.filter { $0.category == cat }
                    if !rows.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(cat).font(.subheadline).foregroundColor(.secondary)
                            VStack(spacing: 0) {
                                ForEach(Array(rows.enumerated()), id: \.element.id) { idx, m in
                                    NavigationLink {
                                        TrainModelDetailView(model: m, emuNumber: nil)
                                    } label: {
                                        HStack(alignment: .center, spacing: 12) {
                                            VStack(alignment: .leading, spacing: 3) {
                                                Text(m.name).font(.headline)
                                                Text(m.maker)
                                                    .font(.subheadline).foregroundColor(.secondary)
                                                Text(m.paramLine)
                                                    .font(.subheadline).foregroundColor(.secondary)
                                            }
                                            Spacer()
                                            Image(systemName: "chevron.right")
                                                .font(.caption).foregroundColor(.secondary)
                                        }
                                        .padding(.vertical, 12)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    if idx < rows.count - 1 { Divider() }
                                }
                            }
                            .padding(.horizontal)
                            .ttSolidCard()
                        }
                    }
                }

                if filtered.isEmpty {
                    Text("未收录该型号。本批收录主力型号 \(TrainModelData.all.count) 型，长尾型号后续批次补充。")
                        .font(.subheadline).foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .ttSolidCard()
                }

                Text(TrainModelData.coverageNote)
                    .font(.caption).foregroundColor(.secondary)
            }
            .padding()
            .ttReadableWidth(1180)
        }
        .ttPageBackground()
        .navigationTitle("车型检索")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink { TrainModelHistoryView() } label: {
                    Image(systemName: "clock.arrow.circlepath")
                }
                .accessibilityLabel("历史记录")
            }
        }
    }
}

// MARK: - 车型详情（参数分组表，纯文字）

struct TrainModelDetailView: View {
    let model: TrainModel
    let emuNumber: String?
    @State private var sightings: [Sighting] = []
    @State private var loading = false
    @State private var errorText: String? = nil
    @State private var queried = false
    @State private var photoItem: PhotosPickerItem?
    @State private var imageRefresh = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let img = TrainModelImage.image(model.name) {
                    VStack(alignment: .trailing, spacing: 6) {
                        Image(uiImage: img).resizable().scaledToFit()
                            .frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        Button("删除图片", role: .destructive) {
                            TrainModelImage.remove(model.name); imageRefresh += 1
                        }.font(.caption)
                    }
                    .id(imageRefresh)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.name).font(.title2).bold()
                    Text("\(model.category) · \(model.maker)")
                        .font(.subheadline).foregroundColor(.secondary)
                    if let note = model.note {
                        Text(note).font(.subheadline).foregroundColor(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .ttSolidCard()

                paramGroup("性能", rows: [
                    ("运营速度", "\(model.opSpeed) km/h"),
                    ("设计速度", model.designSpeed.map { "\($0) km/h" }),
                    ("编组", model.formation),
                    ("动力配置", model.powerConfig),
                ])
                paramGroup("载客", rows: [
                    ("定员", model.capacity.map { "\($0) 人" }),
                ])

                // 同系列相关车型
                let related = TrainModelData.all.filter {
                    $0.category == model.category && $0.name != model.name
                        && String($0.name.prefix(6)) == String(model.name.prefix(6))
                }
                if !related.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("同系列车型").font(.subheadline).foregroundColor(.secondary)
                        VStack(spacing: 0) {
                            ForEach(Array(related.enumerated()), id: \.element.id) { idx, m in
                                NavigationLink {
                                    TrainModelDetailView(model: m, emuNumber: nil)
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(m.name).font(.headline)
                                            Text(m.paramLine)
                                                .font(.caption).foregroundColor(.secondary)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption).foregroundColor(.secondary)
                                    }
                                    .padding(.vertical, 10)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                if idx < related.count - 1 { Divider() }
                            }
                        }
                        .padding(.horizontal)
                        .ttSolidCard()
                    }
                }

                // 车组运用（接现有交路数据源，联网）
                VStack(alignment: .leading, spacing: 10) {
                    Text(emuNumber.map { "车组 \($0) 近期运用" } ?? "该车型近期运用")
                        .font(.subheadline).bold()
                    // 查询中保留原列表不塌陷，避免卡片高度骤变把按钮弹走；
                    // 首次查询无列表时用定高占位行，按钮位置全程恒定
                    if !sightings.isEmpty {
                        ForEach(Array(sightings.prefix(15))) { s in
                            HStack {
                                Text(s.dateText).font(.caption).foregroundColor(.secondary)
                                Spacer()
                                Text(s.emuDisplay).font(.caption).foregroundColor(.secondary)
                                Text(s.trainNo).font(.subheadline)
                            }
                        }
                        .opacity(loading ? 0.45 : 1)
                    } else if loading {
                        HStack { ProgressView(); Text("正在查询运用…").foregroundColor(.secondary) }
                            .frame(height: 24)
                    } else if let errorText = errorText {
                        Text(errorText).font(.subheadline).foregroundColor(.secondary)
                    } else if queried {
                        Text("暂未查到运用记录。").font(.subheadline).foregroundColor(.secondary)
                    }
                    HStack(spacing: 10) {
                        Button(queried ? "重新查询运用" : "查询近期运用") { querySightings() }
                            .ttProminentButton()
                            .disabled(loading)
                        if loading && !sightings.isEmpty {
                            ProgressView()
                            Text("正在查询…").font(.caption).foregroundColor(.secondary)
                        }
                    }
                    .frame(height: 38)
                    Text("运用记录联网查询，仅供参考；车型参数离线可用。")
                        .font(.caption2).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .ttSolidCard()

                Text(TrainModelData.coverageNote)
                    .font(.caption).foregroundColor(.secondary)
            }
            .padding()
            .ttReadableWidth(1180)
        }
        .ttPageBackground()
        .navigationTitle(model.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Image(systemName: "photo.badge.plus")
                }
                .accessibilityLabel("添加图片")
            }
        }
        .onAppear { TrainModelHistory.record(model.name) }
        .onChange(of: photoItem) { item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    await MainActor.run { TrainModelImage.save(img, name: model.name); imageRefresh += 1 }
                }
            }
        }
    }

    @ViewBuilder
    private func paramGroup(_ title: String, rows: [(String, String?)]) -> some View {
        let visible = rows.filter { $0.1 != nil }
        if !visible.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.subheadline).foregroundColor(.secondary)
                VStack(spacing: 0) {
                    ForEach(Array(visible.enumerated()), id: \.offset) { idx, row in
                        HStack {
                            Text(row.0).foregroundColor(.secondary)
                            Spacer()
                            Text(row.1 ?? "")
                        }
                        .padding(.vertical, 10)
                        if idx < visible.count - 1 { Divider() }
                    }
                }
                .padding(.horizontal)
                .ttSolidCard()
            }
        }
    }

    private func querySightings() {
        // 状态切换禁用隐式动画，防列表/按钮跳版弹动
        var t = Transaction(); t.disablesAnimations = true
        withTransaction(t) { loading = true; errorText = nil; queried = true }
        let target = emuNumber ?? model.name
        Task {
            var result: [Sighting]? = nil
            var failure: String? = nil
            do {
                result = try await RailService.shared.sightings(emu: target)
            } catch {
                failure = "查询失败：\(error.localizedDescription)"
            }
            var t2 = Transaction(); t2.disablesAnimations = true
            withTransaction(t2) {
                if let result { sightings = result }
                errorText = failure
                loading = false
            }
        }
    }
}
