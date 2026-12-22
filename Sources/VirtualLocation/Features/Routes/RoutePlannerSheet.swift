// 虚拟定位：基于 Locus（ChrisMack32，MIT）源码融入 Dimension，UI 已汉化、
// 外置 LocalDevVPN 跳转改为 Dimension 内置隧道。完整许可见 LICENSE-Locus-MIT.txt。
import CoreLocation
import SwiftUI

@available(iOS 18.0, *)
struct RoutePlannerSheet: View {
    @Binding var start: CLLocationCoordinate2D?
    @Binding var end: CLLocationCoordinate2D?
    @Binding var isRouting: Bool
    var onBuild: () -> Void
    var onPlay: () -> Void
    var onImportGPX: () -> Void
    var onExportGPX: () -> Void
    var onUseDrawn: () -> Void

    @EnvironmentObject private var session: SpoofSession
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("道路路线") {
                    Button("用当前图钉/定位作起点") {
                        start = session.simulated ?? session.pin
                    }
                    .eyeCareRow()
                    Button("用当前图钉作终点") {
                        end = session.pin
                    }
                    .eyeCareRow()
                    LabeledContent("开始") {
                        Text(coordText(start)).font(.caption.monospaced())
                    }
                    .eyeCareRow()
                    LabeledContent("终点") {
                        Text(coordText(end)).font(.caption.monospaced())
                    }
                    .eyeCareRow()
                    Button {
                        onBuild()
                    } label: {
                        if isRouting {
                            ProgressView()
                        } else {
                            Label("按道路生成步行/驾车路线", systemImage: "road.lanes")
                        }
                    }
                    .disabled(isRouting)
                    .eyeCareRow()
                }

                Section("播放 / 手绘 / GPX") {
                    Button {
                        onUseDrawn()
                    } label: {
                        Label("用地图手绘路径", systemImage: "pencil.tip")
                    }
                    .eyeCareRow()
                    Button(action: onPlay) {
                        Label("沿路线移动", systemImage: "play.fill")
                    }
                    .eyeCareRow()
                    Button(action: onImportGPX) {
                        Label("导入 GPX", systemImage: "square.and.arrow.down")
                    }
                    .eyeCareRow()
                    Button(action: onExportGPX) {
                        Label("导出 GPX", systemImage: "square.and.arrow.up")
                    }
                    .eyeCareRow()
                }

                Section {
                    Text("路线沿 Apple 地图道路/步道生成，速度带轻微随机变化，更自然。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .eyeCareRow()
                }
            }
            .eyeCareList()
            .navigationTitle("路线")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private func coordText(_ c: CLLocationCoordinate2D?) -> String {
        guard let c else { return "—" }
        return String(format: "%.5f, %.5f", c.latitude, c.longitude)
    }
}
