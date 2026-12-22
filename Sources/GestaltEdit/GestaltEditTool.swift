// SPDX-License-Identifier: GPL-3.0-only
//
//  GestaltEditTool.swift
//  MobileGestalt 完整版：灵动岛（置顶）+ 调整预设开关 + 应用/还原调整 +
//  注销 + PosterBoard + 恢复（备份）+ 地区代码一键 + 字段编辑。
//
//  说明：GestaltEdit（frs0n/GestaltEdit，GPL-3.0）上游源码未复制，
//  本页为 Dimension 自写实现，预设字段为公开的 MobileGestalt
//  CacheExtra 能力键（PoomSmart/MGKeys 映射）。沙盒访问：调整开关/
//  PosterBoard/字段/地区代码走 worse_query 原通道；顶部灵动岛卡
//  单独走 Gester 逃逸引擎（sasobhabha/Gester，MIT，Sources/Gester，
//  仅保留灵动岛功能），写入后注销生效。
//  署名只在 Dimension 关于页 Credits 与 THIRD_PARTY_NOTICES.md，
//  本页不带开发者区（无社交链接/打赏/Placard）。
//
//  定案保留：地区代码只写 CacheExtra["h63QSdBCiT/z0WU6rdQv6Q"]，
//  销售地区字段 "zHeENZu+wbg7PUprwNwBWg" 与旧字段
//  "yK+xavymRGZ3xWc1tb8XDg" 不写、不联动，任何写入后都校验。
//
//  灵动岛字段核准：支持标记 CacheExtra["YlEtTtHlNesRBMal1CqRaA"]=1，
//  布局为 Artwork 字典 CacheExtra["oPeik/9e8lQWMszEjbPzng"]
//  内的 ArtworkDeviceSubType（2556/2796/2622/2868/2736 等）。
//

import SwiftUI
import CoreFoundation
import UniformTypeIdentifiers
import ZIPFoundation

// MARK: - 字段与预设

enum GEKeys {
    static let devicePath = "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/com.apple.MobileGestalt.plist"
    static let regionCode = "h63QSdBCiT/z0WU6rdQv6Q"
    static let regionInfo = "zHeENZu+wbg7PUprwNwBWg"
    static let legacyRegionInfo = "yK+xavymRGZ3xWc1tb8XDg"
    /// 灵动岛支持标记。
    static let dynamicIsland = "YlEtTtHlNesRBMal1CqRaA"
    /// Artwork 字典（内含 ArtworkDeviceSubType 布局）。
    static let artwork = "oPeik/9e8lQWMszEjbPzng"
}

enum GEValue: Sendable {
    case int(Int)
    case ints([Int])
    var plistValue: Any {
        switch self {
        case .int(let value): return NSNumber(value: value)
        case .ints(let values): return values.map { NSNumber(value: $0) }
        }
    }
    func matches(_ value: Any?) -> Bool {
        guard let value else { return false }
        return (plistValue as? NSObject)?.isEqual(value as? NSObject) == true
            || (plistValue as? NSArray)?.isEqual(to: value as? [Any] ?? []) == true
    }
}

struct GEPreset: Identifiable, Sendable {
    let id: String
    let title: String
    let detail: String
    let values: [String: GEValue]
    var risky = false
}

enum GEPresets {
    /// 显示类（灵动岛单独置顶，不在此列）。
    static let display: [GEPreset] = [
        .init(id: "aod", title: "全天候显示", detail: "不支持的机型可能增加烧屏风险",
              values: ["2OOJf1VhaM7NxfRok3HbWQ": .int(1), "j8/Omm6s1lsmTDFsXjsBfA": .int(1)], risky: true),
        .init(id: "aodVibrancy", title: "全天候显示鲜艳度", detail: "全天候显示渲染异常时开启",
              values: ["ykpu7qyhqFweVMKtxNylWA": .int(1)]),
        .init(id: "aodBright", title: "高亮全天候显示", detail: "受支持屏幕可更高亮度，耗电与烧屏风险增加",
              values: ["7brdL5xrEUWnlF9C0kdg5A": .int(1)], risky: true),
        .init(id: "aodFlipbook", title: "全天候小组件", detail: "声明息屏翻页小组件支持",
              values: ["aoJSd/MXk7M40NgXTM6x+g": .int(1)]),
        .init(id: "hdrPhotos", title: "HDR 照片", detail: "声明 HDR 照片显示支持",
              values: ["a1r7npIrhXsZ7SmKRKC1eA": .int(1)]),
        .init(id: "parallax", title: "关闭壁纸视差", detail: "壁纸不再随设备移动",
              values: ["UIParallaxCapability": .int(0)]),
        .init(id: "glassLowPower", title: "液态玻璃低功耗渲染", detail: "iOS 26+ 液态玻璃低性能模式",
              values: ["SAGvsp6O6kAQ4fEfDJpC4Q": .int(1)]),
    ]
    static let hardware: [GEPreset] = [
        .init(id: "bootChime", title: "开机提示音", detail: "开机与关机提示音能力",
              values: ["QHxt+hGLaBPbQJbXiUJX3w": .int(1)]),
        .init(id: "chargeLimit", title: "80% 充电上限", detail: "显示充电上限设置，实际限制取决于硬件",
              values: ["37NVydb//GP/GrhuTN+exg": .int(1)]),
        .init(id: "tapToWake", title: "轻点唤醒", detail: "主要用于 iPhone SE 等默认不支持的机型",
              values: ["yZf3GTRMGTuwSV/lD7Cagw": .int(1)]),
        .init(id: "collisionSOS", title: "车祸检测", detail: "SOS 设置中显示车祸检测",
              values: ["HCzWusHQwZDea6nNhaKndw": .int(1)]),
    ]
    static let settings: [GEPreset] = [
        .init(id: "actionButton", title: "操作按钮", detail: "显示操作按钮设置页",
              values: ["cT44WE1EohiwRzhsZ8xEsw": .int(1)]),
        .init(id: "cameraControl", title: "相机控制", detail: "显示相机控制设置与相关能力",
              values: ["CwvKxM2cEogD3p+HYgaW0Q": .int(1), "oOV1jhJbdV3AddkcCg0AEA": .int(1)]),
        .init(id: "pencil", title: "Apple Pencil", detail: "显示 Apple Pencil 设置页",
              values: ["yhHcB0iH0d1XzPO/CFd3ow": .int(1)]),
        .init(id: "pwm", title: "PWM 调光设置", detail: "声明 PWM 最大化支持，不改变物理屏幕",
              values: ["6IejgN+1Fmu5/QrZFOIeNw": .int(1)]),
        .init(id: "displayPort", title: "DisplayPort 输出", detail: "仍需兼容接口、转接头与显示器",
              values: ["CoWnN4xo783YGn4wLrUatA": .int(1)]),
    ]
    static let audio: [GEPreset] = [
        .init(id: "audioMix", title: "音频混音", detail: "声明音频混音支持",
              values: ["aVL5GE3tx0LSCI/ErfrJGA": .int(1)]),
        .init(id: "spatialFaceTime", title: "FaceTime 空间音频", detail: "声明 FaceTime 空间音频播放",
              values: ["/EVOCjM/Nmb2roP5ebtEFA": .int(1)]),
    ]
    static let ipad: [GEPreset] = [
        .init(id: "stageManager", title: "台前调度", detail: "标记设备支持台前调度",
              values: ["qeaj75wk3HF4DwQ8qbIi7g": .int(1)]),
        .init(id: "ipadApps", title: "允许 iPad 应用", detail: "iPhone 上启用 iPad 应用兼容类型",
              values: ["9MZ5AdH43csAUajl/dU+IQ": .ints([1, 2])]),
    ]
    static let internalFeatures: [GEPreset] = [
        .init(id: "internalInstall", title: "Apple 内部安装", detail: "启用 Metal HUD 等内部能力，部分服务可能异常",
              values: ["EqrsVvjcYDdxHBiQmGhAWw": .int(1)], risky: true),
        .init(id: "internalSettings", title: "内部设置包", detail: "声明内部设置包，不安装缺失的内部组件",
              values: ["Oji6HRoPi7rH7HPdWVakuw": .int(1)], risky: true),
        .init(id: "internalStorage", title: "内部存储视图", detail: "存储设置显示内部文件，部分 iPad 风险高",
              values: ["LBJfwOEzExRxzlAnSuI7eg": .int(1)], risky: true),
        .init(id: "srd", title: "安全研究设备模式", detail: "标记为 Security Research Device",
              values: ["XYlJKKkj2hztRP1NWWnhlw": .int(1)], risky: true),
    ]
    static var all: [GEPreset] { display + hardware + settings + audio + ipad + internalFeatures }
}

struct GEIslandLayout: Identifiable, Hashable {
    let subtype: Int
    let title: String
    var id: Int { subtype }
    static let all: [GEIslandLayout] = [
        .init(subtype: 2972, title: "iPhone 17 / 18 (2972)"),
        .init(subtype: 0, title: "不改布局（只开能力）"),
        .init(subtype: 2556, title: "iPhone 14 Pro"),
        .init(subtype: 2796, title: "iPhone 14 Pro Max"),
        .init(subtype: 2976, title: "iPhone 15 Pro Max / 17"),
        .init(subtype: 2622, title: "iPhone 16 Pro"),
        .init(subtype: 2868, title: "iPhone 16 Pro Max"),
        .init(subtype: 2736, title: "iPhone Air"),
        .init(subtype: 2436, title: "iPhone X 手势（SE）"),
    ]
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
    @Published private(set) var status = "尚未读取。点「重新读取」获取当前状态。"
    @Published var errorMessage: String?
    @Published private(set) var needsRespring = false
    /// 暂存开关（点「应用调整」才写入）。
    @Published var staged: [String: Bool] = [:]
    @Published var islandStaged = false
    @Published var islandLayout = 2972
    @Published private(set) var hasOriginals = false

    var sortedKeys: [String] { extra.keys.sorted() }
    var currentSubtype: Int? {
        (extra[GEKeys.artwork] as? [String: Any])?["ArtworkDeviceSubType"] as? Int
            ?? ((extra[GEKeys.artwork] as? [String: Any])?["ArtworkDeviceSubType"] as? NSNumber)?.intValue
    }
    var islandOnDevice: Bool {
        (extra[GEKeys.dynamicIsland] as? NSNumber)?.intValue == 1
    }
    func presetOnDevice(_ preset: GEPreset) -> Bool {
        preset.values.allSatisfy { $0.value.matches(extra[$0.key]) }
    }
    /// 待写入的调整开关数（灵动岛走 Gester 通道单独应用，不计入）。
    var dirtyCount: Int {
        GEPresets.all.filter { (staged[$0.id] ?? presetOnDevice($0)) != presetOnDevice($0) }.count
    }
    var islandDirty: Bool {
        islandStaged != islandOnDevice
            || (islandStaged && islandLayout != 0 && islandLayout != currentSubtype)
    }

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
        hasOriginals = Self.loadOriginals() != nil
    }

    private func syncStaged() {
        staged = Dictionary(uniqueKeysWithValues: GEPresets.all.map { ($0.id, presetOnDevice($0)) })
        islandStaged = islandOnDevice
        islandLayout = 2972
    }

    /// 应用调整：暂存开关一次写入。开启写预设值（先记录原值），
    /// 关闭恢复记录的原值（原本不存在的字段删除）。
    func applyAdjustments() async {
        let enabling = GEPresets.all.filter { (staged[$0.id] ?? false) && !presetOnDevice($0) }
        let disabling = GEPresets.all.filter { !(staged[$0.id] ?? false) && presetOnDevice($0) }
        guard !enabling.isEmpty || !disabling.isEmpty else {
            status = "没有待应用的调整。"
            return
        }
        var originals = Self.loadOriginals() ?? GEOriginals(values: [:], absent: [])
        // 记录将要覆盖字段的原值（只记第一次，保留最初状态供还原）。
        func record(_ key: String) {
            guard originals.values[key] == nil, !originals.absent.contains(key) else { return }
            if let value = extra[key] { originals.values[key] = value }
            else { originals.absent.append(key) }
        }
        for preset in enabling { preset.values.keys.forEach(record) }
        let restore = originals
        var touched = Set<String>()
        for preset in enabling + disabling { touched.formUnion(preset.values.keys) }
        await write(reason: "应用调整（\(enabling.count + disabling.count) 项）",
                    touched: touched) { extra in
            for preset in enabling {
                for (key, value) in preset.values { extra[key] = value.plistValue }
            }
            for preset in disabling {
                for key in preset.values.keys {
                    if let value = restore.values[key] { extra[key] = value }
                    else { extra.removeValue(forKey: key) }
                }
            }
        }
        if errorMessage == nil {
            Self.saveOriginals(originals)
            hasOriginals = true
        }
    }

    /// 灵动岛经 Gester 通道单独写入（开/关 + 布局），写后注销生效。
    /// 写入前记录原值进 originals（供「还原调整」经原通道恢复），
    /// Gester 首次读取还会自动留 OriginalGestalt.plist 原始备份。
    func applyIslandViaGester() async {
        guard !isBusy else { return }
        var originals = Self.loadOriginals() ?? GEOriginals(values: [:], absent: [])
        for key in [GEKeys.dynamicIsland, GEKeys.artwork] {
            guard originals.values[key] == nil, !originals.absent.contains(key) else { continue }
            if let value = extra[key] { originals.values[key] = value }
            else { originals.absent.append(key) }
        }
        isBusy = true
        defer { isBusy = false }
        do {
            let on = islandStaged
            let layout = islandLayout
            let result = try await Task.detached(priority: .userInitiated) {
                try GesterIsland.apply(on: on, layout: layout)
            }.value
            Self.saveOriginals(originals)
            hasOriginals = true
            needsRespring = true
            let onText = result.islandOn ? "开启" : "关闭"
            let layoutText = result.subtype.map { "，布局 \($0)" } ?? ""
            status = "灵动岛已通过 Gester 通道\(onText)\(layoutText)。注销（respring）或重启后生效。"
            errorMessage = nil
            // 经原通道重读刷新卡面状态（失败不覆盖上面的成功状态）。
            if let snapshot = try? await Task.detached(priority: .userInitiated) {
                try Self.readDevice()
            }.value {
                apply(snapshot)
            }
        } catch {
            errorMessage = error.localizedDescription
            status = "灵动岛写入未完成（Gester 通道）。"
        }
        reloadBackups()
    }

    /// 还原调整：把记录过的字段全部恢复到第一次修改前。
    func revertAdjustments() async {
        guard let originals = Self.loadOriginals() else {
            errorMessage = "没有调整记录，无可还原。可用「恢复」区的备份恢复地区代码。"
            return
        }
        let touched = Set(originals.values.keys).union(originals.absent)
        await write(reason: "还原调整", touched: touched) { extra in
            for (key, value) in originals.values { extra[key] = value }
            for key in originals.absent { extra.removeValue(forKey: key) }
        }
        if errorMessage == nil {
            Self.saveOriginals(nil)
            hasOriginals = false
        }
    }

    func applyRegionCode(_ rawCode: String) async {
        let code = rawCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !code.isEmpty else { errorMessage = "地区代码不能为空。"; return }
        await write(reason: "地区代码 → \(code)", touched: [GEKeys.regionCode]) { extra in
            extra[GEKeys.regionCode] = code
        } verifyExtra: { after in
            guard after[GEKeys.regionCode] as? String == code else {
                throw GEError.message("校验失败：地区代码未写入目标值，已回滚。")
            }
        }
    }

    func restoreRegionCode(from backup: GEBackup) async {
        guard let code = backup.regionCode, !code.isEmpty else {
            errorMessage = "这份备份里没有地区代码，无法恢复。"
            return
        }
        await applyRegionCode(code)
    }

    /// 整表恢复备份（恢复区）：写回备份文件全部内容，写入前先备份当前。
    func restoreWholeBackup(_ backup: GEBackup) async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let snapshot = try await Task.detached(priority: .userInitiated) {
                try Self.restoreWhole(from: backup.url)
            }.value
            apply(snapshot)
            needsRespring = true
            status = "已整表恢复 \(backup.url.lastPathComponent)。注销或重启后生效。"
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
        reloadBackups()
    }

    func manualBackup() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let url = try await Task.detached(priority: .userInitiated) {
                try Self.saveBackup(Self.readDevice().data)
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
            await write(reason: "字段 \(key)", touched: [key]) { extra in extra[key] = value }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteField(key: String) async {
        guard key != GEKeys.regionInfo, key != GEKeys.legacyRegionInfo else {
            errorMessage = "销售地区字段按定案锁定，不修改。"
            return
        }
        await write(reason: "删除字段 \(key)", touched: [key]) { extra in
            extra.removeValue(forKey: key)
        }
    }

    private func write(reason: String, touched: Set<String>,
                       mutate: @escaping @Sendable (inout [String: Any]) -> Void,
                       verifyExtra: @escaping @Sendable ([String: Any]) throws -> Void = { _ in }) async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let result = try await Task.detached(priority: .userInitiated) {
                try Self.writeDevice(touched: touched, mutate: mutate, verifyExtra: verifyExtra)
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
        syncStaged()
    }

    private func reloadBackups() { backups = Self.listBackups() }

    // MARK: 原值记录

    struct GEOriginals: @unchecked Sendable {
        var values: [String: Any]
        var absent: [String]
    }

    private nonisolated static var originalsURL: URL {
        backupDirectory.appendingPathComponent("originals.plist")
    }

    private nonisolated static func loadOriginals() -> GEOriginals? {
        guard let data = try? Data(contentsOf: originalsURL),
              let root = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any]
        else { return nil }
        return GEOriginals(values: root["values"] as? [String: Any] ?? [:],
                           absent: root["absent"] as? [String] ?? [])
    }

    private nonisolated static func saveOriginals(_ originals: GEOriginals?) {
        guard let originals else {
            try? FileManager.default.removeItem(at: originalsURL)
            return
        }
        try? FileManager.default.createDirectory(at: backupDirectory, withIntermediateDirectories: true)
        if let data = try? PropertyListSerialization.data(
            fromPropertyList: ["values": originals.values, "absent": originals.absent],
            format: .binary, options: 0) {
            try? data.write(to: originalsURL, options: .atomic)
        }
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

    nonisolated static func withAccess<T>(directory: String, _ body: () throws -> T) throws -> T {
        #if targetEnvironment(simulator)
        throw GEError.message("模拟器无法访问设备系统容器。")
        #else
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
        throw GEError.message("系统容器访问被拒绝（worse_query 返回 \(lastHandle)）。请确认系统版本与 App Group 签名。")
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
        try withAccess(directory: (GEKeys.devicePath as NSString).deletingLastPathComponent) {
            try parse(Data(contentsOf: URL(fileURLWithPath: GEKeys.devicePath)))
        }
    }

    nonisolated static var backupDirectory: URL {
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
        return urls.filter { $0.pathExtension == "plist" && $0.lastPathComponent != "originals.plist" }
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

    private nonisolated static func restoreWhole(from backupURL: URL) throws -> GESnapshot {
        let backupData = try Data(contentsOf: backupURL)
        _ = try parse(backupData)
        return try withAccess(directory: (GEKeys.devicePath as NSString).deletingLastPathComponent) {
            let deviceURL = URL(fileURLWithPath: GEKeys.devicePath)
            _ = try saveBackup(Data(contentsOf: deviceURL))
            try backupData.write(to: deviceURL)
            return try parse(Data(contentsOf: deviceURL))
        }
    }

    /// 写入前自动备份 → 只改 touched 字段 → 写后重读校验其余字段
    /// （含销售地区）未变；校验失败用备份原样回滚。
    private nonisolated static func writeDevice(
        touched: Set<String>,
        mutate: @Sendable (inout [String: Any]) -> Void,
        verifyExtra: @Sendable ([String: Any]) throws -> Void
    ) throws -> GEWriteResult {
        try withAccess(directory: (GEKeys.devicePath as NSString).deletingLastPathComponent) {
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
                var b = before.extra
                var a = after.extra
                for key in touched { b.removeValue(forKey: key); a.removeValue(forKey: key) }
                guard (b as NSDictionary).isEqual(to: a) else {
                    throw GEError.message("校验失败：目标以外的字段发生了变化，已回滚。")
                }
                guard (before.extra[GEKeys.regionInfo] as? NSObject)?.isEqual(after.extra[GEKeys.regionInfo] as? NSObject) ?? (before.extra[GEKeys.regionInfo] == nil && after.extra[GEKeys.regionInfo] == nil),
                      (before.extra[GEKeys.legacyRegionInfo] as? NSObject)?.isEqual(after.extra[GEKeys.legacyRegionInfo] as? NSObject) ?? (before.extra[GEKeys.legacyRegionInfo] == nil && after.extra[GEKeys.legacyRegionInfo] == nil)
                else {
                    throw GEError.message("校验失败：销售地区字段发生了变化，已回滚。")
                }
                try verifyExtra(after.extra)
                return GEWriteResult(snapshot: after, backup: backup)
            } catch {
                try? originalData.write(to: deviceURL)
                throw error
            }
        }
    }
}

// MARK: - PosterBoard

@MainActor
final class GEPosterBoardModel: ObservableObject {
    @Published private(set) var isBusy = false
    @Published private(set) var status = "尚未定位 PosterBoard 容器。"
    @Published var errorMessage: String?
    @Published private(set) var containerPath: String?
    @Published private(set) var descriptorCounts: [String: Int] = [:]

    private static let extensions = [
        "com.apple.WallpaperKit.CollectionsPoster",
        "com.apple.PhotosUIPrivate.PhotosPosterProvider",
    ]

    func locate() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let result = try await Task.detached(priority: .userInitiated) {
                try Self.locateContainer()
            }.value
            containerPath = result.path
            descriptorCounts = result.counts
            status = "已定位 PosterBoard 容器，自定义壁纸描述符共 \(result.counts.values.reduce(0, +)) 个。"
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
            status = "定位失败。"
        }
    }

    func importTendies(from url: URL) async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let added = try await Task.detached(priority: .userInitiated) {
                try Self.installTendies(data: data)
            }.value
            status = "已导入 \(added) 个壁纸描述符。注销或重启后在锁屏壁纸库查看。"
            errorMessage = nil
            await locate()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func resetCollections() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let removed = try await Task.detached(priority: .userInitiated) {
                try Self.wipeDescriptors()
            }.value
            status = "已清除 \(removed) 个自定义壁纸描述符，系统将重建壁纸库。注销或重启后生效。"
            errorMessage = nil
            await locate()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: 后台实现

    private struct LocateResult: Sendable {
        let path: String
        let counts: [String: Int]
    }

    private nonisolated static func dataStorePath(container: String) -> String? {
        let base = container + "/Library/Application Support/PRBPosterExtensionDataStore"
        guard let versions = try? FileManager.default.contentsOfDirectory(atPath: base) else { return nil }
        // 取数值最大的版本目录（iOS 17+ 为 61 一类）。
        let version = versions.filter { Int($0) != nil }.max { (Int($0) ?? 0) < (Int($1) ?? 0) }
        guard let version else { return nil }
        return base + "/\(version)/Extensions"
    }

    private nonisolated static func findContainer() throws -> String {
        let root = "/private/var/mobile/Containers/Data/Application"
        return try GestaltEditModel.withAccess(directory: root) {
            let fm = FileManager.default
            guard let entries = try? fm.contentsOfDirectory(atPath: root) else {
                throw GEError.message("无法枚举应用容器。")
            }
            for entry in entries {
                let metadata = "\(root)/\(entry)/.com.apple.mobile_container_manager.metadata.plist"
                guard let data = try? Data(contentsOf: URL(fileURLWithPath: metadata)),
                      let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
                      plist["MCMMetadataIdentifier"] as? String == "com.apple.PosterBoard"
                else { continue }
                return "\(root)/\(entry)"
            }
            throw GEError.message("未找到 PosterBoard 容器（com.apple.PosterBoard）。")
        }
    }

    private nonisolated static func locateContainer() throws -> LocateResult {
        let container = try findContainer()
        return try GestaltEditModel.withAccess(directory: container) {
            var counts: [String: Int] = [:]
            if let extensionsPath = dataStorePath(container: container) {
                for ext in extensions {
                    let dir = "\(extensionsPath)/\(ext)/descriptors"
                    counts[ext] = (try? FileManager.default.contentsOfDirectory(atPath: dir).count) ?? 0
                }
            }
            return LocateResult(path: container, counts: counts)
        }
    }

    /// 解析 .tendies（zip）：descriptor(s)/、video-descriptor/ 与
    /// Container/.../Extensions/<ext>/descriptors/<uuid>/ 三种结构。
    private nonisolated static func installTendies(data: Data) throws -> Int {
        guard let archive = try? Archive(data: data, accessMode: .read, pathEncoding: nil) else {
            throw GEError.message("不是有效的 .tendies / zip 文件。")
        }
        // descriptor 相对路径 -> 目标扩展
        var files: [(entry: Entry, ext: String, relative: String)] = []
        for entry in archive where entry.type == .file && !entry.path.hasPrefix("__MACOSX/") {
            let parts = entry.path.split(separator: "/").map(String.init)
            guard let index = parts.firstIndex(where: {
                ["descriptor", "descriptors", "ordered-descriptor", "ordered-descriptors",
                 "video-descriptor", "video-descriptors"].contains($0.lowercased())
            }), index + 1 < parts.count else { continue }
            let marker = parts[index].lowercased()
            var ext = marker.hasPrefix("video")
                ? "com.apple.PhotosUIPrivate.PhotosPosterProvider"
                : "com.apple.WallpaperKit.CollectionsPoster"
            if index >= 2, parts[index - 2] == "Extensions" {
                ext = parts[index - 1]
            }
            let relative = parts[(index + 1)...].joined(separator: "/")
            files.append((entry, ext, relative))
        }
        guard !files.isEmpty else {
            throw GEError.message("文件里没有找到壁纸描述符（descriptor 目录）。")
        }
        // 先解到临时目录并校验完整，再写入 PosterBoard 容器。
        let staging = FileManager.default.temporaryDirectory
            .appendingPathComponent("GEPoster-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: staging) }
        // 每个原 descriptor 文件夹映射到新 UUID，避免与现有壁纸冲突。
        var folderMap: [String: String] = [:]
        for file in files {
            let folder = String(file.relative.split(separator: "/").first ?? "")
            let mapKey = file.ext + "/" + folder
            if folderMap[mapKey] == nil { folderMap[mapKey] = UUID().uuidString }
            let rest = file.relative.dropFirst(folder.count)
            let destination = staging.appendingPathComponent(file.ext)
                .appendingPathComponent(folderMap[mapKey]! + String(rest))
            try FileManager.default.createDirectory(
                at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            var bytes = Data()
            _ = try archive.extract(file.entry) { bytes.append($0) }
            try bytes.write(to: destination)
        }
        let container = try findContainer()
        return try GestaltEditModel.withAccess(directory: container) {
            guard let extensionsPath = dataStorePath(container: container) else {
                throw GEError.message("PosterBoard 数据目录不存在（PRBPosterExtensionDataStore）。")
            }
            var added = 0
            for ext in Set(files.map(\.ext)) {
                let source = staging.appendingPathComponent(ext)
                guard let folders = try? FileManager.default.contentsOfDirectory(atPath: source.path) else { continue }
                let target = "\(extensionsPath)/\(ext)/descriptors"
                try FileManager.default.createDirectory(atPath: target, withIntermediateDirectories: true)
                for folder in folders {
                    try FileManager.default.copyItem(
                        atPath: source.appendingPathComponent(folder).path,
                        toPath: "\(target)/\(folder)")
                    added += 1
                }
            }
            return added
        }
    }

    private nonisolated static func wipeDescriptors() throws -> Int {
        let container = try findContainer()
        return try GestaltEditModel.withAccess(directory: container) {
            guard let extensionsPath = dataStorePath(container: container) else { return 0 }
            var removed = 0
            for ext in extensions {
                let dir = "\(extensionsPath)/\(ext)/descriptors"
                guard let entries = try? FileManager.default.contentsOfDirectory(atPath: dir) else { continue }
                for entry in entries {
                    try FileManager.default.removeItem(atPath: "\(dir)/\(entry)")
                    removed += 1
                }
            }
            return removed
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
    @StateObject private var store = GestaltEditModel()
    @StateObject private var poster = GEPosterBoardModel()

    var body: some View {
        TabView {
            GEAdjustView(store: store)
                .tabItem { Label("MobileGestalt", systemImage: "slider.horizontal.3") }
            GEPosterBoardView(poster: poster)
                .tabItem { Label("PosterBoard", systemImage: "photo.on.rectangle.angled") }
            GERestoreView(store: store)
                .tabItem { Label("恢复", systemImage: "archivebox") }
            GEFieldsView(store: store)
                .tabItem { Label("字段", systemImage: "list.bullet.rectangle") }
        }
        .navigationTitle("MobileGestalt")
        .navigationBarTitleDisplayMode(.inline)
        .task { await store.load() }
    }
}

private struct GEAdjustView: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var store: GestaltEditModel
    @State private var selectedPreset = "LL"
    @State private var customCode = ""
    @State private var confirmCode: String?
    @State private var confirmRevert = false
    @State private var confirmIsland = false

    private var targetCode: String {
        let custom = customCode.trimmingCharacters(in: .whitespacesAndNewlines)
        return custom.isEmpty ? selectedPreset : custom.uppercased()
    }

    var body: some View {
        List {
            // 置顶醒目：灵动岛
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        Image(systemName: "capsule.portrait.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .frame(width: 44, height: 44)
                            .facetGlassSurface(cornerRadius: 14)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("灵动岛")
                                .font(.title3.bold())
                            Text(store.islandOnDevice ? "设备当前：已开启" : "设备当前：未开启")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: $store.islandStaged)
                            .labelsHidden()
                    }
                    Picker("灵动岛布局", selection: $store.islandLayout) {
                        ForEach(GEIslandLayout.all) { layout in
                            Text(layout.title).tag(layout.subtype)
                        }
                    }
                    .disabled(!store.islandStaged)
                    Text("经 Gester 通道写入支持标记 YlEtTtHlNesRBMal1CqRaA，选布局时同时写 ArtworkDeviceSubType\(store.currentSubtype.map { "（当前 \($0)）" } ?? "")。点「应用灵动岛」写入，注销或重启生效。刘海机型在 iOS 27.2 上可能只移位指示器、不渲染黑色胶囊，属系统硬件校验限制。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button {
                        confirmIsland = true
                    } label: {
                        Label(store.islandDirty ? "应用灵动岛（Gester 通道）" : "应用灵动岛（Gester 通道，无变化）",
                              systemImage: "capsule.portrait")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .facetGlassButton(prominent: true)
                    .disabled(store.isBusy || !store.islandDirty)
                }
                .padding(.vertical, 6)
                .eyeCareRow()
            } header: {
                Text("灵动岛")
            }

            Section("操作") {
                Button {
                    Task { await store.applyAdjustments() }
                } label: {
                    Label(store.dirtyCount > 0 ? "应用调整（\(store.dirtyCount) 项待写入）" : "应用调整",
                          systemImage: "checkmark.circle")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .facetGlassButton(prominent: true)
                .disabled(store.isBusy || store.dirtyCount == 0)
                .eyeCareRow()

                Button(role: .destructive) {
                    confirmRevert = true
                } label: {
                    Label("还原调整", systemImage: "arrow.uturn.backward")
                }
                .disabled(store.isBusy || !store.hasOriginals)
                .eyeCareRow()

                Button {
                    model.respring()
                } label: {
                    Label("注销", systemImage: "arrow.clockwise")
                }
                .eyeCareRow()

                if store.needsRespring {
                    Text("已写入，注销或重启后生效。")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                        .eyeCareRow()
                }
            }

            presetSection("显示", GEPresets.display)
            presetSection("硬件", GEPresets.hardware)
            presetSection("设置入口", GEPresets.settings)
            presetSection("音频", GEPresets.audio)
            presetSection("iPad 能力", GEPresets.ipad)
            presetSection("内部与研究", GEPresets.internalFeatures)

            Section("地区代码") {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(store.currentCode ?? "—")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                        Text("当前地区代码")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Text("只写地区代码字段，销售地区\(store.salesInfo.map { "（当前 \($0)）" } ?? "")不改、不联动。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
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
                        .frame(maxWidth: .infinity)
                }
                .facetGlassButton(prominent: true)
                .disabled(store.isBusy)
                .eyeCareRow()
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
        .eyeCareList()
        .confirmationDialog("应用灵动岛？", isPresented: $confirmIsland, titleVisibility: .visible) {
            Button("写入并注销") {
                Task {
                    await store.applyIslandViaGester()
                    if store.errorMessage == nil { model.respring() }
                }
            }
            Button("只写入，稍后注销") {
                Task { await store.applyIslandViaGester() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("经 Gester 通道\(store.islandStaged ? "开启" : "关闭")灵动岛\(store.islandStaged && store.islandLayout != 0 ? "，布局 \(store.islandLayout)" : "")，写入前自动备份，注销后生效。")
        }
        .confirmationDialog("还原全部调整？", isPresented: $confirmRevert, titleVisibility: .visible) {
            Button("还原（先备份）", role: .destructive) {
                Task { await store.revertAdjustments() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("把记录过的字段恢复到第一次修改前，写入前自动备份，注销或重启后生效。")
        }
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

    private func presetSection(_ title: String, _ presets: [GEPreset]) -> some View {
        Section(title) {
            ForEach(presets) { preset in
                Toggle(isOn: Binding(
                    get: { store.staged[preset.id] ?? store.presetOnDevice(preset) },
                    set: { store.staged[preset.id] = $0 }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(preset.title)
                            if preset.risky {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.caption)
                                    .foregroundStyle(.orange)
                            }
                        }
                        Text(preset.detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .eyeCareRow()
            }
        }
    }
}

private struct GEPosterBoardView: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var poster: GEPosterBoardModel
    @State private var importing = false
    @State private var confirmReset = false

    var body: some View {
        List {
            Section("PosterBoard 壁纸") {
                Text(poster.status)
                    .font(.footnote)
                    .eyeCareRow()
                if let error = poster.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .eyeCareRow()
                }
                ForEach(poster.descriptorCounts.sorted(by: { $0.key < $1.key }), id: \.key) { ext, count in
                    LabeledContent(ext, value: "\(count) 个描述符")
                        .font(.footnote)
                        .eyeCareRow()
                }
                Button {
                    Task { await poster.locate() }
                } label: {
                    Label(poster.isBusy ? "处理中…" : "定位容器并统计", systemImage: "magnifyingglass")
                }
                .disabled(poster.isBusy)
                .eyeCareRow()
            }
            Section("导入") {
                Button {
                    importing = true
                } label: {
                    Label("导入 .tendies 壁纸包", systemImage: "square.and.arrow.down")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .facetGlassButton(prominent: true)
                .disabled(poster.isBusy)
                .eyeCareRow()
                Text("支持 descriptor / video-descriptor / Container 三种 .tendies 结构，导入时换新 UUID 避免冲突。注销或重启后在锁屏壁纸库查看。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .eyeCareRow()
            }
            Section("重置") {
                Button(role: .destructive) {
                    confirmReset = true
                } label: {
                    Label("清除自定义壁纸描述符", systemImage: "trash")
                }
                .disabled(poster.isBusy)
                .eyeCareRow()
                Button {
                    model.respring()
                } label: {
                    Label("注销", systemImage: "arrow.clockwise")
                }
                .eyeCareRow()
            }
        }
        .eyeCareList()
        .task { await poster.locate() }
        .fileImporter(isPresented: $importing,
                      allowedContentTypes: [.zip, UTType(filenameExtension: "tendies") ?? .data],
                      allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let url = urls.first {
                Task { await poster.importTendies(from: url) }
            }
        }
        .confirmationDialog("清除全部自定义壁纸描述符？", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("清除", role: .destructive) {
                Task { await poster.resetCollections() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("删除 CollectionsPoster 与 PhotosPosterProvider 下的描述符，系统将重建壁纸库。不可撤销。")
        }
    }
}

private struct GERestoreView: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var store: GestaltEditModel
    @State private var confirmWhole: GEBackup?

    var body: some View {
        List {
            Section("备份") {
                Button {
                    Task { await store.manualBackup() }
                } label: {
                    Label("立即备份当前 MobileGestalt", systemImage: "externaldrive.badge.timemachine")
                        .frame(maxWidth: .infinity)
                }
                .facetGlassButton(prominent: true)
                .disabled(store.isBusy)
                .eyeCareRow()
                Text("每次写入前都会自动备份一份。整表恢复会写回备份的全部字段（含地区代码），恢复前先备份当前状态。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .eyeCareRow()
            }
            Section("备份列表") {
                if store.backups.isEmpty {
                    Text("暂无备份。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .eyeCareRow()
                }
                ForEach(store.backups) { backup in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(backup.date.formatted(date: .abbreviated, time: .standard))
                        Text("\(backup.url.lastPathComponent) · 地区代码 \(backup.regionCode ?? "—")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HStack(spacing: 16) {
                            Button("只恢复地区代码") {
                                Task { await store.restoreRegionCode(from: backup) }
                            }
                            .disabled(store.isBusy || backup.regionCode == nil)
                            Button("整表恢复", role: .destructive) {
                                confirmWhole = backup
                            }
                            .disabled(store.isBusy)
                            ShareLink(item: backup.url) {
                                Label("导出", systemImage: "square.and.arrow.up")
                            }
                        }
                        .font(.callout)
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
                    model.respring()
                } label: {
                    Label("注销生效", systemImage: "arrow.clockwise")
                }
                .eyeCareRow()
            }
        }
        .eyeCareList()
        .confirmationDialog("整表恢复这份备份？", isPresented: Binding(
            get: { confirmWhole != nil }, set: { if !$0 { confirmWhole = nil } }),
            titleVisibility: .visible) {
            Button("整表恢复（先备份当前）", role: .destructive) {
                if let backup = confirmWhole {
                    Task { await store.restoreWholeBackup(backup) }
                }
                confirmWhole = nil
            }
            Button("取消", role: .cancel) { confirmWhole = nil }
        } message: {
            Text("写回备份的全部 MobileGestalt 字段，注销或重启后生效。")
        }
    }
}

private struct GEFieldsView: View {
    @ObservedObject var store: GestaltEditModel
    @State private var searchText = ""

    var body: some View {
        List {
            Section("CacheExtra 字段") {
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
        }
        .eyeCareList()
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
                    Text("这是销售地区字段，按定案只读锁定：不改、不联动。改地区请用「MobileGestalt」区的地区代码一键。")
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
