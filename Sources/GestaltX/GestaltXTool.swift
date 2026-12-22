// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 huamidev
// Dimension 适配（1.3.1）：MobileGestalt 页换成 GestaltX v1.2.0
// （huami1314/huamidev，GPL-3.0）的编辑器：预设分类/字段编辑/变更审查/
// 备份/日志/注销。未引入 Customization/Wallpaper/Dialer/AppAudio/
// LaunchArtwork/DevicePairing/SystemSettings/SandboxToken/StarPrompt/
// Welcome/About（署名走 Dimension 关于页与 THIRD_PARTY_NOTICES）。
// 顶部灵动岛卡保留 Dimension 原 Gester 通道（2972 默认、规格全留），
// GestaltX 自带 Dynamic Island Layout picker 与 subtype 预设已删，避免双写。
// 销售地区只读显示、不写不联动（定案）。文案全部中文（GXLocalization），
// 护眼逐行 eyeCareRow()+eyeCareList()，玻璃用系统原生单层
// facetGlassSurface/facetGlassButton。
import SwiftUI
import UniformTypeIdentifiers

// MARK: - 灵动岛布局规格（Dimension 原页保留，2972 默认）

struct GXIslandLayout: Identifiable, Hashable {
    let subtype: Int
    let title: String
    var id: Int { subtype }
    static let all: [GXIslandLayout] = [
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

// MARK: - MobileGestalt 页（GestaltX 编辑器）

struct GestaltXTool: View {
    @StateObject private var model = GestaltManager()
    @State private var importOffer: PlistImportOffer?
    @State private var showsImportConfirmation = false
    @State private var importingFile = false
    @State private var sharesFile: TemporaryExport?
    @State private var activeExport: TemporaryExport?
    @State private var showsChanges = false
    @State private var asksRespring = false
    @State private var asksImportedRestore = false
    @State private var didStart = false

    var body: some View {
        List {
            // 置顶醒目：灵动岛（Gester 通道，Dimension 原卡保留）
            Section {
                GXIslandCard(model: model)
                    .eyeCareRow()
            } header: {
                Text("灵动岛")
            }

            Section("设备") {
                LabeledContent("型号", value: model.hasDocument ? model.displayedName : UIDevice.current.model)
                    .eyeCareRow()
                LabeledContent("iOS", value: UIDevice.current.systemVersion)
                    .eyeCareRow()
                LabeledContent("状态", value: model.hasDocument
                               ? (model.sourceIsDevice ? "已连接" : "本地文件")
                               : (model.isBusy ? "读取中…" : "未加载"))
                    .eyeCareRow()
                if let document = model.working {
                    LabeledContent("CacheExtra", value: String(document.extra.count))
                        .eyeCareRow()
                }
                if model.hasDocument {
                    LabeledContent("当前地区代码", value: model.currentRegionCode ?? "—")
                        .eyeCareRow()
                    LabeledContent("销售地区（只读）", value: model.salesInfo ?? "—")
                        .eyeCareRow()
                }
                Button { Task { await model.connect() } } label: {
                    Label(model.isBusy ? "读取中…" : model.hasDocument ? "重新读取" : "读取 MobileGestalt",
                          systemImage: "arrow.clockwise")
                }
                .disabled(model.isBusy || model.changeCount > 0)
                .eyeCareRow()
                Button { importingFile = true } label: {
                    Label("导入 plist 文件", systemImage: "square.and.arrow.down")
                }
                .disabled(model.isBusy || model.changeCount > 0)
                .eyeCareRow()
            } footer: {
                Text("导入的 plist 会先校验设备归属（设备绑定证明或设备标识匹配），确认后才打开。有未应用的暂存变更时不能重新读取或导入。销售地区按定案只读，不写不联动。")
            }

            Section("MobileGestalt 预设") {
                ForEach(CapabilityCategory.allCases) { category in
                    NavigationLink {
                        GXCategoryView(category: category, model: model)
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(gxZH(category.rawValue))
                                Text(gxZH(category.subtitle))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: category.symbol)
                        }
                    }
                    .disabled(!model.hasDocument || model.isBusy)
                    .eyeCareRow()
                }
            }

            Section("操作") {
                Button { showsChanges = true } label: {
                    HStack {
                        Label("应用变更", systemImage: "checkmark")
                        Spacer()
                        if model.changeCount > 0 {
                            Text(String(model.changeCount)).foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .facetGlassButton(prominent: true)
                .disabled(model.changeCount == 0 || model.isBusy)
                .eyeCareRow()
                Button(role: .destructive) { model.clearStaged() } label: {
                    Label("放弃变更", systemImage: "xmark")
                }
                .disabled(model.changeCount == 0 || model.isBusy)
                .eyeCareRow()
                if model.snapshot?.source == .local && model.snapshot?.ownershipVerified == true {
                    Button { asksImportedRestore = true } label: {
                        Label("恢复导入的 plist", systemImage: "arrow.uturn.backward")
                    }
                    .disabled(!model.canRestoreImportedPlist)
                    .eyeCareRow()
                }
                Button { Task { await model.backup() } } label: {
                    Label("创建备份", systemImage: "externaldrive.badge.plus")
                }
                .disabled(!model.hasDocument || model.isBusy)
                .eyeCareRow()
                Button {
                    if let export = model.exportDocument() { presentShare(export) }
                } label: {
                    Label("导出 plist", systemImage: "square.and.arrow.up")
                }
                .disabled(!model.hasDocument || model.isBusy)
                .eyeCareRow()
                Button { asksRespring = true } label: {
                    Label("注销", systemImage: "arrow.trianglehead.2.clockwise.rotate.90")
                }
                .disabled(model.isBusy)
                .eyeCareRow()
                if model.needsRespring {
                    Label("部分变更需要注销或重启设备后生效。", systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .eyeCareRow()
                }
            }

            Section {
                NavigationLink {
                    GXFieldsView(model: model)
                } label: {
                    Label("字段", systemImage: "list.bullet.rectangle")
                }
                .eyeCareRow()
                NavigationLink {
                    GXBackupsView(model: model, share: presentShare)
                } label: {
                    Label("备份", systemImage: "clock.arrow.circlepath")
                }
                .eyeCareRow()
                NavigationLink {
                    GXSessionLogView(model: model)
                } label: {
                    Label("日志", systemImage: "text.alignleft")
                }
                .eyeCareRow()
            }
        }
        .navigationTitle("MobileGestalt")
        .navigationBarTitleDisplayMode(.inline)
        .eyeCareList()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if model.isBusy { ProgressView() }
            }
        }
        .sheet(item: $sharesFile, onDismiss: {
            activeExport?.cleanUp()
            activeExport = nil
        }) { ShareSheet(export: $0) }
        .sheet(isPresented: $showsChanges) {
            GXChangeReviewView(model: model)
        }
        .fullScreenCover(isPresented: $model.isRespringing) { NeoSpringView() }
        .fileImporter(isPresented: $importingFile,
                      allowedContentTypes: [UTType(filenameExtension: "plist") ?? .data]) { result in
            switch result {
            case .success(let url):
                Task {
                    if let offer = await model.prepareFileImport(url) {
                        importOffer = offer
                        showsImportConfirmation = true
                    }
                }
            case .failure(let error):
                model.message = error.localizedDescription
            }
        }
        .alert("MobileGestalt", isPresented: Binding(
            get: { model.message != nil && !showsChanges },
            set: { if !$0 { model.message = nil } })) {
            Button("好", role: .cancel) { model.message = nil }
        } message: { Text(model.message ?? "") }
        .alert("现在注销？", isPresented: $asksRespring) {
            Button("取消", role: .cancel) {}
            Button("注销") { model.isRespringing = true }
        } message: { Text("将使用 NeoSpring 尝试重启 SpringBoard。") }
        .alert("导入 plist", isPresented: $showsImportConfirmation) {
            Button("取消", role: .cancel) { importOffer = nil }
            Button("导入") {
                guard let offer = importOffer else { return }
                importOffer = nil
                Task { await model.acceptImport(offer) }
            }
        } message: {
            Text(verbatim: (importOffer?.name ?? "") + "\n\n该 plist 已验证属于本机，确认导入？")
        }
        .alert("恢复导入的 plist", isPresented: $asksImportedRestore) {
            Button("取消", role: .cancel) {}
            Button("恢复", role: .destructive) { Task { await model.restoreImportedPlist() } }
        } message: {
            Text("恢复前会先备份当前设备文件。恢复后请重启设备。销售地区字段若与当前不一致将拒绝写入。")
        }
        .task {
            guard !didStart else { return }
            didStart = true
            await model.reloadBackups()
            await model.connect(showErrorAlert: false)
        }
    }

    private func presentShare(_ export: TemporaryExport) {
        guard sharesFile == nil, activeExport == nil else { export.cleanUp(); return }
        activeExport = export
        sharesFile = export
    }
}

// MARK: - 灵动岛卡（Gester 通道，Dimension 原页原样保留）

private struct GXIslandCard: View {
    @ObservedObject var model: GestaltManager
    @State private var islandStaged = false
    @State private var islandLayout = 2972
    @State private var statusText: String?
    @State private var confirmIsland = false
    @State private var didSync = false

    private var islandDirty: Bool {
        islandStaged != model.islandOnDevice
            || (islandStaged && islandLayout != 0 && islandLayout != model.currentSubtype)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: "capsule.portrait.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .facetGlassSurface(cornerRadius: 14)
                VStack(alignment: .leading, spacing: 2) {
                    Text("灵动岛")
                        .font(.title3.bold())
                    Text(model.islandOnDevice ? "设备当前：已开启" : "设备当前：未开启")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("", isOn: $islandStaged)
                    .labelsHidden()
            }
            Picker("灵动岛布局", selection: $islandLayout) {
                ForEach(GXIslandLayout.all) { layout in
                    Text(layout.title).tag(layout.subtype)
                }
            }
            .disabled(!islandStaged)
            Text("经 Gester 通道写入支持标记 YlEtTtHlNesRBMal1CqRaA，选布局时同时写 ArtworkDeviceSubType\(model.currentSubtype.map { "（当前 \($0)）" } ?? "")。点「应用灵动岛」写入，注销或重启生效。刘海机型在 iOS 27.2 上可能只移位指示器、不渲染黑色胶囊，属系统硬件校验限制。")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button {
                confirmIsland = true
            } label: {
                Label(islandDirty ? "应用灵动岛（Gester 通道）" : "应用灵动岛（Gester 通道，无变化）",
                      systemImage: "capsule.portrait")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .facetGlassButton(prominent: true)
            .disabled(model.isBusy || !islandDirty)
            if let statusText {
                Text(statusText)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
        .onAppear { syncFromDevice() }
        .onChange(of: model.islandOnDevice) { _ in syncFromDevice(force: false) }
        .confirmationDialog("应用灵动岛？", isPresented: $confirmIsland, titleVisibility: .visible) {
            Button("写入并注销") { apply(respring: true) }
            Button("只写入，稍后注销") { apply(respring: false) }
            Button("取消", role: .cancel) {}
        } message: {
            Text("经 Gester 通道\(islandStaged ? "开启" : "关闭")灵动岛\(islandStaged && islandLayout != 0 ? "，布局 \(islandLayout)" : "")，写入前尽力备份，注销后生效。")
        }
    }

    private func syncFromDevice(force: Bool = true) {
        guard model.hasDocument else { return }
        if force && didSync { return }
        islandStaged = model.islandOnDevice
        islandLayout = 2972
        didSync = true
    }

    private func apply(respring: Bool) {
        let on = islandStaged
        let layout = islandLayout
        Task {
            let result = await model.applyIslandViaGester(on: on, layout: layout)
            statusText = result.text
            if result.success {
                islandStaged = model.islandOnDevice
                if respring { model.isRespringing = true }
            }
        }
    }
}

// MARK: - 预设分类（GestaltX CategoryView 适配）

struct GXCategoryView: View {
    let category: CapabilityCategory
    @ObservedObject var model: GestaltManager
    @State private var asksInternalBuild = false
    @State private var asksHardwareRestore = false

    var body: some View {
        Form {
            if category == .device {
                Section("设备标识") {
                    Toggle("更改型号名称", isOn: $model.changesName)
                        .eyeCareRow()
                    if model.changesName {
                        TextField("型号名称", text: $model.modelName)
                            .autocorrectionDisabled()
                            .eyeCareRow()
                        Text("可能需要重启设备后生效。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .eyeCareRow()
                    }
                    if let error = model.artworkEditingError {
                        Text(error.localizedDescription)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .eyeCareRow()
                    }
                }
                .disabled(model.artworkEditingError != nil)
            }
            if category == .intelligence {
                if model.snapshot?.source == .local && model.snapshot?.ownershipVerified == true {
                    Section {
                        Button("恢复硬件标识", role: .destructive) { asksHardwareRestore = true }
                            .disabled(model.changeCount > 0)
                            .eyeCareRow()
                    } footer: {
                        Text("只从该备份恢复原始产品类型、主板、CPU 与型号号码，AI 与地区设置保留。恢复后请重启并测试 Face ID 与听写。")
                    }
                }
                Section {
                    LabeledContent("当前地区代码", value: model.currentRegionCode ?? "—")
                        .eyeCareRow()
                    Picker("地区代码", selection: $model.regionCodeID) {
                        ForEach(RegionPreset.all) { Text(gxZH($0.title)).tag($0.id) }
                    }
                    .eyeCareRow()
                    if model.regionCodeID != "keep" {
                        Text("可能需要重启设备后生效。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .eyeCareRow()
                    }
                } footer: {
                    Text("只写地区代码字段。通常改地区代码就够了，不需要改销售地区。")
                }
                Section {
                    // Dimension 定案：销售地区只读显示，不写不联动。
                    LabeledContent("销售地区（只读）", value: model.salesInfo ?? "—")
                        .eyeCareRow()
                } footer: {
                    Text("销售地区按定案锁定：只读显示，不修改、不随地区代码联动。")
                }
                Section {
                    Picker("型号号码", selection: $model.modelID) {
                        ForEach(ModelPreset.all) { Text(gxZH($0.title)).tag($0.id) }
                    }
                    .eyeCareRow()
                    HStack(alignment: .firstTextBaseline) {
                        if model.modelID != "keep" {
                            Text("更改型号号码后可能需要重启设备。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        Button("还原") { Task { await model.restoreCapability(ModelPreset.restoration) } }
                            .font(.caption)
                            .buttonStyle(.borderless)
                            .disabled(!model.canRestore(ModelPreset.restoration))
                    }
                    .eyeCareRow()
                } footer: {
                    Text("所列值仅适用于 iPhone Air、iPhone 18 Pro 与 iPhone 18 Pro Max。选择与硬件不符的型号号码会让验机工具报告与出厂信息不一致。")
                }
            }
            Section {
                ForEach(Capability.all.filter { $0.category == category }) { capability in
                    VStack(alignment: .leading, spacing: 4) {
                        Picker(selection: Binding(
                            get: { model.choices[capability.id] ?? .keep },
                            set: {
                                if capability.requiresEnableConfirmation, $0 == .enable,
                                   model.choices[capability.id] != .enable {
                                    asksInternalBuild = true
                                    return
                                }
                                model.choices[capability.id] = $0
                            }
                        )) {
                            ForEach(capability.availableChoices) { choice in
                                let title = capability.id == "siriOnDevice" && choice == .disable
                                    ? "Restore Original" : choice.title
                                Text(gxZH(title)).tag(choice)
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text(gxZH(capability.title))
                                if capability.caution {
                                    Image(systemName: "exclamationmark.triangle")
                                        .font(.caption2)
                                        .foregroundStyle(.orange)
                                        .accessibilityLabel("实验性")
                                }
                            }
                        }
                        .pickerStyle(.menu)
                        Text(gxZH(capability.detail))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HStack(alignment: .firstTextBaseline) {
                            if (model.choices[capability.id] ?? .keep) != .keep {
                                Text(gxZH(capability.effectHint))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 8)
                            Button("还原") { Task { await model.restoreCapability(capability) } }
                                .font(.caption)
                                .buttonStyle(.borderless)
                                .disabled(!model.canRestore(capability))
                        }
                    }
                    .eyeCareRow()
                }
                if category == .device {
                    GXAdditionalOptionsRow(model: model)
                        .eyeCareRow()
                    GXWAPIPresetRow(model: model)
                        .eyeCareRow()
                }
            } header: {
                Text("预设")
            }
            if category == .ipad || category == .advanced {
                Section {
                    Text("实验性设置，应用前请先备份。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .eyeCareRow()
                }
            }
            if model.changeCount > 0 {
                Section {
                    NavigationLink("审查变更") { GXChangeReviewView(model: model, isSheet: false) }
                        .eyeCareRow()
                }
            }
        }
        .navigationTitle(gxZH(category.rawValue))
        .eyeCareList()
        .disabled(model.isBusy)
        .alert("恢复硬件标识", isPresented: $asksHardwareRestore) {
            Button("取消", role: .cancel) {}
            Button("恢复", role: .destructive) { Task { await model.restoreHardwareIdentity() } }
        } message: {
            Text("只恢复原始产品类型、主板、CPU 与型号号码，AI 与地区设置保留。恢复后请重启并测试 Face ID 与听写。")
        }
        .alert("启用内部版本？", isPresented: $asksInternalBuild) {
            Button("取消", role: .cancel) {}
            Button("启用", role: .destructive) {
                guard !model.isBusy, model.hasDocument else { return }
                model.choices["storage"] = .enable
            }
        } message: {
            Text("这会暂存系统级的 InternalBuild 标记，可能影响存储页之外的系统服务。应用前可以审查变更。")
        }
    }
}

struct GXAdditionalOptionsRow: View {
    @ObservedObject var model: GestaltManager

    private var support: Result<CachedOptionFlags, Error> {
        Result {
            guard let document = model.preview else { throw GestaltFailure("Load a document first.") }
            return try DeviceCacheOptions.flags(in: document)
        }
    }

    var body: some View {
        switch support {
        case .success:
            VStack(alignment: .leading, spacing: 8) {
                Picker("移除 CH/A 限制", selection: Binding(
                    get: { model.cacheOptionChoice },
                    set: { model.stageCacheOption($0) }
                )) {
                    ForEach(CacheOptionChoice.allCases) { choice in
                        Text(choice.title).tag(choice)
                    }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("cache-option-choice")
                Text("可能启用 Siri AI / Apple Intelligence 并解除 eSIM 添加限制；需要重启。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline) {
                    Spacer(minLength: 8)
                    Button("还原") { Task { await model.restoreCacheOption() } }
                        .font(.caption)
                        .buttonStyle(.borderless)
                        .disabled(!model.canRestoreCacheOption)
                        .accessibilityIdentifier("cache-option-revert")
                }
            }
        case .failure(let error):
            VStack(alignment: .leading, spacing: 4) {
                LabeledContent("移除 CH/A 限制") {
                    Text("不支持").foregroundStyle(.secondary)
                }
                Text(error.localizedDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct GXWAPIPresetRow: View {
    @ObservedObject var model: GestaltManager

    private var supported: Bool {
        guard let document = model.preview else { return false }
        return (try? DeviceCacheOptions.wapi(in: document)) != nil
    }

    var body: some View {
        if supported {
            VStack(alignment: .leading, spacing: 8) {
                Picker("WAPI", selection: Binding(get: { model.wapiChoice }, set: { model.stageWAPI($0) })) {
                    ForEach(WAPIChoice.allCases) { choice in Text(choice.title).tag(choice) }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("wapi-choice")
                Text("关闭后可能显示 Wi-Fi 入口而非 WLAN。重启后生效。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } else {
            LabeledContent("WAPI") {
                Text("不支持").foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - 字段编辑（GestaltX FieldsView 适配，销售地区锁定）

struct GXFieldsView: View {
    @ObservedObject var model: GestaltManager
    @State private var search = ""
    @State private var draft: FieldDraft?
    @State private var deletesKey: String?

    private var keys: [String] {
        // Preview applies staged presets. Reuse one snapshot while filtering so each value
        // lookup does not rebuild the complete document on the main actor.
        let extra = model.preview?.extra ?? [:]
        return extra.keys.sorted().filter { key in
            search.isEmpty || key.localizedCaseInsensitiveContains(search)
                || valueText(key, in: extra).localizedCaseInsensitiveContains(search)
        }
    }

    private func isSalesKey(_ key: String) -> Bool {
        key == GestaltKeys.regionInfo || key == GestaltKeys.legacyRegionInfo
    }

    private func valueText(_ key: String, in extra: [String: Any]? = nil) -> String {
        guard let value = (extra ?? model.preview?.extra)?[key] else { return "" }
        let type = PlistValueKind.detect(value)
        if type == .data { return String(format: gxZH("%lld bytes"), Int64((value as? Data)?.count ?? 0)) }
        return type.text(for: value)
    }

    var body: some View {
        List {
            if !model.hasDocument {
                EmptyStatePlaceholder("未打开文档", systemImage: "doc.text.magnifyingglass",
                                      description: Text("先在 MobileGestalt 页读取设备，或导入 plist 文件。"))
                    .eyeCareRow()
            } else {
                Section {
                    ForEach(keys, id: \.self) { key in
                        Button {
                            guard let value = model.preview?.extra[key] else { return }
                            let kind = PlistValueKind.detect(value)
                            draft = FieldDraft(originalKey: key, key: key, kind: kind,
                                               text: kind.text(for: value), originalValue: value)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(key)
                                        .font(.system(.subheadline, design: .monospaced))
                                        .foregroundStyle(.primary)
                                        .lineLimit(2)
                                    if isSalesKey(key) {
                                        Image(systemName: "lock.fill")
                                            .font(.caption2)
                                            .foregroundStyle(.orange)
                                        Text("销售地区（只读）")
                                            .font(.caption2)
                                            .foregroundStyle(.orange)
                                    }
                                    Spacer(minLength: 4)
                                    if let value = model.preview?.extra[key] {
                                        Text(gxZH(PlistValueKind.detect(value).rawValue))
                                            .font(.caption2)
                                            .foregroundStyle(Color.accentColor)
                                    }
                                }
                                Text(valueText(key))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                            .padding(.vertical, 5)
                        }
                        .eyeCareRow()
                        .swipeActions(allowsFullSwipe: false) {
                            if !isSalesKey(key) {
                                Button("删除") { deletesKey = key }.tint(.red)
                            }
                        }
                    }
                } header: {
                    Text("CacheExtra")
                }
                if keys.isEmpty {
                    EmptyStatePlaceholder("无结果", systemImage: "magnifyingglass",
                                          description: Text("没有与“\(search)”匹配的字段。"))
                        .eyeCareRow()
                }
            }
        }
        .navigationTitle("字段")
        .eyeCareList()
        .searchable(text: $search, prompt: "搜索键与值")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { draft = FieldDraft() } label: {
                    Image(systemName: "plus").accessibilityLabel("添加字段")
                }
                .disabled(!model.hasDocument || model.isBusy)
            }
        }
        .sheet(item: $draft) { GXFieldEditorView(model: model, draft: $0) }
        .disabled(model.isBusy)
        .alert("删除该字段？", isPresented: Binding(
            get: { deletesKey != nil },
            set: { if !$0 { deletesKey = nil } })) {
            Button("取消", role: .cancel) { deletesKey = nil }
            Button("删除", role: .destructive) {
                if let key = deletesKey { model.removeField(key) }
                deletesKey = nil
            }
        } message: {
            Text("删除只是暂存，点「应用变更」后才会改动设备文件。")
        }
    }
}

struct GXFieldEditorView: View {
    @ObservedObject var model: GestaltManager
    @State var draft: FieldDraft
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss

    private var isSalesKey: Bool {
        draft.originalKey == GestaltKeys.regionInfo
            || draft.originalKey == GestaltKeys.legacyRegionInfo
            || draft.key == GestaltKeys.regionInfo
            || draft.key == GestaltKeys.legacyRegionInfo
    }

    var body: some View {
        NavigationStack {
            Form {
                if isSalesKey {
                    Section {
                        Label("这是销售地区字段，按定案只读锁定：不改、不联动。改地区请用「智能」分类的地区代码预设。",
                              systemImage: "lock.fill")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                            .eyeCareRow()
                    }
                }
                Section("键") {
                    TextField("字段键", text: $draft.key)
                        .font(.system(.subheadline, design: .monospaced))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .disabled(isSalesKey)
                        .eyeCareRow()
                }
                Section("值") {
                    Picker("类型", selection: $draft.kind) {
                        ForEach(PlistValueKind.allCases) { Text(gxZH($0.rawValue)).tag($0) }
                    }
                    .disabled(isSalesKey)
                    .eyeCareRow()
                    TextEditor(text: $draft.text)
                        .font(.system(.subheadline, design: .monospaced))
                        .frame(minHeight: 150)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .disabled(isSalesKey)
                        .eyeCareRow()
                }
                if draft.kind == .array || draft.kind == .dictionary {
                    Section {
                        Text("使用 XML plist 片段，包含 array 或 dict 标签。嵌套的 Data 与数值类型会保留。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .eyeCareRow()
                    }
                } else if draft.kind == .data {
                    Section {
                        Text("Data 值使用 Base64 编码。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .eyeCareRow()
                    }
                }
                if let error {
                    Section {
                        Text(error)
                            .foregroundStyle(.red)
                            .font(.footnote)
                            .eyeCareRow()
                    }
                }
            }
            .navigationTitle(draft.originalKey == nil ? "添加字段" : "编辑字段")
            .navigationBarTitleDisplayMode(.inline)
            .eyeCareList()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("暂存") {
                        do { try model.stage(draft); dismiss() }
                        catch { self.error = error.localizedDescription }
                    }
                    .fontWeight(.semibold)
                    .disabled(isSalesKey)
                }
            }
        }
    }
}

// MARK: - 变更审查（GestaltX ChangeReviewView 适配）

struct GXChangeReviewView: View {
    @ObservedObject var model: GestaltManager
    var isSheet = true
    @Environment(\.dismiss) private var dismiss
    @State private var asksApply = false

    var body: some View {
        Group {
            if isSheet { NavigationStack { contents } } else { contents }
        }
    }

    private var contents: some View {
        List {
            Section {
                Label(model.sourceIsDevice ? "写入本机" : "保存本地文档",
                      systemImage: model.sourceIsDevice ? "iphone" : "doc.text")
                    .eyeCareRow()
                Text(model.sourceIsDevice
                     ? "写入前会创建备份，写入后回读比对。销售地区字段若会变化将拒绝写入。"
                     : "这只编辑已打开的文件。导出 plist 保存副本，系统文件不会改动。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .eyeCareRow()
            }
            if let message = model.message {
                Section {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .eyeCareRow()
                }
            }
            ForEach(model.changeKeys, id: \.self) { key in
                Section {
                    Text(key)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                        .eyeCareRow()
                    valueRow("变更前", value: model.snapshot?.document.extra[key])
                        .eyeCareRow()
                    valueRow("变更后", value: model.preview?.extra[key])
                        .eyeCareRow()
                    if let capability = Capability.all.first(where: { $0.keys.contains(key) }) {
                        Text(gxZH(capability.effectHint))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .eyeCareRow()
                    }
                }
            }
            ForEach(model.cacheDataChanges) { change in
                Section {
                    Text(verbatim: "CacheData · \(change.name)")
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                        .eyeCareRow()
                    valueRow("变更前", value: NSNumber(value: change.before))
                        .eyeCareRow()
                    valueRow("变更后", value: NSNumber(value: change.after))
                        .eyeCareRow()
                }
            }
            Section {
                Button(model.sourceIsDevice ? "应用到设备" : "保存本地变更") { asksApply = true }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .facetGlassButton(prominent: true)
                    .disabled(model.changeCount == 0 || model.isBusy)
                    .eyeCareRow()
                Button("放弃变更", role: .destructive) {
                    model.clearStaged()
                    dismiss()
                }
                .disabled(model.isBusy)
                .eyeCareRow()
            }
        }
        .navigationTitle("审查变更")
        .navigationBarTitleDisplayMode(.inline)
        .eyeCareList()
        .toolbar {
            if isSheet {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") { dismiss() }.disabled(model.isBusy)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                if model.isBusy { ProgressView() }
            }
        }
        .alert("应用这些变更？", isPresented: $asksApply) {
            Button("取消", role: .cancel) {}
            Button("应用") {
                Task {
                    await model.apply()
                    if model.changeCount == 0 { dismiss() }
                }
            }
        } message: {
            Text(model.sourceIsDevice
                 ? "错误的系统值可能影响设备行为。会保留一份已校验的备份，不会自动注销。"
                 : "保存编辑前会先备份当前本地文档。")
        }
    }

    private func valueRow(_ title: String, value: Any?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value.map { PlistValueKind.detect($0).text(for: $0) } ?? "不存在")
                .font(.system(.caption, design: .monospaced))
                .lineLimit(6)
                .textSelection(.enabled)
        }
    }
}

// MARK: - 备份（GestaltX BackupsView 适配，改名避让 Dimension BackupsView）

struct GXBackupsView: View {
    @ObservedObject var model: GestaltManager
    let share: (TemporaryExport) -> Void
    @State private var restores: BackupRecord?
    @State private var deletes: BackupRecord?
    @State private var hardwareRestore: BackupRecord?

    var body: some View {
        List {
            Section {
                Button { Task { await model.backup() } } label: {
                    Label("创建备份", systemImage: "plus.circle.fill")
                }
                .disabled(!model.hasDocument || model.isBusy)
                .eyeCareRow()
            } footer: {
                if model.changeCount > 0 {
                    Text("打开其他 plist 前，请先保存或放弃当前变更。")
                }
            }
            if model.backups.isEmpty {
                EmptyStatePlaceholder("暂无备份", systemImage: "externaldrive.badge.timemachine",
                                      description: Text("每次写入前都会自动创建备份。"))
                    .eyeCareRow()
            }
            ForEach(model.backups) { record in
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: record.source == .device ? "iphone" : "doc.text")
                                .foregroundStyle(Color.accentColor)
                            Text(gxZH(record.reason)).fontWeight(.medium)
                            Spacer()
                        }
                        Text(record.date, format: .dateTime.year().month().day().hour().minute().second())
                            .font(.subheadline)
                        Text((record.source == .device ? "设备备份" : "本地文件备份") + " · "
                             + ByteCountFormatter.string(fromByteCount: Int64(record.byteCount), countStyle: .file))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HStack {
                            Button("打开") { Task { await model.openBackup(record) } }
                                .disabled(model.changeCount > 0)
                            Spacer()
                            Button("导出") {
                                Task { if let url = await model.exportBackup(record) { share(url) } }
                            }
                            Spacer()
                            Button("恢复") { restores = record }
                                .disabled(model.changeCount > 0 || !model.hasDocument
                                          || (model.sourceIsDevice && record.source != .device))
                        }
                        .font(.subheadline)
                        .buttonStyle(.borderless)
                        .padding(.top, 6)
                        if record.source == .device && record.sha256 != nil {
                            Button("恢复硬件标识") { hardwareRestore = record }
                                .font(.subheadline)
                                .buttonStyle(.borderless)
                                .disabled(model.changeCount > 0 || !model.sourceIsDevice)
                        }
                    }
                    .padding(.vertical, 6)
                    .eyeCareRow()
                }
                .swipeActions(allowsFullSwipe: false) {
                    Button("删除") { deletes = record }.tint(.red)
                }
            }
        }
        .navigationTitle("备份")
        .eyeCareList()
        .disabled(model.isBusy)
        .task { await model.reloadBackups() }
        .refreshable { await model.reloadBackups() }
        .alert("恢复该备份？", isPresented: Binding(
            get: { restores != nil },
            set: { if !$0 { restores = nil } })) {
            Button("取消", role: .cancel) { restores = nil }
            Button("恢复") {
                if let record = restores { Task { await model.restore(record) } }
                restores = nil
            }
            .disabled(model.isBusy || model.changeCount > 0)
        } message: {
            Text("会先备份当前文档，设备恢复会在写入后校验。销售地区字段若与当前不一致将拒绝写入。")
        }
        .alert("删除该备份？", isPresented: Binding(
            get: { deletes != nil },
            set: { if !$0 { deletes = nil } })) {
            Button("取消", role: .cancel) { deletes = nil }
            Button("删除", role: .destructive) {
                if let record = deletes { Task { await model.deleteBackup(record) } }
                deletes = nil
            }
        } message: {
            Text("这会永久删除本地备份，不会改动设备文件。")
        }
        .alert("恢复硬件标识", isPresented: Binding(
            get: { hardwareRestore != nil },
            set: { if !$0 { hardwareRestore = nil } })) {
            Button("取消", role: .cancel) { hardwareRestore = nil }
            Button("恢复", role: .destructive) {
                if let record = hardwareRestore {
                    Task { await model.restoreHardwareIdentity(from: record) }
                }
                hardwareRestore = nil
            }
        } message: {
            Text("只恢复原始产品类型、主板、CPU 与型号号码，AI 与地区设置保留。恢复后请重启并测试 Face ID 与听写。")
        }
    }
}

// MARK: - 日志（GestaltX SessionLogView 适配，改名避让 WCLab 同名视图）

struct GXSessionLogView: View {
    @ObservedObject var model: GestaltManager
    @State private var export: TemporaryExport?

    private func shareLog() {
        let text = model.logs.joined(separator: "\n") + "\n"
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let name = "GestaltX-session-\(Int(Date.now.timeIntervalSince1970)).log"
        export = try? TemporaryExport(data: Data(text.utf8), name: name)
    }

    var body: some View {
        ScrollView {
            Text(model.logs.isEmpty ? "暂无活动。" : model.logs.joined(separator: "\n"))
                .font(.system(.caption, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .environment(\.layoutDirection, .leftToRight)
        }
        .navigationTitle("会话日志")
        .eyeCareList()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { shareLog() } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .disabled(model.logs.isEmpty)
                .accessibilityLabel("分享日志")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("清除") { model.clearLog() }
            }
        }
        .sheet(item: $export) { ShareSheet(export: $0) }
    }
}
