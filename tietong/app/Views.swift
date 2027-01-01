import SwiftUI

// MARK: - 样式：颜色还原 (62)，排版重做（64）
// 颜色：系统分组底（浅色 #F2F2F7/深色黑）、白/深灰卡、浅灰内卡、蓝色液态玻璃小控件。
// 排版：单列分区、时刻网格、去卡套卡；不改配色。
enum TTTheme {
    static var page: Color { Color(UIColor.systemGroupedBackground) }
    static var card: Color { Color(UIColor.secondarySystemGroupedBackground) }
    static var inner: Color { Color(UIColor.tertiarySystemGroupedBackground) }
    static var ink: Color { Color(UIColor.label) }
    static var accent: Color { .blue }
    static var accentSoft: Color { Color.blue.opacity(0.12) }
    static var line: Color { Color(UIColor.separator) }
}

extension View {
    func ttPageBackground() -> some View {
        self.background(TTTheme.page.ignoresSafeArea())
    }
    // Duo/iPad 宽屏限宽居中；左侧安全距离 20pt，右侧系统安全区避让
    func ttReadableWidth(_ maxWidth: CGFloat = 980) -> some View {
        self.padding(.leading, 4)
            .frame(maxWidth: maxWidth)
            .frame(maxWidth: .infinity)
    }
    func ttSolidCard(cornerRadius: CGFloat = 14) -> some View {
        self.background(TTTheme.card, in: RoundedRectangle(cornerRadius: cornerRadius))
    }
    func ttInnerCard(cornerRadius: CGFloat = 12) -> some View {
        self.background(TTTheme.inner, in: RoundedRectangle(cornerRadius: cornerRadius))
    }
    @ViewBuilder
    func ttGlassChip(highlighted: Bool, tint: Color = .blue) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.tint(highlighted ? tint : tint.opacity(0.35)).interactive(),
                             in: Capsule())
        } else {
            self.background(highlighted ? tint : tint.opacity(0.15), in: Capsule())
        }
    }
    // 按钮液态玻璃：系统原生单层，不手搭衬底/描边/阴影
    @ViewBuilder
    func ttGlassCapsule(tint: Color? = nil) -> some View {
        if #available(iOS 26.0, *) {
            if let tint {
                self.glassEffect(.regular.tint(tint).interactive(), in: Capsule())
            } else {
                self.glassEffect(.regular.interactive(), in: Capsule())
            }
        } else if let tint {
            self.background(tint, in: Capsule())
        } else {
            self.background(.ultraThinMaterial, in: Capsule())
        }
    }
    @ViewBuilder
    func ttGlassCard(cornerRadius: CGFloat = 14) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.interactive(),
                             in: RoundedRectangle(cornerRadius: cornerRadius))
        } else {
            self.background(.ultraThinMaterial,
                            in: RoundedRectangle(cornerRadius: cornerRadius))
        }
    }
    @ViewBuilder
    func ttGlassCircle() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.interactive(), in: Circle())
        } else {
            self.background(.ultraThinMaterial, in: Circle())
        }
    }
    func ttProminentButton() -> some View { self.buttonStyle(TTStableProminentButtonStyle()) }
    func ttGlassButton() -> some View { self.buttonStyle(TTStableGlassButtonStyle()) }
    func ttGlassButtonCompact() -> some View { self.buttonStyle(TTCompactGlassButtonStyle()) }
    func ttGlassCircleButton() -> some View { self.buttonStyle(TTStableCircleButtonStyle()) }
}

/// 主按钮：蓝色液态玻璃胶囊单层，按压仅降透明度；高度 46 为排版调整
struct TTStableProminentButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundColor(.white)
            .padding(.horizontal, 18)
            .frame(minHeight: 46)
            .ttGlassCapsule(tint: Color.blue.opacity(isEnabled ? 1 : 0.4))
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(Capsule())
    }
}
struct TTStableGlassButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(.primary)
            .padding(.horizontal, 14)
            .frame(minHeight: 34)
            .ttGlassCapsule()
            .opacity(!isEnabled ? 0.4 : (configuration.isPressed ? 0.7 : 1))
            .contentShape(Capsule())
    }
}
/// 紧凑小玻璃钮（交路/运用入口）：左右 padding 8，图标+两字放得下不截断
struct TTCompactGlassButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(.primary)
            .padding(.horizontal, 8)
            .frame(minHeight: 30)
            .ttGlassCapsule()
            .opacity(!isEnabled ? 0.4 : (configuration.isPressed ? 0.7 : 1))
            .contentShape(Capsule())
    }
}
struct TTStableCircleButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(.primary)
            .frame(width: 40, height: 40)
            .ttGlassCircle()
            .opacity(!isEnabled ? 0.4 : (configuration.isPressed ? 0.7 : 1))
            .contentShape(Circle())
    }
}

// 铁路类型颜色方案（用户定）：X #D6283B、Z #FF0000、G #F5B301、T #1E90FF、K #5AC8FA、
/// D #34C759、S #FF69B4、N #D7B899、V #0B3D91、Y #FF8C42、C 白色
enum TrainTypeColor {
    static func color(forPrefix p: String) -> Color {
        switch p {
        case "X": return Color(red: 0xD6/255, green: 0x28/255, blue: 0x3B/255)
        case "Z": return Color(red: 1, green: 0, blue: 0)
        case "G": return Color(red: 0xF5/255, green: 0xB3/255, blue: 0x01/255)
        case "T": return Color(red: 0x1E/255, green: 0x90/255, blue: 1)
        case "K": return Color(red: 0x5A/255, green: 0xC8/255, blue: 0xFA/255)
        case "D": return Color(red: 0x34/255, green: 0xC7/255, blue: 0x59/255)
        case "S": return Color(red: 1, green: 0x69/255, blue: 0xB4/255)
        case "N": return Color(red: 0xD7/255, green: 0xB8/255, blue: 0x99/255)
        case "V": return Color(red: 0x0B/255, green: 0x3D/255, blue: 0x91/255)
        case "Y": return Color(red: 1, green: 0x8C/255, blue: 0x42/255)
        case "C": return .white
        default: return .blue
        }
    }
    /// 浅色底（G/K/N/Y/C 等）用深字，深色底用白字
    static func textColor(forPrefix p: String) -> Color {
        ["G", "K", "N", "Y", "C", "S"].contains(p) ? .black : .white
    }
}

struct Chip: View {
    var text: String
    var highlighted: Bool = false
    var typePrefix: String? = nil
    var tintOverride: Color? = nil
    var body: some View {
        let tint = tintOverride ?? typePrefix.map { TrainTypeColor.color(forPrefix: $0) } ?? .blue
        Text(text)
            .font(.caption)
            .foregroundColor(highlighted
                ? (typePrefix.map { TrainTypeColor.textColor(forPrefix: $0) } ?? .white)
                : .primary)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .ttGlassChip(highlighted: highlighted, tint: tint)
            .overlay {
                if typePrefix == "C" {
                    Capsule().stroke(Color.secondary.opacity(0.6), lineWidth: 1)
                }
            }
    }
}

// MARK: - 车次查询（完全离线）

enum TrainRoute: Hashable {
    case results(from: Station, to: Station, date: Date)
    case detail(result: TrainResult, from: Station, to: Station, date: Date)
    case compare(from: Station, to: Station)
    case compareResults(from: Station, to: Station, before: Date, after: Date, trainCode: String?)
    case lineDiagram(name: String, backbone: [String])
    case stationBoard(station: Station)
    case memorialTicket(from: Station, to: Station, date: Date)
}

struct TrainQueryView: View {
    // 首次打开（无已保存出发/到达）默认北京南 -> 上海虹桥；用户改过后保存，下次打开尊重用户选择
    @State private var from: Station
    @State private var to: Station
    @State private var date = Date()

    init() {
        let defaults = UserDefaults.standard
        if let fromName = defaults.string(forKey: "queryFromName"),
           let fromCode = defaults.string(forKey: "queryFromCode"),
           let toName = defaults.string(forKey: "queryToName"),
           let toCode = defaults.string(forKey: "queryToCode") {
            _from = State(initialValue: Station(name: fromName, code: fromCode, pinyin: "", abbr: ""))
            _to = State(initialValue: Station(name: toName, code: toCode, pinyin: "", abbr: ""))
        } else {
            _from = State(initialValue: Station(name: "北京南", code: "VNP", pinyin: "", abbr: ""))
            _to = State(initialValue: Station(name: "上海虹桥", code: "AOH", pinyin: "", abbr: ""))
        }
    }

    private func saveQueryStations() {
        let defaults = UserDefaults.standard
        defaults.set(from.name, forKey: "queryFromName")
        defaults.set(from.code, forKey: "queryFromCode")
        defaults.set(to.name, forKey: "queryToName")
        defaults.set(to.code, forKey: "queryToCode")
    }
    @State private var path: [TrainRoute] = []
    @State private var pickingFrom = false
    @State private var pickingTo = false
    @State private var trainCodeInput = ""
    @State private var trainCodeMessage: String?
    // 按车次号查不到时的 12306 补查（用当前起终点+日期查本区间，只列该车次）
    @State private var codeLive: [LiveTrain] = []
    @State private var codeLiveLoading = false
    @State private var codeLiveMessage: String?
    @State private var codeLiveQueriedAt: Date?
    @State private var lineKeyword = ""
    @Environment(\.scenePhase) private var scenePhase

    private var pack: OfflineData { OfflineData.shared }
    private var dateInPack: Bool { pack.dayOffset(for: date) != nil }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 16) {
                        HStack(alignment: .center, spacing: 12) {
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
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .frame(minHeight: 48)
                        .ttInnerCard(cornerRadius: 12)
                        if !dateInPack {
                            Text("所选日期不在离线数据包覆盖期（\(pack.feedStartText) 至 \(pack.feedEndText)）内，该日期无开行数据。")
                                .font(.caption).foregroundColor(.orange)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        Button {
                            path.append(.results(from: from, to: to, date: date))
                        } label: {
                            Text("查询车次").frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .ttProminentButton()
                    }
                    .padding(16)
                    .ttSolidCard()

                    trainCodeCard

                    highSpeedLineCard

                    VStack(spacing: 0) {
                        entryRow(icon: "arrow.triangle.branch", title: "交路查询",
                                 subtitle: "查车次交路与车组运用（联网）") {
                            NotificationCenter.default.post(name: .ttOpenRouting, object: nil)
                        }
                        Divider().padding(.leading, 44)
                        entryRow(icon: "arrow.left.arrow.right.circle", title: "调图对比",
                                 subtitle: "对比两个日期的车次变化（离线）") {
                            path.append(.compare(from: from, to: to))
                        }
                        Divider().padding(.leading, 44)
                        entryRow(icon: "list.bullet.rectangle.portrait", title: "车站大屏",
                                 subtitle: "出发 / 到达 / 通过大屏 · 已过车次灰显") {
                            path.append(.stationBoard(station: from))
                        }
                        Divider().padding(.leading, 44)
                        entryRow(icon: "ticket", title: "纪念票生成器",
                                 subtitle: "按票面版式生成 · 车次从 12306 获取") {
                            path.append(.memorialTicket(from: from, to: to, date: date))
                        }
                    }
                    .ttSolidCard()

                    VStack(alignment: .leading, spacing: 4) {
                        Text("离线时刻表").font(.subheadline).bold()
                        Text("数据包 \(pack.feedVersion) · 覆盖 \(pack.feedStartText) 至 \(pack.feedEndText) · \(pack.trainCount) 趟 / \(pack.stationCount) 站。图定时刻，完全离线查询；临客加开、停运与晚点不在内，出行请以车站公告为准。仅查询，不售票。")
                            .font(.caption).foregroundColor(.secondary)
                        if pack.postAdjustmentIncomplete {
                            Text("注意：2026-12-28 调图后离线数据严重不完整，上游完整包尚未发布（当前 feed \(pack.feedVersion)），12 月 28 日包内仅 3,058 趟、官方图定 12,418 列，T/K 新字头等大量车次尚未收录；查不到不等于没有。调图后日期进入结果页/对比结果页会自动连 12306 补查本区间一次（含 T/K），按车次号查不到、车站大屏也可补查，补查以 12306 当次为准。G1 已按 12306 停站拆分调图前后两版。")
                                .font(.caption).foregroundColor(.orange)
                        }
                        if let err = pack.loadError {
                            Text(err).font(.caption).foregroundColor(.red)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)
                }
                .padding()
                .ttReadableWidth(760)
            }
            .ttPageBackground()
            .navigationTitle("车次")
            .navigationDestination(for: TrainRoute.self) { route in
                switch route {
                case .results(let f, let t, let d):
                    TrainResultsView(from: f, to: t, date: d) { result, rf, rt in
                        path.append(.detail(result: result, from: rf, to: rt, date: d))
                    }
                    .id("results|\(f.name)|\(f.code)->\(t.name)|\(t.code)|\(OfflineCache.dayText(d))")
                case .detail(let result, let f, let t, let d):
                    TrainDetailView(result: result, from: f, to: t, date: d)
                case .compare(let f, let t):
                    // 对比页内切换/重选起终点后，必须用页内当前站，不能用进页时捕获的 f/t（65 修）
                    CompareView(from: f, to: t) { cf, ct, before, after, code in
                        path.append(.compareResults(from: cf, to: ct, before: before, after: after, trainCode: code))
                    }
                case .lineDiagram(let name, let backbone):
                    LineDiagramPage(trainCode: "", lineTitle: name, lineBackbone: backbone)
                case .stationBoard(let station):
                    StationBoardView(initialStation: station)
                case .memorialTicket(let f, let t, let d):
                    MemorialTicketView(from: f, to: t, date: d)
                case .compareResults(let f, let t, let b, let a, let code):
                    CompareResultsView(from: f, to: t, before: b, after: a, trainCode: code) { result, rf, rt, d in
                        path.append(.detail(result: result, from: rf, to: rt, date: d))
                    }
                }
            }
            .onChange(of: scenePhase) { phase in
                // 时间自动切换：跨天回前台时，查询日期自动切到今天（当天其他车次仍可正常查）
                if phase == .active && Calendar.current.startOfDay(for: date) < Calendar.current.startOfDay(for: Date()) {
                    date = Date()
                }
            }
            .onChange(of: from) { _ in saveQueryStations(); clearCodeLive() }
            .onChange(of: to) { _ in saveQueryStations(); clearCodeLive() }
            .onChange(of: date) { _ in clearCodeLive() }
            .onAppear { consumeMapPendingStation() }
            .onReceive(NotificationCenter.default.publisher(for: .ttMapSetStation)) { _ in
                consumeMapPendingStation()
            }
            .sheet(isPresented: $pickingFrom) {
                StationPickerView(title: "选择出发站") { from = $0; pickingFrom = false }
            }
            .sheet(isPresented: $pickingTo) {
                StationPickerView(title: "选择到达站") { to = $0; pickingTo = false }
            }
        }
    }

    private func entryRow(icon: String, title: String, subtitle: String,
                          action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title3).foregroundColor(.blue)
                    .frame(width: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).bold().foregroundColor(.primary)
                    Text(subtitle).font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption).foregroundColor(.secondary)
            }
            .padding(.horizontal, 16).padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func consumeMapPendingStation() {
        let defaults = UserDefaults.standard
        if let name = defaults.string(forKey: "mapPendingFromName"),
           let code = defaults.string(forKey: "mapPendingFromCode") {
            from = Station(name: name, code: code, pinyin: "", abbr: "")
            defaults.removeObject(forKey: "mapPendingFromName")
            defaults.removeObject(forKey: "mapPendingFromCode")
        }
        if let name = defaults.string(forKey: "mapPendingToName"),
           let code = defaults.string(forKey: "mapPendingToCode") {
            to = Station(name: name, code: code, pinyin: "", abbr: "")
            defaults.removeObject(forKey: "mapPendingToName")
            defaults.removeObject(forKey: "mapPendingToCode")
        }
    }

    private func stationButton(title: String, station: Station, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .center, spacing: 5) {
                HStack(spacing: 5) {
                    Circle().fill(Color.blue).frame(width: 6, height: 6)
                    Text(title).font(.caption.weight(.semibold)).foregroundColor(.secondary)
                }
                Text(station.name).font(.title2.weight(.bold)).foregroundColor(.primary)
                    .lineLimit(1).minimumScaleFactor(0.65)
                Text(station.code).font(.caption2.monospaced()).foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 78, alignment: .center)
            .padding(.horizontal, 8).padding(.vertical, 12)
            .ttGlassCard(cornerRadius: 12)
        }
        .buttonStyle(.plain)
    }

    // MARK: 按车次号查询（离线包）
    private var trainCodeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("按车次号查询").bold()
            HStack(spacing: 10) {
                TextField("输入车次号，如 G21", text: $trainCodeInput)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit { submitTrainCode() }
                    .onChange(of: trainCodeInput) { newValue in
                        let up = OfflineData.normalizedTrainCode(newValue)
                        if up != newValue { trainCodeInput = up }
                        trainCodeMessage = nil
                        clearCodeLive()
                    }
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .ttGlassCard(cornerRadius: 12)
                Button {
                    submitTrainCode()
                } label: {
                    Text("查询").padding(.horizontal, 8).padding(.vertical, 6)
                }
                .ttProminentButton()
            }
            if let msg = trainCodeMessage {
                Text(msg).font(.caption).foregroundColor(.orange)
            }
            trainCodeCandidates
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .ttSolidCard()
    }

    // MARK: 搜索高速线路 -> 直接进该线路运行图
    private var highSpeedLineCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("搜索高速线路").bold()
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                TextField("输入线路名，如 京沪、京广、沪昆", text: $lineKeyword)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .ttGlassCard(cornerRadius: 12)
            let lines = pack.searchHighSpeedLines(lineKeyword)
            Text(lineKeyword.isEmpty
                 ? "全部收录 \(OfflineData.highSpeedLines.count) 条高速铁路/客运专线，点选进运行图"
                 : "筛选到 \(lines.count)/\(OfflineData.highSpeedLines.count) 条")
                .font(.caption).foregroundColor(.secondary)
            if lines.isEmpty {
                Text("没搜到「\(lineKeyword)」这条线路。已收录 \(OfflineData.highSpeedLines.count) 条高速铁路/客运专线，可换个关键词（如京沪、沪昆）或站名试试。")
                    .font(.caption).foregroundColor(.secondary)
            } else {
                ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(lines) { line in
                        Button {
                            path.append(.lineDiagram(name: line.name, backbone: line.backbone))
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "chart.xyaxis.line")
                                    .foregroundColor(.blue)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(line.name).bold().foregroundColor(.primary)
                                    Text("\(line.routeText) · 点开看线路运行图")
                                        .font(.caption).foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                }
                .frame(maxHeight: 320)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .ttSolidCard()
    }

    @ViewBuilder
    private var trainCodeCandidates: some View {
        let q = OfflineData.normalizedTrainCode(trainCodeInput)
        if q.count >= 2 {
            let candidates = pack.searchTrains(q, limit: 8)
            let total = pack.searchTrainCount(q)
            if candidates.isEmpty {
                Text("离线包无此车次：\(q)。数据包覆盖 \(pack.feedStartText) 至 \(pack.feedEndText)，共 \(pack.trainCount) 趟（含调图前后两版），查不到不等于现实中没有这趟车（临客加开不在图定包内）。可按当前区间连 12306 补查。")
                    .font(.caption).foregroundColor(.secondary)
                trainCodeSupplement(q)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(candidates) { train in
                        HStack(alignment: .top, spacing: 8) {
                        Button { openTrain(train) } label: {
                            HStack(spacing: 8) {
                                Text(train.code).bold().foregroundColor(.primary)
                                Chip(text: train.typeName, highlighted: true, typePrefix: train.prefix)
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text("\(train.fromName) → \(train.toName)")
                                        .font(.caption).foregroundColor(.secondary)
                                        .lineLimit(1)
                                    if pack.trains(code: train.code).count > 1 {
                                        Text(pack.serviceRangeText(for: train))
                                            .font(.caption2).foregroundColor(.orange)
                                            .lineLimit(1)
                                    }
                                }
                            }
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        RoutingLinkChip(code: train.code, date: date)
                        }
                        if train.id != candidates.last?.id { Divider() }
                    }
                    if total > candidates.count {
                        Text("共 \(total) 趟以 \(q) 开头，继续输入可缩小范围。")
                            .font(.caption2).foregroundColor(.secondary)
                            .padding(.top, 4)
                    }
                    if pack.trains(code: q).isEmpty {
                        trainCodeSupplement(q)
                    }
                }
            }
        }
    }

    private func clearCodeLive() {
        codeLive = []
        codeLiveMessage = nil
        codeLiveQueriedAt = nil
        codeLiveLoading = false
    }

    // 离线查不到该车次号时：按当前出发/到达站与日期连 12306 查本区间一次，
    // 只列车次号正好是 q 的当次返回；区间不对就改上方起终点再查，不编造停站。
    @ViewBuilder
    private func trainCodeSupplement(_ q: String) -> some View {
        LiveSupplementCard(
            title: "12306补查 \(q)",
            subtitle: "离线包未收录 \(q)（调图后 T/K 新字头等）。点补查按当前区间 \(from.name) → \(to.name)、\(OfflineCache.dayText(date)) 连 12306 查本区间一次，只列 \(q) 的当次返回；若 \(q) 不停靠本区间会查不到，请改上方起终点再查。时刻与余票以 12306 当次为准，无离线停站表、不补造停站。仅查询，不登录、不售票、不轮询。",
            loading: codeLiveLoading,
            message: codeLiveMessage,
            queriedAt: codeLiveQueriedAt,
            liveTrains: codeLive,
            emptyText: "12306 当次在本区间没有返回 \(q)（可能该日不开行、不停靠本区间，或车次号有误）；查不到不等于全网没有这趟车，请核对车次号与起终点，或以 12306 和车站公告为准。",
            inPresale: TicketService.inPresaleWindow(date),
            date: date,
            buttonTitle: codeLiveQueriedAt == nil ? "连12306补查本区间" : "重新补查",
            onQuery: { Task { await queryCodeLive(q) } })
    }

    private func queryCodeLive(_ q: String) async {
        guard TicketService.inPresaleWindow(date) else {
            codeLiveMessage = "所选日期不在今天起15天预售期内，未向12306发请求；预售期开始后再补查。"
            return
        }
        let queryFrom = from, queryTo = to, queryDate = date
        let key = "\(q)|\(queryFrom.code)->\(queryTo.code)|\(OfflineCache.dayText(queryDate))"
        codeLiveLoading = true
        codeLiveMessage = nil
        defer { codeLiveLoading = false }
        do {
            let trains = try await TicketService.shared.queryTrains(date: queryDate, from: queryFrom, to: queryTo)
            let nowKey = "\(OfflineData.normalizedTrainCode(trainCodeInput))|\(from.code)->\(to.code)|\(OfflineCache.dayText(date))"
            guard nowKey == key else { return }  // 区间/车次已变，丢弃不串
            codeLive = trains.filter { $0.code == q }
            codeLiveQueriedAt = Date()
            if codeLive.isEmpty {
                codeLiveMessage = "12306当次返回本区间 \(trains.count) 趟，其中没有 \(q)。"
            }
        } catch {
            codeLiveMessage = "补查失败：\(error.localizedDescription) 离线结果照常显示。"
        }
    }

    private func submitTrainCode() {
        let q = OfflineData.normalizedTrainCode(trainCodeInput)
        guard !q.isEmpty else {
            trainCodeMessage = "先输入车次号，如 G21。"
            return
        }
        let variants = pack.trains(code: q)
        if variants.count > 1 {
            if let train = pack.train(code: q, on: date) {
                openTrain(train)
            } else {
                trainCodeMessage = "\(q) 调图前后有 \(variants.count) 版，所选日期 \(OfflineCache.dayText(date)) 都不开行；点下面候选按区段和适用日期查看。"
            }
        } else if let train = variants.first {
            openTrain(train)
        } else if pack.searchTrainCount(q) > 0 {
            trainCodeMessage = "离线包没有正好是 \(q) 的车次，下面是相近候选；也可连12306按当前区间补查 \(q)。"
        } else {
            trainCodeMessage = "离线包无此车次：\(q)，可连12306按当前区间补查。"
        }
    }

    private func openTrain(_ train: OfflineTrain) {
        guard let result = pack.fullResult(for: train),
              let f = pack.station(named: train.fromName),
              let t = pack.station(named: train.toName) else {
            trainCodeMessage = "离线包中 \(train.code) 的停站数据不完整，无法打开详情。"
            return
        }
        trainCodeMessage = nil
        path.append(.detail(result: result, from: f, to: t, date: date))
    }
}

// MARK: - 二级结果页

struct TrainResultsView: View {
    var from: Station
    var to: Station
    var date: Date
    var onSelect: (TrainResult, Station, Station) -> Void
    @State private var filter = "全部"
    @State private var showAlternatives = false
    // 余票/标识：调图后日期进入结果页自动连12306补查本区间一次（用户主动搜索触发，
    // 单区间、只查一次、不轮询不自动刷新）；其余日期手动点查询。按车次号对齐直达车次行
    @State private var liveByCode: [String: LiveTrain] = [:]
    @State private var liveAll: [LiveTrain] = []   // 12306 当次返回的本区间全部车次（含离线未收录）
    @State private var ticketLoading = false
    @State private var ticketLoadingKey: String? = nil
    @State private var autoQueriedKey: String? = nil   // 已自动补查过的区间+日期，只触发一次
    @State private var ticketMessage: String?
    @State private var ticketQueriedAt: Date?
    // 滑动抽风修复：查询结果只算一次并缓存。原 computed property 每次 body 求值都
    // 重跑全包 query + 同城替代（body 内多处访问 all/shown/alternatives），滚动时反复重算掉帧。
    @State private var cachedAll: [TrainResult] = []
    @State private var cachedAlternatives: [OfflineData.SameCityAlternative] = []
    // 缓存必须绑定本次区间+日期：切换起终点后若 SwiftUI 复用本页 @State，
    // 旧 resultsLoaded=true 会让新区间仍显示旧区间结果（65 修）。
    @State private var loadedKey: String? = nil
    private var queryKey: String {
        "\(from.name)|\(from.code)->\(to.name)|\(to.code)|\(OfflineCache.dayText(date))"
    }

    private var all: [TrainResult] { cachedAll }
    private var shown: [TrainResult] {
        filter == "全部" ? all : all.filter { TrainType.matches(filterID: filter, code: $0.train.code) }
    }
    // 同城其他站替代（站名城市前缀推断，实际发到站逐趟标明）
    private var alternatives: [OfflineData.SameCityAlternative] {
        filter == "全部" ? cachedAlternatives
            : cachedAlternatives.filter { TrainType.matches(filterID: filter, code: $0.result.train.code) }
    }
    private func loadResultsIfNeeded() {
        guard loadedKey != queryKey else { return }
        let isFirstLoad = loadedKey == nil
        loadedKey = queryKey
        cachedAll = OfflineData.shared.query(from: from, to: to, date: date)
        cachedAlternatives = OfflineData.shared.sameCityAlternatives(from: from, to: to, date: date)
        if !isFirstLoad {
            // 区间变了：上一区间的筛选与 12306 补查结果一并清掉，避免串区间
            filter = "全部"
            showAlternatives = false
            liveByCode = [:]
            liveAll = []
            ticketMessage = nil
            ticketQueriedAt = nil
            ticketLoading = false
            ticketLoadingKey = nil
        }
        maybeAutoQuery()
    }
    // 调图后（>=2026-12-28）离线包残缺：用户点查询进入结果页后，自动连 12306
    // 查本区间一次，把离线未收录车次（含 T/K）列入补查节。同一区间+日期只触发
    // 一次（autoQueriedKey 绑定 queryKey），切区间/日期后重查，不轮询、不自动刷新、
    // 不登录不售票；预售期外不发请求并明示。离线包仍待上游完整包，不称已全补齐。
    private func maybeAutoQuery() {
        guard OfflineData.shared.postAdjustmentIncomplete,
              OfflineData.shared.isPostAdjustment(date),
              autoQueriedKey != queryKey else { return }
        autoQueriedKey = queryKey
        guard TicketService.inPresaleWindow(date) else {
            ticketMessage = "所选日期不在今天起15天预售期内，未自动补查、未向12306发请求；离线结果不全，预售期开始后再查本区间可自动补查含T/K的未收录车次。"
            return
        }
        let key = queryKey
        Task { await queryTickets(forKey: key) }
    }
    private var inPack: Bool { OfflineData.shared.dayOffset(for: date) != nil }
    // 当天已开走的车次灰显（不隐藏，当天其他车次正常查询）；跨分钟自动刷新
    @State private var nowTick = Date()
    private func isPast(departMin: Int) -> Bool {
        let cal = Calendar.current
        guard cal.isDate(date, inSameDayAs: nowTick) else {
            return cal.startOfDay(for: date) < cal.startOfDay(for: nowTick)
        }
        let mins = cal.component(.hour, from: nowTick) * 60 + cal.component(.minute, from: nowTick)
        return departMin % 1440 < mins && departMin < 1440
    }
    // 12306 补查到、离线包未收录的车次（调图后 T/K 新字头等）：不再丢弃，单独成节显示。
    // 来自进入结果页时自动补查一次（调图后）或手动点查询的当次返回；预售期外查不到，
    // 离线包补齐前以此补全本区间结果，补查以 12306 当次为准。
    private var liveMissing: [LiveTrain] {
        let offlineCodes = Set(all.map { $0.train.code })
        return liveAll
            .filter { !offlineCodes.contains($0.code) }
            .filter { filter == "全部" || TrainType.matches(filterID: filter, code: $0.code) }
            .sorted { $0.departure < $1.departure }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                filterBar
                ticketCard
                if OfflineData.shared.postAdjustmentIncomplete && OfflineData.shared.isPostAdjustment(date) {
                    Text(TicketService.inPresaleWindow(date)
                         ? "2026-12-28 调图后离线数据尚未补齐全部车次，上游完整包尚未发布，12 月 28 日包内仅 3,058 趟（官方图定 12,418 列），T/K 新字头等大量车次未收录，离线包未全补齐。进入本页已自动连 12306 补查本区间一次（含 T/K），离线未收录车次单独列在下方，补查以 12306 当次为准；也可点上方「重新查询」。查不到不等于没有，请以 12306 和车站公告为准。"
                         : "2026-12-28 调图后离线数据尚未补齐全部车次，上游完整包尚未发布，12 月 28 日包内仅 3,058 趟（官方图定 12,418 列），T/K 新字头等大量车次未收录，离线包未全补齐。所选日期不在预售期内，未向 12306 发请求自动补查；预售期开始后进入本页会自动补查本区间一次（含 T/K）。查不到不等于没有，请以 12306 和车站公告为准。")
                        .font(.caption).foregroundColor(.orange)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .ttSolidCard()
                }
                if !inPack {
                    emptyCard(title: "日期超出数据包覆盖期",
                              message: "离线数据包覆盖 \(OfflineData.shared.feedStartText) 至 \(OfflineData.shared.feedEndText)，\(OfflineCache.dayText(date)) 无开行数据。")
                } else if all.isEmpty {
                    emptyCard(title: "当天没有直达车次",
                              message: "\(from.name) → \(to.name) 在 \(OfflineCache.dayText(date)) 的离线时刻表中没有直达车次（可能该日不开行，或需中转换乘）。")
                } else if shown.isEmpty {
                    VStack(spacing: 8) {
                        Text("当前筛选下没有车次").bold()
                        Text("当天共 \(all.count) 趟，筛选为「\(TrainType.filter(id: filter)?.label ?? filter)」后为 0 趟。")
                            .font(.caption).foregroundColor(.secondary)
                        Button("重置筛选") { filter = "全部" }.ttGlassButton()
                    }
                    .frame(maxWidth: .infinity)
                    .padding(16)
                    .ttSolidCard()
                } else {
                    Text("共 \(shown.count) 趟 · 离线图定时刻")
                        .font(.caption).foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    LazyVStack(spacing: 10) {
                        ForEach(shown) { result in
                            HStack(alignment: .top, spacing: 8) {
                                Button { onSelect(result, from, to) } label: {
                                    TrainRowView(result: result, fromName: from.name, toName: to.name,
                                                 live: liveByCode[result.train.code],
                                                 isPast: isPast(departMin: result.departMin))
                                }
                                .buttonStyle(.plain)
                                RoutingLinkChip(code: result.train.code, date: date)
                            }
                        }
                    }
                }
                if ticketQueriedAt != nil && !liveMissing.isEmpty {
                    liveMissingSection
                }
                if inPack {
                    alternativesSection(directEmpty: all.isEmpty)
                }
            }
            .padding()
            .ttReadableWidth(1180)
        }
        .ttPageBackground()
        .onAppear { loadResultsIfNeeded(); nowTick = Date() }
        .onChange(of: queryKey) { _ in loadResultsIfNeeded() }
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { nowTick = $0 }
        .navigationTitle("\(from.name) → \(to.name)")
        .navigationBarTitleDisplayMode(.inline)
    }

    // 余票和列车标识（复/静/敬等）：手动查询卡，查到后直达车次行显示标识与席别余票；
    // 票价在车次详情里查本趟。同城替代车次不在本次查询区间内，不显示余票。
    private var ticketCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("余票和列车标识").font(.subheadline).bold()
                Spacer()
                if let ticketQueriedAt {
                    Text("查询时间 \(TicketSectionView.timeText(ticketQueriedAt))")
                        .font(.caption2).foregroundColor(.secondary)
                }
            }
            if let ticketMessage {
                Text(ticketMessage).font(.caption).foregroundColor(.orange)
            } else if ticketQueriedAt != nil {
                Text("12306 当次返回 \(liveAll.count) 趟：已按车次号对齐离线车次行，离线未收录的 \(liveMissing.count) 趟单独列在下方；票价点进车次详情查。")
                    .font(.caption).foregroundColor(.secondary)
            } else {
                Text("调图后日期进入本页会自动连12306补查本区间一次；也可点查询连12306查本区间全部车次、余票和标识（复/智/静/敬/兑/折/铺），离线未收录的车次（如调图后 T/K 新字头）会补列在下方。仅查询，不登录、不售票、不轮询、不自动刷新。")
                    .font(.caption).foregroundColor(.secondary)
            }
            if !TicketService.inPresaleWindow(date) {
                Text("所选日期不在今天起15天预售期内，12306查不到余票，未发请求。")
                    .font(.caption).foregroundColor(.orange)
            }
            Button {
                let key = queryKey
                Task { await queryTickets(forKey: key) }
            } label: {
                if ticketLoading {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("正在查询12306…")
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 6)
                } else {
                    Text(ticketQueriedAt == nil ? "查询余票和标识" : "重新查询")
                        .frame(maxWidth: .infinity).padding(.vertical, 6)
                }
            }
            .ttProminentButton()
            .disabled(ticketLoading || !TicketService.inPresaleWindow(date))
            if ticketQueriedAt != nil {
                TrainBadgeLegend()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .ttSolidCard(cornerRadius: 12)
    }

    private static func minutes(_ text: String) -> Int {
        let parts = text.split(separator: ":").compactMap { Int($0) }
        return parts.count == 2 ? parts[0] * 60 + parts[1] : 9999
    }
    private func queryTickets(forKey key: String) async {
        // 捕获本次区间/日期快照；返回时区间已变则丢弃结果，绝不串区间
        let queryFrom = from, queryTo = to, queryDate = date
        ticketLoading = true
        ticketLoadingKey = key
        ticketMessage = nil
        defer {
            if ticketLoadingKey == key {
                ticketLoading = false
                ticketLoadingKey = nil
            }
        }
        do {
            let trains = try await TicketService.shared.queryTrains(date: queryDate, from: queryFrom, to: queryTo)
            guard queryKey == key else { return }
            var byCode: [String: LiveTrain] = [:]
            for train in trains where byCode[train.code] == nil {
                byCode[train.code] = train
            }
            liveByCode = byCode
            liveAll = trains
            ticketQueriedAt = Date()
            if trains.isEmpty {
                ticketMessage = "12306当次没有返回车次，余票未知；以下为离线时刻。"
            }
        } catch {
            guard queryKey == key else { return }
            ticketMessage = "查询失败：\(error.localizedDescription) 余票未知，以下为离线时刻。"
        }
    }

    // 12306 补查·离线未收录：自动补查一次（调图后）或手动查询当次返回，
    // 时刻/余票以 12306 当次为准；无离线停站详情，不编造。
    private var liveMissingSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("12306补查 · 离线未收录").font(.subheadline).bold()
                Spacer()
                Text("\(liveMissing.count) 趟").font(.caption).foregroundColor(.secondary)
            }
            Text("以下车次离线时刻表尚未收录（调图后 T/K 新字头等），为进入本页自动补查一次或手动连 12306 当次查到的本区间全部结果中未对齐离线行的部分；时刻、余票与标识以 12306 当次返回为准，预售期外查不到。离线包仍待上游完整包，未全补齐。")
                .font(.caption2).foregroundColor(.secondary)
            LazyVStack(spacing: 10) {
                ForEach(liveMissing) { live in
                    LiveTrainRowView(live: live, date: date, isPast: isPast(departMin: Self.minutes(live.departure)))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func alternativesSection(directEmpty: Bool) -> some View {
        let alts = alternatives
        if !alts.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text(directEmpty ? "同城其他站有车" : "同城其他站补充")
                        .font(.subheadline).bold()
                    Spacer()
                    Text("\(alts.count) 趟").font(.caption).foregroundColor(.secondary)
                    if !directEmpty {
                        Button(showAlternatives ? "收起" : "展开") { showAlternatives.toggle() }
                            .ttGlassButton()
                    }
                }
                Text("按站名城市前缀推断同城站组合（如锦州地区站 × 北京地区站），每趟实际出发/到达站见卡片，请确认车站再出行。")
                    .font(.caption2).foregroundColor(.secondary)
                if directEmpty || showAlternatives {
                    LazyVStack(spacing: 10) {
                        ForEach(alts) { alt in
                            HStack(alignment: .top, spacing: 8) {
                                Button { onSelect(alt.result, alt.from, alt.to) } label: {
                                    TrainRowView(result: alt.result, fromName: alt.from.name, toName: alt.to.name,
                                                 isPast: isPast(departMin: alt.result.departMin))
                                }
                                .buttonStyle(.plain)
                                RoutingLinkChip(code: alt.result.train.code, date: date)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else if directEmpty {
            Text("同城其他站组合在当天也没有直达车次（离线时刻表）。")
                .font(.caption).foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button { filter = "全部" } label: {
                    Chip(text: "全部", highlighted: filter == "全部", typePrefix: nil)
                }
                .buttonStyle(.plain)
                ForEach(TrainType.filters) { f in
                    Button { filter = f.id } label: {
                        Chip(text: f.label,
                             highlighted: filter == f.id,
                             typePrefix: f.prefix)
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
        .ttSolidCard()
    }
}

struct TrainRowView: View {
    var result: TrainResult
    var fromName: String
    var toName: String
    var live: LiveTrain? = nil   // 手动查12306后才有：标识 + 席别余票
    var isPast: Bool = false     // 当天已开走：整卡灰显

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(result.train.code).font(.headline).foregroundColor(.primary)
                Chip(text: result.train.typeName, highlighted: true, typePrefix: result.train.prefix)
                if let live, !live.badges.isEmpty {
                    TrainBadgeRow(badges: live.badges)
                }
                Spacer()
                if result.train.onlyFirstLast {
                    Text("仅首末站时刻").font(.caption2).foregroundColor(.orange)
                }
            }
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(fmtMin(result.departMin))
                        .font(.title2.weight(.bold)).monospacedDigit().foregroundColor(.primary)
                    Text(fromName).font(.subheadline).foregroundColor(.secondary).lineLimit(2).minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(spacing: 3) {
                    Text(fmtDuration(result.durationMin))
                        .font(.caption).monospacedDigit().foregroundColor(.secondary)
                    HStack(spacing: 2) {
                        Rectangle().fill(Color.secondary.opacity(0.35)).frame(height: 1)
                        Image(systemName: "arrow.right")
                            .font(.caption2).foregroundColor(.secondary)
                    }
                }
                .frame(width: 92)
                .padding(.top, 6)
                VStack(alignment: .trailing, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(fmtMin(result.arriveMin))
                            .font(.title2.weight(.bold)).monospacedDigit().foregroundColor(.primary)
                        let dl = dayLabel(result.arriveMin)
                        if !dl.isEmpty {
                            Text(dl).font(.caption2).foregroundColor(.orange)
                        }
                    }
                    Text(toName).font(.subheadline).foregroundColor(.secondary).lineLimit(2).minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            Text("\(result.train.fromName) → \(result.train.toName)")
                .font(.caption).foregroundColor(.secondary)
            if let live {
                SeatLineView(seats: live.seats)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ttSolidCard(cornerRadius: 14)
        .opacity(isPast ? 0.42 : 1)
        .saturation(isPast ? 0.15 : 1)
    }
}

// 12306 补查行：只有当次返回的发到时刻/历时/席别，无离线停站表，不进详情、不补造停站。
struct LiveTrainRowView: View {
    var live: LiveTrain
    var date: Date = Date()
    var isPast: Bool = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(live.code).font(.headline).foregroundColor(.primary)
                Chip(text: "12306补查", highlighted: true,
                     typePrefix: live.code.first.map { String($0) })
                if !live.badges.isEmpty {
                    TrainBadgeRow(badges: live.badges)
                }
                Spacer()
            }
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(live.departure)
                        .font(.title2.weight(.bold)).monospacedDigit().foregroundColor(.primary)
                    Text(live.fromName).font(.subheadline).foregroundColor(.secondary).lineLimit(2).minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(spacing: 3) {
                    Text(live.duration.isEmpty ? "" : "历时 \(live.duration)")
                        .font(.caption).monospacedDigit().foregroundColor(.secondary)
                    HStack(spacing: 2) {
                        Rectangle().fill(Color.secondary.opacity(0.35)).frame(height: 1)
                        Image(systemName: "arrow.right")
                            .font(.caption2).foregroundColor(.secondary)
                    }
                }
                .frame(width: 92)
                .padding(.top, 6)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(live.arrival)
                        .font(.title2.weight(.bold)).monospacedDigit().foregroundColor(.primary)
                    Text(live.toName).font(.subheadline).foregroundColor(.secondary).lineLimit(2).minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            if !(live.startName.allSatisfy({ $0.isASCII }) || live.endName.allSatisfy({ $0.isASCII })) {
                Text("\(live.startName) → \(live.endName)")
                    .font(.caption).foregroundColor(.secondary)
            }
            SeatLineView(seats: live.seats)
            if !live.remark.isEmpty {
                Text(live.remark).font(.caption2).foregroundColor(.orange).lineLimit(2)
            }
            HStack(spacing: 8) {
                Text("离线未收录，无停站表；点交路查运用")
                    .font(.caption2).foregroundColor(.secondary)
                Spacer()
                RoutingLinkChip(code: live.code, date: date)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ttInnerCard(cornerRadius: 14)
        .opacity(isPast ? 0.42 : 1)
        .saturation(isPast ? 0.15 : 1)
    }
}

// MARK: - 12306 补查卡（对比/车次号/大屏共用）
// 查询层补齐：用户主动查询触发下连 12306 查当次区间，补列离线未收录车次（含 T/K）；
// 不登录不售票不轮询，预售期外不发请求并明示。无离线停站表，不补造停站。
struct LiveSupplementCard: View {
    var title: String
    var subtitle: String
    var loading: Bool
    var message: String?
    var queriedAt: Date?
    var liveTrains: [LiveTrain]
    var emptyText: String
    var inPresale: Bool
    var queryEnabled: Bool = true
    var date: Date = Date()
    var buttonTitle: String
    var onQuery: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(title).font(.subheadline).bold()
                Spacer()
                if let queriedAt {
                    Text("查询时间 \(TicketSectionView.timeText(queriedAt)) · \(liveTrains.count) 趟")
                        .font(.caption2).foregroundColor(.secondary)
                }
            }
            Text(subtitle).font(.caption2).foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let message {
                Text(message).font(.caption).foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            } else if queriedAt != nil && liveTrains.isEmpty {
                Text(emptyText).font(.caption).foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !inPresale {
                Text("所选日期不在今天起15天预售期内，未向12306发请求；预售期开始后可补查。")
                    .font(.caption).foregroundColor(.orange)
            }
            Button(action: onQuery) {
                if loading {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("正在查询12306…")
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 6)
                } else {
                    Text(buttonTitle).frame(maxWidth: .infinity).padding(.vertical, 6)
                }
            }
            .ttProminentButton()
            .disabled(loading || !inPresale || !queryEnabled)
            ForEach(liveTrains) { live in
                LiveTrainRowView(live: live, date: date)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .ttSolidCard(cornerRadius: 18)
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
                .listRowBackground(TTTheme.card)
            }
            .scrollContentBackground(.hidden)
            .searchable(text: $keyword, prompt: "站名或电报码")
            .ttPageBackground()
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
                        Chip(text: train.typeName, highlighted: true, typePrefix: train.prefix)
                        Spacer()
                        Text(OfflineCache.dayText(date))
                            .font(.caption).foregroundColor(.secondary)
                    }
                    Text("\(train.fromName) → \(train.toName) · \(from.name) \(fmtMin(result.departMin)) 发，\(to.name) \(fmtMin(result.arriveMin))\(dayLabel(result.arriveMin)) 到 · 历时 \(fmtDuration(result.durationMin))")
                        .font(.subheadline).foregroundColor(.secondary)
                    if OfflineData.shared.trains(code: train.code).count > 1 {
                        Text("同号多版：本页为 \(train.fromName) → \(train.toName)，适用 \(OfflineData.shared.serviceRangeText(for: train))。")
                            .font(.caption).foregroundColor(.orange)
                    }
                    if OfflineData.shared.dayOffset(for: date) == nil {
                        Text("所选日期不在离线数据包覆盖期（\(OfflineData.shared.feedStartText) 至 \(OfflineData.shared.feedEndText)）内，时刻为图定时刻。")
                            .font(.caption).foregroundColor(.orange)
                    } else if !OfflineData.shared.runs(train, on: date) {
                        Text("该车次在所选日期不开行（离线开行日历），下方为图定时刻。")
                            .font(.caption).foregroundColor(.orange)
                    }
                    Text("离线图定时刻；余票票价可手动连12306查（仅查询不售票），出行请以车站公告为准。")
                    Button {
                        UserDefaults.standard.set(train.code, forKey: "mapPendingTrainCode")
                        UserDefaults.standard.set(train.id, forKey: "mapPendingTrainID")
                        NotificationCenter.default.post(name: .ttMapShowTrain, object: nil)
                    } label: {
                        Label("在地图查看", systemImage: "mappin.and.ellipse")
                            .padding(.horizontal, 10).padding(.vertical, 4)
                    }
                    .ttGlassButton()
                        .font(.caption2).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .ttSolidCard()

                // 余票和价格 + 列车标识：手动连12306查本趟，不自动刷新
                TicketSectionView(code: train.code, from: from, to: to, date: date,
                                  departText: fmtMin(result.departMin))

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 16, alignment: .top)], spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("停站时刻").font(.headline)
                    if train.onlyFirstLast {
                        Text("该车次在离线数据包中只有始发与终到站记录，中间站时刻缺失，不做补造；查不到中间站不等于不停靠。")
                            .font(.caption).foregroundColor(.orange)
                    }
                    HStack(spacing: 10) {
                        Text("车站").frame(maxWidth: .infinity, alignment: .leading)
                        Text("到达").frame(width: 64, alignment: .trailing)
                        Text("出发").frame(width: 64, alignment: .trailing)
                    }
                    .font(.caption.weight(.semibold)).foregroundColor(.secondary)
                    .padding(.leading, 18)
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
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("\(fmtMin(stop.arriveMin))\(dayLabel(stop.arriveMin))")
                                .font(.subheadline).monospacedDigit().foregroundColor(.secondary)
                                .frame(width: 64, alignment: .trailing)
                            Text("\(fmtMin(stop.departMin))\(dayLabel(stop.departMin))")
                                .font(.subheadline).monospacedDigit().foregroundColor(.secondary)
                                .frame(width: 64, alignment: .trailing)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .ttSolidCard()

                RoutingSectionView(trainCode: train.code, date: date)
                }
            }
            .padding()
            .ttReadableWidth(1180)
        }
        .ttPageBackground()
        .navigationTitle(train.code)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 调图对比（离线）

struct CompareView: View {
    @State var from: Station
    @State var to: Station
    var onCompare: (Station, Station, Date, Date, String?) -> Void
    @State private var before = OfflineData.shared.defaultCompareDates().before
    @State private var after = OfflineData.shared.defaultCompareDates().after
    @State private var pickingFrom = false
    @State private var pickingTo = false
    @State private var trainCodeInput = ""
    @State private var trainCodeMessage: String?
    @State private var lineKeyword = ""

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
                    trainCodeField
                    Text("在最新数据包 \(pack.feedVersion)（覆盖 \(pack.feedStartText) 至 \(pack.feedEndText)）内，按两个日期实际开行的版本对比。2026-12-28 为调图日；填车次号只对比这一趟，不填按出发/到达站对比。交路为联网运用记录。")
                        .font(.caption).foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if pack.isPostAdjustment(before) || !pack.isPostAdjustment(after) {
                        Text("日期提醒：调图前日期应在 2026-12-27 或以前，调图后日期应在 2026-12-28 或以后；当前选择没有跨过调图日，结果只能比较两个日期，不能代表调图前后。")
                            .font(.caption).foregroundColor(.orange)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if pack.postAdjustmentIncomplete {
                        Text("数据残缺：上游完整包尚未发布，12 月 28 日包内仅 3,058 趟（官方图定 12,418 列），T/K 新字头等大量车次未收录，新增/取消统计不完整，查不到不等于取消；已按 12306 补入 G1 及京长替代车次。调图后日期在预售期内时，进入对比结果页会自动连 12306 补查本区间一次（含 T/K），也可手动重新补查。")
                            .font(.caption).foregroundColor(.orange)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Button {
                        submitCompare()
                    } label: {
                        Text("开始对比").frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .ttProminentButton()
                }
                .padding()
                .ttSolidCard()
            }
            .padding()
            .ttReadableWidth(860)
        }
        .ttPageBackground()
        .navigationTitle("调图对比")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $pickingFrom) {
            StationPickerView(title: "选择出发站") { from = $0; pickingFrom = false }
        }
        .sheet(isPresented: $pickingTo) {
            StationPickerView(title: "选择到达站") { to = $0; pickingTo = false }
        }
    }

    // 可选车次号：填了只对比这一趟，不填保持站到站对比
    private var trainCodeField: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text("车次号（可选）").foregroundColor(.secondary)
                TextField("如 G21，不填按站对比", text: $trainCodeInput)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit { submitCompare() }
                    .onChange(of: trainCodeInput) { newValue in
                        let up = OfflineData.normalizedTrainCode(newValue)
                        if up != newValue { trainCodeInput = up }
                        trainCodeMessage = nil
                    }
                    .multilineTextAlignment(.trailing)
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .ttGlassCard(cornerRadius: 12)
            if let msg = trainCodeMessage {
                Text(msg).font(.caption).foregroundColor(.orange)
            }
            let q = OfflineData.normalizedTrainCode(trainCodeInput)
            if q.count >= 2 && pack.trains(code: q).count != 1 {
                let candidates = pack.searchTrains(q, limit: 5)
                if candidates.isEmpty {
                    Text("离线包无此车次：\(q)。查不到不等于没有（临客加开不在图定包内）；点「开始对比」后可在对比结果页连 12306 补查本区间该车次。")
                        .font(.caption).foregroundColor(.secondary)
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(candidates) { train in
                            HStack(alignment: .top, spacing: 8) {
                            Button { trainCodeInput = train.code } label: {
                                HStack(spacing: 8) {
                                    Text(train.code).bold().foregroundColor(.primary)
                                    Chip(text: train.typeName, highlighted: true, typePrefix: train.prefix)
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text("\(train.fromName) → \(train.toName)")
                                            .font(.caption).foregroundColor(.secondary)
                                            .lineLimit(1)
                                        if pack.trains(code: train.code).count > 1 {
                                            Text(pack.serviceRangeText(for: train))
                                                .font(.caption2).foregroundColor(.orange)
                                                .lineLimit(1)
                                        }
                                    }
                                }
                                .padding(.vertical, 8)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            RoutingLinkChip(code: train.code, date: after, postAdjustmentOnly: true)
                            }
                        }
                    }
                }
            }
        }
    }

    private func submitCompare() {
        let q = OfflineData.normalizedTrainCode(trainCodeInput)
        if q.isEmpty {
            trainCodeMessage = nil
            onCompare(from, to, before, after, nil)
        } else if !pack.trains(code: q).isEmpty {
            trainCodeMessage = nil
            onCompare(from, to, before, after, q)
        } else {
            // 离线查不到（调图后 T/K 新字头等）也进对比结果页：页内连 12306
            // 按所选区间补查该车次，查不到如实提示，不在此拦截。
            trainCodeMessage = nil
            onCompare(from, to, before, after, q)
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
        .ttInnerCard(cornerRadius: 12)
    }

    private func stationButton(title: String, station: Station, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .center, spacing: 5) {
                HStack(spacing: 5) {
                    Circle().fill(Color.blue).frame(width: 6, height: 6)
                    Text(title).font(.caption.weight(.semibold)).foregroundColor(.secondary)
                }
                Text(station.name).font(.title2.weight(.bold)).foregroundColor(.primary)
                    .lineLimit(1).minimumScaleFactor(0.65)
                Text(station.code).font(.caption2.monospaced()).foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 78, alignment: .center)
            .padding(.horizontal, 8).padding(.vertical, 12)
            .ttInnerCard(cornerRadius: 16)
        }
        .buttonStyle(.plain)
    }
}


/// 对比结果头图：按实际担当车型显示。
/// 车型来自联网运用记录的最近担当车组（调图后有记录优先取调图后，
/// 只有调图前记录时明示日期与「调图后以开行日为准」）；介绍取该车型
/// 在车型检索中的自有介绍首段，点「车型详情」看完整介绍。
/// 查不到记录不拿通用图冒充具体车型。
struct ActualModelHeaderView: View {
    var trainCode: String
    @State private var sightings: [Sighting] = []
    @State private var loading = true
    @State private var loadFailed = false

    private var adjustmentDay: String { OfflineCache.dayText(OfflineData.shared.adjustmentDate) }
    private var latest: Sighting? {
        sightings.first { String($0.date.prefix(10)) >= adjustmentDay } ?? sightings.first
    }
    private var latestIsPostAdjustment: Bool {
        guard let latest else { return false }
        return String(latest.date.prefix(10)) >= adjustmentDay
    }

    var body: some View {
        ZStack {
            Text(trainCode)
                .font(.system(size: 72, weight: .heavy, design: .rounded))
                .italic()
                .foregroundColor(.primary.opacity(0.08))
                .lineLimit(1)
                .minimumScaleFactor(0.4)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: 128)
        .padding()
        .ttSolidCard(cornerRadius: 18)
        .task(id: trainCode) { await load() }
    }

    @ViewBuilder
    private var content: some View {
        if loading {
            HStack(spacing: 12) {
                ProgressView()
                Text("正在查 \(trainCode) 实际担当车型…")
                    .font(.subheadline).foregroundColor(.secondary)
                Spacer()
            }
        } else if let latest {
            let modelName = TrainModelData.iconModelName(forEmu: latest.emuNo)
            let model = TrainModelData.all.first { $0.name == modelName }
            HStack(alignment: .top, spacing: 14) {
                TrainModelIconView(modelName: modelName, size: 104)
                VStack(alignment: .leading, spacing: 5) {
                    Text(latestIsPostAdjustment ? "实际车型（调图后记录）" : "实际车型（最近记录）")
                        .font(.caption).foregroundColor(.secondary)
                    Text(modelName)
                        .font(.title2).bold()
                        .foregroundColor(ttModelNameColor(modelName))
                    if let model {
                        Text(model.paramLine)
                            .font(.caption).foregroundColor(.secondary)
                        Text(model.introduction.components(separatedBy: "\n\n").first ?? model.introduction)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                        NavigationLink {
                            TrainModelDetailView(model: model, emuNumber: latest.emuDisplay)
                        } label: {
                            HStack(spacing: 2) {
                                Text("车型详情（完整介绍）")
                                Image(systemName: "chevron.right").font(.caption2)
                            }
                            .font(.caption).bold()
                        }
                    } else {
                        Text("该车型参数与介绍尚未收录，不作推测。")
                            .font(.subheadline).foregroundColor(.secondary)
                    }
                    Text("担当车组 \(latest.emuDisplay) · 记录 \(latest.dateText)\(latestIsPostAdjustment ? "" : "（调图前记录，调图后实际担当以开行日为准）")")
                        .font(.caption2).foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
        } else {
            VStack(alignment: .leading, spacing: 5) {
                Text("实际车型暂无记录").font(.headline)
                Text(loadFailed
                     ? "运用记录查询失败且无本机缓存，实际担当车型未定，不拿通用图冒充；联网后重进本页再查。"
                     : "运用记录里暂无 \(trainCode) 的担当车组，实际车型未定，不拿通用图冒充；调图后以开行日实际担当为准。")
                    .font(.subheadline).foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func load() async {
        loading = true
        loadFailed = false
        do {
            sightings = try await RailService.shared.sightings(train: trainCode)
        } catch {
            if let cache = OfflineCache.loadRouting(key: "train-\(trainCode.uppercased())-post") ?? OfflineCache.loadRouting(key: "train-\(trainCode.uppercased())-pre") ?? OfflineCache.loadRouting(key: "train-\(trainCode.uppercased())") {
                sightings = cache.sightings
            } else {
                sightings = []
                loadFailed = true
            }
        }
        loading = false
    }
}

struct CompareResultsView: View {
    var from: Station
    var to: Station
    var before: Date
    var after: Date
    var trainCode: String? = nil
    var onSelectTrain: ((TrainResult, Station, Station, Date) -> Void)? = nil
    @State private var showUnchanged = false
    // 12306 补查：调图后日期在预售期内，进入对比结果页自动查本区间一次
    // （站到站补列离线未收录含 T/K；单车次只列该车次），可手动重新补查。
    @State private var liveAll: [LiveTrain] = []
    @State private var liveLoading = false
    @State private var liveMessage: String?
    @State private var liveQueriedAt: Date?
    @State private var autoQueriedKey: String? = nil
    private var supplementKey: String {
        "\(from.code)->\(to.code)|\(OfflineCache.dayText(after))|\(trainCode ?? "")"
    }
    private var showSupplement: Bool {
        OfflineData.shared.isPostAdjustment(after)
    }
    private var supplementTrains: [LiveTrain] {
        if let code = trainCode {
            return liveAll.filter { $0.code == code }
        }
        let offlineCodes = Set(afterList.map { $0.train.code })
        return liveAll.filter { !offlineCodes.contains($0.code) }
            .sorted { $0.departure < $1.departure }
    }
    private func maybeAutoSupplement() {
        guard OfflineData.shared.postAdjustmentIncomplete, showSupplement, autoQueriedKey != supplementKey else { return }
        autoQueriedKey = supplementKey
        guard TicketService.inPresaleWindow(after) else {
            liveMessage = "调图后日期不在今天起15天预售期内，未自动补查、未向12306发请求；离线对比不完整，预售期开始后再进本页可自动补查含T/K的未收录车次。"
            return
        }
        Task { await querySupplement() }
    }
    private func querySupplement() async {
        guard TicketService.inPresaleWindow(after) else {
            liveMessage = "调图后日期不在今天起15天预售期内，未向12306发请求；预售期开始后再补查。"
            return
        }
        let key = supplementKey
        let queryFrom = from, queryTo = to, queryDate = after
        liveLoading = true
        liveMessage = nil
        defer { liveLoading = false }
        do {
            let trains = try await TicketService.shared.queryTrains(date: queryDate, from: queryFrom, to: queryTo)
            guard supplementKey == key else { return }  // 区间已变，丢弃不串
            liveAll = trains
            liveQueriedAt = Date()
            if let code = trainCode, !trains.contains(where: { $0.code == code }) {
                liveMessage = "12306当次返回本区间 \(trains.count) 趟，其中没有 \(code)（可能该日不开行或不停靠本区间）。"
            } else if trainCode == nil && supplementTrains.isEmpty {
                liveMessage = "12306当次返回本区间 \(trains.count) 趟，未发现离线包未收录的车次。"
            }
        } catch {
            guard supplementKey == key else { return }
            liveMessage = "补查失败：\(error.localizedDescription) 离线对比照常显示。"
        }
    }
    @ViewBuilder
    private var supplementCard: some View {
        if showSupplement {
            LiveSupplementCard(
                title: trainCode.map { "12306补查 \($0)（调图后）" } ?? "12306补查 · 离线未收录（调图后）",
                subtitle: trainCode.map {
                    "离线包已收录调图后新图；临客加开不在图定包内。点下方按钮按所选区间 \(from.name) → \(to.name)、\(OfflineCache.dayText(after)) 连 12306 补查一次，只列 \($0) 的当次返回；若 \($0) 不停靠本区间会查不到，请回上一页改起终点再对比。时刻与余票以 12306 当次为准，无离线停站表、不补造停站。仅查询，不登录、不售票、不轮询。"
                } ?? "离线包已收录调图后新图；临客加开不在图定包内。点下方按钮按 \(from.name) → \(to.name)、\(OfflineCache.dayText(after)) 连 12306 补查本区间一次（含 T/K），下方只列离线未收录车次，以 12306 当次为准。仅查询，不登录、不售票、不轮询。",
                loading: liveLoading,
                message: liveMessage,
                queriedAt: liveQueriedAt,
                liveTrains: supplementTrains,
                emptyText: trainCode.map {
                    "12306 当次在本区间没有返回 \($0)；查不到不等于全网取消，请核对起终点，或以 12306 和车站公告为准。"
                } ?? "12306 当次本区间车次均已在离线包中，或当次无返回；实际以 12306 和车站公告为准。",
                inPresale: TicketService.inPresaleWindow(after),
                date: after,
                buttonTitle: liveQueriedAt == nil ? "连12306补查本区间" : "重新补查",
                onQuery: { Task { await querySupplement() } })
        }
    }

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
        // 同一车次号可有多版，禁止用车次号作唯一键；按同号候选逐趟配对。
        var unmatchedAfter = afterList
        var removedPool: [TrainResult] = []
        for old in beforeList {
            let candidates = unmatchedAfter.indices.filter { unmatchedAfter[$0].train.code == old.train.code }
            guard let matchIdx = candidates.min(by: { a, b in
                let x = unmatchedAfter[a], y = unmatchedAfter[b]
                let xRoute = (x.train.fromName == old.train.fromName && x.train.toName == old.train.toName) ? 0 : 1
                let yRoute = (y.train.fromName == old.train.fromName && y.train.toName == old.train.toName) ? 0 : 1
                if xRoute != yRoute { return xRoute < yRoute }
                return abs(x.departMin - old.departMin) + abs(x.arriveMin - old.arriveMin)
                    < abs(y.departMin - old.departMin) + abs(y.arriveMin - old.arriveMin)
            }) else {
                removedPool.append(old)
                continue
            }
            let r = unmatchedAfter.remove(at: matchIdx)
            if old.departMin != r.departMin || old.arriveMin != r.arriveMin
                || old.train.fromName != r.train.fromName || old.train.toName != r.train.toName
                || old.train.stops != r.train.stops {
                g.changed.append((old, r))
            } else {
                g.unchanged.append(r)
            }
        }
        let addedPool = unmatchedAfter
        // 疑似改号配对：始发终到相同、本站发到时刻相近（各差 <=30 分），
        // 按时刻差最小贪心配对；只是推测，界面注明疑似。
        var usedAdded = Set<String>()
        for old in removedPool {
            let match = addedPool
                .filter { !usedAdded.contains($0.train.id)
                    && $0.train.fromName == old.train.fromName
                    && $0.train.toName == old.train.toName
                    && abs($0.departMin - old.departMin) <= 30
                    && abs($0.arriveMin - old.arriveMin) <= 30 }
                .min { abs($0.departMin - old.departMin) + abs($0.arriveMin - old.arriveMin)
                     < abs($1.departMin - old.departMin) + abs($1.arriveMin - old.arriveMin) }
            if let match {
                usedAdded.insert(match.train.id)
                g.renumbered.append((old, match))
            } else {
                g.removed.append(old)
            }
        }
        g.added = addedPool.filter { !usedAdded.contains($0.train.id) }
        return g
    }

    var body: some View {
        if let code = trainCode {
            singleTrainBody(code: code)
        } else {
            stationBody
        }
    }

    // 单车次调图对比：在最新包内按两个日期取实际开行版本。
    // 同号多版（如 G1）分别显示，某日不开行不拿另一版冒充。
    // 版式按用户 2026-12-19 对比结果效果图：头图横幅 + 时间线主卡 + 版本卡 +
    // 开行对比卡 + 结论卡 + 橙色数据提示 + 交路卡 + 余票卡；不用蓝色主题，
    // 中性系统色 + 车次类型色（G 金黄）+ 开行绿 / 提示橙。
    @ViewBuilder
    private func singleTrainBody(code: String) -> some View {
        let pack = OfflineData.shared
        let variants = pack.trains(code: code)
        let oldTrain = pack.train(code: code, on: before)
        let newTrain = pack.train(code: code, on: after)
        ScrollView {
            VStack(spacing: 12) {
                if !variants.isEmpty {
                    let shown = newTrain ?? oldTrain ?? variants[0]
                    // 版式按用户对比结果效果图（只改排版不改色，中性系统色+类型色）：
                    // 顶部卡左右双栏调图前/调图后 → 交路详情卡 → 结论卡 →
                    // 数据提示/12306补查 → 实际车型头图/版本/开行对比/交路/余票。
                    // 主卡：车次号胶囊 + 类型 + 区段，调图前/后时间线
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 8) {
                            Text(code)
                                .font(.headline).bold()
                                .foregroundColor(TrainTypeColor.textColor(forPrefix: shown.prefix))
                                .padding(.horizontal, 14).padding(.vertical, 6)
                                .background(TrainTypeColor.color(forPrefix: shown.prefix), in: Capsule())
                                .overlay {
                                    if shown.prefix == "C" {
                                        Capsule().stroke(Color.secondary.opacity(0.6), lineWidth: 1)
                                    }
                                }
                            Chip(text: shown.typeName, highlighted: true, typePrefix: shown.prefix)
                            Spacer()
                            Text(headerRouteText(oldTrain: oldTrain, newTrain: newTrain, fallback: shown))
                                .font(.caption).foregroundColor(.secondary)
                                .multilineTextAlignment(.trailing)
                        }
                        HStack(alignment: .top, spacing: 10) {
                            compareDualColumn(label: "调图前", date: before, train: oldTrain, pack: pack)
                            VStack(spacing: 4) {
                                Spacer(minLength: 28)
                                Image(systemName: "arrow.right")
                                    .font(.headline).foregroundColor(.secondary)
                                Spacer(minLength: 0)
                            }
                            compareDualColumn(label: "调图后", date: after, train: newTrain, pack: pack)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .ttSolidCard(cornerRadius: 18)
                    // 交路详情卡：调图前/调图后两行（日期范围、起终点横线、车次·历时、走行线路）
                    VStack(alignment: .leading, spacing: 12) {
                        Text("交路详情").font(.headline)
                        compareRouteDetailRow(label: "调图前", date: before, train: oldTrain, pack: pack)
                        Divider()
                        compareRouteDetailRow(label: "调图后", date: after, train: newTrain, pack: pack)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .ttSolidCard(cornerRadius: 18)
                    // 结论卡（紧跟交路详情）
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "info.circle.fill")
                            .foregroundColor(.primary)
                        Text(singleConclusion(oldTrain: oldTrain, newTrain: newTrain))
                            .font(.subheadline).bold()
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .ttSolidCard(cornerRadius: 18)
                    if pack.isPostAdjustment(before) || !pack.isPostAdjustment(after) {
                        compareWarningCard("日期提醒：当前两个日期没有跨过 2026-12-28 调图日，上面只能比较所选日期，不能代表调图前后。")
                    }
                    if pack.postAdjustmentIncomplete && pack.isPostAdjustment(after) {
                        compareWarningCard("数据提示：上游完整包尚未发布，12 月 28 日包内仅 3,058 趟（官方图定 12,418 列，所选调图后日期包内 \(pack.runningCount(on: after)) 趟），T/K 新字头等大量车次尚未收录；本页结论只对已收录数据成立，实际以 12306 和车站公告为准。")
                    }
                    supplementCard
                    // 实际车型头图（信息保留，排在结论与补查之后）
                    ActualModelHeaderView(trainCode: code)
                    // 版本卡
                    if variants.count > 1 {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                Image(systemName: "tram.fill")
                                    .foregroundColor(.primary)
                                Text("\(code) 在离线包中有 \(variants.count) 版：")
                                    .font(.headline)
                            }
                            ForEach(variants) { variant in
                                HStack(alignment: .top, spacing: 8) {
                                Button {
                                    if let result = pack.fullResult(for: variant),
                                       let f = pack.station(named: variant.fromName),
                                       let t = pack.station(named: variant.toName) {
                                        onSelectTrain?(result, f, t,
                                                       pack.runs(variant, on: after) ? after : before)
                                    }
                                } label: {
                                    HStack(spacing: 8) {
                                        Text("\(variant.fromName) → \(variant.toName)")
                                            .foregroundColor(.primary)
                                        Text("·").foregroundColor(.secondary)
                                        Text(pack.serviceRangeText(for: variant))
                                            .foregroundColor(.secondary)
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption).foregroundColor(.secondary)
                                    }
                                    .font(.subheadline)
                                    .padding(.horizontal, 14).padding(.vertical, 10)
                                    .ttInnerCard(cornerRadius: 12)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                RoutingLinkChip(code: code,
                                                date: pack.runs(variant, on: after) ? after : before,
                                                postAdjustmentOnly: pack.runs(variant, on: after))
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .ttSolidCard(cornerRadius: 18)
                    }
                    // 开行对比卡
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Image(systemName: "calendar")
                            Text("调图前后对比").font(.headline)
                        }
                        singleDayRow(title: "调图前", date: before, train: oldTrain, pack: pack)
                        singleDayRow(title: "调图后", date: after, train: newTrain, pack: pack)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .ttSolidCard(cornerRadius: 18)
                    if newTrain == nil, let oldTrain {
                        VStack(alignment: .leading, spacing: 8) {
                            renumberSection(train: oldTrain)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .ttSolidCard(cornerRadius: 18)
                    }
                    // 交路卡：调图后有车看调图后车次交路；无车且有疑似改号看候选；
                    // 无候选看调图前车次交路并注明。交路是联网运用记录，非未来图定保证。
                    VStack(alignment: .leading, spacing: 8) {
                        if newTrain != nil {
                            RoutingSectionView(trainCode: code, title: "调图后交路", date: after, postAdjustmentOnly: true)
                        } else if let oldTrain,
                                  let cand = pack.renumberCandidates(for: oldTrain, before: before, after: after).first {
                            RoutingSectionView(trainCode: cand.train.code, title: "调图后交路（疑似改号 \(cand.train.code)）", date: after, postAdjustmentOnly: true)
                        } else {
                            RoutingSectionView(trainCode: code, title: "调图前交路（调图后无此车次记录）", date: before)
                        }
                        Text("交路来自联网运用记录（最近担当车组与担当顺序），调图后实际担当以开行日为准。")
                            .font(.caption2).foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .ttSolidCard(cornerRadius: 18)
                    if let newTrain, let r = pack.fullResult(for: newTrain),
                       let f = pack.station(named: newTrain.fromName),
                       let t = pack.station(named: newTrain.toName) {
                        TicketSectionView(code: code, from: f, to: t, date: after,
                                          departText: fmtMin(r.departMin))
                        if let onSelectTrain {
                            Button("查看全部停站时刻") {
                                onSelectTrain(r, f, t, after)
                            }
                            .ttGlassButton()
                        }
                    }
                } else {
                    VStack(spacing: 8) {
                        Text("离线包无此车次：\(code)").bold()
                        Text("数据包 \(pack.feedVersion)（覆盖 \(pack.feedStartText) 至 \(pack.feedEndText)）。查不到不等于现实中没有这趟车（临客加开不在图定包内）；下方可连 12306 按所选区间补查该车次。")
                            .font(.caption).foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(16)
                    .ttSolidCard(cornerRadius: 18)
                    supplementCard
                    HStack(spacing: 8) {
                        Text("也可直接查 \(code) 调图后交路（只认调图后运用记录）")
                            .font(.caption2).foregroundColor(.secondary)
                        Spacer()
                        RoutingLinkChip(code: code, date: after, postAdjustmentOnly: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .ttSolidCard(cornerRadius: 18)
                }
            }
            .padding()
            .ttReadableWidth(980)
        }
        .ttPageBackground()
        .onAppear { maybeAutoSupplement() }
        .navigationTitle("对比结果")
        .navigationBarTitleDisplayMode(.inline)
    }

    // 顶部卡双栏一栏：调图前/调图后（日期、发站时刻、到站时刻、历时胶囊）
    @ViewBuilder
    private func compareDualColumn(label: String, date: Date, train: OfflineTrain?, pack: OfflineData) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label).font(.subheadline).bold().foregroundColor(.secondary)
            Text(OfflineCache.dayText(date)).font(.caption).foregroundColor(.secondary)
            if let train, let r = pack.fullResult(for: train) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(fmtMin(r.departMin)).font(.title2.weight(.bold)).monospacedDigit()
                    Text("\(train.fromName) 发").font(.caption).foregroundColor(.secondary).lineLimit(1)
                }
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        Text(fmtMin(r.arriveMin)).font(.title2.weight(.bold)).monospacedDigit()
                        let dl = dayLabel(r.arriveMin)
                        if !dl.isEmpty {
                            Text(dl).font(.caption2).foregroundColor(.orange)
                        }
                    }
                    Text("\(train.toName) 到").font(.caption).foregroundColor(.secondary).lineLimit(1)
                }
                Text("历时 \(fmtDuration(r.durationMin))")
                    .font(.caption).bold()
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Color.primary.opacity(0.08), in: Capsule())
            } else {
                Text("该日无 \(trainCode ?? "") 开行记录")
                    .font(.subheadline).foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                if pack.isPostAdjustment(date) {
                    Text("查不到不等于取消（临客/停运以公告为准），见下方 12306 补查。")
                        .font(.caption2).foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // 交路详情一行：日期范围、起终点横线、车次·历时、走行线路
    @ViewBuilder
    private func compareRouteDetailRow(label: String, date: Date, train: OfflineTrain?, pack: OfflineData) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(label).font(.subheadline).bold()
                Text(train.map { pack.serviceRangeText(for: $0) } ?? OfflineCache.dayText(date))
                    .font(.caption).foregroundColor(.secondary)
                Spacer()
            }
            if let train, let r = pack.fullResult(for: train) {
                HStack(spacing: 8) {
                    Text(train.fromName).bold().lineLimit(1)
                    Rectangle().fill(Color.secondary.opacity(0.35)).frame(height: 1)
                    Image(systemName: "arrow.right").font(.caption2).foregroundColor(.secondary)
                    Text(train.toName).bold().lineLimit(1)
                }
                Text("\(train.code) · 历时 \(fmtDuration(r.durationMin)) · \(fmtMin(r.departMin)) 发 → \(fmtMin(r.arriveMin))\(dayLabel(r.arriveMin)) 到")
                    .font(.caption).foregroundColor(.secondary)
                Text("走行线路：\(routeText(train, pack: pack))")
                    .font(.caption2).foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("该日无开行记录（查不到不等于取消，临客/停运以公告为准）。")
                    .font(.caption).foregroundColor(.orange)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func compareTimelineRow(label: String, sublabel: String?,
                                    content: String,
                                    contentColor: Color = .primary) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(Color.primary.opacity(0.55))
                .frame(width: 10, height: 10)
                .padding(.top, 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.subheadline).bold()
                if let sublabel {
                    Text(sublabel).font(.caption2).foregroundColor(.secondary)
                }
            }
            .frame(width: 86, alignment: .leading)
            Text(content)
                .font(.subheadline)
                .foregroundColor(contentColor)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func compareWarningCard(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundColor(.orange)
            Text(text)
                .font(.caption)
                .foregroundColor(.orange)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.orange.opacity(0.14),
                    in: RoundedRectangle(cornerRadius: 18))
    }

    private func headerRouteText(oldTrain: OfflineTrain?, newTrain: OfflineTrain?, fallback: OfflineTrain) -> String {
        if let oldTrain, let newTrain,
           oldTrain.fromName != newTrain.fromName || oldTrain.toName != newTrain.toName {
            return "\(oldTrain.fromName) → \(oldTrain.toName) / \(newTrain.fromName) → \(newTrain.toName)"
        }
        return "\(fallback.fromName) → \(fallback.toName)"
    }

    private func singleConclusion(oldTrain: OfflineTrain?, newTrain: OfflineTrain?) -> String {
        switch (oldTrain, newTrain) {
        case (nil, .some):
            return "结论：调图前所选日期无此车次记录，调图后所选日期有开行记录。"
        case (.some, nil):
            return "结论：调图后所选日期无此车次记录（可能改号、改时刻或尚未收录，见下）。"
        case let (.some(o), .some(n)):
            if o.id == n.id {
                return "结论：两个日期为同一版，区段、时刻与停站未变。"
            }
            if o.fromName != n.fromName || o.toName != n.toName {
                return "结论：调图后区段已变更（\(o.fromName) → \(o.toName) 改为 \(n.fromName) → \(n.toName)），时刻与停站见上。"
            }
            if o.stops == n.stops {
                return "结论：区段、时刻与停站未变。"
            }
            return "结论：调图后时刻或停站已变更（见上两版走行线路）。"
        case (nil, nil):
            return "结论：两个所选日期都无此车次开行记录。"
        }
    }

    // 调图后无此车次记录时：在同一最新包内找疑似改号候选，无候选如实说
    @ViewBuilder
    private func renumberSection(train: OfflineTrain) -> some View {
        let candidates = OfflineData.shared.renumberCandidates(
            for: train, before: before, after: after)
        if candidates.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("未找到疑似改号").font(.subheadline).bold().foregroundColor(.purple)
                Text("已收录数据里没有始发终到相同、发到时刻相近的新增车次。不能据此断定 \(train.code) 已取消，实际以 12306 和车站公告为准。")
                    .font(.caption).foregroundColor(.secondary)
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text("调图后改成什么车次号？").font(.subheadline).bold().foregroundColor(.purple)
                ForEach(candidates) { cand in
                    HStack(alignment: .top, spacing: 8) {
                    Button {
                        if let result = OfflineData.shared.fullResult(for: cand.train),
                           let f = OfflineData.shared.station(named: cand.train.fromName),
                           let t = OfflineData.shared.station(named: cand.train.toName) {
                            onSelectTrain?(result, f, t, after)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) {
                                Text("疑似改号为 \(cand.train.code)").bold().foregroundColor(.primary)
                                Chip(text: cand.train.typeName, highlighted: true, typePrefix: cand.train.prefix)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            Text("依据：\(cand.basisText)（仅为推测，点看详情）")
                                .font(.caption).foregroundColor(.secondary)
                                .multilineTextAlignment(.leading)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    RoutingLinkChip(code: cand.train.code, date: after, postAdjustmentOnly: true)
                    }
                }
            }
        }
    }

    private func singleDayRow(title: String, date: Date, train: OfflineTrain?, pack: OfflineData) -> some View {
        let inPack = pack.dayOffset(for: date) != nil
        let runs = train.map { pack.runs($0, on: date) } ?? false
        let status = train == nil ? "无此车次" : (!inPack ? "超出数据包覆盖期" : (runs ? "开行" : "不开行"))
        let statusColor: Color = train == nil || !runs ? .red : (inPack ? .green : .orange)
        return HStack(spacing: 8) {
            Text(title).foregroundColor(.secondary)
            Text(OfflineCache.dayText(date))
            Spacer()
            Text(status)
                .font(.caption).bold()
                .foregroundColor(statusColor)
                .padding(.horizontal, 12).padding(.vertical, 5)
                .background(statusColor.opacity(0.16), in: Capsule())
        }
        .font(.subheadline)
        .padding(.horizontal, 14).padding(.vertical, 10)
        .ttInnerCard(cornerRadius: 12)
    }

    private var stationBody: some View {
        let g = groups()
        return ScrollView {
            VStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(from.name) → \(to.name)").font(.headline)
                    Text("调图前 \(OfflineCache.dayText(before)) 共 \(beforeList.count) 趟 · 调图后 \(OfflineCache.dayText(after)) 共 \(afterList.count) 趟")
                        .font(.caption).foregroundColor(.secondary)
                    Text("包内记录：新增 \(g.added.count) · 调图后无记录 \(g.removed.count) · 时刻变更 \(g.changed.count) · 疑似改号 \(g.renumbered.count) · 未变化 \(g.unchanged.count)")
                        .font(.caption).bold()
                    Text("同一数据包 \(OfflineData.shared.feedVersion) 内按两个日期对比。点车次行看调图后交路。")
                        .font(.caption2).foregroundColor(.secondary)
                    if OfflineData.shared.isPostAdjustment(before) || !OfflineData.shared.isPostAdjustment(after) {
                        Text("日期提醒：当前两个日期没有跨过 2026-12-28 调图日，结果不能代表调图前后。")
                            .font(.caption).foregroundColor(.orange)
                    }
                    if OfflineData.shared.postAdjustmentIncomplete && OfflineData.shared.isPostAdjustment(after) {
                        Text("数据残缺：上游完整包尚未发布，12 月 28 日包内仅 3,058 趟（官方图定 12,418 列，所选调图后日期包内 \(OfflineData.shared.runningCount(on: after)) 趟），T/K 新字头等大量车次尚未收录；“调图后无记录”不等于取消，新增/取消统计不完整。下方 12306 补查可补列本区间离线未收录车次。")
                            .font(.caption).foregroundColor(.orange)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .ttSolidCard()

                supplementCard

                if !g.added.isEmpty {
                    sectionCard(title: "新增车次（调图后开行）", color: .green) {
                        ForEach(g.added) { trainLine($0, pack: OfflineData.shared, routing: true) }
                    }
                }
                if !g.removed.isEmpty {
                    sectionCard(title: "调图后无记录（不等于取消）", color: .red) {
                        ForEach(g.removed) { trainLine($0, pack: OfflineData.shared, routing: true, routingDate: before, postAdjustmentOnly: false) }
                    }
                }
                if !g.changed.isEmpty {
                    sectionCard(title: "时刻变更", color: .orange) {
                        ForEach(Array(g.changed.enumerated()), id: \.offset) { _, pair in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 8) {
                                    Text(pair.new.train.code).bold()
                                    Chip(text: pair.new.train.typeName, highlighted: true, typePrefix: pair.new.train.prefix)
                                    Spacer()
                                    RoutingLinkChip(code: pair.new.train.code, date: after, postAdjustmentOnly: true)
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
                            HStack(alignment: .top, spacing: 8) {
                            Button {
                                onSelectTrain?(pair.new, from, to, after)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 8) {
                                        Text("疑似改号为 \(pair.new.train.code)（原 \(pair.old.train.code)）").bold()
                                            .foregroundColor(.primary)
                                        Chip(text: pair.new.train.typeName, highlighted: true, typePrefix: pair.new.train.prefix)
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption).foregroundColor(.secondary)
                                    }
                                    Text("依据：始发终到相同（\(pair.new.train.fromName) → \(pair.new.train.toName)）· 本站 \(fmtMin(pair.old.departMin))→\(fmtMin(pair.old.arriveMin)) 改为 \(fmtMin(pair.new.departMin))→\(fmtMin(pair.new.arriveMin))（仅为推测，点看详情）")
                                        .font(.caption).foregroundColor(.secondary)
                                        .multilineTextAlignment(.leading)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            RoutingLinkChip(code: pair.new.train.code, date: after, postAdjustmentOnly: true)
                            }
                        }
                    }
                }
                if beforeList.isEmpty && afterList.isEmpty {
                    sameCityCompareSection
                }
                sectionCard(title: "未变化 \(g.unchanged.count) 趟", color: .secondary) {
                    Button(showUnchanged ? "收起" : "展开查看") { showUnchanged.toggle() }
                        .ttGlassButton()
                    if showUnchanged {
                        ForEach(g.unchanged) { trainLine($0, pack: OfflineData.shared, routing: true) }
                    }
                }
            }
            .padding()
            .ttReadableWidth(980)
        }
        .ttPageBackground()
        .onAppear { maybeAutoSupplement() }
        .navigationTitle("对比结果")
        .navigationBarTitleDisplayMode(.inline)
    }

    // 站到站两日期都无车时：同城其他站替代（实际发到站逐趟标明，可点进详情）
    @ViewBuilder
    private var sameCityCompareSection: some View {
        let afterAlts = OfflineData.shared.sameCityAlternatives(from: from, to: to, date: after)
        let useAfter = !afterAlts.isEmpty
        let alts = useAfter ? afterAlts
            : OfflineData.shared.sameCityAlternatives(from: from, to: to, date: before)
        let altDate = useAfter ? after : before
        if !alts.isEmpty {
            sectionCard(title: "同城其他站有车（\(OfflineCache.dayText(altDate))）", color: .blue) {
                Text("\(from.name) → \(to.name) 两日期都无直达。按站名城市前缀推断同城站组合，每趟实际出发/到达站见卡片，请确认车站再出行。")
                    .font(.caption2).foregroundColor(.secondary)
                ForEach(alts) { alt in
                    HStack(alignment: .top, spacing: 8) {
                        Button {
                            onSelectTrain?(alt.result, alt.from, alt.to, altDate)
                        } label: {
                            TrainRowView(result: alt.result, fromName: alt.from.name, toName: alt.to.name)
                        }
                        .buttonStyle(.plain)
                        RoutingLinkChip(code: alt.result.train.code, date: altDate)
                    }
                }
            }
        } else {
            Text("同城其他站组合在两日期也没有直达车次（离线时刻表）。")
                .font(.caption).foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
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

    /// 走行线路：全程停站顺序（离线包图定停站）
    private func routeText(_ train: OfflineTrain, pack: OfflineData = OfflineData.shared) -> String {
        let names = train.stops.map { pack.stationName($0.stationIdx) }
        return names.isEmpty ? "\(train.fromName) → \(train.toName)" : names.joined(separator: " → ")
    }

    private func trainLine(_ r: TrainResult, pack: OfflineData, routing: Bool,
                           routingDate: Date? = nil, postAdjustmentOnly: Bool = true) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Text(r.train.code).bold()
                Chip(text: r.train.typeName, highlighted: true, typePrefix: r.train.prefix)
                Spacer()
                Text("\(fmtMin(r.departMin)) → \(fmtMin(r.arriveMin))\(dayLabel(r.arriveMin)) · \(fmtDuration(r.durationMin))")
                    .font(.caption).foregroundColor(.secondary)
                if routing {
                    RoutingLinkChip(code: r.train.code, date: routingDate ?? after,
                                    postAdjustmentOnly: postAdjustmentOnly)
                }
            }
            Text("走行：\(routeText(r.train, pack: pack))")
                .font(.caption2).foregroundColor(.secondary)
                .lineLimit(2)
        }
    }
}

// MARK: - 车站大屏（出发/到达/通过不停车，离线图定+推导；已过灰显）
struct StationBoardView: View {
    var initialStation: Station
    @State private var station: Station
    enum BoardMode: String, CaseIterable { case departures, arrivals, passing }
    @State private var mode: BoardMode = .departures
    private var departures: Bool { mode == .departures }
    @State private var date = Date()
    @State private var picking = false
    @State private var keyword = ""
    @State private var nowTick = Date()
    @Environment(\.scenePhase) private var scenePhase
    // 调图后大屏 12306 补查：12306 只能按区间查，选对端站后补列本区间未收录
    @State private var supplementOther: Station? = nil
    @State private var pickingOther = false
    @State private var boardLive: [LiveTrain] = []
    @State private var boardLiveLoading = false
    @State private var boardLiveMessage: String?
    @State private var boardLiveQueriedAt: Date? = nil

    init(initialStation: Station) {
        self.initialStation = initialStation
        _station = State(initialValue: initialStation)
    }
    private var entries: [OfflineData.StationBoardEntry] {
        let all = OfflineData.shared.stationBoard(station: station, date: date, departures: departures)
        let q = keyword.trimmingCharacters(in: .whitespaces).uppercased()
        return q.isEmpty ? all : all.filter { $0.train.code.contains(q) }
    }
    private var passingEntries: [OfflineData.PassingBoardEntry] {
        let all = OfflineData.shared.stationPassingBoard(station: station, date: date)
        let q = keyword.trimmingCharacters(in: .whitespaces).uppercased()
        return q.isEmpty ? all : all.filter { $0.train.code.contains(q) }
    }
    private func isPast(mins: Int) -> Bool {
        let cal = Calendar.current
        if cal.isDate(date, inSameDayAs: nowTick) {
            let now = cal.component(.hour, from: nowTick) * 60 + cal.component(.minute, from: nowTick)
            return mins < 1440 && mins % 1440 < now
        }
        return cal.startOfDay(for: date) < cal.startOfDay(for: nowTick)
    }
    private func isPast(_ e: OfflineData.StationBoardEntry) -> Bool {
        isPast(mins: departures ? e.stop.departMin : e.stop.arriveMin)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Button { picking = true } label: {
                    HStack(spacing: 8) {
                        Text(station.name + "站").font(.system(size: 30, weight: .bold, design: .rounded))
                            .foregroundColor(.primary)
                        Image(systemName: "chevron.down").foregroundColor(.blue)
                        Spacer()
                        DatePicker("", selection: $date, displayedComponents: .date).labelsHidden()
                    }
                }
                .buttonStyle(.plain)
                Text("以下为离线图定时刻，仅供参考，请以车站公告为准。候车室/检票口离线数据未收录。")
                    .font(.caption).foregroundColor(.secondary)
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                    TextField("输入车次查询", text: $keyword)
                        .textInputAutocapitalization(.characters).autocorrectionDisabled()
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                .ttInnerCard(cornerRadius: 14)
                Picker("", selection: $mode) {
                    Text("出发大屏").tag(BoardMode.departures)
                    Text("到达大屏").tag(BoardMode.arrivals)
                    Text("通过大屏").tag(BoardMode.passing)
                }
                .pickerStyle(.segmented)

                if mode == .passing {
                    Text("通过不停车为离线推导：本站夹在该车相邻两停站之间，且同区间多趟同类车次停靠本站。通过时刻按同区间停站车次的相对位置推算，标「预估」，不是图定通过时刻，可能漏列或有偏差，请以车站公告为准。")
                        .font(.caption).foregroundColor(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                    let plist = passingEntries
                    let pupcoming = plist.filter { !isPast(mins: $0.estimatedMin) }
                    let ppast = plist.filter { isPast(mins: $0.estimatedMin) }
                    passingCard(title: "即将通过（不停车）· \(pupcoming.count) 趟", rows: pupcoming, past: false)
                    if !ppast.isEmpty {
                        passingCard(title: "以下为已通过车次 · \(ppast.count) 趟", rows: ppast, past: true)
                    }
                    if plist.isEmpty {
                        Text("该站所选日期没有推导出的通过不停车车次（可能该日无车经本站通过，或证据不足未列出，不等于没有）。")
                            .font(.caption).foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding().ttSolidCard()
                    }
                } else {
                if OfflineData.shared.isPostAdjustment(date) {
                    boardSupplementCard
                }

                let list = entries
                let upcoming = list.filter { !isPast($0) }
                let past = list.filter { isPast($0) }
                boardCard(title: departures ? "即将出发 · \(upcoming.count) 趟" : "即将到达 · \(upcoming.count) 趟",
                          rows: upcoming, past: false)
                if !past.isEmpty {
                    boardCard(title: departures ? "以下为已出发车次 · \(past.count) 趟" : "以下为已到达车次 · \(past.count) 趟",
                              rows: past, past: true)
                }
                if list.isEmpty {
                    Text("该站所选日期在离线时刻表中没有\(departures ? "出发" : "到达")车次（可能该日不开行，或调图后数据尚未补齐）。")
                        .font(.caption).foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding().ttSolidCard()
                }
                }
            }
            .padding()
            .ttReadableWidth(980)
        }
        .ttPageBackground()
        .navigationTitle("车站大屏")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $picking) {
            StationPickerView(title: "选择车站") { station = $0; picking = false }
        }
        .sheet(isPresented: $pickingOther) {
            StationPickerView(title: "选择对端站") { supplementOther = $0; pickingOther = false }
        }
        .onChange(of: station) { _ in clearBoardLive() }
        .onChange(of: date) { _ in clearBoardLive() }
        .onChange(of: mode) { _ in clearBoardLive() }
        .onChange(of: supplementOther) { _ in clearBoardLive() }
        .onAppear { nowTick = Date() }
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { nowTick = $0 }
        .onChange(of: scenePhase) { phase in
            if phase == .active && Calendar.current.startOfDay(for: date) < Calendar.current.startOfDay(for: Date()) {
                date = Date()
            }
        }
    }

    private func clearBoardLive() {
        boardLive = []
        boardLiveMessage = nil
        boardLiveQueriedAt = nil
        boardLiveLoading = false
    }

    private var boardSupplementMissing: [LiveTrain] {
        let offlineCodes = Set(OfflineData.shared.stationBoard(station: station, date: date, departures: departures).map { $0.train.code })
        return boardLive.filter { !offlineCodes.contains($0.code) }
            .sorted { $0.departure < $1.departure }
    }

    @ViewBuilder
    private var boardSupplementCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("离线包已收录调图后新图（含 T/K）。12306 只能按区间查询，选一个对端站可补查本区间临客等离线未收录车次；候车室/检票口仍未收录，显示 --/--。")
                .font(.caption).foregroundColor(.orange)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                pickingOther = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "mappin.and.ellipse").foregroundColor(.blue)
                    Text(supplementOther.map { "对端站：\($0.name)" } ?? "选择对端站（补查区间）")
                        .foregroundColor(.primary)
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption).foregroundColor(.secondary)
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                .ttInnerCard(cornerRadius: 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            LiveSupplementCard(
                title: "12306补查 · 本站相关区间",
                subtitle: supplementOther.map {
                    departures
                        ? "按 \(station.name) → \($0.name)、\(OfflineCache.dayText(date)) 连 12306 查本区间一次，只列本站出发大屏离线未收录车次（含 T/K），以 12306 当次为准。换站/日期/方向/对端站后需重新补查，不串区间。仅查询，不登录、不售票、不轮询。"
                        : "按 \($0.name) → \(station.name)、\(OfflineCache.dayText(date)) 连 12306 查本区间一次，只列本站到达大屏离线未收录车次（含 T/K），以 12306 当次为准。换站/日期/方向/对端站后需重新补查，不串区间。仅查询，不登录、不售票、不轮询。"
                } ?? "先选对端站，再连 12306 补查本区间离线未收录车次（含 T/K）。仅查询，不登录、不售票、不轮询。",
                loading: boardLiveLoading,
                message: boardLiveMessage,
                queriedAt: boardLiveQueriedAt,
                liveTrains: boardSupplementMissing,
                emptyText: "12306 当次本区间车次均已在本站离线大屏中，或当次无返回；实际以 12306 和车站公告为准。",
                inPresale: TicketService.inPresaleWindow(date),
                queryEnabled: supplementOther != nil,
                date: date,
                buttonTitle: boardLiveQueriedAt == nil ? "连12306补查本区间" : "重新补查",
                onQuery: { Task { await queryBoardLive() } })
        }
    }

    private func queryBoardLive() async {
        guard let other = supplementOther else {
            boardLiveMessage = "先选择对端站，再补查本区间。"
            return
        }
        guard TicketService.inPresaleWindow(date) else {
            boardLiveMessage = "所选日期不在今天起15天预售期内，未向12306发请求；预售期开始后再补查。"
            return
        }
        let queryFrom = departures ? station : other
        let queryTo = departures ? other : station
        let queryDate = date
        let key = "\(queryFrom.code)->\(queryTo.code)|\(OfflineCache.dayText(queryDate))|\(departures)"
        boardLiveLoading = true
        boardLiveMessage = nil
        defer { boardLiveLoading = false }
        do {
            let trains = try await TicketService.shared.queryTrains(date: queryDate, from: queryFrom, to: queryTo)
            let nowFrom = departures ? station : (supplementOther ?? other)
            let nowTo = departures ? (supplementOther ?? other) : station
            let nowKey = "\(nowFrom.code)->\(nowTo.code)|\(OfflineCache.dayText(date))|\(departures)"
            guard nowKey == key else { return }  // 区间已变，丢弃不串
            boardLive = trains
            boardLiveQueriedAt = Date()
            if boardSupplementMissing.isEmpty {
                boardLiveMessage = "12306当次返回本区间 \(trains.count) 趟，未发现本站大屏离线未收录的车次。"
            }
        } catch {
            boardLiveMessage = "补查失败：\(error.localizedDescription) 离线大屏照常显示。"
        }
    }

    private func boardCard(title: String, rows: [OfflineData.StationBoardEntry], past: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundColor(.secondary)
                .padding(.bottom, 8)
            HStack(spacing: 6) {
                Text("车次").frame(width: 62, alignment: .leading)
                Text(departures ? "终到" : "始发").frame(maxWidth: .infinity, alignment: .leading)
                Text(departures ? "发时" : "到时").frame(width: 50, alignment: .trailing)
                Text("候车室/检票口").frame(width: 58, alignment: .trailing)
                    .lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.trailing)
                Text("交路").frame(width: 58, alignment: .trailing)
            }
            .font(.caption.weight(.semibold)).foregroundColor(.secondary)
            .padding(.vertical, 6)
            ForEach(rows) { e in
                Divider()
                HStack(spacing: 6) {
                    Text(e.train.code).font(.body.weight(.bold)).monospacedDigit()
                        .foregroundColor(past ? .secondary : .blue)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .frame(width: 62, alignment: .leading)
                    Text(departures ? e.train.toName : e.train.fromName)
                        .lineLimit(2).minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(fmtMin(departures ? e.stop.departMin : e.stop.arriveMin)
                         + dayLabel(departures ? e.stop.departMin : e.stop.arriveMin))
                        .monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
                        .frame(width: 50, alignment: .trailing)
                    Text("--/--").foregroundColor(.secondary)
                        .frame(width: 58, alignment: .trailing)
                    RoutingLinkChip(code: e.train.code, date: date)
                        .frame(width: 58, alignment: .trailing)
                }
                .padding(.vertical, 10)
                .opacity(past ? 0.45 : 1)
            }
        }
        .padding()
        .ttSolidCard()
    }

    private func passingCard(title: String, rows: [OfflineData.PassingBoardEntry], past: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundColor(.secondary)
                .padding(.bottom, 8)
            HStack(spacing: 6) {
                Text("车次").frame(width: 62, alignment: .leading)
                Text("始发 → 终到（前后停站）").frame(maxWidth: .infinity, alignment: .leading)
                    .lineLimit(2).minimumScaleFactor(0.8)
                Text("通过预估").frame(width: 62, alignment: .trailing)
                Text("交路").frame(width: 58, alignment: .trailing)
            }
            .font(.caption.weight(.semibold)).foregroundColor(.secondary)
            .padding(.vertical, 6)
            ForEach(rows) { e in
                Divider()
                HStack(spacing: 6) {
                    Text(e.train.code).font(.body.weight(.bold)).monospacedDigit()
                        .foregroundColor(past ? .secondary : .orange)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .frame(width: 62, alignment: .leading)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(e.train.fromName) → \(e.train.toName)")
                            .lineLimit(2).minimumScaleFactor(0.75)
                        Text("前后停站 \(OfflineData.shared.stationName(e.fromStop.stationIdx)) → \(OfflineData.shared.stationName(e.toStop.stationIdx))")
                            .font(.caption).foregroundColor(.secondary)
                            .lineLimit(2).minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text(fmtMin(e.estimatedMin) + dayLabel(e.estimatedMin))
                        .monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
                        .frame(width: 62, alignment: .trailing)
                    RoutingLinkChip(code: e.train.code, date: date)
                        .frame(width: 58, alignment: .trailing)
                }
                .padding(.vertical, 10)
                .opacity(past ? 0.45 : 1)
            }
        }
        .padding()
        .ttSolidCard()
    }
}
