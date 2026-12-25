import Foundation
import Compression

// MARK: - 离线时刻数据包（预置进包，完全离线）
// trains.json.gz：12,208 趟 / 3,286 站，服务期 2026-12-04 至 2027-03-10（feed 20261219）
// 2026-12-28 调图后上游包严重不完整（无 T/K 新字头）；G1 已按用户提供的 12306
// 停站拆成调图前北京南→上海虹桥、调图后北京西→长沙南两趟。已知改号/改时刻的
// 旧 G315/G501/G505/G507 只保留到 12 月 27 日，替代车次全停站未核实，不编造。
// trains-prev.json.gz：上一版 12,127 趟 / 3,293 站（feed 20261216），仅作历史快照；
// 调图对比改在最新包内按所选日期取实际开行版本，不再把两个残缺快照当新旧图。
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
    /// 同一车次号调图前后可为两趟（如 G1），标识必须带区段与服务日历，不能只用车次号。
    var id: String {
        let first = stops.first?.departMin ?? -1
        let last = stops.last?.arriveMin ?? -1
        return "\(code)|\(fromName)|\(toName)|\(service)|\(first)|\(last)|\(stops.count)"
    }
    var prefix: String { String(code.prefix(1)) }
    var typeName: String { TrainType.name(for: code) }
    var onlyFirstLast: Bool { stops.count <= 2 }
}

struct TrainResult: Identifiable, Hashable {
    var train: OfflineTrain
    var fromStop: OfflineStop
    var toStop: OfflineStop
    var id: String { "\(train.id)|\(fromStop.stationIdx)|\(toStop.stationIdx)|\(fromStop.departMin)|\(toStop.arriveMin)" }
    var departMin: Int { fromStop.departMin }
    var arriveMin: Int { toStop.arriveMin }
    var durationMin: Int { max(0, arriveMin - departMin) }
}

final class OfflineData {
    static let shared = OfflineData(resource: "trains.json")
    /// 上一版数据包历史快照；当前对比不使用，保留作回滚核对，懒加载不拖慢首启
    static let previous = OfflineData(resource: "trains-prev.json")
    private let resource: String

    private(set) var meta: [String: Any] = [:]
    private(set) var stations: [Station] = []          // 下标即 stationIdx
    // 同名站一对多：离线包有 25 个站名各有两个电报码下标（坐标相同、同一车站），
    // 查询须对全部同名下标取并集，只取一个会漏掉停在另一个码下的车次。
    private var stationIndicesByName: [String: [Int]] = [:]
    private var services: [String: [Bool]] = [:]
    private(set) var trains: [OfflineTrain] = []
    private var trainByCode: [String: [OfflineTrain]] = [:]
    private var trainsByStation: [Int: [Int]] = [:]   // stationIdx -> train 下标
    private var passingBoardCache: [String: [PassingBoardEntry]] = [:]
    private(set) var loadError: String?

    var feedVersion: String { (meta["feed_version"] as? String) ?? "" }
    var feedStartText: String { Self.dateText(meta["feed_start"] as? String) }
    var feedEndText: String { Self.dateText(meta["feed_end"] as? String) }
    private static func dateText(_ ymd: String?) -> String {
        guard let ymd, ymd.count == 8 else { return ymd ?? "" }
        return "\(ymd.prefix(4))-\(ymd.dropFirst(4).prefix(2))-\(ymd.suffix(2))"
    }
    var trainCount: Int { trains.count }
    var stationCount: Int { stations.count }

    // 日历基准/天数读数据包 meta（calendar_base / calendar_days），换包不用改代码
    private var calendarBase: Date {
        let ymd = (meta["calendar_base"] as? String) ?? "20261204"
        var c = DateComponents()
        c.year = Int(ymd.prefix(4)); c.month = Int(ymd.dropFirst(4).prefix(2)); c.day = Int(ymd.suffix(2))
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return Calendar(identifier: .gregorian).date(from: c) ?? Date()
    }
    private var calendarDays: Int { (meta["calendar_days"] as? Int) ?? 97 }

    private init(resource: String) { self.resource = resource; load() }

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

    /// 2027 年一季度运行图实施日。调图后离线包不完整，界面必须明示。
    var adjustmentDate: Date {
        let ymd = (meta["adjustment_date"] as? String) ?? "20261228"
        var c = DateComponents()
        c.year = Int(ymd.prefix(4)); c.month = Int(ymd.dropFirst(4).prefix(2)); c.day = Int(ymd.suffix(2))
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return Calendar(identifier: .gregorian).date(from: c) ?? calendarBase
    }
    var postAdjustmentIncomplete: Bool { (meta["post_adjustment_incomplete"] as? Bool) ?? false }

    func isPostAdjustment(_ date: Date) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return cal.startOfDay(for: date) >= cal.startOfDay(for: adjustmentDate)
    }

    /// 默认对比日期必须跨过调图日：调图前不晚于 12 月 27 日，调图后不早于 12 月 28 日。
    func defaultCompareDates(today: Date = Date()) -> (before: Date, after: Date) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let range = packDateRange
        func clamp(_ date: Date) -> Date { min(max(cal.startOfDay(for: date), cal.startOfDay(for: range.lowerBound)), cal.startOfDay(for: range.upperBound)) }
        let adj = cal.startOfDay(for: adjustmentDate)
        let dayBeforeAdj = cal.date(byAdding: .day, value: -1, to: adj) ?? adj
        let now = clamp(today)
        if now < adj {
            return (now, clamp(adj))
        }
        return (clamp(dayBeforeAdj), now)
    }

    func runningCount(on date: Date) -> Int {
        trains.reduce(0) { $0 + (runs($1, on: date) ? 1 : 0) }
    }

    func serviceDateRange(for train: OfflineTrain) -> ClosedRange<Date>? {
        guard let days = services[train.service],
              let first = days.firstIndex(of: true),
              let last = days.lastIndex(of: true) else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let base = cal.startOfDay(for: calendarBase)
        guard let start = cal.date(byAdding: .day, value: first, to: base),
              let end = cal.date(byAdding: .day, value: last, to: base) else { return nil }
        return start...end
    }

    func serviceRangeText(for train: OfflineTrain) -> String {
        guard let range = serviceDateRange(for: train) else { return "开行日期未收录" }
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        f.dateFormat = "yyyy-MM-dd"
        return "\(f.string(from: range.lowerBound)) 至 \(f.string(from: range.upperBound))"
    }

    func runs(_ train: OfflineTrain, on date: Date) -> Bool {
        guard let off = dayOffset(for: date), let days = services[train.service], off < days.count else { return false }
        return days[off]
    }

    /// 离线查询：出发站到到达站、按开行日历过滤。
    /// 同名站（两个电报码）全部下标取并集、按车次去重，避免漏车。
    func query(from: Station, to: Station, date: Date) -> [TrainResult] {
        guard let fis = stationIndicesByName[from.name],
              let tis = stationIndicesByName[to.name] else { return [] }
        let fiSet = Set(fis), tiSet = Set(tis)
        var candidateIdx = Set<Int>()
        for fi in fis { candidateIdx.formUnion(trainsByStation[fi] ?? []) }
        var out: [TrainResult] = []
        for idx in candidateIdx {
            let t = trains[idx]
            guard runs(t, on: date) else { continue }
            guard let fs = t.stops.first(where: { fiSet.contains($0.stationIdx) }),
                  let ts = t.stops.first(where: { tiSet.contains($0.stationIdx) }),
                  fs.departMin < ts.arriveMin
                    || (t.stops.firstIndex(where: { fiSet.contains($0.stationIdx) }) ?? 99)
                        < (t.stops.firstIndex(where: { tiSet.contains($0.stationIdx) }) ?? -1)
            else { continue }
            out.append(TrainResult(train: t, fromStop: fs, toStop: ts))
        }
        return out.sorted { $0.departMin < $1.departMin }
    }

    /// 同名站的规范下标（第一个），供地图线网去重用
    func canonicalStationIdx(_ idx: Int) -> Int {
        guard stations.indices.contains(idx) else { return idx }
        return stationIndicesByName[stations[idx].name]?.first ?? idx
    }

    func stationName(_ idx: Int) -> String {
        stations.indices.contains(idx) ? stations[idx].name : ""
    }

    func searchStations(_ keyword: String) -> [Station] {
        let k = keyword.trimmingCharacters(in: .whitespaces)
        // 同名站只显示一个（两个电报码是同一车站，查询已合并）
        func dedupByName(_ list: [Station]) -> [Station] {
            var seen = Set<String>()
            return list.filter { seen.insert($0.name).inserted }
        }
        if k.isEmpty { return Array(dedupByName(stations).prefix(80)) }
        let up = k.uppercased()
        let matched = stations.filter { $0.name.contains(k) || $0.code == up || $0.code.hasPrefix(up) }
            .sorted { ($0.name == k ? 0 : 1) < ($1.name == k ? 0 : 1) }
        return Array(dedupByName(matched).prefix(120))
    }

    /// 交路时空图用：按车次号与日期取离线停站时刻（本地，不联网）。
    /// 同号多趟时取该日实际开行版；无日期上下文时默认今天。
    func timetable(code: String, on date: Date = Date()) -> [TrainStop]? {
        let c = code.uppercased()
        let train = train(code: c, on: date) ?? train(code: c) ?? c.split(separator: "/").compactMap { part -> OfflineTrain? in
            // G692/3 -> G692 或 G693
            let head = String(c.prefix(while: { $0.isLetter }))
            let digits = c.dropFirst(head.count).prefix(while: { $0.isNumber })
            if part == c.split(separator: "/").first {
                return train(code: head + String(digits), on: date) ?? train(code: head + String(digits))
            }
            let tail = String(part)
            let base = String(digits.dropLast(tail.count))
            return train(code: head + base + tail, on: date) ?? train(code: head + base + tail)
        }.first
        guard let t = train else { return nil }
        return t.stops.enumerated().map { i, s in
            TrainStop(stationName: stationName(s.stationIdx),
                      arrive: fmtMin(s.arriveMin), depart: fmtMin(s.departMin),
                      stationNo: i + 1)
        }
    }


    // MARK: - 线路区段运行图（离线停站序列推导走廊）

    /// 本车次停站序列即区段骨架；当日开行、停靠骨架站至少 2 站的全部车次同图。
    /// 返回骨架站名与各车次裁剪到区段内的停站（区间内中间站保留，站名线由此加密）。
    /// 区段由停站序列推导，非官方线路划分；缺中间站记录的车次只画已有停站，不编造。
    func corridorDiagram(trainCode: String, date: Date,
                         fromStation: String? = nil, toStation: String? = nil)
        -> (backbone: [String], nodes: [RoutingNode], timetables: [String: [TrainStop]], total: Int) {
        guard let base = train(code: trainCode, on: date) ?? train(code: trainCode) else { return ([], [], [:], 0) }
        return corridorDiagram(backboneStations: base.stops.map { stationName($0.stationIdx) },
                               date: date, fromStation: fromStation, toStation: toStation)
    }

    /// 以给定骨架站为区段（高速线路搜索直达运行图用）：当日停靠骨架站至少 2 站的
    /// 全部车次同图。骨架站须为离线包真实站名，查不到的站直接剔除不编造。
    func corridorDiagram(backboneStations: [String], date: Date,
                         fromStation: String? = nil, toStation: String? = nil)
        -> (backbone: [String], nodes: [RoutingNode], timetables: [String: [TrainStop]], total: Int) {
        var backbone = backboneStations.filter { stationIndicesByName[$0] != nil }
        guard backbone.count >= 2 else { return ([], [], [:], 0) }
        // 区段裁剪：按骨架站序取起终点之间
        if let f = fromStation, let t = toStation,
           let fi = backbone.firstIndex(of: f), let ti = backbone.firstIndex(of: t), fi != ti {
            backbone = Array(backbone[min(fi, ti)...max(fi, ti)])
        }
        let backboneSet = Set(backbone)
        var candidateIdx = Set<Int>()
        for name in backboneSet {
            for idx in stationIndicesByName[name] ?? [] {
                candidateIdx.formUnion(trainsByStation[idx] ?? [])
            }
        }
        var picked: [(train: OfflineTrain, stops: [TrainStop], firstMin: Int)] = []
        for idx in candidateIdx {
            let t = trains[idx]
            guard runs(t, on: date) else { continue }
            let names = t.stops.map { stationName($0.stationIdx) }
            let shared = names.indices.filter { backboneSet.contains(names[$0]) }
            guard shared.count >= 2, let lo = shared.min(), let hi = shared.max() else { continue }
            // 只保留区段范围内的停站（含区间中间站）
            let clipped = (lo...hi).map { i in
                TrainStop(stationName: names[i],
                          arrive: fmtMin(t.stops[i].arriveMin),
                          depart: fmtMin(t.stops[i].departMin),
                          stationNo: i + 1)
            }
            // 跨午夜车次分钟可 >1440，fmtMin 已取模，图内按到发顺序还原（见运行图 adjusted）
            picked.append((t, clipped, t.stops[lo].departMin))
        }
        picked.sort { $0.firstMin < $1.firstMin }
        // 同图上限 160 趟，超出按出发顺序截取并由界面注明总数
        let limited = Array(picked.prefix(160))
        let nodes = limited.map {
            RoutingNode(code: $0.train.code,
                        subtitle: "\($0.train.fromName) → \($0.train.toName)")
        }
        var timetables: [String: [TrainStop]] = [:]
        for item in limited where timetables[item.train.code] == nil {
            timetables[item.train.code] = item.stops
        }
        return (backbone, nodes, timetables, picked.count)
    }


    // MARK: - 按车次号查询（离线包，不联网）

    /// 车次号规范化：去空格、转大写（如 g21 -> G21）
    static func normalizedTrainCode(_ raw: String) -> String {
        raw.uppercased().filter { !$0.isWhitespace }
    }

    /// 精确车次号的全部版本（调图前后同号可有两趟），按开行起始日排序。
    func trains(code raw: String) -> [OfflineTrain] {
        let list = trainByCode[Self.normalizedTrainCode(raw)] ?? []
        return list.sorted { a, b in
            let ar = serviceDateRange(for: a)?.lowerBound ?? .distantFuture
            let br = serviceDateRange(for: b)?.lowerBound ?? .distantFuture
            if ar != br { return ar < br }
            return (a.stops.first?.departMin ?? 0) < (b.stops.first?.departMin ?? 0)
        }
    }

    /// 精确按车次号和日期查该日实际开行版；该日不开行返回 nil，不拿另一版冒充。
    func train(code raw: String, on date: Date) -> OfflineTrain? {
        trains(code: raw).filter { runs($0, on: date) }
            .sorted { ($0.stops.first?.departMin ?? 0) < ($1.stops.first?.departMin ?? 0) }
            .first
    }

    /// 无明确日期时的兼容入口：优先今天开行版，其次最近的未来版，再次最近的过去版。
    func train(code raw: String) -> OfflineTrain? {
        let list = trains(code: raw)
        guard !list.isEmpty else { return nil }
        if let today = train(code: raw, on: Date()) { return today }
        let now = Date()
        let future = list.filter { (serviceDateRange(for: $0)?.lowerBound ?? .distantPast) > now }
            .sorted { (serviceDateRange(for: $0)?.lowerBound ?? .distantFuture) < (serviceDateRange(for: $1)?.lowerBound ?? .distantFuture) }
        if let next = future.first { return next }
        return list.sorted { (serviceDateRange(for: $0)?.upperBound ?? .distantPast) > (serviceDateRange(for: $1)?.upperBound ?? .distantPast) }.first
    }

    /// 部分车次号候选：精确命中的全部版本排第一，其余按车次号前缀匹配。
    func searchTrains(_ raw: String, limit: Int = 50) -> [OfflineTrain] {
        let q = Self.normalizedTrainCode(raw)
        guard !q.isEmpty else { return [] }
        var out = trains(code: q)
        let rest = trains.filter { $0.code != q && $0.code.hasPrefix(q) }
            .sorted { a, b in
                // 同前缀下短号在前、数字小在前；同号多版按开行起始日
                if a.code.count != b.code.count { return a.code.count < b.code.count }
                if a.code != b.code { return a.code < b.code }
                let ar = serviceDateRange(for: a)?.lowerBound ?? .distantFuture
                let br = serviceDateRange(for: b)?.lowerBound ?? .distantFuture
                return ar < br
            }
        out.append(contentsOf: rest)
        return Array(out.prefix(limit))
    }

    func searchTrainCount(_ raw: String) -> Int {
        let q = Self.normalizedTrainCode(raw)
        guard !q.isEmpty else { return 0 }
        return trains.reduce(0) { $0 + ($1.code.hasPrefix(q) ? 1 : 0) }
    }

    func station(named name: String) -> Station? {
        stationIndicesByName[name]?.first.map { stations[$0] }
    }

    struct StationBoardEntry: Identifiable, Hashable {
        var train: OfflineTrain
        var stop: OfflineStop
        var id: String { train.id + "|board|" + String(stop.stationIdx) }
    }
    /// 车站大屏：某站某日全部出发/到达车次（离线图定；候车室/检票口离线包没有，不编造）
    func stationBoard(station: Station, date: Date, departures: Bool) -> [StationBoardEntry] {
        guard let indices = stationIndicesByName[station.name] else { return [] }
        let idxSet = Set(indices)
        var candidates = Set<Int>()
        for i in indices { candidates.formUnion(trainsByStation[i] ?? []) }
        var out: [StationBoardEntry] = []
        for idx in candidates {
            let t = trains[idx]
            guard runs(t, on: date),
                  let stop = t.stops.first(where: { idxSet.contains($0.stationIdx) }) else { continue }
            // 出发大屏不列终到本站的车（到站后不再出发）；到达大屏不列始发站
            if departures && t.stops.last?.stationIdx == stop.stationIdx { continue }
            if !departures && t.stops.first?.stationIdx == stop.stationIdx { continue }
            out.append(StationBoardEntry(train: t, stop: stop))
        }
        return out.sorted {
            (departures ? $0.stop.departMin : $0.stop.arriveMin)
                < (departures ? $1.stop.departMin : $1.stop.arriveMin)
        }
    }

    struct PassingBoardEntry: Identifiable, Hashable {
        var train: OfflineTrain
        var fromStop: OfflineStop   // 本站前一停站
        var toStop: OfflineStop     // 本站后一停站
        var estimatedMin: Int       // 预估通过分钟（推算，非图定）
        var support: Int            // 同区间停靠本站的证据车次
        var evidenceCount: Int      // 同区间有时长相近中间停站的证据车次
        var id: String { train.id + "|passing|" + String(fromStop.stationIdx) + "|" + String(toStop.stationIdx) }
    }

    /// 车站大屏「通过不停车」：离线包只有停站、没有通过时刻。
    /// 推导口径（宁可漏列、不乱报）：本站夹在该车相邻两停站 A→C 之间，
    /// 且同类车次（高铁组 G/D/C/T/K、普速组 Z/N/V 分开，避免京广新旧线混判）
    /// 中有多趟以 A…本站…C 顺序停靠、区间时长与该车相近（0.6–1.8 倍）；
    /// 支持车次 ≥3 且占同区间证据 ≥15%（成渝多线等平行走廊靠此剔除误判）。
    /// 通过时刻按证据车次中本站相对位置中位数推算，界面标「预估」，
    /// 不是图定通过时刻，可能漏列或有偏差，以车站公告为准。
    func stationPassingBoard(station: Station, date: Date) -> [PassingBoardEntry] {
        let cacheKey = station.name + "|" + String(dayOffset(for: date) ?? -1)
        if let cached = passingBoardCache[cacheKey] { return cached }
        let target = station.name
        func group(_ code: String) -> String {
            switch code.first {
            case "G", "D", "C", "T", "K": return "HSR"
            case "Z", "N", "V": return "CONV"
            default: return String(code.prefix(1))
            }
        }
        // 证据：停靠本站的车次中，A（本站前 6 站内）…本站…C（本站后 6 站内）
        var evidence: [String: [(duration: Int, fraction: Double)]] = [:]
        for t in trains {
            let names = t.stops.map { stationName($0.stationIdx) }
            guard let k = names.firstIndex(of: target) else { continue }
            let g = group(t.code)
            for i in max(0, k - 6)..<k {
                for j in (k + 1)..<min(names.count, k + 7) {
                    let a = names[i], c = names[j]
                    if a == c || a == target || c == target { continue }
                    let duration = t.stops[j].arriveMin - t.stops[i].departMin
                    guard duration > 0 else { continue }
                    let fraction = Double(t.stops[k].arriveMin - t.stops[i].departMin) / Double(duration)
                    evidence[a + "|" + c + "|" + g, default: []].append((duration, fraction))
                }
            }
        }
        guard !evidence.isEmpty else { passingBoardCache[cacheKey] = []; return [] }
        // 分母：同区间 A→C（中间有停站、时长相近）的全部证据车次时长
        var denominators: [String: [Int]] = [:]
        for t in trains {
            let names = t.stops.map { stationName($0.stationIdx) }
            let g = group(t.code)
            for i in names.indices {
                let upper = min(names.count, i + 14)
                guard i + 2 < upper else { continue }
                for j in (i + 2)..<upper {
                    let key = names[i] + "|" + names[j] + "|" + g
                    guard evidence[key] != nil else { continue }
                    let duration = t.stops[j].arriveMin - t.stops[i].departMin
                    if duration > 0 { denominators[key, default: []].append(duration) }
                }
            }
        }
        var out: [PassingBoardEntry] = []
        for t in trains where runs(t, on: date) {
            let names = t.stops.map { stationName($0.stationIdx) }
            if names.contains(target) || t.stops.count < 2 { continue }
            let g = group(t.code)
            for i in 0..<(names.count - 1) {
                let key = names[i] + "|" + names[i + 1] + "|" + g
                guard let ev = evidence[key] else { continue }
                let duration = t.stops[i + 1].arriveMin - t.stops[i].departMin
                guard duration > 0 else { continue }
                let lo = Double(duration) * 0.6, hi = Double(duration) * 1.8
                let support = ev.filter { Double($0.duration) >= lo && Double($0.duration) <= hi }
                let denom = (denominators[key] ?? []).filter { Double($0) >= lo && Double($0) <= hi }.count
                guard support.count >= 3, denom > 0,
                      Double(support.count) / Double(denom) >= 0.15 else { continue }
                let fractions = support.map { $0.fraction }.sorted()
                let median = fractions.count % 2 == 1
                    ? fractions[fractions.count / 2]
                    : (fractions[fractions.count / 2 - 1] + fractions[fractions.count / 2]) / 2
                guard median > 0.02, median < 0.98 else { continue }
                out.append(PassingBoardEntry(
                    train: t, fromStop: t.stops[i], toStop: t.stops[i + 1],
                    estimatedMin: t.stops[i].departMin + Int((median * Double(duration)).rounded()),
                    support: support.count, evidenceCount: denom))
            }
        }
        out.sort { $0.estimatedMin < $1.estimatedMin }
        passingBoardCache[cacheKey] = out
        return out
    }

    /// 整趟车的结果（始发站 -> 终到站），供车次号查询进详情
    func fullResult(for train: OfflineTrain) -> TrainResult? {
        guard let first = train.stops.first, let last = train.stops.last else { return nil }
        return TrainResult(train: train, fromStop: first, toStop: last)
    }

    // MARK: - 同城替代站（离线包站名推断，缺数据不编造组合）
    // 地区归属推断口径：以站名城市前缀为主——若某站名以另一站名为前缀
    // （如「锦州北」以「锦州」为前缀、「北京朝阳」以「北京」为前缀），
    // 归入该城市；城市站本身则收录所有同前缀站。少数站名不带城市前缀的
    // 常用站用下表人工补充（仅列确属该市的站）。推断不到的站只算它自己，
    // 不硬凑组合。结果页会标明每趟实际出发/到达站，请用户自行确认。

    private static let manualCityExtras: [String: [String]] = [
        "北京": ["清河", "大兴机场", "亦庄"],
        "武汉": ["汉口", "武昌", "天河机场"],
        "深圳": ["福田", "光明城"],
        "成都": ["天府机场", "双流机场", "犀浦"],
        "重庆": ["沙坪坝", "江北机场"],
        "南京": ["仙林", "江宁"],
        "天津": ["滨海", "滨海北", "军粮城北"],
        "上海": ["南翔北", "安亭北"],
        "杭州": ["临平南"],
        "郑州": ["新郑机场"],
        "青岛": ["红岛"],
        "福州": ["长乐东"],
        "济南": ["大明湖"],
        "石家庄": ["正定机场"],
        // 机场站（站名不带城市名，2026-12-18 审计补入；均已逐字核对离线包站表）
        "广州": ["白云机场北", "白云机场东"],
        "三亚": ["凤凰机场"],
        "徐州": ["观音机场"],
        "银川": ["河东机场"],
        "南宁": ["吴圩机场"],
        "兰州": ["中川机场东"],
    ]

    /// 该站所属城市名（推断不到返回站名本身）
    func cityName(forStationName name: String) -> String {
        // 人工补充表反查（如清河 -> 北京）
        for (city, extras) in Self.manualCityExtras where extras.contains(name) {
            return city
        }
        // 最长站名前缀：锦州北->锦州、北京朝阳->北京、石家庄北->石家庄
        var best: String? = nil
        for st in stations where st.name != name && name.hasPrefix(st.name) && st.name.count >= 2 {
            if best == nil || st.name.count > best!.count { best = st.name }
        }
        if let best { return best }
        // 兜底：去掉方向后缀后若有同前缀站（如某北/某南而某站本身不在包内）
        for suffix in ["北", "南", "东", "西"] where name.hasSuffix(suffix) && name.count > 2 {
            let base = String(name.dropLast())
            if stations.contains(where: { $0.name.hasPrefix(base) && $0.name != name }) {
                return base
            }
        }
        return name
    }

    /// 同城站列表（含本站，去重；推断不到同城站时只有本站）
    func sameCityStations(for station: Station) -> [Station] {
        let city = cityName(forStationName: station.name)
        var seen = Set<String>()
        var out: [Station] = []
        func add(_ st: Station) {
            if seen.insert(st.name).inserted { out.append(st) }
        }
        // 城市站本身排第一，其余同前缀站随后，人工补充站最后
        if let base = self.station(named: city) { add(base) }
        for st in stations where st.name.hasPrefix(city) { add(st) }
        for extra in Self.manualCityExtras[city] ?? [] {
            if let st = self.station(named: extra) { add(st) }
        }
        if out.isEmpty { add(station) }
        // 本站不在推断列表里时补上（如人工表外的站）
        if !seen.contains(station.name) { add(station) }
        return out
    }

    struct SameCityAlternative: Identifiable, Hashable {
        var from: Station
        var to: Station
        var result: TrainResult
        var id: String { result.id + "|" + from.name + "|" + to.name }
    }

    /// 同城其他站组合查询：出发城市站 × 到达城市站，排除原组合，按发车时刻排序
    func sameCityAlternatives(from: Station, to: Station, date: Date,
                              limit: Int = 60) -> [SameCityAlternative] {
        let fromCity = sameCityStations(for: from)
        let toCity = sameCityStations(for: to)
        guard fromCity.count > 1 || toCity.count > 1 else { return [] }
        var out: [SameCityAlternative] = []
        for f in fromCity {
            for t in toCity {
                if f.name == from.name && t.name == to.name { continue }
                if f.name == t.name { continue }
                for r in query(from: f, to: t, date: date) {
                    out.append(SameCityAlternative(from: f, to: t, result: r))
                }
            }
        }
        return Array(out.sorted { $0.result.departMin < $1.result.departMin }.prefix(limit))
    }

    // MARK: - 高速线路搜索（常用线路名表 + 离线停站走廊推导）
    // 高速铁路/客运专线尽量收全；骨架站均逐字核对离线包站表，核不到的站不写入（不编造）；运行图车次由
    // corridorDiagram 按停靠骨架站推导，非官方线路划分，界面注明。查不到如实提示。

    struct HighSpeedLine: Identifiable, Hashable {
        var name: String          // 如 京沪高铁
        var keywords: [String]    // 搜索别名，如 京沪 / 京沪线
        var backbone: [String]    // 骨架站（主要车站）
        var id: String { name }
        var routeText: String { "\(backbone.first ?? "") — \(backbone.last ?? "")" }
    }

    static let highSpeedLines: [HighSpeedLine] = [
        .init(name: "京沪高铁", keywords: ["京沪", "京沪线"], backbone: ["北京南", "天津南", "济南西", "徐州东", "南京南", "上海虹桥"]),
        .init(name: "京广高铁", keywords: ["京广", "京广线", "京港"], backbone: ["北京西", "石家庄", "郑州东", "武汉", "长沙南", "广州南"]),
        .init(name: "沪昆高铁", keywords: ["沪昆", "沪昆线"], backbone: ["上海虹桥", "杭州东", "南昌西", "长沙南", "贵阳北", "昆明南"]),
        .init(name: "哈大高铁", keywords: ["哈大", "哈大线"], backbone: ["哈尔滨西", "长春西", "沈阳北", "大连北"]),
        .init(name: "京沈高铁", keywords: ["京沈", "京哈"], backbone: ["北京朝阳", "承德南", "辽宁朝阳", "沈阳北"]),
        .init(name: "沪宁城际", keywords: ["沪宁", "沪宁线"], backbone: ["上海", "苏州", "无锡", "常州", "镇江", "南京"]),
        .init(name: "广深港高铁", keywords: ["广深港", "广深"], backbone: ["广州南", "虎门", "深圳北", "香港西九龙"]),
        .init(name: "杭深高铁", keywords: ["杭深", "杭福深", "东南沿海"], backbone: ["杭州东", "宁波", "温州南", "福州南", "厦门北", "深圳北"]),
        .init(name: "徐兰高铁", keywords: ["徐兰", "郑西", "西宝", "宝兰"], backbone: ["徐州东", "郑州东", "西安北", "兰州西"]),
        .init(name: "京津城际", keywords: ["京津", "京津线"], backbone: ["北京南", "武清", "天津"]),
        .init(name: "西成高铁", keywords: ["西成", "西成线"], backbone: ["西安北", "汉中", "广元", "成都东"]),
        .init(name: "成渝高铁", keywords: ["成渝", "成渝线"], backbone: ["成都东", "内江北", "重庆西"]),
        .init(name: "贵广高铁", keywords: ["贵广", "贵广线"], backbone: ["贵阳北", "桂林北", "贺州", "广州南"]),
        .init(name: "南广铁路", keywords: ["南广", "南广线"], backbone: ["南宁东", "梧州南", "广州南"]),
        .init(name: "合福高铁", keywords: ["合福", "合福线"], backbone: ["合肥南", "黄山北", "武夷山北", "福州"]),
        .init(name: "宁杭高铁", keywords: ["宁杭", "宁杭线"], backbone: ["南京南", "宜兴", "湖州", "杭州东"]),
        .init(name: "济青高铁", keywords: ["济青", "济青线"], backbone: ["济南东", "淄博北", "潍坊北", "青岛北"]),
        .init(name: "青盐铁路", keywords: ["青盐", "青连", "盐通"], backbone: ["青岛北", "日照西", "连云港", "盐城", "南通西", "上海虹桥"]),
        .init(name: "京雄城际", keywords: ["京雄", "京雄线"], backbone: ["北京西", "大兴机场", "雄安"]),
        .init(name: "津秦高铁", keywords: ["津秦", "津秦线"], backbone: ["天津西", "唐山", "秦皇岛"]),
        .init(name: "沈丹高铁", keywords: ["沈丹", "沈丹线"], backbone: ["沈阳", "本溪", "丹东"]),
        .init(name: "长珲城际", keywords: ["长珲", "吉珲"], backbone: ["长春", "吉林", "延吉西", "珲春"]),
        .init(name: "沪苏通铁路", keywords: ["沪苏通"], backbone: ["上海", "太仓", "南通西", "盐城"]),
        .init(name: "银兰高铁", keywords: ["银兰", "银中"], backbone: ["银川", "中卫南", "兰州西"]),
        .init(name: "兰新高铁", keywords: ["兰新", "兰新线"], backbone: ["兰州西", "西宁", "张掖西", "乌鲁木齐"]),
        .init(name: "南昆高铁", keywords: ["南昆", "云桂"], backbone: ["南宁东", "百色", "昆明南"]),
        .init(name: "渝贵铁路", keywords: ["渝贵", "渝贵线"], backbone: ["重庆西", "遵义", "贵阳北"]),
        .init(name: "成贵高铁", keywords: ["成贵", "成贵线"], backbone: ["成都东", "宜宾西", "毕节", "贵阳北"]),
        .init(name: "郑渝高铁", keywords: ["郑渝", "郑万", "万州"], backbone: ["郑州东", "襄阳东", "万州北", "重庆北"]),
        .init(name: "京张高铁", keywords: ["京张", "京张线"], backbone: ["北京北", "清河", "八达岭长城", "张家口"]),
        .init(name: "秦沈客运专线", keywords: ["秦沈", "秦沈客专", "秦沈线"], backbone: ["秦皇岛", "山海关", "绥中北", "兴城西", "葫芦岛北", "锦州南", "盘锦北", "台安", "辽中", "沈阳北"]),
        .init(name: "哈齐高铁", keywords: ["哈齐"], backbone: ["哈尔滨", "哈尔滨北", "肇东", "安达", "大庆西", "齐齐哈尔南"]),
        .init(name: "哈牡高铁", keywords: ["哈牡"], backbone: ["哈尔滨", "阿城北", "帽儿山西", "亚布力西", "牡丹江"]),
        .init(name: "哈佳铁路", keywords: ["哈佳"], backbone: ["哈尔滨", "宾西北", "方正", "依兰", "佳木斯"]),
        .init(name: "牡佳高铁", keywords: ["牡佳"], backbone: ["牡丹江", "林口南", "鸡西西", "七台河西", "双鸭山西", "佳木斯"]),
        .init(name: "盘营高铁", keywords: ["盘营"], backbone: ["盘锦北", "营口东", "盖州西", "大连北"]),
        .init(name: "沈白高铁", keywords: ["沈白"], backbone: ["沈阳北", "伯官", "抚顺", "新宾", "通化", "白山东", "长白山"]),
        .init(name: "郑太高铁", keywords: ["郑太"], backbone: ["郑州东", "焦作西", "晋城东", "长治东", "太原南"]),
        .init(name: "郑阜高铁", keywords: ["郑阜"], backbone: ["郑州航空港", "许昌北", "周口东", "阜阳西"]),
        .init(name: "商合杭高铁", keywords: ["商合杭"], backbone: ["商丘", "亳州南", "阜阳西", "淮南南", "合肥南", "芜湖", "宣城", "湖州", "杭州西"]),
        .init(name: "合安高铁", keywords: ["合安"], backbone: ["合肥南", "舒城东", "桐城东", "安庆西", "安庆"]),
        .init(name: "安九高铁", keywords: ["安九"], backbone: ["安庆", "潜山", "太湖南", "宿松东", "黄梅东", "庐山", "九江"]),
        .init(name: "昌景黄高铁", keywords: ["昌景黄"], backbone: ["南昌东", "进贤北", "鄱阳", "景德镇北", "黟县东", "黄山北"]),
        .init(name: "杭台高铁", keywords: ["杭台"], backbone: ["杭州东", "绍兴北", "嵊州新昌", "天台山", "临海", "台州", "温岭"]),
        .init(name: "沪苏湖高铁", keywords: ["沪苏湖"], backbone: ["上海虹桥", "上海松江", "苏州南", "湖州南浔", "湖州东", "湖州"]),
        .init(name: "沪宁沿江高铁", keywords: ["沪宁沿江", "南沿江"], backbone: ["南京南", "句容", "金坛", "武进", "江阴", "张家港", "常熟", "太仓", "上海虹桥"]),
        .init(name: "连镇高铁", keywords: ["连镇"], backbone: ["连云港", "灌云", "涟水", "淮安东", "宝应", "扬州东", "镇江"]),
        .init(name: "日兰高铁", keywords: ["日兰", "鲁南"], backbone: ["日照西", "临沂北", "费县北", "曲阜东", "济宁北", "菏泽东", "兰考南"]),
        .init(name: "济郑高铁", keywords: ["济郑"], backbone: ["济南西", "茌平南", "聊城西", "濮阳东", "滑浚", "卫辉南", "新乡南", "郑州东"]),
        .init(name: "石济高铁", keywords: ["石济"], backbone: ["石家庄", "衡水北", "德州东", "齐河", "济南东"]),
        .init(name: "石太客运专线", keywords: ["石太", "石太客专"], backbone: ["石家庄北", "石家庄", "阳泉北", "太原南", "太原"]),
        .init(name: "大西高铁", keywords: ["大西"], backbone: ["大同南", "朔州东", "忻州西", "太原南", "临汾西", "运城北", "西安北"]),
        .init(name: "张大高铁", keywords: ["张大"], backbone: ["张家口", "怀安", "天镇", "阳高南", "大同南"]),
        .init(name: "西银高铁", keywords: ["西银", "银西"], backbone: ["西安北", "咸阳北", "乾县", "彬州东", "庆阳", "吴忠", "银川"]),
        .init(name: "兰张高铁", keywords: ["兰张"], backbone: ["兰州西", "兰州", "永登北", "天祝西", "古浪北", "武威东"]),
        .init(name: "川青铁路", keywords: ["川青", "成兰"], backbone: ["成都东", "三星堆", "绵竹南", "安州", "茂县", "镇江关", "松潘", "黄龙九寨", "黄胜关"]),
        .init(name: "贵南高铁", keywords: ["贵南"], backbone: ["贵阳北", "都匀东", "独山东", "荔波", "河池西", "都安", "南宁北", "南宁东"]),
        .init(name: "南凭高铁", keywords: ["南凭"], backbone: ["南宁", "吴圩机场", "扶绥南", "崇左南", "宁明东", "龙州", "凭祥"]),
        .init(name: "广汕高铁", keywords: ["广汕"], backbone: ["广州新塘", "增城", "罗浮山", "博罗", "惠州南", "惠东南", "汕尾"]),
        .init(name: "汕汕高铁", keywords: ["汕汕"], backbone: ["汕头", "汕头南", "潮南", "惠来", "陆丰东", "汕尾"]),
        .init(name: "梅汕高铁", keywords: ["梅汕"], backbone: ["梅州西", "畲江北", "丰顺东", "揭阳", "潮汕"]),
        .init(name: "赣深高铁", keywords: ["赣深"], backbone: ["赣州西", "龙南东", "定南南", "龙川西", "河源北", "博罗北", "东莞南", "光明城", "深圳北"]),
        .init(name: "汉十高铁", keywords: ["汉十"], backbone: ["汉口", "孝感东", "随州南", "襄阳东", "丹江口", "武当山西", "十堰东"]),
        .init(name: "黔常铁路", keywords: ["黔常"], backbone: ["黔江", "咸丰", "来凤", "龙山北", "桑植", "张家界西", "桃源", "常德"]),
        .init(name: "龙龙高铁", keywords: ["龙龙"], backbone: ["龙岩", "上杭", "武平", "梅州西"]),
        .init(name: "温福高铁", keywords: ["温福"], backbone: ["温州南", "瑞安", "苍南", "福鼎", "霞浦", "宁德", "福州南"]),
        .init(name: "福厦高铁", keywords: ["福厦"], backbone: ["福州南", "福清西", "莆田", "泉港", "泉州东", "泉州南", "厦门北", "漳州"]),
        .init(name: "津保铁路", keywords: ["津保"], backbone: ["天津西", "胜芳", "霸州西", "白沟", "白洋淀", "保定"]),
        .init(name: "京唐城际", keywords: ["京唐"], backbone: ["北京通州", "燕郊", "大厂", "香河", "宝坻", "玉田南", "唐山"]),
        .init(name: "京滨城际", keywords: ["京滨"], backbone: ["北京通州", "宝坻", "北辰", "滨海西", "滨海"]),
        .init(name: "唐曹铁路", keywords: ["唐曹"], backbone: ["唐山", "唐山北", "曹妃甸东", "曹妃甸港"]),
        .init(name: "雄商高铁", keywords: ["雄商", "京雄商", "京九高铁雄商段"], backbone: ["雄安", "任丘西", "衡水南", "枣强南", "清河西", "临清东", "聊城西", "阳谷东", "台前", "梁山", "郓城", "菏泽东", "曹县", "商丘"]),
        .init(name: "集大原高铁", keywords: ["集大原"], backbone: ["集宁南", "丰镇北", "大同南", "怀仁东", "应县西", "山阴南", "朔州东", "原平西"]),
        .init(name: "张呼高铁", keywords: ["张呼"], backbone: ["张家口", "怀安", "兴和北", "乌兰察布", "卓资东", "呼和浩特东"]),
        .init(name: "呼准鄂铁路", keywords: ["呼准鄂"], backbone: ["呼和浩特东", "呼和浩特", "托克托东", "准格尔", "东胜东", "鄂尔多斯"]),
        .init(name: "包银高铁", keywords: ["包银"], backbone: ["包头", "乌海西", "惠农南", "石嘴山", "沙湖", "银川"]),
        .init(name: "西延高铁", keywords: ["西延"], backbone: ["西安东", "高陵", "富平南", "铜川", "宜君", "洛川", "富县北", "甘泉北", "延安"]),
        .init(name: "兰渝铁路", keywords: ["兰渝"], backbone: ["兰州", "夏官营", "陇西", "岷县", "哈达铺", "陇南", "广元", "阆中", "南充北", "重庆北", "重庆西"]),
        .init(name: "格库铁路", keywords: ["格库"], backbone: ["格尔木", "茫崖", "米兰", "若羌", "尉犁", "库尔勒"]),
        .init(name: "拉林铁路", keywords: ["拉林"], backbone: ["拉萨", "贡嘎", "扎囊", "山南", "桑日", "加查", "朗县", "米林", "林芝"]),
        .init(name: "丹大快速铁路", keywords: ["丹大"], backbone: ["丹东", "东港北", "大孤山", "庄河北", "花园口", "皮口", "大连北"]),
        .init(name: "新通高铁", keywords: ["新通"], backbone: ["新民北", "彰武", "甘旗卡", "通辽"]),
        .init(name: "朝凌高铁", keywords: ["朝凌"], backbone: ["辽宁朝阳", "喀左", "凌海南"]),
        .init(name: "长白铁路", keywords: ["长白"], backbone: ["长春", "农安", "松原", "白城"]),
        .init(name: "潍烟高铁", keywords: ["潍烟"], backbone: ["潍坊北", "昌邑", "平度", "莱州", "招远", "龙口市", "蓬莱", "烟台西", "烟台"]),
        .init(name: "莱荣高铁", keywords: ["莱荣"], backbone: ["莱西", "莱阳南", "海阳", "乳山南", "威海南海", "文登南", "荣成"]),
        .init(name: "青荣城际", keywords: ["青荣"], backbone: ["青岛北", "城阳", "即墨北", "莱西", "莱阳", "海阳北", "牟平", "威海", "荣成"]),
        .init(name: "济莱高铁", keywords: ["济莱"], backbone: ["济南东", "历城", "章丘南", "雪野", "莱芜北", "钢城", "莱西"]),
        .init(name: "潍莱高铁", keywords: ["潍莱"], backbone: ["潍坊北", "昌邑", "平度", "莱西"]),
        .init(name: "宁安城际", keywords: ["宁安"], backbone: ["南京南", "马鞍山东", "芜湖", "繁昌西", "铜陵", "池州", "安庆"]),
        .init(name: "杭黄高铁", keywords: ["杭黄"], backbone: ["杭州东", "富阳西", "桐庐", "千岛湖", "歙县北", "黄山北"]),
        .init(name: "杭温高铁", keywords: ["杭温"], backbone: ["杭州西", "桐庐东", "浦江", "义乌", "横店", "磐安", "仙居", "楠溪江", "温州北", "温州南"]),
        .init(name: "金台铁路", keywords: ["金台"], backbone: ["金华", "金华南", "武义北", "永康南", "磐安南", "仙居南", "临海南", "台州西"]),
        .init(name: "甬金铁路", keywords: ["甬金"], backbone: ["宁波", "奉化", "溪口", "嵊州新昌", "东阳北", "义乌", "金华"]),
        .init(name: "衢宁铁路", keywords: ["衢宁"], backbone: ["衢州", "江山", "遂昌", "松阳", "龙泉市", "庆元", "屏南", "宁德"]),
        .init(name: "南三龙铁路", keywords: ["南三龙"], backbone: ["延平", "三明北", "三明", "永安南", "双洋", "漳平西", "龙岩"]),
        .init(name: "兴泉铁路", keywords: ["兴泉"], backbone: ["兴国", "于都北", "宁化", "清流", "明溪", "三明北", "大田北", "德化", "永春", "泉州东"]),
        .init(name: "武九客运专线", keywords: ["武九"], backbone: ["武汉", "鄂州", "大冶北", "阳新", "枫林", "九江"]),
        .init(name: "九景衢铁路", keywords: ["九景衢"], backbone: ["九江", "都昌", "鄱阳", "景德镇北", "婺源", "德兴东", "开化", "常山", "衢州"]),
        .init(name: "昌赣高铁", keywords: ["昌赣"], backbone: ["南昌", "南昌东", "丰城东", "樟树东", "新干东", "峡江", "吉安西", "泰和", "万安县", "兴国西", "赣州西"]),
        .init(name: "合蚌高铁", keywords: ["合蚌"], backbone: ["合肥南", "合肥北城", "水家湖", "淮南东", "蚌埠南"]),
        .init(name: "徐盐高铁", keywords: ["徐盐"], backbone: ["徐州东", "观音机场", "睢宁", "宿迁", "泗阳", "淮安东", "阜宁南", "建湖", "盐城"]),
        .init(name: "宁启铁路", keywords: ["宁启"], backbone: ["南京", "扬州", "江都", "泰州", "姜堰", "海安", "如皋", "南通"]),
        .init(name: "武宜高铁", keywords: ["武宜"], backbone: ["汉口", "天门北", "京山南", "钟祥南", "荆门西", "当阳西", "宜昌北", "宜昌东"]),
        .init(name: "襄荆高铁", keywords: ["襄荆"], backbone: ["襄阳东", "荆门西", "沙洋西", "荆州"]),
        .init(name: "武黄城际", keywords: ["武黄"], backbone: ["武汉", "葛店南", "鄂州", "鄂州东", "黄石北", "大冶北"]),
        .init(name: "武咸城际", keywords: ["武咸"], backbone: ["武汉", "南湖东", "汤逊湖", "庙山", "纸坊东", "山坡东", "咸宁南"]),
        .init(name: "武孝城际", keywords: ["武孝"], backbone: ["汉口", "天河机场", "闵集", "孝感东"]),
        .init(name: "武冈城际", keywords: ["武冈"], backbone: ["武汉", "武汉东", "葛店南", "华容东", "黄冈西", "黄冈东"]),
        .init(name: "长株潭城际", keywords: ["长株潭"], backbone: ["长沙", "开福寺", "树木岭", "湘府路", "洞井", "暮云", "昭山", "荷塘", "株洲"]),
        .init(name: "怀邵衡铁路", keywords: ["怀邵衡"], backbone: ["怀化南", "安江东", "洞口", "隆回", "邵阳", "邵东", "西渡", "衡阳东"]),
        .init(name: "湘桂铁路", keywords: ["湘桂"], backbone: ["衡阳东", "祁东", "祁阳", "永州", "东安东", "全州南", "兴安北", "桂林北", "桂林", "永福南", "鹿寨北", "柳州"]),
        .init(name: "柳南城际", keywords: ["柳南"], backbone: ["柳州", "来宾北", "宾阳", "南宁东", "南宁"]),
        .init(name: "南钦铁路", keywords: ["南钦"], backbone: ["南宁", "南宁东", "钦州东"]),
        .init(name: "钦北铁路", keywords: ["钦北"], backbone: ["钦州东", "合浦", "北海"]),
        .init(name: "防东铁路", keywords: ["防东"], backbone: ["防城港北", "江山", "东兴市"]),
        .init(name: "广珠城际", keywords: ["广珠", "珠机"], backbone: ["广州南", "北滘", "顺德", "顺德学院", "容桂", "南头", "小榄", "古镇", "江门东", "江门", "新会", "双水镇", "台山", "开平南", "恩平", "阳东", "阳江", "阳西", "马踏", "电白", "茂名", "茂名西", "吴川", "湛江西"]),
        .init(name: "广佛肇城际", keywords: ["广佛肇"], backbone: ["广州", "狮山北", "三水北", "云东海", "大旺", "四会", "鼎湖东", "鼎湖山", "端州", "肇庆"]),
        .init(name: "莞惠城际", keywords: ["莞惠", "佛莞莞惠"], backbone: ["东莞西", "道滘", "西平西", "东城南", "寮步", "松山湖北", "大朗镇", "常平东", "常平南", "樟木头东", "银瓶", "沥林北", "陈江南", "惠环", "龙丰", "西湖东", "云山", "小金口"]),
        .init(name: "穗深城际", keywords: ["穗深"], backbone: ["广州东", "广州南", "番禺", "虎门北", "虎门东", "长安西", "长安", "沙井西", "福海西", "深圳机场"]),
        .init(name: "广清城际", keywords: ["广清"], backbone: ["广州北", "花都", "乐同", "狮岭", "银盏", "龙塘镇", "清城", "清远"]),
        .init(name: "广湛高铁", keywords: ["广湛"], backbone: ["广州白云", "佛山西", "新兴南", "阳春东", "阳江北", "马踏", "电白", "茂名南", "吴川", "湛江北"]),
        .init(name: "贵开城际", keywords: ["贵开"], backbone: ["贵阳北", "贵阳东", "洛湾三江", "南江", "开阳"]),
        .init(name: "贵阳环线", keywords: ["贵阳环线"], backbone: ["贵阳北", "白云北", "白云西", "金阳", "贵安", "花溪大学城", "花溪南", "孟关", "龙洞堡", "双龙南", "贵阳东"]),
        .init(name: "盘兴高铁", keywords: ["盘兴"], backbone: ["盘州", "保田", "兴义南"]),
        .init(name: "成灌铁路", keywords: ["成灌"], backbone: ["安靖", "犀浦", "郫县西", "都江堰", "青城山"]),
        .init(name: "成蒲铁路", keywords: ["成蒲"], backbone: ["成都西", "温江", "羊马", "崇州", "大邑", "邛崃", "蒲江", "朝阳湖"]),
        .init(name: "成雅铁路", keywords: ["成雅"], backbone: ["成都西", "温江", "羊马", "崇州", "大邑", "邛崃", "蒲江", "朝阳湖", "雅安"]),
        .init(name: "渝万城际", keywords: ["渝万"], backbone: ["重庆北", "复盛", "长寿北", "长寿湖", "垫江", "梁平南", "万州北"]),
        .init(name: "渝利铁路", keywords: ["渝利"], backbone: ["重庆北", "复盛", "长寿北", "长寿湖", "垫江", "梁平南", "万州北", "云阳", "奉节", "巫山", "巴东", "宜昌东"]),
        .init(name: "成自宜高铁", keywords: ["成自宜", "成宜"], backbone: ["成都东", "天府机场", "资阳西", "威远", "自贡", "沿滩", "富顺", "宜宾"]),
        .init(name: "渝湘高铁", keywords: ["渝湘"], backbone: ["重庆东", "巴南", "南川北", "武隆南", "彭水西", "黔江"]),
        .init(name: "西渝高铁", keywords: ["西渝"], backbone: ["西安东", "蓝田", "商洛西", "山阳", "镇安西", "安康西", "重庆东"]),
        .init(name: "成达万高铁", keywords: ["成达万"], backbone: ["成都东", "简阳南", "遂宁", "蓬溪", "营山", "开江南", "万州北"]),
        .init(name: "渝昆高铁", keywords: ["渝昆"], backbone: ["重庆西", "江津北", "永川南", "泸州东", "宜宾", "昆明南"]),
        .init(name: "南深高铁", keywords: ["南深"], backbone: ["南宁东", "横州", "兴业南", "玉林北", "佛山西", "广州南"]),
        .init(name: "京九高铁", keywords: ["京九"], backbone: ["北京丰台", "雄安", "衡水南", "聊城西", "菏泽东", "商丘", "阜阳西", "黄冈东", "九江", "南昌东", "赣州西", "河源北", "深圳北"]),
        .init(name: "沈佳高铁", keywords: ["沈佳"], backbone: ["沈阳北", "抚顺", "新宾", "通化", "白山东", "长白山", "敦化", "牡丹江", "佳木斯"]),
        .init(name: "京包客运专线", keywords: ["京包", "京包客专"], backbone: ["北京北", "清河", "八达岭长城", "张家口", "怀安", "兴和北", "乌兰察布", "呼和浩特东"]),
        .init(name: "银兰中兰", keywords: ["银兰中兰", "中兰", "银兰中兰段"], backbone: ["银川", "吴忠", "中宁东", "中卫南", "北滩", "平川西", "靖远北", "白银南", "兰州新区", "兰州西"]),
        .init(name: "中兰客专", keywords: ["中兰"], backbone: ["中卫南", "北滩", "平川西", "靖远北", "白银南", "兰州新区", "兰州西"]),
        .init(name: "西康高铁", keywords: ["西康"], backbone: ["西安东", "柞水西", "镇安西", "安康西"]),
        .init(name: "石雄城际", keywords: ["石雄"], backbone: ["石家庄", "正定机场", "定州东", "保定东", "雄安"]),
        .init(name: "德商高铁", keywords: ["德商"], backbone: ["德州东", "临清东", "聊城西"]),
        .init(name: "合新高铁", keywords: ["合新"], backbone: ["合肥西", "合肥南", "定远", "明光西", "五河", "泗县东", "宿州东", "萧县北", "徐州东", "邳州东", "新沂南"]),
        .init(name: "合武高铁", keywords: ["合武"], backbone: ["合肥南", "麻城北", "红安西", "汉口"]),
        .init(name: "襄常高铁", keywords: ["襄常"], backbone: ["襄阳东", "荆门西", "沙洋西", "荆州", "松滋西", "澧县北", "常德"]),
        .init(name: "漳汕高铁", keywords: ["漳汕"], backbone: ["漳州", "漳浦", "汕头"]),
        .init(name: "西十高铁", keywords: ["西十"], backbone: ["西安东", "蓝田", "商洛西", "山阳", "漫川关", "郧西", "十堰东"]),
        .init(name: "汉巴南", keywords: ["汉巴南"], backbone: ["汉中", "巴中东", "仪陇", "蓬安", "南充北"]),
        .init(name: "金建高铁", keywords: ["金建"], backbone: ["金华", "兰溪东", "建德"]),
        .init(name: "衢丽铁路", keywords: ["衢丽"], backbone: ["衢州西", "江山", "遂昌", "松阳", "丽水"]),
        .init(name: "合宁铁路", keywords: ["合宁"], backbone: ["南京南", "全椒", "滁州", "合肥南", "合肥"]),
        .init(name: "汉宜铁路", keywords: ["汉宜"], backbone: ["汉口", "汉川", "天门南", "仙桃西", "潜江", "荆州", "枝江北", "宜昌东"]),
        .init(name: "宜万铁路", keywords: ["宜万"], backbone: ["宜昌东", "巴东", "建始", "恩施", "利川"]),
        .init(name: "成昆铁路复线", keywords: ["成昆铁路", "成昆复线", "成昆"], backbone: ["成都南", "双流机场", "眉山东", "乐山", "峨眉山", "甘洛南", "越西", "西昌西", "德昌西", "米易东", "攀枝花南", "元谋西", "广通北", "昆明"]),
        .init(name: "昆玉河铁路", keywords: ["昆玉河", "昆玉"], backbone: ["昆明南", "玉溪", "通海", "建水", "蒙自", "河口北"]),
        .init(name: "玉磨铁路", keywords: ["玉磨", "中老铁路玉磨段"], backbone: ["玉溪", "峨山", "元江", "墨江", "宁洱", "普洱", "西双版纳", "野象谷", "勐腊", "磨憨"]),
        .init(name: "大瑞铁路", keywords: ["大瑞"], backbone: ["大理", "漾濞", "永平县", "保山"]),
        .init(name: "丽香铁路", keywords: ["丽香"], backbone: ["丽江", "小中甸", "香格里拉"]),
        .init(name: "广深城际", keywords: ["广深", "广深线"], backbone: ["广州东", "广州", "增城", "东莞", "樟木头", "平湖", "深圳东", "深圳"]),
        .init(name: "福平铁路", keywords: ["福平"], backbone: ["福州", "福州南", "长乐", "长乐东", "平潭"]),
        .init(name: "昌福铁路", keywords: ["昌福", "向莆"], backbone: ["南昌西", "抚州东", "南城", "建宁县北", "泰宁", "将乐", "三明北", "尤溪", "永泰", "福州"]),
        .init(name: "龙厦铁路", keywords: ["龙厦"], backbone: ["龙岩", "龙山镇", "南靖", "漳州", "角美", "厦门北", "厦门"]),
        .init(name: "赣龙铁路", keywords: ["赣龙"], backbone: ["赣州", "赣县北", "于都", "瑞金", "长汀南", "冠豸山", "龙岩"]),
        .init(name: "衡茶吉铁路", keywords: ["衡茶吉", "吉衡"], backbone: ["衡阳东", "衡山", "攸县南", "茶陵南", "炎陵", "井冈山", "泰和", "吉安"]),
        .init(name: "敦白高铁", keywords: ["敦白"], backbone: ["敦化", "永庆", "安图西", "长白山"]),
        .init(name: "兰青铁路", keywords: ["兰青"], backbone: ["兰州西", "海石湾", "平安驿", "西宁", "大通西", "门源"]),
    ]

    /// 按线路名/别名/骨架站名搜高速线路；空关键词返回全部，查不到返回空（界面如实提示）
    func searchHighSpeedLines(_ keyword: String) -> [HighSpeedLine] {
        let k = keyword.trimmingCharacters(in: .whitespaces)
        if k.isEmpty { return Self.highSpeedLines }
        return Self.highSpeedLines.filter { line in
            line.name.contains(k)
                || line.keywords.contains { $0.contains(k) || k.contains($0) }
                || line.backbone.contains { $0.contains(k) }
        }
    }

    // MARK: - 疑似改号候选（调图对比，离线包推测，不写死）
    // 口径：原车次调图后不开行时，在「调图后开行、调图前不开行」的新增车次里找
    // 始发终到相同、发到时刻相近（各差 <=60 分）、停站序列相近者，按综合分排序。
    // 只是推测，界面措辞用「疑似改号」，无候选如实说未找到，不编造。

    struct RenumberCandidate: Identifiable, Hashable {
        var train: OfflineTrain
        var departDiffMin: Int   // 与原车次始发时刻差（分钟，绝对值）
        var arriveDiffMin: Int   // 与原车次终到时刻差
        var commonStops: Int     // 共同停站数
        var oldStopCount: Int
        var newStopCount: Int
        var id: String { train.id }
        var basisText: String {
            let dep = departDiffMin == 0 ? "始发时刻相同" : "始发时刻差 \(departDiffMin) 分钟"
            let arr = arriveDiffMin == 0 ? "终到时刻相同" : "终到时刻差 \(arriveDiffMin) 分钟"
            return "始发终到相同（\(train.fromName) → \(train.toName)）· \(dep) · \(arr) · 共同停站 \(commonStops)/\(max(oldStopCount, newStopCount)) 站"
        }
    }

    /// 跨包疑似改号：old 来自上一版包，候选在本包（调图后）里找
    /// 始发终到相同、时刻相近、停站相近，且旧包没有这个车次号（新增）。
    func renumberCandidatesAcrossPacks(for old: OfflineTrain, oldPack: OfflineData,
                                       after: Date, limit: Int = 3) -> [RenumberCandidate] {
        guard let oldFirst = old.stops.first, let oldLast = old.stops.last else { return [] }
        let oldStopSet = Set(old.stops.map { oldPack.stationName($0.stationIdx) })
        var scored: [(score: Double, cand: RenumberCandidate)] = []
        for t in trains where t.code != old.code
            && oldPack.trains(code: t.code).isEmpty
            && t.fromName == old.fromName && t.toName == old.toName
            && runs(t, on: after) {
            guard let f = t.stops.first, let l = t.stops.last else { continue }
            let depDiff = abs(f.departMin - oldFirst.departMin)
            let arrDiff = abs(l.arriveMin - oldLast.arriveMin)
            guard depDiff <= 60, arrDiff <= 60 else { continue }
            let common = oldStopSet.intersection(Set(t.stops.map { stationName($0.stationIdx) })).count
            let sim = Double(common) / Double(max(old.stops.count, t.stops.count, 1))
            let score = Double(depDiff + arrDiff) + (1 - sim) * 120
            guard score <= 110 else { continue }
            scored.append((score, RenumberCandidate(
                train: t, departDiffMin: depDiff, arriveDiffMin: arrDiff,
                commonStops: common, oldStopCount: old.stops.count,
                newStopCount: t.stops.count)))
        }
        return scored.sorted { $0.score < $1.score }.prefix(limit).map(\.cand)
    }

    func renumberCandidates(for old: OfflineTrain, before: Date, after: Date,
                            limit: Int = 3) -> [RenumberCandidate] {
        guard let oldFirst = old.stops.first, let oldLast = old.stops.last else { return [] }
        // 共同停站按站名算：同名站两个电报码下标是同一车站
        let oldStopSet = Set(old.stops.map { stationName($0.stationIdx) })
        var scored: [(score: Double, cand: RenumberCandidate)] = []
        for t in trains where t.code != old.code
            && t.fromName == old.fromName && t.toName == old.toName
            && runs(t, on: after) && !runs(t, on: before) {
            guard let f = t.stops.first, let l = t.stops.last else { continue }
            let depDiff = abs(f.departMin - oldFirst.departMin)
            let arrDiff = abs(l.arriveMin - oldLast.arriveMin)
            guard depDiff <= 60, arrDiff <= 60 else { continue }
            let common = oldStopSet.intersection(Set(t.stops.map { stationName($0.stationIdx) })).count
            let sim = Double(common) / Double(max(old.stops.count, t.stops.count, 1))
            // 综合分越小越像：时刻差 + 停站不重合惩罚
            let score = Double(depDiff + arrDiff) + (1 - sim) * 120
            guard score <= 110 else { continue }
            scored.append((score, RenumberCandidate(
                train: t, departDiffMin: depDiff, arriveDiffMin: arrDiff,
                commonStops: common, oldStopCount: old.stops.count,
                newStopCount: t.stops.count)))
        }
        return scored.sorted { $0.score < $1.score }.prefix(limit).map(\.cand)
    }

    private func load() {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "gz"),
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
        for (i, s) in stations.enumerated() { stationIndicesByName[s.name, default: []].append(i) }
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
            trainByCode[t.code, default: []].append(t)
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
    m / 1440 == 0 ? "" : "+\(m / 1440)"
}
func fmtDuration(_ min: Int) -> String {
    min >= 60 ? "\(min / 60)时\(String(format: "%02d", min % 60))分" : "\(min)分"
}
