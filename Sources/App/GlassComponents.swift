//
//  GlassComponents.swift
//  Vitrea
//
//  液态玻璃控件库 —— 系统原生单层 Liquid Glass（见 LiquidGlass.swift），
//  带蓝色染色（tint），iOS 26 以下回退系统材质。不要手搭双层玻璃。
//  文字使用 .primary / .secondary，保证在浅 / 深背景上都清晰可读。
//

import SwiftUI
import UIKit

// MARK: - 玻璃容器（系统原生单层液态玻璃）

/// 单层原生玻璃：iOS 26+ 走 glassEffect（带轻微蓝色微染），以下走系统材质回退。
/// 不再手搭模糊+高光+描边+阴影四层，也不在玻璃下垫衬底，避免双层玻璃。
struct GlassContainer<Content: View>: View {
    let tier: GlassTier
    var cornerRadius: CGFloat? = nil
    var showsShadow: Bool = true
    @ViewBuilder var content: () -> Content

    private var radius: CGFloat { cornerRadius ?? tier.cornerRadius }

    var body: some View {
        content()
            .facetGlassSurface(cornerRadius: radius,
                               tint: Color.accentColor.opacity(0.08))
    }
}

// MARK: - 玻璃卡片（列表项）

struct GlassCard<Content: View>: View {
    var padding: CGFloat = 16
    var cornerRadius: CGFloat? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        GlassContainer(tier: .thin, cornerRadius: cornerRadius) {
            content().padding(padding)
        }
    }
}

// MARK: - 玻璃按钮（系统原生 .glass / .glassProminent，蓝色染色）

struct GlassButton: View {
    enum Style {
        case primary, secondary, ghost
    }

    let title: String
    var systemImage: String? = nil
    var style: Style = .primary
    var fullWidth: Bool = false
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .padding(.vertical, 4)
        }
        // primary = 蓝色染色突出玻璃（写入/添加文字），其余 = 普通染色玻璃；
        // 禁用态交给系统玻璃样式处理，不再手搭灰底。
        .facetGlassButton(prominent: style == .primary)
        .tint(Color.accentColor)
        .disabled(!enabled)
    }
}

// MARK: - 玻璃圆形头像

struct GlassAvatar: View {
    let image: Image
    var size: CGFloat = 72

    var body: some View {
        image
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(Color.primary.opacity(0.15), lineWidth: 1))
            .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
    }
}

// MARK: - 玻璃分隔线

struct GlassHairline: View {
    var body: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.08))
            .frame(height: 0.5)
    }
}
