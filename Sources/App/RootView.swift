// SPDX-License-Identifier: GPL-3.0-only
//
//  RootView.swift
//  Facet root: Tools / Backups / About tabs, first-run welcome.
//

import SwiftUI

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("Facet.acceptedWelcome.v2") private var acceptedWelcome = false
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack { ToolsView() }
                .tabItem { Label(L("Tools"), systemImage: "square.grid.2x2") }
                .tag(0)
            NavigationStack { BackupsView() }
                .tabItem { Label(L("Backups"), systemImage: "clock.arrow.circlepath") }
                .tag(1)
            NavigationStack { AboutView() }
                .tabItem { Label(L("About"), systemImage: "info.circle") }
                .tag(2)
        }
        .tint(.blue)
        .eyeCareList()
        .task { await model.bootstrap() }
        .sheet(isPresented: Binding(get: { !acceptedWelcome }, set: { _ in })) {
            WelcomeView { acceptedWelcome = true }
        }
        .fullScreenCover(isPresented: $model.isRespringing) {
            NeoSpringView()
        }
        .onAppear {
            if RespringBridge.consumePending() {
                model.respring()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .facetTriggerRespring)) { _ in
            _ = RespringBridge.consumePending()
            model.respring()
        }
        .onOpenURL { url in
            // 应用数据管理（WQManager）：wqmanager:// 迁移码与 .wqbackup
            // 文件先存待处理，待用户进入该工具时消费（WQMRootViewController）。
            if url.scheme == "wqmanager" {
                UserDefaults.standard.set(url.absoluteString, forKey: "wqmanager.pendingMigrationCode")
                return
            }
            // 虚拟定位：RPPairing / GPX 文件分享导入，存路径待进入工具时消费。
            if url.isFileURL,
               ["mobiledevicepairing", "mobiledevicepair", "gpx"].contains(url.pathExtension.lowercased()) {
                UserDefaults.standard.set(url.path, forKey: "dimension.virtualLocation.pendingImportPath")
                return
            }
            if url.isFileURL, url.pathExtension.lowercased() == "wqbackup" {
                UserDefaults.standard.set(url.path, forKey: "wqmanager.pendingImportPath")
                return
            }
            // 微信实验室灰度配置分享导入：文件已拷进 Documents/Inbox，
            // 存路径待用户进入「微信实验室」时载入确认（WCLabContentView 消费）。
            guard url.isFileURL,
                  ["json", "txt"].contains(url.pathExtension.lowercased()) else { return }
            UserDefaults.standard.set(url.path, forKey: "wclab.pendingConfigPath")
        }
    }
}

/// App icon rendered as a small rounded logo for headers.
struct BrandMark: View {
    var size: CGFloat = 44
    var body: some View {
        Image("AppMark")
            .resizable()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
            .accessibilityHidden(true)
    }
}
