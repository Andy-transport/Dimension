import Foundation

struct Station: Identifiable, Hashable, Codable {
    var name: String
    var code: String      // 电报码，如 VNP
    var pinyin: String
    var abbr: String
    var id: String { code + name }
}

// 列车类型（2026-11-25 普速重排后口径：原 T 改 N、原 K 及无字头改 V；无 K/T/纯数字）
enum TrainType {
    static func name(for code: String) -> String {
        switch code.first {
        case "G": return "高速动车组"
        case "D": return "动车组"
        case "C": return "城际动车组"
        case "S": return "市域列车"
        case "Z": return "直达特快"
        case "N": return "特快"
        case "V": return "快速"
        case "Y": return "旅游列车"
        default: return "旅客列车"
        }
    }
    static let filterPrefixes = ["G", "D", "C", "S", "Z", "N", "V", "Y"]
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

// MARK: - 12306 实时结果

struct SeatInfo: Identifiable, Hashable {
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

struct LiveTrain: Identifiable, Hashable {
    var trainNo: String        // 12306 内部编号，查票价用
    var code: String           // 车次号，如 G693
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
    var remark: String
    var id: String { trainNo + code + departure }
    var typeName: String { TrainType.name(for: code) }
    var hasTicket: Bool { seats.contains { $0.hasTicket } }
    var durationText: String {
        let parts = duration.split(separator: ":")
        guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]) else { return duration }
        if h == 0 { return "\(m)分钟" }
        return m == 0 ? "\(h)小时" : "\(h)小时\(m)分"
    }
    /// HH:mm 转分钟（排序用），解析失败排最后
    var departureMin: Int {
        let p = departure.split(separator: ":")
        guard p.count == 2, let h = Int(p[0]), let m = Int(p[1]) else { return 9999 }
        return h * 60 + m
    }
}
