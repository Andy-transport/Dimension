// SPDX-License-Identifier: GPL-3.0-only
//
//  Appearance.swift
//  外观：护眼模式（BETA）配色 + 可选护眼应用图标。
//
//  护眼模式开启后，浅色模式全 App 底色 #F5F5DC、白色卡片/列表行
//  #FAF4E3；深色模式不刷浅米色，改深色暖调底/卡。关闭恢复系统原样。
//  玻璃控件仍是系统原生单层，这里只换底色与卡片色，不垫衬底。
//

import SwiftUI
import UIKit

enum EyeCareTheme {
    static let storageKey = "Dimension.eyeCareMode.beta"

    static var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: storageKey)
    }

    // 浅色：用户定案色
    static let lightBackground = UIColor(red: 0xF5 / 255, green: 0xF5 / 255, blue: 0xDC / 255, alpha: 1) // #F5F5DC
    static let lightCard = UIColor(red: 0xFA / 255, green: 0xF4 / 255, blue: 0xE3 / 255, alpha: 1)       // #FAF4E3
    // 深色：深色暖调，不把背景刷成浅米色
    static let darkBackground = UIColor(red: 0x1B / 255, green: 0x18 / 255, blue: 0x13 / 255, alpha: 1)  // #1B1813
    static let darkCard = UIColor(red: 0x27 / 255, green: 0x22 / 255, blue: 0x19 / 255, alpha: 1)        // #272219

    static func background(scheme: ColorScheme) -> Color {
        Color(uiColor: scheme == .dark ? darkBackground : lightBackground)
    }

    static func card(scheme: ColorScheme) -> Color {
        Color(uiColor: scheme == .dark ? darkCard : lightCard)
    }

    /// 给手写卡片背景（secondarySystemGroupedBackground 等）用的动态色：
    /// 关闭时原样返回系统色，开启时按深浅色给护眼底/卡色。
    static var dynamicBackground: UIColor {
        UIColor { trait in
            guard isEnabled else { return .systemGroupedBackground }
            return trait.userInterfaceStyle == .dark ? darkBackground : lightBackground
        }
    }

    static var dynamicCard: UIColor {
        UIColor { trait in
            guard isEnabled else { return .secondarySystemGroupedBackground }
            return trait.userInterfaceStyle == .dark ? darkCard : lightCard
        }
    }
}

/// 列表/表单页护眼配色：隐藏系统滚动底、底色换护眼底。
/// 注意 listRowBackground 挂在 List 容器上不会传到行（1.1.4 真机验证：
/// 底色变了、卡片仍纯白），行卡片色必须逐行用 eyeCareRow() 显式挂。
struct EyeCareListModifier: ViewModifier {
    @AppStorage(EyeCareTheme.storageKey) private var enabled = false
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(enabled ? .hidden : .automatic)
            .background {
                if enabled {
                    EyeCareTheme.background(scheme: scheme).ignoresSafeArea()
                }
            }
    }
}

/// 单行护眼卡片色：必须显式挂在 List/Form 的每一行上。
struct EyeCareRowModifier: ViewModifier {
    @AppStorage(EyeCareTheme.storageKey) private var enabled = false
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content.listRowBackground(enabled ? EyeCareTheme.card(scheme: scheme) : nil)
    }
}

extension View {
    func eyeCareList() -> some View {
        modifier(EyeCareListModifier())
    }

    func eyeCareRow() -> some View {
        modifier(EyeCareRowModifier())
    }
}

// MARK: - 外观页

struct AppearanceView: View {
    @AppStorage(EyeCareTheme.storageKey) private var eyeCareEnabled = false
    @Environment(\.colorScheme) private var scheme
    @State private var alternateIconName: String? = UIApplication.shared.alternateIconName
    @State private var iconError: String?

    /// 与 asset catalog 里 AppIcon-EyeCare.appiconset / Info.plist 对应。
    static let eyeCareIconName = "AppIcon-EyeCare"

    var body: some View {
        List {
            Section {
                Toggle(isOn: $eyeCareEnabled) {
                    HStack(spacing: 8) {
                        Text("护眼模式")
                        betaBadge
                    }
                }
                .eyeCareRow()
                HStack(spacing: 12) {
                    swatch(color: Color(uiColor: EyeCareTheme.lightBackground), label: "底色 #F5F5DC")
                    swatch(color: Color(uiColor: EyeCareTheme.lightCard), label: "卡片 #FAF4E3")
                }
                .padding(.vertical, 2)
                .eyeCareRow()
            } header: {
                Text("颜色")
            } footer: {
                Text("开启后浅色模式全 App 底色改为 #F5F5DC、白色卡片改为 #FAF4E3。深色模式不会刷成浅米色，改用深色暖调底色与卡片。关闭后恢复原样。")
            }

            Section {
                iconRow(title: "默认图标",
                        detail: "Dimension 原图标",
                        preview: "AppMark",
                        selected: alternateIconName == nil) {
                    setIcon(nil)
                }
                .eyeCareRow()
                iconRow(title: "护眼图标",
                        detail: "与护眼模式同配色",
                        preview: "EyeCareIconPreview",
                        selected: alternateIconName == Self.eyeCareIconName) {
                    setIcon(Self.eyeCareIconName)
                }
                .eyeCareRow()
                if let iconError {
                    Text(iconError)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .eyeCareRow()
                }
            } header: {
                Text("应用图标")
            } footer: {
                Text("护眼图标与默认图标同构图，只换护眼配色。切换后桌面图标随之更换，不影响护眼模式开关。")
            }
        }
        .navigationTitle("外观")
        .eyeCareList()
        .onAppear { alternateIconName = UIApplication.shared.alternateIconName }
    }

    private var betaBadge: some View {
        Text("BETA")
            .font(.caption2.bold())
            .foregroundStyle(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.orange, in: Capsule())
    }

    private func swatch(color: Color, label: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(color)
                .frame(width: 26, height: 26)
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.15), lineWidth: 0.75)
                )
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func iconRow(title: String, detail: String, preview: String,
                         selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(preview)
                    .resizable()
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.body).foregroundStyle(.primary)
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if selected {
                    Image(systemName: "checkmark")
                        .font(.body.bold())
                        .foregroundStyle(.blue)
                }
            }
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func setIcon(_ name: String?) {
        guard UIApplication.shared.supportsAlternateIcons else {
            iconError = "当前签名不支持更换应用图标。"
            return
        }
        guard alternateIconName != name else { return }
        UIApplication.shared.setAlternateIconName(name) { error in
            DispatchQueue.main.async {
                if let error {
                    iconError = "图标切换失败：\(error.localizedDescription)"
                } else {
                    iconError = nil
                }
                alternateIconName = UIApplication.shared.alternateIconName
            }
        }
    }
}
