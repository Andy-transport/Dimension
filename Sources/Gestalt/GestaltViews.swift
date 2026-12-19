// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 huamidev (GestaltX), adapted for Dimension.
// Preset categories, CacheExtra field editor, change review and backups.
import SwiftUI

extension Color { static let gestaltAccent = Color.blue }

struct CategoryView: View {
    let category: CapabilityCategory
    @EnvironmentObject private var model: GestaltManager
    @State private var asksInternalBuild = false
    @State private var asksHardwareRestore = false
    var body: some View {
        Form {
            if category == .display {
                Section {
                    Picker(L("Dynamic Island Layout"), selection: $model.subtype) {
                        Text(L("Keep Current")).tag(0)
                        Text("iPhone 14 Pro · 2556").tag(2556)
                        Text("iPhone 14 Pro Max · 2796").tag(2796)
                        Text("iPhone Air · 2736").tag(2736)
                        Text("iPhone 16 Pro · 2622").tag(2622)
                        Text("iPhone 16 Pro Max · 2868").tag(2868)
                    }
                    .onChange(of: model.subtype) { value in if value != 0 { model.choices["dynamicIsland"] = .keep } }
                    if let error = model.artworkEditingError {
                        Text(error.localizedDescription).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .eyeCareRow().disabled(model.artworkEditingError != nil)
            }
            if category == .device {
                Section(L("Device Identity")) {
                    Toggle(L("Change Model Name"), isOn: $model.changesName)
                    if model.changesName {
                        TextField(L("Model Name"), text: $model.modelName).autocorrectionDisabled()
                        Text(L("A device restart may be required.")).font(.caption).foregroundStyle(.secondary)
                    }
                    if let error = model.artworkEditingError {
                        Text(error.localizedDescription).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .eyeCareRow().disabled(model.artworkEditingError != nil)
            }
            if category == .intelligence {
                if model.snapshot?.source == .local && model.snapshot?.ownershipVerified == true {
                    Section {
                        Button(L("Restore Hardware Identity"), role: .destructive) { asksHardwareRestore = true }
                            .disabled(model.changeCount > 0)
                    } footer: {
                        Text(L("Restore only the original product, board, CPU and model number from this backup. AI and region settings are kept. Restart and test Face ID and dictation afterward."))
                    }
                    .eyeCareRow()
                }
                Section {
                    Picker(L("Region Code"), selection: $model.regionCodeID) {
                        ForEach(RegionPreset.all) { Text(L($0.title)).tag($0.id) }
                    }
                    if model.regionCodeID != "keep" { Text(L("A device restart may be required.")).font(.caption).foregroundStyle(.secondary) }
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L("Usually, changing the region code is enough. There is no need to change Sales Region."))
                        Text(L("* If you previously changed Sales Region, restore your device's original sales region and apply it first."))
                    }
                }
                .eyeCareRow()
                Section {
                    Picker(L("Sales Region"), selection: $model.regionID) {
                        ForEach(RegionPreset.all) { Text(L($0.title)).tag($0.id) }
                    }
                    if model.regionID != "keep" { Text(L("Restart the device after changing the region.")).font(.caption).foregroundStyle(.secondary) }
                } footer: {
                    Text(L("Changing the sales-region suffix may cause verification tools to report a mismatch with factory information."))
                }

                .eyeCareRow()
                Section {
                    Picker(L("Model Number"), selection: $model.modelID) {
                        ForEach(ModelPreset.all) { Text(L($0.title)).tag($0.id) }
                    }
                    HStack(alignment: .firstTextBaseline) {
                        if model.modelID != "keep" {
                            Text(L("A device restart may be required after changing the model number.")).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        Button(L("Revert")) { Task { await model.restoreCapability(ModelPreset.restoration) } }
                            .font(.caption).buttonStyle(.borderless)
                            .disabled(!model.canRestore(ModelPreset.restoration))
                    }
                } footer: {
                    Text(L("Listed values apply to iPhone Air, iPhone 18 Pro and iPhone 18 Pro Max only. Choosing a model number that does not match your hardware can make verification tools report a mismatch."))
                }

                .eyeCareRow()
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
                            if capability.id == "dynamicIsland" && $0 != .keep { model.subtype = 0 }
                        }
                    )) {
                        ForEach(capability.availableChoices) { choice in
                            let title = capability.id == "siriOnDevice" && choice == .disable
                                ? "Restore Original" : choice.title
                            Text(L(title)).tag(choice)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(L(capability.title))
                            if capability.caution {
                                Image(systemName: "exclamationmark.triangle").font(.caption2).foregroundStyle(.orange)
                                    .accessibilityLabel(L("Experimental"))
                            }
                        }
                    }.pickerStyle(.menu)
                    if capability.requiresEnableConfirmation || capability.id == "siriOnDevice" || capability.id == "siriAIMode" {
                        Text(L(capability.detail)).font(.caption).foregroundStyle(.secondary)
                    }
                    HStack(alignment: .firstTextBaseline) {
                        if (model.choices[capability.id] ?? .keep) != .keep {
                            Text(L(capability.effectHint)).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        Button(L("Revert")) { Task { await model.restoreCapability(capability) } }
                            .font(.caption).buttonStyle(.borderless)
                            .disabled(!model.canRestore(capability))
                    }
                    }
                }
                if category == .device {
                    AdditionalOptionsRow()
                    WAPIPresetRow()
                }
            } header: {
                Text(L("Presets"))
            }
            .eyeCareRow()
            if category == .ipad || category == .advanced {
                Section { Text(L("Experimental settings. Back up before applying.")).font(.footnote).foregroundStyle(.secondary) }
                .eyeCareRow()
            }
            if model.changeCount > 0 {
                Section { NavigationLink(L("Review Changes")) { ChangeReviewView(isSheet: false) } }
                .eyeCareRow()
            }
        }
        .eyeCareList()
        .navigationTitle(L(category.rawValue)).disabled(model.isBusy)
        .alert(L("Restore Hardware Identity"), isPresented: $asksHardwareRestore) {
            Button(L("Cancel"), role: .cancel) {}
            Button(L("Restore"), role: .destructive) { Task { await model.restoreHardwareIdentity() } }
        } message: {
            Text(L("Restore only the original product, board, CPU and model number from this backup. AI and region settings are kept. Restart and test Face ID and dictation afterward."))
        }
        .alert(L("Enable Internal Build?"), isPresented: $asksInternalBuild) {
            Button(L("Cancel"), role: .cancel) {}
            Button(L("Enable"), role: .destructive) {
                guard !model.isBusy, model.hasDocument else { return }
                model.choices["storage"] = .enable
            }
        } message: {
            Text(L("This stages the system-wide InternalBuild flag. It can affect system services beyond the storage screen. You can review the change before applying it."))
        }
    }
}

struct AdditionalOptionsRow: View {
    @EnvironmentObject private var model: GestaltManager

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
                Picker(L("Additional Options"), selection: Binding(
                    get: { model.cacheOptionChoice },
                    set: { model.stageCacheOption($0) }
                )) {
                    ForEach(CacheOptionChoice.allCases) { choice in
                        Text(choice.title).tag(choice)
                    }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("cache-option-choice")
                Text(L("Some changes require a device restart."))
                    .font(.caption).foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline) {
                    Spacer(minLength: 8)
                    Button(L("Revert")) { Task { await model.restoreCacheOption() } }
                        .font(.caption).buttonStyle(.borderless)
                        .disabled(!model.canRestoreCacheOption)
                        .accessibilityIdentifier("cache-option-revert")
                }
            }
        case .failure(let error):
            VStack(alignment: .leading, spacing: 4) {
                LabeledContent(L("Additional Options")) { Text(L("Unsupported")).foregroundStyle(.secondary) }
                Text(error.localizedDescription).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

struct WAPIPresetRow: View {
    @EnvironmentObject private var model: GestaltManager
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
                Text(L("Disabling may show a Wi-Fi entry instead of WLAN. Restart to apply."))
                    .font(.caption).foregroundStyle(.secondary)
            }
        } else {
            LabeledContent("WAPI") { Text(L("Unsupported")).foregroundStyle(.secondary) }
        }
    }
}

struct FieldsView: View {
    @EnvironmentObject private var model: GestaltManager
    @State private var search = ""
    @State private var draft: FieldDraft?
    @State private var deletesKey: String?
    private var keys: [String] {
        // Preview applies staged presets. Reuse one snapshot while filtering so each value
        // lookup does not rebuild the complete document on the main actor.
        let extra = model.preview?.extra ?? [:]
        return extra.keys.sorted().filter { key in
            search.isEmpty || key.localizedCaseInsensitiveContains(search) || valueText(key, in: extra).localizedCaseInsensitiveContains(search)
        }
    }
    private func valueText(_ key: String, in extra: [String: Any]? = nil) -> String {
        guard let value = (extra ?? model.preview?.extra)?[key] else { return "" }
        let type = PlistValueKind.detect(value)
        if type == .data { return String(format: L("%lld bytes"), Int64((value as? Data)?.count ?? 0)) }
        return type.text(for: value)
    }
    var body: some View {
        List {
            if !model.hasDocument {
                VStack(alignment: .leading, spacing: 6) {
                    Label(L("No Document Open"), systemImage: "doc.text.magnifyingglass").font(.headline)
                    Text(L("Read MobileGestalt first, or import this device's plist.")).font(.footnote).foregroundStyle(.secondary)
                }
            } else {
                Section {
                    ForEach(keys, id: \.self) { key in
                        Button {
                            guard let value = model.preview?.extra[key] else { return }
                            let kind = PlistValueKind.detect(value)
                            draft = FieldDraft(originalKey: key, key: key, kind: kind, text: kind.text(for: value), originalValue: value)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(key).font(.system(.subheadline, design: .monospaced)).foregroundStyle(.primary).lineLimit(2)
                                    Spacer(minLength: 4)
                                    if let value = model.preview?.extra[key] {
                                        Text(L(PlistValueKind.detect(value).rawValue)).font(.caption2).foregroundStyle(Color.gestaltAccent)
                                    }
                                }
                                Text(valueText(key)).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                            }.padding(.vertical, 5)
                        }
                        .swipeActions(allowsFullSwipe: false) { Button(L("Delete")) { deletesKey = key }.tint(.red) }
                    }
                } header: { Text("CacheExtra") }
                .eyeCareRow()
                if keys.isEmpty { Text(L("No matching fields.")).foregroundStyle(.secondary) }
            }
        }
        .eyeCareList()
        .navigationTitle(L("MG Control"))
        .searchable(text: $search, prompt: L("Search keys and values"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { draft = FieldDraft() } label: { Image(systemName: "plus").accessibilityLabel(L("Add Field")) }
                    .disabled(!model.hasDocument || model.isBusy)
            }
        }
        .sheet(item: $draft) { FieldEditorView(draft: $0).environmentObject(model) }.disabled(model.isBusy)
        .alert(L("Delete this field?"), isPresented: Binding(get: { deletesKey != nil }, set: { if !$0 { deletesKey = nil } })) {
            Button(L("Cancel"), role: .cancel) { deletesKey = nil }
            Button(L("Delete"), role: .destructive) { if let key = deletesKey { model.removeField(key) }; deletesKey = nil }
        } message: { Text(L("The deletion is staged. The device file changes only after you apply.")) }
    }
}

struct FieldEditorView: View {
    @State var draft: FieldDraft
    @State private var error: String?
    @EnvironmentObject private var model: GestaltManager
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Section(L("Key")) {
                    TextField(L("Field Key"), text: $draft.key).font(.system(.subheadline, design: .monospaced))
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                }
                .eyeCareRow()
                Section(L("Value")) {
                    Picker(L("Type"), selection: $draft.kind) { ForEach(PlistValueKind.allCases) { Text(L($0.rawValue)).tag($0) } }
                    TextEditor(text: $draft.text).font(.system(.subheadline, design: .monospaced))
                        .frame(minHeight: 150).textInputAutocapitalization(.never).autocorrectionDisabled()
                }

                .eyeCareRow()
                if draft.kind == .array || draft.kind == .dictionary {
                    Section { Text(L("Use an XML plist fragment, including the array or dict tags. Nested data and numeric types are preserved.")).font(.footnote).foregroundStyle(.secondary) }
                    .eyeCareRow()
                } else if draft.kind == .data {
                    Section { Text(L("Data values use Base64 encoding.")).font(.footnote).foregroundStyle(.secondary) }
                    .eyeCareRow()
                }
                if let error { Section { Text(error).foregroundStyle(.red).font(.footnote) } }
            }
            .eyeCareList()
            .navigationTitle(L(draft.originalKey == nil ? "Add Field" : "Edit Field"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Stage")) {
                        do { try model.stage(draft); dismiss() } catch { self.error = error.localizedDescription }
                    }.fontWeight(.semibold)
                }
            }
        }
    }
}

struct ChangeReviewView: View {
    var isSheet = true
    @EnvironmentObject private var model: GestaltManager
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
                Label(L(model.sourceIsDevice ? "Write to this device" : "Save local document"), systemImage: model.sourceIsDevice ? "iphone" : "doc.text")
                Text(L(model.sourceIsDevice ? "A backup is created before writing. The result is read back and compared." : "This edits the opened file in Dimension. Export it to save a copy; the system file is not changed."))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .eyeCareRow()
            if let message = model.message { Section { Text(message).font(.footnote).foregroundStyle(.red) } }
            ForEach(model.changeKeys, id: \.self) { key in
                Section {
                    Text(key).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                    valueRow("Before", value: model.snapshot?.document.extra[key])
                    valueRow("After", value: model.preview?.extra[key])
                    if let capability = Capability.all.first(where: { $0.keys.contains(key) }) {
                        Text(L(capability.effectHint)).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .eyeCareRow()
            }
            ForEach(model.cacheDataChanges) { change in
                Section {
                    Text(verbatim: "CacheData · \(change.name)")
                        .font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                    valueRow("Before", value: NSNumber(value: change.before))
                    valueRow("After", value: NSNumber(value: change.after))
                }
                .eyeCareRow()
            }
            Section {
                Button(L(model.sourceIsDevice ? "Apply to Device" : "Save Local Changes")) { asksApply = true }
                    .fontWeight(.semibold).disabled(model.changeCount == 0 || model.isBusy)
                Button(L("Discard Changes"), role: .destructive) { model.clearStaged(); dismiss() }.disabled(model.isBusy)
            }
            .eyeCareRow()
        }
        .eyeCareList()
        .navigationTitle(L("Review Changes")).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isSheet { ToolbarItem(placement: .cancellationAction) { Button(L("Done")) { dismiss() }.disabled(model.isBusy) } }
            ToolbarItem(placement: .topBarTrailing) { if model.isBusy { ProgressView() } }
        }
        .alert(L("Apply these changes?"), isPresented: $asksApply) {
            Button(L("Cancel"), role: .cancel) {}
            Button(L("Apply")) { Task { await model.apply(); if model.changeCount == 0 { dismiss() } } }
        } message: { Text(L(model.sourceIsDevice ? "Incorrect system values can affect device behavior. A verified backup will be kept. No respring is triggered automatically." : "The current local document will be backed up before saving your edits.")) }
    }
    private func valueRow(_ title: String, value: Any?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L(title)).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            Text(value.map { PlistValueKind.detect($0).text(for: $0) } ?? L("Not present"))
                .font(.system(.caption, design: .monospaced)).lineLimit(6).textSelection(.enabled)
        }
    }
}

struct GXBackupsView: View {
    let share: (TemporaryExport) -> Void
    @EnvironmentObject private var model: GestaltManager
    @State private var restores: BackupRecord?
    @State private var deletes: BackupRecord?
    @State private var hardwareRestore: BackupRecord?
    var body: some View {
        List {
            Section {
                Button { Task { await model.backup() } } label: { Label(L("Create Backup"), systemImage: "plus.circle.fill") }
                    .disabled(!model.hasDocument || model.isBusy)
            } footer: {
                if model.changeCount > 0 {
                    Text(L("Save or discard your current changes before opening another plist."))
                }
            }
            .eyeCareRow()
            if model.backups.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Label(L("No Backups"), systemImage: "externaldrive.badge.timemachine").font(.headline)
                    Text(L("A backup is created before each write.")).font(.footnote).foregroundStyle(.secondary)
                }
            }
            ForEach(model.backups) { record in
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: record.source == .device ? "iphone" : "doc.text").foregroundStyle(Color.gestaltAccent)
                            Text(L(record.reason)).fontWeight(.medium)
                            Spacer()
                        }
                        Text(record.date, format: .dateTime.year().month().day().hour().minute().second()).font(.subheadline)
                        Text(L(record.source == .device ? "Device Backup" : "Local File Backup") + " · " + ByteCountFormatter.string(fromByteCount: Int64(record.byteCount), countStyle: .file))
                            .font(.caption).foregroundStyle(.secondary)
                        HStack {
                            Button(L("Open")) { Task { await model.openBackup(record) } }
                                .disabled(model.changeCount > 0)
                            Spacer()
                            Button(L("Export")) { Task { if let url = await model.exportBackup(record) { share(url) } } }
                            Spacer()
                            Button(L("Restore")) { restores = record }
                                .disabled(model.changeCount > 0 || !model.hasDocument || (model.sourceIsDevice && record.source != .device))
                        }.font(.subheadline).buttonStyle(.borderless).padding(.top, 6)
                        if record.source == .device && record.sha256 != nil {
                            Button(L("Restore Hardware Identity")) { hardwareRestore = record }
                                .font(.subheadline).buttonStyle(.borderless)
                                .disabled(model.changeCount > 0 || !model.sourceIsDevice)
                        }
                    }.padding(.vertical, 6)
                }
                .eyeCareRow().swipeActions(allowsFullSwipe: false) { Button(L("Delete")) { deletes = record }.tint(.red) }
            }
        }
        .eyeCareList()
        .navigationTitle(L("Backups")).disabled(model.isBusy)
        .task { await model.reloadBackups() }
        .refreshable { await model.reloadBackups() }
        .alert(L("Restore this backup?"), isPresented: Binding(get: { restores != nil }, set: { if !$0 { restores = nil } })) {
            Button(L("Cancel"), role: .cancel) { restores = nil }
            Button(L("Restore")) { if let record = restores { Task { await model.restore(record) } }; restores = nil }
                .disabled(model.isBusy || model.changeCount > 0)
        } message: { Text(L("The current document is backed up first. Device restores are verified after writing.")) }
        .alert(L("Delete this backup?"), isPresented: Binding(get: { deletes != nil }, set: { if !$0 { deletes = nil } })) {
            Button(L("Cancel"), role: .cancel) { deletes = nil }
            Button(L("Delete"), role: .destructive) { if let record = deletes { Task { await model.deleteBackup(record) } }; deletes = nil }
        } message: { Text(L("This removes the local backup permanently. It does not change the device file.")) }
        .alert(L("Restore Hardware Identity"), isPresented: Binding(get: { hardwareRestore != nil }, set: { if !$0 { hardwareRestore = nil } })) {
            Button(L("Cancel"), role: .cancel) { hardwareRestore = nil }
            Button(L("Restore"), role: .destructive) {
                if let record = hardwareRestore { Task { await model.restoreHardwareIdentity(from: record) } }
                hardwareRestore = nil
            }
        } message: {
            Text(L("Restore only the original product, board, CPU and model number from this backup. AI and region settings are kept. Restart and test Face ID and dictation afterward."))
        }
    }
}

struct GXSessionLogView: View {
    @EnvironmentObject private var model: GestaltManager
    @State private var export: TemporaryExport?

    private func shareLog() {
        let text = model.logs.joined(separator: "\n") + "\n"
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let name = "Dimension-MobileGestalt-session-\(Int(Date.now.timeIntervalSince1970)).log"
        export = try? TemporaryExport(data: Data(text.utf8), name: name)
    }

    var body: some View {
        ScrollView {
            Text(model.logs.isEmpty ? L("No activity yet.") : model.logs.joined(separator: "\n"))
                .font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading).padding()
                .environment(\.layoutDirection, .leftToRight)
        }
        .eyeCareList()
        .navigationTitle(L("Session Log"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { shareLog() } label: { Image(systemName: "square.and.arrow.up") }
                    .disabled(model.logs.isEmpty)
                    .accessibilityLabel(L("Share Log"))
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(L("Clear")) { model.clearLog() }
            }
        }
        .sheet(item: $export) { ShareSheet(export: $0) }
    }
}

