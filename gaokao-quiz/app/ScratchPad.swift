import SwiftUI
import PencilKit

final class ScratchPadModel: ObservableObject {
    weak var canvas: PKCanvasView?
    func clear() { canvas?.drawing = PKDrawing() }
    func undo() { canvas?.undoManager?.undo() }
    func redo() { canvas?.undoManager?.redo() }
}

struct ScratchCanvas: UIViewRepresentable {
    let model: ScratchPadModel
    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.drawingPolicy = .anyInput          // 手指与 Pencil 都可书写
        canvas.tool = PKInkingTool(.pen, color: .label, width: 3)
        canvas.backgroundColor = .systemBackground
        canvas.isOpaque = true
        model.canvas = canvas
        return canvas
    }
    func updateUIView(_ uiView: PKCanvasView, context: Context) {
        model.canvas = uiView
    }
}

struct ScratchPadView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var model = ScratchPadModel()
    var body: some View {
        NavigationStack {
            ScratchCanvas(model: model)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle("草稿板")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("关闭") { dismiss() }
                    }
                    ToolbarItemGroup(placement: .primaryAction) {
                        Button { model.undo() } label: { Label("撤销", systemImage: "arrow.uturn.backward") }
                        Button { model.redo() } label: { Label("重做", systemImage: "arrow.uturn.forward") }
                        Button(role: .destructive) { model.clear() } label: { Label("清除", systemImage: "trash") }
                    }
                }
        }
    }
}
