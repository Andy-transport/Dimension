// SPDX-License-Identifier: GPL-3.0-only
//
//  VitreaApp.swift
//  Merged app: Vitrea card editor (MIT) + Facet wallet card replacement (GPL-3.0).
//  Only the card editor is shown; writing goes through Facet's wallet engine.
//

import SwiftUI

@main
struct VitreaApp: App {
    @StateObject private var model = AppModel()

    init() {
        Hotd0g.consumeSavedTokens()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
        }
    }
}
