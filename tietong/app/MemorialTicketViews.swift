import SwiftUI
import Photos
import PhotosUI
import CoreImage.CIFilterBuiltins

// MARK: - 纪念票生成器
// 版式与字体按用户 2026-12-20 供图：站名/拼音/席别宋体（serif），
// 车次/日期/票价/车厢无衬线（PingFang），红色票号，浅蓝底 + 底部色带，
// 「纪」圈、「仅供纪念使用」、虚线框文案。车次手动连 12306 获取
// （区间查询 + 票价），只查询不售票；预售期外 12306 查不到时可手填。
// 二维码只编码纪念说明文字，不是乘车凭证；姓名/证件号由用户自填，
// 默认不预填任何真人信息，只存本机生成图片。

struct MemorialTicketView: View {
    @State private var from: Station
    @State private var to: Station
    @State private var date: Date
    @State private var trainCodeInput = ""
    @State private var liveTrains: [LiveTrain] = []
    @State private var selected: LiveTrain? = nil
    @State private var prices: [String: String] = [:]
    @State private var loading = false
    @State private var message: String? = nil
    @State private var pickingFrom = false
    @State private var pickingTo = false

    // 票面字段（12306 查到自动填，均可改）
    @State private var code = ""
    @State private var departTime = ""
    @State private var price = ""
    @State private var seatType = "硬卧"
    @State private var carriage = "06"
    @State private var seatNo = "14"
    @State private var berth = "下铺"
    @State private var passengerName = ""
    @State private var maskedID = ""
    @State private var ticketNo = "A" + String(format: "%06d", Int.random(in: 100000...999999))
    @State private var shareURL: URL? = nil
    @State private var bgItem: PhotosPickerItem? = nil
    @State private var bgData: Data? = nil // 自定义底图（本机，不上传）

    init(from: Station, to: Station, date: Date) {
        _from = State(initialValue: from)
        _to = State(initialValue: to)
        _date = State(initialValue: date)
    }

    private var ticketData: MemorialTicketData {
        MemorialTicketData(
            ticketNo: ticketNo, fromName: from.name, toName: to.name,
            fromPinyin: Self.pinyin(from.name), toPinyin: Self.pinyin(to.name),
            code: code.isEmpty ? "—" : code, date: date,
            departTime: departTime.isEmpty ? "--:--" : departTime,
            price: price, carriage: carriage, seatNo: seatNo,
            berth: berth, seatType: seatType,
            passengerName: passengerName, maskedID: maskedID,
            bottomCode: bottomCode)
    }

    private var bottomCode: String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyyMMdd"
        fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
        let time = departTime.replacingOccurrences(of: ":", with: "")
        return "CRGT\(fmt.string(from: date))\(time)\(ticketNo) \(from.code)"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // 票面预览（按图比例 640×405 设计稿缩放）
                MemorialTicketCard(data: ticketData, backgroundData: bgData)
                    .shadow(color: .black.opacity(0.12), radius: 10, y: 4)

                HStack(spacing: 12) {
                    Button { saveToPhotos() } label: {
                        Label("保存到相册", systemImage: "square.and.arrow.down")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .ttProminentButton()
                    Button { share() } label: {
                        Label("分享图片", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .ttGlassButton()
                }

                HStack(spacing: 12) {
                    PhotosPicker(selection: $bgItem, matching: .images) {
                        Label(bgData == nil ? "自定义底图" : "更换底图", systemImage: "photo")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .ttGlassButton()
                    if bgData != nil {
                        Button { bgData = nil; bgItem = nil } label: {
                            Label("恢复默认底图", systemImage: "arrow.uturn.backward")
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .ttGlassButton()
                    }
                }
                .onChange(of: bgItem) { item in
                    Task {
                        if let data = try? await item?.loadTransferable(type: Data.self) {
                            await MainActor.run { bgData = data }
                        }
                    }
                }

                // 车次从 12306 获取
                VStack(alignment: .leading, spacing: 12) {
                    Text("车次从 12306 获取").font(.headline)
                    HStack(spacing: 10) {
                        stationButton(title: "出发站", station: from) { pickingFrom = true }
                        Button { swap(&from, &to) } label: {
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
                    HStack(spacing: 10) {
                        TextField("车次号（可选，如 K1986）", text: $trainCodeInput)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .padding(.horizontal, 12).padding(.vertical, 10)
                            .ttGlassCard(cornerRadius: 12)
                        Button {
                            Task { await fetchFrom12306() }
                        } label: {
                            if loading { ProgressView() } else { Text("从 12306 获取") }
                        }
                        .ttProminentButton()
                        .disabled(loading)
                    }
                    Text("手动点获取才连 12306 查本区间车次与票价，只查询、不登录、不售票。12306 只查预售期内（今天起 15 天）车次，期外请在下方手填车次与时刻。")
                        .font(.caption2).foregroundColor(.secondary)
                    if let message {
                        Text(message).font(.caption).foregroundColor(.orange)
                    }
                    if !liveTrains.isEmpty {
                        Text("点一趟填入票面（共 \(liveTrains.count) 趟）")
                            .font(.caption).foregroundColor(.secondary)
                        ForEach(liveTrains) { train in
                            HStack(alignment: .top, spacing: 8) {
                            Button { select(train) } label: {
                                HStack(spacing: 8) {
                                    Text(train.code).bold()
                                        .foregroundColor(selected?.id == train.id ? .blue : .primary)
                                    Text("\(train.fromName) \(train.departure) → \(train.toName) \(train.arrival)")
                                        .font(.subheadline).foregroundColor(.secondary)
                                    Spacer()
                                    if selected?.id == train.id {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(.blue)
                                    }
                                }
                                .padding(.horizontal, 12).padding(.vertical, 9)
                                .ttInnerCard(cornerRadius: 10)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            RoutingLinkChip(code: train.code, date: date)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .ttSolidCard()

                // 票面字段
                VStack(alignment: .leading, spacing: 12) {
                    Text("票面信息").font(.headline)
                    fieldRow("车次号", text: $code, placeholder: "如 K1986")
                    if !code.trimmingCharacters(in: .whitespaces).isEmpty {
                        HStack(spacing: 8) {
                            Text("已选/手填车次可查交路（联网运用记录）")
                                .font(.caption2).foregroundColor(.secondary)
                            Spacer()
                            RoutingLinkChip(code: code, date: date)
                        }
                    }
                    fieldRow("开车时刻", text: $departTime, placeholder: "如 19:26")
                    fieldRow("票价（元）", text: $price, placeholder: "如 272.5")
                    HStack(spacing: 10) {
                        Text("席别").foregroundColor(.secondary)
                        Spacer()
                        Picker("席别", selection: $seatType) {
                            ForEach(seatTypeOptions, id: \.self) { Text($0).tag($0) }
                        }
                        .pickerStyle(.menu)
                    }
                    HStack(spacing: 10) {
                        fieldRow("车厢", text: $carriage, placeholder: "06")
                        fieldRow("座/铺号", text: $seatNo, placeholder: "14")
                        Picker("铺位", selection: $berth) {
                            ForEach(["下铺", "中铺", "上铺", ""], id: \.self) {
                                Text($0.isEmpty ? "无铺位" : $0).tag($0)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                    fieldRow("乘车人姓名", text: $passengerName, placeholder: "自填，可留空")
                    fieldRow("证件号（打码）", text: $maskedID, placeholder: "如 2101***********921，可留空")
                    fieldRow("票号", text: $ticketNo, placeholder: "A191787")
                    Text("纪念票仅供纪念使用，不是乘车凭证；二维码只含纪念说明。姓名与证件号请只填打码信息，生成图片只存本机。")
                        .font(.caption2).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .ttSolidCard()
            }
            .padding()
            .ttReadableWidth(760)
        }
        .ttPageBackground()
        .onChange(of: seatType) { newType in
            // 价格按 12306 当次查询：切换席别时换成该席别 12306 票价
            if let text = prices[newType] {
                price = text.replacingOccurrences(of: "¥", with: "")
            }
        }
        .navigationTitle("纪念票生成器")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $pickingFrom) {
            StationPickerView(title: "选择出发站") { from = $0; pickingFrom = false }
        }
        .sheet(isPresented: $pickingTo) {
            StationPickerView(title: "选择到达站") { to = $0; pickingTo = false }
        }
        .sheet(item: $shareURL) { url in DiagramShareSheet(url: url) }
        .alert("纪念票", isPresented: Binding(
            get: { saveMessage != nil }, set: { if !$0 { saveMessage = nil } })) {
            Button("好", role: .cancel) {}
        } message: { Text(saveMessage ?? "") }
    }

    @State private var saveMessage: String? = nil

    private var seatTypeOptions: [String] {
        var opts = ["商务座", "一等座", "二等座", "高级软卧", "软卧", "动卧",
                    "硬卧", "软座", "硬座", "无座"]
        if !seatType.isEmpty && !opts.contains(seatType) { opts.append(seatType) }
        return opts
    }

    private func stationButton(title: String, station: Station,
                               action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Text(title).font(.caption).foregroundColor(.secondary)
                Text(station.name).font(.headline).foregroundColor(.primary)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.horizontal, 8).padding(.vertical, 8)
            .ttInnerCard(cornerRadius: 12)
        }
        .buttonStyle(.plain)
    }

    private func fieldRow(_ title: String, text: Binding<String>,
                          placeholder: String) -> some View {
        HStack(spacing: 10) {
            Text(title).foregroundColor(.secondary)
            TextField(placeholder, text: text)
                .multilineTextAlignment(.trailing)
                .autocorrectionDisabled()
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .ttInnerCard(cornerRadius: 10)
    }

    private func fetchFrom12306() async {
        guard TicketService.inPresaleWindow(date) else {
            message = "所选日期不在 12306 预售期内（今天起 15 天），12306 查不到该日车次；请改日期，或在下方手填车次与时刻。"
            return
        }
        loading = true
        message = nil
        do {
            var trains = try await TicketService.shared.queryTrains(date: date, from: from, to: to)
            let wanted = trainCodeInput.trimmingCharacters(in: .whitespaces).uppercased()
            if !wanted.isEmpty {
                trains = trains.filter { $0.code.uppercased() == wanted }
                if trains.isEmpty {
                    message = "12306 本区间该日没有 \(wanted)，请核对车次号与起终点。"
                }
            }
            liveTrains = trains
            if let first = trains.first { select(first) }
        } catch {
            message = "12306 获取失败：\(error.localizedDescription)"
        }
        loading = false
    }

    private func select(_ train: LiveTrain) {
        selected = train
        code = train.code
        departTime = train.departure
        if let f = OfflineData.shared.station(named: train.fromName) { from = f }
        if let t = OfflineData.shared.station(named: train.toName) { to = t }
        if let seat = train.seats.first(where: { $0.hasTicket }) ?? train.seats.first {
            seatType = seat.name
        }
        Task {
            let p = await TicketService.shared.prices(for: train, date: date)
            await MainActor.run {
                prices = p
                if let text = p[seatType] {
                    price = text.replacingOccurrences(of: "¥", with: "")
                }
            }
        }
    }

    @MainActor
    private func renderImage() -> UIImage? {
        let renderer = ImageRenderer(content: MemorialTicketCard(data: ticketData, backgroundData: bgData)
            .frame(width: 603, height: 378.5))
        renderer.scale = 2 // 生成图 1206×757，与供图同尺寸
        return renderer.uiImage
    }

    private func saveToPhotos() {
        guard let image = renderImage() else {
            saveMessage = "生成图片失败，请重试。"
            return
        }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async {
                    saveMessage = "没有相册保存权限，请在系统设置中允许后重试。"
                }
                return
            }
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            } completionHandler: { ok, _ in
                DispatchQueue.main.async {
                    saveMessage = ok ? "纪念票已保存到相册。" : "保存失败，请重试。"
                }
            }
        }
    }

    private func share() {
        guard let image = renderImage(), let data = image.pngData() else {
            saveMessage = "生成图片失败，请重试。"
            return
        }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("纪念票-\(code.isEmpty ? "车次" : code).png")
        try? data.write(to: url)
        shareURL = url
    }

    static func pinyin(_ name: String) -> String {
        let mutable = NSMutableString(string: name)
        CFStringTransform(mutable, nil, kCFStringTransformMandarinLatin, false)
        CFStringTransform(mutable, nil, kCFStringTransformStripDiacritics, false)
        let compact = (mutable as String)
            .components(separatedBy: CharacterSet.whitespaces).joined()
            .filter { $0.isLetter }
        guard let first = compact.first else { return "" }
        return String(first).uppercased() + compact.dropFirst().lowercased()
    }
}

struct MemorialTicketData {
    var ticketNo: String
    var fromName: String
    var toName: String
    var fromPinyin: String
    var toPinyin: String
    var code: String
    var date: Date
    var departTime: String
    var price: String
    var carriage: String
    var seatNo: String
    var berth: String
    var seatType: String
    var passengerName: String
    var maskedID: String
    var bottomCode: String

    var dateText: String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy年MM月dd日"
        fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return fmt.string(from: date)
    }
    var priceText: String {
        let p = price.trimmingCharacters(in: .whitespaces)
        return p.isEmpty ? "¥ — 元" : "¥ \(p)元"
    }
    var seatText: String {
        let car = carriage.isEmpty ? "--" : carriage
        let no = seatNo.isEmpty ? "--" : seatNo
        return "\(car)车 \(no)号\(berth)"
    }
    var passengerText: String {
        [maskedID, passengerName].filter { !$0.isEmpty }.joined(separator: " ")
    }
}

/// 票面：640×405 设计稿，字体完全按供图——
/// 站名大字与拼音、席别、虚线框文案用宋体（serif）；
/// 票号、车次、日期时刻、票价、车厢座号、底部编码用无衬线。
struct MemorialTicketCard: View {
    var data: MemorialTicketData
    var backgroundData: Data? = nil

    // 票面字体全改宋体（STSongti SC），粗细按原版式
    private func song(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .custom(weight == .semibold || weight == .bold
                ? "STSongti-SC-Bold" : "STSongti-SC-Regular", size: size)
    }
    private func sans(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        song(size, weight: weight)
    }

    var body: some View {
        GeometryReader { geo in
            let k = geo.size.width / 640
            ZStack(alignment: .topLeading) {
                // 浅蓝底（始终保留，自定义底图按蓝色车淡影效果渲染在其上）
                LinearGradient(colors: [Color(red: 0.93, green: 0.98, blue: 1.0),
                                        Color(red: 0.80, green: 0.94, blue: 0.98),
                                        Color(red: 0.72, green: 0.91, blue: 0.96)],
                               startPoint: .top, endPoint: .bottom)
                // 自定义底图：去饱和 + 淡青染色 + 低不透明度 + multiply，
                // 呈供图蓝色动车组淡影效果，不再原图直铺压住票面文字
                if let backgroundData, let ui = UIImage(data: backgroundData) {
                    Image(uiImage: ui).resizable().scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        .saturation(0.12)
                        .contrast(0.92)
                        .brightness(0.18)
                        .colorMultiply(Color(red: 0.62, green: 0.88, blue: 0.94))
                        .opacity(0.42)
                        .blendMode(.multiply)
                }
                VStack(spacing: 0) {
                    Spacer()
                    Rectangle()
                        .fill(Color(red: 0.55, green: 0.83, blue: 0.90))
                        .frame(height: 46 * k)
                }
                // 背景保留（按供图）：浅蓝渐变 + 淡青动车组侧影斜贯票面
                // （车头在左、车窗列向右延伸）+ 底部色带上方 CR 重复底纹条
                trainSilhouette(k: k)
                    .offset(x: 92 * k, y: 188 * k)
                    .opacity(backgroundData == nil ? 1 : 0)
                Text(String(repeating: "CR ", count: 42))
                    .font(sans(11 * k))
                    .foregroundColor(Color(red: 0.45, green: 0.78, blue: 0.86).opacity(0.55))
                    .lineLimit(1)
                    .frame(width: 640 * k, alignment: .leading)
                    .offset(y: 344 * k)

                VStack(alignment: .leading, spacing: 0) {
                    Text(data.ticketNo)
                        .font(sans(34 * k, weight: .light))
                        .foregroundColor(Color(red: 0.85, green: 0.25, blue: 0.32))
                        .padding(.leading, 38 * k)
                        .padding(.top, 18 * k)

                    // 站名 + 车次
                    HStack(alignment: .top, spacing: 0) {
                        stationBlock(name: data.fromName, pinyin: data.fromPinyin, k: k)
                            .frame(width: 215 * k)
                        VStack(spacing: 2 * k) {
                            Text(data.code)
                                .font(sans(44 * k, weight: .regular))
                                .lineLimit(1).minimumScaleFactor(0.6)
                            // 车次下划线带箭头尾（按图）
                            ZStack(alignment: .trailing) {
                                Rectangle().fill(Color.black)
                                    .frame(width: 150 * k, height: 2 * k)
                                Path { p in
                                    p.move(to: CGPoint(x: 0, y: 0))
                                    p.addLine(to: CGPoint(x: 26 * k, y: 0))
                                    p.addLine(to: CGPoint(x: 0, y: 7 * k))
                                    p.closeSubpath()
                                }
                                .fill(Color.black)
                                .frame(width: 26 * k, height: 7 * k)
                                .offset(y: 2 * k)
                            }
                            .frame(width: 150 * k)
                        }
                        .frame(width: 185 * k)
                        .padding(.top, 6 * k)
                        stationBlock(name: data.toName, pinyin: data.toPinyin, k: k)
                            .frame(width: 215 * k)
                    }
                    .padding(.horizontal, 12 * k)
                    .padding(.top, 2 * k)

                    // 日期时刻 / 车厢座号
                    HStack(alignment: .top, spacing: 0) {
                        Text("\(data.dateText) \(data.departTime)开")
                            .font(sans(30 * k))
                            .lineLimit(1).minimumScaleFactor(0.7)
                        Spacer()
                        Text(data.seatText)
                            .font(sans(30 * k))
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .padding(.horizontal, 38 * k)
                    .padding(.top, 10 * k)

                    // 票价 / 纪圈 / 席别
                    HStack(alignment: .center, spacing: 0) {
                        Text(data.priceText)
                            .font(sans(30 * k))
                            .lineLimit(1).minimumScaleFactor(0.7)
                        Spacer()
                        Text("纪")
                            .font(song(24 * k))
                            .frame(width: 38 * k, height: 38 * k)
                            .overlay(Circle().stroke(Color.black, lineWidth: 2 * k))
                        Spacer()
                        Text(data.seatType)
                            .font(song(32 * k, weight: .semibold))
                            .frame(width: 130 * k, alignment: .trailing)
                    }
                    .padding(.horizontal, 38 * k)
                    .padding(.top, 6 * k)

                    HStack(alignment: .top, spacing: 12 * k) {
                        VStack(alignment: .leading, spacing: 4 * k) {
                            Text("仅供纪念使用")
                                .font(sans(28 * k))
                            Text(data.passengerText.isEmpty ? " " : data.passengerText)
                                .font(sans(28 * k))
                                .lineLimit(1).minimumScaleFactor(0.6)
                            // 虚线框文案（宋体，按图）
                            VStack(spacing: 6 * k) {
                                Text("买票请到12306 发货请到95306")
                                    .font(song(23 * k))
                                Text("中国铁路祝您旅途愉快")
                                    .font(song(23 * k))
                            }
                            .frame(width: 400 * k)
                            .padding(.vertical, 10 * k)
                            .overlay(
                                RoundedRectangle(cornerRadius: 2)
                                    .stroke(style: StrokeStyle(lineWidth: 1.6 * k,
                                                               dash: [10 * k, 7 * k]))
                                    .foregroundColor(.black.opacity(0.75)))
                        }
                        Spacer()
                        qrImage
                            .resizable()
                            .interpolation(.none)
                            .frame(width: 118 * k, height: 118 * k)
                            .padding(.top, 34 * k)
                    }
                    .padding(.horizontal, 38 * k)
                    .padding(.top, 14 * k)

                    Spacer(minLength: 0)
                    Text(data.bottomCode)
                        .font(sans(25 * k))
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .padding(.leading, 38 * k)
                        .frame(height: 46 * k, alignment: .center)
                }
                .foregroundColor(.black)
            }
            .clipShape(RoundedRectangle(cornerRadius: 26 * k))
        }
        .aspectRatio(1206 / 757, contentMode: .fit) // 与供图同尺寸比例
    }

    private func stationBlock(name: String, pinyin: String, k: CGFloat) -> some View {
        // 站名大字宋体、字间拉开，末尾小「站」字（按图）
        VStack(spacing: 0) {
            HStack(alignment: .lastTextBaseline, spacing: 18 * k) {
                Text(spaced(name))
                    .font(song(56 * k, weight: .semibold))
                    .lineLimit(1).minimumScaleFactor(0.55)
                Text("站")
                    .font(song(27 * k))
            }
            Text(pinyin)
                .font(song(28 * k))
                .lineLimit(1).minimumScaleFactor(0.6)
        }
    }

    private func spaced(_ name: String) -> String {
        name.count <= 2 ? name.map(String.init).joined(separator: "  ") : name
    }

    private func trainSilhouette(k: CGFloat) -> some View {
        // 供图背景：淡青动车组侧影，流线车头朝左下、车身向右上斜贯，
        // 一排车窗、车门与裙板线均为低透明度底纹，不抢票面文字。
        let body = Color(red: 0.42, green: 0.80, blue: 0.88)
        return ZStack(alignment: .topLeading) {
            // 车身主体（流线型：左端尖鼻、右端出画）
            Path { p in
                p.move(to: CGPoint(x: 0, y: 62 * k))
                p.addQuadCurve(to: CGPoint(x: 88 * k, y: 18 * k),
                               control: CGPoint(x: 18 * k, y: 30 * k))
                p.addLine(to: CGPoint(x: 560 * k, y: 18 * k))
                p.addLine(to: CGPoint(x: 560 * k, y: 78 * k))
                p.addLine(to: CGPoint(x: 70 * k, y: 78 * k))
                p.addQuadCurve(to: CGPoint(x: 0, y: 62 * k),
                               control: CGPoint(x: 22 * k, y: 76 * k))
                p.closeSubpath()
            }
            .fill(body.opacity(0.20))
            // 车头驾驶窗
            Path { p in
                p.move(to: CGPoint(x: 34 * k, y: 44 * k))
                p.addQuadCurve(to: CGPoint(x: 84 * k, y: 26 * k),
                               control: CGPoint(x: 52 * k, y: 30 * k))
                p.addLine(to: CGPoint(x: 104 * k, y: 26 * k))
                p.addLine(to: CGPoint(x: 96 * k, y: 46 * k))
                p.addLine(to: CGPoint(x: 52 * k, y: 50 * k))
                p.closeSubpath()
            }
            .fill(body.opacity(0.28))
            // 车窗列
            HStack(spacing: 16 * k) {
                ForEach(0..<9, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 3 * k)
                        .fill(body.opacity(0.34))
                        .frame(width: 30 * k, height: 22 * k)
                }
            }
            .offset(x: 150 * k, y: 30 * k)
            // 车门
            ForEach([128, 330, 500], id: \.self) { x in
                RoundedRectangle(cornerRadius: 3 * k)
                    .stroke(body.opacity(0.30), lineWidth: 2 * k)
                    .frame(width: 22 * k, height: 52 * k)
                    .offset(x: CGFloat(x) * k, y: 24 * k)
            }
            // 裙板/轨道线
            Rectangle().fill(body.opacity(0.22))
                .frame(width: 560 * k, height: 3 * k)
                .offset(y: 84 * k)
            Rectangle().fill(body.opacity(0.14))
                .frame(width: 560 * k, height: 2 * k)
                .offset(y: 94 * k)
            Text("CRH")
                .font(sans(17 * k, weight: .semibold))
                .foregroundColor(body.opacity(0.35))
                .offset(x: 205 * k, y: 56 * k)
        }
        .rotationEffect(.degrees(-3.5), anchor: .leading)
    }

    private var qrImage: Image {
        let text = "纪念票 仅供纪念使用 \(data.code) \(data.fromName)-\(data.toName) \(data.dateText) \(data.departTime)"
        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        if let output = filter.outputImage,
           let cg = context.createCGImage(output.transformed(
               by: CGAffineTransform(scaleX: 10, y: 10)), from: output.extent.applying(
               CGAffineTransform(scaleX: 10, y: 10))) {
            return Image(decorative: cg, scale: 1)
        }
        return Image(systemName: "qrcode")
    }
}
