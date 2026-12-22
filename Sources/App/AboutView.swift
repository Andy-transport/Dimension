// SPDX-License-Identifier: GPL-3.0-only
//
//  AboutView.swift
//

import SwiftUI

struct AboutView: View {
    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    BrandMark(size: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(Brand.name).font(.headline)
                        Text(L("A toolbox for your iPhone")).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 6)
                .eyeCareRow()
                Link(destination: Brand.github) {
                    Label {
                        Text(L("GitHub Repository"))
                    } icon: {
                        Image("GitHubMark")
                            .renderingMode(.template)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 20, height: 20)
                            .foregroundStyle(Color(uiColor: .label))
                    }
                }
                .eyeCareRow()
            }

            Section {
                LabeledContent(L("Supported OS"), value: Brand.osRange)
                    .eyeCareRow()
                LabeledContent("iOS", value: UIDevice.current.systemVersion)
                    .eyeCareRow()
            }

            Section {
                NavigationLink {
                    SandboxTokenView()
                } label: {
                    Label(L("Sandbox Token (blobswap)"), systemImage: "key.horizontal")
                }
                .eyeCareRow()
                NavigationLink {
                    DiagnosticsView()
                } label: {
                    Label(L("Diagnostics"), systemImage: "stethoscope")
                }
                .eyeCareRow()
                NavigationLink {
                    CreditsView()
                } label: {
                    Label(L("Credits & Licenses"), systemImage: "text.book.closed")
                }
                .eyeCareRow()
            }

            Section {
                Text(L("For learning and research. Rewriting system files is unofficial and may make Wallet, SpringBoard or call recording behave unexpectedly. Originals are backed up first, but use at your own risk."))
                    .font(.footnote).foregroundStyle(.secondary)
                    .eyeCareRow()
            } footer: {
                footer
            }
        }
        .navigationTitle(L("About"))
        .eyeCareList()
    }

    private var footer: some View {
        let year = Calendar.current.component(.year, from: .now)
        return VStack(spacing: 8) {
            Text("Version: \(Brand.version) (\(Brand.build))")
                .foregroundStyle(.secondary)
            Text("Developed by \(Brand.developer)")
                .foregroundStyle(.secondary.opacity(0.7))
            Text("© \(String(year)) \(Brand.developer). All rights reserved.")
                .foregroundStyle(.secondary.opacity(0.5))
        }
        .font(.caption)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

// MARK: - Credits (separate page)

struct CreditsView: View {
    private struct Credit: Identifiable {
        let id = UUID()
        let name: String
        let author: String
        let license: String
        let url: String
    }

    private let credits: [Credit] = [
        .init(name: "Vitrea (card editor)", author: "Vitrea contributors", license: "MIT",
              url: "https://github.com/221121222/vitrea"),
        .init(name: "Facet", author: "huamidev (huami1314)", license: "GPL-3.0",
              url: "https://github.com/huami1314/Facet"),
        .init(name: "hotd0g", author: "Simon Münch (lostfnm)", license: "GPL-3.0",
              url: "https://github.com/lostfnm/hotd0g"),
        .init(name: "blobswap", author: "YangJiiii · rooootdev", license: "GPL-3.0",
              url: "https://github.com/YangJiiii/blobswap"),
        .init(name: "Device Toolbox (AI Home Organizer)", author: "Baby (ios151)", license: "Open Source",
              url: "https://github.com/ios151/Scripting"),
        .init(name: "微信实验室 WCLab v2.0.5（灰度实验开关/键值/备份/热更新/多开/启动图/提示音/Egg）", author: "huami1314 (huamidev)", license: "GPL-3.0",
              url: "https://github.com/huami1314/WCLab"),
        .init(name: "ResSet 27（分辨率）", author: "Jond-ie · 基于 ResSet16 / hotd0g", license: "GPL-3.0",
              url: "https://github.com/Jond-ie/ResSet27"),
        .init(name: "应用数据管理 WQManager（备份恢复与缓存清理）", author: "hseons · 木木", license: "GPL-3.0",
              url: "https://github.com/hseons/WQManager"),
        .init(name: "MobileGestalt（GestaltX v1.2.0，预设分类/字段编辑/地区代码/备份）", author: "huami1314 (huamidev)", license: "GPL-3.0",
              url: "https://github.com/huami1314/GestaltX"),
        .init(name: "Gester（灵动岛通道，逃逸引擎 BQCore）", author: "KAMUI contributors (sasobhabha)", license: "MIT",
              url: "https://github.com/sasobhabha/Gester"),
        .init(name: "直板也要玻璃 GlassForSlabs（按应用开液态玻璃）", author: "VincentGan260", license: "GPL-3.0",
              url: "https://github.com/VincentGan260/GlassForSlabs"),
        .init(name: "worse_query", author: "forcequitOS / Taj C", license: "GPL-3.0",
              url: "https://github.com/forcequitOS/worse_query"),
        .init(name: "虚拟定位 Locus（地图选点/摇杆/路线/本机配对）", author: "ChrisMack32 · Locus contributors", license: "MIT",
              url: "https://github.com/ChrisMack32/Locus"),
        .init(name: "内置隧道 LocalDevVPN（DimensionTunnel 扩展，基于其 TunnelProv 代码）", author: "SideStore Team", license: "StosVPN License",
              url: "https://github.com/jkcoxson/LocalDevVPN"),
        .init(name: "NeoSpring", author: "rooootdev · neonmodder123 · skadz108", license: "GPL-3.0",
              url: "https://github.com/rooootdev/neospring"),
        .init(name: "Ketamine", author: "Nouvborne", license: "GPL-3.0",
              url: "https://github.com/Nouvborne/Ketamine"),
        .init(name: "AirCard-iOS", author: "Johnny Franks", license: "MIT",
              url: "https://github.com/Mak5er/AirCard-iOS"),
        .init(name: "AirBeep", author: "LinkPass888", license: "GPL-3.0",
              url: "https://github.com/LinkPass888/AirBeep"),
        .init(name: "Nugget", author: "leminlimez", license: "GPL-3.0",
              url: "https://github.com/leminlimez/Nugget"),
        .init(name: "CarCanvas", author: "leminlimez", license: "GPL-3.0",
              url: "https://github.com/leminlimez/CarCanvas"),
        .init(name: "GoldenNugget", author: "GoldensHQ", license: "AGPL-3.0",
              url: "https://github.com/GoldensHQ/GoldenNugget"),
        .init(name: "AirliftSilence", author: "YiHoooong", license: "MIT",
              url: "https://github.com/YiHoooong/AirliftSilence"),
    ]

    var body: some View {
        List {
            Section(L("License")) {
                Text("GNU GPL v3")
                    .eyeCareRow()
                Text(L("Facet is released under the GNU GPL v3. Source is available in the repository above."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .eyeCareRow()
                Text("Dimension 整合 Facet（GPL-3.0）与 Vitrea 制作卡面（MIT），署名见下方。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .eyeCareRow()
            }

            Section(L("Credits")) {
                ForEach(credits) { credit in
                    Link(destination: URL(string: credit.url)!) {
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(credit.name).foregroundStyle(.primary)
                                Text(credit.author).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 8)
                            Text(credit.license).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .eyeCareRow()
                }
            }

            Section {
                Text(L("NeoSpring respring is a WebKit-based technique. It is not a jailbreak and does not modify system binaries."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .eyeCareRow()
            }
        }
        .navigationTitle(L("Credits & Licenses"))
        .eyeCareList()
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Sandbox Token (blobswap)

struct SandboxTokenView: View {
    @State private var paths: [String] = Hotd0g.activeTokenPaths
    @State private var statusMessage: String?
    @State private var helperToken = Hotd0g.lastHelperToken
    @State private var isActivating = false

    var body: some View {
        List {
            Section {
                Button {
                    activateAndCopy()
                } label: {
                    HStack(spacing: 8) {
                        if isActivating {
                            ProgressView()
                        } else {
                            Image(systemName: helperToken.isEmpty ? "bolt.horizontal.circle" : "checkmark.circle.fill")
                                .foregroundStyle(helperToken.isEmpty ? Color.accentColor : Color.green)
                        }
                        Text(isActivating ? L("Activating…") : L("Activate & Copy Token"))
                        Spacer(minLength: 0)
                    }
                }
                .disabled(isActivating)
                .eyeCareRow()

                if !helperToken.isEmpty {
                    HStack {
                        Text(helperToken)
                            .font(.system(.footnote, design: .monospaced))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                        Spacer(minLength: 8)
                        Button {
                            UIPasteboard.general.string = helperToken
                            statusMessage = L("Token copied to clipboard.")
                        } label: {
                            Image(systemName: "doc.on.doc")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(L("Copy Token"))
                    }
                    .eyeCareRow()
                    Button(role: .destructive) {
                        Hotd0g.lastHelperToken = ""
                        helperToken = ""
                        statusMessage = L("Activation token cleared.")
                    } label: {
                        Label(L("Clear Activation Token"), systemImage: "trash")
                    }
                    .eyeCareRow()
                }
            } header: {
                Label(L("Activation Helper"), systemImage: "key.horizontal")
            } footer: {
                Text(L("Activate and copy a sandbox-extension token generated by Facet's hotd0g access. Other Bundle IDs (another Facet build or other hotd0g tools) can paste it here to run without the exact profile App ID. Requires a signing profile with the com.apple.developer.siri entitlement."))
            }

            Section {
                Button {
                    pasteFromClipboard()
                } label: {
                    Label(L("Paste Token from Clipboard"), systemImage: "doc.on.clipboard")
                }
                .eyeCareRow()
                if !paths.isEmpty {
                    Button(role: .destructive) {
                        Hotd0g.clearImportedTokens()
                        paths = []
                        statusMessage = L("Imported tokens cleared.")
                    } label: {
                        Label(L("Clear Imported Tokens"), systemImage: "trash")
                    }
                    .eyeCareRow()
                }
            } header: {
                Text(L("Import Token into This Bundle ID"))
            } footer: {
                Text(L("Paste a sandbox token copied from YangJiiii/blobswap (hotd0g helper) so Facet can run with any Bundle ID without needing the exact profile App ID."))
            }

            if !paths.isEmpty {
                Section(L("Active Token Paths")) {
                    ForEach(paths, id: \.self) { p in
                        Text(p)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .eyeCareRow()
                    }
                }
            }

            Section {
                Link(destination: URL(string: "https://github.com/YangJiiii/blobswap")!) {
                    Label("YangJiiii / blobswap", systemImage: "arrow.up.right.square")
                }
                .eyeCareRow()
            }
        }
        .navigationTitle(L("Sandbox Token (blobswap)"))
        .eyeCareList()
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            paths = Hotd0g.activeTokenPaths
            autoActivateIfNeeded()
        }
        .alert(Brand.name, isPresented: Binding(
            get: { statusMessage != nil },
            set: { if !$0 { statusMessage = nil } }
        )) {
            Button(L("OK")) { statusMessage = nil }
        } message: {
            Text(statusMessage ?? "")
        }
    }

    private func autoActivateIfNeeded() {
        guard !isActivating else { return }
        guard !Hotd0g.isHelperActivatedThisSession || helperToken.isEmpty else { return }
        guard Hotd0g.isUnsandboxed || !Hotd0g.bundleMismatch() else { return }
        runActivation(copyToClipboard: false, showAlert: false)
    }

    private func activateAndCopy() {
        runActivation(copyToClipboard: true, showAlert: true)
    }

    private func runActivation(copyToClipboard: Bool, showAlert: Bool) {
        guard !isActivating else { return }
        isActivating = true
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Hotd0g.activateHelper()
            DispatchQueue.main.async {
                isActivating = false
                if result.succeeded {
                    helperToken = result.combinedToken
                    if copyToClipboard {
                        UIPasteboard.general.string = result.combinedToken
                    }
                    paths = Hotd0g.activeTokenPaths
                    if showAlert {
                        if result.errors.isEmpty {
                            statusMessage = L("Activation succeeded. Token copied to clipboard.")
                        } else {
                            statusMessage = L("Token copied to clipboard, but some paths failed:") +
                                "\n" + result.errors.joined(separator: "\n")
                        }
                    }
                } else {
                    helperToken = Hotd0g.lastHelperToken
                    if showAlert {
                        let detail = result.errors.isEmpty ? "" : "\n" + result.errors.joined(separator: "\n")
                        statusMessage = L("Activation failed.") + detail
                    }
                }
            }
        }
    }

    private func pasteFromClipboard() {
        guard let raw = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else {
            statusMessage = L("Clipboard is empty.")
            return
        }
        let result = Hotd0g.importTokens(raw)
        paths = Hotd0g.activeTokenPaths
        if result.consumed > 0 {
            statusMessage = L("Token imported and activated.")
        } else {
            statusMessage = L("Invalid or expired sandbox token.")
        }
    }
}

// MARK: - Diagnostics

struct DiagnosticsView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var springboard: SpringBoardModel
    @EnvironmentObject private var statusBar: StatusBarModel
    @State private var text = ""
    @State private var running = false
    @State private var copied = false

    var body: some View {
        List {
            Section {
                Button {
                    Task { await run() }
                } label: {
                    HStack {
                        Label(L("Run diagnostics"), systemImage: "play.circle")
                        Spacer()
                        if running { ProgressView() }
                    }
                }
                .disabled(running)
                .eyeCareRow()
            }
            if !text.isEmpty {
                Section {
                    Text(text)
                        .font(.caption2.monospaced())
                        .textSelection(.enabled)
                        .eyeCareRow()
                    Button {
                        UIPasteboard.general.string = text
                        copied = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
                    } label: {
                        Label(copied ? L("Copied") : L("Copy"), systemImage: copied ? "checkmark" : "doc.on.doc")
                    }
                    .eyeCareRow()
                }
            }
        }
        .navigationTitle(L("Diagnostics"))
        .eyeCareList()
        .navigationBarTitleDisplayMode(.inline)
    }

    private func run() async {
        running = true
        await model.runDiagnostics()
        await springboard.runDiagnostics()
        await statusBar.runDiagnostics()
        let tone = await Task.detached { ToneStore.shared.diagnostics() }.value
        text = [
            "# Wallet", model.diagnostics,
            "\n# SpringBoard", springboard.diagnostics,
            "\n# Status Bar", statusBar.diagnostics,
            "\n# Call Tones", tone,
        ].joined(separator: "\n")
        running = false
    }
}
