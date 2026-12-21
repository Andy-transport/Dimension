// SPDX-License-Identifier: GPL-3.0-only
//
//  GestaltEditTool.swift
//  MobileGestalt（GestaltEdit）：地区代码一键修改（最醒目）+ CacheExtra
//  字段编辑（次要）+ 写入前备份。
//
//  说明：GestaltEdit（frs0n/GestaltEdit，GPL-3.0）上游源码包未通过
//  执行风险检查，未复制其源码；本页为 Dimension 自写实现，功能对齐
//  其预设/字段编辑/备份思路，沙盒访问复用 Dimension 现有
//  worse_query 通道（Sources/Access），不引入第二套逃逸。
//  署名只在 Dimension 关于页 Credits 与 THIRD_PARTY_NOTICES.md，
//  本页不带开发者区（无社交链接/打赏/Placard）。
//
//  定案：只改地区代码，不改销售地区。一键项只写地区代码字段
//  CacheExtra["h63QSdBCiT/z0WU6rdQv6Q"]（值如 "LL"、"CH"、"ZA"），
//  销售地区字段 "zHeENZu+wbg7PUprwNwBWg" 与旧字段
//  "yK+xavymRGZ3xWc1tb8XDg"（值如 "LL/A"）不写、不联动，
//  写入后还会校验这两个字段与写入前一致。
//

import SwiftUI
import CoreFoundation

// MARK: - 字段与预设

enum GEKeys {
    static let devicePath = "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/com.apple.MobileGestalt.plist"
    /// 地区代码字段（只写这个）。
    static let regionCode = "h63QSdBCiT/z0WU6rdQv6Q"
    /// 销售地区字段（只读显示，绝不写入）。
    static let regionInfo = "zHeENZu+wbg7PUprwNwBWg"
    static let legacyRegionInfo = "yK+xavymRGZ3xWc1tb8XDg"
}

struct GERegionPreset: Identifiable {
    let id: String
    let title: String
    let code: String
    static let all: [GERegionPreset] = [
        .init(id: "LL", title: "美国", code: "LL"),
        .init(id: "ZA", title: "香港", code: "ZA"),
        .init(id: "J", title: "日本", code: "J"),
        .init(id: "CH", title: "中国大陆", code: "CH"),
        .init(id: "TA", title: "台湾", code: "TA"),
        .init(id: "B", title: "英国", code: "B"),
        .init(id: "C", title: "加拿大", code: "C"),
    ]
}

struct GEBackup: Identifiable {
    let id: String
    let url: URL
    let date: Date
    let regionCode: String?
}

enum GEError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let text): return text }
    }
}

// MARK: - 模型

@MainActor
final class GestaltEditModel: ObservableObject {
    @Published private(set) var currentCode: String?
    @Published private(set) var salesInfo: String?
    @Published private(set) var extra: [String: Any] = [:]
    @Published private(set) var backups: [GEBackup] = []
    @Published private(set) var isBusy = false
    @Published private(set) var status = "尚未读取。点「重新读取」获取当前地区代码。"
    @Published var errorMessage: String?
    @Published private(set) var needsRespring = false

    var sortedKeys: [String] { extra.keys.sorted() }

    func load() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let snapshot = try await Task.detached(priority: .userInitiated) {
                try Self.readDevice()
            }.value
            apply(snapshot)
            status = "已读取 MobileGestalt（CacheExtra \(snapshot.extra.count) 个字段）。"
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
            status = "读取失败。"
        }
        reloadBackups()
    }

    /// 一键写入地区代码：只写地区代码字段，销售地区不动、不联动。
    func applyRegionCode(_ rawCode: String) async {
        let code = rawCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !code.isEmpty else {
            errorMessage = "地区代码不能为空。"
            return
        }
        await write(reason: "地区代码 → \(code)") { extra in
            extra[GEKeys.regionCode] = code
        } verify: { before, after in
            // 除地区代码外其余字段必须原样，销售地区字段重点校验。
            var b = before; var a = after
            b.removeValue(forKey: GEKeys.regionCode)
            a.removeValue(forKey: GEKeys.regionCode)
            guard (b as NSDictionary).isEqual(to: a) else {
                throw GEError.message("校验失败：地区代码以外的字段发生了变化，已回滚。")
            }
            guard after[GEKeys.regionCode] as? String == code else {
                throw GEError.message("校验失败：地区代码未写入目标值，已回滚。")
            }
        }
    }

    /// 从备份恢复地区代码：同样只写地区代码字段，不整表还原，
    /// 避免把销售地区等其他字段一并改回去。
    func restoreRegionCode(from backup: GEBackup) async {
        guard let code = backup.regionCode, !code.isEmpty else {
            errorMessage = "这份备份里没有地区代码，无法恢复。"
            return
        }
        await applyRegionCode(code)
    }

    func manualBackup() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let url = try await Task.detached(priority: .userInitiated) {
                let snapshot = try Self.readDevice()
                return try Self.saveBackup(snapshot.data)
            }.value
            status = "已备份到 \(url.lastPathComponent)。"
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
        reloadBackups()
    }

    func editField(key: String, kind: GEValueKind, text: String) async {
        guard key != GEKeys.regionInfo, key != GEKeys.legacyRegionInfo else {
            errorMessage = "销售地区字段按定案锁定，不修改。"
            return
        }
        do {
            let value = try kind.parse(text)
            await write(reason: "字段 \(key)") { extra in
                extra[key] = value
            } verify: { before, after in
                var b = before; var a = after
                b.removeValue(forKey: key)
                a.removeValue(forKey: key)
                guard (b as NSDictionary).isEqual(to: a) else {
                    throw GEError.message("校验失败：目标字段以外的字段发生了变化，已回滚。")
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteField(key: String) async {
        guard key != GEKeys.regionInfo, key != GEKeys.legacyRegionInfo else {
            errorMessage = "销售地区字段按定案锁定，不修改。"
            return
        }
        await write(reason: "删除字段 \(key)") { extra in
            extra.removeValue(forKey: key)
        } verify: { before, after in
            var b = before; var a = after
            b.removeValue(forKey: key)
            a.removeValue(forKey: key)
            guard (b as NSDictionary).isEqual(to: a) else {
                throw GEError.message("校验失败：目标字段以外的字段发生了变化，已回滚。")
            }
        }
    }

    private func write(reason: String,
                       mutate: @escaping @Sendable (inout [String: Any]) -> Void,
                       verify: @escaping @Sendable ([String: Any], [String: Any]) throws -> Void) async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let result = try await Task.detached(priority: .userInitiated) {
                try Self.writeDevice(mutate: mutate, verify: verify)
            }.value
            apply(result.snapshot)
            needsRespring = true
            status = "\(reason) 已写入。写入前备份：\(result.backup.lastPathComponent)。注销（respring）或重启后生效。"
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
            status = "\(reason) 未完成。"
        }
        reloadBackups()
    }

    private func apply(_ snapshot: GESnapshot) {
        extra = snapshot.extra
        currentCode = snapshot.extra[GEKeys.regionCode] as? String
        salesInfo = (snapshot.extra[GEKeys.regionInfo] as? String)
            ?? (snapshot.extra[GEKeys.legacyRegionInfo] as? String)
    }

    private func reloadBackups() {
        backups = Self.listBackups()
    }

    // MARK: 设备读写（后台线程）

    struct GESnapshot: @unchecked Sendable {
        let data: Data
        let extra: [String: Any]
    }

    private struct GEWriteResult: @unchecked Sendable {
        let snapshot: GESnapshot
        let backup: URL
    }

    private nonisolated static func withAccess<T>(_ body: () throws -> T) throws -> T {
        #if targetEnvironment(simulator)
        throw GEError.message("模拟器无法访问设备 MobileGestalt。")
        #else
        let directory = (GEKeys.devicePath as NSString).deletingLastPathComponent
        let groups = GXEntitlementsReader.usableAppGroups()
        guard !groups.isEmpty else {
            throw GEError.message("当前签名没有可用的 App Group，无法使用 worse_query 通道。请用带 App Group 的证书重签。")
        }
        var lastHandle: Int64 = -1
        for group in groups {
            for alt in [false, true] {
                let handle = worse_query(directory, group, alt, false)
                if handle >= 0 {
                    defer { worse_query_release(handle) }
                    return try body()
                }
                lastHandle = handle
            }
        }
        throw GEError.message("MobileGestalt 访问被拒绝（worse_query 返回 \(lastHandle)）。请确认系统版本与 App Group 签名。")
        #endif
    }

    private nonisolated static func parse(_ data: Data) throws -> GESnapshot {
        guard let root = try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let extra = root["CacheExtra"] as? [String: Any] else {
            throw GEError.message("MobileGestalt.plist 结构异常（缺少 CacheExtra），未做任何修改。")
        }
        return GESnapshot(data: data, extra: extra)
    }

    private nonisolated static func readDevice() throws -> GESnapshot {
        try withAccess {
            try parse(Data(contentsOf: URL(fileURLWithPath: GEKeys.devicePath)))
        }
    }

    private nonisolated static var backupDirectory: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return support.appendingPathComponent("GestaltEdit/Backups", isDirectory: true)
    }

    private nonisolated static func saveBackup(_ data: Data) throws -> URL {
        let directory = backupDirectory
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss-SSS"
        let url = directory.appendingPathComponent("MobileGestalt-\(formatter.string(from: Date())).plist")
        try data.write(to: url, options: .atomic)
        guard try Data(contentsOf: url) == data else {
            throw GEError.message("备份校验失败，未开始写入。")
        }
        return url
    }

    private nonisolated static func listBackups() -> [GEBackup] {
        let directory = backupDirectory
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.contentModificationDateKey]) else { return [] }
        return urls.filter { $0.pathExtension == "plist" }
            .map { url -> GEBackup in
                let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
                    .contentModificationDate ?? .distantPast
                var code: String?
                if let data = try? Data(contentsOf: url),
                   let root = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
                   let extra = root["CacheExtra"] as? [String: Any] {
                    code = extra[GEKeys.regionCode] as? String
                }
                return GEBackup(id: url.lastPathComponent, url: url, date: date, regionCode: code)
            }
            .sorted { $0.date > $1.date }
    }

    /// 写入前自动备份 → 只改 mutate 触及的字段 → 写后重读校验；
    /// 校验失败用备份原样回滚。
    private nonisolated static func writeDevice(
        mutate: @Sendable (inout [String: Any]) -> Void,
        verify: @Sendable ([String: Any], [String: Any]) throws -> Void
    ) throws -> GEWriteResult {
        try withAccess {
            let deviceURL = URL(fileURLWithPath: GEKeys.devicePath)
            let originalData = try Data(contentsOf: deviceURL)
            let before = try parse(originalData)
            let backup = try saveBackup(originalData)

            guard var root = try PropertyListSerialization.propertyList(from: originalData, options: [], format: nil) as? [String: Any] else {
                throw GEError.message("MobileGestalt.plist 结构异常，未做任何修改。")
            }
            var extra = before.extra
            mutate(&extra)
            root["CacheExtra"] = extra
            guard PropertyListSerialization.propertyList(root, isValidFor: .binary) else {
                throw GEError.message("修改后的文档不是合法 plist，未写入。")
            }
            let encoded = try PropertyListSerialization.data(fromPropertyList: root, format: .binary, options: 0)
            try encoded.write(to: deviceURL)

            do {
                let after = try parse(Data(contentsOf: deviceURL))
                try verify(before.extra, after.extra)
                return GEWriteResult(snapshot: after, backup: backup)
            } catch {
                // 回滚到写入前原样；回滚本身失败也要把原错误报出来。
                try? originalData.write(to: deviceURL)
                throw error
            }
        }
    }
}

// MARK: - 值类型

enum GEValueKind: String, CaseIterable, Identifiable {
    case string = "字符串"
    case boolean = "布尔"
    case integer = "整数"
    case real = "小数"
    case other = "其他（只读）"
    var id: String { rawValue }

    static func detect(_ value: Any) -> GEValueKind {
        if value is String { return .string }
        if let number = value as? NSNumber {
            if CFGetTypeID(number) == CFBooleanGetTypeID() { return .boolean }
            return CFNumberIsFloatType(unsafeBitCast(number, to: CFNumber.self)) ? .real : .integer
        }
        return .other
    }

    func text(for value: Any) -> String {
        switch self {
        case .boolean: return (value as? NSNumber)?.boolValue == true ? "true" : "false"
        case .other:
            if let data = value as? Data { return "Data（\(data.count) 字节）" }
            if let array = value as? [Any] { return "Array（\(array.count) 项）" }
            if let dict = value as? [String: Any] { return "Dictionary（\(dict.count) 项）" }
            return String(describing: value)
        default: return String(describing: value)
        }
    }

    func parse(_ text: String) throws -> Any {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch self {
        case .string: return text
        case .boolean:
            switch trimmed.lowercased() {
            case "true", "1": return NSNumber(value: true)
            case "false", "0": return NSNumber(value: false)
            default: throw GEError.message("布尔值请填 true 或 false。")
            }
        case .integer:
            if let value = Int64(trimmed) { return NSNumber(value: value) }
            if let value = UInt64(trimmed) { return NSNumber(value: value) }
            throw GEError.message("请输入合法整数。")
        case .real:
            guard let value = Double(trimmed), value.isFinite else {
                throw GEError.message("请输入合法小数。")
            }
            return NSNumber(value: value)
        case .other:
            throw GEError.message("该类型不支持在此编辑。")
        }
    }
}

// MARK: - 界面

struct GestaltEditTool: View {
    @EnvironmentObject private var model: AppModel
    @StateObject private var store = GestaltEditModel()
    @State private var selectedPreset = "LL"
    @State private var customCode = ""
    @State private var confirmCode: String?
    @State private var searchText = ""

    private var targetCode: String {
        let custom = customCode.trimmingCharacters(in: .whitespacesAndNewlines)
        return custom.isEmpty ? selectedPreset : custom.uppercased()
    }

    var body: some View {
        List {
            // 最醒目：地区代码一键修改（只改地区代码，不改销售地区）
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("地区代码")
                        .font(.headline)
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(store.currentCode ?? "—")
                            .font(.system(size: 40, weight: .bold, design: .rounded))
                        Text("当前值")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Text("字段 CacheExtra[\"\(GEKeys.regionCode)\"]，只写这一项。销售地区\(store.salesInfo.map { "（当前 \($0)）" } ?? "")不会被修改、不会联动。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                .eyeCareRow()

                Picker("常用地区码", selection: $selectedPreset) {
                    ForEach(GERegionPreset.all) { preset in
                        Text("\(preset.title) · \(preset.code)").tag(preset.id)
                    }
                }
                .eyeCareRow()

                TextField("自定义地区码（留空用上方选择）", text: $customCode)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .eyeCareRow()

                Button {
                    confirmCode = targetCode
                } label: {
                    Label("一键写入地区代码 \(targetCode)", systemImage: "globe")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(store.isBusy)
                .eyeCareRow()

                Text("写入前自动备份当前 MobileGestalt.plist 并校验；写后重读校验其余字段（含销售地区）未被改动，异常自动回滚。写入后注销（respring）或重启生效。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .eyeCareRow()

                if store.needsRespring {
                    Button {
                        model.respring()
                    } label: {
                        Label("立即注销生效", systemImage: "arrow.clockwise")
                    }
                    .eyeCareRow()
                }
            } header: {
                Text("地区代码（一键）")
            }

            Section("备份") {
                Button {
                    Task { await store.manualBackup() }
                } label: {
                    Label("立即备份当前 MobileGestalt", systemImage: "externaldrive.badge.timemachine")
                }
                .disabled(store.isBusy)
                .eyeCareRow()

                if store.backups.isEmpty {
                    Text("暂无备份。每次写入前都会自动备份一份。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .eyeCareRow()
                }
                ForEach(store.backups) { backup in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(backup.date.formatted(date: .abbreviated, time: .standard))
                            Text("地区代码 \(backup.regionCode ?? "—")")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("恢复该地区代码") {
                            Task { await store.restoreRegionCode(from: backup) }
                        }
                        .disabled(store.isBusy || backup.regionCode == nil)
                    }
                    .eyeCareRow()
                }
            }

            // 次要：其余字段编辑
            Section("字段编辑（次要）") {
                TextField("搜索字段名", text: $searchText)
                    .autocorrectionDisabled()
                    .eyeCareRow()
                NavigationLink {
                    GEFieldEditor(store: store, key: nil)
                } label: {
                    Label("新增字段", systemImage: "plus.circle")
                }
                .eyeCareRow()
                ForEach(filteredKeys, id: \.self) { key in
                    NavigationLink {
                        GEFieldEditor(store: store, key: key)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(key)
                                .font(.callout)
                                .lineLimit(1)
                            if let value = store.extra[key] {
                                Text(GEValueKind.detect(value).text(for: value))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .eyeCareRow()
                }
            }

            Section("状态") {
                Text(store.status)
                    .font(.footnote)
                    .eyeCareRow()
                if let error = store.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .eyeCareRow()
                }
                Button {
                    Task { await store.load() }
                } label: {
                    Label(store.isBusy ? "处理中…" : "重新读取", systemImage: "arrow.clockwise")
                }
                .disabled(store.isBusy)
                .eyeCareRow()
            }
        }
        .navigationTitle("MobileGestalt（GestaltEdit）")
        .navigationBarTitleDisplayMode(.inline)
        .eyeCareList()
        .task { await store.load() }
        .confirmationDialog(
            "只写入地区代码 \(confirmCode ?? "")？",
            isPresented: Binding(get: { confirmCode != nil }, set: { if !$0 { confirmCode = nil } }),
            titleVisibility: .visible
        ) {
            Button("写入（先备份）") {
                if let code = confirmCode {
                    Task { await store.applyRegionCode(code) }
                }
                confirmCode = nil
            }
            Button("取消", role: .cancel) { confirmCode = nil }
        } message: {
            Text("只改地区代码字段，销售地区不改、不联动。写入前自动备份，注销或重启后生效。")
        }
    }

    private var filteredKeys: [String] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return store.sortedKeys }
        return store.sortedKeys.filter { $0.localizedCaseInsensitiveContains(query) }
    }
}

private struct GEFieldEditor: View {
    @ObservedObject var store: GestaltEditModel
    let key: String?
    @Environment(\.dismiss) private var dismiss
    @State private var keyText = ""
    @State private var kind: GEValueKind = .string
    @State private var valueText = ""
    @State private var confirmDelete = false

    var body: some View {
        List {
            Section("字段") {
                if let key {
                    LabeledContent("字段名", value: key)
                        .eyeCareRow()
                } else {
                    TextField("字段名", text: $keyText)
                        .autocorrectionDisabled()
                        .eyeCareRow()
                }
                Picker("类型", selection: $kind) {
                    ForEach(GEValueKind.allCases.filter { $0 != .other }) { kind in
                        Text(kind.rawValue).tag(kind)
                    }
                }
                .eyeCareRow()
                TextField("值", text: $valueText)
                    .autocorrectionDisabled()
                    .eyeCareRow()
                if key == GEKeys.regionInfo || key == GEKeys.legacyRegionInfo {
                    Text("这是销售地区字段，按定案只读锁定：不改、不联动。改地区请用上一页的「地区代码（一键）」。")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                        .eyeCareRow()
                }
            }
            Section {
                Button("保存（先备份）") {
                    let targetKey = key ?? keyText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !targetKey.isEmpty else { return }
                    Task {
                        await store.editField(key: targetKey, kind: kind, text: valueText)
                        if store.errorMessage == nil { dismiss() }
                    }
                }
                .disabled(store.isBusy || key == GEKeys.regionInfo || key == GEKeys.legacyRegionInfo)
                .eyeCareRow()
                if key != nil {
                    Button("删除此字段", role: .destructive) { confirmDelete = true }
                        .disabled(store.isBusy || key == GEKeys.regionInfo || key == GEKeys.legacyRegionInfo)
                        .eyeCareRow()
                }
            }
        }
        .navigationTitle(key == nil ? "新增字段" : "编辑字段")
        .navigationBarTitleDisplayMode(.inline)
        .eyeCareList()
        .onAppear {
            if let key, let value = store.extra[key] {
                kind = GEValueKind.detect(value)
                if kind == .other { kind = .string }
                valueText = GEValueKind.detect(value).text(for: value)
            }
        }
        .confirmationDialog("删除此字段？", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("删除（先备份）", role: .destructive) {
                if let key {
                    Task {
                        await store.deleteField(key: key)
                        if store.errorMessage == nil { dismiss() }
                    }
                }
            }
            Button("取消", role: .cancel) {}
        }
    }
}
