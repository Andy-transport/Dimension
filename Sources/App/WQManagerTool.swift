// SPDX-License-Identifier: GPL-3.0-only
//
//  WQManagerTool.swift
//  应用数据管理：融入 WQManager（hseons/WQManager，GPL-3.0）的入口页。
//  上游是 iOS 26+ 的 UIKit 独立 App，这里用 UIViewControllerRepresentable
//  嵌入其根控制器（WQMRootViewController 含法律门与存储准备）；
//  iOS 26 以下只显示说明，不实例化上游界面。护眼配色在 WQMTheme
//  里按 Dimension.eyeCareMode.beta 适配画布/卡片色。
//

import SwiftUI
import UIKit

struct WQManagerTool: View {
    var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                WQManagerRepresentable()
                    .ignoresSafeArea(.container, edges: .bottom)
            } else {
                List {
                    Section {
                        Label("应用数据管理需要 iOS 26 或更高版本", systemImage: "externaldrive.badge.timemachine")
                            .eyeCareRow()
                        Text("备份、恢复与缓存清理依赖 iOS 26 的沙盒扩展通道；当前系统为 iOS \(UIDevice.current.systemVersion)，此工具不可用。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .eyeCareRow()
                    }
                }
                .eyeCareList()
            }
        }
        .navigationTitle("应用数据管理")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }
}

private struct WQManagerRepresentable: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> WQMRootViewController {
        WQMRootViewController()
    }

    func updateUIViewController(_ uiViewController: WQMRootViewController, context: Context) {}
}
