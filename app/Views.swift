import SwiftUI

// MARK: - 系统原生液态玻璃（单层，不手搭衬底/描边/阴影）
// iOS 26+ 用系统 Liquid Glass API；iOS 16-25 回退系统材质。
extension View {
    @ViewBuilder
    func ttGlassCard(cornerRadius: CGFloat = 14) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius))
        } else {
            self.background(.ultraThinMaterial,
                            in: RoundedRectangle(cornerRadius: cornerRadius))
        }
    }

    // 实色底卡片（不用液态玻璃）：浅色白、深色深色底，系统自适应
    func ttSolidCard(cornerRadius: CGFloat = 12) -> some View {
        self.background(Color(UIColor.systemBackground),
                        in: RoundedRectangle(cornerRadius: cornerRadius))
    }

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

    @ViewBuilder
    func ttProminentButton() -> some View {
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glassProminent)
        } else {
            self.buttonStyle(.borderedProminent)
        }
    }

    @ViewBuilder
    func ttGlassButton() -> some View {
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glass)
        } else {
            self.buttonStyle(.bordered)
        }
    }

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
            .foregroundColor(highlighted ? .white : .primary)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .ttGlassChip(highlighted: highlighted)
    }
}

// MARK: - 车次查询（完全离线）

enum TrainRoute: Hashable {
    case results(from: Station, to: Station, date: Date)
    case detail(result: TrainResult, from: Station, to: Station, date: Date)
    case compare(from: Station, to: Station)
    case compareResults(from: Station, to: Station, before: Date, after: Date)
}

struct TrainQueryView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var from = Station(name: "锦州北", code: "JFT", pinyin: "", abbr: "")
    @State private var to = Station(name: "北京朝阳", code: "IFP", pinyin: "", abbr: "")
    @State private var date = Date()
    @State private var path: [TrainRoute] = []
    @State private var pickingFrom = false
    @State private var pickingTo = false

    private var pack: OfflineData { OfflineData.shared }
    private var dateInPack: Bool { pack.dayOffset(for: date) != nil }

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
                            DatePicker("", selection: $date, displayedComponents: .date)
                                .labelsHidden()
                        }
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .ttGlassCard(cornerRadius: 12)
                        if !dateInPack {
                            Text("所选日期不在离线数据包覆盖期（\(pack.feedStartText) 至 \(pack.feedEndText)）内，该日期无开行数据。")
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
                    .background(colorScheme == .dark ? Color(white: 0.12) : Color.white,
                                in: RoundedRectangle(cornerRadius: 14))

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
                        .ttGlassCard()
                    }
                    .buttonStyle(.plain)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("离线时刻表").font(.subheadline).bold()
                        Text("数据包 \(pack.feedVersion) · 覆盖 \(pack.feedStartText) 至 \(pack.feedEndText) · \(pack.trainCount) 趟 / \(pack.stationCount) 站。图定时刻，完全离线查询；临客加开、停运与晚点不在内，出行请以车站公告为准。仅查询，不售票。")
                            .font(.caption).foregroundColor(.secondary)
                        if let err = pack.loadError {
                            Text(err).font(.caption).foregroundColor(.red)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .ttGlassCard()
                }
                .padding()
            }
            .navigationTitle("车次")
            .navigationDestination(for: TrainRoute.self) { route in
                switch route {
                case .results(let f, let t, let d):
                    TrainResultsView(from: f, to: t, date: d) { result in
                        path.append(.detail(result: result, from: f, to: t, date: d))
                    }
                case .detail(let result, let f, let t, let d):
                    TrainDetailView(result: result, from: f, to: t, date: d)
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
            .ttGlassCard(cornerRadius: 12)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 二级结果页

struct TrainResultsView: View {
    var from: Station
    var to: Station
    var date: Date
    var onSelect: (TrainResult) -> Void
    @State private var filter = "全部"

    private var all: [TrainResult] { OfflineData.shared.query(from: from, to: to, date: date) }
    private var shown: [TrainResult] {
        filter == "全部" ? all : all.filter { $0.train.prefix == filter }
    }
    private var inPack: Bool { OfflineData.shared.dayOffset(for: date) != nil }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                filterBar
                if !inPack {
                    emptyCard(title: "日期超出数据包覆盖期",
                              message: "离线数据包覆盖 \(OfflineData.shared.feedStartText) 至 \(OfflineData.shared.feedEndText)，\(OfflineCache.dayText(date)) 无开行数据。")
                } else if all.isEmpty {
                    emptyCard(title: "当天没有直达车次",
                              message: "\(from.name) → \(to.name) 在 \(OfflineCache.dayText(date)) 的离线时刻表中没有直达车次（可能该日不开行，或需中转换乘）。")
                } else if shown.isEmpty {
                    VStack(spacing: 8) {
                        Text("当前筛选下没有车次").bold()
                        Text("当天共 \(all.count) 趟，筛选为「\(filter)」后为 0 趟。")
                            .font(.caption).foregroundColor(.secondary)
                        Button("重置筛选") { filter = "全部" }.ttGlassButton()
                    }
                    .frame(maxWidth: .infinity)
                    .padding(16)
                    .ttGlassCard()
                } else {
                    Text("共 \(shown.count) 趟 · 离线图定时刻")
                        .font(.caption).foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(shown) { result in
                        Button { onSelect(result) } label: {
                            TrainRowView(result: result, fromName: from.name, toName: to.name)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding()
        }
        .navigationTitle("\(from.name) → \(to.name)")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(["全部"] + TrainType.filterPrefixes, id: \.self) { f in
                    Button { filter = f } label: {
                        Chip(text: f == "全部" ? "全部" : "\(f) \(TrainType.name(for: f + "1"))",
                             highlighted: filter == f)
                    }
                    .buttonStyle(.plain)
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
        .ttGlassCard()
    }
}

struct TrainRowView: View {
    var result: TrainResult
    var fromName: String
    var toName: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(result.train.code).font(.headline).foregroundColor(.primary)
                Chip(text: result.train.typeName)
                Spacer()
                Text(fmtDuration(result.durationMin))
                    .font(.caption).foregroundColor(.secondary)
            }
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(fmtMin(result.departMin)).font(.title3).bold().foregroundColor(.primary)
                    Text(fromName).font(.caption).foregroundColor(.secondary)
                }
                Image(systemName: "arrow.right").foregroundColor(.secondary)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        Text(fmtMin(result.arriveMin)).font(.title3).bold().foregroundColor(.primary)
                        let dl = dayLabel(result.arriveMin)
                        if !dl.isEmpty {
                            Text(dl).font(.caption2).foregroundColor(.orange)
                        }
                    }
                    Text(toName).font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text("\(result.train.fromName) → \(result.train.toName)")
                        .font(.caption).foregroundColor(.secondary)
                    if result.train.onlyFirstLast {
                        Text("仅首末站时刻").font(.caption2).foregroundColor(.orange)
                    }
                }
            }
        }
        .padding(12)
        .ttGlassCard(cornerRadius: 12)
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
                .listRowBackground(Color.clear.ttGlassCard(cornerRadius: 12))
            }
            .scrollContentBackground(.hidden)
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

// MARK: - 三级详情页

struct TrainDetailView: View {
    var result: TrainResult
    var from: Station
    var to: Station
    var date: Date

    private var train: OfflineTrain { result.train }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text(train.code).font(.title2).bold()
                        Chip(text: train.typeName)
                        Spacer()
                        Text(OfflineCache.dayText(date))
                            .font(.caption).foregroundColor(.secondary)
                    }
                    Text("\(train.fromName) → \(train.toName) · \(from.name) \(fmtMin(result.departMin)) 发，\(to.name) \(fmtMin(result.arriveMin))\(dayLabel(result.arriveMin)) 到 · 历时 \(fmtDuration(result.durationMin))")
                        .font(.subheadline).foregroundColor(.secondary)
                    Text("离线图定时刻，仅查询不售票；出行请以车站公告为准。")
                        .font(.caption2).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .ttGlassCard()

                VStack(alignment: .leading, spacing: 10) {
                    Text("停站时刻").font(.headline)
                    if train.onlyFirstLast {
                        Text("该车次在离线数据包中只有始发与终到站记录，中间站时刻缺失，不做补造；查不到中间站不等于不停靠。")
                            .font(.caption).foregroundColor(.orange)
                    }
                    ForEach(Array(train.stops.enumerated()), id: \.offset) { _, stop in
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
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .ttGlassCard()

                RoutingSectionView(trainCode: train.code)
            }
            .padding()
        }
        .navigationTitle(train.code)
        .navigationBarTitleDisplayMode(.inline)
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
                .ttGlassCard()
            }
            .padding()
        }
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
        .ttGlassCard(cornerRadius: 12)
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
            .ttGlassCard(cornerRadius: 12)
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
                .ttGlassCard()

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
                        .ttGlassButton()
                    if showUnchanged {
                        ForEach(g.unchanged) { trainLine($0) }
                    }
                }
            }
            .padding()
        }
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
        .ttGlassCard()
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
