// SPDX-License-Identifier: GPL-3.0-only
//
//  GestaltEditTool.swift
//  Dimension 1.3.1：MobileGestalt 页已换成 GestaltX v1.2.0 编辑器
//  （Sources/GestaltX/GestaltXTool.swift），入口见 ToolsView。
//  快照推送不能删除远端文件，故此处保留空 stub。
//  旧页的 PosterBoard（.tendies 导入/重置）在 GestaltX 无对应功能，
//  随旧页一并去掉。灵动岛 Gester 通道保留在新页顶部卡。
//  GEError 仍被 Sources/Gester/GesterIsland.swift 使用，保留定义。
//

import Foundation

enum GEError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let text): return text }
    }
}
