// 虚拟定位：基于 Locus（ChrisMack32，MIT）源码融入 Dimension，UI 已汉化、
// 外置 LocalDevVPN 跳转改为 Dimension 内置隧道。完整许可见 LICENSE-Locus-MIT.txt。
import SwiftUI
import UniformTypeIdentifiers

@available(iOS 18.0, *)
struct VirtualLocationSettingsView: View {
    @EnvironmentObject private var pairing: PairingStore
    @EnvironmentObject private var session: SpoofSession
    @Environment(\.dismiss) private var dismiss

    @State private var showImporter = false
    @State private var showPairOnDevice = false
    @State private var tunnelIP = TunnelConfig.targetIP
    @State private var tunnelConnected = VirtualTunnelProbe.isConnected
    @Environment(\.scenePhase) private var scenePhase

    private var supportsOnDevicePairing: Bool {
        if #available(iOS 27.0, *) { return true }
        return false
    }

    private var appVersion: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
        return build.isEmpty ? short : "\(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label {
                        Text(pairing.hasPairingFile ? "RPPairing 文件已导入" : "无配对文件")
                    } icon: {
                        Image(systemName: pairing.hasPairingFile ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(pairing.hasPairingFile ? LocusTheme.statusGood : LocusTheme.statusWarn)
                    }
                    .eyeCareRow()

                    if supportsOnDevicePairing {
                        Button {
                            showPairOnDevice = true
                        } label: {
                            Label("本机配对", systemImage: "iphone.gen3.radiowaves.left.and.right")
                        }
                        .eyeCareRow()
                    }

                    Button("导入 RPPairing 文件…") { showImporter = true }
                        .eyeCareRow()
                    Button("从剪贴板粘贴 RPPairing") {
                        do {
                            try pairing.importPairingFromClipboard()
                        } catch {
                            session.lastError = error.localizedDescription
                        }
                    }
                    .eyeCareRow()
                    if pairing.hasPairingFile {
                        Button("移除配对文件", role: .destructive) {
                            try? pairing.removePairing()
                        }
                        .eyeCareRow()
                    }
                } header: {
                    Text("开发者配对")
                } footer: {
                    Text(supportsOnDevicePairing
                         ? "iOS 27 用「本机配对」，不用电脑：Dimension 会广播可配对主机，在设置 › 隐私与安全性 › 开发者模式 › 与主机配对里确认 6 位代码。旧系统导入 idevice_pair 生成的 RPPairing 文件（不是 SideStore 的 .mobiledevicepairing）。"
                         : "导入 idevice_pair 生成的 RPPairing 文件（不是 SideStore 的 .mobiledevicepairing）。文件选择器不可用时可复制 plist 后用粘贴导入。")
                }

                Section {
                    TextField("隧道 IP", text: $tunnelIP)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit {
                            TunnelConfig.setTargetIP(tunnelIP)
                        }
                        .eyeCareRow()
                    LabeledContent("状态") {
                        Text(VirtualTunnelProbe.isConnected ? "已连接" : "未连接")
                            .foregroundStyle(VirtualTunnelProbe.isConnected ? LocusTheme.statusGood : LocusTheme.statusWarn)
                    }
                    .eyeCareRow()
                    Button("保存隧道 IP") {
                        TunnelConfig.setTargetIP(tunnelIP)
                    }
                    .eyeCareRow()
                    Button {
                        if tunnelConnected {
                            DimensionTunnelManager.shared.start()
                        } else {
                            DimensionTunnelManager.shared.start()
                        }
                    } label: {
                        Label(
                            tunnelConnected ? "内置隧道已连接（点按重新连接）" : "开启内置隧道",
                            systemImage: "lock.shield.fill"
                        )
                    }
                    .eyeCareRow()
                } header: {
                    Text("内置隧道")
                } footer: {
                    Text("传送前先开启内置隧道，默认隧道 IP 10.7.0.1。首次传送请连 Wi‑Fi，之后蜂窝网络也可继续。若开启失败，多半是签名证书没有 Packet Tunnel 权限，可回退外置 LocalDevVPN。")
                }

                Section("隐私") {
                    Text("全部在本机运行。收藏与最近记录只存本机，无统计、无账号、不上传。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .eyeCareRow()
                }

                Section("关于") {
                    LabeledContent("版本", value: appVersion).eyeCareRow()
                    LabeledContent("引擎", value: "idevice DVT 定位模拟").eyeCareRow()
                    Text("虚拟定位基于 Locus（MIT），定位注入使用 MIT 许可的 idevice FFI；内置隧道基于 LocalDevVPN（StosVPN License）。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .eyeCareRow()
                }

            }
            .eyeCareList()
            .navigationTitle("设置")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") {
                        TunnelConfig.setTargetIP(tunnelIP)
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showImporter) {
            PairingDocumentPicker(
                onPick: { url in
                    showImporter = false
                    do {
                        try pairing.importPairing(from: url)
                    } catch {
                        session.lastError = error.localizedDescription
                    }
                },
                onCancel: { showImporter = false }
            )
            .ignoresSafeArea()
        }
            .sheet(isPresented: $showPairOnDevice) {
                PairOnDeviceView()
                    .environmentObject(pairing)
            }
            .onAppear {
                tunnelConnected = VirtualTunnelProbe.isConnected
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    tunnelConnected = VirtualTunnelProbe.isConnected
                }
            }
        }
    }
}

@available(iOS 18.0, *)
struct PlacesView: View {
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var pairing: PairingStore
    @Environment(\.dismiss) private var dismiss

    @State private var placeToRename: SavedPlace?
    @State private var renameText = ""

    var body: some View {
        NavigationStack {
            List {
                Section("收藏") {
                    if session.favorites.isEmpty {
                        Text("在地图上给图钉加星即可收藏。")
                            .foregroundStyle(.secondary)
                            .eyeCareRow()
                    }
                    ForEach(session.favorites) { place in
                        placeButton(place)
                            .eyeCareRow()
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    session.removeFavorite(place)
                                } label: {
                                    Label("删除", systemImage: "trash.fill")
                                }
                                Button {
                                    placeToRename = place
                                    renameText = place.name
                                } label: {
                                    Label("重命名", systemImage: "pencil")
                                }
                                .tint(.gray)
                            }
                    }
                }

                Section("最近") {
                    if session.recents.isEmpty {
                        Text("传送记录会显示在这里。")
                            .foregroundStyle(.secondary)
                            .eyeCareRow()
                    }
                    ForEach(session.recents) { place in
                        placeButton(place)
                            .eyeCareRow()
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    session.removeRecent(place)
                                } label: {
                                    Label("删除", systemImage: "trash.fill")
                                }
                            }
                    }
                }
            }
            .eyeCareList()
            .navigationTitle("地点")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .alert("重命名收藏", isPresented: Binding(
                get: { placeToRename != nil },
                set: { if !$0 { placeToRename = nil } }
            )) {
                TextField("名称", text: $renameText)
                Button("取消", role: .cancel) {
                    placeToRename = nil
                }
                Button("保存") {
                    if let place = placeToRename {
                        session.renameFavorite(place, to: renameText)
                    }
                    placeToRename = nil
                }
            } message: {
                Text("取一个以后能认出的名字。")
            }
        }
    }

    private func placeButton(_ place: SavedPlace) -> some View {
        Button {
            session.teleport(to: place.coordinate, pairing: pairing)
            dismiss()
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(place.name).foregroundStyle(.primary)
                Text(String(format: "%.5f, %.5f", place.latitude, place.longitude))
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
        }
    }
}
