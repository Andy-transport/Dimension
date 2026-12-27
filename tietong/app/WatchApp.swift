import SwiftUI

// 途行 Watch：离线车次查询（与 iPhone 版共用离线数据包，手动查询、不联网、不售票）

@main
struct TietongWatchApp: App {
    var body: some Scene {
        WindowGroup { WatchHomeView() }
    }
}

final class WatchStore: ObservableObject {
    @Published var data: OfflineData?
    @Published var loadError: String?

    func loadIfNeeded() {
        guard data == nil, loadError == nil else { return }
        Task.detached(priority: .userInitiated) {
            let d = OfflineData.shared
            await MainActor.run {
                if let e = d.loadError { self.loadError = e } else { self.data = d }
            }
        }
    }
}

struct WatchRoute: Identifiable, Hashable {
    var from: String
    var to: String
    var id: String { "\(from)-\(to)" }
}

struct WatchHomeView: View {
    @StateObject private var store = WatchStore()
    @State private var fromName = "北京南"
    @State private var toName = "上海虹桥"
    @State private var codeQuery = ""

    private let popular: [WatchRoute] = [
        WatchRoute(from: "北京南", to: "上海虹桥"),
        WatchRoute(from: "上海虹桥", to: "杭州东"),
        WatchRoute(from: "广州南", to: "深圳北"),
        WatchRoute(from: "成都东", to: "重庆西"),
        WatchRoute(from: "北京西", to: "长沙南"),
        WatchRoute(from: "锦州北", to: "北京朝阳"),
    ]

    var body: some View {
        NavigationStack {
            Group {
                if let data = store.data {
                    List {
                        Section("区间查询（今日）") {
                            NavigationLink {
                                WatchStationPickerView(data: data, title: "出发站") { fromName = $0 }
                            } label: {
                                HStack { Text("出发").foregroundStyle(.secondary); Spacer(); Text(fromName).fontWeight(.semibold) }
                            }
                            NavigationLink {
                                WatchStationPickerView(data: data, title: "到达站") { toName = $0 }
                            } label: {
                                HStack { Text("到达").foregroundStyle(.secondary); Spacer(); Text(toName).fontWeight(.semibold) }
                            }
                            Button("交换起终点") { swap(&fromName, &toName) }
                            NavigationLink("查询车次") {
                                WatchResultsView(data: data, fromName: fromName, toName: toName)
                            }
                            .fontWeight(.semibold)
                        }
                        Section("常用区间") {
                            ForEach(popular) { r in
                                NavigationLink("\(r.from) → \(r.to)") {
                                    WatchResultsView(data: data, fromName: r.from, toName: r.to)
                                }
                            }
                        }
                        Section("按车次号") {
                            TextField("如 G1", text: $codeQuery)
                                .autocorrectionDisabled()
                            if !codeQuery.trimmingCharacters(in: .whitespaces).isEmpty {
                                let hits = data.searchTrains(codeQuery, limit: 30)
                                if hits.isEmpty {
                                    Text("离线包未收录，查不到不等于取消").font(.footnote).foregroundStyle(.secondary)
                                }
                                ForEach(hits) { t in
                                    NavigationLink {
                                        WatchTrainDetailView(data: data, train: t)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(t.code).fontWeight(.semibold)
                                            Text("\(t.fromName) → \(t.toName)").font(.footnote).foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                        Section {
                            Text("离线数据 \(data.trainCount) 趟 · \(data.stationCount) 站。2026-12-28 调图后离线包尚未补齐全部车次（含 T/K），查不到不等于取消，实际以 12306 和车站公告为准。")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                } else if let e = store.loadError {
                    Text(e).foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 8) {
                        ProgressView()
                        Text("加载离线数据…").font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("途行")
        }
        .onAppear { store.loadIfNeeded() }
    }
}

struct WatchStationPickerView: View {
    let data: OfflineData
    let title: String
    let onPick: (String) -> Void
    @State private var keyword = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            TextField("搜索站名", text: $keyword)
                .autocorrectionDisabled()
            ForEach(data.searchStations(keyword).prefix(60)) { s in
                Button(s.name) {
                    onPick(s.name)
                    dismiss()
                }
            }
        }
        .navigationTitle(title)
    }
}

struct WatchResultsView: View {
    let data: OfflineData
    let fromName: String
    let toName: String

    private var results: [TrainResult] {
        guard let f = data.station(named: fromName), let t = data.station(named: toName) else { return [] }
        return data.query(from: f, to: t, date: Date())
    }

    private var nowMin: Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let c = cal.dateComponents([.hour, .minute], from: Date())
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    var body: some View {
        List {
            if results.isEmpty {
                Text("今日离线包无直达车次。2026-12-28 调图后数据未补齐，查不到不等于取消，请以 12306 为准。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            ForEach(results) { r in
                NavigationLink {
                    WatchTrainDetailView(data: data, train: r.train)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(r.train.code).fontWeight(.semibold)
                            Spacer()
                            Text(fmtDuration(r.durationMin)).font(.footnote).foregroundStyle(.secondary)
                        }
                        Text("\(fmtMin(r.departMin)) → \(fmtMin(r.arriveMin))\(dayLabel(r.arriveMin))")
                            .font(.footnote)
                        Text("\(r.train.fromName) → \(r.train.toName)")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    .opacity(r.departMin < nowMin ? 0.45 : 1)
                }
            }
        }
        .navigationTitle("\(fromName)→\(toName)")
    }
}

struct WatchTrainDetailView: View {
    let data: OfflineData
    let train: OfflineTrain

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 2) {
                    Text(train.code).font(.headline)
                    Text("\(train.typeName) · \(train.fromName) → \(train.toName)")
                        .font(.footnote).foregroundStyle(.secondary)
                    if train.onlyFirstLast {
                        Text("离线包仅收录首末站").font(.footnote).foregroundStyle(.orange)
                    }
                }
            }
            Section {
                Text("交路需在 iPhone 途行上查（Watch 离线不联网）")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section("停站") {
                ForEach(Array(train.stops.enumerated()), id: \.offset) { _, s in
                    HStack {
                        Text(data.stationName(s.stationIdx)).fontWeight(.medium)
                        Spacer()
                        VStack(alignment: .trailing, spacing: 0) {
                            Text("到 \(fmtMin(s.arriveMin))\(dayLabel(s.arriveMin))")
                            Text("发 \(fmtMin(s.departMin))\(dayLabel(s.departMin))")
                        }
                        .font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle(train.code)
    }
}
