import Foundation

// 联网处：12306 实时车次/余票/票价（手动查询才请求，不轮询、不登录、不售票）
// 与交路/运用查询。车站表与离线时刻表为预置数据包（见 OfflineData.swift）。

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
        guard let url = URL(string: urlString) else { throw TTError.message("地址无效") }
        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1",
                     forHTTPHeaderField: "User-Agent")
        req.setValue("application/json, text/javascript, */*; q=0.01", forHTTPHeaderField: "Accept")
        req.setValue("zh-CN,zh;q=0.9", forHTTPHeaderField: "Accept-Language")
        if let referer = referer { req.setValue(referer, forHTTPHeaderField: "Referer") }
        req.timeoutInterval = 20
        let (data, resp) = try await session.data(for: req)
        if let http = resp as? HTTPURLResponse, http.statusCode >= 400 {
            throw TTError.message("服务器返回 \(http.statusCode)")
        }
        return data
    }
}

// MARK: - 12306 实时车次与票价（仅查询，不登录、不售票、不碰验证码）

final class TicketService {
    static let shared = TicketService()
    private var priceCache: [String: [String: String]] = [:]
    private let lock = NSLock()
    private var cookieReady = false

    private func ensureCookie() async {
        if cookieReady { return }
        _ = try? await HTTP.get("https://kyfw.12306.cn/otn/leftTicket/init",
                                referer: "https://www.12306.cn/index/")
        cookieReady = true
    }

    /// c_url 归一化：可能是 "leftTicket/queryX"、"otn/leftTicket/queryX" 或 "/otn/leftTicket/queryX"
    static func normalizeCUrl(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespaces)
        while s.hasPrefix("/") { s.removeFirst() }
        if s.hasPrefix("otn/") { s = String(s.dropFirst(4)) }
        if !s.hasPrefix("leftTicket/") && s.hasPrefix("query") {
            s = "leftTicket/" + s
        }
        return s
    }

    func queryTrains(date: Date, from: Station, to: Station) async throws -> [LiveTrain] {
        await ensureCookie()
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
        let day = fmt.string(from: date)
        let query = "leftTicketDTO.train_date=\(day)&leftTicketDTO.from_station=\(from.code)&leftTicketDTO.to_station=\(to.code)&purpose_codes=ADULT"
        // 接口名会变：先试常用后缀，响应里带 c_url 时跟随 c_url。
        // 修第一版缺陷：c_url 已试过就绝不再排队，避免在同一接口上打转；
        // 总尝试次数封顶，全部失败就抛错由界面走离线兜底。
        var paths = ["leftTicket/queryO", "leftTicket/queryZ", "leftTicket/queryA",
                     "leftTicket/queryE", "leftTicket/queryG", "leftTicket/queryB",
                     "leftTicket/query"]
        var tried = Set<String>()
        var attempts = 0
        var lastError = "12306 暂时没有返回数据，请稍后重试"
        while !paths.isEmpty && attempts < 10 {
            let path = paths.removeFirst()
            if tried.contains(path) { continue }
            tried.insert(path)
            attempts += 1
            do {
                let data = try await HTTP.get("https://kyfw.12306.cn/otn/\(path)?\(query)",
                                              referer: "https://kyfw.12306.cn/otn/leftTicket/init")
                guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    lastError = "12306 返回了错误页（可能被限流），请稍后重试"
                    continue
                }
                if let cUrlRaw = obj["c_url"] as? String, !cUrlRaw.isEmpty {
                    let cUrl = Self.normalizeCUrl(cUrlRaw)
                    // 已试过的接口不再排队（第一版在此打转）；没试过才优先跟随
                    if !tried.contains(cUrl) && !paths.contains(cUrl) {
                        paths.insert(cUrl, at: 0)
                    }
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
                let map = (d["map"] as? [String: String]) ?? [:]
                // 空数组原样返回，界面据此显示离线兜底横幅，绝不空白
                return rows.compactMap { Self.parseRow($0, map: map) }
                    .sorted { $0.departure < $1.departure }
            } catch let e as TTError {
                lastError = e.localizedDescription
            } catch {
                lastError = "网络连接失败：\(error.localizedDescription)"
            }
        }
        throw TTError.message(lastError)
    }

    static func parseRow(_ row: String, map: [String: String]) -> LiveTrain? {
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
        return LiveTrain(
            trainNo: at(2), code: at(3),
            fromCode: at(6), toCode: at(7),
            fromName: map[at(6)] ?? at(6), toName: map[at(7)] ?? at(7),
            startName: map[at(4)] ?? at(4), endName: map[at(5)] ?? at(5),
            departure: at(8), arrival: at(9), duration: at(10),
            canBuy: at(11) == "Y", date: at(13),
            fromStationNo: at(16), toStationNo: at(17),
            seatTypes: at(35), seats: seats, remark: at(1))
    }

    /// 票价：点开详情时才查 queryTicketPrice，失败静默返回空（界面显示「票价以12306为准」）
    func prices(for train: LiveTrain, date: Date) async -> [String: String] {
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

// MARK: - 交路 / 运用（联网，界面不出现来源站名）

final class RailService {
    static let shared = RailService()

    func sightings(train code: String) async throws -> [Sighting] {
        try await fetch("https://api.rail.re/train/\(code.uppercased())")
    }

    /// 车组号精确查（如 CRH2A2001）；只给车型（如 CRH2A）时按系列模糊查，返回该系列记录
    func sightings(emu: String) async throws -> [Sighting] {
        let normalized = emu.uppercased()
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: " ", with: "")
        return try await fetch("https://api.rail.re/emu/\(normalized)")
    }

    private func fetch(_ url: String) async throws -> [Sighting] {
        let data = try await HTTP.get(url)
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
