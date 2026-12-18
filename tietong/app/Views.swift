import SwiftUI

// MARK: - 系统原生液态玻璃（单层，不手搭衬底/描边/阴影）
// iOS 26+ 用系统 Liquid Glass API；iOS 16-25 回退系统材质。
extension View {
    /// 卡片玻璃：glassEffect(.regular) / 回退 ultraThinMaterial
    @ViewBuilder
    func ttGlassCard(cornerRadius: CGFloat = 14) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius))
        } else {
            self.background(.ultraThinMaterial,
                            in: RoundedRectangle(cornerRadius: cornerRadius))
        }
    }

    /// 胶囊玻璃（chips）：带系统蓝 tint 的 glassEffect / 回退蓝底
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

    /// 席别小牌玻璃：有票绿 tint / 无票灰 tint
    @ViewBuilder
    func ttGlassSeat(hasTicket: Bool) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.tint(hasTicket ? Color.green.opacity(0.55)
                                                     : Color.gray.opacity(0.35)),
                             in: RoundedRectangle(cornerRadius: 7))
        } else {
            self.background(hasTicket ? Color.green.opacity(0.14) : Color.gray.opacity(0.14),
                            in: RoundedRectangle(cornerRadius: 7))
        }
    }

    /// 主按钮：.glassProminent / 回退 borderedProminent
    @ViewBuilder
    func ttProminentButton() -> some View {
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glassProminent)
        } else {
            self.buttonStyle(.borderedProminent)
        }
    }

    /// 次按钮：.glass / 回退 bordered
    @ViewBuilder
    func ttGlassButton() -> some View {
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glass)
        } else {
            self.buttonStyle(.bordered)
        }
    }

    /// 圆形玻璃按钮（交换钮）：.glass + circle 形状 / 回退 bordered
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
    var body: some View {
        Text(text)
            .font(.caption)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .foregroundColor(highlighted ? .white : .blue)
            .ttGlassChip(highlighted: highlighted)
    }
}

struct SeatChipsView: View {
    var train: TrainInfo
    var date: Date
    var cacheKey: String? = nil
    @State private var prices: [String: String] = [:]
    @State private var priceLoaded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if train.seats.isEmpty {
                Text("席别信息以12306为准").font(.caption).foregroundColor(.secondary)
            } else {
                FlowLayout(items: train.seats) { seat in
                    Text(seatText(seat))
                        .font(.caption)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .foregroundColor(seat.hasTicket ? .green : .secondary)
                        .ttGlassSeat(hasTicket: seat.hasTicket)
                }
                if priceLoaded && prices.isEmpty {
                    Text("票价以12306为准").font(.caption2).foregroundColor(.secondary)
                }
            }
        }
        .task(id: train.id) {
            // 离线缓存里已有票价就直接显示，不联网
            prices = train.prices
            priceLoaded = !train.prices.isEmpty
            if priceLoaded { return }
            let p = await TicketService.shared.prices(for: train, date: date)
            prices = p
            priceLoaded = true
            if let cacheKey = cacheKey, !p.isEmpty {
                OfflineCache.updatePrices(cacheKey: cacheKey, trainID: train.id, prices: p)
            }
        }
    }

    private func seatText(_ seat: SeatInfo) -> String {
        if let price = prices[seat.name] {
            return "\(seat.name) \(price) \(seat.availabilityText)"
        }
        return "\(seat.name) \(seat.availabilityText)"
    }
}

/// 极简流式布局：每行最多 3 个
struct FlowLayout<Item: Identifiable, Content: View>: View {
    var items: [Item]
    var content: (Item) -> Content
    var body: some View {
        let rows = stride(from: 0, to: items.count, by: 3).map {
            Array(items[$0..<min($0 + 3, items.count)])
        }
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 5) {
                    ForEach(row) { item in content(item) }
                }
            }
        }
    }
}

// MARK: - 车次主页（一级：只留查询条件 + 最近查询）

enum TrainRoute: Hashable {
    case results(from: Station, to: Station, date: Date, cachedKey: String?)
    case compare(from: Station, to: Station)
}

struct TrainQueryView: View {
    @EnvironmentObject var stationStore: StationStore
    @State private var from = Station(name: "北京南", code: "VNP", pinyin: "beijingnan", abbr: "bjn")
    @State private var to = Station(name: "上海虹桥", code: "AOH", pinyin: "shanghaihongqiao", abbr: "shhq")
    @State private var date = Date()
    @State private var pickingFrom = false
    @State private var pickingTo = false
    @State private var path: [TrainRoute] = []
    @State private var recent: [TrainQueryCache] = []

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 16) {
                    queryCard
                    Button {
                        path.append(.compare(from: from, to: to))
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "arrow.left.arrow.right.square")
                                .foregroundColor(.blue)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("调图对比").bold().foregroundColor(.primary)
                                Text("对比调图前后两个日期的新增、取消与时刻变更")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption).foregroundColor(.secondary)
                        }
                        .padding(14)
                        .ttGlassCard()
                    }
                    VStack(spacing: 8) {
                        Image(systemName: "tram.fill")
                            .font(.system(size: 44)).foregroundColor(.blue.opacity(0.6))
                        Text("选择出发站、到达站和日期，点查询看车次")
                            .foregroundColor(.secondary)
                        Text("仅查询，不售票；购票请前往12306官方渠道")
                            .font(.footnote).foregroundColor(.secondary)
                    }
                    .padding(.top, 8)
                    if !recent.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("最近查询（离线可看）").font(.headline)
                            ForEach(recent) { item in
                                Button {
                                    let f = Station(name: item.fromName, code: item.fromCode, pinyin: "", abbr: "")
                                    let t = Station(name: item.toName, code: item.toCode, pinyin: "", abbr: "")
                                    let d = OfflineCache.date(fromDayText: item.dateText) ?? Date()
                                    path.append(.results(from: f, to: t, date: d, cachedKey: item.key))
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("\(item.fromName) → \(item.toName)")
                                                .foregroundColor(.primary)
                                            Text("\(item.dateText) · 共\(item.trains.count)趟 · \(OfflineCache.updatedText(item.savedAt))")
                                                .font(.caption).foregroundColor(.secondary)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption).foregroundColor(.secondary)
                                    }
                                    .padding(12)
                                    .ttGlassCard(cornerRadius: 12)
                                }
                            }
                            Text("离线只能看上次查询的缓存，余票和票价不是实时的，以12306为准。")
                                .font(.caption2).foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding()
            }
            .navigationTitle("铁通 · 车次")
            .navigationDestination(for: TrainRoute.self) { route in
                switch route {
                case .results(let f, let t, let d, let key):
                    TrainResultsView(from: f, to: t, date: d, cachedKey: key)
                case .compare(let f, let t):
                    CompareView(from: f, to: t)
                }
            }
            .sheet(isPresented: $pickingFrom) {
                StationPickerView(title: "出发站") { from = $0 }
            }
            .sheet(isPresented: $pickingTo) {
                StationPickerView(title: "到达站") { to = $0 }
            }
            .onAppear {
                stationStore.loadIfNeeded()
                recent = OfflineCache.recentTrainQueries()
            }
        }
    }

    private var queryCard: some View {
        VStack(spacing: 12) {
            HStack {
                Button { pickingFrom = true } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("出发").font(.caption).foregroundColor(.secondary)
                        Text(from.name).font(.title3).bold().foregroundColor(.primary)
                    }
                }
                Spacer()
                Button {
                    swap(&from, &to)
                } label: {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.body).bold().foregroundColor(.blue)
                        .padding(2)
                }
                .ttGlassCircleButton()
                Spacer()
                Button { pickingTo = true } label: {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("到达").font(.caption).foregroundColor(.secondary)
                        Text(to.name).font(.title3).bold().foregroundColor(.primary)
                    }
                }
            }
            HStack {
                // 日期选择区：系统 DatePicker，放在玻璃卡内
                DatePicker("出发日期", selection: $date,
                           in: Date()...Date().addingTimeInterval(14 * 24 * 3600),
                           displayedComponents: .date)
                    .labelsHidden()
                Spacer()
                Button {
                    path.append(.results(from: from, to: to, date: date, cachedKey: nil))
                } label: {
                    Text("查询车次")
                        .bold().padding(.horizontal, 18).padding(.vertical, 8)
                }
                .ttProminentButton()
            }
            if !stationStore.loadedFromNetwork {
                Text("车站表加载中，暂用常用站；查不到的站稍后再试")
                    .font(.caption2).foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding()
        .ttGlassCard()
    }
}

// MARK: - 车次结果页（二级）

struct TrainResultsView: View {
    var from: Station
    var to: Station
    var date: Date
    var cachedKey: String? = nil

    @State private var trains: [TrainInfo] = []
    @State private var loading = true
    @State private var errorText: String? = nil
    @State private var cachedAt: Date? = nil
    @State private var currentCacheKey: String? = nil
    @State private var filter = "全部"
    @State private var onlyAvailable = false
    @State private var started = false

    private let filters = ["全部", "G", "D", "C", "Z", "T", "K", "普速"]
    private var filtered: [TrainInfo] {
        trains.filter { t in
            (filter == "全部" || t.typeCategory == filter) &&
            (!onlyAvailable || t.hasTicket)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            headerCard
            if let cachedAt = cachedAt {
                Text("离线缓存 · \(OfflineCache.updatedText(cachedAt))，余票票价以12306为准")
                    .font(.caption).bold().foregroundColor(.orange)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .ttGlassCard(cornerRadius: 10)
                    .padding(.horizontal).padding(.top, 8)
            }
            if loading {
                Spacer()
                VStack(spacing: 12) {
                    ProgressView("正在从12306查询车次…")
                }
                .padding(20)
                .ttGlassCard()
                Spacer()
            } else if let errorText = errorText {
                Spacer()
                VStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.largeTitle).foregroundColor(.orange)
                    Text(errorText).multilineTextAlignment(.center)
                        .foregroundColor(.secondary)
                    Button("重试") { Task { await search() } }
                        .ttProminentButton()
                }
                .padding(20)
                .ttGlassCard()
                .padding(.horizontal)
                Spacer()
            } else if filtered.isEmpty {
                filterBar
                Spacer()
                VStack(spacing: 10) {
                    Text(trains.isEmpty ? "该日期没有查到车次，返回换个日期或车站试试"
                                        : "当前筛选下没有车次")
                        .foregroundColor(.secondary)
                    Text("原始返回 \(trains.count) 趟 · 筛选：\(filterLabel(filter))\(onlyAvailable ? " · 只看有票" : "")")
                        .font(.caption).foregroundColor(.secondary)
                    if filter != "全部" || onlyAvailable {
                        Button("重置筛选（显示全部）") {
                            filter = "全部"
                            onlyAvailable = false
                        }
                        .ttGlassButton()
                    }
                }
                .padding(20)
                .ttGlassCard()
                .padding(.horizontal)
                Spacer()
            } else {
                filterBar
                List(filtered) { train in
                    NavigationLink(destination: TrainDetailView(train: train, date: date, cacheKey: currentCacheKey)) {
                        TrainRowView(train: train, date: date, cacheKey: currentCacheKey)
                            .padding(.horizontal, 12).padding(.vertical, 10)
                            .ttGlassCard()
                    }
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .navigationTitle("\(from.name) → \(to.name)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await search() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(loading)
            }
        }
        .task {
            if started { return }
            started = true
            if let cachedKey = cachedKey,
               let cache = OfflineCache.loadTrains(key: cachedKey) {
                // 最近查询进来：先看离线缓存，点右上角刷新再联网
                trains = cache.trains
                currentCacheKey = cache.key
                cachedAt = cache.savedAt
                loading = false
            } else {
                await search()
            }
        }
    }

    private var headerCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(from.name) → \(to.name)").font(.headline)
                Text(OfflineCache.dayText(date))
                    .font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            if !loading && errorText == nil {
                Text("共 \(filtered.count) 趟")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .padding(12)
        .ttGlassCard(cornerRadius: 12)
        .padding(.horizontal).padding(.top, 8)
    }

    private var filterBar: some View {
        VStack(spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(filters, id: \.self) { f in
                        Button { filter = f } label: {
                            Chip(text: filterLabel(f), highlighted: filter == f)
                        }
                    }
                    Toggle("只看有票", isOn: $onlyAvailable)
                        .font(.caption).fixedSize()
                }
                .padding(.horizontal, 4)
            }
            Text("数据来自12306 · 仅查询，不售票")
                .font(.caption2).foregroundColor(.secondary)
        }
        .padding(10)
        .ttGlassCard(cornerRadius: 12)
        .padding(.horizontal).padding(.vertical, 8)
    }

    private func filterLabel(_ f: String) -> String {
        switch f {
        case "G": return "G 高速"
        case "D": return "D 动车"
        case "C": return "C 城际"
        case "Z": return "Z 直达"
        case "T": return "T 特快"
        case "K": return "K 快速"
        default: return f
        }
    }

    private func search() async {
        loading = true
        errorText = nil
        do {
            trains = try await TicketService.shared.queryTrains(date: date, from: from, to: to)
            OfflineCache.saveTrains(from: from, to: to, date: date, trains: trains)
            currentCacheKey = OfflineCache.trainKey(from: from, to: to, date: date)
            cachedAt = nil
        } catch {
            // 断网/请求失败：有同条件缓存就显示缓存并标注，没有才报错
            if let cache = OfflineCache.loadTrains(from: from, to: to, date: date) {
                trains = cache.trains
                currentCacheKey = cache.key
                cachedAt = cache.savedAt
            } else {
                errorText = error.localizedDescription + "\n（该条件还没有离线缓存，在线查过一次后断网也能看）"
            }
        }
        loading = false
    }
}

struct TrainRowView: View {
    var train: TrainInfo
    var date: Date
    var cacheKey: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(train.code).font(.headline)
                Chip(text: train.typeName)
                Spacer()
                Text(train.durationText).font(.caption).foregroundColor(.secondary)
            }
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(train.departure).font(.title3).bold()
                    Text(train.fromName).font(.subheadline).foregroundColor(.secondary)
                }
                Spacer()
                Image(systemName: "arrow.right").foregroundColor(.secondary)
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(train.arrival).font(.title3).bold()
                    Text(train.toName).font(.subheadline).foregroundColor(.secondary)
                }
            }
            SeatChipsView(train: train, date: date, cacheKey: cacheKey)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - 车站选择（搜索框系统样式，行玻璃卡）

struct StationPickerView: View {
    var title: String
    var onPick: (Station) -> Void
    @EnvironmentObject var stationStore: StationStore
    @Environment(\.dismiss) var dismiss
    @State private var keyword = ""

    var body: some View {
        NavigationStack {
            List(stationStore.search(keyword)) { station in
                Button {
                    onPick(station)
                    dismiss()
                } label: {
                    HStack {
                        Text(station.name).foregroundColor(.primary)
                        Spacer()
                        Text(station.pinyin).font(.caption).foregroundColor(.secondary)
                        Text(station.code).font(.caption).foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .ttGlassCard(cornerRadius: 12)
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .searchable(text: $keyword, prompt: "站名 / 拼音 / 电报码")
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }
}

// MARK: - 车次详情（三级）

struct TrainDetailView: View {
    var train: TrainInfo
    var date: Date
    var cacheKey: String? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text(train.code).font(.largeTitle).bold()
                        Chip(text: train.typeName)
                    }
                    Text("\(train.startName) → \(train.endName)（全程）")
                        .foregroundColor(.secondary)
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading) {
                            Text(train.departure).font(.title2).bold()
                            Text(train.fromName).foregroundColor(.secondary)
                        }
                        Spacer()
                        VStack {
                            Text(train.durationText).font(.caption).foregroundColor(.secondary)
                            Image(systemName: "arrow.right").foregroundColor(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing) {
                            Text(train.arrival).font(.title2).bold()
                            Text(train.toName).foregroundColor(.secondary)
                        }
                    }
                    if !train.remark.isEmpty {
                        Text(train.remark).font(.footnote).foregroundColor(.orange)
                    }
                }
                .padding()
                .ttGlassCard()

                VStack(alignment: .leading, spacing: 8) {
                    Text("席别 · 票价 · 余票").font(.headline)
                    SeatChipsView(train: train, date: date, cacheKey: cacheKey)
                    Text("仅查询，不售票；票价与余票以12306为准，购票请前往12306官方渠道。")
                        .font(.footnote).foregroundColor(.secondary)
                }
                .padding()
                .ttGlassCard()

                RoutingSectionView(trainCode: train.code)
            }
            .padding()
        }
        .navigationTitle("\(train.code)次")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 调图对比（调图前后新旧车次对比）

struct CompareView: View {
    @State var from: Station
    @State var to: Station
    @State private var dateBefore = Date()
    @State private var dateAfter = Date().addingTimeInterval(7 * 24 * 3600)
    @State private var pickingFrom = false
    @State private var pickingTo = false
    @State private var showResult = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 12) {
                    HStack {
                        Button { pickingFrom = true } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("出发").font(.caption).foregroundColor(.secondary)
                                Text(from.name).font(.title3).bold().foregroundColor(.primary)
                            }
                        }
                        Spacer()
                        Button { swap(&from, &to) } label: {
                            Image(systemName: "arrow.left.arrow.right")
                                .font(.body).bold().foregroundColor(.blue)
                                .padding(2)
                        }
                        .ttGlassCircleButton()
                        Spacer()
                        Button { pickingTo = true } label: {
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("到达").font(.caption).foregroundColor(.secondary)
                                Text(to.name).font(.title3).bold().foregroundColor(.primary)
                            }
                        }
                    }
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("调图前").font(.caption).foregroundColor(.secondary)
                            DatePicker("调图前", selection: $dateBefore,
                                       in: Date().addingTimeInterval(-30 * 24 * 3600)
                                           ...Date().addingTimeInterval(30 * 24 * 3600),
                                       displayedComponents: .date)
                                .labelsHidden()
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Text("调图后").font(.caption).foregroundColor(.secondary)
                            DatePicker("调图后", selection: $dateAfter,
                                       in: Date().addingTimeInterval(-30 * 24 * 3600)
                                           ...Date().addingTimeInterval(30 * 24 * 3600),
                                       displayedComponents: .date)
                                .labelsHidden()
                        }
                    }
                    Button {
                        showResult = true
                    } label: {
                        Text("开始对比").bold()
                            .padding(.horizontal, 22).padding(.vertical, 8)
                    }
                    .ttProminentButton()
                }
                .padding()
                .ttGlassCard()

                Text("说明：12306 预售期约 15 天，超出预售期的日期查不到车次，那是预售期限制、不是没车；过去的日期 12306 也查不到，只能用之前查过的离线缓存。全部类型列车（G/D/C/Z/T/K/普速）都参与对比。仅查询，不售票。")
                    .font(.footnote).foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .ttGlassCard(cornerRadius: 12)

                NavigationLink(destination: CompareResultsView(from: from, to: to,
                                                              dateBefore: dateBefore,
                                                              dateAfter: dateAfter),
                               isActive: $showResult) { EmptyView() }
                    .hidden()
            }
            .padding()
        }
        .navigationTitle("调图对比")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $pickingFrom) {
            StationPickerView(title: "出发站") { from = $0 }
        }
        .sheet(isPresented: $pickingTo) {
            StationPickerView(title: "到达站") { to = $0 }
        }
    }
}

struct CompareResultsView: View {
    var from: Station
    var to: Station
    var dateBefore: Date
    var dateAfter: Date

    @State private var before: [TrainInfo]? = nil
    @State private var after: [TrainInfo]? = nil
    @State private var errorBefore: String? = nil
    @State private var errorAfter: String? = nil
    @State private var cachedNote: String? = nil
    @State private var loading = true
    @State private var started = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if loading {
                    VStack(spacing: 12) {
                        ProgressView("正在查询两个日期的车次…")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(24)
                    .ttGlassCard()
                } else if let errorBefore = errorBefore {
                    errorCard(title: "调图前（\(OfflineCache.dayText(dateBefore))）查询失败",
                              message: errorBefore)
                } else if let errorAfter = errorAfter {
                    errorCard(title: "调图后（\(OfflineCache.dayText(dateAfter))）查询失败",
                              message: errorAfter + "\n若日期超出 12306 约 15 天预售期，这是预售期限制，不是没车。")
                } else if let before = before, let after = after {
                    if let cachedNote = cachedNote {
                        Text(cachedNote)
                            .font(.caption).bold().foregroundColor(.orange)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                            .ttGlassCard(cornerRadius: 10)
                    }
                    summaryCard(before: before, after: after)
                    groupSections(before: before, after: after)
                    Text("仅查询，不售票；车次与时刻以12306为准。")
                        .font(.caption2).foregroundColor(.secondary)
                }
            }
            .padding()
        }
        .navigationTitle("\(from.name) → \(to.name) 对比")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if started { return }
            started = true
            await load()
        }
    }

    private func errorCard(title: String, message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).bold().foregroundColor(.orange)
            Text(message).font(.subheadline).foregroundColor(.secondary)
            Text("一侧查不到就不做对比，避免把空列表算成全是新增/取消。")
                .font(.caption).foregroundColor(.secondary)
            Button("重试") { Task { await load() } }
                .ttProminentButton()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .ttGlassCard()
    }

    // MARK: 分组计算

    private struct Groups {
        var added: [TrainInfo] = []
        var removed: [TrainInfo] = []
        var changed: [(old: TrainInfo, new: TrainInfo)] = []
        var renamed: [(old: TrainInfo, new: TrainInfo)] = []
        var unchanged: [TrainInfo] = []
    }

    private func groups(before: [TrainInfo], after: [TrainInfo]) -> Groups {
        var g = Groups()
        let beforeByCode = Dictionary(before.map { ($0.code, $0) },
                                      uniquingKeysWith: { first, _ in first })
        let afterByCode = Dictionary(after.map { ($0.code, $0) },
                                     uniquingKeysWith: { first, _ in first })
        var removed = before.filter { afterByCode[$0.code] == nil }
        var added = after.filter { beforeByCode[$0.code] == nil }
        for train in after {
            guard let old = beforeByCode[train.code] else { continue }
            if old.departure != train.departure || old.arrival != train.arrival
                || old.duration != train.duration {
                g.changed.append((old, train))
            } else {
                g.unchanged.append(train)
            }
        }
        // 疑似改号：发到时刻相同、车次号不同
        var stillRemoved: [TrainInfo] = []
        for old in removed {
            if let idx = added.firstIndex(where: {
                $0.departure == old.departure && $0.arrival == old.arrival
            }) {
                g.renamed.append((old, added.remove(at: idx)))
            } else {
                stillRemoved.append(old)
            }
        }
        removed = stillRemoved
        g.added = added.sorted { $0.departure < $1.departure }
        g.removed = removed.sorted { $0.departure < $1.departure }
        g.changed.sort { $0.new.departure < $1.new.departure }
        g.renamed.sort { $0.new.departure < $1.new.departure }
        g.unchanged.sort { $0.departure < $1.departure }
        return g
    }

    private func summaryCard(before: [TrainInfo], after: [TrainInfo]) -> some View {
        let g = groups(before: before, after: after)
        return VStack(alignment: .leading, spacing: 6) {
            Text("调图前 \(before.count) 趟 · 调图后 \(after.count) 趟").bold()
            Text("新增 \(g.added.count) · 取消 \(g.removed.count) · 时刻变更 \(g.changed.count) · 疑似改号 \(g.renamed.count) · 未变化 \(g.unchanged.count)")
                .font(.subheadline).foregroundColor(.secondary)
            Text("\(OfflineCache.dayText(dateBefore)) → \(OfflineCache.dayText(dateAfter))")
                .font(.caption).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .ttGlassCard()
    }

    @ViewBuilder
    private func groupSections(before: [TrainInfo], after: [TrainInfo]) -> some View {
        let g = groups(before: before, after: after)
        if !g.added.isEmpty {
            sectionCard(title: "新增车次（\(g.added.count)）", color: .green) {
                ForEach(g.added) { train in trainLine(train) }
            }
        }
        if !g.removed.isEmpty {
            sectionCard(title: "取消车次（\(g.removed.count)）", color: .red) {
                ForEach(g.removed) { train in trainLine(train) }
            }
        }
        if !g.changed.isEmpty {
            sectionCard(title: "时刻变更（\(g.changed.count)）", color: .orange) {
                ForEach(Array(g.changed.enumerated()), id: \.offset) { _, pair in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(pair.new.code).bold()
                            Chip(text: pair.new.typeName)
                        }
                        Text("\(pair.old.departure) → \(pair.old.arrival)（\(pair.old.durationText)）  变为  \(pair.new.departure) → \(pair.new.arrival)（\(pair.new.durationText)）")
                            .font(.subheadline).foregroundColor(.secondary)
                    }
                }
            }
        }
        if !g.renamed.isEmpty {
            sectionCard(title: "疑似改号（\(g.renamed.count)）", color: .purple) {
                ForEach(Array(g.renamed.enumerated()), id: \.offset) { _, pair in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("疑似改号 \(pair.old.code) -> \(pair.new.code)").bold()
                        Text("\(pair.new.departure) → \(pair.new.arrival) · \(pair.new.durationText) · \(pair.new.typeName)")
                            .font(.subheadline).foregroundColor(.secondary)
                    }
                }
            }
        }
        if !g.unchanged.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                DisclosureGroup("未变化（\(g.unchanged.count) 趟）") {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(g.unchanged) { train in trainLine(train) }
                    }
                    .padding(.top, 8)
                }
                .font(.headline)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .ttGlassCard()
        }
        if g.added.isEmpty && g.removed.isEmpty && g.changed.isEmpty && g.renamed.isEmpty {
            Text("两个日期车次没有变化。")
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .ttGlassCard()
        }
    }

    private func sectionCard<Content: View>(title: String, color: Color,
                                            @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline).foregroundColor(color)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .ttGlassCard()
    }

    private func trainLine(_ train: TrainInfo) -> some View {
        HStack(spacing: 8) {
            Text(train.code).bold()
            Chip(text: train.typeName)
            Spacer()
            Text("\(train.departure) → \(train.arrival)")
                .font(.subheadline)
            Text(train.durationText)
                .font(.caption).foregroundColor(.secondary)
        }
    }

    // MARK: 查询（复用车次查询 + 离线缓存）

    private func load() async {
        loading = true
        errorBefore = nil
        errorAfter = nil
        cachedNote = nil
        var notes: [String] = []
        do {
            before = try await query(date: dateBefore, label: "调图前", notes: &notes)
        } catch {
            errorBefore = error.localizedDescription
        }
        if errorBefore == nil {
            do {
                after = try await query(date: dateAfter, label: "调图后", notes: &notes)
            } catch {
                errorAfter = error.localizedDescription
            }
        }
        if !notes.isEmpty {
            cachedNote = "离线缓存：" + notes.joined(separator: "；") + "，余票票价以12306为准"
        }
        loading = false
    }

    private func query(date: Date, label: String, notes: inout [String]) async throws -> [TrainInfo] {
        do {
            let trains = try await TicketService.shared.queryTrains(date: date, from: from, to: to)
            OfflineCache.saveTrains(from: from, to: to, date: date, trains: trains)
            return trains
        } catch {
            if let cache = OfflineCache.loadTrains(from: from, to: to, date: date) {
                notes.append("\(label) \(OfflineCache.updatedText(cache.savedAt))")
                return cache.trains
            }
            throw error
        }
    }
}
