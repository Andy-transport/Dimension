// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 huamidev
// Dimension 适配（1.3.1）：源自 GestaltX v1.2.0（huami1314/huamidev，GPL-3.0）；
// 设备访问改接 Dimension 现有 worse_query 通道（usableAppGroups 逐个尝试），
// 不引入 GXCustomizationAccess 多路线逃逸与分享扩展导入；灵动岛只走 Gester
// 通道（applyIslandViaGester），subtype 预设逻辑已删；销售地区定案锁定。
import Foundation
import SwiftUI
import Combine

struct PlistImportOffer: Identifiable {
    let id = UUID()
    let data: Data
    let name: String
    let identity: DevicePlistIdentity?
}

@MainActor
final class GestaltManager: ObservableObject {
    @Published private(set) var snapshot: DocumentSnapshot?
    @Published private(set) var working: GestaltDocument?
    @Published private(set) var isBusy = false
    @Published private(set) var status = "连接设备或导入 plist 文件。"
    @Published private(set) var deviceAccessible = false
    @Published private(set) var backups: [BackupRecord] = []
    @Published private(set) var logs: [String] = []
    @Published var message: String?
    @Published var isRespringing = false
    @Published var needsRespring = false
    @Published var choices: [String: PresetChoice] = [:]
    // Dimension 定案：只有地区代码可写，销售地区只读（无 regionID）。
    @Published var regionCodeID = "keep"
    @Published var modelID = "keep"
    @Published var changesName = false
    @Published var modelName = ""
    @Published private(set) var wapiChoice: WAPIChoice = .keep
    @Published private(set) var cacheOptionChoice: CacheOptionChoice = .keep
    private let files: GestaltFileStore
    private var exploitLogObserver: NSObjectProtocol?

    init() {
        let defaults = UserDefaults.standard
        let deviceID = defaults.string(forKey: "GestaltX.installationID") ?? UUID().uuidString
        defaults.set(deviceID, forKey: "GestaltX.installationID")
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("GestaltX/Backups", isDirectory: true)
        files = GestaltFileStore(deviceURL: URL(fileURLWithPath: GestaltKeys.devicePath), backupDirectory: directory,
                                deviceID: deviceID, acquire: {
            // Dimension 适配：照旧 MobileGestalt 页 withAccess 写法，
            // usableAppGroups 逐个 worse_query(directory, group, alt, false)。
            #if targetEnvironment(simulator)
            throw GestaltFailure("模拟器无法访问设备系统容器。可以导入 plist 文件查看。")
            #else
            let directory = (GestaltKeys.devicePath as NSString).deletingLastPathComponent
            let groups = GXEntitlementsReader.usableAppGroups()
            guard !groups.isEmpty else {
                throw GestaltFailure("当前签名没有可用的 App Group，无法使用 worse_query 通道。请用带 App Group 的证书重签。")
            }
            var lastHandle: Int64 = -1
            for group in groups {
                for alt in [false, true] {
                    let handle = worse_query(directory, group, alt, false)
                    if handle >= 0 { return handle }
                    lastHandle = handle
                }
            }
            throw GestaltFailure("系统容器访问被拒绝（worse_query 返回 \(lastHandle)）。请确认系统版本与 App Group 签名。")
            #endif
        }, release: { worse_query_release($0) }, eventSink: { text in
            let tagged = text.hasPrefix("[") ? text : "[device] " + text
            NotificationCenter.default.post(name: Notification.Name("GestaltX.worse_query.log"), object: nil,
                                            userInfo: ["message": tagged])
        })
        exploitLogObserver = NotificationCenter.default.addObserver(forName: Notification.Name("GestaltX.worse_query.log"), object: nil, queue: nil) { [weak self] notification in
            guard let text = notification.userInfo?["message"] as? String else { return }
            DispatchQueue.main.async { [weak self] in
                // Producers already tag their own exploit/route; never add a fake prefix.
                self?.log(text)
            }
        }
    }

    deinit { if let exploitLogObserver { NotificationCenter.default.removeObserver(exploitLogObserver) } }

    var changeKeys: [String] {
        guard let before = snapshot?.document.extra, let after = preview?.extra else { return [] }
        return Set(before.keys).union(after.keys).filter { key in
            switch (before[key], after[key]) {
            case (nil, nil): return false
            case (nil, _), (_, nil): return true
            case (let a?, let b?): return !GestaltDocument.valuesEqual(a, b)
            }
        }.sorted()
    }
    var cacheDataChanges: [CachedBooleanChange] {
        guard let original = snapshot?.document, let edited = preview else { return [] }
        return DeviceCacheOptions.changes(from: original, to: edited)
    }
    var changeCount: Int { changeKeys.count + cacheDataChanges.count }
    var hasDocument: Bool { snapshot != nil }
    var sourceIsDevice: Bool { snapshot?.source == .device }
    var artworkEditingError: GestaltFailure? {
        guard let working, !working.canEditArtwork else { return nil }
        return GestaltFailure("Artwork 字段不是字典。请先在「字段」页修正，再使用这些预设。")
    }
    var displayedName: String {
        working?.artwork["ArtworkDeviceProductDescription"] as? String ?? working?.extra["Z/dqyWS6OZTRy10UcmUAhw"] as? String ?? UIDevice.current.model
    }
    /// 当前地区代码（只读显示用）。
    var currentRegionCode: String? { snapshot?.document.extra[GestaltKeys.regionCode] as? String }
    /// 当前销售地区（定案只读显示，不写不联动）。
    var salesInfo: String? {
        (snapshot?.document.extra[GestaltKeys.regionInfo] as? String)
            ?? (snapshot?.document.extra[GestaltKeys.legacyRegionInfo] as? String)
    }
    /// 灵动岛当前状态（Gester 通道卡显示用，读设备快照）。
    var islandOnDevice: Bool {
        (snapshot?.document.extra["YlEtTtHlNesRBMal1CqRaA"] as? NSNumber)?.boolValue == true
    }
    var currentSubtype: Int? {
        ((snapshot?.document.extra[GestaltKeys.artwork] as? [String: Any])?["ArtworkDeviceSubType"] as? NSNumber)?.intValue
    }

    var preview: GestaltDocument? {
        guard var doc = working, let snapshot else { return nil }
        for capability in Capability.all {
            capability.apply(choices[capability.id] ?? .keep, to: &doc, restoringFrom: snapshot)
        }
        if changesName, doc.setArtwork(modelName.trimmingCharacters(in: .whitespacesAndNewlines), for: "ArtworkDeviceProductDescription") {
            doc.set(modelName.trimmingCharacters(in: .whitespacesAndNewlines), for: "Z/dqyWS6OZTRy10UcmUAhw")
            doc.set(modelName.trimmingCharacters(in: .whitespacesAndNewlines), for: "bbtR9jQx50Fv5Af/affNtA")
        }
        // Dimension 定案：只传地区代码。
        doc.applyRegion(regionCode: RegionPreset.all.first { $0.id == regionCodeID })
        doc.applyModel(ModelPreset.all.first { $0.id == modelID })
        return doc
    }

    private func log(_ text: String) {
        let time = Date.now.formatted(date: .omitted, time: .standard)
        logs.append("[\(time)] \(text)")
        if logs.count > 1000 { logs.removeFirst(logs.count - 1000) }
    }
    private func failed(_ error: Error) { message = error.localizedDescription; log(error.localizedDescription) }
    private func accept(_ loaded: DocumentSnapshot) {
        snapshot = loaded; working = loaded.document
        choices = [:]; regionCodeID = "keep"; modelID = "keep"; changesName = false
        cacheOptionChoice = .keep
        wapiChoice = .keep
        modelName = loaded.document.artwork["ArtworkDeviceProductDescription"] as? String ?? ""
    }
    func clearStaged() {
        if let snapshot { accept(snapshot) }
    }

    func stageCacheOption(_ choice: CacheOptionChoice) {
        guard !isBusy, var document = working, let snapshot else { return }
        do {
            let flags: CachedOptionFlags
            switch choice {
            case .keep: flags = try DeviceCacheOptions.flags(in: snapshot.document)
            case .enable: flags = .enabled
            case .restoreOriginal: flags = try snapshot.originalCachedOptionFlags()
            }
            try document.setCacheOptions(flags)
            working = document
            cacheOptionChoice = choice
        } catch { failed(error) }
    }

    func stageWAPI(_ choice: WAPIChoice) {
        guard !isBusy, var document = working, let snapshot else { return }
        do {
            let value: Bool
            switch choice {
            case .keep: value = try DeviceCacheOptions.wapi(in: snapshot.document)
            case .disable: value = false
            case .restoreOriginal: value = try snapshot.originalWAPI()
            }
            try document.setWAPI(value)
            working = document
            wapiChoice = choice
        } catch { failed(error) }
    }

    var canRestoreCacheOption: Bool {
        guard !isBusy, let snapshot, let working,
              let original = try? snapshot.originalCachedOptionFlags(),
              let current = try? DeviceCacheOptions.flags(in: working) else { return false }
        return cacheOptionChoice != .keep || current != original
    }

    func restoreCacheOption() async {
        guard !isBusy, let before = snapshot, let pending = working else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            var restored = before.document
            try restored.setCacheOptions(before.originalCachedOptionFlags())
            let result: DocumentSnapshot
            if restored.matches(before.document) {
                result = before
            } else {
                logChanges(from: before.document, to: restored, prefix: "[还原选项] ")
                result = try await files.commit(restored, expected: before)
                needsRespring = result.source == .device
                message = gxZH(result.source == .device
                            ? "Write verified. Some features require a device restart."
                            : "Local changes saved. Export the plist to keep a copy.")
            }
            snapshot = result
            working = before.rebasingPendingEdits(pending, onto: result.document, excluding: [], preservingCacheData: false)
            if let value = try? DeviceCacheOptions.wapi(in: pending),
               (try? DeviceCacheOptions.wapi(in: before.document)) != value { try working?.setWAPI(value) }
            cacheOptionChoice = .keep
            log("[还原选项] " + gxZH("Original values restored."))
            await reloadBackups()
        } catch { failed(error); await reloadBackups() }
    }

    func canRestore(_ capability: Capability) -> Bool {
        guard !isBusy, let snapshot, let working else { return false }
        if (choices[capability.id] ?? .keep) != .keep { return true }
        if capability.id == ModelPreset.restoration.id && modelID != "keep" { return true }
        return capability.keys.contains { key in
            switch (snapshot.originalValue(for: key), working.extra[key]) {
            case (nil, nil): false
            case (let a?, let b?): !GestaltDocument.valuesEqual(a, b)
            default: true
            }
        }
    }

    func restoreCapability(_ capability: Capability) async {
        guard !isBusy, let before = snapshot, let pending = working else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            var restored = before.document
            let removesAdded = choices[capability.id] == .removeAdded
            let absentKeys = removesAdded ? Set(capability.keys) : Set<String>()
            capability.apply(removesAdded ? .removeAdded : .disable, to: &restored, restoringFrom: before)
            let result: DocumentSnapshot
            if restored.matches(before.document) && absentKeys.isEmpty {
                result = before
            } else {
                for line in diffLines(before.document.extra, restored.extra) { log("[还原字段] " + line) }
                result = try await files.commit(restored, expected: before, originallyAbsentKeys: absentKeys)
                needsRespring = result.source == .device
                message = gxZH(result.source == .device ? "Original values restored." : "Local changes saved. Export the plist to keep a copy.")
            }
            snapshot = result
            working = before.rebasingPendingEdits(pending, onto: result.document, excluding: Set(capability.keys))
            choices[capability.id] = .keep
            if capability.id == ModelPreset.restoration.id { modelID = "keep" }
            log("[还原字段] " + gxZH(capability.title) + ": " + gxZH("Original values restored."))
            await reloadBackups()
        } catch { failed(error); await reloadBackups() }
    }
    func clearLog() { logs = [] }

    // MARK: - Exploit-process logging

    private func describe(_ value: Any?) -> String {
        guard let value else { return "∅" }
        if let data = value as? Data { return "\(data.count) 字节" }
        let text = PlistValueKind.detect(value).text(for: value)
        return text.count > 80 ? String(text.prefix(80)) + "…" : text
    }

    private func diffLines(_ before: [String: Any], _ after: [String: Any], prefix: String = "") -> [String] {
        enum Difference { case line(String), nested([String]) }
        var changes: [(key: String, value: Difference)] = []
        func path(_ key: String) -> String { prefix.isEmpty ? key : prefix + "." + key }
        var matched = 0
        for (key, oldValue) in before {
            guard let newValue = after[key] else {
                changes.append((key, .line("- \(path(key))  (was \(describe(oldValue)))")))
                continue
            }
            matched += 1
            if let oldDict = oldValue as? [String: Any], let newDict = newValue as? [String: Any] {
                // Recursion identifies changed members directly; comparing
                // the whole dictionary first would traverse it again.
                let nested = diffLines(oldDict, newDict, prefix: path(key))
                if !nested.isEmpty { changes.append((key, .nested(nested))) }
            } else if !GestaltDocument.valuesEqual(oldValue, newValue) {
                changes.append((key, .line("~ \(path(key)): \(describe(oldValue)) → \(describe(newValue))")))
            }
        }
        // A second walk is needed only if some destination keys were not
        // encountered above. Ordinary value edits have no added keys.
        if matched < after.count {
            for (key, value) in after where before[key] == nil {
                changes.append((key, .line("+ \(path(key)) = \(describe(value))")))
            }
        }
        // Preserve the existing depth-first key order, sorting only branches
        // that actually produced log messages.
        changes.sort { $0.key < $1.key }
        var lines: [String] = []
        for (_, difference) in changes {
            switch difference {
            case .line(let line): lines.append(line)
            case .nested(let nested): lines.append(contentsOf: nested)
            }
        }
        return lines
    }

    private func summarize(_ document: GestaltDocument) -> [String] {
        var lines = ["CacheExtra：\(document.extra.count) 个键"]
        if let cacheData = document.root["CacheData"] as? Data { lines.append("CacheData：\(cacheData.count) 字节") }
        do {
            let layout = try MobileGestaltCacheLayout.resolve(in: document)
            lines.append("缓存布局：\(layout.uuid)，\(layout.slotCount) 个槽位")
            lines.append(String(format: "green-tea: index %d, offset 0x%X; not-green-tea: index %d, offset 0x%X",
                                layout.greenTeaIndex, layout.greenTeaOffset, layout.notGreenTeaIndex, layout.notGreenTeaOffset))
        } catch { lines.append("缓存偏移：" + error.localizedDescription) }
        if let model = document.artwork["ArtworkDeviceProductDescription"] as? String { lines.append("型号名称：\(model)") }
        if let subtype = document.artwork["ArtworkDeviceSubType"] { lines.append("当前布局 subtype：\(describe(subtype))") }
        if let region = document.extra[GestaltKeys.regionCode] as? String { lines.append("地区代码：\(region)") }
        for key in [GestaltKeys.regionInfo, GestaltKeys.legacyRegionInfo] {
            if let info = document.extra[key] as? String { lines.append("销售地区（只读）：\(info)") }
        }
        if let product = document.extra[GestaltKeys.productType] as? String { lines.append("产品类型：\(product)") }
        return lines
    }

    private func logChanges(from original: GestaltDocument, to edited: GestaltDocument, prefix: String) {
        for line in diffLines(original.root, edited.root) { log(prefix + line) }
        for change in DeviceCacheOptions.changes(from: original, to: edited) {
            log(prefix + "CacheData.\(change.name) @\(String(format: "0x%X", change.offset)): \(change.before) → \(change.after)")
        }
    }

    func connect(showErrorAlert: Bool = true) async {
        guard !isBusy else { return }
        isBusy = true; status = "正在检查设备访问…"
        log("[读取] 开始访问 MobileGestalt（worse_query 通道）")
        defer { isBusy = false }
        do {
            let result = try await files.loadDevice()
            accept(result); deviceAccessible = true; status = "设备已连接"
            log("[读取] plist：\(result.data.count) 字节")
            for line in summarize(result.document) { log("[读取] " + line) }
            log(gxZH("Device connected"))
        } catch {
            deviceAccessible = false; status = "设备访问不可用"
            if showErrorAlert { failed(error) } else { log(error.localizedDescription) }
        }
        await reloadBackups()
    }

    private func verifyImport(_ bytes: Data) async throws -> (Data, DevicePlistIdentity?) {
        if let payload = try DeviceBoundPlist.verifiedPayload(bytes) { return (payload, nil) }
        let incoming = try DevicePlistIdentity(plist: bytes)
        guard incoming.values.count >= 2 else { throw DevicePlistIdentity.incomplete }
        let empty = try DevicePlistIdentity(properties: [:])
        var trusted = (try? DevicePlistIdentity(properties: GXCopyCurrentDeviceIdentity())) ?? empty
        if trusted.values.count >= 2 {
            do { try incoming.requireMatch(with: trusted); return (bytes, trusted) }
            catch let error as GXPlistError where error.key == DevicePlistIdentity.mismatch.key { throw error }
            catch { /* The cache may provide an additional identifier. */ }
        }
        // Only a fresh read from the actual device path is a trusted fallback.
        // Previously imported documents and user-provided backups are never used.
        do {
            let live = try await files.loadDevice()
            trusted = try trusted.mergingTrusted(DevicePlistIdentity(properties: live.document.extra))
        } catch { throw DevicePlistIdentity.unavailable }
        try incoming.requireMatch(with: trusted)
        return (bytes, trusted)
    }

    // Dimension 适配：本地文件导入（分享扩展导入不引入）。安全作用域内
    // 读入并限 16 MB，之后仍走 verifyImport 的设备归属校验。
    private nonisolated static func readLocalPlist(at url: URL) throws -> Data {
        let granted = url.startAccessingSecurityScopedResource()
        defer { if granted { url.stopAccessingSecurityScopedResource() } }
        let values = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard values.isRegularFile != false else {
            throw GestaltFailure("Choose a MobileGestalt plist with a CacheExtra dictionary.")
        }
        guard (values.fileSize ?? 0) <= GXPlistValidation.maximumByteCount else {
            throw GestaltFailure("Choose a plist smaller than 16 MB.")
        }
        let data = try Data(contentsOf: url)
        try GXPlistValidation.validate(data)
        return data
    }

    func prepareFileImport(_ url: URL) async -> PlistImportOffer? {
        guard !isBusy, changeCount == 0 else { return nil }
        isBusy = true
        defer { isBusy = false }
        do {
            let bytes = try Self.readLocalPlist(at: url)
            let (payload, identity) = try await verifyImport(bytes)
            try Task.checkCancellation()
            return PlistImportOffer(data: payload, name: url.lastPathComponent, identity: identity)
        } catch is CancellationError { return nil }
        catch { failed(error); return nil }
    }

    func acceptImport(_ offer: PlistImportOffer) async {
        guard !isBusy, changeCount == 0 else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            // Use the immutable bytes that were verified for this confirmation.
            if let identity = offer.identity { try DevicePlistIdentity(plist: offer.data).requireMatch(with: identity) }
            var loaded = try await files.loadLocal(data: offer.data, name: offer.name)
            loaded.ownershipVerified = true
            accept(loaded); status = "已打开本地文件"; needsRespring = false
            log("[导入] 已验证的设备 plist 已导入：\(offer.data.count) 字节")
        } catch { failed(error) }
    }

    var canRestoreImportedPlist: Bool {
        snapshot?.source == .local && snapshot?.ownershipVerified == true && changeCount == 0 && !isBusy
    }
    func restoreImportedPlist() async {
        guard canRestoreImportedPlist, let imported = snapshot else { return }
        isBusy = true; defer { isBusy = false }
        do {
            let live = try await files.loadDevice()
            let restored = try await files.restoreVerifiedImport(imported, expected: live)
            let changed = !restored.document.matches(live.document)
            accept(restored); needsRespring = needsRespring || changed
            status = "变更已写入设备并校验"
            message = changed ? gxZH("Backup restored and verified.") + " " + gxZH("Some changes require a device restart.")
                : gxZH("This backup already matches the device. No changes were made.")
            log("[恢复] 已验证的导入文档已恢复")
            await reloadBackups()
        } catch { failed(error); await reloadBackups() }
    }

    func stage(_ draft: FieldDraft) throws {
        // Dimension 定案：销售地区字段锁定，字段编辑也不许改。
        let salesKeys = [GestaltKeys.regionInfo, GestaltKeys.legacyRegionInfo]
        guard !salesKeys.contains(draft.key), !(draft.originalKey.map(salesKeys.contains) ?? false) else {
            throw GestaltFailure("销售地区字段按定案锁定，只读不写。改地区请用地区代码预设。")
        }
        // Imported plist keys may legitimately contain surrounding whitespace
        // or be empty. Editing their values must not rename those existing keys.
        let preservesKey = draft.originalKey == draft.key && working?.extra[draft.key] != nil
        let key = preservesKey ? draft.key : draft.key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard preservesKey || !key.isEmpty else { throw GestaltFailure("Enter a field key.") }
        guard var doc = working else { throw GestaltFailure("Load a document first.") }
        if draft.originalKey != key && doc.extra[key] != nil { throw GestaltFailure("That key already exists. Edit the existing field instead.") }
        let value = try draft.parsedValue()
        if let originalKey = draft.originalKey, originalKey != key { doc.set(nil, for: originalKey) }
        doc.set(value, for: key); working = doc
        // Explicit field edits take precedence: discard presets that would overwrite the key.
        let changedKeys = Set([key, draft.originalKey].compactMap { $0 })
        for capability in Capability.all where !changedKeys.isDisjoint(with: capability.keys) { choices[capability.id] = .keep }
        if changedKeys.contains(GestaltKeys.regionCode) { regionCodeID = "keep" }
        if changedKeys.contains(GestaltKeys.modelNumber) { modelID = "keep" }
        if !changedKeys.isDisjoint(with: [GestaltKeys.artwork, "Z/dqyWS6OZTRy10UcmUAhw", "bbtR9jQx50Fv5Af/affNtA"]) { changesName = false }
    }
    func removeField(_ key: String) {
        // Dimension 定案：销售地区字段锁定，不许删除。
        guard key != GestaltKeys.regionInfo, key != GestaltKeys.legacyRegionInfo else {
            message = "销售地区字段按定案锁定，只读不写。"
            return
        }
        working?.set(nil, for: key)
        for capability in Capability.all where capability.keys.contains(key) { choices[capability.id] = .keep }
        if key == GestaltKeys.regionCode { regionCodeID = "keep" }
        if key == GestaltKeys.modelNumber { modelID = "keep" }
        if [GestaltKeys.artwork, "Z/dqyWS6OZTRy10UcmUAhw", "bbtR9jQx50Fv5Af/affNtA"].contains(key) { changesName = false }
    }

    func apply() async {
        guard !isBusy, let snapshot, let edited = preview else { return }
        if changesName, let error = artworkEditingError { failed(error); return }
        guard changeCount > 0 else { return }
        if changesName && modelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { failed(GestaltFailure("Enter a model name before applying.")); return }
        isBusy = true
        defer { isBusy = false }
        do {
            log("[应用] 来源=\(snapshot.source.rawValue) 字段数=\(changeCount)")
            logChanges(from: snapshot.document, to: edited, prefix: "[差异] ")
            let absentKeys = Set(Capability.all.filter { choices[$0.id] == .removeAdded }.flatMap(\.keys))
            let result = try await files.commit(edited, expected: snapshot, originallyAbsentKeys: absentKeys)
            accept(result); needsRespring = result.source == .device
            status = result.source == .device ? "变更已写入设备并校验" : "本地变更已保存"
            let changedCacheOption = !DeviceCacheOptions.changes(from: snapshot.document, to: edited).isEmpty
            message = gxZH(result.source == .device
                        ? (changedCacheOption ? "Write verified. Some features require a device restart." : "Write verified. Some features require a device restart.")
                        : "Local changes saved. Export the plist to keep a copy.")
            log(status); await reloadBackups()
        } catch { failed(error); await reloadBackups() }
    }

    func backup() async {
        guard !isBusy, let snapshot else { return }
        isBusy = true; defer { isBusy = false }
        do { try await files.backup(snapshot); log(gxZH("Backup saved")); message = gxZH("Backup saved"); await reloadBackups() }
        catch { failed(error) }
    }
    func reloadBackups() async {
        do { backups = try await files.backups() } catch { failed(error) }
    }
    func restoreHardwareIdentity(from record: BackupRecord? = nil) async {
        guard !isBusy, let before = snapshot else { return }
        guard changeCount == 0 else {
            failed(GestaltFailure("Save or discard your current changes before opening another plist."))
            return
        }
        isBusy = true
        defer { isBusy = false }
        do {
            let physical = GXCopyPhysicalHardwareIdentity()
            guard let product = physical["hw.machine"], let board = physical["hw.model"] else {
                throw GestaltFailure("This device's identity could not be verified. Read MobileGestalt on this device and try sharing again.")
            }
            let live: DocumentSnapshot
            let result: DocumentSnapshot
            if let record {
                live = before
                result = try await files.restoreHardwareIdentity(from: record, expected: live,
                                                                 physicalProduct: product, physicalBoard: board)
            } else {
                live = try await files.loadDevice()
                result = try await files.restoreHardwareIdentity(from: before, expected: live,
                                                                 physicalProduct: product, physicalBoard: board)
            }
            logChanges(from: live.document, to: result.document, prefix: "[硬件恢复] ")
            let changed = !result.document.matches(live.document)
            accept(result)
            needsRespring = needsRespring || changed
            message = gxZH(changed ? "Backup restored and verified." : "This backup already matches the device. No changes were made.")
                + " " + gxZH("Some changes require a device restart.")
            await reloadBackups()
        } catch { failed(error); await reloadBackups() }
    }
    func restore(_ record: BackupRecord) async {
        guard !isBusy, let snapshot else { return }
        guard changeCount == 0 else {
            message = gxZH("Save or discard your current changes before opening another plist.")
            return
        }
        isBusy = true; defer { isBusy = false }
        do {
            let data = try await files.backupData(record)
            let restored = try GestaltDocument(data: data)
            log("[恢复] \(record.filename) · \(record.byteCount) 字节 · 原因=\(gxZH(record.reason))")
            logChanges(from: snapshot.document, to: restored, prefix: "[恢复差异] ")
            let result = try await files.commit(restored, expected: snapshot, restoring: record)
            let changed = !result.document.matches(snapshot.document)
            accept(result); needsRespring = result.source == .device && (needsRespring || changed)
            message = gxZH(result.source == .device
                        ? (changed ? "Backup restored and verified." : "This backup already matches the device. No changes were made.")
                        : "Backup opened as a local document.")
            log(message ?? ""); await reloadBackups()
        } catch { failed(error); await reloadBackups() }
    }
    func openBackup(_ record: BackupRecord) async {
        guard !isBusy else { return }
        guard changeCount == 0 else {
            message = gxZH("Save or discard your current changes before opening another plist.")
            return
        }
        isBusy = true; defer { isBusy = false }
        do {
            let data = try await files.backupData(record)
            accept(try await files.loadLocal(data: data, name: record.filename)); status = "已打开本地文件"
        } catch { failed(error) }
    }
    func deleteBackup(_ record: BackupRecord) async {
        guard !isBusy else { return }
        isBusy = true; defer { isBusy = false }
        do { try await files.deleteBackup(record); await reloadBackups() } catch { failed(error) }
    }
    func exportBackup(_ record: BackupRecord) async -> TemporaryExport? {
        do {
            let data = try await files.backupExportData(record, sealingWith: { try DeviceBoundPlist.seal($0) })
            return try exportData(data, name: record.filename)
        }
        catch { failed(error); return nil }
    }
    func exportDocument() -> TemporaryExport? {
        guard let doc = preview, let snapshot else { return nil }
        do {
            let plain = try doc.encoded()
            let bytes = snapshot.source == .device || snapshot.ownershipVerified ? try DeviceBoundPlist.seal(plain) : plain
            return try exportData(bytes, name: "MobileGestalt-GestaltX.plist")
        }
        catch { failed(error); return nil }
    }
    // MARK: - 灵动岛（Gester 通道，Dimension 保留）

    /// 经 Gester 通道写入灵动岛开关与布局（2972 默认、规格全留），
    /// GestaltX 自带 subtype 预设已删，避免双写。返回卡面状态文案。
    func applyIslandViaGester(on: Bool, layout: Int) async -> (success: Bool, text: String) {
        guard !isBusy else { return (false, "处理中，请稍候。") }
        isBusy = true
        defer { isBusy = false }
        let salesBefore = salesInfo
        // 写入前尽力留一份设备备份（失败不阻断 Gester 通道，日志注明）。
        if let snapshot, snapshot.source == .device {
            do { try await files.backup(snapshot); log("[灵动岛] 写入前备份已保存") }
            catch { log("[灵动岛] 写入前备份失败（继续写入）：" + error.localizedDescription) }
        }
        do {
            let result = try await Task.detached(priority: .userInitiated) {
                try GesterIsland.apply(on: on, layout: layout)
            }.value
            needsRespring = true
            let onText = result.islandOn ? "开启" : "关闭"
            let layoutText = result.subtype.map { "，布局 \($0)" } ?? ""
            log("[灵动岛] 已通过 Gester 通道\(onText)\(layoutText)")
            var text = "灵动岛已\(onText)\(layoutText)。注销或重启后生效。"
            if changeCount == 0 {
                // 经 worse_query 重读刷新状态，并校验销售地区未变。
                isBusy = false
                await connect(showErrorAlert: false)
                isBusy = true
                if salesBefore != salesInfo {
                    log("[灵动岛] 警告：销售地区字段发生变化（\(salesBefore ?? "—") → \(salesInfo ?? "—")）")
                    text += "警告：销售地区字段发生变化，请用备份恢复核对。"
                }
            } else {
                text += "有未应用的暂存变更，未自动重读，状态以注销后为准。"
            }
            await reloadBackups()
            return (true, text)
        } catch {
            log("[灵动岛] 写入未完成（Gester 通道）：" + error.localizedDescription)
            return (false, "灵动岛写入未完成：" + error.localizedDescription)
        }
    }

    private func exportData(_ data: Data, name: String) throws -> TemporaryExport {
        try TemporaryExport(data: data, name: name)
    }
}
