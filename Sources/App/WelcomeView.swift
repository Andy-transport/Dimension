// SPDX-License-Identifier: GPL-3.0-only
//
//  WelcomeView.swift
//  First-run introduction and disclaimer.
//

import SwiftUI

struct WelcomeView: View {
    let onContinue: () -> Void

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        BrandMark(size: 52)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L("Welcome to Dimension")).font(.title3.bold())
                            Text(L("A toolbox for your iPhone")).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 8)
                    .eyeCareRow()
                }

                Section(L("What it does")) {
                    featureRow("creditcard", L("Wallet Card Face"),
                               L("Replace the artwork on your Wallet passes with your own image."))
                        .eyeCareRow()
                    featureRow("wand.and.stars", "制作卡面",
                               "从相册选背景，在白框里拖动缩放裁切，再加素材与文字，制作后写入钱包。")
                        .eyeCareRow()
                    featureRow("switch.2", L("SpringBoard Tweaks"),
                               L("Flip hidden SpringBoard preferences, such as always showing the Dynamic Island in screenshots."))
                        .eyeCareRow()
                    featureRow("phone.badge.waveform", L("Call Recording Tones"),
                               L("Silence the call-recording disclosure tones, with a one-tap restore."))
                        .eyeCareRow()
                }

                Section(L("Compatibility")) {
                    LabeledContent(L("Supported"), value: Brand.osRange).eyeCareRow()
                    LabeledContent("iOS", value: UIDevice.current.systemVersion).eyeCareRow()
                    Text(L("No pairing file, no computer and no jailbreak. A plain self-signed certificate is enough; the Siri entitlement is optional. Available features vary by iOS version, device and signing."))
                        .font(.footnote).foregroundStyle(.secondary)
                        .eyeCareRow()
                }

                Section(L("Before you start")) {
                    Text(L("Back up your device before making changes. Modifying system files carries a risk of SpringBoard crashes, Recovery Mode, or data loss.")).eyeCareRow()
                    Text(L("Some changes only take effect after you force-quit the affected app or restart the device.")).eyeCareRow()
                    Text(L("These are unofficial changes to system files. Use only on a device you own, and you assume all risk. The developer is not responsible for bootloops or data loss.")).eyeCareRow()
                    Text(L("This software is provided as-is without warranty, under the GNU GPL v3."))
                        .font(.footnote).foregroundStyle(.secondary)
                        .eyeCareRow()
                }
            }
            .navigationTitle(L("Welcome"))
            .eyeCareList()
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                Button(action: onContinue) {
                    Text(L("Continue")).fontWeight(.semibold).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding()
                .background(.regularMaterial)
            }
        }
        .interactiveDismissDisabled()
    }

    private func featureRow(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(.blue)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.medium))
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
