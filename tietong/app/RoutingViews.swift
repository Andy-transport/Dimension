import SwiftUI
import UIKit

/// 原生绘制的交路链图：节点 + 连接线 + 箭头，当前车次高亮
struct RoutingDiagramView: View {
    var nodes: [RoutingNode]
    var highlight: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(nodes.enumerated()), id: \.offset) { index, node in
                HStack(alignment: .top, spacing: 12) {
                    VStack(spacing: 0) {
                        ZStack {
                            Circle()
                                .fill(node.code == highlight ? Color.blue : Color(.systemBackground))
                                .frame(width: 18, height: 18)
                            Circle()
                                .stroke(Color.blue, lineWidth: 2.5)
                                .frame(width: 18, height: 18)
                        }
                        if index < nodes.count - 1 {
                            Rectangle()
                                .fill(Color.blue.opacity(0.45))
                                .frame(width: 2.5, height: 34)
                            Image(systemName: "arrowtriangle.down.fill")
                                .font(.system(size: 9))
                                .foregroundColor(Color.blue.opacity(0.6))
                                .padding(.bottom, 2)
                        }
                    }
                    .frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(node.code)
                                .font(.headline)
                                .foregroundColor(node.code == highlight ? .blue : .primary)
                            Chip(text: TrainType.name(for: node.code),
                                 highlighted: node.code == highlight)
                            if node.code == highlight {
                                Text("当前车次").font(.caption).foregroundColor(.blue)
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

/// 某车次的交路区：rail.re 运用记录 + 交路图 + 原生链图
struct RoutingSectionView: View {
    var trainCode: String
    @State private var sightings: [Sighting] = []
    @State private var chain: [RoutingNode] = []
    @State private var loading = true
    @State private var errorText: String? = nil
    @State private var graphFailed = false
    @State private var cachedAt: Date? = nil
    @State private var graphImage: UIImage? = nil
    @State private var graphFromCache = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("交路与运用（rail.re）").font(.headline)
            if let cachedAt = cachedAt {
                Text("离线缓存 · \(OfflineCache.updatedText(cachedAt)) · 交路以 rail.re 为准")
                    .font(.caption).bold().foregroundColor(.orange)
            }
            if loading {
                HStack { ProgressView(); Text("正在查询交路…").foregroundColor(.secondary) }
            } else if let errorText = errorText {
                Text(errorText).font(.subheadline).foregroundColor(.secondary)
                if let graphImage = graphImage {
                    Text("交路图（离线缓存）").font(.subheadline).bold()
                    Image(uiImage: graphImage).resizable().scaledToFit().cornerRadius(10)
                }
            } else {
                if let latest = sightings.first {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("车型：\(latest.modelName)").bold()
                        Text("最近担当车组：\(latest.emuDisplay)（\(latest.dateText)）")
                            .font(.subheadline).foregroundColor(.secondary)
                    }
                } else {
                    Text("rail.re 暂未收录该车次的运用记录")
                        .font(.subheadline).foregroundColor(.secondary)
                }

                if !chain.isEmpty {
                    Divider()
                    Text("同一车组最近一天担当顺序").font(.subheadline).bold()
                    RoutingDiagramView(nodes: chain, highlight: trainCode)
                        .padding(12)
                        .ttGlassCard(cornerRadius: 12)
                    Text("顺序来自 rail.re 运用记录；完整交路以下方交路图为准。")
                        .font(.caption2).foregroundColor(.secondary)
                }

                Divider()
                Text(graphFromCache ? "交路图（离线缓存）" : "交路图").font(.subheadline).bold()
                if let graphImage = graphImage {
                    Image(uiImage: graphImage).resizable().scaledToFit().cornerRadius(10)
                } else if graphFailed {
                    Text("交路图加载失败（该车次可能暂未收录交路图，也没有离线缓存）")
                        .font(.subheadline).foregroundColor(.secondary)
                } else {
                    HStack { ProgressView(); Text("交路图加载中…").foregroundColor(.secondary) }
                }

                if sightings.count > 1 {
                    Divider()
                    Text("近期担当记录").font(.subheadline).bold()
                    ForEach(Array(sightings.prefix(10))) { s in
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
        .ttGlassCard()
        .task(id: trainCode) { await load() }
    }


    private func load() async {
        loading = true
        errorText = nil
        cachedAt = nil
        let cacheKey = "train-\(trainCode.uppercased())"
        do {
            sightings = try await RailService.shared.sightings(train: trainCode)
            if let latest = sightings.first {
                // 同一车组最近一天的担当顺序 -> 原生链图
                if let emuSightings = try? await RailService.shared.sightings(emu: latest.emuNo),
                   let latestDay = emuSightings.first.map({ String($0.date.prefix(10)) }) {
                    let dayTrains = emuSightings
                        .filter { String($0.date.prefix(10)) == latestDay }
                        .sorted { $0.date < $1.date }
                    var seen = Set<String>()
                    chain = dayTrains.compactMap { s in
                        let code = String(s.trainNo.split(separator: "/").first ?? "")
                        if code.isEmpty || seen.contains(code + s.date) { return nil }
                        seen.insert(code + s.date)
                        return RoutingNode(code: code, subtitle: "\(s.dateText) · \(s.emuDisplay)")
                    }
                }
            }
            OfflineCache.saveRouting(key: cacheKey, sightings: sightings, chain: chain)
        } catch {
            if let cache = OfflineCache.loadRouting(key: cacheKey) {
                sightings = cache.sightings
                chain = cache.chain
                cachedAt = cache.savedAt
            } else {
                errorText = "交路查询失败：\(error.localizedDescription)（还没有离线缓存，在线查过一次后断网也能看）"
            }
        }
        await loadGraph()
        loading = false
    }

    private func loadGraph() async {
        graphFailed = false
        if let url = RailService.routeGraphURL(train: trainCode),
           let data = try? await HTTP.get(url.absoluteString, referer: "https://rail.re/"),
           let image = UIImage(data: data) {
            OfflineCache.saveGraph(train: trainCode, data: data)
            graphImage = image
            graphFromCache = false
            return
        }
        if let data = OfflineCache.loadGraph(train: trainCode),
           let image = UIImage(data: data) {
            graphImage = image
            graphFromCache = true
            return
        }
        graphFailed = true
    }
}

// MARK: - 交路查询页

struct RoutingQueryView: View {
    @State private var input = ""
    @State private var queriedCode: String? = nil
    @State private var emuSightings: [Sighting] = []
    @State private var emuChain: [RoutingNode] = []
    @State private var emuError: String? = nil
    @State private var emuLoading = false
    @State private var emuCachedAt: Date? = nil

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
                        }
                        Text("车组号支持简略输入提示：完整车组号如 CRH2A-2001、CR400BF-5033；只记得车型时先按车次查。")
                            .font(.caption2).foregroundColor(.secondary)
                    }
                    .padding()
                    .ttGlassCard()

                    if let code = queriedCode {
                        RoutingSectionView(trainCode: code)
                    }
                    if emuLoading {
                        HStack { ProgressView(); Text("正在查询车组运用…").foregroundColor(.secondary) }
                    } else if let emuError = emuError {
                        Text(emuError).foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                            .ttGlassCard()
                    } else if !emuSightings.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            if let emuCachedAt = emuCachedAt {
                                Text("离线缓存 · \(OfflineCache.updatedText(emuCachedAt)) · 运用以 rail.re 为准")
                                    .font(.caption).bold().foregroundColor(.orange)
                            }
                            if let first = emuSightings.first {
                                Text("\(first.emuDisplay)").font(.title3).bold()
                                Text("车型：\(first.modelName)")
                                    .font(.subheadline).foregroundColor(.secondary)
                            }
                            if !emuChain.isEmpty {
                                Text("最近一天担当顺序").font(.subheadline).bold()
                                RoutingDiagramView(nodes: emuChain, highlight: "")
                                    .padding(12)
                                    .ttGlassCard(cornerRadius: 12)
                            }
                            Divider()
                            Text("近期担当车次").font(.subheadline).bold()
                            ForEach(Array(emuSightings.prefix(15))) { s in
                                HStack {
                                    Text(s.dateText).font(.caption).foregroundColor(.secondary)
                                    Spacer()
                                    Text(s.trainNo).font(.subheadline)
                                }
                            }
                        }
                        .padding()
                        .ttGlassCard()
                    }
                }
                .padding()
            }
            .navigationTitle("交路")
        }
    }

    private func query() {
        let raw = input.trimmingCharacters(in: .whitespaces).uppercased()
        if raw.isEmpty { return }
        emuSightings = []; emuChain = []; emuError = nil; queriedCode = nil; emuCachedAt = nil
        // 车次号：字母+数字（G1/D3211）或纯数字普速
        let isTrain = raw.range(of: "^[A-Z][0-9]{1,4}$", options: .regularExpression) != nil
            || raw.range(of: "^[0-9]{3,5}$", options: .regularExpression) != nil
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
                        emuError = "rail.re 暂未收录该车组，检查车组号是否完整（如 CRH2A2001）"
                    } else if let latestDay = result.first.map({ String($0.date.prefix(10)) }) {
                        emuChain = result
                            .filter { String($0.date.prefix(10)) == latestDay }
                            .sorted { $0.date < $1.date }
                            .map { RoutingNode(code: String($0.trainNo.split(separator: "/").first ?? $0.trainNo[...]),
                                               subtitle: $0.dateText) }
                    }
                    if !result.isEmpty {
                        OfflineCache.saveRouting(key: cacheKey, sightings: result, chain: emuChain)
                    }
                } catch {
                    if let cache = OfflineCache.loadRouting(key: cacheKey) {
                        emuSightings = cache.sightings
                        emuChain = cache.chain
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

// MARK: - 关于页

// 关于页用系统 List 分组样式，iOS 26 自动呈现液态玻璃质感，低版本为系统材质。
struct AboutView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("铁通 RailFlow") {
                    Text("车次、余票与票价查询，动车组交路与运用查询。")
                    Text("仅查询，不售票；不登录12306账号，购票请前往12306官方渠道。")
                        .foregroundColor(.secondary)
                }
                .listRowBackground(Color.clear.ttGlassCard(cornerRadius: 12))
                Section("数据来源") {
                    Text("车次 / 余票 / 票价：12306（www.12306.cn）公开查询，实时拉取，以12306为准。")
                    Text("交路 / 运用：rail.re；交路信息来源微博 @CRH380AL动车组，运用信息来源 GitHub @Arnie97。")
                }
                .listRowBackground(Color.clear.ttGlassCard(cornerRadius: 12))
                Section("声明") {
                    Text("本应用为非官方工具，与中国国家铁路集团、12306及 rail.re 无隶属关系。查询结果仅供参考，出行请以车站公告和12306为准。")
                        .foregroundColor(.secondary)
                }
                .listRowBackground(Color.clear.ttGlassCard(cornerRadius: 12))
                Section("离线缓存") {
                    Text("在线查过的车次、票价、交路和交路图会存到本机，断网时显示上次缓存并标注更新时间。余票和票价是实时数据，离线看到的只是上次查询的快照，以12306为准。")
                        .foregroundColor(.secondary)
                }
                .listRowBackground(Color.clear.ttGlassCard(cornerRadius: 12))
                Section("版本") {
                    HStack { Text("版本"); Spacer(); Text("1.0.0 (2)").foregroundColor(.secondary) }
                }
                .listRowBackground(Color.clear.ttGlassCard(cornerRadius: 12))
            }
            .scrollContentBackground(.hidden)
            .navigationTitle("关于")
        }
    }
}
