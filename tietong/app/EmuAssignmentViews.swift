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
    var id: String { emuNo }
}

enum EmuAssignmentData {
    /// 随包配属数据：暂无授权数据源，留空待填（取得授权后在此注明来源）
    static let bundled: [EmuAssignment] = []

    static let sourceNote = "配属数据待授权数据源接入后补充；当前可手动添加记录（仅存本机）。参考来源：小铁查查(Railway-CC.click)，其内容仅供学习交流、分享使用须注明来源，本 App 未搬运其数据库与头像。"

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
                                TrainModelIconView(modelName: r.model, size: 46)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(r.emuNo).font(.headline)
                                    Text([r.model, r.maker].filter { !$0.isEmpty }.joined(separator: " · "))
                                        .font(.subheadline).foregroundColor(.secondary)
                                    let place = [r.bureau, r.depot].filter { !$0.isEmpty }.joined(separator: " ")
                                    if !place.isEmpty {
                                        Text("配属 \(place)")
                                            .font(.subheadline).foregroundColor(.secondary)
                                    }
                                    if let n = r.note, !n.isEmpty {
                                        Text(n).font(.caption).foregroundColor(.secondary)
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
                                ? nil : note.trimmingCharacters(in: .whitespaces)))
                        dismiss()
                    }
                    .disabled(emuNo.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
