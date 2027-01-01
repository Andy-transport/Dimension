import SwiftUI

// 小测选项卡面：实色浅填充 + 描边（与高考刷题 glassSurface 同签名，独立实现）。
extension View {
    func glassSurface(cornerRadius: CGFloat = 16, tint: Color? = nil, interactive: Bool = false) -> some View {
        self.background {
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(tint.map { $0.opacity(0.12) } ?? Color(uiColor: .secondarySystemGroupedBackground))
        }
        .overlay {
            if let tint {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(tint, lineWidth: 1.5)
            }
        }
    }
}
