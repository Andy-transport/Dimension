import Foundation

enum TTError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let m): return m }
    }
}

enum HTTP {
    static let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.httpCookieAcceptPolicy = .always
        cfg.httpCookieStorage = HTTPCookieStorage.shared
        cfg.timeoutIntervalForRequest = 25
        cfg.timeoutIntervalForResource = 40
        return URLSession(configuration: cfg)
    }()

    static func get(_ urlString: String, referer: String? = nil) async throws -> Data {
        guard let url = URL(string: urlString) else { throw TTError.message("链接无效") }
        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
        req.setValue("application/json, text/javascript, */*; q=0.01", forHTTPHeaderField: "Accept")
        req.setValue("zh-CN,zh;q=0.9", forHTTPHeaderField: "Accept-Language")
        req.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
        if let referer = referer { req.setValue(referer, forHTTPHeaderField: "Referer") }
        let (data, response) = try await session.data(for: req)
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            throw TTError.message("服务器返回 \(http.statusCode)")
        }
        return data
    }
}

// MARK: - 车站表

@MainActor
final class StationStore: ObservableObject {
    @Published var stations: [Station] = StationStore.bundled
    @Published var loadedFromNetwork = false
    private var started = false

    static let bundled: [Station] = [
        Station(name: "北京", code: "BJP", pinyin: "beijing", abbr: "bj"),
        Station(name: "北京南", code: "VNP", pinyin: "beijingnan", abbr: "bjn"),
        Station(name: "北京西", code: "BXP", pinyin: "beijingxi", abbr: "bjx"),
        Station(name: "北京北", code: "VAP", pinyin: "beijingbei", abbr: "bjb"),
        Station(name: "上海", code: "SHH", pinyin: "shanghai", abbr: "sh"),
        Station(name: "上海虹桥", code: "AOH", pinyin: "shanghaihongqiao", abbr: "shhq"),
        Station(name: "上海南", code: "SNH", pinyin: "shanghainan", abbr: "shn"),
        Station(name: "广州南", code: "IZQ", pinyin: "guangzhounan", abbr: "gzn"),
        Station(name: "广州东", code: "GGQ", pinyin: "guangzhoudong", abbr: "gzd"),
        Station(name: "深圳北", code: "IOQ", pinyin: "shenzhenbei", abbr: "szb"),
        Station(name: "深圳", code: "SZQ", pinyin: "shenzhen", abbr: "sz"),
        Station(name: "成都东", code: "ICW", pinyin: "chengdudong", abbr: "cdd"),
        Station(name: "成都", code: "CDW", pinyin: "chengdu", abbr: "cd"),
        Station(name: "西安北", code: "EAY", pinyin: "xianbei", abbr: "xab"),
        Station(name: "武汉", code: "WHN", pinyin: "wuhan", abbr: "wh"),
        Station(name: "南京南", code: "NKH", pinyin: "nanjingnan", abbr: "njn"),
        Station(name: "杭州东", code: "HGH", pinyin: "hangzhoudong", abbr: "hzd"),
        Station(name: "天津", code: "TJP", pinyin: "tianjin", abbr: "tj"),
        Station(name: "重庆北", code: "CUW", pinyin: "chongqingbei", abbr: "cqb"),
        Station(name: "长沙南", code: "CWQ", pinyin: "changshanan", abbr: "csn"),
        Station(name: "郑州东", code: "ZAF", pinyin: "zhengzhoudong", abbr: "zzd"),
        Station(name: "沈阳北", code: "SBB", pinyin: "shenyangbei", abbr: "syb"),
        Station(name: "哈尔滨西", code: "VAB", pinyin: "haerbinxi", abbr: "heb"),
        Station(name: "昆明南", code: "KOM", pinyin: "kunmingnan", abbr: "kmn"),
        Station(name: "厦门北", code: "XKS", pinyin: "xiamenbei", abbr: "xmb"),
        Station(name: "锦州北", code: "JFT", pinyin: "jinzhoubei", abbr: "jzb"),
        Station(name: "北京朝阳", code: "IFP", pinyin: "beijingchaoyang", abbr: "bjcy"),
    ]

    func loadIfNeeded() {
        if started { return }
        started = true
        if let cached = UserDefaults.standard.string(forKey: "station_names_raw"),
           let parsed = Self.parse(cached), parsed.count > 100 {
            stations = parsed
            loadedFromNetwork = true
        }
        Task { await refresh() }
    }

    func refresh() async {
        let urls = [
            "https://www.12306.cn/en/js/core/framework/station_name.js",
            "https://kyfw.12306.cn/otn/resources/js/framework/station_name.js",
        ]
        for u in urls {
            if let data = try? await HTTP.get(u),
               let text = String(data: data, encoding: .utf8),
               let parsed = Self.parse(text), parsed.count > 100 {
                stations = parsed
                loadedFromNetwork = true
                UserDefaults.standard.set(text, forKey: "station_names_raw")
                return
            }
        }
    }

    static func parse(_ text: String) -> [Station]? {
        // var station_names = '@bjb|北京北|VAP|beijingbei|bjb|0@...';
        var result: [Station] = []
        for chunk in text.split(separator: "@") {
            let f = chunk.split(separator: "|", omittingEmptySubsequences: false)
            guard f.count >= 5 else { continue }
            let name = String(f[1])
            let code = String(f[2])
            guard code.count == 3, !name.isEmpty,
                  code.allSatisfy({ $0.isLetter && $0.isUppercase }) else { continue }
            result.append(Station(name: name, code: code,
                                  pinyin: String(f[3]), abbr: String(f[0]).replacingOccurrences(of: "'", with: "")))
        }
        return result.isEmpty ? nil : result
    }

    func search(_ keyword: String) -> [Station] {
        let k = keyword.trimmingCharacters(in: .whitespaces).lowercased()
        if k.isEmpty { return Array(stations.prefix(80)) }
        var exact: [Station] = []
        var fuzzy: [Station] = []
        for s in stations {
            if s.name == keyword || s.code.lowercased() == k || s.pinyin == k || s.abbr == k {
                exact.append(s)
            } else if s.name.contains(keyword) || s.pinyin.hasPrefix(k) || s.abbr.hasPrefix(k) {
                fuzzy.append(s)
            }
            if exact.count + fuzzy.count >= 200 { break }
        }
        return exact + fuzzy
    }
}

// MARK: - 12306 车次与票价（仅查询，不售票）

final class TicketService {
    static let shared = TicketService()
    private var priceCache: [String: [String: String]] = [:]
    private let lock = NSLock()
    private var cookieReady = false

    private func ensureCookie() async {
        // 每次查询前都刷一次会话，避免 cookie 过期后接口返回空结果
        _ = try? await HTTP.get("https://kyfw.12306.cn/otn/leftTicket/init",
                                referer: "https://www.12306.cn/index/")
        cookieReady = true
    }

    func queryTrains(date: Date, from: Station, to: Station) async throws -> [TrainInfo] {
        await ensureCookie()
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
        let day = fmt.string(from: date)
        let query = "leftTicketDTO.train_date=\(day)&leftTicketDTO.from_station=\(from.code)&leftTicketDTO.to_station=\(to.code)&purpose_codes=ADULT"
        // 接口名会变：先试常用后缀，响应里带 c_url 时跟随 c_url
        var paths = ["leftTicket/queryO", "leftTicket/queryG", "leftTicket/queryZ",
                     "leftTicket/queryA", "leftTicket/queryE", "leftTicket/query"]
        var tried = Set<String>()
        var lastError = "12306 暂时没有返回数据，请稍后重试"
        while !paths.isEmpty {
            let path = paths.removeFirst()
            if tried.contains(path) { continue }
            tried.insert(path)
            do {
                let data = try await HTTP.get("https://kyfw.12306.cn/otn/\(path)?\(query)",
                                              referer: "https://kyfw.12306.cn/otn/leftTicket/init")
                guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    lastError = "12306 返回了错误页（可能被限流），请稍后重试"
                    continue
                }
                if let cUrl = obj["c_url"] as? String, !cUrl.isEmpty {
                    paths.insert(cUrl, at: 0)
                    continue
                }
                guard let d = obj["data"] as? [String: Any],
                      let rows = d["result"] as? [String] else {
                    if let msg = (obj["messages"] as? [String])?.first, !msg.isEmpty {
                        lastError = msg
                    } else {
                        lastError = "12306 暂时没有返回车次数据，请稍后重试"
                    }
                    continue
                }
                if rows.isEmpty {
                    // 空数组不算成功：可能是接口名/会话问题，继续试下一后缀
                    lastError = "12306 返回空（\(from.name)→\(to.name) \(day)），已换接口重试仍无数据"
                    continue
                }
                let map = (d["map"] as? [String: String]) ?? [:]
                let parsed = rows.compactMap { Self.parseRow($0, map: map) }
                    .sorted { $0.departure < $1.departure }
                if parsed.isEmpty {
                    lastError = "12306 返回了 \(rows.count) 行但没解析出车次（\(from.name)→\(to.name) \(day)）"
                    continue
                }
                return parsed
            } catch let e as TTError {
                lastError = e.localizedDescription
            } catch {
                lastError = "网络连接失败：\(error.localizedDescription)"
            }
        }
        throw TTError.message(lastError)
    }

    static func parseRow(_ row: String, map: [String: String]) -> TrainInfo? {
        let f = row.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard f.count > 35 else { return nil }
        func at(_ i: Int) -> String { i < f.count ? f[i] : "" }
        // 席别下标（开源实现核准）：32商务 25特等 31一等 30二等 21高级软卧
        // 23软卧 33动卧 28硬卧 24软座 29硬座 26无座 22其他
        let seatDefs: [(String, Int)] = [
            ("商务座", 32), ("特等座", 25), ("一等座", 31), ("二等座", 30),
            ("高级软卧", 21), ("软卧", 23), ("动卧", 33), ("硬卧", 28),
            ("软座", 24), ("硬座", 29), ("无座", 26), ("其他", 22),
        ]
        var seats: [SeatInfo] = []
        for (name, idx) in seatDefs {
            let v = at(idx)
            if !v.isEmpty && v != "--" {
                seats.append(SeatInfo(name: name, availability: v))
            }
        }
        return TrainInfo(
            trainNo: at(2), code: at(3),
            fromCode: at(6), toCode: at(7),
            fromName: map[at(6)] ?? at(6), toName: map[at(7)] ?? at(7),
            startName: map[at(4)] ?? at(4), endName: map[at(5)] ?? at(5),
            departure: at(8), arrival: at(9), duration: at(10),
            canBuy: at(11) == "Y", date: at(13),
            fromStationNo: at(16), toStationNo: at(17),
            seatTypes: at(35), seats: seats, remark: at(1))
    }

    /// 票价：queryTicketPrice，失败静默返回空（界面显示「票价以12306为准」）
    func prices(for train: TrainInfo, date: Date) async -> [String: String] {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
        let day = fmt.string(from: date)
        let key = "\(train.trainNo)|\(day)|\(train.fromStationNo)|\(train.toStationNo)"
        lock.lock()
        let cached = priceCache[key]
        lock.unlock()
        if let cached = cached { return cached }

        await ensureCookie()
        let seatTypes = train.seatTypes.isEmpty ? "OM9P" : train.seatTypes
        let url = "https://kyfw.12306.cn/otn/leftTicket/queryTicketPrice?train_no=\(train.trainNo)&from_station_no=\(train.fromStationNo)&to_station_no=\(train.toStationNo)&seat_types=\(seatTypes)&train_date=\(day)"
        var result: [String: String] = [:]
        if let data = try? await HTTP.get(url, referer: "https://kyfw.12306.cn/otn/leftTicket/init"),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let d = obj["data"] as? [String: Any] {
            // 键：O二等 M一等 A9/9商务 P特等 WZ无座 A1硬座 A2软座 A3硬卧 A4软卧 A6高级软卧 F动卧
            let keyMap: [String: String] = [
                "O": "二等座", "M": "一等座", "A9": "商务座", "9": "商务座",
                "P": "特等座", "WZ": "无座", "A1": "硬座", "A2": "软座",
                "A3": "硬卧", "A4": "软卧", "A6": "高级软卧", "F": "动卧",
            ]
            for (k, v) in d {
                guard let seatName = keyMap[k] else { continue }
                var text = ""
                if let s = v as? String { text = s }
                else if let n = v as? NSNumber { text = n.stringValue }
                text = text.replacingOccurrences(of: "¥", with: "")
                    .trimmingCharacters(in: .whitespaces)
                if let value = Double(text), value > 0 {
                    result[seatName] = value == value.rounded()
                        ? "¥\(Int(value))" : String(format: "¥%.1f", value)
                }
            }
        }
        if !result.isEmpty {
            lock.lock(); priceCache[key] = result; lock.unlock()
        }
        return result
    }
}

// MARK: - rail.re 交路 / 运用

final class RailService {
    static let shared = RailService()

    func sightings(train code: String) async throws -> [Sighting] {
        try await fetch("https://api.rail.re/train/\(code.uppercased())")
    }
    func sightings(emu: String) async throws -> [Sighting] {
        let normalized = emu.uppercased()
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: " ", with: "")
        return try await fetch("https://api.rail.re/emu/\(normalized)")
    }

    private func fetch(_ url: String) async throws -> [Sighting] {
        let data = try await HTTP.get(url, referer: "https://rail.re/")
        guard let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            throw TTError.message("交路数据没有返回可识别的内容")
        }
        return arr.compactMap { item in
            guard let date = item["date"] as? String,
                  let emu = item["emu_no"] as? String,
                  let train = item["train_no"] as? String else { return nil }
            return Sighting(date: date, emuNo: emu, trainNo: train)
        }.sorted { $0.date > $1.date }
    }

}

// MARK: - 12306 经停时刻（原生交路时空图数据）

extension TicketService {
    /// 按车次号查经停站时刻：search 接口拿内部编号，再 czxx/queryByTrainNo。
    /// 拿不到返回空数组，上层退化为顺序链图，不编造时刻。
    func timetable(trainCode code: String) async -> [TrainStop] {
        await ensureCookie()
        let fmt = DateFormatter()
        fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
        for offset in [0, 1] {
            let day = Date().addingTimeInterval(Double(offset) * 24 * 3600)
            fmt.dateFormat = "yyyyMMdd"
            let searchDay = fmt.string(from: day)
            fmt.dateFormat = "yyyy-MM-dd"
            let departDay = fmt.string(from: day)
            guard let info = await searchTrain(code: code, day: searchDay) else { continue }
            let url = "https://kyfw.12306.cn/otn/czxx/queryByTrainNo?train_no=\(info.trainNo)&from_station_telecode=\(info.fromCode)&to_station_telecode=\(info.toCode)&depart_date=\(departDay)"
            guard let data = try? await HTTP.get(url, referer: "https://kyfw.12306.cn/otn/leftTicket/init"),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            else { continue }
            let stops = Self.parseStops(obj)
            if !stops.isEmpty { return stops }
        }
        return []
    }

    private func searchTrain(code: String, day: String)
        async -> (trainNo: String, fromCode: String, toCode: String)? {
        let url = "https://search.12306.cn/search/v1/train/search?keyword=\(code)&date=\(day)"
        guard let data = try? await HTTP.get(url, referer: "https://www.12306.cn/index/"),
              let obj = try? JSONSerialization.jsonObject(with: data)
        else { return nil }
        var dicts: [[String: Any]] = []
        func collect(_ value: Any) {
            if let d = value as? [String: Any] {
                dicts.append(d)
                d.values.forEach(collect)
            } else if let arr = value as? [Any] {
                arr.forEach(collect)
            }
        }
        collect(obj)
        for d in dicts {
            let stationCode = (d["station_train_code"] as? String)
                ?? (d["train_code"] as? String) ?? ""
            guard stationCode.uppercased() == code.uppercased(),
                  let trainNo = d["train_no"] as? String, !trainNo.isEmpty
            else { continue }
            func telecode(_ keys: [String]) -> String {
                for k in keys {
                    if let v = d[k] as? String, v.count == 3 { return v }
                }
                return ""
            }
            let from = telecode(["from_station_telecode", "from_telecode",
                                 "start_station_telecode", "from_station_code"])
            let to = telecode(["to_station_telecode", "to_telecode",
                               "end_station_telecode", "to_station_code"])
            if !from.isEmpty && !to.isEmpty {
                return (trainNo, from, to)
            }
        }
        return nil
    }

    static func parseStops(_ obj: [String: Any]) -> [TrainStop] {
        var rows: [[String: Any]] = []
        func collect(_ value: Any) {
            if let d = value as? [String: Any] {
                if d["station_name"] != nil { rows.append(d) }
                d.values.forEach(collect)
            } else if let arr = value as? [Any] {
                arr.forEach(collect)
            }
        }
        collect(obj)
        let stops = rows.compactMap { d -> TrainStop? in
            guard let name = d["station_name"] as? String, !name.isEmpty else { return nil }
            let arrive = (d["arrive_time"] as? String) ?? "--"
            let depart = (d["start_time"] as? String) ?? "--"
            let noText = (d["station_no"] as? String) ?? ""
            return TrainStop(stationName: name, arrive: arrive, depart: depart,
                             stationNo: Int(noText) ?? 0)
        }
        // 去重并按站序
        var seen = Set<String>()
        return stops.filter { seen.insert("\($0.stationNo)|\($0.stationName)").inserted }
            .sorted { $0.stationNo < $1.stationNo }
    }
}
