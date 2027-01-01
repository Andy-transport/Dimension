import SwiftUI

// MARK: - 配属查询（备料，2026-12-19）
// 功能形态参考公开配属查询的通用检索方式（车型/厂家/配属/车号），界面与代码自有实现。
// 条款核查（emu.railway-cc.click 小铁查查，2026-12-19 查）：
//   站方声明「分享、使用本站内容，请在醒目位置注明来源：小铁查查(Railway-CC.click)」
//   「本站所有内容仅供学习交流使用」；动车组萌化头像著作权归原作者、授权仅及站方。
//   无公开 API、无批量转载/商用授权。故不抓取、不整库搬运其配属数据与头像。
// 数据层只留结构：bundled 为空，待取得书面授权或自有逐项核实数据后填入；
// 用户可手动添加自己的配属记录（仅存本机），搜索即时生效。未核实不编造。

struct EmuAssignment: Identifiable, Codable, Hashable {
    var emuNo: String        // 车组号，如 CR400AF-2033
    var model: String        // 车型，如 CR400AF
    var maker: String        // 生产厂家（可空）
    var bureau: String       // 配属局，如 上海局（可空）
    var depot: String        // 配属段/所（可空）
    var note: String?        // 批次/特殊用途等备注（自有表述）
    var operatorBureau: String?  // 担当路局（与配属局不同时填，可空）
    var id: String { emuNo }
}

enum EmuAssignmentData {
    /// 随包配属数据：暂无授权数据源，留空待填（取得授权后在此注明来源）
    static let bundled: [EmuAssignment] = [
        EmuAssignment(emuNo: "CRH380A-0251~0259", model: "CRH380AF-0251", maker: "中车青岛四方机车车辆股份有限公司",
                      bureau: "港铁", depot: "石岗列车停放处", note: "动感号，广深港高铁香港段用车，共9列。", operatorBureau: "港铁"),
        EmuAssignment(emuNo: "CR450AF/BF样车", model: "CR450AF", maker: "中车四方/中车长客",
                      bureau: "试验", depot: "", note: "2024年12月29日发布样车，线路试验考核中，未投入运营。", operatorBureau: nil),
        EmuAssignment(emuNo: "CR400BF-J-0003", model: "CR400BF-J-0003", maker: "中车长春轨道客车股份有限公司",
                      bureau: "检测", depot: "", note: "高速综合检测列车，日常检测用途，2023年9月投用。", operatorBureau: nil),
        EmuAssignment(emuNo: "高速货运动车组", model: "高速货运动车组", maker: "中车唐山/中车长客",
                      bureau: "试验", depot: "", note: "时速350公里高速货运，2020年12月下线，不载客。", operatorBureau: nil),
    ]

    static let sourceNote = "车型级常见配属路局为参考公开运用资料的自有整理，非逐车组配属库，车组调拨后以实车为准；逐车组记录可手动添加（仅存本机）。参考来源：小铁查查(Railway-CC.click)，其内容仅供学习交流、分享使用须注明来源，本 App 未搬运其数据库与头像。"
    /// 车型级常见配属路局：参考公开运用资料逐项整理（自有表述），
    /// 非逐车组配属库；车组会调拨，具体车组以实车/手动记录为准。
    static let modelBureaus: [String: String] = [
        // 复兴号 CR450（样车/检测，未投入运营）
        "CR450AF": "样车试验（未投入运营）", "CR450BF": "样车试验（未投入运营）",
        "CR450AF-A": "样车试验（未投入运营）", "CR450BF-A": "样车试验（未投入运营）",
        "CR450AF-J-0004": "中国铁道科学研究院 CARS（检测/试验）",
        "CR450BF-J-0005": "中国铁道科学研究院 CARS（检测/试验）",
        // 复兴号 CR400AF 系
        "CR400AF": "北京局、上海局、济南局、郑州局、武汉局、西安局、成都局、广州局、南昌局等多局",
        "CR400AF-A": "北京局、上海局、广州局、成都局等",
        "CR400AF-Z": "北京局、上海局、广州局、成都局、南昌局、武汉局、济南局等",
        "CR400AF-S": "广州局、北京局、济南局、武汉局、成都局、太原局、南宁局、昆明局等",
        "CR400AF-BS": "北京局（京沪高铁17辆编组）",
        "CR400AF-AE": "北京局、上海局（京港/沪港卧铺）",
        "CR400AF-EX": "配属待核（共13列，编号2568–2580）",
        "CR400AF-X": "北京局、上海局等（京沪高铁运用）",
        "CR400AF-G": "北京局（共4列，现配属北京局，近期转配济南局）",
        // 复兴号 CR400BF 系
        "CR400BF": "北京局、上海局、沈阳局、哈尔滨局、济南局、郑州局、武汉局、西安局等多局",
        "CR400BF-A": "北京局、上海局、广州局等",
        "CR400BF-B": "北京局、上海局等（京沪高铁17辆编组）",
        "CR400BF-Z": "北京局、上海局、郑州局、西安局、广州局等",
        "CR400BF-Z-0524": "哈尔滨局等（耐高寒智能型）",
        "CR400BF-S": "上海局、北京局、广州局、郑州局等",
        "CR400BF-X": "北京局、上海局等（京沪高铁运用）",
        "CR400BF-C": "北京局、沈阳局、哈尔滨局等寒冷地区路局",
        "CR400BF-C-5162": "北京局（冬奥主题涂装车组）",
        "CR400BF-G": "沈阳局、哈尔滨局、北京局等寒冷地区路局",
        "CR400BF-0031": "试验车（公开配属待核）",
        "CR400BFG-0051": "试验车（公开配属待核）",
        "CR400BF-J-0001": "中国铁道科学研究院 CARS（检测/试验）",
        "CR400BF-J-0002": "中国铁道科学研究院 CARS（检测/试验）",
        "CR400BF-J-0003": "中国铁道科学研究院 CARS（高速综合检测）",
        "高速货运动车组": "试验（未载客运营）",
        // 复兴号 CR300（公开配属概况逐项核对）
        "CR300AF": "广州局（深圳/三亚）、济南局（青岛北/济南东）、成都局（贵阳北）、昆明局（昆明南）、南宁局（南宁屯里）",
        "CR300AF(2.0)": "广州局、济南局、成都局、昆明局、南宁局等（同 CR300AF 平台）",
        "CR300AF-H(2.0)": "样车试验（未批量运营）",
        "CR300BF": "西安局（西安北）、兰州局（银川）、上海局（南京南）、郑州局（郑州东）",
        "CR300BF二阶段": "西安局、兰州局、上海局、郑州局等（同 CR300BF 平台）",
        "CR300BF-H": "样车试验（未批量运营）",
        // 复兴号 CR200J
        "CR200J": "全国多局（普速干线）",
        "CR200J-C": "全国多局（普速干线）", "CR200J-A": "全国多局（普速干线）",
        "CR200J-H": "全国多局（普速干线）", "CR200JC-9101": "全国多局（普速干线）",
        "CR200J3-B": "全国多局（普速干线）", "CR200J3-B-2.0": "全国多局（普速干线）",
        "CR200JG-B(2.0)": "全国多局（普速干线）", "CR200JS-A(2.0)": "全国多局（普速干线）",
        "CR200JS-G": "青藏集团（拉萨动车运用所，拉林/拉日铁路）",
        "CR200J1-D": "昆明局（昆明）、青藏集团（格尔木）、成都局（成都）",
        "CR200J1-D(2.0)": "昆明局、青藏集团、成都局等高原运用",
        "LCR200J3-B": "老挝磨万铁路（出口型）",
        // 和谐号 CRH380
        "CRH380A": "太原局、南昌局、上海局、北京局、济南局、广州局、武汉局、郑州局、西安局等",
        "CRH380AL": "北京局、武汉局、上海局、广州局、济南局等",
        "CRH380AN": "上海局等（统型后续批次）",
        "CRH380AM": "中国铁道科学研究院 CARS（更高速度试验）",
        "CRH380AJ": "中国铁道科学研究院 CARS（高速综合检测）",
        "CRH380AF-0251": "港铁（广深港高铁香港段）",
        "CRH380B": "沈阳局、哈尔滨局、上海局、广州局、北京局等",
        "CRH380BL": "上海局、北京局、广州局、济南局、武汉局等",
        "CRH380BG": "沈阳局、哈尔滨局",
        "CRH380B货运": "试验/货运改造（未载客运营）",
        "CRH380BJ-0301": "中国铁道科学研究院 CARS（高速综合检测）",
        "CRH380BJ-A-0504": "中国铁道科学研究院 CARS（高速综合检测）",
        "CRH380CL": "北京局、沈阳局、上海局等",
        "CRH380D": "广州局、上海局、成都局、南昌局等",
        // 和谐号 CRH1/2/3
        "CRH1A": "广州局、南昌局、成都局",
        "CRH1A-A": "广州局（三亚/潮汕）、南昌局（福州南）",
        "CRH1B": "上海局、南昌局",
        "CRH1E": "上海局、成都局、南昌局",
        "CRH1E NG": "上海局、成都局等（卧铺）",
        "CRH2A": "上海局、武汉局、西安局、北京局、南昌局、郑州局、南宁局、成都局、广州局等",
        "CRH2A-2460": "上海局等（同 CRH2A 平台）",
        "CRH2B": "上海局、武汉局",
        "CRH2C": "上海局（京沪/沪宁运用为主）",
        "CRH2E": "上海局、北京局、南昌局、广州局、成都局等",
        "CRH2G": "原兰州局、乌鲁木齐局，后转配西安局、昆明局、成都局等",
        "CRH2G纵向动卧": "西安局、昆明局、成都局等（卧铺）",
        "CRH2G横向动卧": "西安局、昆明局、成都局等（卧铺）",
        "CRH2J-0205": "中国铁道科学研究院 CARS（高速综合检测）",
        "CRH3A": "西安局、成都局、沈阳局、兰州局等",
        "CRH3A沈阳": "沈阳局",
        "CRH3C": "广州局、北京局",
        // 和谐号 CRH5/6
        "CRH5A": "北京局、沈阳局、哈尔滨局、兰州局、武汉局、太原局、呼和浩特局等",
        "CRH5E": "乌鲁木齐局（卧铺，试验/未批量运营）",
        "CRH5G": "乌鲁木齐局、兰州局（兰州西/银川）、哈尔滨局、沈阳局（长春）、青藏集团等",
        "CRH5J-0501": "中国铁道科学研究院 CARS（0号高速综合检测）",
        "CRH6A": "广州局、郑州局、成都局、北京局、上海局等",
        "CRH6A-A": "成都局、武汉局、广州局等",
        "CRH6F": "广州局、上海局、南昌局、武汉局等城际市域",
        "CRH6F-A": "广州局等城际市域",
        // CJ 城际市域
        "CJ1": "试制试验（未批量配属）",
        "CJ2": "试制1列，曾配属广州局测试，后封存",
        "CJ5": "试制试验（混合动力，未批量配属）",
        "CJ6": "广州局（长沙动车运用所，长株潭城际）",
        "CJ6F": "广州局等城际市域（公开配属待核）",
        "CJ6F(2.0)": "广州局等城际市域（公开配属待核）",
        // (60) 逐项补录车型配属（公开事实整理，出口/试验/早期如实标注）
        "KCIC400AF": "印度尼西亚雅万高铁（出口型）", "KCIC400AF-CIT": "印度尼西亚雅万高铁（综合检测）",
        "700T": "台湾高铁", "N700ST": "台湾高铁",
        "X80": "瑞典（出口型）", "SJ250": "瑞典市场（出口型）",
        "ECRL动力集中动车组": "马来西亚东海岸铁路（出口型）", "ECRL综合检测列车": "马来西亚东海岸铁路（综合检测）",
        "拉各斯红线动力集中动车组": "尼日利亚拉各斯红线（出口型）",
        "时速350公里高速货运动车组(四方)": "试验（未载客运营）", "时速350公里高速货运动车组(长春)": "试验（未载客运营）",
        "CRH380A实验车": "试验车（未载客运营）",
    ]
    /// 配属页「常用车型配属」展示顺序（常用主力型，非全表）
    static let commonModels: [String] = [
        "CR400AF", "CR400AF-Z", "CR400AF-S", "CR400BF", "CR400BF-Z", "CR400BF-S",
        "CR400BF-C", "CR400BF-G", "CR300AF", "CR300BF", "CR200J", "CR200JS-G",
        "CRH380A", "CRH380AL", "CRH380B", "CRH380BL", "CRH380CL", "CRH380D",
        "CRH1A", "CRH1A-A", "CRH1E", "CRH2A", "CRH2B", "CRH2C", "CRH2E",
        "CRH3A", "CRH3C", "CRH5A", "CRH5G", "CRH6A", "CRH6F", "CJ6",
    ]
    static func bureaus(forModel model: String) -> String? {
        // 带 J 检测车归属铁科院 CARS（用户 2026-12-19 定）；CR200J 动力集中系列除外，仍按配属路局
        let m = model.uppercased()
        if m.contains("-J") || m.hasPrefix("CRH380AJ") || m.hasPrefix("CRH380BJ")
            || m.hasPrefix("CRH2J") || m.hasPrefix("CRH5J") {
            return "中国铁道科学研究院 CARS（检测/试验）"
        }
        if let hit = modelBureaus[model] { return hit }
        if model.contains("磁悬浮") || model.hasPrefix("SFCF") || model.hasPrefix("CF600") {
            return "试验样车（未投入载客运营）"
        }
        // 变体归母型
        for (k, v) in modelBureaus.sorted(by: { $0.key.count > $1.key.count })
        where model.hasPrefix(k) { return v }
        return nil
    }
    /// 按车组号查配属/担当（手动记录优先，其次随包记录）
    static func record(forEmu emu: String) -> EmuAssignment? {
        let key = emu.uppercased().replacingOccurrences(of: " ", with: "")
        return all.first {
            $0.emuNo.uppercased().replacingOccurrences(of: " ", with: "") == key
        }
    }


    private static let key = "emuAssignments.user"
    static func userRecords() -> [EmuAssignment] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let list = try? JSONDecoder().decode([EmuAssignment].self, from: data) else { return [] }
        return list
    }
    static func saveUserRecords(_ list: [EmuAssignment]) {
        if let data = try? JSONEncoder().encode(list) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
    static var all: [EmuAssignment] { bundled + userRecords() }
}

struct EmuAssignmentView: View {
    @State private var search = ""
    @State private var records: [EmuAssignment] = EmuAssignmentData.all
    @State private var showingAdd = false

    private var filtered: [EmuAssignment] {
        let q = search.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return records }
        let up = q.uppercased()
        return records.filter {
            $0.emuNo.uppercased().contains(up) || $0.model.uppercased().contains(up)
                || $0.maker.contains(q) || $0.bureau.contains(q) || $0.depot.contains(q)
                || ($0.note?.contains(q) ?? false)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                    TextField("搜车号 / 车型 / 厂家 / 配属", text: $search)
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

                if filtered.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(records.isEmpty ? "暂无配属数据" : "没有匹配的配属记录")
                            .font(.headline)
                        Text("配属库待授权数据源接入；也可点右上角手动添加自己的记录，仅存本机。")
                            .font(.subheadline).foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .ttSolidCard()
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(filtered.enumerated()), id: \.element.id) { idx, r in
                            HStack(alignment: .center, spacing: 12) {
                                TrainModelIconView(modelName: r.model, size: 64)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(r.emuNo).font(.headline)
                                    Text([r.model, r.maker].filter { !$0.isEmpty }.joined(separator: " · "))
                                        .font(.subheadline).foregroundColor(.secondary)
                                    let place = [r.bureau, r.depot].filter { !$0.isEmpty }.joined(separator: " ")
                                    if !place.isEmpty {
                                        Text("配属 \(place)")
                                            .font(.subheadline).foregroundColor(.secondary)
                                    }
                                    if let op = r.operatorBureau, !op.isEmpty {
                                        Text("担当路局 \(op)")
                                            .font(.subheadline).foregroundColor(.secondary)
                                    }
                                    if let n = r.note, !n.isEmpty {
                                        Text("备注：\(n)").font(.caption).foregroundColor(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                                Spacer()
                                if let model = TrainModelData.all.first(where: { $0.name == r.model }) {
                                    NavigationLink {
                                        TrainModelDetailView(model: model, emuNumber: r.emuNo)
                                    } label: {
                                        Label("运用", systemImage: "arrow.triangle.branch")
                                            .font(.caption).bold()
                                            .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                                    }
                                    .ttGlassButtonCompact()
                                    .fixedSize(horizontal: true, vertical: false)
                                    .layoutPriority(1)
                                }
                            }
                            .padding(.vertical, 12)
                            .contentShape(Rectangle())
                            .contextMenu {
                                Button(role: .destructive) { delete(r) } label: {
                                    Label("删除记录", systemImage: "trash")
                                }
                            }
                            if idx < filtered.count - 1 { Divider() }
                        }
                    }
                    .padding(.horizontal)
                    .ttSolidCard()
                }

                if search.trimmingCharacters(in: .whitespaces).isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("常用车型配属").font(.headline).padding(.vertical, 12)
                        Text("车型级常见配属路局（公开运用资料逐项整理，非逐车组库，调拨以实车为准）；搜车型名可查全部收录型号。")
                            .font(.caption).foregroundColor(.secondary).padding(.bottom, 8)
                        ForEach(Array(EmuAssignmentData.commonModels.enumerated()), id: \.element) { idx, m in
                            HStack(alignment: .center, spacing: 12) {
                                TrainModelIconView(modelName: m, size: 48)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(m).font(.subheadline.bold())
                                        .foregroundColor(ttModelNameColor(m))
                                    Text(EmuAssignmentData.bureaus(forModel: m) ?? "")
                                        .font(.subheadline).foregroundColor(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer()
                                if let model = TrainModelData.all.first(where: { $0.name == m }) {
                                    NavigationLink {
                                        TrainModelDetailView(model: model, emuNumber: nil)
                                    } label: {
                                        Label("运用", systemImage: "arrow.triangle.branch")
                                            .font(.caption).bold()
                                            .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                                    }
                                    .ttGlassButtonCompact()
                                    .fixedSize(horizontal: true, vertical: false)
                                    .layoutPriority(1)
                                }
                            }
                            .padding(.vertical, 8)
                            if idx < EmuAssignmentData.commonModels.count - 1 { Divider() }
                        }
                    }
                    .padding(.horizontal)
                    .ttSolidCard()
                }

                if !search.trimmingCharacters(in: .whitespaces).isEmpty,
                   let b = EmuAssignmentData.bureaus(forModel: search.trimmingCharacters(in: .whitespaces).uppercased()) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 12) {
                            TrainModelIconView(modelName: search.trimmingCharacters(in: .whitespaces).uppercased(), size: 64)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(search.trimmingCharacters(in: .whitespaces).uppercased()).font(.headline)
                                Text("常见配属路局：\(b)").font(.subheadline).foregroundColor(.secondary)
                                Text("备注：车型级整理，非逐车组配属，调拨后以实车为准。")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .ttSolidCard()
                }

            }
            .padding()
            .ttReadableWidth(1180)
        }
        .ttPageBackground()
        .navigationTitle("配属查询")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingAdd = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("添加配属记录")
            }
        }
        .sheet(isPresented: $showingAdd) {
            EmuAssignmentAddView { rec in
                var user = EmuAssignmentData.userRecords()
                user.removeAll { $0.emuNo == rec.emuNo }
                user.append(rec)
                EmuAssignmentData.saveUserRecords(user)
                records = EmuAssignmentData.all
            }
        }
        .onAppear { records = EmuAssignmentData.all }
    }

    private func delete(_ r: EmuAssignment) {
        var user = EmuAssignmentData.userRecords()
        user.removeAll { $0.emuNo == r.emuNo }
        EmuAssignmentData.saveUserRecords(user)
        records = EmuAssignmentData.all
    }
}

struct EmuAssignmentAddView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var emuNo = ""
    @State private var model = ""
    @State private var maker = ""
    @State private var bureau = ""
    @State private var depot = ""
    @State private var note = ""
    @State private var operatorBureau = ""
    var onSave: (EmuAssignment) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("车组") {
                    TextField("车组号，如 CR400AF-2033", text: $emuNo)
                        .autocapitalization(.allCharacters).disableAutocorrection(true)
                    TextField("车型，如 CR400AF", text: $model)
                        .autocapitalization(.allCharacters).disableAutocorrection(true)
                    TextField("生产厂家（可空）", text: $maker)
                }
                Section("配属") {
                    TextField("配属局，如 上海局（可空）", text: $bureau)
                    TextField("配属段/所（可空）", text: $depot)
                    TextField("担当路局（与配属局不同时填，可空）", text: $operatorBureau)
                    TextField("备注（可空）", text: $note)
                }
            }
            .navigationTitle("添加配属记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let no = emuNo.trimmingCharacters(in: .whitespaces).uppercased()
                        let m = model.trimmingCharacters(in: .whitespaces).uppercased()
                        onSave(EmuAssignment(
                            emuNo: no,
                            model: m.isEmpty ? (TrainModelData.iconModelName(forEmu: no)) : m,
                            maker: maker.trimmingCharacters(in: .whitespaces),
                            bureau: bureau.trimmingCharacters(in: .whitespaces),
                            depot: depot.trimmingCharacters(in: .whitespaces),
                            note: note.trimmingCharacters(in: .whitespaces).isEmpty
                                ? nil : note.trimmingCharacters(in: .whitespaces),
                            operatorBureau: operatorBureau.trimmingCharacters(in: .whitespaces).isEmpty
                                ? nil : operatorBureau.trimmingCharacters(in: .whitespaces)))
                        dismiss()
                    }
                    .disabled(emuNo.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
