import Foundation

struct Station: Identifiable, Hashable, Codable {
    var name: String
    var code: String      // 电报码，如 VNP
    var pinyin: String
    var abbr: String
    var id: String { code }
}

struct SeatInfo: Identifiable, Hashable, Codable {
    var name: String
    var availability: String   // 有 / 无 / 数字 / 候补
    var id: String { name }
    var hasTicket: Bool {
        if availability == "有" { return true }
        if let n = Int(availability), n > 0 { return true }
        return false
    }
    var availabilityText: String {
        if availability == "有" { return "有票" }
        if availability == "无" { return "无票" }
        if availability == "候补" { return "候补" }
        if Int(availability) != nil { return "余\(availability)张" }
        return availability
    }
}

struct TrainInfo: Identifiable, Hashable, Codable {
    var trainNo: String        // 12306 内部编号，查票价用
    var code: String           // 车次号，如 G1
    var fromCode: String
    var toCode: String
    var fromName: String
    var toName: String
    var startName: String      // 始发站
    var endName: String        // 终到站
    var departure: String      // HH:mm
    var arrival: String
    var duration: String       // HH:mm
    var canBuy: Bool
    var date: String           // yyyyMMdd
    var fromStationNo: String
    var toStationNo: String
    var seatTypes: String
    var seats: [SeatInfo]
    var prices: [String: String] = [:]   // 席别 -> 票价，查到后随结果缓存
    var remark: String
    var id: String { trainNo + code + departure }

    var typeName: String { TrainType.name(for: code) }
    var typeCategory: String { TrainType.category(for: code) }
    var hasTicket: Bool { seats.contains { $0.hasTicket } }
    var durationText: String {
        let parts = duration.split(separator: ":")
        guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]) else { return duration }
        if h == 0 { return "\(m)分钟" }
        return m == 0 ? "\(h)小时" : "\(h)小时\(m)分"
    }
}

enum TrainType {
    static func name(for code: String) -> String {
        guard let first = code.first else { return "旅客列车" }
        switch first {
        case "G": return "高速动车组"
        case "D": return "动车组"
        case "C": return "城际动车组"
        case "Z": return "直达特快"
        case "T": return "特快"
        case "K": return "快速"
        case "S": return "市郊列车"
        case "Y": return "旅游列车"
        case "L": return "临时旅客列车"
        default:
            return first.isNumber ? "普速旅客列车" : "旅客列车"
        }
    }
    // 筛选分类
    static func category(for code: String) -> String {
        guard let first = code.first else { return "普速" }
        switch first {
        case "G", "D", "C", "Z", "T", "K": return String(first)
        default: return "普速"
        }
    }
}

struct Sighting: Identifiable, Hashable, Codable {
    var date: String
    var emuNo: String
    var trainNo: String
    var id: String { date + emuNo + trainNo }

    var emuDisplay: String {
        // CRH2A2001 -> CRH2A-2001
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
        // CR400BF-5033 -> CR400BF ; CRH380AL1234 -> CRH380AL
        var s = emuNo.replacingOccurrences(of: "-", with: "")
        while let last = s.last, last.isNumber { s.removeLast() }
        return s
    }
    var dateText: String { String(date.prefix(16)) }
}

/// 12306 经停站时刻（原生交路时空图用）
struct TrainStop: Hashable, Codable {
    var stationName: String
    var arrive: String    // HH:mm，始发站可能为 --
    var depart: String    // HH:mm，终到站可能为 --
    var stationNo: Int
}

struct RoutingNode: Identifiable, Hashable, Codable {
    var code: String
    var subtitle: String
    var id: String { code + subtitle }
}
