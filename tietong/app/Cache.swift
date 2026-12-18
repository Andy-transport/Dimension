import Foundation

// MARK: - 离线缓存
// 在线查到的数据落本地，断网时显示上次缓存并标注更新时间。
// 余票/票价是实时数据，缓存只是上次查询的快照，不能当实时。

struct TrainQueryCache: Codable, Identifiable {
    var key: String            // 出发码-到达码-yyyy-MM-dd
    var fromCode: String
    var toCode: String
    var fromName: String
    var toName: String
    var dateText: String       // yyyy-MM-dd
    var savedAt: Date
    var trains: [TrainInfo]
    var id: String { key }
}

struct RoutingCache: Codable {
    var key: String            // train-G1 / emu-CRH2A2001
    var savedAt: Date
    var sightings: [Sighting]
    var chain: [RoutingNode]
}

enum OfflineCache {
    private static var dir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory,
                                            in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let d = base.appendingPathComponent("TietongCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    static func trainKey(from: Station, to: Station, date: Date) -> String {
        "\(from.code)-\(to.code)-\(dayText(date))"
    }

    static func dayText(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return fmt.string(from: date)
    }

    static func date(fromDayText text: String) -> Date? {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return fmt.date(from: text)
    }

    /// 「更新于 HH:mm」，非今天带日期
    static func updatedText(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
        fmt.dateFormat = Calendar.current.isDateInToday(date) ? "HH:mm" : "MM-dd HH:mm"
        return "更新于 \(fmt.string(from: date))"
    }

    // MARK: 车次结果

    private static func trainFile(_ key: String) -> URL {
        dir.appendingPathComponent("train-\(key).json")
    }

    static func saveTrains(from: Station, to: Station, date: Date, trains: [TrainInfo]) {
        let cache = TrainQueryCache(
            key: trainKey(from: from, to: to, date: date),
            fromCode: from.code, toCode: to.code,
            fromName: from.name, toName: to.name,
            dateText: dayText(date), savedAt: Date(), trains: trains)
        write(cache, to: trainFile(cache.key))
        pruneTrainCaches()
    }

    static func loadTrains(from: Station, to: Station, date: Date) -> TrainQueryCache? {
        read(TrainQueryCache.self, from: trainFile(trainKey(from: from, to: to, date: date)))
    }

    static func loadTrains(key: String) -> TrainQueryCache? {
        read(TrainQueryCache.self, from: trainFile(key))
    }

    /// 票价是列表里逐趟懒加载的，查到后回写进对应缓存，离线时一起显示
    static func updatePrices(cacheKey: String, trainID: String, prices: [String: String]) {
        guard !prices.isEmpty,
              var cache = read(TrainQueryCache.self, from: trainFile(cacheKey)),
              let idx = cache.trains.firstIndex(where: { $0.id == trainID })
        else { return }
        cache.trains[idx].prices = prices
        write(cache, to: trainFile(cacheKey))
    }

    /// 最近查询记录（新到旧），离线可点开
    static func recentTrainQueries(limit: Int = 10) -> [TrainQueryCache] {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: nil)) ?? []
        return files
            .filter { $0.lastPathComponent.hasPrefix("train-") && $0.pathExtension == "json" }
            .compactMap { read(TrainQueryCache.self, from: $0) }
            .sorted { $0.savedAt > $1.savedAt }
            .prefix(limit)
            .map { $0 }
    }

    private static func pruneTrainCaches(keep: Int = 20) {
        let all = recentTrainQueries(limit: 100)
        for old in all.dropFirst(keep) {
            try? FileManager.default.removeItem(at: trainFile(old.key))
        }
    }

    // MARK: 交路

    private static func routingFile(_ key: String) -> URL {
        dir.appendingPathComponent("routing-\(key).json")
    }

    static func saveRouting(key: String, sightings: [Sighting], chain: [RoutingNode]) {
        write(RoutingCache(key: key, savedAt: Date(), sightings: sightings, chain: chain),
              to: routingFile(key))
    }

    static func loadRouting(key: String) -> RoutingCache? {
        read(RoutingCache.self, from: routingFile(key))
    }

    // MARK: 交路图原图

    private static func graphFile(train code: String) -> URL {
        dir.appendingPathComponent("graph-\(code.uppercased()).png")
    }

    static func saveGraph(train code: String, data: Data) {
        try? data.write(to: graphFile(train: code), options: .atomic)
    }

    static func loadGraph(train code: String) -> Data? {
        try? Data(contentsOf: graphFile(train: code))
    }

    // MARK: 读写

    private static func write<T: Encodable>(_ value: T, to url: URL) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(value) {
            try? data.write(to: url, options: .atomic)
        }
    }

    private static func read<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(type, from: data)
    }
}
