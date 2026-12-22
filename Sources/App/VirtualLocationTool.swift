// SPDX-License-Identifier: GPL-3.0-only
//
//  VirtualLocationTool.swift
//  虚拟定位入口（Dimension 1.3.0）：基于 Locus（ChrisMack32，MIT）引擎与
//  UI 汉化融入，内置隧道基于 LocalDevVPN（StosVPN License）DimensionTunnel
//  扩展。iOS 18 以下只显示说明，不实例化上游界面。
//

import SwiftUI

struct VirtualLocationTool: View {
    var body: some View {
        Group {
            if #available(iOS 18.0, *) {
                VirtualLocationHome()
            } else {
                List {
                    Section {
                        Label("虚拟定位需要 iOS 18 或更高版本", systemImage: "location.north.circle")
                            .eyeCareRow()
                        Text("虚拟定位引擎（Locus）与内置隧道需要 iOS 18+；当前系统为 iOS \(UIDevice.current.systemVersion)，此工具不可用。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .eyeCareRow()
                    }
                }
                .eyeCareList()
            }
        }
        .navigationTitle("虚拟定位")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }
}

@available(iOS 18.0, *)
private struct VirtualLocationHome: View {
    @StateObject private var session = SpoofSession()
    @StateObject private var pairing = PairingStore()
    @StateObject private var tunnel = DimensionTunnelManager.shared
    @AppStorage(SetupGate.defaultsKey) private var setupComplete = false

    private var showMap: Bool {
        setupComplete || (pairing.hasPairingFile && !SetupGate.isInProgress)
    }

    var body: some View {
        Group {
            if showMap {
                VirtualLocationRootView()
            } else {
                SetupFlowView(initialStep: SetupGate.initialStep(hasPairingFile: pairing.hasPairingFile)) {
                    SetupGate.markComplete()
                    setupComplete = true
                }
            }
        }
        .environmentObject(session)
        .environmentObject(pairing)
        .onAppear {
            tunnel.refresh()
            if let path = UserDefaults.standard.string(forKey: "dimension.virtualLocation.pendingImportPath") {
                UserDefaults.standard.removeObject(forKey: "dimension.virtualLocation.pendingImportPath")
                let url = URL(fileURLWithPath: path)
                if url.pathExtension.lowercased() == "gpx" {
                    NotificationCenter.default.post(name: .dimensionVirtualLocationImportGPX, object: url)
                } else {
                    try? pairing.importPairing(from: url)
                }
            }
            if !setupComplete, pairing.hasPairingFile, !SetupGate.isInProgress {
                SetupGate.markComplete()
                setupComplete = true
            }
        }
        .alert("内置隧道", isPresented: Binding(
            get: { tunnel.lastError != nil },
            set: { if !$0 { tunnel.lastError = nil } }
        )) {
            Button("好", role: .cancel) { tunnel.lastError = nil }
        } message: {
            Text(tunnel.lastError ?? "")
        }
    }
}
