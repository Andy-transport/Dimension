// SPDX-License-Identifier: GPL-3.0-only
//
//  ResolutionTool.swift
//  分辨率工具：汉化融入 ResSet 27（Jond-ie/ResSet27，基于 ResSet16、
//  hotd0g）。写入复用 Dimension 现有 Hotd0g 沙盒机制与 NeoSpring
//  respring，不引入第二套 shim。机型分辨率数据 Displays.json 来自
//  ResSet 27（硬件标识 DeviceKit、像素尺寸 iOS Resolution）。
//

import SwiftUI
import UIKit

// MARK: - 机型分辨率目录

struct DisplayPreset: Codable, Identifiable {
    struct Model: Codable { let name: String; let ids: [String] }
    let width: Int
    let height: Int
    var models: [Model] = []
    var id: String { "\(width) × \(height)" }
    var ratio: Double { Double(height) / Double(width) }
    var names: String { models.map(\.name).joined(separator: "、") }

    static let catalog: [DisplayPreset] = {
        guard let url = Bundle.main.url(forResource: "Displays", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let rows = try? JSONDecoder().decode([DisplayPreset].self, from: data)
        else { return [] }
        return rows.sorted { $0.width < $1.width }
    }()
}

// MARK: - 写入（复用现有 Hotd0g）

enum ResolutionStore {
    static let plistPath =
        "/private/var/mobile/Library/Preferences/com.apple.iokit.IOMobileGraphicsFamily.plist"

    static func currentOverride() throws -> (width: Int, height: Int)? {
        guard let data = try Hotd0g.readOptional(plistPath) else { return nil }
        let dict = try PropertyListSerialization.propertyList(
            from: data, options: [], format: nil) as? [String: Any] ?? [:]
        guard let w = (dict["canvas_width"] as? NSNumber)?.intValue,
              let h = (dict["canvas_height"] as? NSNumber)?.intValue else { return nil }
        return (w, h)
    }

    static func setResolution(width: Int, height: Int) throws {
        guard (320...4096).contains(width), (480...4096).contains(height) else {
            throw Hotd0gError.io("分辨率超出安全范围（宽 320–4096、高 480–4096）")
        }
        var dict: [String: Any] = [:]
        if let data = try Hotd0g.readOptional(plistPath),
           let existing = try? PropertyListSerialization.propertyList(
               from: data, options: [], format: nil) as? [String: Any] {
            dict = existing
        }
        dict["canvas_width"] = width
        dict["canvas_height"] = height
        let data = try PropertyListSerialization.data(
            fromPropertyList: dict, format: .binary, options: 0)
        try Hotd0g.writeCreating(plistPath, data)
        guard let saved = try? currentOverride(),
              saved.width == width, saved.height == height else {
            throw Hotd0gError.io("写入后回读校验失败，分辨率可能未保存")
        }
    }

    static func resetResolution() throws {
        try Hotd0g.remove(plistPath)
    }
}

// MARK: - 界面（全中文）

struct ResolutionTool: View {
    @EnvironmentObject private var model: AppModel
    @State private var widthText = "\(Int(UIScreen.main.nativeBounds.width))"
    @State private var heightText = "\(Int(UIScreen.main.nativeBounds.height))"
    @State private var currentOverride: (width: Int, height: Int)?
    @State private var message: String?
    @State private var showingPresets = false
    @State private var lockedRatio: Double?
    @State private var showResetConfirmation = false
    @State private var connected = false
    @State private var isConnecting = false

    private var native: DisplayPreset {
        let size = UIScreen.main.nativeBounds
        return DisplayPreset(width: Int(size.width), height: Int(size.height))
    }

    private var deviceName: String {
        var info = utsname()
        uname(&info)
        let machine = withUnsafeBytes(of: &info.machine) {
            String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self)
        }
        let matches = DisplayPreset.catalog.filter {
            $0.models.contains { $0.ids.contains(machine) }
        }
        let row = matches.first { $0.id == native.id } ?? matches.first
        return row?.models.first { $0.ids.contains(machine) }?.name
            .components(separatedBy: " (").first ?? UIDevice.current.model
    }

    private var dimensions: DisplayPreset? {
        guard !isSavingInvalid, let w = Int(widthText), let h = Int(heightText)
        else { return nil }
        return DisplayPreset(width: w, height: h)
    }

    private var presetLabel: String {
        guard let row = dimensions else { return "自定义" }
        if row.id == native.id { return "原生" }
        return DisplayPreset.catalog.contains { $0.id == row.id } ? row.id : "自定义"
    }

    private var changed: Bool {
        dimensions?.width != (currentOverride?.width ?? native.width)
            || dimensions?.height != (currentOverride?.height ?? native.height)
    }

    private var isSavingInvalid: Bool {
        guard let width = Int(widthText), let height = Int(heightText) else { return true }
        return width < 320 || height < 480 || width > 4096 || height > 4096
    }

    var body: some View {
        List {
            Section {
                LabeledContent("当前设备", value: deviceName).eyeCareRow()
                LabeledContent("原生分辨率", value: native.id)
                    .monospacedDigit().eyeCareRow()
                LabeledContent("已保存", value: currentOverride.map {
                    "\($0.width) × \($0.height)"
                } ?? "—").monospacedDigit().eyeCareRow()
                LabeledContent("hotd0g", value: connected ? "已连接" : "未连接")
                    .eyeCareRow()
            } header: {
                Text("显示")
            } footer: {
                Text("实验性功能：改的是系统渲染画布尺寸，填错可能显示异常、触控错位。恢复办法：回到本页点「重置为原生分辨率」，或删除该偏好文件后重启。")
            }

            Section {
                Button { showingPresets = true } label: {
                    HStack {
                        Text("预设").foregroundStyle(.primary)
                        Spacer()
                        Text(presetLabel).monospacedDigit()
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.footnote.bold()).foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                }
                .eyeCareRow()
                dimensionField("宽度", text: input(width: true)).eyeCareRow()
                dimensionField("高度", text: input(width: false)).eyeCareRow()
                Toggle("锁定比例", isOn: Binding(
                    get: { lockedRatio != nil },
                    set: { lockedRatio = $0 ? dimensions?.ratio : nil }
                ))
                .disabled(dimensions == nil && lockedRatio == nil)
                .eyeCareRow()
                Button("保存分辨率") { saveResolution() }
                    .disabled(isSavingInvalid)
                    .eyeCareRow()
            } header: {
                HStack {
                    Text("像素")
                    Spacer()
                    if changed { Text("有未保存的更改").textCase(nil) }
                }
            } footer: {
                if let row = dimensions {
                    if abs(row.ratio / native.ratio - 1) > 0.005 {
                        Text("当前比例与本机屏幕比例不同，画面可能拉伸或留边。")
                    }
                } else {
                    Text("宽度 320–4096 px · 高度 480–4096 px")
                }
            }

            Section {
                Button {
                    model.respring()
                } label: {
                    Label("应用更改（注销）", systemImage: "arrow.clockwise")
                }
                .disabled(!connected)
                .eyeCareRow()

                Button("重置为原生分辨率", role: .destructive) {
                    showResetConfirmation = true
                }
                .disabled(currentOverride == nil)
                .eyeCareRow()
            } header: {
                Text("操作")
            } footer: {
                Text("先保存、再应用。注销后分辨率若没变，可能需要重启设备才生效。")
            }
        }
        .navigationTitle("分辨率")
        .navigationBarTitleDisplayMode(.inline)
        .eyeCareList()
        .sheet(isPresented: $showingPresets) {
            ResolutionPresetPicker(native: native, selectedID: dimensions?.id) { row in
                guard let row else { lockedRatio = nil; return }
                widthText = String(row.width)
                heightText = String(row.height)
                if lockedRatio != nil { lockedRatio = row.ratio }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") {
                    UIApplication.shared.sendAction(
                        #selector(UIResponder.resignFirstResponder),
                        to: nil, from: nil, for: nil)
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button { connect() } label: {
                    Label(isConnecting ? "连接中" : "刷新",
                          systemImage: "arrow.clockwise")
                }
                .disabled(isConnecting)
            }
        }
        .onAppear {
            refresh()
            lockedRatio = dimensions?.ratio
            if !connected { connect() }
        }
        .confirmationDialog("重置分辨率覆盖？", isPresented: $showResetConfirmation,
                            titleVisibility: .visible) {
            Button("重置为原生", role: .destructive) { resetResolution() }
            Button("取消", role: .cancel) { }
        } message: {
            Text("已保存的画布尺寸将被删除，注销或重启后恢复原生分辨率。")
        }
        .alert("分辨率", isPresented: .init(
            get: { message != nil },
            set: { if !$0 { message = nil } }
        )) {
            Button("好", role: .cancel) { }
        } message: {
            Text(message ?? "")
        }
    }

    private func input(width: Bool) -> Binding<String> {
        Binding(get: { width ? widthText : heightText }, set: { text in
            let digits = String(text.filter { $0.isASCII && $0.isNumber }.prefix(4))
            if width { widthText = digits } else { heightText = digits }
            guard let ratio = lockedRatio, let n = Double(digits), n > 0 else { return }
            if width { heightText = String(Int((n * ratio).rounded())) }
            else { widthText = String(Int((n / ratio).rounded())) }
        })
    }

    private func dimensionField(_ title: String, text: Binding<String>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField(title, text: text)
                .keyboardType(.numberPad)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .multilineTextAlignment(.trailing)
                .frame(minWidth: 80, maxWidth: 160)
                .monospacedDigit()
                .accessibilityLabel(title)
                .accessibilityValue(text.wrappedValue)
        }
    }

    private func connect() {
        guard !isConnecting else { return }
        isConnecting = true
        DispatchQueue.global(qos: .userInitiated).async {
            let ok = Hotd0g.connect()
            DispatchQueue.main.async {
                isConnecting = false
                connected = ok
                refresh()
                if !ok {
                    message = "hotd0g 未连接：请确认签名 Bundle ID 与证书 App ID 一致，且已开启 iCloud 云盘后重试。"
                }
            }
        }
    }

    private func refresh() {
        currentOverride = try? ResolutionStore.currentOverride()
        if let currentOverride {
            widthText = "\(currentOverride.width)"
            heightText = "\(currentOverride.height)"
        }
    }

    private func saveResolution() {
        guard let width = Int(widthText), let height = Int(heightText) else { return }
        do {
            try ResolutionStore.setResolution(width: width, height: height)
            refresh()
            message = "已保存 \(width) × \(height)，点「应用更改（注销）」生效。"
        } catch {
            message = error.localizedDescription
        }
    }

    private func resetResolution() {
        do {
            try ResolutionStore.resetResolution()
            currentOverride = nil
            widthText = "\(native.width)"
            heightText = "\(native.height)"
            if lockedRatio != nil { lockedRatio = native.ratio }
            message = "已删除分辨率覆盖，注销或重启后恢复原生。"
        } catch {
            message = error.localizedDescription
        }
    }
}

// MARK: - 预设选择（中文）

struct ResolutionPresetPicker: View {
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var padsExpanded = false
    let native: DisplayPreset
    let selectedID: String?
    let choose: (DisplayPreset?) -> Void

    var body: some View {
        NavigationStack {
            List {
                Group {
                    let current = DisplayPreset.catalog.first { $0.id == native.id } ?? native
                    let others = DisplayPreset.catalog.filter {
                        $0.id != native.id && matches($0)
                    }
                    let similar = others.filter { abs($0.ratio / native.ratio - 1) <= 0.005 }
                    let rest = others.filter { abs($0.ratio / native.ratio - 1) > 0.005 }
                    let pads = rest.filter { $0.names.hasPrefix("iPad") }
                    if matches(current) || "本机原生".contains(search) {
                        group("本机", [current])
                    } else if others.isEmpty {
                        Text("没有找到匹配的预设")
                            .foregroundStyle(.secondary)
                            .eyeCareRow()
                    }
                    group("相同比例", similar)
                    group("其他 iPhone", rest.filter { $0.names.hasPrefix("iPhone") })
                    if !pads.isEmpty {
                        if search.isEmpty {
                            DisclosureGroup("iPad", isExpanded: $padsExpanded) {
                                rows(pads)
                            }
                            .eyeCareRow()
                        } else {
                            group("iPad", pads)
                        }
                    }
                    if search.isEmpty {
                        Button("自定义尺寸") { choose(nil); dismiss() }
                            .eyeCareRow()
                    }
                }
            }
            .searchable(text: $search, prompt: "机型或尺寸")
            .navigationTitle("预设")
            .navigationBarTitleDisplayMode(.inline)
            .eyeCareList()
            .toolbar { Button("完成") { dismiss() } }
        }
    }

    private func matches(_ row: DisplayPreset) -> Bool {
        func normalize(_ s: String) -> String {
            s.lowercased()
                .replacingOccurrences(of: "×", with: "x")
                .replacingOccurrences(of: " ", with: "")
        }
        return search.isEmpty || normalize(row.names + " " + row.id).contains(normalize(search))
    }

    @ViewBuilder
    private func group(_ title: String, _ items: [DisplayPreset]) -> some View {
        if !items.isEmpty { Section(title) { rows(items) } }
    }

    private func rows(_ items: [DisplayPreset]) -> some View {
        ForEach(items) { row in
            let selected = row.id == selectedID
            Button {
                choose(row)
                UISelectionFeedbackGenerator().selectionChanged()
                dismiss()
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(row.id).monospacedDigit()
                            .foregroundStyle(.primary)
                        if !row.names.isEmpty {
                            Text(row.names).font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    if selected {
                        Image(systemName: "checkmark").foregroundStyle(.tint)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .eyeCareRow()
        }
    }
}
