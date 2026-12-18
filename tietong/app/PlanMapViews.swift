import SwiftUI
import PhotosUI
import ImageIO
import UIKit

// MARK: - 规划图（用户从相册选图，只存本机沙盒，不上传、不进安装包）

private enum PlanMapStore {
    static var fileURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("planmap").appendingPathComponent("planmap-image")
    }

    static func save(_ data: Data) throws {
        let url = fileURL
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }

    static func loadData() -> Data? {
        try? Data(contentsOf: fileURL)
    }

    static func delete() {
        try? FileManager.default.removeItem(at: fileURL)
    }

    /// 原图只存文件；显示用降采样图（最长边 8192）。
    /// 取舍：用户原图约 24014×19347（464MP），全分辨率解码约 1.9GB 必闪退；
    /// 8192 长边解码约 8192×6599×4≈216MB，现代 iPhone 可承受，
    /// 放大看站名约为原图 1/2.9 清晰度；12288 长边约 486MB 风险太高不取。
    /// 返回 (显示图, 原图宽, 原图高)。
    static func displayImage(from data: Data) -> (UIImage, Int, Int)? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        var pixelW = 0, pixelH = 0
        if let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
            pixelW = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
            pixelH = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 8192,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        if pixelW == 0 { pixelW = cg.width }
        if pixelH == 0 { pixelH = cg.height }
        return (UIImage(cgImage: cg), pixelW, pixelH)
    }
}

struct PlanMapView: View {
    @State private var image: UIImage?
    @State private var imageID = 0
    @State private var pixelSize: (Int, Int)?
    @State private var fileBytes = 0
    @State private var showPicker = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var busy = false
    @State private var errorText: String?
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color(UIColor.systemGroupedBackground).ignoresSafeArea()
                if let image {
                    ZoomableImageView(image: image, imageID: imageID)
                        .ignoresSafeArea(edges: .bottom)
                    VStack {
                        Spacer()
                        if let pixelSize {
                            Text("原图 \(pixelSize.0)×\(pixelSize.1) · \(byteText) · 只存本机")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 10).padding(.vertical, 5)
                                .ttSolidCard(cornerRadius: 10)
                                .padding(.bottom, 10)
                        }
                    }
                } else {
                    emptyState
                }
                if busy {
                    ProgressView("正在载入图片…")
                        .padding(20)
                        .ttSolidCard()
                }
            }
            .navigationTitle("规划图")
            .toolbar {
                if image != nil {
                    ToolbarItemGroup(placement: .navigationBarTrailing) {
                        Button {
                            showPicker = true
                        } label: {
                            Label("更换图片", systemImage: "photo.on.rectangle.angled")
                        }
                        Button(role: .destructive) {
                            confirmDelete = true
                        } label: {
                            Label("删除图片", systemImage: "trash")
                        }
                    }
                }
            }
            .photosPicker(isPresented: $showPicker, selection: $pickerItem, matching: .images)
            .onChange(of: pickerItem) { item in
                guard let item else { return }
                Task { await importPicked(item) }
            }
            .confirmationDialog("删除规划图？", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("删除图片", role: .destructive) { deleteImage() }
                Button("取消", role: .cancel) {}
            } message: {
                Text("只删 App 本机存的这张图，相册原图不受影响。")
            }
            .alert("规划图", isPresented: Binding(
                get: { errorText != nil },
                set: { if !$0 { errorText = nil } }
            )) {
                Button("好", role: .cancel) {}
            } message: {
                Text(errorText ?? "")
            }
            .task { await loadExisting() }
        }
    }

    private var byteText: String {
        if fileBytes >= 1_000_000 {
            return String(format: "%.1f MB", Double(fileBytes) / 1_000_000)
        }
        return "\(max(1, fileBytes / 1000)) KB"
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "map")
                .font(.system(size: 52))
                .foregroundColor(.secondary)
            Text("从相册选择规划图")
                .font(.headline)
            Text("选一张规划图存到 App 本机，双指放大、拖动查看。图片只存这台设备，不上传。")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
            Button {
                showPicker = true
            } label: {
                Label("选择图片", systemImage: "photo.on.rectangle.angled")
                    .padding(.horizontal, 14).padding(.vertical, 6)
            }
            .ttProminentButton()
        }
        .padding(28)
        .ttSolidCard()
        .padding(.horizontal, 24)
    }

    private func loadExisting() async {
        guard image == nil, !busy else { return }
        busy = true
        let loaded = await Task.detached(priority: .userInitiated) { () -> (UIImage, Int, Int, Int)? in
            guard let data = PlanMapStore.loadData(),
                  let (img, w, h) = PlanMapStore.displayImage(from: data) else { return nil }
            return (img, w, h, data.count)
        }.value
        busy = false
        if let loaded {
            image = loaded.0
            pixelSize = (loaded.1, loaded.2)
            fileBytes = loaded.3
            imageID += 1
        }
    }

    private func importPicked(_ item: PhotosPickerItem) async {
        busy = true
        defer {
            busy = false
            pickerItem = nil
        }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                errorText = "没读到这张图片，换一张试试。"
                return
            }
            let prepared = await Task.detached(priority: .userInitiated) { () -> (UIImage, Int, Int)? in
                PlanMapStore.displayImage(from: data)
            }.value
            guard let prepared else {
                errorText = "这张图片打不开，换一张试试。"
                return
            }
            try PlanMapStore.save(data)
            image = prepared.0
            pixelSize = (prepared.1, prepared.2)
            fileBytes = data.count
            imageID += 1
        } catch {
            errorText = "保存失败：\(error.localizedDescription)"
        }
    }

    private func deleteImage() {
        PlanMapStore.delete()
        image = nil
        pixelSize = nil
        fileBytes = 0
        imageID += 1
    }
}

// MARK: - 可缩放图片（UIScrollView：双指缩放、拖动平移、双击放大/还原）

private final class ZoomScrollView: UIScrollView, UIScrollViewDelegate {
    let imageView = UIImageView()
    private var lastBoundsSize: CGSize = .zero
    private var fittedOnce = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        delegate = self
        backgroundColor = .systemGroupedBackground
        showsHorizontalScrollIndicator = false
        showsVerticalScrollIndicator = false
        bouncesZoom = true
        imageView.contentMode = .scaleAspectFit
        addSubview(imageView)
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTap)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(image: UIImage) {
        imageView.image = image
        imageView.frame = CGRect(origin: .zero, size: image.size)
        contentSize = image.size
        fittedOnce = false
        lastBoundsSize = .zero
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard imageView.image != nil, bounds.width > 0, bounds.height > 0 else { return }
        if bounds.size != lastBoundsSize {
            let wasFitted = !fittedOnce || zoomScale <= minimumZoomScale * 1.01
            lastBoundsSize = bounds.size
            let fit = min(bounds.width / contentSize.width, bounds.height / contentSize.height)
            minimumZoomScale = fit
            maximumZoomScale = max(1.0, fit * 8)
            if wasFitted {
                zoomScale = fit
                fittedOnce = true
            }
        }
        centerContent()
    }

    private func centerContent() {
        let frame = imageView.frame
        let insetX = max(0, (bounds.width - frame.width) / 2)
        let insetY = max(0, (bounds.height - frame.height) / 2)
        contentInset = UIEdgeInsets(top: insetY, left: insetX, bottom: insetY, right: insetX)
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }

    func scrollViewDidZoom(_ scrollView: UIScrollView) { centerContent() }

    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        if zoomScale > minimumZoomScale * 1.01 {
            setZoomScale(minimumZoomScale, animated: true)
        } else {
            let target = min(maximumZoomScale, minimumZoomScale * 3)
            let point = gesture.location(in: imageView)
            let size = CGSize(width: bounds.width / target, height: bounds.height / target)
            let rect = CGRect(x: point.x - size.width / 2,
                              y: point.y - size.height / 2,
                              width: size.width, height: size.height)
            zoom(to: rect, animated: true)
        }
    }
}

private struct ZoomableImageView: UIViewRepresentable {
    let image: UIImage
    let imageID: Int

    final class Coordinator {
        var currentID = -1
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> ZoomScrollView {
        let view = ZoomScrollView()
        view.configure(image: image)
        context.coordinator.currentID = imageID
        return view
    }

    func updateUIView(_ view: ZoomScrollView, context: Context) {
        if context.coordinator.currentID != imageID {
            context.coordinator.currentID = imageID
            view.configure(image: image)
        }
    }
}
