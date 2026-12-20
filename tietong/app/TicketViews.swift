import Foundation
import SwiftUI

// MARK: - 列车标识（复/智/静/敬/兑/折/铺）+ 余票和价格（12306 手动查）
//
// 口径（2026-12-19 备料，未编译未真机验证）：
// - 标识与余票、票价只来自用户手动点「查询」时 12306 的当次返回，不自动刷新、
//   不轮询、不登录、不售票、不碰验证码；离线时刻表没有这些信息，绝不离线推断
//   （如不能因为车型是复兴号就自己标「复」，静音/敬老/兑换更无从离线得知）。
// - 查询失败/无返回时如实提示，离线时刻照常显示，余票标「未知」，不编造。
// - 标识解析：12306 leftTicket 结果行尾部字段（dw_flag 等）中的标识字/关键词，
//   以及 exchange_train_flag（下标 36，=1 为可积分兑换）。字段口径未经真机核实，
//   解析不到就只显示余票，不硬凑标识。

struct TrainBadge: Identifiable, Hashable {
    var char: String        // 单字标识，如 复
    var name: String        // 全称，如 复兴号
    var meaning: String     // 图例说明
    var id: String { char }

    var color: Color {
        switch char {
        case "复": return Color(red: 0xC0 / 255, green: 0x39 / 255, blue: 0x2B / 255)
        case "智": return Color(red: 0x5B / 255, green: 0x4B / 255, blue: 0xC4 / 255)
        case "静": return Color(red: 0xE6 / 255, green: 0xA8 / 255, blue: 0x17 / 255)
        case "敬": return Color(red: 0x8D / 255, green: 0x6E / 255, blue: 0x63 / 255)
        case "兑": return Color(red: 0x2E / 255, green: 0x86 / 255, blue: 0xC1 / 255)
        case "折": return Color(red: 0xD4 / 255, green: 0x6B / 255, blue: 0x08 / 255)
        case "铺": return Color(red: 0x14 / 255, green: 0x8A / 255, blue: 0x7A / 255)
        default: return .gray
        }
    }

    /// 标识全表（顺序即展示顺序，与 12306 列表常见顺序一致）
    static let catalog: [TrainBadge] = [
        TrainBadge(char: "复", name: "复兴号", meaning: "复兴号动车组担当"),
        TrainBadge(char: "智", name: "智能动车组", meaning: "复兴号智能动车组担当"),
        TrainBadge(char: "静", name: "静音车厢", meaning: "设有静音车厢，可选静音车厢席位"),
        TrainBadge(char: "敬", name: "敬老优待", meaning: "老年旅客优待（具体优惠以12306为准）"),
        TrainBadge(char: "兑", name: "积分兑换", meaning: "可用铁路畅行积分兑换车票"),
        TrainBadge(char: "折", name: "票价折扣", meaning: "部分席别票价有折扣"),
        TrainBadge(char: "铺", name: "可选铺位", meaning: "卧铺可选上/中/下铺"),
    ]

    static func badge(forChar char: String) -> TrainBadge? {
        catalog.first { $0.char == char }
    }

    /// 关键词 → 标识（尾部字段里出现全称/关键词时归一为单字）
    static let keywords: [(String, String)] = [
        ("复兴", "复"), ("智能", "智"), ("静音", "静"), ("敬老", "敬"),
        ("积分兑换", "兑"), ("兑换", "兑"), ("折扣", "折"),
        ("选铺", "铺"), ("铺位", "铺"),
    ]

    /// 从 12306 结果行字段解析标识。只看尾部字段（下标 36 起的标识区），
    /// 避免误认备注/站名里的字；解析不到返回空，不推断。
    static func parse(fields f: [String]) -> [TrainBadge] {
        var found = Set<String>()
        func at(_ i: Int) -> String { i < f.count ? f[i] : "" }
        // exchange_train_flag：1 = 可积分兑换
        if at(36) == "1" { found.insert("兑") }
        guard f.count > 36 else { return ordered(found) }
        for i in 36..<f.count {
            for rawToken in f[i].split(separator: "#", omittingEmptySubsequences: false) {
                let token = rawToken.trimmingCharacters(in: .whitespaces)
                if token.count == 1, badge(forChar: token) != nil {
                    found.insert(token)
                    continue
                }
                for (keyword, char) in keywords where token.contains(keyword) {
                    found.insert(char)
                }
            }
        }
        return ordered(found)
    }

    private static func ordered(_ chars: Set<String>) -> [TrainBadge] {
        catalog.filter { chars.contains($0.char) }
    }
}

/// 单字方形标识（仿 12306 列表的小方块；内容标识，不用玻璃）
struct TrainBadgeView: View {
    var badge: TrainBadge
    var body: some View {
        Text(badge.char)
            .font(.caption2).bold()
            .foregroundColor(.white)
            .frame(width: 18, height: 18)
            .background(badge.color, in: RoundedRectangle(cornerRadius: 4))
            .accessibilityLabel(badge.name)
    }
}

struct TrainBadgeRow: View {
    var badges: [TrainBadge]
    var body: some View {
        HStack(spacing: 4) {
            ForEach(badges) { TrainBadgeView(badge: $0) }
        }
    }
}

/// 标识图例（手动查过之后在结果页/详情页展示，说明每个单字的意思）
struct TrainBadgeLegend: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("列车标识").font(.caption).bold().foregroundColor(.secondary)
            ForEach(TrainBadge.catalog) { badge in
                HStack(spacing: 6) {
                    TrainBadgeView(badge: badge)
                    Text(badge.name).font(.caption)
                    Text(badge.meaning).font(.caption2).foregroundColor(.secondary)
                }
            }
            Text("标识以12306当次查询返回为准，离线时刻表不含标识信息。")
                .font(.caption2).foregroundColor(.secondary)
        }
    }
}

// MARK: - 12306 实时结果模型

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
    var badges: [TrainBadge]   // 复/智/静/敬/兑/折/铺，解析不到为空
    var remark: String
    var id: String { trainNo + code + departure }
    var hasTicket: Bool { seats.contains { $0.hasTicket } }
}

// MARK: - 12306 手动查询（仅查询，不登录、不售票、不碰验证码、不自动刷新）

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

    /// 手动查一趟区间的全部车次余票（含标识）。只在用户点查询时调用一次。
    func queryTrains(date: Date, from: Station, to: Station) async throws -> [LiveTrain] {
        await ensureCookie()
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
        let day = fmt.string(from: date)
        let query = "leftTicketDTO.train_date=\(day)&leftTicketDTO.from_station=\(from.code)&leftTicketDTO.to_station=\(to.code)&purpose_codes=ADULT"
        // 接口名会变：先试常用后缀，响应里带 c_url 时跟随 c_url；
        // 已试过的接口绝不再排队，总尝试次数封顶，全部失败就抛错由界面如实提示。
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
            seatTypes: at(35), seats: seats,
            badges: TrainBadge.parse(fields: f),
            remark: at(1))
    }

    /// 票价：手动查到本趟后才查 queryTicketPrice，失败返回空（界面显示「以12306为准」）
    func prices(for train: LiveTrain, date: Date) async -> [String: String] {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
        let day = fmt.string(from: date)
        let key = "\(train.trainNo)|\(day)|\(train.fromStationNo)|\(train.toStationNo)"
        let cached = lock.withLock { priceCache[key] }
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
            lock.withLock { priceCache[key] = result }
        }
        return result
    }

    /// 是否在 12306 预售期内（今天起 15 天，含今天）；期外不发请求
    static func inPresaleWindow(_ date: Date) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let today = cal.startOfDay(for: Date())
        let day = cal.startOfDay(for: date)
        let diff = cal.dateComponents([.day], from: today, to: day).day ?? -1
        return (0...14).contains(diff)
    }
}

// MARK: - 席别余票一行：逐席别上色，有票绿、无票灰、候补橙
// 结果行此前整行按「任一席别有票」染绿，无票也绿；改逐席别判断。

struct SeatLineView: View {
    var seats: [SeatInfo]
    var body: some View {
        if seats.isEmpty {
            Text("余票：12306未返回席别信息")
                .font(.caption2).foregroundColor(.secondary)
        } else {
            seats.enumerated().reduce(Text("")) { acc, pair in
                let seat = pair.element
                let sep = pair.offset == 0 ? "" : " · "
                let color: Color = seat.hasTicket ? .green
                    : (seat.availability == "候补" ? .orange : .secondary)
                return acc
                    + Text(sep).font(.caption2).foregroundColor(.secondary)
                    + Text("\(seat.name) ").font(.caption2).foregroundColor(.secondary)
                    + Text(seat.availabilityText).font(.caption2)
                        .foregroundColor(color)
                        .fontWeight(seat.hasTicket ? .semibold : .regular)
            }
            .lineLimit(2)
        }
    }
}

// MARK: - 席别余票小标签：有票绿、无票灰、候补橙

struct SeatSummaryView: View {
    var seats: [SeatInfo]
    var prices: [String: String] = [:]
    var body: some View {
        if seats.isEmpty {
            Text("12306未返回席别信息，余票以12306为准。")
                .font(.caption).foregroundColor(.secondary)
        } else {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(seats) { seat in
                    HStack(spacing: 8) {
                        Text(seat.name).font(.caption)
                        Text(seat.availabilityText)
                            .font(.caption).bold()
                            .foregroundColor(seat.hasTicket ? .green
                                             : (seat.availability == "候补" ? .orange : .secondary))
                        Spacer()
                        if let price = prices[seat.name] {
                            Text(price).font(.caption).foregroundColor(.secondary)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - 车次详情「余票和价格」卡（手动查本趟，含标识）

struct TicketSectionView: View {
    var code: String
    var from: Station
    var to: Station
    var date: Date
    var departText: String    // 离线发车 HH:mm，同车次多趟时对齐用

    @State private var loading = false
    @State private var live: LiveTrain?
    @State private var prices: [String: String] = [:]
    @State private var message: String?
    @State private var queriedAt: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("余票和价格").font(.headline)
                if let live, !live.badges.isEmpty {
                    TrainBadgeRow(badges: live.badges)
                }
                Spacer()
                if let queriedAt {
                    Text("查询时间 \(Self.timeText(queriedAt))")
                        .font(.caption2).foregroundColor(.secondary)
                }
            }
            if let live {
                HStack(spacing: 8) {
                    Chip(text: live.canBuy ? "可购" : "不可购", highlighted: live.canBuy, tintOverride: live.canBuy ? .green : .gray)
                    Text("\(live.fromName) \(live.departure) 发 → \(live.toName) \(live.arrival) 到")
                        .font(.caption).foregroundColor(.secondary)
                }
                if !live.badges.isEmpty {
                    Text(live.badges.map { "\($0.char)＝\($0.name)" }.joined(separator: " · "))
                        .font(.caption2).foregroundColor(.secondary)
                }
                SeatSummaryView(seats: live.seats, prices: prices)
                if prices.isEmpty {
                    Text("票价未查到，以12306为准。")
                        .font(.caption2).foregroundColor(.secondary)
                }
            } else if let message {
                Text(message).font(.caption).foregroundColor(.orange)
            } else {
                Text("点下面按钮连12306查本趟余票、票价和列车标识（复/静/敬等）。仅查询，不登录、不售票、不自动刷新。")
                    .font(.caption).foregroundColor(.secondary)
            }
            if !TicketService.inPresaleWindow(date) {
                Text("所选日期不在今天起15天预售期内，12306查不到余票，未发请求。")
                    .font(.caption).foregroundColor(.orange)
            }
            Button {
                Task { await query() }
            } label: {
                if loading {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("正在查询12306…")
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 6)
                } else {
                    Text(live == nil ? "查询余票和价格" : "重新查询")
                        .frame(maxWidth: .infinity).padding(.vertical, 6)
                }
            }
            .ttProminentButton()
            .disabled(loading || !TicketService.inPresaleWindow(date))
            Text("余票、票价与标识以12306当次返回为准。")
                .font(.caption2).foregroundColor(.secondary)
            FareRuleCalculatorView(firstClassPriceText: prices["一等座"])
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .ttSolidCard()
    }

    private func query() async {
        loading = true
        message = nil
        defer { loading = false }
        do {
            let trains = try await TicketService.shared.queryTrains(date: date, from: from, to: to)
            // 按车次号对齐本趟；同号多趟再按发车时刻对齐，对不上如实说
            let sameCode = trains.filter { $0.code == code }
            let match = sameCode.first { $0.departure == departText } ?? sameCode.first
            guard let match else {
                live = nil
                prices = [:]
                queriedAt = Date()
                message = "12306当次返回里没有 \(code)（\(from.name) → \(to.name)），余票未知；离线时刻照常显示。"
                return
            }
            live = match
            queriedAt = Date()
            prices = await TicketService.shared.prices(for: match, date: date)
        } catch {
            message = "查询失败：\(error.localizedDescription) 余票未知，离线时刻照常显示。"
        }
    }

    static func timeText(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm:ss"
        fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return fmt.string(from: date)
    }
}

// MARK: - 动卧与商务座定价新规则测算（2026-12-28 起施行口径，用户给定规则）
//
// 规则：
// - 动卧取消向上取整至百公里；票价锚定现行一等座的 1.6 / 1.8 倍两档
//   （两档对应铺位未核实，界面只标倍率档，不自行命名上/下铺）。
// - 商务座 100km 起步（起码计价里程 100km）；动卧起码计价里程 400km。
// - 在一条线路上计价里程按 20km 档向上取整：1–20km 算 20km、21–40 算 40、
//   41–60 算 60、61–80 算 80、81–100 算 100，超过 100km 同理每 20km 一档。
// - 价格不得低于所经线路最高单价的 100km（商务座）；动卧不得低于最高单价的 400km。
// 测算只按用户输入的分段里程/单价与一等座票价计算，与 12306 当次票价分开显示，
// 标注「测算」，不覆盖、不冒充 12306 票价；实际票价以 12306 为准。
struct FareRuleCalculatorView: View {
    /// 12306 当次查到的一等座票价文本（如 ¥933.5），查到后自动带入，可改
    var firstClassPriceText: String?

    @State private var firstClassText = ""
    @State private var segmentsText = ""
    @State private var multiplier = 1.6

    private struct Segment { var km: Double; var unit: Double }

    private var segments: [Segment] {
        segmentsText
            .replacingOccurrences(of: "，", with: ",")
            .replacingOccurrences(of: "：", with: ":")
            .split(separator: ",")
            .compactMap { part in
                let pair = part.split(separator: ":")
                guard pair.count == 2,
                      let km = Double(pair[0].trimmingCharacters(in: .whitespaces)),
                      let unit = Double(pair[1].trimmingCharacters(in: .whitespaces)),
                      km > 0, unit > 0 else { return nil }
                return Segment(km: km, unit: unit)
            }
    }

    /// 一条线路内计价里程：按 20km 档向上取整
    private func billedKm(_ km: Double) -> Double {
        (km / 20).rounded(.up) * 20
    }

    /// 票价尾数 0.5 元向下取整（新规则口径）
    private func fare(_ value: Double) -> Double {
        (value * 2).rounded(.down) / 2
    }

    private func money(_ value: Double) -> String {
        value == value.rounded() ? "¥\(Int(value))" : String(format: "¥%.1f", value)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()
            Text("动卧与商务座定价测算").font(.subheadline).bold()
            Text("新规则（2026年12月28日起）：动卧取消向上取整至百公里，票价锚定现行一等座的1.6/1.8倍；商务座100km起步，动卧400km起码。每条线路内计价里程按20km档向上取整（1–20km算20km，21–40算40km，41–60算60km，61–80算80km，81–100算100km）。价格不得低于所经线路最高单价的100km，动卧不得低于最高单价的400km。")
                .font(.caption2).foregroundColor(.secondary)
            HStack(spacing: 8) {
                Text("一等座票价").font(.caption)
                TextField("如 933.5", text: $firstClassText)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 130)
                Text("元").font(.caption).foregroundColor(.secondary)
                Spacer()
                Picker("动卧倍率", selection: $multiplier) {
                    Text("1.6倍档").tag(1.6)
                    Text("1.8倍档").tag(1.8)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 170)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("分段里程与单价（每条线路一段，格式 里程:单价，逗号分隔）")
                    .font(.caption)
                TextField("如 35:2.31, 120:1.85", text: $segmentsText)
                    .keyboardType(.numbersAndPunctuation)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
            }
            resultRows
            Text("以上为按新规则口径的测算参考，与上方12306当次票价分开显示；分段里程与单价需自行填入，实际票价以12306为准。")
                .font(.caption2).foregroundColor(.secondary)
        }
        .onAppear { fillFirstClassIfNeeded() }
        .onChange(of: firstClassPriceText) { _ in fillFirstClassIfNeeded() }
    }

    private func fillFirstClassIfNeeded() {
        guard firstClassText.isEmpty, let text = firstClassPriceText else { return }
        let digits = text.filter { $0.isNumber || $0 == "." }
        if !digits.isEmpty { firstClassText = digits }
    }

    @ViewBuilder
    private var resultRows: some View {
        let segs = segments
        let firstClass = Double(firstClassText.trimmingCharacters(in: .whitespaces))
        if segs.isEmpty && firstClass == nil {
            Text("填入一等座票价可测算动卧锚定价；填入分段里程与单价可测算商务座价与价格下限。")
                .font(.caption).foregroundColor(.secondary)
        } else {
            VStack(alignment: .leading, spacing: 4) {
                if !segs.isEmpty {
                    let billed = segs.reduce(0) { $0 + billedKm($1.km) }
                    let rawKm = segs.reduce(0) { $0 + $1.km }
                    let maxUnit = segs.map(\.unit).max() ?? 0
                    let segmentFare = segs.reduce(0) { $0 + billedKm($1.km) * $1.unit }
                    let business = fare(max(segmentFare, maxUnit * 100))
                    row("计价里程",
                        "\(Int(rawKm))km → 分段20km取整后 \(Int(billed))km，最高单价 \(String(format: "%.2f", maxUnit)) 元/km")
                    row("商务座测算",
                        "\(money(business))（分段计价 \(money(fare(segmentFare)))，下限为最高单价×100km＝\(money(fare(maxUnit * 100)))，取高者）")
                    if let firstClass, firstClass > 0 {
                        let anchor = firstClass * multiplier
                        let floorFare = maxUnit * 400
                        row("动卧测算（\(multiplier == 1.6 ? "1.6" : "1.8")倍档）",
                            "\(money(fare(max(anchor, floorFare))))（一等座×\(multiplier == 1.6 ? "1.6" : "1.8")＝\(money(fare(anchor)))，下限为最高单价×400km＝\(money(fare(floorFare)))，取高者；不按百公里取整）")
                    } else {
                        row("动卧下限",
                            "最高单价×400km＝\(money(fare(maxUnit * 400)))；填入一等座票价可测算1.6/1.8倍锚定价")
                    }
                } else if let firstClass, firstClass > 0 {
                    row("动卧测算（1.6倍档）", "\(money(fare(firstClass * 1.6)))（一等座×1.6，不按百公里取整）")
                    row("动卧测算（1.8倍档）", "\(money(fare(firstClass * 1.8)))（一等座×1.8，不按百公里取整）")
                    Text("未填分段单价，未校验最高单价×400km下限；商务座测算需填分段里程与单价。")
                        .font(.caption2).foregroundColor(.secondary)
                }
            }
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(title).font(.caption).bold().frame(width: 118, alignment: .leading)
            Text(value).font(.caption).foregroundColor(.secondary)
            Spacer(minLength: 0)
        }
    }
}
