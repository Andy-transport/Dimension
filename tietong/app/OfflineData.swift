import Foundation
import Compression

// MARK: - 离线时刻数据包（预置进包，完全离线）
// trains.json.gz：12,127 趟 / 3,293 站，服务期 2026-12-01 至 2027-03-06
// 来源 wensimehrp/chinese-railway-gtfs，CC BY 4.0，已做格式转换（关于页署名）

struct OfflineStop: Hashable {
    var stationIdx: Int
    var arriveMin: Int   // 开行日 00:00 起算分钟，可 >1440
    var departMin: Int
}

struct OfflineTrain: Identifiable, Hashable {
    var code: String
    var fromName: String
    var toName: String
    var service: String
    var stops: [OfflineStop]
    var id: String { code }
    var prefix: String { String(code.prefix(1)) }
    var typeName: String { TrainType.name(for: code) }
    var onlyFirstLast: Bool { stops.count <= 2 }
}

struct TrainResult: Identifiable, Hashable {
    var train: OfflineTrain
    var fromStop: OfflineStop
    var toStop: OfflineStop
    var id: String { train.code }
    var departMin: Int { fromStop.departMin }
    var arriveMin: Int { toStop.arriveMin }
    var durationMin: Int { max(0, arriveMin - departMin) }
}

final class OfflineData {
    static let shared = OfflineData()

    private(set) var meta: [String: Any] = [:]
    private(set) var stations: [Station] = []          // 下标即 stationIdx
    private var stationIndexByName: [String: Int] = [:]
    private var services: [String: [Bool]] = [:]
    private(set) var trains: [OfflineTrain] = []
    private var trainByCode: [String: OfflineTrain] = [:]
    private var trainsByStation: [Int: [Int]] = [:]   // stationIdx -> train 下标
    private(set) var loadError: String?

    var feedVersion: String { (meta["feed_version"] as? String) ?? "20261216" }
    var feedStartText: String { "2026-12-01" }
    var feedEndText: String { "2027-03-06" }
    var trainCount: Int { trains.count }
    var stationCount: Int { stations.count }

    // 日历基准 2026-12-01，共 96 天
    private let calendarBase: Date = {
        var c = DateComponents(); c.year = 2026; c.month = 12; c.day = 1
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return Calendar(identifier: .gregorian).date(from: c)!
    }()
    private let calendarDays = 96

    private init() { load() }

    func dayOffset(for date: Date) -> Int? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let d = cal.startOfDay(for: date)
        let base = cal.startOfDay(for: calendarBase)
        let off = cal.dateComponents([.day], from: base, to: d).day ?? -1
        return (0..<calendarDays).contains(off) ? off : nil
    }

    var packDateRange: ClosedRange<Date> {
        calendarBase...calendarBase.addingTimeInterval(TimeInterval(calendarDays - 1) * 86400)
    }

    func runs(_ train: OfflineTrain, on date: Date) -> Bool {
        guard let off = dayOffset(for: date), let days = services[train.service], off < days.count else { return false }
        return days[off]
    }

    /// 离线查询：出发站到到达站、按开行日历过滤
    func query(from: Station, to: Station, date: Date) -> [TrainResult] {
        guard let fi = stationIndexByName[from.name], let ti = stationIndexByName[to.name] else { return [] }
        var out: [TrainResult] = []
        for idx in trainsByStation[fi] ?? [] {
            let t = trains[idx]
            guard runs(t, on: date) else { continue }
            guard let fs = t.stops.first(where: { $0.stationIdx == fi }),
                  let ts = t.stops.first(where: { $0.stationIdx == ti }),
                  fs.departMin < ts.arriveMin || (t.stops.firstIndex(where: { $0.stationIdx == fi }) ?? 99) < (t.stops.firstIndex(where: { $0.stationIdx == ti }) ?? -1)
            else { continue }
            out.append(TrainResult(train: t, fromStop: fs, toStop: ts))
        }
        return out.sorted { $0.departMin < $1.departMin }
    }

    func stationName(_ idx: Int) -> String {
        stations.indices.contains(idx) ? stations[idx].name : ""
    }

    func searchStations(_ keyword: String) -> [Station] {
        let k = keyword.trimmingCharacters(in: .whitespaces)
        if k.isEmpty { return Array(stations.prefix(80)) }
        let up = k.uppercased()
        return stations.filter { $0.name.contains(k) || $0.code == up || $0.code.hasPrefix(up) }
            .sorted { ($0.name == k ? 0 : 1) < ($1.name == k ? 0 : 1) }
            .prefix(120).map { $0 }
    }

    /// 交路时空图用：按车次号取离线停站时刻（本地，不联网）
    func timetable(code: String) -> [TrainStop]? {
        let c = code.uppercased()
        let train = trainByCode[c] ?? c.split(separator: "/").compactMap { part -> OfflineTrain? in
            // G692/3 -> G692 或 G693
            let head = String(c.prefix(while: { $0.isLetter }))
            let digits = c.dropFirst(head.count).prefix(while: { $0.isNumber })
            if part == c.split(separator: "/").first { return trainByCode[head + digits] }
            let tail = String(part)
            let base = String(digits.dropLast(tail.count))
            return trainByCode[head + base + tail]
        }.first
        guard let t = train else { return nil }
        return t.stops.enumerated().map { i, s in
            TrainStop(stationName: stationName(s.stationIdx),
                      arrive: fmtMin(s.arriveMin), depart: fmtMin(s.departMin),
                      stationNo: i + 1)
        }
    }

    private func load() {
        guard let url = Bundle.main.url(forResource: "trains.json", withExtension: "gz"),
              let gz = try? Data(contentsOf: url) else {
            loadError = "离线数据包缺失"; return
        }
        guard let raw = Self.gunzip(gz),
              let obj = try? JSONSerialization.jsonObject(with: raw) as? [String: Any] else {
            loadError = "离线数据包解析失败"; return
        }
        meta = (obj["meta"] as? [String: Any]) ?? [:]
        let stArr = (obj["stations"] as? [[String]]) ?? []
        stations = stArr.map { Station(name: $0.count > 1 ? $0[1] : "", code: $0.first ?? "", pinyin: "", abbr: "") }
        for (i, s) in stations.enumerated() { stationIndexByName[s.name] = i }
        if let svc = obj["services"] as? [String: String] {
            services = svc.mapValues { $0.map { $0 == "1" } }
        }
        let trArr = (obj["trains"] as? [[String: Any]]) ?? []
        trains = trArr.compactMap { d in
            guard let code = d["c"] as? String else { return nil }
            let stopsRaw = (d["stops"] as? [[Int]]) ?? []
            let stops = stopsRaw.compactMap { a -> OfflineStop? in
                a.count >= 3 ? OfflineStop(stationIdx: a[0], arriveMin: a[1], departMin: a[2]) : nil
            }
            return OfflineTrain(code: code,
                                fromName: (d["from"] as? String) ?? "",
                                toName: (d["to"] as? String) ?? "",
                                service: (d["svc"] as? String) ?? "",
                                stops: stops)
        }
        for (i, t) in trains.enumerated() {
            trainByCode[t.code] = t
            for s in t.stops { trainsByStation[s.stationIdx, default: []].append(i) }
        }
        if trains.isEmpty { loadError = "离线数据包为空" }
    }

    /// gzip 解压：剥 gzip 头尾后用 Compression 框架 raw deflate 解码
    static func gunzip(_ data: Data) -> Data? {
        let bytes = [UInt8](data)
        guard bytes.count > 18, bytes[0] == 0x1f, bytes[1] == 0x8b, bytes[2] == 8 else { return nil }
        let flags = bytes[3]
        var pos = 10
        if flags & 0x04 != 0 { // FEXTRA
            guard pos + 2 <= bytes.count else { return nil }
            let xlen = Int(bytes[pos]) | (Int(bytes[pos + 1]) << 8)
            pos += 2 + xlen
        }
        if flags & 0x08 != 0 { // FNAME
            while pos < bytes.count, bytes[pos] != 0 { pos += 1 }
            pos += 1
        }
        if flags & 0x10 != 0 { // FCOMMENT
            while pos < bytes.count, bytes[pos] != 0 { pos += 1 }
            pos += 1
        }
        if flags & 0x02 != 0 { pos += 2 } // FHCRC
        guard pos < bytes.count - 8 else { return nil }
        let isize = Int(bytes[bytes.count - 4]) | (Int(bytes[bytes.count - 3]) << 8)
            | (Int(bytes[bytes.count - 2]) << 16) | (Int(bytes[bytes.count - 1]) << 24)
        guard isize > 0 else { return nil }
        let deflate = Array(bytes[pos..<(bytes.count - 8)])
        var dst = [UInt8](repeating: 0, count: isize)
        let written = deflate.withUnsafeBufferPointer { src -> Int in
            dst.withUnsafeMutableBufferPointer { d in
                compression_decode_buffer(d.baseAddress!, isize,
                                          src.baseAddress!, deflate.count,
                                          nil, COMPRESSION_ZLIB)
            }
        }
        guard written == isize else { return nil }
        return Data(dst)
    }
}

func fmtMin(_ m: Int) -> String {
    let v = ((m % 1440) + 1440) % 1440
    return String(format: "%02d:%02d", v / 60, v % 60)
}
func dayLabel(_ m: Int) -> String {
    switch m / 1440 { case 0: return ""; case 1: return "次日"; case 2: return "第三日"; default: return "第\(m / 1440 + 1)日" }
}
func fmtDuration(_ min: Int) -> String {
    min >= 60 ? "\(min / 60)时\(String(format: "%02d", min % 60))分" : "\(min)分"
}
