// 内置隧道管理器：用 NETunnelProviderManager 启停随 Dimension 安装的
// DimensionTunnel Packet Tunnel 扩展（基于 LocalDevVPN，StosVPN License），
// 回环路由 10.7.0.1/32，不再跳外置 LocalDevVPN。
// 扩展 Bundle ID 占位 com.example.vitrea.Tunnel；真机重签时必须改成
// <主 App 真实 Bundle ID>.Tunnel（与 Widgets 同理，本地改 Info.plist），
// 本管理器按 Bundle.main.bundleIdentifier + ".Tunnel" 查找扩展。
// 签名证书需含 Packet Tunnel 权限
// （com.apple.developer.networking.networkextension / packet-tunnel-provider），
// 没有则保存/启动会失败，页面会提示回退外置 LocalDevVPN。

import Foundation
import NetworkExtension

@available(iOS 18.0, *)
final class DimensionTunnelManager: ObservableObject {
    static let shared = DimensionTunnelManager()

    @Published private(set) var status: NEVPNStatus = .disconnected
    @Published var lastError: String?

    private var manager: NETunnelProviderManager?
    private var observer: NSObjectProtocol?

    private var providerBundleIdentifier: String {
        (Bundle.main.bundleIdentifier ?? "com.example.vitrea") + ".Tunnel"
    }

    var isConnected: Bool { status == .connected }

    private init() {
        observer = NotificationCenter.default.addObserver(
            forName: .NEVPNStatusDidChange, object: nil, queue: .main
        ) { [weak self] note in
            guard let self,
                  let connection = note.object as? NEVPNConnection,
                  connection === self.manager?.connection else { return }
            self.status = connection.status
        }
        refresh()
    }

    func refresh() {
        NETunnelProviderManager.loadAllFromPreferences { [weak self] managers, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                self.manager = managers?.first {
                    ($0.protocolConfiguration as? NETunnelProviderProtocol)?
                        .providerBundleIdentifier == self.providerBundleIdentifier
                }
                self.status = self.manager?.connection.status ?? .disconnected
            }
        }
    }

    func start() {
        lastError = nil
        NETunnelProviderManager.loadAllFromPreferences { [weak self] managers, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let error {
                    self.lastError = "读取隧道配置失败：\(error.localizedDescription)"
                    return
                }
                let manager = managers?.first {
                    ($0.protocolConfiguration as? NETunnelProviderProtocol)?
                        .providerBundleIdentifier == self.providerBundleIdentifier
                } ?? NETunnelProviderManager()
                let proto = NETunnelProviderProtocol()
                proto.providerBundleIdentifier = self.providerBundleIdentifier
                proto.serverAddress = "10.7.0.1"
                proto.providerConfiguration = [
                    "TunnelIfaceIP": "10.7.1.1/32",
                    "TunnelPeerIP": "10.7.0.1/32",
                ]
                manager.protocolConfiguration = proto
                manager.localizedDescription = "Dimension 虚拟定位隧道"
                manager.isEnabled = true
                manager.saveToPreferences { [weak self] error in
                    DispatchQueue.main.async {
                        guard let self else { return }
                        if let error {
                            self.lastError = "保存隧道配置失败（多半是签名没有 Packet Tunnel 权限，可回退外置 LocalDevVPN）：\(error.localizedDescription)"
                            return
                        }
                        manager.loadFromPreferences { [weak self] error in
                            DispatchQueue.main.async {
                                guard let self else { return }
                                if let error {
                                    self.lastError = "加载隧道配置失败：\(error.localizedDescription)"
                                    return
                                }
                                self.manager = manager
                                do {
                                    try manager.connection.startVPNTunnel(options: [
                                        "TunnelIfaceIP": "10.7.1.1/32" as NSString,
                                        "TunnelPeerIP": "10.7.0.1/32" as NSString,
                                    ])
                                    self.status = manager.connection.status
                                } catch {
                                    self.lastError = "启动内置隧道失败（多半是签名没有 Packet Tunnel 权限，可回退外置 LocalDevVPN）：\(error.localizedDescription)"
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    func stop() {
        manager?.connection.stopVPNTunnel()
        status = .disconnected
    }
}

extension Notification.Name {
    static let dimensionVirtualLocationImportGPX = Notification.Name("dimensionVirtualLocationImportGPX")
}
