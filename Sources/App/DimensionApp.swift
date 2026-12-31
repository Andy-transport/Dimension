// SPDX-License-Identifier: GPL-3.0-only
//
//  DimensionApp.swift
//  Dimension: Facet full toolbox (GPL-3.0) + Vitrea card editor (MIT) entry.
//

import SwiftUI

@main
struct DimensionApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model = AppModel()
    @StateObject private var springboard = SpringBoardModel()
    @StateObject private var statusBar = StatusBarModel()
    @StateObject private var tones = ToneModel()
    @StateObject private var iconTheme = IconThemeModel()
    @StateObject private var badges = BadgeModel()
    @StateObject private var homeOrganizer = HomeOrganizerModel()

    init() {
        Hotd0g.consumeSavedTokens()
        _ = WCConsumeSavedSandboxTokens()
        KRWFileSelfTest.shared.startIfRequested()
        KRWAccessManager.shared.launchIfEnabled()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .onChange(of: scenePhase) { phase in
                    switch phase {
                    case .background:
                        KRWAccessManager.shared.prepareForBackground()
                    case .active:
                        // If the session was held open in the background, keep
                        // it and drop the pending safe teardown.
                        KRWAccessManager.shared.cancelBackgroundHold()
                    default:
                        break
                    }
                }
                .environmentObject(model)
                .environmentObject(springboard)
                .environmentObject(statusBar)
                .environmentObject(tones)
                .environmentObject(iconTheme)
                .environmentObject(badges)
                .environmentObject(homeOrganizer)
        }
    }
}
