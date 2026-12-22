// SPDX-License-Identifier: MIT
//
//  GesterIsland.swift
//  灵动岛专用 Gester 通道：逃逸引擎 BQCore（sasobhabha/Gester，MIT，
//  署名见 LICENSE-Gester-MIT.txt 与 THIRD_PARTY_NOTICES.md）。
//  仅保留灵动岛功能——开/关支持标记 + ArtworkDeviceSubType 布局，
//  其余 MobileGestalt 开关/PosterBoard/字段仍走 worse_query 原通道。
//  需要签名带 App Group（BQGroupID 从签名 entitlements 读取，
//  与 worse_query 同一要求）；无 App Group 时 Gester 的 class-2
//  父目录回退默认关闭（移动自身 Library 有被杀风险，不自动启用）。
//

import Foundation

enum GesterIsland {
    static let islandKey = "YlEtTtHlNesRBMal1CqRaA"
    static let artworkKey = "oPeik/9e8lQWMszEjbPzng"

    struct Result: Sendable {
        let islandOn: Bool
        let subtype: Int?
    }

    /// 经 Gester 通道写入灵动岛开关与布局，写后重读校验。
    /// layout == 0 表示不改布局（只开/关能力标记）。
    /// 关闭时只删支持标记，布局保留（与 Gester 上游一致，可再开恢复）。
    nonisolated static func apply(on: Bool, layout: Int) throws -> Result {
        #if targetEnvironment(simulator)
        throw GEError.message("模拟器无法使用 Gester 通道。")
        #else
        guard BQCoreInit() else {
            throw GEError.message("Gester 引擎初始化失败（MCM 符号不可用）。请确认 iOS 27.0.1–27.2 与 App Group 签名。")
        }
        var err: NSString?
        guard let root = BQLoadGestalt(&err) else {
            throw GEError.message("Gester 读取 MobileGestalt 失败：\(err as String? ?? "未知错误")。请确认签名带 App Group。")
        }
        var extra = (root["CacheExtra"] as? [String: Any]) ?? [:]
        if on {
            extra[islandKey] = NSNumber(value: true)
            if layout != 0 {
                var artwork = extra[artworkKey] as? [String: Any] ?? [:]
                artwork["ArtworkDeviceSubType"] = NSNumber(value: layout)
                extra[artworkKey] = artwork
            } else if (extra[artworkKey] as? [String: Any])?["ArtworkDeviceSubType"] == nil {
                // 与 Gester 上游一致：无布局时默认 2556，避免开了没位置。
                var artwork = extra[artworkKey] as? [String: Any] ?? [:]
                artwork["ArtworkDeviceSubType"] = NSNumber(value: 2972)
                extra[artworkKey] = artwork
            }
        } else {
            extra.removeValue(forKey: islandKey)
        }
        root["CacheExtra"] = extra
        guard BQSaveGestalt(NSDictionary(dictionary: root) as! [AnyHashable: Any], &err) else {
            throw GEError.message("Gester 写入 MobileGestalt 失败：\(err as String? ?? "未知错误")。")
        }
        // 写后重读校验目标字段。
        guard let check = BQLoadGestalt(&err),
              let checkExtra = check["CacheExtra"] as? [String: Any] else {
            throw GEError.message("Gester 写后重读失败：\(err as String? ?? "未知错误")。注销前请先重新读取确认。")
        }
        let islandOn = (checkExtra[islandKey] as? NSNumber)?.boolValue == true
        guard islandOn == on else {
            throw GEError.message("校验失败：灵动岛标记未写入目标值。")
        }
        let subtype = ((checkExtra[artworkKey] as? [String: Any])?["ArtworkDeviceSubType"] as? NSNumber)?.intValue
        if on, layout != 0, subtype != layout {
            throw GEError.message("校验失败：灵动岛布局未写入目标值。")
        }
        return Result(islandOn: islandOn, subtype: subtype)
        #endif
    }
}
