// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 huamidev
import SwiftUI

struct WCLabAboutView: View {
    @EnvironmentObject private var store: WCLabStore
    @State private var showsGroupSheet = false
    @State private var showsGuide = false

    var body: some View {
        List {
            Section {
                HStack(spacing: 10) {
                    WCLabBrandMark(size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: "微信实验室 WCLab")
                            .font(.headline)
                        Text(verbatim: "v2.0.5")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 2)
                .eyeCareRow()

                GitHubRow(title: "WCLab", url: "https://github.com/huami1314/WCLab")
                .eyeCareRow()
            }

            Section {
                NavigationLink {
                    CompatibilityView()
                } label: {
                    row("Compatibility", value: VersionInfo.summary)
                }
                .eyeCareRow()
                Button {
                    showsGuide = true
                } label: {
                    Label("Install Guide", systemImage: "questionmark.circle")
                        .foregroundStyle(Color(uiColor: .label))
                }
                .eyeCareRow()
            } footer: {
                Text("With TrollStore, install the .tipa to read and write the WeChat container directly. When sideloading, install the .ipa: it defaults to hotd0g, which needs no App Group, and falls back to worse_query.")
            }

            Section {
                Picker(selection: Binding(
                    get: { store.escaperMethod },
                    set: { store.applyEscaperMethod($0) }
                )) {
                    Text("hotd0g").tag(Int(WCEscaperMethod.hotd0g.rawValue))
                    Text("worse_query").tag(Int(WCEscaperMethod.worseQuery.rawValue))
                } label: {
                    Text("Exploit")
                }
                .eyeCareRow()
                row("Status", value: store.sandboxStatusText)
                .eyeCareRow()
                NavigationLink {
                    WCLabSandboxTokenView()
                } label: {
                    Label("Sandbox Token", systemImage: "key.horizontal")
                }
                .eyeCareRow()
                Button {
                    showsGroupSheet = true
                } label: {
                    HStack {
                        Text("Sandbox Settings")
                            .foregroundStyle(Color(uiColor: .label))
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .eyeCareRow()
                row("WeChat Container", value: store.containerPath.map { ($0 as NSString).lastPathComponent } ?? String(localized: "Not Found"))
                .eyeCareRow()
            } header: {
                Text("Sandbox")
            } footer: {
                Text("hotd0g needs no App Group and reaches the WeChat container directly. worse_query goes through an App Group container query and stops working from iOS 27.3 beta 2; whichever is not selected is still tried as a fallback.")
            }

            Section {
                NavigationLink {
                    WCLabCreditsView()
                } label: {
                    Label("Credits & Licenses", systemImage: "text.book.closed")
                }
                .eyeCareRow()
            } footer: {
                aboutFooter.padding(.top, 8)
            }
        }
        .eyeCareList()
        .compatListSectionSpacing(16)
        .navigationTitle("About")
        .sheet(isPresented: $showsGroupSheet) {
            NavigationStack { SandboxSettingsView() }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showsGuide) {
            WCLabOnboardingView { showsGuide = false }
        }
    }

    /// 单行行的标题 + 值：标题永不换行，值放不下就从中间截断。
    private func row(_ title: LocalizedStringKey, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title)
                .lineLimit(1)
                .layoutPriority(1)
            Spacer(minLength: 0)
            Text(value)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    private var aboutFooter: some View {
        let year = Calendar.current.component(.year, from: .now)
        return VStack(spacing: 5) {
            Text("Version: \(store.appVersion) (\(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"))")
                .foregroundStyle(.secondary)
            Text("Developed by huamidev")
                .foregroundStyle(.secondary.opacity(0.7))
            Text("© \(String(year)) huamidev. All rights reserved.")
                .foregroundStyle(.secondary.opacity(0.5))
        }
        .font(.caption)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }
}

// MARK: - 品牌图标

struct WCLabBrandMark: View {
    var size: CGFloat = 44

    var body: some View {
        Image("WCLabIconMark")
            .resizable()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
            .accessibilityHidden(true)
    }
}

// MARK: - GitHub 链接行

struct GitHubRow: View {
    let title: String
    let url: String
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button {
            if let link = URL(string: url) { openURL(link) }
        } label: {
            HStack(spacing: 12) {
                Image("GitHubMark")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 20, height: 20)
                    .foregroundStyle(Color(uiColor: .label))
                Text(title)
                    .foregroundStyle(.tint)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 兼容系统

struct CompatibilityView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(InstallGuide.routes) { InstallRouteCard(route: $0) }
                Link("worse_query Compatibility", destination: URL(string: "https://github.com/forcequitOS/worse_query")!)
                    .font(.footnote)
                    .padding(.leading, 4)
            }
            .padding(20)
        }
        .eyeCareList()
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Compatibility")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 鸣谢与许可

struct WCLabCreditsView: View {
    var body: some View {
        List {
            Section("License") {
                NavigationLink {
                    LicenseTextView(title: "GNU GPL v3", resource: "WCLab-GPL-3.0")
                } label: {
                    Text("GNU GPL v3")
                }
                .eyeCareRow()
            }

            Section("Credits") {
                credit("WCDuoGlass", author: "PIE-xu", url: "https://github.com/PIE-xu/WCDuoGlass")
                .eyeCareRow()
                credit("worse_query", author: "forcequitOS · Taj C", url: "https://github.com/forcequitOS/worse_query")
                .eyeCareRow()
                credit("GestaltX", author: "huami1314", url: "https://github.com/huami1314/GestaltX")
                .eyeCareRow()
                credit("WCABTestConfig", author: "huami1314", url: "https://github.com/huami1314/WCABTestConfig")
                .eyeCareRow()
            }
        }
        .eyeCareList()
        .navigationTitle("Credits & Licenses")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func credit(_ project: String, author: String, url: String) -> some View {
        Link(destination: URL(string: url)!) {
            LabeledContent {
                Text(author)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.trailing)
            } label: {
                Text(project)
                    .foregroundStyle(.primary)
            }
        }
    }
}

struct LicenseTextView: View {
    let title: String
    let resource: String

    private var paragraphs: [String] {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            return [String(localized: "The full license text isn't bundled. See the LICENSE file at https://github.com/huami1314/WCLab.")]
        }
        return text
            .components(separatedBy: "\n\n")
            .map { paragraph in
                paragraph.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
            }
            .filter { !$0.isEmpty }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                    Text(paragraph)
                        .font(.footnote)
                        .textSelection(.enabled)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .eyeCareList()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
