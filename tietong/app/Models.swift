import Foundation

struct Station: Identifiable, Hashable, Codable {
    var name: String
    var code: String      // 电报码，如 VNP
    var pinyin: String
    var abbr: String
    var id: String { code + name }
}

// 列车类型（2026-12-28 第二批动车组车次变更后口径：G 350km/h、T 300km/h、K 200–250km/h）
// 2026版《列车车次编排规定》速度等级：Z 最高160km/h、N 最高140km/h、V 最高120km/h；
// V 号段细分：V1–V5998 快速、V6001–V6998 普通旅客快车、V7001–V7998 普通旅客慢车。
// Z/N/V 标签只标字母+速度等级（V 带号段区分细分），不标中文；其余类型照旧标中文。
enum TrainType {
    /// 车次数字部分，如 V1550 -> 1550
    static func number(for code: String) -> Int? {
        Int(code.drop(while: { $0.isLetter }))
    }
    /// V 号段细分标签（无中文），非 V 或号段外返回 nil
    static func vRangeLabel(for code: String) -> String? {
        guard code.first == "V", let n = number(for: code) else { return nil }
        switch n {
        case 1...5998: return "V1–5998 120km/h"
        case 6001...6998: return "V6001–6998 120km/h"
        case 7001...7998: return "V7001–7998 120km/h"
        default: return nil
        }
    }
    static func name(for code: String) -> String {
        switch code.first {
        case "G": return "高速动车组"
        case "T": return "T 300km/h"
        case "K": return "K 200–250km/h"
        case "D": return "动车组"
        case "C": return "城际动车组"
        case "S": return "市域列车"
        case "Z": return "Z 160km/h"
        case "N": return "N 140km/h"
        case "V": return vRangeLabel(for: code) ?? "V 120km/h"
        case "Y": return "旅游列车"
        default: return "旅客列车"
        }
    }

    struct Filter: Identifiable {
        var id: String          // 唯一筛选键
        var label: String       // 胶囊文字
        var prefix: String      // 颜色取色字母
        var range: ClosedRange<Int>? = nil  // V 号段细分
        func matches(code: String) -> Bool {
            guard String(code.prefix(1)) == prefix else { return false }
            guard let range else { return true }
            guard let n = TrainType.number(for: code) else { return false }
            return range.contains(n)
        }
    }
    static let filters: [Filter] = [
        Filter(id: "G", label: "G 高速动车组", prefix: "G"),
        Filter(id: "T", label: "T 300km/h", prefix: "T"),
        Filter(id: "K", label: "K 200–250km/h", prefix: "K"),
        Filter(id: "D", label: "D 动车组", prefix: "D"),
        Filter(id: "C", label: "C 城际动车组", prefix: "C"),
        Filter(id: "S", label: "S 市域列车", prefix: "S"),
        Filter(id: "Z", label: "Z 160km/h", prefix: "Z"),
        Filter(id: "N", label: "N 140km/h", prefix: "N"),
        Filter(id: "V1", label: "V1–5998 120km/h", prefix: "V", range: 1...5998),
        Filter(id: "V6", label: "V6001–6998 120km/h", prefix: "V", range: 6001...6998),
        Filter(id: "V7", label: "V7001–7998 120km/h", prefix: "V", range: 7001...7998),
        Filter(id: "Y", label: "Y 旅游列车", prefix: "Y"),
    ]
    static func filter(id: String) -> Filter? { filters.first { $0.id == id } }
    static func matches(filterID: String, code: String) -> Bool {
        filter(id: filterID)?.matches(code: code) ?? false
    }
}

struct Sighting: Identifiable, Hashable, Codable {
    var date: String
    var emuNo: String
    var trainNo: String
    var id: String { date + emuNo + trainNo }

    var emuDisplay: String {
        let s = emuNo.replacingOccurrences(of: "-", with: "")
        guard s.count > 4 else { return emuNo }
        let idx = s.index(s.endIndex, offsetBy: -4)
        let tail = String(s[idx...])
        if tail.allSatisfy({ $0.isNumber }) {
            return String(s[..<idx]) + "-" + tail
        }
        return emuNo
    }
    var modelName: String {
        var s = emuNo.replacingOccurrences(of: "-", with: "")
        while let last = s.last, last.isNumber { s.removeLast() }
        return s
    }
    var dateText: String { String(date.prefix(16)) }
}

/// 离线数据包经停站时刻（原生交路时空图用，本地取，不联网）
struct TrainStop: Hashable, Codable {
    var stationName: String
    var arrive: String    // HH:mm
    var depart: String    // HH:mm
    var stationNo: Int
}

struct RoutingNode: Identifiable, Hashable, Codable {
    var code: String
    var subtitle: String
    var id: String { code + subtitle }
}
