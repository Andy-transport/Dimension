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
    // 同名站一对多：离线包有 25 个站名各有两个电报码下标（坐标相同、同一车站），
    // 查询须对全部同名下标取并集，只取一个会漏掉停在另一个码下的车次。
    private var stationIndicesByName: [String: [Int]] = [:]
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


    // MARK: - 线路区段运行图（离线停站序列推导走廊）

    /// 本车次停站序列即区段骨架；当日开行、停靠骨架站至少 2 站的全部车次同图。
    /// 返回骨架站名与各车次裁剪到区段内的停站（区间内中间站保留，站名线由此加密）。
    /// 区段由停站序列推导，非官方线路划分；缺中间站记录的车次只画已有停站，不编造。
    func corridorDiagram(trainCode: String, date: Date,
                         fromStation: String? = nil, toStation: String? = nil)
        -> (backbone: [String], nodes: [RoutingNode], timetables: [String: [TrainStop]], total: Int) {
        guard let base = train(code: trainCode) else { return ([], [], [:], 0) }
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
        for item in limited { timetables[item.train.code] = item.stops }
        return (backbone, nodes, timetables, picked.count)
    }


    // MARK: - 按车次号查询（离线包，不联网）

    /// 车次号规范化：去空格、转大写（如 g21 -> G21）
    static func normalizedTrainCode(_ raw: String) -> String {
        raw.uppercased().filter { !$0.isWhitespace }
    }

    /// 精确按车次号查（不分大小写）；查不到返回 nil，不编造
    func train(code raw: String) -> OfflineTrain? {
        trainByCode[Self.normalizedTrainCode(raw)]
    }

    /// 部分车次号候选：精确命中排第一，其余按车次号前缀匹配（如 G2 -> G2、G21、G200…）
    func searchTrains(_ raw: String, limit: Int = 50) -> [OfflineTrain] {
        let q = Self.normalizedTrainCode(raw)
        guard !q.isEmpty else { return [] }
        var out: [OfflineTrain] = []
        if let exact = trainByCode[q] { out.append(exact) }
        let rest = trains.filter { $0.code != q && $0.code.hasPrefix(q) }
            .sorted { a, b in
                // 同前缀下短号在前、数字小在前
                if a.code.count != b.code.count { return a.code.count < b.code.count }
                return a.code < b.code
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
        var id: String { result.train.code + "|" + from.name + "|" + to.name }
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
    // 骨架站为各线路主要车站（均已逐字核对离线包站表存在）；运行图车次由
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
        var id: String { train.code }
        var basisText: String {
            let dep = departDiffMin == 0 ? "始发时刻相同" : "始发时刻差 \(departDiffMin) 分钟"
            let arr = arriveDiffMin == 0 ? "终到时刻相同" : "终到时刻差 \(arriveDiffMin) 分钟"
            return "始发终到相同（\(train.fromName) → \(train.toName)）· \(dep) · \(arr) · 共同停站 \(commonStops)/\(max(oldStopCount, newStopCount)) 站"
        }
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
    m / 1440 == 0 ? "" : "+\(m / 1440)"
}
func fmtDuration(_ min: Int) -> String {
    min >= 60 ? "\(min / 60)时\(String(format: "%02d", min % 60))分" : "\(min)分"
}
