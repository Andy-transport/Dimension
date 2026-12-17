//
//  AppHTTPCache.swift
//  Vitrea (MIT) — sticker HTTP cache only (cleaner feature removed)
//

import Foundation

enum AppHTTPCache {
    static let stickers = URLCache(memoryCapacity: 32 * 1024 * 1024,
                                   diskCapacity: 256 * 1024 * 1024,
                                   diskPath: "Stickers")
}
