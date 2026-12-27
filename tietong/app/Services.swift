import Foundation

// 联网处：交路与运用查询；余票/票价/列车标识走 12306 手动查询（TicketViews.swift，
// 只在用户点查询时请求，不登录、不售票、不自动刷新）。
// 车次时刻 / 调图对比 / 站表全部离线（预置数据包，见 OfflineData.swift），不发请求。

enum TTError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let m): return m }
    }
}

enum HTTP {
    // 带 cookie 的会话：12306 手动查询要先拿 cookie；交路查询共用无妨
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

// MARK: - 交路 / 运用（联网）

final class RailService {
    static let shared = RailService()

    func sightings(train code: String) async throws -> [Sighting] {
        // 组合号（如 G692/3、g1/g2）展开逐个查再合并去重，避免斜杠进 URL 路径；
        // 普通车次仍只发一次手动查询，不轮询、不整库抓取。
        let codes = RoutingChain.expand(code)
        var merged: [Sighting] = []
        var seen = Set<String>()
        for c in codes {
            for s in try await fetch("https://api.rail.re/train/\(c)") where seen.insert(s.id).inserted {
                merged.append(s)
            }
        }
        return merged.sorted { $0.date > $1.date }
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
