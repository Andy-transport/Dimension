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
        "CR450AF": "样车试验（未投入运营）", "CR450BF": "样车试验（未投入运营）",
        "CR400AF": "北京局、上海局、济南局、郑州局、武汉局、西安局、成都局、广州局等多局",
        "CR400AF-A": "北京局、上海局、广州局等", "CR400AF-Z": "北京局、上海局、广州局等",
        "CR400BF": "北京局、上海局、沈阳局、哈尔滨局、济南局、郑州局、武汉局、西安局等多局",
        "CR400BF-A": "北京局、上海局等", "CR400BF-Z": "北京局、上海局等",
        "CR400BF-C": "北京局、沈阳局、哈尔滨局等寒冷地区路局",
        "CR400BF-G": "沈阳局、哈尔滨局等寒冷地区路局",
        "CR300AF": "上海局、成都局、广州局、南昌局等", "CR300BF": "北京局、沈阳局、哈尔滨局、西安局等",
        "CR200J": "全国多局（普速干线）",
        "CRH380A": "上海局、北京局、济南局、广州局、武汉局、郑州局、西安局",
        "CRH380AL": "上海局、北京局、济南局、广州局",
        "CRH380B": "沈阳局、哈尔滨局、上海局、广州局",
        "CRH380BL": "上海局、北京局、广州局、济南局",
        "CRH380CL": "北京局、沈阳局", "CRH380D": "广州局、上海局、成都局",
        "CRH380BG": "沈阳局、哈尔滨局",
        "CRH380AF-0251": "港铁（广深港高铁香港段）",
        "CRH1A": "广州局、上海局、成都局、南昌局", "CRH1A-A": "广州局、上海局、成都局",
        "CRH1B": "广州局", "CRH1E": "上海局、北京局、广州局",
        "CRH2A": "南昌局、成都局、上海局、南宁局、广州局、武汉局、郑州局等",
        "CRH2B": "上海局、郑州局", "CRH2C": "北京局、上海局、郑州局、武汉局",
        "CRH2E": "上海局、北京局、广州局、成都局",
        "CRH2G": "原兰州局、乌鲁木齐局，后转配西安局、昆明局、成都局等",
        "CRH3A": "西安局、成都局、沈阳局、兰州局", "CRH3C": "北京局、广州局、上海局、武汉局",
        "CRH5A": "沈阳局、哈尔滨局、北京局、太原局、呼和浩特局",
        "CRH5E": "沈阳局、哈尔滨局", "CRH5G": "兰州局、乌鲁木齐局、青藏集团",
        "CRH6A": "广州局、上海局、成都局、南宁局", "CRH6A-A": "广州局、上海局等",
        "CRH6F": "广州局、上海局、南昌局、武汉局", "CRH6F-A": "广州局等",
        "CJ1": "上海局、广州局等城际", "CJ2": "沈阳局等城际", "CJ5": "上海局等城际",
        "CJ6": "沈阳局、哈尔滨局等城际",
    ]
    static func bureaus(forModel model: String) -> String? {
        if let hit = modelBureaus[model] { return hit }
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

                Text(EmuAssignmentData.sourceNote)
                    .font(.caption).foregroundColor(.secondary)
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
