import SwiftUI
import UIKit
import PDFKit

// MARK: - 打印单词
// 范围：今日计划 / 全部（按词频）/ 收藏 / 不认识 / 自定义名次范围。
// 生成 A4 PDF（逐页流式绘制，全部 4222 词分页不建超大视图），可预览、分享、系统打印。

enum PrintRange: String, CaseIterable, Identifiable {
    case today = "今日计划"
    case all = "全部（按词频）"
    case favorite = "收藏"
    case unknown = "不认识"
    case custom = "自定义名次范围"
    var id: String { rawValue }
}

struct PrintOptions {
    var showPhonetic = true
    var showMeaning = true
    var showFreq = true
    var dictation = false   // 默写模式：隐藏释义留空行
}

struct PrintWordsView: View {
    @ObservedObject var store = WordsStore.shared
    @State private var range: PrintRange = .today
    @State private var customStart = 1
    @State private var customEnd = 100
    @State private var options = PrintOptions()
    @State private var pdfURL: URL? = nil
    @State private var pdfData: Data? = nil
    @State private var generating = false
    @State private var showPreview = false
    @State private var generatedLabel = ""

    private var selectedWords: [WordEntry] {
        switch range {
        case .today:
            return store.todayQueue()
        case .all:
            return store.words
        case .favorite:
            return store.favoriteWords
        case .unknown:
            return store.unknownWords
        case .custom:
            let lo = max(1, min(customStart, customEnd))
            let hi = min(store.words.count, max(customStart, customEnd))
            guard lo <= hi else { return [] }
            return store.words.filter { $0.rank >= lo && $0.rank <= hi }
        }
    }

    private var rangeLabel: String {
        switch range {
        case .today: return "今日计划（每天\(store.dailyGoal)个）"
        case .all: return "全部\(store.words.count)词（按词频）"
        case .favorite: return "收藏"
        case .unknown: return "不认识"
        case .custom:
            let lo = max(1, min(customStart, customEnd))
            let hi = min(store.words.count, max(customStart, customEnd))
            return "词频名次\(lo)–\(hi)"
        }
    }

    var body: some View {
        Form {
            Section("打印范围") {
                Picker("范围", selection: $range) {
                    ForEach(PrintRange.allCases) { r in
                        Text(r.rawValue).tag(r)
                    }
                }
                if range == .custom {
                    Stepper("起始名次 \(customStart)", value: $customStart, in: 1...4222, step: 10)
                    Stepper("结束名次 \(customEnd)", value: $customEnd, in: 1...4222, step: 10)
                }
                Text("将打印 \(selectedWords.count) 个词，按词频名次排序。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section("打印内容") {
                Toggle("显示音标", isOn: $options.showPhonetic)
                Toggle("显示释义", isOn: $options.showMeaning)
                    .disabled(options.dictation)
                Toggle("显示真题出现次数", isOn: $options.showFreq)
                Toggle("默写模式（隐藏释义留空行）", isOn: $options.dictation)
            }
            Section {
                Button {
                    generate()
                } label: {
                    if generating {
                        HStack { ProgressView(); Text("正在生成 PDF…") }
                    } else {
                        Label("生成 A4 PDF", systemImage: "doc.richtext")
                    }
                }
                .disabled(generating || selectedWords.isEmpty)

                if let pdfURL, let pdfData {
                    Button {
                        showPreview = true
                    } label: { Label("预览 PDF（\(generatedLabel)）", systemImage: "eye") }
                    ShareLink(item: pdfURL) {
                        Label("分享 / 保存 PDF", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        printPDF(data: pdfData)
                    } label: { Label("系统打印", systemImage: "printer") }
                }
            }
            Section {
                Text("词频按2024–2026英语真题文本统计，非官方词频。全部词打印会分页生成，可能需要几秒。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("打印单词")
        .sheet(isPresented: $showPreview) {
            NavigationStack {
                Group {
                    if let pdfURL {
                        PDFPreviewView(url: pdfURL)
                    } else {
                        Text("尚未生成 PDF").foregroundStyle(.secondary)
                    }
                }
                .navigationTitle("PDF 预览")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("关闭") { showPreview = false }
                    }
                }
            }
        }
        .onChange(of: range) { _ in clearPDF() }
        .onChange(of: customStart) { _ in clearPDF() }
        .onChange(of: customEnd) { _ in clearPDF() }
        .onChange(of: options.showPhonetic) { _ in clearPDF() }
        .onChange(of: options.showMeaning) { _ in clearPDF() }
        .onChange(of: options.showFreq) { _ in clearPDF() }
        .onChange(of: options.dictation) { _ in clearPDF() }
    }

    private func clearPDF() {
        pdfURL = nil
        pdfData = nil
        generatedLabel = ""
    }

    private func generate() {
        let words = selectedWords
        let opts = options
        let label = rangeLabel
        generating = true
        Task.detached(priority: .userInitiated) {
            let data = WordPDFMaker.makePDF(words: words, options: opts, rangeLabel: label)
            let name = "高考3500词-\(label).pdf"
                .replacingOccurrences(of: "/", with: "-")
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
            try? data.write(to: url)
            await MainActor.run {
                pdfData = data
                pdfURL = url
                generatedLabel = label
                generating = false
                showPreview = true
            }
        }
    }

    private func printPDF(data: Data) {
        let controller = UIPrintInteractionController.shared
        let info = UIPrintInfo(dictionary: nil)
        info.outputType = .general
        info.jobName = "高考3500词单词表"
        controller.printInfo = info
        controller.printingItem = data
        guard let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene }).first,
              let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController
        else {
            controller.present(animated: true, completionHandler: nil)
            return
        }
        if UIDevice.current.userInterfaceIdiom == .pad {
            let rect = CGRect(x: root.view.bounds.midX, y: root.view.bounds.midY, width: 1, height: 1)
            controller.present(from: rect, in: root.view, animated: true, completionHandler: nil)
        } else {
            controller.present(animated: true, completionHandler: nil)
        }
    }
}

struct PDFPreviewView: UIViewRepresentable {
    var url: URL
    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.document = PDFDocument(url: url)
        return view
    }
    func updateUIView(_ view: PDFView, context: Context) {
        if view.document?.documentURL != url {
            view.document = PDFDocument(url: url)
        }
    }
}

// MARK: A4 PDF 生成（逐行测量、逐页绘制）
enum WordPDFMaker {
    static func makePDF(words: [WordEntry], options: PrintOptions, rangeLabel: String) -> Data {
        let pageWidth: CGFloat = 595.2    // A4 @72dpi
        let pageHeight: CGFloat = 841.8
        let margin: CGFloat = 36
        let headerHeight: CGFloat = 44
        let footerHeight: CGFloat = 24
        let contentWidth = pageWidth - margin * 2
        let contentTop = margin + headerHeight
        let contentBottom = pageHeight - margin - footerHeight

        let rankWidth: CGFloat = 42
        let wordWidth: CGFloat = 128
        let phoneticWidth: CGFloat = options.showPhonetic ? 108 : 0
        let freqWidth: CGFloat = options.showFreq ? 58 : 0
        let meaningWidth = contentWidth - rankWidth - wordWidth - phoneticWidth - freqWidth

        let wordFont = UIFont.systemFont(ofSize: 11, weight: .semibold)
        let bodyFont = UIFont.systemFont(ofSize: 10)
        let smallFont = UIFont.systemFont(ofSize: 9)
        let headerFont = UIFont.systemFont(ofSize: 15, weight: .bold)
        let subFont = UIFont.systemFont(ofSize: 9)

        func meaningText(_ w: WordEntry) -> String {
            (w.pos.isEmpty ? "" : w.pos + " ") + w.meaning
        }
        func rowHeight(_ w: WordEntry) -> CGFloat {
            if options.dictation {
                return 30
            }
            if options.showMeaning {
                let rect = (meaningText(w) as NSString).boundingRect(
                    with: CGSize(width: meaningWidth - 4, height: .greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: [.font: bodyFont], context: nil)
                return max(19, ceil(rect.height) + 5)
            }
            return 19
        }

        // 第一遍：量每行高度，算总页数
        let heights = words.map(rowHeight)
        var totalPages = 1
        var y = contentTop
        for h in heights {
            if y + h > contentBottom {
                totalPages += 1
                y = contentTop
            }
            y += h
        }
        if words.isEmpty { totalPages = 1 }

        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        dateFormatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        let dateString = dateFormatter.string(from: Date())

        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight))
        return renderer.pdfData { context in
            var page = 0
            func beginPage() {
                context.beginPage()
                page += 1
                let title = "高考3500词 · \(rangeLabel)\(options.dictation ? " · 默写" : "")"
                (title as NSString).draw(
                    at: CGPoint(x: margin, y: margin),
                    withAttributes: [.font: headerFont, .foregroundColor: UIColor.black])
                let sub = "\(dateString) · 共\(words.count)词 · 词频按2024–2026英语真题文本统计，非官方词频"
                (sub as NSString).draw(
                    at: CGPoint(x: margin, y: margin + 22),
                    withAttributes: [.font: subFont, .foregroundColor: UIColor.darkGray])
                let footer = "第 \(page) / \(totalPages) 页"
                let footerSize = (footer as NSString).size(withAttributes: [.font: subFont])
                (footer as NSString).draw(
                    at: CGPoint(x: (pageWidth - footerSize.width) / 2,
                                y: pageHeight - margin - 14),
                    withAttributes: [.font: subFont, .foregroundColor: UIColor.darkGray])
            }

            beginPage()
            var cursorY = contentTop
            let cg = context.cgContext
            for (index, w) in words.enumerated() {
                let h = heights[index]
                if cursorY + h > contentBottom {
                    beginPage()
                    cursorY = contentTop
                }
                var x = margin
                // 名次
                ("#\(w.rank)" as NSString).draw(
                    at: CGPoint(x: x, y: cursorY + 2),
                    withAttributes: [.font: smallFont, .foregroundColor: UIColor.darkGray])
                x += rankWidth
                // 单词
                (w.word as NSString).draw(
                    in: CGRect(x: x, y: cursorY, width: wordWidth - 4, height: h),
                    withAttributes: [.font: wordFont, .foregroundColor: UIColor.black])
                x += wordWidth
                // 音标
                if options.showPhonetic {
                    if !w.phonetic.isEmpty {
                        ("/\(w.phonetic)/" as NSString).draw(
                            in: CGRect(x: x, y: cursorY + 1, width: phoneticWidth - 4, height: h),
                            withAttributes: [.font: smallFont, .foregroundColor: UIColor.darkGray])
                    }
                    x += phoneticWidth
                }
                // 释义 / 默写空行
                if options.dictation {
                    cg.setStrokeColor(UIColor.lightGray.cgColor)
                    cg.setLineWidth(0.6)
                    cg.move(to: CGPoint(x: x, y: cursorY + h - 7))
                    cg.addLine(to: CGPoint(x: x + meaningWidth - 8, y: cursorY + h - 7))
                    cg.strokePath()
                } else if options.showMeaning {
                    (meaningText(w) as NSString).draw(
                        in: CGRect(x: x, y: cursorY + 1, width: meaningWidth - 4, height: h),
                        withAttributes: [.font: bodyFont, .foregroundColor: UIColor.black])
                }
                x += meaningWidth
                // 出现次数
                if options.showFreq {
                    let freqText = w.freq > 0 ? "\(w.freq)次" : "未出现"
                    let size = (freqText as NSString).size(withAttributes: [.font: smallFont])
                    (freqText as NSString).draw(
                        at: CGPoint(x: x + freqWidth - size.width, y: cursorY + 2),
                        withAttributes: [.font: smallFont, .foregroundColor: UIColor.darkGray])
                }
                // 行分隔线
                cg.setStrokeColor(UIColor(white: 0.9, alpha: 1).cgColor)
                cg.setLineWidth(0.4)
                cg.move(to: CGPoint(x: margin, y: cursorY + h - 1))
                cg.addLine(to: CGPoint(x: pageWidth - margin, y: cursorY + h - 1))
                cg.strokePath()
                cursorY += h
            }
            if words.isEmpty {
                ("该范围暂无单词。" as NSString).draw(
                    at: CGPoint(x: margin, y: contentTop),
                    withAttributes: [.font: bodyFont, .foregroundColor: UIColor.darkGray])
            }
        }
    }
}
