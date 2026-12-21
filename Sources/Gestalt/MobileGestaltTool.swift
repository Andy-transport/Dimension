// SPDX-License-Identifier: GPL-3.0-only
//
//  MobileGestaltTool.swift
//  MobileGestalt 编辑：融入 GestaltX（huami1314/GestaltX，GPL-3.0，
//  基于 worse_query）。预设、CacheExtra 字段编辑、备份/还原、
//  plist 导入导出；respring 复用 Dimension 现有 NeoSpring。
//

import SwiftUI
import UniformTypeIdentifiers

struct MobileGestaltTool: View {
    // Lazily created only after the user taps Connect/Import on the intro
    // screen: entering this page must never run worse_query by itself
    // (1.1.7 auto-connected in .task and crashed on tap for the user).
    // NOTE: the manager must be observed by MobileGestaltMainView via
    // @ObservedObject. Holding it only in @State here (1.1.8/1.1.9) meant
    // isBusy/lastError/hasDocument changes never re-rendered the page:
    // it stayed on 未读取 with greyed presets and no failure section.
    @State private var model: GestaltManager?
    @State private var pendingConnect = false
    @State private var pendingImport = false

    var body: some View {
        Group {
            if let model {
                MobileGestaltMainView(model: model, autoConnect: pendingConnect, autoImport: pendingImport)
            } else {
                introList
            }
        }
    }

    private var introList: some View {
        List {
            Section {
                Label("修改 MobileGestalt 可能导致系统不稳定、功能异常，严重时需要恢复设备。写入前会自动备份，请先导出一份原始 plist 保存到电脑。", systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(.orange)
                    .eyeCareRow()
                Text("官方支持 iOS / iPadOS 27.0–27.3 beta 1（worse_query）；27.4 beta 有用户反馈可用，未官方确认。本页不按版本拦截，能否读取以实际结果为准。签名需带可用 App Group。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .eyeCareRow()
            }
            Section(L("Device")) {
                LabeledContent(L("Model"), value: UIDevice.current.model)
                    .eyeCareRow()
                LabeledContent("iOS", value: UIDevice.current.systemVersion)
                    .eyeCareRow()
                LabeledContent(L("Status"), value: L("Not Loaded"))
                    .eyeCareRow()
            }
            Section {
                Button {
                    let manager = GestaltManager()
                    manager.markConnecting()
                    pendingConnect = true
                    model = manager
                } label: {
                    Label("连接并读取 MobileGestalt", systemImage: "cpu")
                }
                .eyeCareRow()
                Button {
                    pendingConnect = false
                    pendingImport = true
                    model = GestaltManager()
                } label: {
                    Label(L("Import Plist"), systemImage: "square.and.arrow.down")
                }
                .eyeCareRow()
            } footer: {
                Text("点「连接」后才会尝试读取本机 MobileGestalt；连接失败会在本页显示原因，不影响其他工具。")
            }
        }
        .navigationTitle("MobileGestalt")
        .eyeCareList()
    }

}

private struct MobileGestaltMainView: View {
    @ObservedObject var model: GestaltManager
    @EnvironmentObject private var appModel: AppModel
    let autoConnect: Bool
    let autoImport: Bool
    @State private var sharesFile: TemporaryExport?
    @State private var showsChanges = false
    @State private var asksRespring = false
    @State private var asksImportedRestore = false
    @State private var showsImporter = false
    @State private var importOffer: PlistImportOffer?
    @State private var showsImportConfirmation = false
    @State private var didStartConnect = false

    var body: some View {
        List {
            Section {
                Label("修改 MobileGestalt 可能导致系统不稳定、功能异常，严重时需要恢复设备。写入前会自动备份，请先导出一份原始 plist 保存到电脑。", systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(.orange)
                    .eyeCareRow()
                Text("官方支持 iOS / iPadOS 27.0–27.3 beta 1（worse_query）；27.4 beta 有用户反馈可用，未官方确认。本页不按版本拦截，能否读取以实际结果为准。签名需带可用 App Group。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .eyeCareRow()
            }

            Section(L("Device")) {
                LabeledContent(L("Model"), value: model.hasDocument ? model.displayedName : UIDevice.current.model)
                    .eyeCareRow()
                LabeledContent("iOS", value: UIDevice.current.systemVersion)
                    .eyeCareRow()
                LabeledContent(L("Status"), value: (model.isBusy || (model.connectStartedAt != nil && model.connectOutcome == nil)) ? "连接中…" : model.hasDocument ? L(model.sourceIsDevice ? "Connected" : "Local File") : model.lastError != nil ? "读取失败" : L("Not Loaded"))
                    .eyeCareRow()
                if let started = model.connectStartedAt {
                    LabeledContent("上次尝试", value: started.formatted(date: .omitted, time: .standard))
                        .eyeCareRow()
                }
                if model.isBusy || (model.connectStartedAt != nil && model.connectOutcome == nil) {
                    HStack(spacing: 8) {
                        ProgressView()
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            Text("正在读取 MobileGestalt…已用 \(max(0, Int(context.date.timeIntervalSince(model.connectStartedAt ?? context.date)))) 秒（15 秒超时）")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .eyeCareRow()
                } else if let outcome = model.connectOutcome {
                    Label(outcome, systemImage: model.lastError == nil ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.footnote)
                        .foregroundStyle(model.lastError == nil ? .green : .red)
                        .eyeCareRow()
                }
                if let document = model.working {
                    LabeledContent("CacheExtra", value: String(document.extra.count))
                        .eyeCareRow()
                }
            }

            if let lastError = model.lastError, !model.isBusy {
                Section("读取失败") {
                    Label(lastError, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .eyeCareRow()
                    if let diagnostic = model.appGroupDiagnostic {
                        Text(diagnostic)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .eyeCareRow()
                    }
                    Text("iOS \(UIDevice.current.systemVersion)：官方支持 27.0–27.3 beta 1；更高版本 worse_query 可能已被封，读取失败不影响其他工具。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .eyeCareRow()
                    NavigationLink {
                        GXSessionLogView().environmentObject(model)
                    } label: {
                        Label(L("Session Log"), systemImage: "text.alignleft")
                    }
                    .eyeCareRow()
                }
            }

            Section {
                Button { model.markConnecting(); Task { await model.connect() } } label: {
                    Label(L(model.isBusy ? "Reading…" : model.hasDocument ? "Read Again" : "Read MobileGestalt"), systemImage: "arrow.clockwise")
                }
                .disabled(model.isBusy || model.changeCount > 0)
                .eyeCareRow()
                Button { showsImporter = true } label: {
                    Label(L("Import Plist"), systemImage: "square.and.arrow.down")
                }
                .disabled(model.isBusy || model.changeCount > 0)
                .eyeCareRow()
            } footer: {
                Text("导入的 plist 会先验证属于本机，验证通过才打开编辑。")
            }

            Section(L("Presets")) {
                ForEach(CapabilityCategory.allCases) { category in
                    NavigationLink {
                        CategoryView(category: category).environmentObject(model)
                    } label: {
                        Label(L(category.rawValue), systemImage: category.symbol)
                    }
                    .disabled(!model.hasDocument || model.isBusy)
                    .eyeCareRow()
                }
            }

            Section {
                NavigationLink {
                    FieldsView().environmentObject(model)
                } label: {
                    Label(L("MG Control"), systemImage: "slider.horizontal.3")
                }
                .disabled(!model.hasDocument || model.isBusy)
                .eyeCareRow()
                NavigationLink {
                    GXBackupsView(share: { sharesFile = $0 }).environmentObject(model)
                } label: {
                    Label(L("Backups"), systemImage: "clock.arrow.circlepath")
                }
                .eyeCareRow()
                NavigationLink {
                    GXSessionLogView().environmentObject(model)
                } label: {
                    Label(L("Session Log"), systemImage: "text.alignleft")
                }
                .eyeCareRow()
            }

            Section(L("Actions")) {
                if model.snapshot?.source == .local && model.snapshot?.ownershipVerified == true {
                    Button { asksImportedRestore = true } label: {
                        Label(L("Restore Imported Plist"), systemImage: "arrow.uturn.backward")
                    }
                    .disabled(!model.canRestoreImportedPlist)
                    .eyeCareRow()
                }
                Button { showsChanges = true } label: {
                    HStack {
                        Label(L("Apply Changes"), systemImage: "checkmark")
                        Spacer()
                        if model.changeCount > 0 {
                            Text(String(model.changeCount)).foregroundStyle(.secondary)
                        }
                    }
                }
                .disabled(model.changeCount == 0 || model.isBusy)
                .eyeCareRow()
                Button(role: .destructive) { model.clearStaged() } label: {
                    Label(L("Discard Changes"), systemImage: "xmark")
                }
                .disabled(model.changeCount == 0 || model.isBusy)
                .eyeCareRow()
                Button { Task { await model.backup() } } label: {
                    Label(L("Create Backup"), systemImage: "externaldrive.badge.plus")
                }
                .disabled(!model.hasDocument || model.isBusy)
                .eyeCareRow()
                Button {
                    if let export = model.exportDocument() { sharesFile = export }
                } label: {
                    Label(L("Export Plist"), systemImage: "square.and.arrow.up")
                }
                .disabled(!model.hasDocument || model.isBusy)
                .eyeCareRow()
                Button { asksRespring = true } label: {
                    Label(L("Respring"), systemImage: "arrow.trianglehead.2.clockwise.rotate.90")
                }
                .disabled(model.isBusy)
                .eyeCareRow()
            }

            if model.needsRespring {
                Section {
                    Label(L("Some changes require a device restart."), systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .eyeCareRow()
                }
            }
        }
        .navigationTitle("MobileGestalt")
        .eyeCareList()
        .environmentObject(model)
        .onAppear { if autoImport { showsImporter = true } }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if model.isBusy { ProgressView() }
            }
        }
        .task {
            // Runs only after the user tapped Connect on the intro screen
            // (model is nil until then). Import-only entry skips the device
            // read so importing never triggers worse_query either.
            guard !didStartConnect, autoConnect else { return }
            didStartConnect = true
            await model.reloadBackups()
            await model.connect()
        }
        .fileImporter(isPresented: $showsImporter,
                      allowedContentTypes: [.propertyList, .data],
                      allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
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
        .sheet(item: $sharesFile) { ShareSheet(export: $0) }
        .sheet(isPresented: $showsChanges) {
            ChangeReviewView().environmentObject(model)
        }
        .alert("MobileGestalt", isPresented: Binding(
            get: { model.message != nil && !showsChanges },
            set: { if !$0 { model.message = nil } }
        )) {
            Button(L("OK"), role: .cancel) { model.message = nil }
        } message: {
            Text(model.message ?? "")
        }
        .alert(L("Import Plist"), isPresented: $showsImportConfirmation) {
            Button(L("Cancel"), role: .cancel) {
                if let offer = importOffer { model.discardImport(offer) }
                importOffer = nil
            }
            Button(L("Import")) {
                guard let offer = importOffer else { return }
                importOffer = nil
                Task { await model.acceptImport(offer) }
            }
        } message: {
            Text(verbatim: (importOffer?.name ?? "") + "\n\n" + L("This plist has been verified for this device. Import it?"))
        }
        .alert(L("Restore Imported Plist"), isPresented: $asksImportedRestore) {
            Button(L("Cancel"), role: .cancel) {}
            Button(L("Restore"), role: .destructive) {
                Task { await model.restoreImportedPlist() }
            }
        } message: {
            Text(L("The current device file will be backed up before restoring. Restart the device afterward."))
        }
        .alert(L("Respring now?"), isPresented: $asksRespring) {
            Button(L("Cancel"), role: .cancel) {}
            Button(L("Respring")) { appModel.respring() }
        } message: {
            Text(L("This will attempt to restart SpringBoard using NeoSpring."))
        }
    }
}
