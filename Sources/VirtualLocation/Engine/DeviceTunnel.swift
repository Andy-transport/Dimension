// 虚拟定位：基于 Locus（ChrisMack32，MIT）源码融入 Dimension，UI 已汉化、
// 外置 LocalDevVPN 跳转改为 Dimension 内置隧道。完整许可见 LICENSE-Locus-MIT.txt。
import Foundation

@available(iOS 18.0, *)
enum TunnelConfig {
    /// LocalDevVPN / SideStore-style loopback tunnel endpoint.
    static let defaultIP = "10.7.0.1"
    static let defaultsKey = "dimension.virtualLocation.targetDeviceIP"

    static var targetIP: String {
        let stored = UserDefaults.standard.string(forKey: defaultsKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let stored, !stored.isEmpty else { return defaultIP }
        // LocalDevVPN now shows addresses as CIDR (`10.7.0.1/32`).
        let host = stored.split(separator: "/").first.map(String.init) ?? stored
        return host.isEmpty ? defaultIP : host
    }

    static func setTargetIP(_ value: String) {
        UserDefaults.standard.set(value, forKey: defaultsKey)
    }
}
