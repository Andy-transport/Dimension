import SwiftUI

// MARK: - 界面材质（1.0.1 大幅削减玻璃）
// 只保留三处玻璃：①底栏系统原生 TabView；②查询等主按钮 .glassProminent；
// ③交换按钮与筛选/收藏胶囊等小交互控件。其余卡片/行/标签全部系统实色，
// 浅色白底、深色深灰实色，适配深浅色；不用 ultraThinMaterial 冒充实色。
extension View {
    /// 实色卡片：浅色白、深色深灰（secondarySystemGroupedBackground）
    func ttSolidCard(cornerRadius: CGFloat = 14) -> some View {
        self.background(Color(.secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: cornerRadius))
    }

    /// 卡片内层行（出发/到达、日期行、输入框）：浅灰实色，与外层白卡区分
    func ttSolidInner(cornerRadius: CGFloat = 12) -> some View {
        self.background(Color(.systemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: cornerRadius))
    }

    /// 交路图底图：实色白底（深色为黑底），加发丝分隔线界定图面
    func ttSolidDiagram(cornerRadius: CGFloat = 12) -> some View {
        self.background(Color(.systemBackground),
                        in: RoundedRectangle(cornerRadius: cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(Color(.separator), lineWidth: 0.5))
    }

    /// 席别等小标签胶囊：实色填充，不用玻璃
    func ttSolidCapsule() -> some View {
        self.background(Color(.tertiarySystemFill), in: Capsule())
    }

    /// 筛选/收藏胶囊（小交互控件，保留玻璃）：iOS 26 系统玻璃，低版本实色回退
    @ViewBuilder
    func ttGlassChip(highlighted: Bool) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.tint(highlighted ? Color.blue : Color.blue.opacity(0.35)),
                             in: Capsule())
        } else {
            self.background(highlighted ? Color.blue : Color.blue.opacity(0.12),
                            in: Capsule())
        }
    }

    /// 普通标签胶囊（车型/可购等）：实色
    func ttSolidChip(highlighted: Bool) -> some View {
        self.background(highlighted ? Color.blue : Color(.tertiarySystemFill),
                        in: Capsule())
    }

    /// 主按钮（查询车次/开始对比/交路查询，保留玻璃）
    @ViewBuilder
    func ttProminentButton() -> some View {
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glassProminent)
        } else {
            self.buttonStyle(.borderedProminent)
        }
    }

    /// 次要小按钮（刷新/重置/展开/选图等）：系统 bordered，不用玻璃
    func ttSmallButton() -> some View {
        self.buttonStyle(.bordered)
    }

    /// 交换/收藏圆形小按钮（保留玻璃）
    @ViewBuilder
    func ttGlassCircleButton() -> some View {
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glass).buttonBorderShape(.circle)
        } else if #available(iOS 17.0, *) {
            self.buttonStyle(.bordered).buttonBorderShape(.circle)
        } else {
            self.buttonStyle(.bordered)
        }
    }
}

struct Chip: View {
    var text: String
    var highlighted: Bool = false
    /// 仅筛选/收藏等可点胶囊传 true 保留玻璃；普通标签实色
    var glass: Bool = false
    var body: some View {
        let label = Text(text)
            .font(.caption)
            .foregroundColor(highlighted ? .white : .primary)
            .padding(.horizontal, 10).padding(.vertical, 5)
        if glass {
            label.ttGlassChip(highlighted: highlighted)
        } else {
            label.ttSolidChip(highlighted: highlighted)
        }
    }
}

/// 筛选胶囊成组：iOS 26 用系统 GlassEffectContainer 融合，低版本平铺。
struct TTGlassContainer<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder var content: () -> Content
    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content() }
        } else {
            content()
        }
    }
}

// MARK: - 车次查询（离线时刻先出 + 手动查询连12306实时余票）

enum TrainRoute: Hashable {
    case results(from: Station, to: Station, date: Date)
    case detail(row: MergedRow, from: Station, to: Station, date: Date)
    case compare(from: Station, to: Station)
    case compareResults(from: Station, to: Station, before: Date, after: Date)
}

struct TrainQueryView: View {
    @State private var from = Station(name: "锦州北", code: "JFT", pinyin: "", abbr: "")
    @State private var to = Station(name: "北京朝阳", code: "IFP", pinyin: "", abbr: "")
    @State private var date = Date()
    @State private var path: [TrainRoute] = []
    @State private var pickingFrom = false
    @State private var pickingTo = false

    private var pack: OfflineData { OfflineData.shared }
    private var dateInPack: Bool { pack.dayOffset(for: date) != nil }
    /// 12306 预售期：今天起 15 天内（Asia/Shanghai）
    static var liveDateRange: ClosedRange<Date> {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let today = cal.startOfDay(for: Date())
        return today...today.addingTimeInterval(14 * 86400)
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 12) {
                        HStack(alignment: .center, spacing: 10) {
                            stationButton(title: "出发站", station: from) { pickingFrom = true }
                            Button {
                                swap(&from, &to)
                            } label: {
                                Image(systemName: "arrow.left.arrow.right")
                            }
                            .ttGlassCircleButton()
                            stationButton(title: "到达站", station: to) { pickingTo = true }
                        }
                        HStack {
                            Text("出发日期").foregroundColor(.secondary)
                            Spacer()
                            DatePicker("", selection: $date,
                                       in: Self.liveDateRange,
                                       displayedComponents: .date)
                                .labelsHidden()
                        }
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .ttSolidInner(cornerRadius: 12)
                        if !dateInPack {
                            Text("所选日期不在离线数据包覆盖期（\(pack.feedStartText) 至 \(pack.feedEndText)）内，离线兜底无数据，仅显示实时结果。")
                                .font(.caption).foregroundColor(.orange)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        Button {
                            path.append(.results(from: from, to: to, date: date))
                        } label: {
                            Text("查询车次").frame(maxWidth: .infinity).padding(.vertical, 6)
                        }
                        .ttProminentButton()
                    }
                    .padding()
                    .ttSolidCard()

                    Button {
                        path.append(.compare(from: from, to: to))
                    } label: {
                        HStack {
                            Image(systemName: "arrow.left.arrow.right.circle")
                            VStack(alignment: .leading, spacing: 2) {
                                Text("调图对比").bold().foregroundColor(.primary)
                                Text("对比两个日期的车次变化（离线）")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(.secondary)
                        }
                        .padding()
                        .ttSolidCard()
                    }
                    .buttonStyle(.plain)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("12306实时 + 离线兜底").font(.subheadline).bold()
                        Text("点「查询车次」后连12306查实时余票（不登录、不售票、不自动刷新），离线时刻先显示兜底，实时无返回也不会空白。离线数据包 \(pack.feedVersion) · 覆盖 \(pack.feedStartText) 至 \(pack.feedEndText) · \(pack.trainCount) 趟 / \(pack.stationCount) 站。余票票价以12306为准。")
                            .font(.caption).foregroundColor(.secondary)
                        if let err = pack.loadError {
                            Text(err).font(.caption).foregroundColor(.red)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .ttSolidCard()
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("车次")
            .navigationDestination(for: TrainRoute.self) { route in
                switch route {
                case .results(let f, let t, let d):
                    TrainResultsView(from: f, to: t, date: d) { row in
                        path.append(.detail(row: row, from: f, to: t, date: d))
                    }
                case .detail(let row, let f, let t, let d):
                    TrainDetailView(row: row, from: f, to: t, date: d)
                case .compare(let f, let t):
                    CompareView(from: f, to: t) { before, after in
                        path.append(.compareResults(from: f, to: t, before: before, after: after))
                    }
                case .compareResults(let f, let t, let b, let a):
                    CompareResultsView(from: f, to: t, before: b, after: a)
                }
            }
            .sheet(isPresented: $pickingFrom) {
                StationPickerView(title: "选择出发站") { from = $0; pickingFrom = false }
            }
            .sheet(isPresented: $pickingTo) {
                StationPickerView(title: "选择到达站") { to = $0; pickingTo = false }
            }
        }
    }

    private func stationButton(title: String, station: Station, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption).foregroundColor(.secondary)
                Text(station.name).font(.title3).bold().foregroundColor(.primary)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12).padding(.vertical, 10)
            .ttSolidInner(cornerRadius: 12)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 二级结果页（离线先出 + 12306 实时标注，失败绝不空白）

/// 合并行：离线与实时按车次号匹配；实时独有、离线独有都保留显示
struct MergedRow: Identifiable, Hashable {
    var code: String
    var offline: TrainResult?
    var live: LiveTrain?
    var id: String { code + (live?.trainNo ?? "") + String(sortMin) }
    var sortMin: Int { offline?.departMin ?? live?.departureMin ?? 9999 }
    var prefix: String { String(code.prefix(1)) }
}

enum LiveState: Equatable {
    case idle
    case loading
    case success(at: Date, count: Int)
    case failed(String)      // 失败或返回空：保留离线列表 + 横幅
    case outOfWindow         // 超出 15 天预售期：不请求，只显示离线
}

struct TrainResultsView: View {
    var from: Station
    var to: Station
    var date: Date
    var onSelect: (MergedRow) -> Void
    @State private var filter = "全部"
    @State private var liveTrains: [LiveTrain] = []
    @State private var liveState: LiveState = .idle

    private var offlineAll: [TrainResult] { OfflineData.shared.query(from: from, to: to, date: date) }
    private var inPack: Bool { OfflineData.shared.dayOffset(for: date) != nil }

    /// 今天起 15 天内（Asia/Shanghai）才请求 12306
    private var inLiveWindow: Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let today = cal.startOfDay(for: Date())
        let target = cal.startOfDay(for: date)
        let diff = cal.dateComponents([.day], from: today, to: target).day ?? -1
        return (0...14).contains(diff)
    }

    private var merged: [MergedRow] {
        var rows: [MergedRow] = []
        var usedLive = Set<String>()
        for off in offlineAll {
            let variants = Set(RoutingChain.expand(off.train.code))
            let match = liveTrains.first {
                !usedLive.contains($0.id)
                    && (variants.contains($0.code.uppercased())
                        || Set(RoutingChain.expand($0.code)).intersection(variants).isEmpty == false)
            }
            if let match = match { usedLive.insert(match.id) }
            rows.append(MergedRow(code: off.train.code, offline: off, live: match))
        }
        for live in liveTrains where !usedLive.contains(live.id) {
            rows.append(MergedRow(code: live.code, offline: nil, live: live))
        }
        return rows.sorted { $0.sortMin < $1.sortMin }
    }

    private var shown: [MergedRow] {
        filter == "全部" ? merged : merged.filter { $0.prefix == filter }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                liveBanner
                filterBar
                if shown.isEmpty {
                    if merged.isEmpty {
                        emptyCard(title: "当天没有直达车次",
                                  message: "\(from.name) → \(to.name) 在 \(OfflineCache.dayText(date)) 没有查到直达车次（离线时刻表\(inPack ? "" : "未覆盖该日期")，实时结果见上方提示；可能该日不开行，或需中转换乘）。")
                    } else {
                        VStack(spacing: 8) {
                            Text("当前筛选下没有车次").bold()
                            Text("当天共 \(merged.count) 趟，筛选为「\(filter)」后为 0 趟。")
                                .font(.caption).foregroundColor(.secondary)
                            Button("重置筛选") { filter = "全部" }.ttSmallButton()
                        }
                        .frame(maxWidth: .infinity)
                        .padding(16)
                        .ttSolidCard()
                    }
                } else {
                    Text("共 \(shown.count) 趟")
                        .font(.caption).foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(shown) { row in
                        Button { onSelect(row) } label: {
                            MergedRowView(row: row, fromName: from.name, toName: to.name,
                                          liveSucceeded: isLiveSuccess)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("\(from.name) → \(to.name)")
        .navigationBarTitleDisplayMode(.inline)
        // 用户在上一页点了「查询车次」才进到这里，进页请求一次；不轮询、不定时刷新
        .task { await fetchLive() }
    }

    private var isLiveSuccess: Bool {
        if case .success = liveState { return true }
        return false
    }

    @ViewBuilder
    private var liveBanner: some View {
        HStack(alignment: .center, spacing: 8) {
            switch liveState {
            case .idle, .loading:
                ProgressView()
                Text("正在查询12306实时余票…以下先显示离线时刻")
                    .font(.caption).foregroundColor(.secondary)
            case .success(let at, let count):
                Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
                Text("12306实时 · 查询时间 \(Self.timeText(at)) · 共 \(count) 趟 · 余票以12306为准")
                    .font(.caption).foregroundColor(.secondary)
            case .failed(let msg):
                Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.orange)
                Text("实时查询无返回，以下为离线时刻，余票未知。\(msg)")
                    .font(.caption).foregroundColor(.orange)
            case .outOfWindow:
                Image(systemName: "calendar.badge.clock").foregroundColor(.orange)
                Text("所选日期不在今天起15天预售期内，未查实时，以下为离线时刻，余票未知。")
                    .font(.caption).foregroundColor(.orange)
            }
            Spacer()
            if liveState != .loading && liveState != .idle && liveState != .outOfWindow {
                Button("刷新实时") { Task { await fetchLive() } }
                    .font(.caption)
                    .ttSmallButton()
            }
        }
        .padding(12)
        .ttSolidCard(cornerRadius: 12)
    }

    private static func timeText(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm:ss"
        fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return fmt.string(from: date)
    }

    private func fetchLive() async {
        guard inLiveWindow else {
            liveState = .outOfWindow
            return
        }
        liveState = .loading
        do {
            let result = try await TicketService.shared.queryTrains(date: date, from: from, to: to)
            if result.isEmpty {
                liveTrains = []
                liveState = .failed("12306返回为空。")
            } else {
                liveTrains = result
                liveState = .success(at: Date(), count: result.count)
            }
        } catch {
            liveTrains = []
            liveState = .failed(error.localizedDescription)
        }
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            TTGlassContainer(spacing: 8) {
            HStack(spacing: 8) {
                ForEach(["全部"] + TrainType.filterPrefixes, id: \.self) { f in
                    Button { filter = f } label: {
                        Chip(text: f == "全部" ? "全部" : "\(f) \(TrainType.name(for: f + "1"))",
                             highlighted: filter == f, glass: true)
                    }
                    .buttonStyle(.plain)
                }
            }
            }
            .padding(.horizontal, 2)
        }
    }

    private func emptyCard(title: String, message: String) -> some View {
        VStack(spacing: 8) {
            Text(title).bold()
            Text(message).font(.caption).foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .ttSolidCard()
    }
}

struct MergedRowView: View {
    var row: MergedRow
    var fromName: String
    var toName: String
    var liveSucceeded: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(row.code).font(.headline).foregroundColor(.primary)
                Chip(text: TrainType.name(for: row.code))
                if let live = row.live {
                    Chip(text: live.canBuy ? "可购" : "不可购", highlighted: live.canBuy)
                } else if liveSucceeded && row.offline != nil {
                    Text("实时未返回").font(.caption2).foregroundColor(.orange)
                } else if row.live == nil && row.offline == nil {
                    EmptyView()
                }
                if row.offline == nil && row.live != nil {
                    Text("实时独有").font(.caption2).foregroundColor(.blue)
                }
                Spacer()
                Text(durationText)
                    .font(.caption).foregroundColor(.secondary)
            }
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(departText).font(.title3).bold().foregroundColor(.primary)
                    Text(fromName).font(.caption).foregroundColor(.secondary)
                }
                Image(systemName: "arrow.right").foregroundColor(.secondary)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        Text(arriveText).font(.title3).bold().foregroundColor(.primary)
                        if let off = row.offline {
                            let dl = dayLabel(off.arriveMin)
                            if !dl.isEmpty {
                                Text(dl).font(.caption2).foregroundColor(.orange)
                            }
                        }
                    }
                    Text(toName).font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text("\(startName) → \(endName)")
                        .font(.caption).foregroundColor(.secondary)
                    if row.offline?.train.onlyFirstLast == true {
                        Text("仅首末站时刻").font(.caption2).foregroundColor(.orange)
                    }
                }
            }
            if let live = row.live, !live.seats.isEmpty {
                SeatChipsView(seats: live.seats)
            }
            if let live = row.live, !live.remark.isEmpty {
                Text(live.remark).font(.caption2).foregroundColor(.orange)
            }
        }
        .padding(12)
        .ttSolidCard(cornerRadius: 12)
    }

    private var departText: String {
        if let off = row.offline { return fmtMin(off.departMin) }
        return row.live?.departure ?? "--:--"
    }
    private var arriveText: String {
        if let off = row.offline { return fmtMin(off.arriveMin) }
        return row.live?.arrival ?? "--:--"
    }
    private var durationText: String {
        if let off = row.offline { return fmtDuration(off.durationMin) }
        return row.live?.durationText ?? ""
    }
    private var startName: String { row.offline?.train.fromName ?? row.live?.startName ?? "" }
    private var endName: String { row.offline?.train.toName ?? row.live?.endName ?? "" }
}

/// 席别余票小标签：有票绿、无票灰、候补橙
struct SeatChipsView: View {
    var seats: [SeatInfo]
    var prices: [String: String] = [:]

    var body: some View {
        let columns = [GridItem(.adaptive(minimum: 92), spacing: 6, alignment: .leading)]
        LazyVGrid(columns: columns, alignment: .leading, spacing: 6) {
            ForEach(seats) { seat in
                HStack(spacing: 4) {
                    Text(seat.name).font(.caption2).foregroundColor(.secondary)
                    Text(seat.availabilityText)
                        .font(.caption2).bold()
                        .foregroundColor(seat.hasTicket ? .green
                                         : (seat.availability == "候补" ? .orange : .secondary))
                    if let price = prices[seat.name] {
                        Text(price).font(.caption2).foregroundColor(.secondary)
                    }
                }
                .padding(.horizontal, 7).padding(.vertical, 3)
                .ttSolidCapsule()
            }
        }
    }
}

// MARK: - 站名搜索（包内站表，离线）

struct StationPickerView: View {
    var title: String
    var onPick: (Station) -> Void
    @State private var keyword = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(OfflineData.shared.searchStations(keyword)) { station in
                Button {
                    onPick(station)
                } label: {
                    HStack {
                        Text(station.name).foregroundColor(.primary)
                        Spacer()
                        Text(station.code).font(.caption).foregroundColor(.secondary)
                    }
                }
                .listRowBackground(Color(.secondarySystemGroupedBackground))
            }
            .searchable(text: $keyword, prompt: "站名或电报码")
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }
}

// MARK: - 三级详情页（席别余票 + 点开查票价 + 离线停站 + 交路入口）

struct TrainDetailView: View {
    var row: MergedRow
    var from: Station
    var to: Station
    var date: Date
    @State private var prices: [String: String] = [:]
    @State private var priceLoaded = false

    private var offline: TrainResult? { row.offline }
    private var live: LiveTrain? { row.live }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text(row.code).font(.title2).bold()
                        Chip(text: TrainType.name(for: row.code))
                        if let live = live {
                            Chip(text: live.canBuy ? "可购" : "不可购", highlighted: live.canBuy)
                        }
                        Spacer()
                        Text(OfflineCache.dayText(date))
                            .font(.caption).foregroundColor(.secondary)
                    }
                    Text(headerLine)
                        .font(.subheadline).foregroundColor(.secondary)
                    Text("仅查询，不登录、不售票；余票与票价以12306为准。")
                        .font(.caption2).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .ttSolidCard()

                // 席别余票与票价（实时）
                VStack(alignment: .leading, spacing: 10) {
                    Text("席别余票").font(.headline)
                    if let live = live {
                        if live.seats.isEmpty {
                            Text("12306未返回席别信息，余票以12306为准。")
                                .font(.caption).foregroundColor(.secondary)
                        } else {
                            SeatChipsView(seats: live.seats, prices: prices)
                            if priceLoaded && prices.isEmpty {
                                Text("票价未查到，以12306为准。")
                                    .font(.caption2).foregroundColor(.secondary)
                            } else if !priceLoaded {
                                Text("正在查询票价…")
                                    .font(.caption2).foregroundColor(.secondary)
                            }
                        }
                        if !live.remark.isEmpty {
                            Text(live.remark).font(.caption).foregroundColor(.orange)
                        }
                    } else {
                        Text("实时查询无返回，余票未知；以下为离线时刻，余票票价以12306为准。")
                            .font(.caption).foregroundColor(.orange)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .ttSolidCard()

                // 停站时刻（离线包；实时独有车次无离线停站，不补造）
                VStack(alignment: .leading, spacing: 10) {
                    Text("停站时刻").font(.headline)
                    if let result = offline {
                        if result.train.onlyFirstLast {
                            Text("该车次在离线数据包中只有始发与终到站记录，中间站时刻缺失，不做补造；查不到中间站不等于不停靠。")
                                .font(.caption).foregroundColor(.orange)
                        }
                        ForEach(Array(result.train.stops.enumerated()), id: \.offset) { _, stop in
                            let name = OfflineData.shared.stationName(stop.stationIdx)
                            let inSegment = stop.departMin >= result.departMin
                                && stop.arriveMin <= result.arriveMin
                            HStack(spacing: 10) {
                                Circle()
                                    .fill(name == from.name || name == to.name ? Color.blue
                                          : (inSegment ? Color.blue.opacity(0.5) : Color.gray.opacity(0.4)))
                                    .frame(width: 8, height: 8)
                                Text(name)
                                    .bold(name == from.name || name == to.name)
                                    .foregroundColor(inSegment ? .primary : .secondary)
                                Spacer()
                                Text("到 \(fmtMin(stop.arriveMin))\(dayLabel(stop.arriveMin))")
                                    .font(.caption).foregroundColor(.secondary)
                                Text("发 \(fmtMin(stop.departMin))\(dayLabel(stop.departMin))")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                        }
                    } else {
                        Text("该车次为12306实时独有（离线时刻表中没有），停站时刻未收录，不做补造。")
                            .font(.caption).foregroundColor(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .ttSolidCard()

                RoutingSectionView(trainCode: row.code)
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(row.code)
        .navigationBarTitleDisplayMode(.inline)
        // 点开详情时才查票价，失败静默（界面显示以12306为准）
        .task {
            guard let live = live, !priceLoaded else { return }
            prices = await TicketService.shared.prices(for: live, date: date)
            priceLoaded = true
        }
    }

    private var headerLine: String {
        if let result = offline {
            return "\(result.train.fromName) → \(result.train.toName) · \(from.name) \(fmtMin(result.departMin)) 发，\(to.name) \(fmtMin(result.arriveMin))\(dayLabel(result.arriveMin)) 到 · 历时 \(fmtDuration(result.durationMin))"
        }
        if let live = live {
            return "\(live.startName) → \(live.endName) · \(live.fromName) \(live.departure) 发，\(live.toName) \(live.arrival) 到 · 历时 \(live.durationText)"
        }
        return ""
    }
}

// MARK: - 调图对比（离线）

struct CompareView: View {
    @State var from: Station
    @State var to: Station
    var onCompare: (Date, Date) -> Void
    @State private var before = Date()
    @State private var after = Date().addingTimeInterval(7 * 86400)
    @State private var pickingFrom = false
    @State private var pickingTo = false

    private var pack: OfflineData { OfflineData.shared }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 12) {
                    HStack(alignment: .center, spacing: 10) {
                        stationButton(title: "出发站", station: from) { pickingFrom = true }
                        Button { swap(&from, &to) } label: {
                            Image(systemName: "arrow.left.arrow.right")
                        }
                        .ttGlassCircleButton()
                        stationButton(title: "到达站", station: to) { pickingTo = true }
                    }
                    dateRow(title: "调图前", date: $before)
                    dateRow(title: "调图后", date: $after)
                    Text("离线数据包覆盖 \(pack.feedStartText) 至 \(pack.feedEndText)。同一数据包内各车次时刻不变，对比差异主要来自两个日期的开行日不同（新增/取消为该日开行与否）。")
                        .font(.caption).foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        onCompare(before, after)
                    } label: {
                        Text("开始对比").frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .ttProminentButton()
                }
                .padding()
                .ttSolidCard()
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("调图对比")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $pickingFrom) {
            StationPickerView(title: "选择出发站") { from = $0; pickingFrom = false }
        }
        .sheet(isPresented: $pickingTo) {
            StationPickerView(title: "选择到达站") { to = $0; pickingTo = false }
        }
    }

    private func dateRow(title: String, date: Binding<Date>) -> some View {
        HStack {
            Text(title).foregroundColor(.secondary)
            Spacer()
            DatePicker("", selection: date, in: pack.packDateRange, displayedComponents: .date)
                .labelsHidden()
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .ttSolidInner(cornerRadius: 12)
    }

    private func stationButton(title: String, station: Station, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption).foregroundColor(.secondary)
                Text(station.name).font(.title3).bold().foregroundColor(.primary)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12).padding(.vertical, 10)
            .ttSolidInner(cornerRadius: 12)
        }
        .buttonStyle(.plain)
    }
}

struct CompareResultsView: View {
    var from: Station
    var to: Station
    var before: Date
    var after: Date
    @State private var showUnchanged = false

    private var beforeList: [TrainResult] { OfflineData.shared.query(from: from, to: to, date: before) }
    private var afterList: [TrainResult] { OfflineData.shared.query(from: from, to: to, date: after) }

    private struct Groups {
        var added: [TrainResult] = []
        var removed: [TrainResult] = []
        var changed: [(old: TrainResult, new: TrainResult)] = []
        var renumbered: [(old: TrainResult, new: TrainResult)] = []
        var unchanged: [TrainResult] = []
    }

    private func groups() -> Groups {
        var g = Groups()
        let beforeByCode = Dictionary(uniqueKeysWithValues: beforeList.map { ($0.train.code, $0) })
        let afterByCode = Dictionary(uniqueKeysWithValues: afterList.map { ($0.train.code, $0) })
        var removedPool: [TrainResult] = []
        var addedPool: [TrainResult] = []
        for r in afterList {
            if let old = beforeByCode[r.train.code] {
                if old.departMin != r.departMin || old.arriveMin != r.arriveMin {
                    g.changed.append((old, r))
                } else {
                    g.unchanged.append(r)
                }
            } else {
                addedPool.append(r)
            }
        }
        for r in beforeList where afterByCode[r.train.code] == nil {
            removedPool.append(r)
        }
        // 疑似改号：发到时刻相同、车次号不同
        var usedAdded = Set<String>()
        for old in removedPool {
            if let match = addedPool.first(where: {
                !usedAdded.contains($0.train.code)
                    && $0.departMin == old.departMin && $0.arriveMin == old.arriveMin
            }) {
                usedAdded.insert(match.train.code)
                g.renumbered.append((old, match))
            } else {
                g.removed.append(old)
            }
        }
        g.added = addedPool.filter { !usedAdded.contains($0.train.code) }
        return g
    }

    var body: some View {
        let g = groups()
        ScrollView {
            VStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(from.name) → \(to.name)").font(.headline)
                    Text("调图前 \(OfflineCache.dayText(before)) 共 \(beforeList.count) 趟 · 调图后 \(OfflineCache.dayText(after)) 共 \(afterList.count) 趟")
                        .font(.caption).foregroundColor(.secondary)
                    Text("新增 \(g.added.count) · 取消 \(g.removed.count) · 时刻变更 \(g.changed.count) · 疑似改号 \(g.renumbered.count) · 未变化 \(g.unchanged.count)")
                        .font(.caption).bold()
                    Text("离线数据包内时刻不变，差异主要来自开行日不同。")
                        .font(.caption2).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .ttSolidCard()

                if !g.added.isEmpty {
                    sectionCard(title: "新增车次（调图后开行）", color: .green) {
                        ForEach(g.added) { trainLine($0) }
                    }
                }
                if !g.removed.isEmpty {
                    sectionCard(title: "取消车次（调图后不开行）", color: .red) {
                        ForEach(g.removed) { trainLine($0) }
                    }
                }
                if !g.changed.isEmpty {
                    sectionCard(title: "时刻变更", color: .orange) {
                        ForEach(Array(g.changed.enumerated()), id: \.offset) { _, pair in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 8) {
                                    Text(pair.new.train.code).bold()
                                    Chip(text: pair.new.train.typeName)
                                }
                                Text("\(fmtMin(pair.old.departMin))→\(fmtMin(pair.old.arriveMin)) 改为 \(fmtMin(pair.new.departMin))→\(fmtMin(pair.new.arriveMin))")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                        }
                    }
                }
                if !g.renumbered.isEmpty {
                    sectionCard(title: "疑似改号", color: .purple) {
                        ForEach(Array(g.renumbered.enumerated()), id: \.offset) { _, pair in
                            VStack(alignment: .leading, spacing: 2) {
                                Text("疑似改号 \(pair.old.train.code) → \(pair.new.train.code)").bold()
                                Text("发到时刻相同：\(fmtMin(pair.new.departMin)) → \(fmtMin(pair.new.arriveMin))（仅为推测）")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                        }
                    }
                }
                sectionCard(title: "未变化 \(g.unchanged.count) 趟", color: .secondary) {
                    Button(showUnchanged ? "收起" : "展开查看") { showUnchanged.toggle() }
                        .ttSmallButton()
                    if showUnchanged {
                        ForEach(g.unchanged) { trainLine($0) }
                    }
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("对比结果")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func sectionCard<Content: View>(title: String, color: Color,
                                            @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.subheadline).bold().foregroundColor(color)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .ttSolidCard()
    }

    private func trainLine(_ r: TrainResult) -> some View {
        HStack(spacing: 8) {
            Text(r.train.code).bold()
            Chip(text: r.train.typeName)
            Spacer()
            Text("\(fmtMin(r.departMin)) → \(fmtMin(r.arriveMin))\(dayLabel(r.arriveMin)) · \(fmtDuration(r.durationMin))")
                .font(.caption).foregroundColor(.secondary)
        }
    }
}
