// SPDX-License-Identifier: GPL-3.0-only
//
//  VirtualLocationTool.swift
//  虚拟定位入口页（自有代码）：iReloc 的 MFi-v3 凭据不在其开源源码中，
//  官方 IPA 内为加密且品牌绑定的 vault，Dimension 内无法内嵌注入，
//  因此本页通过 iReloc 公开的 URL Scheme 跳转到独立 App 操作。
//

import SwiftUI
import UIKit

struct VirtualLocationTool: View {
    @State private var installed: Bool?
    @State private var notice: String?

    private func open(_ urlString: String) {
        guard let url = URL(string: urlString) else { return }
        UIApplication.shared.open(url, options: [:]) { ok in
            if !ok {
                notice = "打不开 iReloc：请先安装官方 iReloc 独立 App（自签安装），再回来点这里。"
                installed = false
            }
        }
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Label("虚拟定位走 iReloc 独立 App", systemImage: "location.fill")
                        .font(.headline)
                    Text("iReloc 靠本机虚拟外设 + MFi-v3 鉴权注入定位。它的 MFi 凭据不在开源源码里，官方包内是加密且与品牌绑定的，搬进 Dimension 也过不了鉴权，所以这里不做内嵌注入，改为一键跳转到已安装的 iReloc 操作。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if let installed {
                        Text(installed ? "已检测到 iReloc 已安装" : "未检测到 iReloc，请先自签安装官方包")
                            .font(.subheadline)
                            .foregroundStyle(installed ? Color.green : Color.orange)
                    }
                }
                .padding(.vertical, 4)
                .eyeCareRow()
            }

            Section("操作") {
                Button {
                    open("ireloc://")
                } label: {
                    Label("打开 iReloc", systemImage: "arrow.up.forward.app")
                        .frame(maxWidth: .infinity)
                }
                .facetGlassButton(prominent: true)
                .eyeCareRow()

                Button {
                    open("ireloc://start")
                } label: {
                    Label("开始虚拟定位（上次位置）", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .facetGlassButton()
                .eyeCareRow()

                Button(role: .destructive) {
                    open("ireloc://stop")
                } label: {
                    Label("关闭虚拟定位", systemImage: "stop.fill")
                        .frame(maxWidth: .infinity)
                }
                .facetGlassButton()
                .eyeCareRow()
            }

            Section {
                Text("选点、轨迹、摇杆都在 iReloc 里设置；开始后按它提示开关一次系统「定位服务」刷新缓存。远距离（>15 km）可能回弹，按 iReloc 内的防回弹说明处理。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .eyeCareRow()
                Text("iReloc 由 copymuse 开发，AGPL-3.0 开源；本页仅通过其公开 URL Scheme 跳转，未内嵌其代码与凭据。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .eyeCareRow()
            }
        }
        .navigationTitle("虚拟定位")
        .eyeCareList()
        .onAppear {
            if let url = URL(string: "ireloc://") {
                installed = UIApplication.shared.canOpenURL(url)
            }
        }
        .alert("虚拟定位", isPresented: Binding(
            get: { notice != nil },
            set: { if !$0 { notice = nil } }
        )) {
            Button("好", role: .cancel) { notice = nil }
        } message: {
            Text(notice ?? "")
        }
    }
}
