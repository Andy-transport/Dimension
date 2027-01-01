import SwiftUI
import PhotosUI
import Photos
import StoreKit
import CoreLocation

// MARK: - 交路链工具

enum RoutingChain {
    /// G692/3 -> [G692, G693]；G693 -> [G693]
    static func expand(_ code: String) -> [String] {
        let normalized = code.uppercased()
            .replacingOccurrences(of: "／", with: "/")
            .filter { !$0.isWhitespace }
        let parts = normalized.split(separator: "/").map(String.init)
        guard let first = parts.first else { return [code.uppercased()] }
        var result = [first]
        let prefix = String(first.prefix(while: { $0.isLetter }))
        for part in parts.dropFirst() {
            if part.allSatisfy({ $0.isNumber }), let n = Int(part) {
                // G692/3：末位替换；G694/1 -> G691
                let digits = String(first.dropFirst(prefix.count))
                if digits.count > part.count {
                    result.append(prefix + String(digits.dropLast(part.count)) + part)
                } else {
                    result.append(prefix + String(n))
                }
            } else {
                result.append(part)
            }
        }
        return result
    }

    static func contains(_ nodeCode: String, target: String) -> Bool {
        // 两边都展开：节点或目标任一为组合号（G692/3、G1/G2）都能命中。
        !Set(expand(nodeCode)).isDisjoint(with: expand(target))
    }

    /// 运用记录日期文本（yyyy-MM-dd…）转 Date，供交路入口按记录日取口径。
    static func date(fromRecordText text: String) -> Date {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return fmt.date(from: String(text.prefix(10))) ?? Date()
    }

    /// 从车组运用记录里挑一天的全部担当车次（收录全部，不只挂一趟）。
    /// 有目标车次时：取最近一个包含该车次的完整日；找不到返回空。
    /// 无目标时：取最近一个至少 2 趟的日子，没有则取最近一天。
    static func pickDay(_ emuSightings: [Sighting], target: String?)
        -> (day: String, nodes: [RoutingNode])? {
        let byDay = Dictionary(grouping: emuSightings) { String($0.date.prefix(10)) }
        let days = byDay.keys.sorted(by: >)
        func nodes(for day: String) -> [RoutingNode] {
            var seen = Set<String>()
            return (byDay[day] ?? []).sorted { $0.date < $1.date }.compactMap { s in
                let code = s.trainNo.uppercased()
                if code.isEmpty || seen.contains(code + s.date) { return nil }
                seen.insert(code + s.date)
                return RoutingNode(code: code, subtitle: "\(s.dateText) · \(s.emuDisplay)")
            }
        }
        if let target = target {
            for day in days {
                let dayNodes = nodes(for: day)
                if dayNodes.contains(where: { contains($0.code, target: target) }) {
                    return (day, dayNodes)
                }
            }
            return nil
        }
        for day in days where (byDay[day]?.count ?? 0) >= 2 {
            return (day, nodes(for: day))
        }
        if let day = days.first { return (day, nodes(for: day)) }
        return nil
    }

    /// 给链上每趟车取离线数据包经停时刻（本地，不联网），拿不到的跳过
    static func fetchTimetables(nodes: [RoutingNode], on date: Date = Date()) async -> [String: [TrainStop]] {
        var result: [String: [TrainStop]] = [:]
        for node in nodes {
            if let stops = OfflineData.shared.timetable(code: node.code, on: date), !stops.isEmpty {
                result[node.code] = stops
            }
        }
        return result
    }
}

/// 原生绘制的交路链图：节点 + 连接线 + 箭头，当前车次高亮
struct RoutingDiagramView: View {
    var nodes: [RoutingNode]
    var highlight: String
    var date: Date = Date()
    var postAdjustmentOnly: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(nodes.enumerated()), id: \.offset) { index, node in
                let isCurrent = RoutingChain.contains(node.code, target: highlight)
                    && !highlight.isEmpty
                HStack(alignment: .top, spacing: 12) {
                    VStack(spacing: 0) {
                        ZStack {
                            Circle()
                                .fill(isCurrent ? Color.blue : Color(UIColor.secondarySystemGroupedBackground))
                                .frame(width: 18, height: 18)
                            Circle()
                                .stroke(Color.blue, lineWidth: 2.5)
                                .frame(width: 18, height: 18)
                        }
                        if index < nodes.count - 1 {
                            Rectangle()
                                .fill(Color.blue.opacity(0.55))
                                .frame(width: 2.5, height: 34)
                            Image(systemName: "arrowtriangle.down.fill")
                                .font(.system(size: 9))
                                .foregroundColor(Color.blue.opacity(0.7))
                                .padding(.bottom, 2)
                        }
                    }
                    .frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(node.code)
                                .font(.headline)
                                .foregroundColor(isCurrent ? .blue : .primary)
                            Chip(text: TrainType.name(for: node.code),
                                 highlighted: true,
                                 typePrefix: String(node.code.prefix(while: { $0.isLetter })))
                            if isCurrent {
                                Text("当前车次").font(.caption).foregroundColor(Color.blue)
                            }
                            Spacer()
                            if !isCurrent {
                                RoutingLinkChip(code: node.code, date: date,
                                                postAdjustmentOnly: postAdjustmentOnly)
                            }
                        }
                        if !node.subtitle.isEmpty {
                            Text(node.subtitle).font(.caption).foregroundColor(.secondary)
                        }
                    }
                    .padding(.bottom, index < nodes.count - 1 ? 14 : 0)
                    Spacer()
                }
            }
        }
    }
}

// MARK: - 列车运行图（专业规范：横轴时间、纵轴车站）
// 垂直线：一簇平行等分线表示时间等分段（10 分钟细线、整点粗线，上下标时刻）；
// 水平线：一簇平行不等分线为各车站中心线（站名线），间距按区间运行时分比例确定；
// 运行线：斜线，停站为水平段，到发时刻在站名线交点体现，车次号标在运行线上；
// 上下行斜率相反自然区分。数据取离线包时刻，缺时刻车次不画并注明，不编造。

struct TimeSpaceDiagramView: View {
    var nodes: [RoutingNode]
    var timetables: [String: [TrainStop]]
    var highlight: String
    /// 骨架区段站（线路运行图传入线路骨架；交路图不传则用当前车次停站）
    var backboneStations: [String]? = nil
    /// 沉浸全屏新页（点击运行图进入）：图占满屏幕，控件悬浮，返回退出
    var immersive: Bool = false
    var immersiveHeight: CGFloat = 0
    @Environment(\.dismiss) private var dismiss
    @State private var showImmersive = false
    @State private var zoom: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1
    // 筛选轨迹：类型（空=全部）/ 班次（0 全部 1 第一班 2 第二班，按发车先后）/ 车次号搜索高亮
    @State private var selectedTypes: Set<String> = []
    @State private var shiftFilter: Int = 0
    @State private var codeSearch: String = ""
    @State private var exportFile: DiagramExportFile?
    @State private var exportMessage: String?

    private struct Point {
        var minutes: Int
        var station: String
        var label: String
        var isDepart: Bool
    }
    private struct Line {
        var code: String
        var points: [Point]
        var stationOrder: [String]
        var isCurrent: Bool
    }

    private var lines: [Line] {
        nodes.compactMap { node in
            // 运行图只留 G/D/C/S 高速类型，N/V/Z/Y 不画（交路图当前车次除外）
            let pre = String(node.code.prefix(while: { $0.isLetter }))
            let isCur = RoutingChain.contains(node.code, target: highlight) && !highlight.isEmpty
            guard ["G", "D", "C", "S"].contains(pre) || isCur else { return nil }
            guard let stops = timetables[node.code], stops.count >= 2 else { return nil }
            var points: [Point] = []
            var dayOffset = 0
            var last = -1
            func adjusted(_ text: String) -> Int? {
                guard let m = Self.minutes(text) else { return nil }
                var value = m + dayOffset
                if value < last - 360 { dayOffset += 1440; value = m + dayOffset }
                last = value
                return value
            }
            for (i, stop) in stops.enumerated() {
                // 到达点（始发站无到达）与出发点（终到站无出发）分开，
                // 两点之间即停站水平段
                if i > 0, stop.arrive != "--", let v = adjusted(stop.arrive) {
                    points.append(Point(minutes: v, station: stop.stationName,
                                        label: stop.arrive, isDepart: false))
                }
                if i < stops.count - 1, stop.depart != "--", let v = adjusted(stop.depart) {
                    points.append(Point(minutes: v, station: stop.stationName,
                                        label: stop.depart, isDepart: true))
                }
                if points.last?.station != stop.stationName {
                    // 到发都缺失时退化为单点（不编造时刻，取已有的一边）
                    let text = stop.depart != "--" ? stop.depart : stop.arrive
                    if let v = adjusted(text) {
                        points.append(Point(minutes: v, station: stop.stationName,
                                            label: text, isDepart: stop.depart != "--"))
                    }
                }
            }
            guard points.count >= 2 else { return nil }
            return Line(code: node.code, points: points,
                        stationOrder: stops.map(\.stationName),
                        isCurrent: RoutingChain.contains(node.code, target: highlight)
                            && !highlight.isEmpty)
        }
    }

    /// 骨架站（粗站名线）：线路骨架或当前/最长车次停站
    private func backboneList(_ allLines: [Line]) -> [String] {
        if let given = backboneStations, given.count >= 2 { return given }
        if let current = allLines.first(where: { $0.isCurrent }) { return current.stationOrder }
        return allLines.max(by: { $0.stationOrder.count < $1.stationOrder.count })?.stationOrder ?? []
    }

    /// 站名线顺序：骨架站按给定顺序，中间插入站只收「夹在两个相邻骨架站之间」
    /// 的站（区段投票），区段内按各车次停站时刻位置的中位数排序。
    /// 旧单趟插入会被跳站/支线车次带偏：如哈大 G701 跳沈阳北经沈阳到四平东，
    /// 把四平东/铁岭西插到沈阳北之后、南段营口东/海城西错位（2026-12-19 真机图）。
    /// 区段投票只认相邻骨架站之间的停靠，跳站车次（前后骨架站不相邻）不投票，
    /// 支线站（如长春/吉林之于哈大）进不了图；排序取中位数不受单趟带偏。
    private func stationSequence(_ allLines: [Line]) -> [String] {
        let backbone: [String]
        if let given = backboneStations, given.count >= 2 {
            backbone = given
        } else if let current = allLines.first(where: { $0.isCurrent }) {
            backbone = current.stationOrder
        } else if let longest = allLines.max(by: { $0.stationOrder.count < $1.stationOrder.count }) {
            backbone = longest.stationOrder
        } else { return [] }
        var backboneSeq: [String] = []
        for st in backbone where !backboneSeq.contains(st) { backboneSeq.append(st) }
        guard backboneSeq.count >= 2 else { return backboneSeq }
        var backboneIndex: [String: Int] = [:]
        for (i, st) in backboneSeq.enumerated() { backboneIndex[st] = i }
        // 区段投票：候选站 -> 区段号（骨架站 i 与 i+1 之间）-> 票数/位置分数
        var segmentVotes: [String: [Int: Int]] = [:]
        var segmentFractions: [String: [Int: [Double]]] = [:]
        for line in allLines {
            let order = line.stationOrder
            var firstMinute: [String: Int] = [:]
            for point in line.points where firstMinute[point.station] == nil {
                firstMinute[point.station] = point.minutes
            }
            var seenInLine = Set<String>()
            for (i, station) in order.enumerated() where backboneIndex[station] == nil {
                guard seenInLine.insert(station).inserted,
                      let prev = order[..<i].last(where: { backboneIndex[$0] != nil }),
                      let next = order.dropFirst(i + 1).first(where: { backboneIndex[$0] != nil }),
                      let pi = backboneIndex[prev], let ni = backboneIndex[next],
                      abs(pi - ni) == 1 else { continue }
                let segment = min(pi, ni)
                segmentVotes[station, default: [:]][segment, default: 0] += 1
                if let tp = firstMinute[prev], let tc = firstMinute[station],
                   let tn = firstMinute[next], tn != tp {
                    var fraction = Double(tc - tp) / Double(tn - tp)
                    if pi > ni { fraction = 1 - fraction }
                    if fraction >= -0.2 && fraction <= 1.2 {
                        segmentFractions[station, default: [:]][segment, default: []]
                            .append(min(1, max(0, fraction)))
                    }
                }
            }
        }
        struct Candidate { var station: String; var segment: Int; var votes: Int; var median: Double }
        var candidates: [Candidate] = []
        for (station, votesBySegment) in segmentVotes {
            guard let best = votesBySegment.max(by: { a, b in
                a.value != b.value ? a.value < b.value : a.key > b.key
            }) else { continue }
            let fractions = (segmentFractions[station]?[best.key] ?? []).sorted()
            let median = fractions.isEmpty ? 0.5 : fractions[fractions.count / 2]
            candidates.append(Candidate(station: station, segment: best.key,
                                        votes: best.value, median: median))
        }
        // 票数多者优先入图，上限封顶；同票按站名定序，避免字典序不确定
        candidates.sort {
            $0.votes != $1.votes ? $0.votes > $1.votes : $0.station < $1.station
        }
        let cap = backboneStations != nil ? 20 : 12
        var bySegment: [Int: [Candidate]] = [:]
        for candidate in candidates.prefix(cap) {
            bySegment[candidate.segment, default: []].append(candidate)
        }
        var seq: [String] = []
        for (i, station) in backboneSeq.enumerated() {
            seq.append(station)
            let inserted = (bySegment[i] ?? []).sorted {
                if $0.median != $1.median { return $0.median < $1.median }
                if $0.votes != $1.votes { return $0.votes > $1.votes }
                return $0.station < $1.station
            }
            seq.append(contentsOf: inserted.map(\.station))
        }
        return seq
    }

    /// 区间运行时分（中位数）：出发站出发 -> 下一站到达
    private func intervalRuntimes(_ allLines: [Line]) -> [String: Int] {
        var samples: [String: [Int]] = [:]
        for line in allLines {
            // 按站聚合到发点
            var byStation: [(station: String, arrive: Int?, depart: Int?)] = []
            for p in line.points {
                if byStation.last?.station == p.station {
                    if p.isDepart { byStation[byStation.count - 1].depart = p.minutes }
                    else { byStation[byStation.count - 1].arrive = p.minutes }
                } else {
                    byStation.append((p.station, p.isDepart ? nil : p.minutes,
                                      p.isDepart ? p.minutes : nil))
                }
            }
            for i in 0..<(byStation.count - 1) {
                guard let dep = byStation[i].depart ?? byStation[i].arrive,
                      let arr = byStation[i + 1].arrive ?? byStation[i + 1].depart,
                      arr > dep, arr - dep < 600 else { continue }
                let key = [byStation[i].station, byStation[i + 1].station]
                    .sorted().joined(separator: "|")
                samples[key, default: []].append(arr - dep)
            }
        }
        return samples.mapValues { values in
            let s = values.sorted()
            return s[s.count / 2]
        }
    }

    static func minutes(_ text: String) -> Int? {
        let parts = text.split(separator: ":")
        guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]) else { return nil }
        return h * 60 + m
    }

    private func prefix(of code: String) -> String {
        String(code.prefix(while: { $0.isLetter }))
    }
    /// 发车时刻：本图轨迹最早一点（始发出发）
    private func departMinutes(_ line: Line) -> Int {
        line.points.map(\.minutes).min() ?? Int.max
    }
    /// 按发车先后排序（同刻按车次号）：第一班=最早、第二班=次早；
    /// 类型筛选已选时在该类型内排序
    private func shiftRanked(_ allLines: [Line]) -> [Line] {
        allLines
            .filter { selectedTypes.isEmpty || selectedTypes.contains(prefix(of: $0.code)) }
            .sorted {
                let a = departMinutes($0), b = departMinutes($1)
                return a != b ? a < b : $0.code < $1.code
            }
    }
    private func passesFilter(_ line: Line, in allLines: [Line]) -> Bool {
        if !selectedTypes.isEmpty && !selectedTypes.contains(prefix(of: line.code)) {
            return false
        }
        if shiftFilter != 0 {
            let ranked = shiftRanked(allLines)
            guard ranked.indices.contains(shiftFilter - 1) else { return false }
            return ranked[shiftFilter - 1].code == line.code
        }
        return true
    }
    private var searchQuery: String {
        codeSearch.trimmingCharacters(in: .whitespaces).uppercased()
    }
    private func isSearchMatch(_ line: Line) -> Bool {
        !searchQuery.isEmpty
            && RoutingChain.expand(line.code).contains { $0.contains(searchQuery) }
    }

    @ViewBuilder
    private func filterBar(allLines: [Line]) -> some View {
        let presentTypes = ["G", "D", "C", "S"].filter { pre in
            allLines.contains { prefix(of: $0.code) == pre }
        }
        let visibleCount = allLines.filter { passesFilter($0, in: allLines) }.count
        let matchCount = allLines.filter { passesFilter($0, in: allLines) && isSearchMatch($0) }.count
        let ranked = shiftRanked(allLines)
        let shiftText = ranked.prefix(2).enumerated().map { i, l in
            "\(i == 0 ? "第一班" : "第二班") \(l.code) \(l.points.min(by: { $0.minutes < $1.minutes })?.label ?? "")"
        }.joined(separator: " · ")
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    filterChip(label: "全部", selected: selectedTypes.isEmpty,
                               tint: .blue, textColor: .white) {
                        selectedTypes = []
                    }
                    ForEach(presentTypes, id: \.self) { pre in
                        filterChip(label: pre,
                                   selected: selectedTypes.contains(pre),
                                   tint: TrainTypeColor.color(forPrefix: pre),
                                   textColor: TrainTypeColor.textColor(forPrefix: pre)) {
                            if selectedTypes.contains(pre) { selectedTypes.remove(pre) }
                            else { selectedTypes.insert(pre) }
                        }
                    }
                    Divider().frame(height: 22)
                    filterChip(label: "全部班次", selected: shiftFilter == 0,
                               tint: .blue, textColor: .white) { shiftFilter = 0 }
                    filterChip(label: "第一班", selected: shiftFilter == 1,
                               tint: .blue, textColor: .white) { shiftFilter = 1 }
                    filterChip(label: "第二班", selected: shiftFilter == 2,
                               tint: .blue, textColor: .white) { shiftFilter = 2 }
                }
                .padding(.horizontal, 2).padding(.vertical, 2)
            }
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                TextField("搜索车次号高亮轨迹，如 G3", text: $codeSearch)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                if !codeSearch.isEmpty {
                    Button { codeSearch = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                    }
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .ttGlassCard(cornerRadius: 12)
            Text(searchQuery.isEmpty
                 ? "筛选轨迹：显示 \(visibleCount)/\(allLines.count) 趟（按发车先后\(shiftText.isEmpty ? "" : "：" + shiftText)）"
                 : (matchCount > 0
                    ? "高亮 \(matchCount) 趟匹配「\(searchQuery)」的轨迹，其余变淡"
                    : "本图没有匹配「\(searchQuery)」的车次"))
                .font(.caption2).foregroundColor(.secondary)
        }
    }

    private func filterChip(label: String, selected: Bool, tint: Color,
                            textColor: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.caption).bold()
                .foregroundColor(selected ? textColor : .primary)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .ttGlassChip(highlighted: selected, tint: tint)
        }
        .buttonStyle(.plain)
    }

    var body: some View {
        if immersive {
            ZStack(alignment: .topLeading) {
                Color(UIColor.systemGroupedBackground).ignoresSafeArea()
                diagramBody
                    .sheet(item: $exportFile) { file in
                        DiagramShareSheet(url: file.url)
                    }
                    .alert("运行图下载", isPresented: Binding(
                        get: { exportMessage != nil },
                        set: { if !$0 { exportMessage = nil } })) {
                        Button("好", role: .cancel) { exportMessage = nil }
                    } message: { Text(exportMessage ?? "") }
                // 沉浸页只留图全屏 + 返回/缩放小钮悬浮，不带筛选/搜索栏；
                // 按钮行避开状态栏/灵动岛（安全区内缩，横屏同样避让）
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        Button { dismiss() } label: {
                            Label("返回", systemImage: "chevron.left")
                                .font(.caption).bold()
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .ttGlassCapsule()
                        }
                        .buttonStyle(.plain)
                        Spacer()
                        Button { zoom = max(0.5, zoom / 1.4) } label: {
                            Image(systemName: "minus.magnifyingglass")
                                .padding(9).ttGlassCircle()
                        }
                        .buttonStyle(.plain)
                        Button { zoom = min(4, zoom * 1.4) } label: {
                            Image(systemName: "plus.magnifyingglass")
                                .padding(9).ttGlassCircle()
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 54)
            }
        } else {
            diagramBody
                .sheet(item: $exportFile) { file in
                    DiagramShareSheet(url: file.url)
                }
                .alert("运行图下载", isPresented: Binding(
                    get: { exportMessage != nil },
                    set: { if !$0 { exportMessage = nil } })) {
                    Button("好", role: .cancel) { exportMessage = nil }
                } message: { Text(exportMessage ?? "") }
                .fullScreenCover(isPresented: $showImmersive) {
                    GeometryReader { geo in
                        TimeSpaceDiagramView(nodes: nodes, timetables: timetables,
                                             highlight: highlight,
                                             backboneStations: backboneStations,
                                             immersive: true,
                                             immersiveHeight: geo.size.height)
                    }
                    .ignoresSafeArea()
                }
        }
    }

    @ViewBuilder
    private var diagramBody: some View {
        let allLines = lines
        let seq = stationSequence(allLines)
        let backboneSet = Set(backboneList(allLines))
        if allLines.isEmpty || seq.isEmpty {
            Text("时刻数据没拿到，暂显示下方顺序链图。")
                .font(.caption).foregroundColor(.secondary)
        } else {
            let runtimes = intervalRuntimes(allLines)
            // 站名线间距按区间运行时分比例（无样本区间按 12 分钟计并在图注说明）
            let gaps: [CGFloat] = (0..<(seq.count - 1)).map { i in
                let key = [seq[i], seq[i + 1]].sorted().joined(separator: "|")
                return CGFloat(runtimes[key] ?? 12)
            }
            let rawTotal = max(gaps.reduce(0, +), 1)
            let topPad: CGFloat = immersive ? 164 : 96
            let bottomPad: CGFloat = immersive ? 26 : 30
            // 斜率按参考图下限校准：太陡/太挤的轨迹降低斜率——
            // 纵向比例 2.6–3.8pt/运行时分（原 3.4–5 太陡），
            // 沉浸页纵向同样封顶不为铺满屏高而拉陡
            let isRoutingDiagram = backboneStations == nil
            let scale = immersive && immersiveHeight > 0
                ? min(isRoutingDiagram ? 5.2 : 3.8, max(0.15, (immersiveHeight - topPad - bottomPad) / rawTotal))
                : (isRoutingDiagram ? min(5.2, max(3.6, 860 / rawTotal)) : min(3.8, max(2.6, 620 / rawTotal)))
            let (stationY, cursor) = Self.stationPositions(seq: seq, gaps: gaps, scale: scale)
            let chartHeight = topPad + cursor + bottomPad
            let minMinute = max(0, ((allLines.flatMap { $0.points.map(\.minutes) }.min() ?? 0) / 60) * 60)
            let maxMinute = (((allLines.flatMap { $0.points.map(\.minutes) }.max() ?? 1440) + 59) / 60) * 60
            if !immersive {
                filterBar(allLines: allLines)
                HStack {
                    Text("只显示 G/D/C/S 车次轨迹")
                        .font(.caption2).foregroundColor(.secondary)
                    Spacer()
                    downloadMenu(allLines: allLines, seq: seq, backboneSet: backboneSet,
                                 stationY: stationY, topPad: 96, bottomPad: 30,
                                 minMinute: minMinute, maxMinute: maxMinute)
                    Button { showImmersive = true } label: {
                        Label("沉浸展示", systemImage: "arrow.up.left.and.arrow.down.right")
                            .font(.caption).bold()
                    }
                    .ttGlassButton()
                }
            }
            GeometryReader { geo in
                let span = CGFloat(maxMinute - minMinute)
                let available = max(0, geo.size.width - 80)
                // 横向比例放大降斜率：约 1.6pt/分钟（一小时约 96pt，
                // 原 1.35 太挤太陡）；双指缩放乘 zoom 可再放大
                let base: CGFloat = backboneStations == nil ? min(1.7, max(1.25, available / max(span, 1))) : min(2.1, max(1.6, available / max(span, 1)))
                let pxPerMinute = base * zoom * pinch
                let chartWidth = max(560, span * pxPerMinute)
                let x: (Int) -> CGFloat = { CGFloat($0 - minMinute) * pxPerMinute }
                let y: (String) -> CGFloat = { topPad + (stationY[$0] ?? 0) }
                let seqSet = Set(seq)
                // 只画骨架/入选站名线上的点，区段外与未入选支线站的点不进图
                let drawLines: [Line] = allLines.filter { passesFilter($0, in: allLines) }.compactMap { line in
                    var l = line
                    l.points = line.points.filter { seqSet.contains($0.station) }
                    return l.points.count >= 2 ? l : nil
                }
                // 车次号标注：当前车次必标，其余按最长区间段优先稀疏抽样并避碰，
                // 放不下就不标（修车次号堆叠）
                let priorityCodes = Set(drawLines.filter { isSearchMatch($0) }.map(\.code))
                let codeLabels = Self.codeLabels(drawLines, x: x, y: y,
                                                 priority: priorityCodes,
                                                 longest: { self.longestSegment($0, x: x, y: y) })
                // 初始定位到当前车次时段（无当前车次则定位最早一趟）
                let focusMinute = (drawLines.first(where: { $0.isCurrent }) ?? drawLines.first)?
                    .points.first?.minutes ?? minMinute
                chartRow(seq: seq, backboneSet: backboneSet, drawLines: drawLines,
                             codeLabels: codeLabels, chartWidth: chartWidth,
                             chartHeight: chartHeight, topPad: topPad,
                             bottomPad: bottomPad, minMinute: minMinute,
                             maxMinute: maxMinute, x: x, y: y,
                             focusMinute: focusMinute, scrollable: true)
            }
            .frame(height: chartHeight)
            .overlay(alignment: .topTrailing) {
                if immersive {
                    downloadMenu(allLines: allLines, seq: seq, backboneSet: backboneSet,
                                 stationY: stationY, topPad: 96, bottomPad: 30,
                                 minMinute: minMinute, maxMinute: maxMinute)
                        .padding(.top, 54).padding(.trailing, 120)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { if !immersive { showImmersive = true } }
            if !immersive {
            HStack(spacing: 12) {
                Text("列车运行图：横轴时间（整点标时刻、半点小刻度），纵轴只列骨架区段站与主要中间站，间距按区间运行时分比例；当前/高亮车次到发时刻沿线错开标注并避碰抽稀。双指可缩放，横向滑动看全天。")
                    .font(.caption2).foregroundColor(.secondary)
                Spacer()
                Button { zoom = max(0.5, zoom / 1.4) } label: {
                    Image(systemName: "minus.magnifyingglass")
                }
                .ttGlassCircleButton()
                Button { zoom = min(4, zoom * 1.4) } label: {
                    Image(systemName: "plus.magnifyingglass")
                }
                .ttGlassCircleButton()
            }
            let missing = nodes.filter { timetables[$0.code] == nil }.map(\.code)
            if !missing.isEmpty {
                Text("没拿到时刻、未画进运行图：\(missing.joined(separator: "、"))（链图里仍收录）")
                    .font(.caption2).foregroundColor(.secondary)
            }
            }
        }
    }



    // 运行图画布（屏幕与导出共用，导出时 scrollable=false 渲染全图）
    @ViewBuilder
    private func chartRow(seq: [String], backboneSet: Set<String>, drawLines: [Line],
                           codeLabels: [String: (mid: CGPoint, angle: Double, row: Int)],
                           chartWidth: CGFloat, chartHeight: CGFloat,
                           topPad: CGFloat, bottomPad: CGFloat,
                           minMinute: Int, maxMinute: Int,
                           x: @escaping (Int) -> CGFloat,
                           y: @escaping (String) -> CGFloat,
                           focusMinute: Int, scrollable: Bool) -> some View {
        HStack(alignment: .top, spacing: 6) {
                    ZStack(alignment: .topTrailing) {
                        Color.clear.frame(width: 68, height: chartHeight)
                        ForEach(seq, id: \.self) { station in
                            Text(station)
                                .font(backboneSet.contains(station) ? .caption2.bold() : .caption2)
                                .lineLimit(1)
                                .position(x: 34, y: y(station))
                        }
                    }
                    .frame(width: 68, height: chartHeight)
            if scrollable {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: true) {
                        chartCanvas(seq: seq, backboneSet: backboneSet, drawLines: drawLines,
                             codeLabels: codeLabels, chartWidth: chartWidth,
                             chartHeight: chartHeight, topPad: topPad,
                             bottomPad: bottomPad, minMinute: minMinute,
                             maxMinute: maxMinute, x: x, y: y,
                             focusMinute: focusMinute)
                            .onAppear {
                                DispatchQueue.main.async {
                                    proxy.scrollTo("diagramFocus", anchor: .leading)
                                }
                            }
                            .gesture(MagnificationGesture()
                                .updating($pinch) { value, state, _ in state = value }
                                .onEnded { value in
                                    zoom = min(4, max(0.5, zoom * value))
                                })
                    }
                }
            } else {
                chartCanvas(seq: seq, backboneSet: backboneSet, drawLines: drawLines,
                             codeLabels: codeLabels, chartWidth: chartWidth,
                             chartHeight: chartHeight, topPad: topPad,
                             bottomPad: bottomPad, minMinute: minMinute,
                             maxMinute: maxMinute, x: x, y: y,
                             focusMinute: focusMinute)
            }
        }
    }

    @ViewBuilder
    private func chartCanvas(seq: [String], backboneSet: Set<String>, drawLines: [Line],
                           codeLabels: [String: (mid: CGPoint, angle: Double, row: Int)],
                           chartWidth: CGFloat, chartHeight: CGFloat,
                           topPad: CGFloat, bottomPad: CGFloat,
                           minMinute: Int, maxMinute: Int,
                           x: @escaping (Int) -> CGFloat,
                           y: @escaping (String) -> CGFloat,
                           focusMinute: Int) -> some View {
                        ZStack(alignment: .topLeading) {
                            Color.clear.frame(width: 1, height: 1)
                                .position(x: max(0, x(focusMinute) - 30), y: 1)
                                .id("diagramFocus")
                            // 时间等分垂直线：10 分钟细线、半点中线、整点粗线
                            ForEach(Array(stride(from: minMinute, through: maxMinute, by: 10)),
                                    id: \.self) { t in
                                let isHour = t % 60 == 0
                                let isHalf = t % 30 == 0
                                Path { path in
                                    path.move(to: CGPoint(x: x(t), y: topPad - 6))
                                    path.addLine(to: CGPoint(x: x(t), y: chartHeight - bottomPad + 6))
                                }
                                .stroke(Color.gray.opacity(isHour ? 0.45 : (isHalf ? 0.22 : 0.10)),
                                        style: StrokeStyle(lineWidth: isHour ? 1.2 : 0.6,
                                                           dash: isHour ? [] : [1, 4]))
                                if isHour {
                                    Text("\((t / 60) % 24):00")
                                        .font(.caption2).bold().foregroundColor(.secondary)
                                        .position(x: x(t), y: topPad - 68)
                                    Text("\((t / 60) % 24):00")
                                        .font(.caption2).bold().foregroundColor(.secondary)
                                        .position(x: x(t), y: chartHeight - 12)
                                }
                            }
                            // 站名线（水平不等分线）：骨架站粗线、插入站细线（学用户图形状，颜色不变）
                            ForEach(seq, id: \.self) { station in
                                Path { path in
                                    path.move(to: CGPoint(x: 0, y: y(station)))
                                    path.addLine(to: CGPoint(x: chartWidth, y: y(station)))
                                }
                                .stroke(Color.gray.opacity(0.30),
                                        lineWidth: backboneSet.contains(station) ? 2.4 : 0.7)
                            }
                            // 列车运行线（斜线 + 停站水平段）
                            ForEach(Array(drawLines.enumerated()), id: \.offset) { _, line in
                                Path { path in
                                    for (i, point) in line.points.enumerated() {
                                        let p = CGPoint(x: x(point.minutes), y: y(point.station))
                                        if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
                                    }
                                }
                                .stroke(strokeColor(line),
                                        lineWidth: (line.isCurrent || isSearchMatch(line)) ? 2.4 : 1.0)
                                // 停站圆点：到/发点落在站名线上（学用户图形状，颜色随轨迹不变）
                                ForEach(Array(line.points.enumerated()), id: \.offset) { _, point in
                                    Circle()
                                        .fill(strokeColor(line))
                                        .frame(width: (line.isCurrent || isSearchMatch(line)) ? 5 : 3.6,
                                               height: (line.isCurrent || isSearchMatch(line)) ? 5 : 3.6)
                                        .position(x: x(point.minutes), y: y(point.station))
                                }
                                // 停站分钟小字：同站到→发水平段上方标停站分钟数
                                ForEach(Array(dwellLabels(line, x: x, y: y).enumerated()),
                                        id: \.offset) { _, item in
                                    Text(item.label)
                                        .font(.system(size: 7))
                                        .foregroundColor(labelColor(line))
                                        .opacity(searchQuery.isEmpty || isSearchMatch(line) ? 0.9 : 0.2)
                                        .position(item.pos)
                                }
                                // 车次号：当前车次必标，其余稀疏抽样避碰（见 codeLabels）
                                if let seg = codeLabels[line.code] {
                                    // 车次号竖排斜挂顶部：沿轨迹在顶部站的斜率方向
                                    // 向图外延伸，文字自下而上读，无胶囊底（参考图式样）
                                    let labelLen = CGFloat(line.code.count) * 6 + 8
                                    let rad = seg.angle * Double.pi / 180
                                    Text(line.code)
                                        .font(.system(size: 8)).bold()
                                        .foregroundColor(labelColor(line))
                                        .opacity(searchQuery.isEmpty || isSearchMatch(line) ? 1 : 0.25)
                                        .fixedSize()
                                        .rotationEffect(.degrees(seg.angle))
                                        .position(x: seg.mid.x + CGFloat(cos(rad)) * (labelLen / 2 + 4),
                                                  y: seg.mid.y + CGFloat(sin(rad)) * (labelLen / 2 + 4))
                                }
                                // 到发时刻标注加回并排版避碰：当前车次（及搜索高亮车次）
                                // 沿线上下错开、到发分置点两侧，相邻标签相交时抽稀跳过，
                                // 首末站时刻必标；其余车次不标，时间轴只标整点（(22) 规则）。
                                if (line.isCurrent && (searchQuery.isEmpty || isSearchMatch(line)))
                                    || isSearchMatch(line) {
                                    ForEach(Array(timeLabels(line, x: x, y: y).enumerated()),
                                            id: \.offset) { _, item in
                                        Text(item.label)
                                            .font(.system(size: 8))
                                            .foregroundColor(line.isCurrent ? .blue : labelColor(line))
                                            .position(item.pos)
                                    }
                                }
                            }
                        }
                        .frame(width: chartWidth, height: chartHeight, alignment: .topLeading)
    }


    // MARK: - 运行图下载（图片存相册 / PDF 分享存文件，渲染全图非当前视口）
    @ViewBuilder
    private func downloadMenu(allLines: [Line], seq: [String], backboneSet: Set<String>,
                              stationY: [String: CGFloat], topPad: CGFloat,
                              bottomPad: CGFloat, minMinute: Int, maxMinute: Int) -> some View {
        Menu {
            Button {
                exportDiagram(asPDF: false, allLines: allLines, seq: seq,
                              backboneSet: backboneSet, stationY: stationY,
                              topPad: topPad, bottomPad: bottomPad,
                              minMinute: minMinute, maxMinute: maxMinute)
            } label: { Label("保存为图片", systemImage: "photo") }
            Button {
                exportDiagram(asPDF: true, allLines: allLines, seq: seq,
                              backboneSet: backboneSet, stationY: stationY,
                              topPad: topPad, bottomPad: bottomPad,
                              minMinute: minMinute, maxMinute: maxMinute)
            } label: { Label("保存为 PDF", systemImage: "doc.richtext") }
        } label: {
            Label("下载", systemImage: "arrow.down.circle")
                .font(.caption).bold()
                .padding(.horizontal, 12).padding(.vertical, 7)
                .ttGlassCapsule()
        }
    }

    @MainActor
    private func exportDiagram(asPDF: Bool, allLines: [Line], seq: [String],
                               backboneSet: Set<String>, stationY: [String: CGFloat],
                               topPad: CGFloat, bottomPad: CGFloat,
                               minMinute: Int, maxMinute: Int) {
        let span = CGFloat(max(maxMinute - minMinute, 60))
        let pxPerMinute = min(1.6, 3400 / span)
        let chartWidth = max(560, span * pxPerMinute)
        let cursor = stationY.values.max() ?? 0
        let chartHeight = topPad + cursor + bottomPad
        let x: (Int) -> CGFloat = { CGFloat($0 - minMinute) * pxPerMinute }
        let y: (String) -> CGFloat = { topPad + (stationY[$0] ?? 0) }
        let seqSet = Set(seq)
        let drawLines: [Line] = allLines.filter { passesFilter($0, in: allLines) }.compactMap { line in
            var l = line
            l.points = line.points.filter { seqSet.contains($0.station) }
            return l.points.count >= 2 ? l : nil
        }
        let priorityCodes = Set(drawLines.filter { isSearchMatch($0) }.map(\.code))
        let labels = Self.codeLabels(drawLines, x: x, y: y, priority: priorityCodes,
                                     longest: { self.longestSegment($0, x: x, y: y) })
        let focus = drawLines.first?.points.first?.minutes ?? minMinute
        let title = "\(seq.first ?? "") — \(seq.last ?? "") 列车运行图"
            + (highlight.isEmpty ? "" : "（\(highlight)）")
        let content = VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            chartRow(seq: seq, backboneSet: backboneSet, drawLines: drawLines,
                     codeLabels: labels, chartWidth: chartWidth,
                     chartHeight: chartHeight, topPad: topPad,
                     bottomPad: bottomPad, minMinute: minMinute,
                     maxMinute: maxMinute, x: x, y: y,
                     focusMinute: focus, scrollable: false)
            Text("途行 TrackGo 导出 · 横轴时间、纵轴车站，间距按区间运行时分比例；时刻为离线图定时刻。")
                .font(.caption2).foregroundColor(.secondary)
        }
        .padding(16)
        .background(Color.white)
        .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        if asPDF {
            let name = "运行图-\(highlight.isEmpty ? (seq.first ?? "diagram") : highlight).pdf"
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
            var ok = false
            renderer.render { size, context in
                var box = CGRect(origin: .zero, size: size)
                guard let pdf = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
                pdf.beginPDFPage(nil)
                context(pdf)
                pdf.endPDFPage()
                pdf.closePDF()
                ok = true
            }
            if ok { exportFile = DiagramExportFile(url: url) }
            else { exportMessage = "PDF 生成失败，请重试。" }
        } else {
            guard let image = renderer.uiImage else {
                exportMessage = "图片生成失败，请重试。"
                return
            }
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                DispatchQueue.main.async {
                    guard status == .authorized || status == .limited else {
                        exportMessage = "没有相册写入权限，可在系统设置里允许途行添加照片后再试。"
                        return
                    }
                    PHPhotoLibrary.shared().performChanges {
                        PHAssetChangeRequest.creationRequestForAsset(from: image)
                    } completionHandler: { success, _ in
                        DispatchQueue.main.async {
                            exportMessage = success ? "运行图图片已保存到相册。"
                                : "保存到相册失败，请重试。"
                        }
                    }
                }
            }
        }
    }

    private func strokeColor(_ line: Line) -> Color {
        if !searchQuery.isEmpty {
            if isSearchMatch(line) {
                let pre = prefix(of: line.code)
                return pre == "C" ? .gray : TrainTypeColor.color(forPrefix: pre)
            }
            return Color.primary.opacity(0.07)
        }
        if line.isCurrent { return .blue }
        if !selectedTypes.isEmpty {
            let pre = prefix(of: line.code)
            return (pre == "C" ? Color.gray : TrainTypeColor.color(forPrefix: pre))
                .opacity(0.85)
        }
        return Color.primary.opacity(0.55)
    }
    private func labelColor(_ line: Line) -> Color {
        if isSearchMatch(line) {
            let pre = prefix(of: line.code)
            return pre == "C" ? .gray : TrainTypeColor.color(forPrefix: pre)
        }
        return line.isCurrent ? .blue : .primary
    }

    /// 停站分钟：同站到达→出发水平段，段宽够才标小字，避免挤堆
    private func dwellLabels(_ line: Line,
                             x: (Int) -> CGFloat,
                             y: (String) -> CGFloat) -> [(label: String, pos: CGPoint)] {
        var out: [(label: String, pos: CGPoint)] = []
        for i in 0..<(line.points.count - 1) {
            let a = line.points[i], b = line.points[i + 1]
            guard a.station == b.station, !a.isDepart, b.isDepart else { continue }
            let dwell = b.minutes - a.minutes
            guard dwell > 0, dwell < 180 else { continue }
            let x0 = x(a.minutes), x1 = x(b.minutes)
            guard x1 - x0 >= 3 else { continue }
            out.append(("\(dwell)", CGPoint(x: (x0 + x1) / 2, y: y(a.station) - 6)))
        }
        return out
    }

    /// 当前/高亮车次到发时刻标签排版：到点标左上、发点标右下错开两行，
    /// 与已放标签矩形相交的抽稀跳过（首末必标），避免堆叠重叠。
    private func timeLabels(_ line: Line,
                            x: (Int) -> CGFloat,
                            y: (String) -> CGFloat) -> [(label: String, pos: CGPoint)] {
        var placed: [CGRect] = []
        var out: [(label: String, pos: CGPoint)] = []
        for (i, point) in line.points.enumerated() {
            let isFirst = i == 0
            let isLast = i == line.points.count - 1
            // 到达标点左上方，出发标点右下方，天然错开；同站到发不再同行挤压
            let dx: CGFloat = point.isDepart ? 20 : -20
            let dy: CGFloat = point.isDepart ? 11 : -11
            let pos = CGPoint(x: x(point.minutes) + dx, y: y(point.station) + dy)
            let rect = CGRect(x: pos.x - 19, y: pos.y - 7, width: 38, height: 14)
            if !isFirst && !isLast && placed.contains(where: { $0.intersects(rect) }) {
                continue
            }
            placed.append(rect)
            out.append((point.label, pos))
        }
        return out
    }

    private static func stationPositions(seq: [String], gaps: [CGFloat], scale: CGFloat)
        -> ([String: CGFloat], CGFloat) {
        var stationY: [String: CGFloat] = [:]
        var cursor: CGFloat = 0
        for (i, station) in seq.enumerated() {
            stationY[station] = cursor
            if i < gaps.count { cursor += max(30, gaps[i] * scale) }
        }
        return (stationY, cursor)
    }

    /// 车次号标注位置：当前车次优先，其余按最长区间段长度降序贪心放置，
    /// 与已放标签矩形相交的跳过，总数封顶。
    private static func codeLabels(_ drawLines: [Line],
                                   x: (Int) -> CGFloat,
                                   y: (String) -> CGFloat,
                                   priority: Set<String> = [],
                                   longest: (Line) -> (mid: CGPoint, angle: Double)?)
        -> [String: (mid: CGPoint, angle: Double, row: Int)] {
        var candidates: [(line: Line, seg: (mid: CGPoint, angle: Double), len: CGFloat)] = []
        for line in drawLines {
            guard longest(line) != nil else { continue }
            // 顶部锚点：轨迹最靠上一点（下行始发/上行终到），
            // 标签沿轨迹斜率向图外斜挂，角度钳在竖排可读范围
            let pts = line.points.map { CGPoint(x: x($0.minutes), y: y($0.station)) }
            guard let topIdx = pts.indices.min(by: { pts[$0].y < pts[$1].y }) else { continue }
            let anchor = pts[topIdx]
            let neighbor = topIdx == 0 ? pts[min(1, pts.count - 1)]
                                       : pts[max(0, topIdx - 1)]
            // 统一向右倾斜 45° 挂：标签向右上方延伸，文字向右倾斜
            let angle = -45.0
            let seg = (mid: anchor, angle: angle)
            // 区间段像素长度近似：取相邻点最大距离
            var len: CGFloat = 0
            for i in 0..<(line.points.count - 1) {
                let a = CGPoint(x: x(line.points[i].minutes), y: y(line.points[i].station))
                let b = CGPoint(x: x(line.points[i + 1].minutes), y: y(line.points[i + 1].station))
                len = max(len, hypot(b.x - a.x, b.y - a.y))
            }
            candidates.append((line, seg, len))
        }
        candidates.sort {
            let aPri = $0.line.isCurrent || priority.contains($0.line.code)
            let bPri = $1.line.isCurrent || priority.contains($1.line.code)
            if aPri != bPri { return aPri }
            return $0.len > $1.len
        }
        var placed: [CGRect] = []
        var out: [String: (mid: CGPoint, angle: Double, row: Int)] = [:]
        for cand in candidates {
            if out.count >= 60 && !cand.line.isCurrent && !priority.contains(cand.line.code) { break }
            // 竖排标签窄而高：按锚点横坐标避碰（宽 13），密集处抽稀
            let rect = CGRect(x: cand.seg.mid.x - 6.5, y: 0, width: 13, height: 52)
            if placed.contains(where: { $0.intersects(rect) })
                && !cand.line.isCurrent && !priority.contains(cand.line.code) {
                continue
            }
            placed.append(rect)
            out[cand.line.code] = (mid: cand.seg.mid, angle: cand.seg.angle, row: 0)
        }
        return out
    }

    private func longestSegment(_ line: Line,
                                x: (Int) -> CGFloat,
                                y: (String) -> CGFloat) -> (mid: CGPoint, angle: Double)? {
        var best: (CGPoint, CGPoint, CGFloat)? = nil
        for i in 0..<(line.points.count - 1) {
            let a = CGPoint(x: x(line.points[i].minutes), y: y(line.points[i].station))
            let b = CGPoint(x: x(line.points[i + 1].minutes), y: y(line.points[i + 1].station))
            let len = hypot(b.x - a.x, b.y - a.y)
            if best == nil || len > best!.2 { best = (a, b, len) }
        }
        guard let (a, b, _) = best else { return nil }
        var angle = atan2(Double(b.y - a.y), Double(b.x - a.x)) * 180 / .pi
        if angle > 90 { angle -= 180 }
        if angle < -90 { angle += 180 }
        angle = min(60, max(-60, angle))
        return (CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 - 8), angle)
    }
}


// MARK: - 线路区段运行图页（每条线路/区段当日全部车次同图）

struct LineDiagramPage: View {
    var trainCode: String
    /// 高速线路搜索直达：线路名 + 骨架站（trainCode 可为空，无当前车次高亮）
    var lineTitle: String? = nil
    var lineBackbone: [String]? = nil
    var initialDate: Date = Date()
    @State private var date: Date
    init(trainCode: String, lineTitle: String? = nil, lineBackbone: [String]? = nil, initialDate: Date = Date()) {
        self.trainCode = trainCode
        self.lineTitle = lineTitle
        self.lineBackbone = lineBackbone
        self.initialDate = initialDate
        _date = State(initialValue: initialDate)
    }
    @State private var fromStation: String? = nil
    @State private var toStation: String? = nil

    private func uniqueCodes(_ nodes: [RoutingNode]) -> [String] {
        var seen = Set<String>()
        return nodes.map(\.code).filter { seen.insert($0).inserted }
    }

    private var fullBackbone: [String] {
        if let lineBackbone { return lineBackbone }
        return (OfflineData.shared.train(code: trainCode, on: date) ?? OfflineData.shared.train(code: trainCode))?.stops.map {
            OfflineData.shared.stationName($0.stationIdx)
        } ?? []
    }

    var body: some View {
        let result = OfflineData.shared.corridorDiagram(
            backboneStations: fullBackbone, date: date,
            fromStation: fromStation, toStation: toStation)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(lineTitle.map { "\($0)运行图" } ?? "\(result.backbone.first ?? "") — \(result.backbone.last ?? "") 区段运行图")
                        .font(.headline)
                    Text(lineTitle != nil ? "骨架站为该线路主要车站，区段由离线停站走廊推导（非官方线路划分）；当日停靠骨架站至少 2 站的全部车次同图。" : "区段由 \(trainCode) 停站序列推导（非官方线路划分）；当日停靠本区段至少 2 站的全部车次同图，上下行斜线方向相反，当前车次蓝色高亮。")
                        .font(.caption2).foregroundColor(.secondary)
                    DatePicker("日期", selection: $date, in: OfflineData.shared.packDateRange,
                               displayedComponents: .date)
                        .datePickerStyle(.compact)
                    if fullBackbone.count > 2 {
                        HStack(spacing: 10) {
                            Picker("区段起点", selection: Binding(
                                get: { fromStation ?? fullBackbone.first ?? "" },
                                set: { fromStation = $0 })) {
                                ForEach(fullBackbone, id: \.self) { Text($0).tag($0) }
                            }
                            .pickerStyle(.menu)
                            Text("—").foregroundColor(.secondary)
                            Picker("区段终点", selection: Binding(
                                get: { toStation ?? fullBackbone.last ?? "" },
                                set: { toStation = $0 })) {
                                ForEach(fullBackbone, id: \.self) { Text($0).tag($0) }
                            }
                            .pickerStyle(.menu)
                            Spacer()
                            Button("全区段") { fromStation = nil; toStation = nil }
                                .font(.caption)
                                .ttGlassButton()
                        }
                    }
                    Text("当日同图 \(result.nodes.count) 趟\(result.total > result.nodes.count ? "（共 \(result.total) 趟，图内按出发顺序显示前 \(result.nodes.count) 趟）" : "")；只有始发终到记录的车次只画已有停站，中间站不补造。")
                        .font(.caption2).foregroundColor(.secondary)
                }
                .padding()
                .ttSolidCard()

                if result.nodes.isEmpty {
                    Text("所选日期该区段没有可画的车次（离线开行日历），换个日期或区段试试。")
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .ttSolidCard()
                } else {
                    TimeSpaceDiagramView(nodes: result.nodes,
                                         timetables: result.timetables,
                                         highlight: trainCode,
                                         backboneStations: result.backbone)
                        .padding(10)
                        .ttSolidCard()
                    VStack(alignment: .leading, spacing: 8) {
                        Text("同图车次交路").font(.subheadline).bold()
                        Text("点车次号查该趟交路（联网运用记录）；调图后日期只认调图后记录。")
                            .font(.caption2).foregroundColor(.secondary)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(uniqueCodes(result.nodes), id: \.self) { code in
                                    RoutingLinkChip(code: code, date: date, label: code,
                                                    postAdjustmentOnly: OfflineData.shared.isPostAdjustment(date))
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .ttSolidCard()
                }
            }
            .padding()
            .ttReadableWidth(1180)
        }
        .ttPageBackground()
        .navigationTitle("线路运行图")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 交路入口（全 App 车次出现面共用）

/// 小玻璃「交路」入口：点进才联网查运用记录，不预取、不轮询。
/// 日期 >= 调图日时自动按调图后口径（只认调图后记录），调用方也可显式指定。
struct RoutingLinkChip: View {
    var code: String
    var date: Date = Date()
    var label: String = "交路"
    var postAdjustmentOnly: Bool = false

    private var normalizedCode: String {
        code.uppercased().replacingOccurrences(of: "／", with: "/").filter { !$0.isWhitespace }
    }
    private var effectivePost: Bool {
        postAdjustmentOnly || OfflineData.shared.isPostAdjustment(date)
    }

    var body: some View {
        NavigationLink {
            RoutingPageView(trainCode: normalizedCode,
                            title: effectivePost ? "调图后交路 \(normalizedCode)" : "交路 \(normalizedCode)",
                            date: date, postAdjustmentOnly: effectivePost)
        } label: {
            Label(label, systemImage: "arrow.triangle.branch")
                .font(.caption).bold()
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        .ttGlassButtonCompact()
        .fixedSize(horizontal: true, vertical: false)
        .layoutPriority(1)
        .accessibilityLabel("查看\(normalizedCode)交路")
    }
}

// MARK: - 交路区

/// 某车次的交路区：运用记录（联网）+ 原生时空交路图 + 顺序链图
struct RoutingSectionView: View {
    var trainCode: String
    var title: String = "交路与运用"
    var date: Date = Date()
    /// 调图后交路只认调图日及以后的运用记录，旧记录不冒充新交路。
    var postAdjustmentOnly: Bool = false
    @State private var sightings: [Sighting] = []
    @State private var chain: [RoutingNode] = []
    @State private var chainDay: String? = nil
    @State private var timetables: [String: [TrainStop]] = [:]
    @State private var loading = true
    @State private var errorText: String? = nil
    @State private var cachedAt: Date? = nil

    private var adjustmentDay: String { OfflineCache.dayText(OfflineData.shared.adjustmentDate) }
    /// 所选日期已到调图日时，即使入口没显式传参，也只认调图后记录；
    /// 调图前旧记录只能明示为旧记录，不得冒充调图后交路。
    private var effectivePostAdjustmentOnly: Bool {
        postAdjustmentOnly || OfflineData.shared.isPostAdjustment(date)
    }
    private var normalizedCode: String {
        trainCode.uppercased().replacingOccurrences(of: "／", with: "/").filter { !$0.isWhitespace }
    }
    private var displayTitle: String {
        effectivePostAdjustmentOnly && title == "交路与运用" ? "调图后交路与运用" : title
    }
    private var visibleSightings: [Sighting] {
        effectivePostAdjustmentOnly ? sightings.filter { String($0.date.prefix(10)) >= adjustmentDay } : sightings
    }
    private var visibleChain: [RoutingNode] {
        if effectivePostAdjustmentOnly {
            guard let chainDay, chainDay >= adjustmentDay else { return [] }
        }
        return chain
    }
    private var latestIsStale: Bool {
        guard let latest = visibleSightings.first else { return false }
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
        guard let recordDay = fmt.date(from: String(latest.date.prefix(10))) else { return false }
        let reference = max(date, Date())
        return reference.timeIntervalSince(recordDay) > 90 * 86400
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(displayTitle).font(.headline)
                Spacer()
                NavigationLink {
                    LineDiagramPage(trainCode: trainCode, initialDate: date)
                } label: {
                    Label("线路运行图", systemImage: "chart.xyaxis.line")
                        .font(.caption).bold()
                }
                .ttGlassButton()
            }
            if let cachedAt = cachedAt {
                Text("离线缓存 · \(OfflineCache.updatedText(cachedAt)) · 交路仅供参考")
                    .font(.caption).bold().foregroundColor(.orange)
            }
            if loading {
                HStack { ProgressView(); Text("正在查询交路…").foregroundColor(.secondary) }
            } else if let errorText = errorText {
                Text(errorText).font(.subheadline).foregroundColor(.secondary)
            } else {
                if let latest = visibleSightings.first {
                    // 交路查到车组后显示对应车型图标：有专属车头图用抠图，否则系列线条图标
                    let iconModel = TrainModelData.iconModelName(forEmu: latest.emuNo)
                    let model = TrainModelData.all.first { $0.name == iconModel }
                    HStack(spacing: 12) {
                        TrainModelIconView(modelName: iconModel, size: 64)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("车型：\(iconModel)").bold()
                            Text("\(latestIsStale ? "最后记录车组" : "最近担当车组")：\(latest.emuDisplay)（\(latest.dateText)）")
                                .font(.subheadline).foregroundColor(.secondary)
                            if let rec = EmuAssignmentData.record(forEmu: latest.emuDisplay) {
                                if !rec.bureau.isEmpty {
                                    Text("配属路局：\(rec.bureau)\(rec.depot.isEmpty ? "" : " \(rec.depot)")")
                                        .font(.subheadline).foregroundColor(.secondary)
                                }
                                if let op = rec.operatorBureau, !op.isEmpty {
                                    Text("担当路局：\(op)")
                                        .font(.subheadline).foregroundColor(.secondary)
                                }
                            } else if let b = EmuAssignmentData.bureaus(forModel: iconModel) {
                                Text("该车型常见配属路局：\(b)")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            if let model = model {
                                NavigationLink {
                                    TrainModelDetailView(model: model,
                                                         emuNumber: latest.emuDisplay)
                                } label: {
                                    HStack(spacing: 2) {
                                        Text("车型详情")
                                        Image(systemName: "chevron.right")
                                            .font(.caption2)
                                    }
                                    .font(.caption).bold()
                                }
                            }
                        }
                        Spacer()
                    }
                    if latestIsStale {
                        Text("运用记录较旧（最后记录 \(latest.dateText)），不是近期担当；实际担当以开行日为准。")
                            .font(.caption).bold().foregroundColor(.orange)
                    }
                } else if effectivePostAdjustmentOnly, let old = sightings.first {
                    Text("调图后暂无运用记录。最后一条是调图前旧记录（\(old.dateText) · \(old.emuDisplay)），仅作旧记录参考，不作调图后交路；实际担当以开行日为准。")
                        .font(.subheadline).foregroundColor(.orange)
                } else if effectivePostAdjustmentOnly {
                    Text("调图后暂无运用记录（新车次可能尚未开行或记录未更新），不编造车组与链路；实际担当以开行日为准。")
                        .font(.subheadline).foregroundColor(.orange)
                } else {
                    Text("暂未收录该车次的运用记录")
                        .font(.subheadline).foregroundColor(.secondary)
                }

                if visibleChain.isEmpty {
                    if !visibleSightings.isEmpty {
                        Text("运用记录里没找到包含 \(trainCode) 的完整一天担当顺序，不硬凑链图。")
                            .font(.caption).foregroundColor(.secondary)
                    }
                } else {
                    Divider()
                    HStack(alignment: .firstTextBaseline) {
                        Text("交路图").font(.subheadline).bold()
                        Spacer()
                        Text("共 \(visibleChain.count) 趟").font(.caption).foregroundColor(.secondary)
                    }
                    Text("数据：运用记录（联网）+ 离线时刻表；图为本机原生绘制，横轴时间、纵轴车站。")
                        .font(.caption2).foregroundColor(.secondary)
                    TimeSpaceDiagramView(nodes: visibleChain, timetables: timetables,
                                         highlight: normalizedCode)
                        .padding(10)
                        .ttInnerCard(cornerRadius: 12)

                    Divider()
                    Text("同一交路全部车次\(chainDay.map { "（\($0)）" } ?? "")")
                        .font(.subheadline).bold()
                    RoutingDiagramView(nodes: visibleChain, highlight: normalizedCode, date: chainDay.map { RoutingChain.date(fromRecordText: $0) } ?? date, postAdjustmentOnly: effectivePostAdjustmentOnly)
                        .padding(12)
                        .ttInnerCard(cornerRadius: 12)
                    Text("顺序来自运用记录，原生绘制；完整交路以上方交路图为准。")
                        .font(.caption2).foregroundColor(.secondary)
                }

                if visibleSightings.count > 1 {
                    Divider()
                    Text(latestIsStale ? "历史担当记录" : "近期担当记录").font(.subheadline).bold()
                    ForEach(Array(visibleSightings.prefix(10))) { s in
                        HStack {
                            Text(s.dateText).font(.caption).foregroundColor(.secondary)
                            Spacer()
                            Text(s.emuDisplay).font(.subheadline)
                        }
                    }
                }
            }
        }
        .padding()
        .ttSolidCard()
        .task(id: "\(normalizedCode)|\(OfflineCache.dayText(date))|\(effectivePostAdjustmentOnly)") { await load() }
    }

    private func load() async {
        loading = true
        errorText = nil
        cachedAt = nil
        let cacheKey = "train-\(normalizedCode)-\(effectivePostAdjustmentOnly ? "post" : "pre")"
        do {
            sightings = try await RailService.shared.sightings(train: normalizedCode)
            chain = []
            chainDay = nil
            timetables = [:]
            let usable = effectivePostAdjustmentOnly
                ? sightings.filter { String($0.date.prefix(10)) >= adjustmentDay }
                : sightings
            if let latest = usable.first,
               let emuSightings = try? await RailService.shared.sightings(emu: latest.emuNo),
               let picked = RoutingChain.pickDay(
                   effectivePostAdjustmentOnly ? emuSightings.filter { String($0.date.prefix(10)) >= adjustmentDay } : emuSightings,
                   target: normalizedCode) {
                chain = picked.nodes
                chainDay = picked.day
                let fmt = DateFormatter()
                fmt.dateFormat = "yyyy-MM-dd"
                fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
                let chainDate = fmt.date(from: picked.day) ?? date
                timetables = await RoutingChain.fetchTimetables(nodes: chain, on: chainDate)
            }
            OfflineCache.saveRouting(key: cacheKey, sightings: sightings, chain: chain,
                                     timetables: timetables, chainDay: chainDay)
        } catch {
            if let cache = OfflineCache.loadRouting(key: cacheKey)
                ?? OfflineCache.loadRouting(key: "train-\(normalizedCode)") {
                sightings = cache.sightings
                chain = cache.chain
                chainDay = cache.chainDay
                timetables = cache.timetables
                cachedAt = cache.savedAt
            } else {
                errorText = "交路查询失败：\(error.localizedDescription)（还没有离线缓存，在线查过一次后断网也能看）"
            }
        }
        loading = false
    }
}

// MARK: - 交路查询页

struct RoutingPageView: View {
    var trainCode: String
    var title: String
    var date: Date = Date()
    var postAdjustmentOnly: Bool = false
    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                RoutingSectionView(trainCode: trainCode, title: title, date: date, postAdjustmentOnly: postAdjustmentOnly)
                Text("交路来自联网运用记录（最近担当车组与担当顺序），调图后实际担当以开行日为准。")
                    .font(.caption2).foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding()
            .ttReadableWidth(980)
        }
        .ttPageBackground()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct RoutingQueryView: View {
    @State private var input = ""
    @State private var queriedCode: String? = nil
    @State private var emuSightings: [Sighting] = []
    @State private var emuChain: [RoutingNode] = []
    @State private var emuChainDay: String? = nil
    @State private var emuTimetables: [String: [TrainStop]] = [:]
    @State private var emuError: String? = nil
    @State private var emuLoading = false
    @State private var emuCachedAt: Date? = nil
    @State private var favorites: [String] = OfflineCache.favorites()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("输入车次号查交路，或车组号查运用")
                            .font(.subheadline).foregroundColor(.secondary)
                        HStack {
                            TextField("如 G1 或 CRH2A2001", text: $input)
                                .padding(.horizontal, 12).padding(.vertical, 10)
                                .ttGlassCard(cornerRadius: 12)
                                .autocapitalization(.allCharacters)
                                .disableAutocorrection(true)
                                .submitLabel(.search)
                                .onSubmit { query() }
                            Button("查询") { query() }
                                .ttProminentButton()
                                .disabled(input.trimmingCharacters(in: .whitespaces).isEmpty)
                            Button {
                                let code = input.trimmingCharacters(in: .whitespaces).uppercased()
                                if !code.isEmpty {
                                    OfflineCache.toggleFavorite(code)
                                    favorites = OfflineCache.favorites()
                                }
                            } label: {
                                Image(systemName: OfflineCache.isFavorite(input.trimmingCharacters(in: .whitespaces))
                                      ? "star.fill" : "star")
                            }
                            .ttGlassCircleButton()
                        }
                        Text("车组号可精确查（如 CRH2A2001），也可只输车型模糊查系列（如 CRH2A）。")
                            .font(.caption2).foregroundColor(.secondary)
                        NavigationLink {
                            TrainModelListView()
                        } label: {
                            HStack(spacing: 12) {
                                appIconImage(size: 28)
                                Text("车型检索")
                                Spacer()
                                Text("\(TrainModelData.all.count) 型 · 离线")
                                    .font(.caption).foregroundColor(.secondary)
                                Image(systemName: "chevron.right")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        NavigationLink {
                            EmuAssignmentView()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "building.2")
                                    .frame(width: 28, height: 28)
                                    .foregroundColor(.primary)
                                Text("配属查询")
                                Spacer()
                                Text("车号 / 车型 / 配属")
                                    .font(.caption).foregroundColor(.secondary)
                                Image(systemName: "chevron.right")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if !favorites.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(favorites, id: \.self) { fav in
                                        Button {
                                            input = fav
                                            query()
                                        } label: {
                                            Chip(text: "★ " + fav)
                                        }
                                        .buttonStyle(.plain)
                                        .contextMenu {
                                            Button(role: .destructive) {
                                                OfflineCache.toggleFavorite(fav)
                                                favorites = OfflineCache.favorites()
                                            } label: { Label("取消收藏", systemImage: "star.slash") }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding()
                    .ttSolidCard()

                    if let code = queriedCode {
                        RoutingSectionView(trainCode: code)
                    }
                    if emuLoading && emuSightings.isEmpty {
                        HStack { ProgressView(); Text("正在查询车组运用…").foregroundColor(.secondary) }
                            .frame(height: 24)
                    } else if let emuError = emuError, emuSightings.isEmpty {
                        Text(emuError).foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                            .ttSolidCard()
                    } else if !emuSightings.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            if let emuCachedAt = emuCachedAt {
                                Text("离线缓存 · \(OfflineCache.updatedText(emuCachedAt)) · 运用仅供参考")
                                    .font(.caption).bold().foregroundColor(.orange)
                            }
                            if let first = emuSightings.first {
                                HStack(spacing: 10) {
                                    EmuIconView(model: first.modelName, width: 72)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(first.emuDisplay)").font(.title3).bold()
                                        Text("车型：\(first.modelName)")
                                            .font(.subheadline).foregroundColor(.secondary)
                                    }
                                }
                            }
                            let seriesEmus = Array(Set(emuSightings.map(\.emuDisplay))).sorted()
                            if seriesEmus.count > 1 {
                                Text("该系列共 \(seriesEmus.count) 组有记录：\(seriesEmus.prefix(12).joined(separator: "、"))\(seriesEmus.count > 12 ? " 等" : "")")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            if !emuChain.isEmpty {
                                Divider()
                                HStack(alignment: .firstTextBaseline) {
                                    Text("交路图").font(.subheadline).bold()
                                    Spacer()
                                    Text("共 \(emuChain.count) 趟").font(.caption).foregroundColor(.secondary)
                                }
                                Text("数据：运用记录（联网）+ 离线时刻表；图为本机原生绘制，横轴时间、纵轴车站。")
                                    .font(.caption2).foregroundColor(.secondary)
                                TimeSpaceDiagramView(nodes: emuChain,
                                                     timetables: emuTimetables,
                                                     highlight: "")
                                    .padding(10)
                                    .ttInnerCard(cornerRadius: 12)
                                Text("同一交路全部车次\(emuChainDay.map { "（\($0)）" } ?? "")")
                                    .font(.subheadline).bold()
                                RoutingDiagramView(nodes: emuChain, highlight: "", date: emuChainDay.map { RoutingChain.date(fromRecordText: $0) } ?? Date())
                                    .padding(12)
                                    .ttInnerCard(cornerRadius: 12)
                                Text("顺序来自运用记录，原生绘制；完整交路以上方交路图为准。")
                                    .font(.caption2).foregroundColor(.secondary)
                            }
                            Divider()
                            Text("近期担当车次").font(.subheadline).bold()
                            ForEach(Array(emuSightings.prefix(15))) { s in
                                HStack {
                                    Text(s.dateText).font(.caption).foregroundColor(.secondary)
                                    Spacer()
                                    Text(s.trainNo).font(.subheadline)
                                    RoutingLinkChip(code: s.trainNo,
                                                    date: RoutingChain.date(fromRecordText: s.date))
                                }
                            }
                        }
                        .padding()
                        .ttSolidCard()
                    }
                }
                .padding()
                .ttReadableWidth(1180)
            }
            .ttPageBackground()
            .navigationTitle("交路")
        }
    }

    private func query() {
        let raw = input.trimmingCharacters(in: .whitespaces).uppercased()
        if raw.isEmpty { return }
        emuSightings = []; emuChain = []; emuChainDay = nil; emuTimetables = [:]
        emuError = nil; queriedCode = nil; emuCachedAt = nil
        let isTrain = raw.range(of: "^[A-Z][0-9]{1,4}(/[0-9]{1,4})?$", options: .regularExpression) != nil
            || raw.range(of: "^[0-9]{3,5}(/[0-9]{1,5})?$", options: .regularExpression) != nil
        if isTrain {
            queriedCode = raw
        } else {
            emuLoading = true
            Task {
                let cacheKey = "emu-" + raw.replacingOccurrences(of: "-", with: "")
                    .replacingOccurrences(of: " ", with: "")
                do {
                    let result = try await RailService.shared.sightings(emu: raw)
                    emuSightings = result
                    if result.isEmpty {
                        emuError = "暂未收录该车组，检查车组号是否完整（如 CRH2A2001）"
                    } else if let picked = RoutingChain.pickDay(result, target: nil) {
                        emuChain = picked.nodes
                        emuChainDay = picked.day
                        emuTimetables = await RoutingChain.fetchTimetables(nodes: emuChain)
                    }
                    if !result.isEmpty {
                        OfflineCache.saveRouting(key: cacheKey, sightings: result,
                                                 chain: emuChain, timetables: emuTimetables,
                                                 chainDay: emuChainDay)
                    }
                } catch {
                    if let cache = OfflineCache.loadRouting(key: cacheKey) {
                        emuSightings = cache.sightings
                        emuChain = cache.chain
                        emuChainDay = cache.chainDay
                        emuTimetables = cache.timetables
                        emuCachedAt = cache.savedAt
                    } else {
                        emuError = "查询失败：\(error.localizedDescription)（还没有离线缓存，在线查过一次后断网也能看）"
                    }
                }
                emuLoading = false
            }
        }
    }
}



// 车型检索图标改 App 图标（用户 2026-12-19 定）：用包内 AppIcon1024 原图
@ViewBuilder func appIconImage(size: CGFloat) -> some View {
    if let img = UIImage(named: "AppIcon1024") {
        Image(uiImage: img).resizable().scaledToFit()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
    } else {
        Image(systemName: "tram.fill").frame(width: size, height: size)
    }
}

// MARK: - 设置页（按轻地铁设置页形态，途行已有功能）
//
// 大标题 + 白色圆角卡 + 彩色圆角图标行（标题 / 右侧值 / 箭头），
// 行只写入途行已经有的功能：通用（App 图标 / 车次图标 / 去评分 /
// 版本更新）、定位、隐私政策、功能介绍、车型检索、配属查询、
// 规划图、数据来源、版权说明、关于。不新增不存在的功能入口。

struct SettingsView: View {
    private var pack: OfflineData { OfflineData.shared }
    @State private var locationStatus = CLLocationManager().authorizationStatus
    @State private var locationManager = CLLocationManager()

    private var locationValue: String {
        switch locationStatus {
        case .authorizedWhenInUse, .authorizedAlways: return "已允许"
        case .denied, .restricted: return "未允许"
        default: return "未设置"
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("途行")
                        .font(.system(size: 34, weight: .bold))
                        .padding(.leading, 4)
                    card
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 36)
                .ttReadableWidth(860)
            }
            .background(Color(UIColor.systemGroupedBackground).ignoresSafeArea())
            .navigationBarHidden(true)
            .onAppear { locationStatus = CLLocationManager().authorizationStatus }
        }
    }

    private var card: some View {
        VStack(spacing: 0) {
            navRow(icon: "gearshape.fill", color: Color(red: 0.55, green: 0.58, blue: 0.62),
                   title: "通用") { SettingsGeneralView() }
            divider
            actionRow(icon: "location.fill", color: .blue,
                      title: "定位", value: locationValue) { openLocation() }
            divider
            navRow(icon: "lock.fill", color: .blue,
                   title: "隐私政策") { AboutPrivacyView() }
            divider
            navRow(icon: "wand.and.stars", color: .green,
                   title: "功能介绍", value: "1.0.0") { AboutFeatureView(pack: pack) }
            divider
            appIconNavRow(title: "车型检索", value: "\(TrainModelData.all.count) 型") { TrainModelListView() }
            divider
            navRow(icon: "building.2.fill", color: .purple,
                   title: "配属查询", value: "常用") { EmuAssignmentView() }
            divider
            navRow(icon: "doc.text.fill", color: Color(red: 0.96, green: 0.68, blue: 0.10),
                   title: "数据来源") { AboutDataSourcesView(pack: pack) }
            divider
            navRow(icon: "c.circle.fill", color: Color(red: 0.55, green: 0.58, blue: 0.62),
                   title: "版权说明") { AboutCopyrightView() }
            divider
            navRow(icon: "books.vertical.fill", color: Color(red: 0.55, green: 0.58, blue: 0.62),
                   title: "关于", value: "1.0.0 (66)") { AboutView() }
        }
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var divider: some View {
        Divider().padding(.leading, 68)
    }

    private func appIconNavRow<Destination: View>(title: String, value: String?,
                                                  @ViewBuilder destination: @escaping () -> Destination) -> some View {
        NavigationLink { destination() } label: {
            HStack(spacing: 16) {
                appIconImage(size: 36)
                Text(title).font(.body).foregroundColor(.primary).lineLimit(1)
                Spacer()
                if let value = value { Text(value).foregroundColor(.secondary) }
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(Color(UIColor.tertiaryLabel))
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func rowLabel(icon: String, color: Color, title: String, value: String?) -> some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 36, height: 36)
                .background(color)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            Text(title)
                .font(.body)
                .foregroundColor(.primary)
                .lineLimit(1)
            Spacer()
            if let value = value {
                Text(value).foregroundColor(.secondary)
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundColor(Color(UIColor.tertiaryLabel))
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 64)
        .contentShape(Rectangle())
    }

    private func navRow<Destination: View>(icon: String, color: Color, title: String,
                                           value: String? = nil,
                                           @ViewBuilder destination: @escaping () -> Destination) -> some View {
        NavigationLink(destination: destination) {
            rowLabel(icon: icon, color: color, title: title, value: value)
        }
        .buttonStyle(.plain)
    }

    private func actionRow(icon: String, color: Color, title: String, value: String? = nil,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            rowLabel(icon: icon, color: color, title: title, value: value)
        }
        .buttonStyle(.plain)
    }

    private func openLocation() {
        if locationStatus == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                locationStatus = CLLocationManager().authorizationStatus
            }
        } else if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

private struct SettingsGeneralView: View {
    @State private var showUpdateResult = false

    var body: some View {
        List {
            Section {
                NavigationLink { AboutAppIconSettingsView() } label: {
                    Label("App 图标", systemImage: "app.badge")
                }
                NavigationLink { AboutTrainIconSettingsView() } label: {
                    Label("车次图标", systemImage: "tram.fill")
                }
            }
            .listRowBackground(Color(UIColor.secondarySystemGroupedBackground))
            Section {
                Button { requestReview() } label: {
                    Label("去评分", systemImage: "star")
                        .foregroundColor(.primary)
                }
                Button { showUpdateResult = true } label: {
                    HStack {
                        Label("版本更新", systemImage: "arrow.triangle.2.circlepath")
                            .foregroundColor(.primary)
                        Spacer()
                        Text("1.0.0 (66)").foregroundColor(.secondary)
                    }
                }
            }
            .listRowBackground(Color(UIColor.secondarySystemGroupedBackground))
        }
        .scrollContentBackground(.hidden)
        .ttReadableWidth(860)
        .ttPageBackground()
        .navigationTitle("通用")
        .navigationBarTitleDisplayMode(.inline)
        .alert("版本更新", isPresented: $showUpdateResult) {
            Button("好", role: .cancel) {}
        } message: {
            Text("当前版本 1.0.0 (77)。新版本通过 TestFlight 或 App Store 发布，请在对应渠道查看更新。")
        }
    }

    private func requestReview() {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }) else { return }
        SKStoreReviewController.requestReview(in: scene)
    }
}

// MARK: - 关于页（仿轻地铁结构，途行内容）
//
// 结构与轻地铁关于页一致：居中图标 + App 名 + Version 行在上，
// 全宽行（去评分 / 功能介绍 / 版本更新）在前，数据与法律类行在后，
// 底部居中免责说明、《法律声明》《隐私政策》链接与版权行。
// 内容全部换成途行自己的功能、数据来源与声明；原有 App 图标、
// 车次图标设置保留为行入口进二级页，不丢功能。

struct AboutView: View {
    private var pack: OfflineData { OfflineData.shared }
    @State private var showUpdateResult = false
    @State private var headerRefresh = 0

    private var appIcon: UIImage? {
        if let custom = UIImage(contentsOfFile: CustomAppIconStore.url.path) {
            return custom
        }
        if let alternate = UIApplication.shared.alternateIconName,
           let img = UIImage(named: "Splash" + String(alternate.dropFirst(7))) {
            return img
        }
        return UIImage(named: "SplashIcon")
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                mainRows
                secondaryRows
                footer
            }
            .padding(.bottom, 36)
            .ttReadableWidth(860)
        }
        .background(Color(UIColor.systemBackground).ignoresSafeArea())
        .navigationTitle("关于")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { headerRefresh += 1 }
        .alert("版本更新", isPresented: $showUpdateResult) {
            Button("好", role: .cancel) {}
        } message: {
            Text("当前版本 1.0.0 (77)。新版本通过 TestFlight 或 App Store 发布，请在对应渠道查看更新。")
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            if let icon = appIcon {
                Image(uiImage: icon).resizable().scaledToFit()
                    .frame(width: 72, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            Text("途行").font(.title3.weight(.semibold))
            Text("Version 1.0.0 (77)").font(.body).foregroundColor(.primary)
            Text("TrackGo").font(.footnote).foregroundColor(.secondary)
        }
        .id(headerRefresh)
        .frame(maxWidth: .infinity)
        .padding(.top, 48)
        .padding(.bottom, 36)
    }

    private var mainRows: some View {
        VStack(spacing: 0) {
            hairline
            actionRow("去评分") { requestReview() }
            navRow("功能介绍") { AboutFeatureView(pack: pack) }
            actionRow("版本更新") { showUpdateResult = true }
        }
    }

    private var secondaryRows: some View {
        VStack(spacing: 0) {
            navRow("App 图标") { AboutAppIconSettingsView() }
            navRow("车次图标") { AboutTrainIconSettingsView() }
            navRow("数据来源") { AboutDataSourcesView(pack: pack) }
            navRow("版权") { AboutCopyrightView() }
        }
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Text("途行 TrackGo 为非官方查询工具，与中国国家铁路集团及 12306 无隶属关系。查询结果仅供参考，出行请以车站公告和 12306 为准。")
                .font(.footnote).foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 18) {
                NavigationLink {
                    AboutLegalView()
                } label: {
                    Text("《法律声明》")
                }
                .buttonStyle(.plain)
                NavigationLink {
                    AboutPrivacyView()
                } label: {
                    Text("《隐私政策》")
                }
                .buttonStyle(.plain)
            }
            .font(.footnote)
            .foregroundColor(Color(red: 0.341, green: 0.420, blue: 0.584))
            Text("途行 TrackGo 版权所有")
                .font(.footnote).foregroundColor(.secondary)
            Text("Copyright © 2026 TrackGo. All rights reserved.")
                .font(.footnote).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 44)
        .padding(.horizontal, 24)
    }

    private var hairline: some View {
        Divider().padding(.leading, 20)
    }

    private func rowLabel(_ title: String, value: String? = nil) -> some View {
        HStack(spacing: 8) {
            Text(title).foregroundColor(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer()
            if let value = value {
                Text(value).foregroundColor(.secondary)
            }
            Image(systemName: "chevron.right").font(.footnote).foregroundColor(.secondary)
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }

    private func actionRow(_ title: String, value: String? = nil,
                           action: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            Button(action: action) { rowLabel(title, value: value) }
                .buttonStyle(.plain)
            hairline
        }
    }

    private func navRow<Destination: View>(_ title: String,
                                           @ViewBuilder destination: @escaping () -> Destination) -> some View {
        VStack(spacing: 0) {
            NavigationLink(destination: destination) { rowLabel(title) }
                .buttonStyle(.plain)
            hairline
        }
    }

    private func requestReview() {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }) else { return }
        SKStoreReviewController.requestReview(in: scene)
    }
}

private struct AboutTextSection: Identifiable {
    let title: String
    let body: String
    var id: String { title }
}

private struct AboutTextPage: View {
    let title: String
    let sections: [AboutTextSection]

    var body: some View {
        List {
            ForEach(sections) { section in
                Section(section.title) {
                    Text(section.body)
                        .foregroundColor(.secondary)
                }
                .listRowBackground(Color(UIColor.secondarySystemGroupedBackground))
            }
        }
        .scrollContentBackground(.hidden)
        .ttReadableWidth(860)
        .ttPageBackground()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct AboutFeatureView: View {
    let pack: OfflineData

    var body: some View {
        AboutTextPage(title: "功能介绍", sections: [
            AboutTextSection(
                title: "途行 TrackGo",
                body: "离线列车时刻查询、调图对比，动车组交路与运用查询。仅查询，不售票；购票请前往 12306 官方渠道。"),
            AboutTextSection(
                title: "车次与调图对比",
                body: "车次、站名搜索、同城替代站与调图对比以离线包为主。预置数据包 \(pack.feedVersion)，覆盖 \(pack.feedStartText) 至 \(pack.feedEndText)，共 \(pack.trainCount) 趟（含调图前后两版）、\(pack.stationCount) 站。2026-12-28 调图后新图已收录（含 T/K，12 月 28 日包内 11,327 趟）；临客加开不在图定包内，可按区间连 12306 手动补查，以 12306 当次为准。图定时刻，停运与晚点不在内。"),
            AboutTextSection(
                title: "交路与运行图",
                body: "车次结果、12306补查、调图对比、车站大屏出发/到达/通过、运行图、车型运用、纪念票等车次旁均可点「交路」查运用；也可按车次号或车组号查询。结果存到本机，断网时显示上次缓存并标注更新时间。调图后日期只认调图后运用记录，旧记录只明示为旧记录。专业列车运行图可按线路查看，并可保存为图片或 PDF。Watch 版离线不联网，交路请在 iPhone 上查。"),
            AboutTextSection(
                title: "车型与配属",
                body: "离线检索车型参数、介绍与车头图，查看常见配属路局；配属记录可手动添加图片与备注，只存本机。"),
            AboutTextSection(
                title: "余票、价格与列车标识",
                body: "用户主动查询触发时才联网查余票、价格和复、智、静、敬、兑、折、铺等列车标识。不登录、不售票、不轮询、不自动刷新；标识只按当次查询返回显示。车次详情含动卧与商务座定价测算：动卧取消向上取整至百公里、锚定一等座1.6/1.8倍，商务座100km起步，分段里程按20km档取整，价格不低于所经线路最高单价的100km（动卧400km）；测算与12306票价分开显示，以12306为准。"),
            AboutTextSection(
                title: "车站大屏",
                body: "出发、到达、通过大屏。出发/到达为离线图定时刻，已过车次灰显，候车室/检票口未收录显示 --/--。通过不停车为离线推导：本站夹在该车相邻两停站之间且同区间多趟同类车次停靠本站，通过时刻按相对位置推算并标预估，不是图定通过时刻，可能漏列或有偏差，以车站公告为准。"),
            AboutTextSection(
                title: "Apple Watch",
                body: "Watch 版离线查询今日区间车次与停站，可选出发/到达站、常用区间，或按车次号查询；与 iPhone 版共用离线数据包，不联网、不售票，交路需在 iPhone 上查。"),
            AboutTextSection(
                title: "规划图与地图",
                body: "规划图由用户从相册选入，只存本机。地图显示车站位置、全国线网示意与单趟车次停站连线。"),
        ])
    }
}

private struct AboutDataSourcesView: View {
    let pack: OfflineData

    var body: some View {
        AboutTextPage(title: "数据来源", sections: [
            AboutTextSection(
                title: "离线时刻表",
                body: "预置数据包 \(pack.feedVersion)，覆盖 \(pack.feedStartText) 至 \(pack.feedEndText)，共 \(pack.trainCount) 趟、\(pack.stationCount) 站。离线时刻数据：wensimehrp/chinese-railway-gtfs，CC BY 4.0，已做格式转换。图定时刻不含临客加开、停运与晚点。"),
            AboutTextSection(
                title: "交路与运用",
                body: "交路与运用为联网查询，结果缓存到本机并标注更新时间。运用记录可能延迟或不完整，请以实际担当车组为准。"),
            AboutTextSection(
                title: "余票、价格与列车标识",
                body: "仅在用户主动查询触发时联网获取当次余票、价格与列车标识；不登录、不售票、不轮询。查不到时显示未知，不作推测。"),
            AboutTextSection(
                title: "车型与配属",
                body: "车型参数与介绍参考公开资料自有整理，未核实字段留空；车头图为用户提供图片抠图或自行渲染示意，涂装细节以实车为准。常见配属路局为车型级整理，不是逐车组配属库，调拨以实车为准。"),
            AboutTextSection(
                title: "地图",
                body: "地图使用 Apple MapKit；车站坐标与离线数据包对齐，全国线网为站间连线示意，不是实际轨道几何。"),
        ])
    }
}

private struct AboutCopyrightView: View {
    var body: some View {
        AboutTextPage(title: "版权", sections: [
            AboutTextSection(
                title: "本 App 的权利",
                body: "途行 TrackGo 的程序与原创内容版权归开发者所有（Copyright © 2026 TrackGo. All rights reserved.）。未经许可，不得复制、分发或用于商业用途。"),
            AboutTextSection(
                title: "第三方数据",
                body: "离线时刻数据来自 wensimehrp/chinese-railway-gtfs，按 CC BY 4.0 使用并已做格式转换。车站、线路、车型等名称与相关标识的权利归其各自权利方所有，本 App 仅为查询识别而使用。"),
        ])
    }
}

private struct AboutLegalView: View {
    var body: some View {
        AboutTextPage(title: "法律声明", sections: [
            AboutTextSection(
                title: "非官方说明",
                body: "途行 TrackGo 为个人开发的非官方信息查询工具，与中国国家铁路集团、12306 及各铁路运输企业无隶属、合作或授权关系，不代表任何官方立场。"),
            AboutTextSection(
                title: "仅供参考",
                body: "时刻、交路、车型、配属、余票、价格与列车标识仅供查询参考，不构成运营承诺，也不保证完整、准确、及时。实际开行、停运、晚点、担当车组、余票与票价以车站公告和 12306 官方发布为准。标注为预计、预估或疑似的内容为估算或推测。"),
            AboutTextSection(
                title: "商标与标识",
                body: "铁路企业、车站、线路、车型等名称及相关标识归其各自权利方所有。本 App 仅为信息展示与查询识别而使用，不主张任何权利，也不表示权利方对本 App 的认可或背书。"),
            AboutTextSection(
                title: "使用规范",
                body: "请勿干扰本 App 的正常运行，包括批量抓取、绕过限制或传播误导性信息；请勿将本 App 的数据用于违法用途，或冒充官方发布。"),
            AboutTextSection(
                title: "服务变更与免责",
                body: "本 App 的功能与数据可能随版本更新而调整、增加或停止。本 App 按现状提供；在法律允许的范围内，开发者不对因数据误差或运营调整产生的间接损失承担责任。重要出行前请核对官方信息。"),
        ])
    }
}

private struct AboutPrivacyView: View {
    var body: some View {
        AboutTextPage(title: "隐私政策", sections: [
            AboutTextSection(
                title: "账号与本机数据",
                body: "本 App 不提供账号注册与登录。收藏、搜索与车型历史、交路缓存、规划图、车型照片与备注、配属记录、自定义图标等只存本机，不上传到开发者服务器；本 App 没有自有用户数据服务器。"),
            AboutTextSection(
                title: "联网查询",
                body: "车次与调图对比以离线包为主。查询交路与运用时，输入的车次号或车组号会发送给相应查询服务；查询余票、价格与列车标识（包括调图后日期进入结果页/对比结果页自动补查本区间一次）时，区间、日期或车次信息会发送给相应查询服务。不会自动轮询，也不会登录或售票。"),
            AboutTextSection(
                title: "定位与相册",
                body: "定位只在用户主动使用地图定位并授权后用于显示当前位置，本 App 不把定位存入自有服务器；Apple 地图服务的数据处理按系统与 Apple 的隐私规则。相册只读取用户主动选中的图片，选入的规划图、车型照片与图标图只存本机。"),
            AboutTextSection(
                title: "统计与广告",
                body: "本 App 未接入广告与第三方统计 SDK，不使用广告标识符进行跨 App 跟踪。"),
            AboutTextSection(
                title: "政策更新",
                body: "本政策如有更新，会在新版 App 中公布；继续使用即表示接受更新后的政策。"),
        ])
    }
}

private struct AboutAppIconSettingsView: View {
    var body: some View {
        List {
            Section("App 图标") {
                AppIconPickerView()
                CustomAppIconView()
            }
            .listRowBackground(Color(UIColor.secondarySystemGroupedBackground))
        }
        .scrollContentBackground(.hidden)
        .ttReadableWidth(860)
        .ttPageBackground()
        .navigationTitle("App 图标")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct AboutTrainIconSettingsView: View {
    var body: some View {
        List {
            Section("车次图标") {
                TrainIconPickerView()
            }
            .listRowBackground(Color(UIColor.secondarySystemGroupedBackground))
        }
        .scrollContentBackground(.hidden)
        .ttReadableWidth(860)
        .ttPageBackground()
        .navigationTitle("车次图标")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct AppIconPickerView: View {
    @State private var current: String? = UIApplication.shared.alternateIconName
    private let options: [(name: String?, title: String, preview: String)] = [
        (nil, "CR450BF-0501", "SplashIcon"),
        ("AppIconGoldwhite", "CR400BF-J-0001", "SplashGoldwhite"),
        ("AppIconSilverred", "CR450BF-0201", "SplashSilverred"),
    ]
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 16) {
                ForEach(options, id: \.title) { opt in
                    Button {
                        guard UIApplication.shared.supportsAlternateIcons else { return }
                        UIApplication.shared.setAlternateIconName(opt.name) { _ in
                            DispatchQueue.main.async { current = UIApplication.shared.alternateIconName }
                        }
                    } label: {
                        VStack(spacing: 6) {
                            if let img = UIImage(named: opt.preview) {
                                Image(uiImage: img).resizable().frame(width: 60, height: 60)
                            }
                            Text(opt.title).font(.caption).foregroundColor(.primary)
                            Image(systemName: current == opt.name ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(current == opt.name ? .accentColor : .secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
        }
        Text("点选即更换桌面图标，开屏图标同步更换。")
            .font(.caption).foregroundColor(.secondary)
    }
}



// 自选照片生成图标：iOS 系统限制桌面图标只能在 App 内预置图标间切换
// （setAlternateIconName 只认 Info.plist 预先声明的图标），上传照片无法直接
// 设为桌面图标。这里把照片裁方渲染成 1024 图标图，可保存到相册后用
// 「快捷指令」打开 App 动作添加到主屏幕并选该图作图标；同时可设为本 App 开屏图。
extension URL: @retroactive Identifiable { public var id: String { absoluteString } }

struct CustomAppIconView: View {
    @State private var item: PhotosPickerItem?
    @State private var generated: UIImage?
    @State private var fillMode = true   // true 裁方填满 / false 完整放入白底
    @State private var message: String?
    @State private var shareURL: URL?
    @State private var hasSplash = FileManager.default.fileExists(
        atPath: CustomAppIconStore.url.path)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 16) {
                if let generated {
                    Image(uiImage: generated).resizable()
                        .frame(width: 72, height: 72)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                } else if let img = UIImage(contentsOfFile: CustomAppIconStore.url.path) {
                    Image(uiImage: img).resizable()
                        .frame(width: 72, height: 72)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                } else {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.secondary.opacity(0.15))
                        .frame(width: 72, height: 72)
                        .overlay(Image(systemName: "photo").foregroundColor(.secondary))
                }
                VStack(alignment: .leading, spacing: 8) {
                    PhotosPicker(selection: $item, matching: .images) {
                        Label("上传照片生成图标", systemImage: "photo.badge.plus")
                    }
                    Picker("方式", selection: $fillMode) {
                        Text("裁方填满").tag(true)
                        Text("完整放入").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: fillMode) { _ in regenerate() }
                }
            }
            if generated != nil {
                HStack(spacing: 16) {
                    Button("保存到相册") { saveToPhotos() }
                    Button("分享 / 存文件") { share() }
                    Button("设为开屏图") {
                        if let generated, let data = generated.pngData() {
                            try? data.write(to: CustomAppIconStore.url)
                            hasSplash = true
                            message = "已设为开屏图，下次启动生效。"
                        }
                    }
                }
                .font(.subheadline)
            }
            if hasSplash {
                Button("清除自选开屏图", role: .destructive) {
                    try? FileManager.default.removeItem(at: CustomAppIconStore.url)
                    hasSplash = false
                }
                .font(.subheadline)
            }
            Text("系统限制：iOS 桌面图标只能切换 App 内预置的图标，上传的照片不能直接设为桌面图标。把生成图保存到相册后，可在「快捷指令」新建「打开 App」选途行，添加到主屏幕时选这张图作图标；生成图也可设为本 App 的开屏图。")
                .font(.caption).foregroundColor(.secondary)
        }
        .onChange(of: item) { newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    CustomAppIconStore.source = img
                    regenerate()
                }
            }
        }
        .alert("图标", isPresented: Binding(get: { message != nil },
                                           set: { if !$0 { message = nil } })) {
            Button("好", role: .cancel) {}
        } message: { Text(message ?? "") }
        .sheet(item: $shareURL) { url in DiagramShareSheet(url: url) }
    }

    private func regenerate() {
        guard let src = CustomAppIconStore.source else { return }
        generated = CustomAppIconStore.render(src, fill: fillMode)
    }
    private func saveToPhotos() {
        guard let generated else { return }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { message = "没有相册保存权限，请在系统设置中允许后重试。" }
                return
            }
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: generated)
            } completionHandler: { ok, _ in
                DispatchQueue.main.async {
                    message = ok ? "图标图已保存到相册。" : "保存失败，请重试。"
                }
            }
        }
    }
    private func share() {
        guard let generated, let data = generated.pngData() else { return }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("途行图标.png")
        try? data.write(to: url)
        shareURL = url
    }
}

enum CustomAppIconStore {
    static var source: UIImage?
    static var url: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("custom-app-icon.png")
    }
    /// 照片渲染成 1024 方形图标图：裁方填满，或完整放入白底
    static func render(_ src: UIImage, fill: Bool) -> UIImage {
        let side: CGFloat = 1024
        let fmt = UIGraphicsImageRendererFormat.default()
        fmt.scale = 1; fmt.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: fmt).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
            let s = src.size
            let scale = fill ? max(side / s.width, side / s.height)
                             : min(side / s.width, side / s.height)
            let w = s.width * scale, h = s.height * scale
            src.draw(in: CGRect(x: (side - w) / 2, y: (side - h) / 2, width: w, height: h))
        }
    }
}

struct TrainIconPickerView: View {
    @State private var item: PhotosPickerItem?
    @State private var refresh = 0
    var body: some View {
        HStack(spacing: 20) {
            VStack(spacing: 4) {
                Group {
                    if let img = CustomTrainIcon.image(selected: true) { Image(uiImage: img).resizable() }
                    else { Image("TrainTabIconBlack").resizable() }
                }.frame(width: 44, height: 44)
                Text("选中").font(.caption).foregroundColor(.secondary)
            }
            VStack(spacing: 4) {
                Group {
                    if let img = CustomTrainIcon.image(selected: false) { Image(uiImage: img).resizable() }
                    else { Image("TrainTabIconBlack").resizable() }
                }.frame(width: 44, height: 44)
                Text("未选中").font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 8) {
                PhotosPicker(selection: $item, matching: .images) { Text("从相册选图") }
                if CustomTrainIcon.image(selected: true) != nil {
                    Button("恢复默认黑色车头", role: .destructive) { CustomTrainIcon.reset(); refresh += 1 }
                }
            }
        }
        .id(refresh)
        Text("自选图只存本机，自动抠图去底仅保留线条：选中与未选中同图，均为黑色线条，底透明；不选则用默认黑色车头，选中与未选中也同图。")
            .font(.caption).foregroundColor(.secondary)
        .onChange(of: item) { newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    await MainActor.run { CustomTrainIcon.save(img); refresh += 1 }
                }
            }
        }
    }
}


struct DiagramExportFile: Identifiable {
    var url: URL
    var id: String { url.path }
}

struct DiagramShareSheet: UIViewControllerRepresentable {
    var url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
