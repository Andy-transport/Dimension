// SPDX-License-Identifier: GPL-3.0-only
//
//  RootView.swift
//  Opens straight into the Vitrea card editor. No tab bar, no other tools.
//  First-run welcome/disclaimer (wallet mechanism) is kept in trimmed form.
//

import SwiftUI

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("Vitrea.acceptedWelcome.v1") private var acceptedWelcome = false

    var body: some View {
        EditorView()
            .tint(.accentColor)
            .task { await model.bootstrap() }
            .sheet(isPresented: Binding(get: { !acceptedWelcome }, set: { _ in })) {
                WelcomeView { acceptedWelcome = true }
            }
    }
}
