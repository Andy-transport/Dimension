// 虚拟定位：基于 Locus（ChrisMack32，MIT）源码融入 Dimension，UI 已汉化、
// 外置 LocalDevVPN 跳转改为 Dimension 内置隧道。完整许可见 LICENSE-Locus-MIT.txt。
import CoreLocation
import Foundation

@available(iOS 18.0, *)
struct SavedPlace: Identifiable, Codable, Equatable {
    var id: String { "\(latitude),\(longitude)" }
    var name: String
    var latitude: Double
    var longitude: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    static func load(key: String) -> [SavedPlace] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([SavedPlace].self, from: data) else {
            return []
        }
        return decoded
    }

    static func save(_ places: [SavedPlace], key: String) {
        if let data = try? JSONEncoder().encode(places) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
