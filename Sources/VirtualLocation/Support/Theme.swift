// 虚拟定位：基于 Locus（ChrisMack32，MIT）源码融入 Dimension，UI 已汉化、
// 外置 LocalDevVPN 跳转改为 Dimension 内置隧道。完整许可见 LICENSE-Locus-MIT.txt。
import SwiftUI

@available(iOS 18.0, *)
enum LocusTheme {
    static let accent = Color(red: 0.35, green: 0.78, blue: 0.72)
    static let accentSecondary = Color(red: 0.95, green: 0.55, blue: 0.28)
    static let danger = Color(red: 0.92, green: 0.32, blue: 0.36)
    static let panelStroke = Color.white.opacity(0.12)
    static let statusGood = Color(red: 0.30, green: 0.86, blue: 0.55)
    static let statusWarn = Color(red: 0.98, green: 0.78, blue: 0.28)
    static let statusBad = Color(red: 0.92, green: 0.32, blue: 0.36)
}

@available(iOS 18.0, *)
enum LocusGlassStyle {
    case regular
    case clear
    case interactive
}

/// Liquid Glass on iOS 26+; material fallback earlier.
@available(iOS 18.0, *)
struct LocusGlassModifier<S: Shape>: ViewModifier {
    var style: LocusGlassStyle
    var shape: S
    var tint: Color?

    func body(content: Content) -> some View {
        // Dimension 系统原生单层液态玻璃，不手搭双层。
        content
            .facetGlassSurface(cornerRadius: 20,
                               interactive: style == .interactive,
                               clear: style == .clear,
                               tint: tint)
            .contentShape(shape)
    }
}

@available(iOS 18.0, *)
extension View {
    func locusGlass<S: Shape>(
        _ style: LocusGlassStyle = .regular,
        tint: Color? = nil,
        in shape: S
    ) -> some View {
        modifier(LocusGlassModifier(style: style, shape: shape, tint: tint))
    }

    func locusGlass(_ style: LocusGlassStyle = .regular, tint: Color? = nil) -> some View {
        locusGlass(style, tint: tint, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
