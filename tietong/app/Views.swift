import SwiftUI

struct Chip: View {
    var text: String
    var highlighted: Bool = false
    var body: some View {
        Text(text)
            .font(.caption)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(highlighted ? Color.blue : Color.blue.opacity(0.12))
            .foregroundColor(highlighted ? .white : .blue)
            .cornerRadius(8)
    }
}

struct SeatChipsView: View {
    var train: TrainInfo
    var date: Date
    @State private var prices: [String: String] = [:]
    @State private var priceLoaded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if train.seats.isEmpty {
                Text("席别信息以12306为准").font(.caption).foregroundColor(.secondary)
            } else {
                // 简单换行排布
                FlowLayout(items: train.seats) { seat in
                    Text(seatText(seat))
                        .font(.caption)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(seat.hasTicket ? Color.green.opacity(0.14) : Color.gray.opacity(0.14))
                        .foregroundColor(seat.hasTicket ? .green : .secondary)
                        .cornerRadius(7)
                }
                if priceLoaded && prices.isEmpty {
                    Text("票价以12306为准").font(.caption2).foregroundColor(.secondary)
                }
            }
        }
        .task(id: train.id) {
            let p = await TicketService.shared.prices(for: train, date: date)
            prices = p
            priceLoaded = true
        }
    }

    private func seatText(_ seat: SeatInfo) -> String {
        if let price = prices[seat.name] {
            return "\(seat.name) \(price) \(seat.availabilityText)"
        }
        return "\(seat.name) \(seat.availabilityText)"
    }
}

/// 极简流式布局（iOS 16 Layout 协议）
struct FlowLayout<Item: Identifiable, Content: View>: View {
    var items: [Item]
    var content: (Item) -> Content
    var body: some View {
        // 用逐行估算的简单实现：每行最多 3 个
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

// MARK: - 车次查询页

struct TrainQueryView: View {
    @EnvironmentObject var stationStore: StationStore
    @State private var from = Station(name: "北京南", code: "VNP", pinyin: "beijingnan", abbr: "bjn")
    @State private var to = Station(name: "上海虹桥", code: "AOH", pinyin: "shanghaihongqiao", abbr: "shhq")
    @State private var date = Date()
    @State private var pickingFrom = false
    @State private var pickingTo = false
    @State private var trains: [TrainInfo] = []
    @State private var loading = false
    @State private var errorText: String? = nil
    @State private var searched = false
    @State private var filter = "全部"
    @State private var onlyAvailable = false

    private let filters = ["全部", "G", "D", "C", "Z", "T", "K", "普速"]
    private var filtered: [TrainInfo] {
        trains.filter { t in
            (filter == "全部" || t.typeCategory == filter) &&
            (!onlyAvailable || t.hasTicket)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                queryCard
                if loading {
                    Spacer()
                    ProgressView("正在从12306查询车次…")
                    Spacer()
                } else if let errorText = errorText {
                    Spacer()
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.largeTitle).foregroundColor(.orange)
                        Text(errorText).multilineTextAlignment(.center)
                            .foregroundColor(.secondary).padding(.horizontal)
                        Button("重试") { Task { await search() } }
                            .buttonStyle(.borderedProminent)
                    }
                    Spacer()
                } else if searched && filtered.isEmpty {
                    Spacer()
                    Text(trains.isEmpty ? "该日期没有查到车次，换个日期或车站试试"
                                        : "当前筛选下没有车次")
                        .foregroundColor(.secondary).padding()
                    Spacer()
                } else if !searched {
                    Spacer()
                    VStack(spacing: 8) {
                        Image(systemName: "tram.fill")
                            .font(.system(size: 44)).foregroundColor(.blue.opacity(0.6))
                        Text("选择出发站、到达站和日期查询车次")
                            .foregroundColor(.secondary)
                        Text("仅查询，不售票；购票请前往12306官方渠道")
                            .font(.footnote).foregroundColor(.secondary)
                    }
                    Spacer()
                } else {
                    filterBar
                    List(filtered) { train in
                        NavigationLink(destination: TrainDetailView(train: train, date: date)) {
                            TrainRowView(train: train, date: date)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("铁通 · 车次")
            .sheet(isPresented: $pickingFrom) {
                StationPickerView(title: "出发站") { from = $0 }
            }
            .sheet(isPresented: $pickingTo) {
                StationPickerView(title: "到达站") { to = $0 }
            }
            .onAppear { stationStore.loadIfNeeded() }
        }
    }

    private var queryCard: some View {
        VStack(spacing: 10) {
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
                    Image(systemName: "arrow.left.arrow.right.circle.fill")
                        .font(.title2).foregroundColor(.blue)
                }
                Spacer()
                Button { pickingTo = true } label: {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("到达").font(.caption).foregroundColor(.secondary)
                        Text(to.name).font(.title3).bold().foregroundColor(.primary)
                    }
                }
            }
            HStack {
                DatePicker("出发日期", selection: $date,
                           in: Date()...Date().addingTimeInterval(14 * 24 * 3600),
                           displayedComponents: .date)
                    .labelsHidden()
                Spacer()
                Button {
                    Task { await search() }
                } label: {
                    Text(loading ? "查询中…" : "查询车次")
                        .bold().padding(.horizontal, 18).padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .disabled(loading)
            }
            if !stationStore.loadedFromNetwork {
                Text("车站表加载中，暂用常用站；查不到的站稍后再试")
                    .font(.caption2).foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(14)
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
                .padding(.horizontal)
            }
            Text("共 \(filtered.count) 趟 · 数据来自12306 · 仅查询，不售票")
                .font(.caption2).foregroundColor(.secondary)
        }
        .padding(.vertical, 8)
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
            searched = true
        } catch {
            errorText = error.localizedDescription
            searched = true
        }
        loading = false
    }
}

struct TrainRowView: View {
    var train: TrainInfo
    var date: Date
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
            SeatChipsView(train: train, date: date)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - 车站选择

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
                }
            }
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

// MARK: - 车次详情

struct TrainDetailView: View {
    var train: TrainInfo
    var date: Date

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
                .background(Color(.secondarySystemBackground))
                .cornerRadius(14)

                VStack(alignment: .leading, spacing: 8) {
                    Text("席别 · 票价 · 余票").font(.headline)
                    SeatChipsView(train: train, date: date)
                    Text("仅查询，不售票；票价与余票以12306为准，购票请前往12306官方渠道。")
                        .font(.footnote).foregroundColor(.secondary)
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .cornerRadius(14)

                RoutingSectionView(trainCode: train.code)
            }
            .padding()
        }
        .navigationTitle("\(train.code)次")
        .navigationBarTitleDisplayMode(.inline)
    }
}
