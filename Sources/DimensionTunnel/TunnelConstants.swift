// 内置隧道：基于 DimensionTunnel（SideStore Team，StosVPN License）DimensionTunnel 代码，
// 改名为 DimensionTunnel 扩展随 Dimension 安装。完整许可见 LICENSE-DimensionTunnel-StosVPN.txt。
//
//  Constants.swift
//  DimensionTunnel
//
//  Created by Magesh K on 11/07/26.
//  Copyright © 2026 DimensionTunnel. All rights reserved.
//

import Foundation

struct TunnelConstants {
    static let ifaceIPConfigurationKey = "TunnelIfaceIP"
    static let peerIPConfigurationKey = "TunnelPeerIP"

    static let defaultIfaceIP = "10.7.1.1/32"
    static let defaultPeerIP = "10.7.0.1/32"
    static let defaultAllowIntermediateAddresses = true
}
