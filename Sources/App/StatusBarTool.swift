// SPDX-License-Identifier: GPL-3.0-only
//
//  StatusBarTool.swift
//

import SwiftUI

struct StatusBarTool: View {
    @EnvironmentObject private var model: StatusBarModel
    @EnvironmentObject private var app: AppModel

    var body: some View {
        List {
            StatusPresets()
            Section {
                Toggle(L("Carrier name"), isOn: $model.config.carrierOn).eyeCareRow()
                if model.config.carrierOn {
                    TextField(L("Carrier text"), text: $model.config.carrier)
                        .textInputAutocapitalization(.never)
                        .eyeCareRow()
                }
                Toggle(L("Cellular label"), isOn: $model.config.carrierBadgeOn).eyeCareRow()
                if model.config.carrierBadgeOn {
                    TextField(L("Label text (empty to hide)"), text: $model.config.carrierBadge)
                        .textInputAutocapitalization(.never)
                }
                Toggle(L("Second SIM name"), isOn: $model.config.secondaryCarrierOn).eyeCareRow()
                if model.config.secondaryCarrierOn {
                    TextField(L("Carrier text"), text: $model.config.secondaryCarrier)
                        .textInputAutocapitalization(.never)
                        .eyeCareRow()
                }
                Toggle(L("Second SIM label"), isOn: $model.config.secondaryCarrierBadgeOn)
                if model.config.secondaryCarrierBadgeOn {
                    TextField(L("Label text (empty to hide)"), text: $model.config.secondaryCarrierBadge)
                        .textInputAutocapitalization(.never)
                }
                if model.usesArchive {
                    Picker(L("Network type"), selection: $model.config.cellularType) {
                        Text("5G").tag(10)
                        Text("5GA").tag(15)
                        Text("5G+").tag(11)
                        Text("5G UW").tag(12)
                        Text("5G UC").tag(13)
                        Text("5GE").tag(7)
                        Text("4G").tag(5)
                        Text("LTE").tag(6)
                        Text("LTE-A").tag(8)
                        Text("LTE+").tag(9)
                        Text("3G").tag(4)
                        Text("EDGE").tag(3)
                        Text("GPRS").tag(2)
                        Text("1x").tag(1)
                        Text(L("Satellite")).tag(14)
                        Text(L("None")).tag(0)
                    }
                    .eyeCareRow()
                }
            } header: {
                Text(L("Carrier"))
            } footer: {
                if model.usesArchive {
                    Text(L("Override the cellular name and SIM label shown in the status bar. Leave the label empty to hide it. On iOS 27+, enabling an override for a SIM replaces its entire cellular entry."))
                } else {
                    Text(L("Override the cellular name and SIM label shown in the status bar. Leave the label empty to hide it. The second SIM only appears on a dual-SIM device."))
                }
            }

            Section {
                Toggle(L("Clock text"), isOn: $model.config.timeOn).eyeCareRow()
                if model.config.timeOn {
                    TextField(L("Clock text"), text: $model.config.time).eyeCareRow()
                }
            }

            Section {
                Toggle(L("Battery percentage"), isOn: $model.config.batteryOn).eyeCareRow()
                if model.config.batteryOn {
                    Stepper(value: $model.config.battery, in: 0...100) {
                        LabeledContent(L("Shown value"), value: "\(model.config.battery)%")
                    }
                    .eyeCareRow()
                }
            }

            Section {
                Toggle(L("Cellular bars"), isOn: $model.config.gsmOn).eyeCareRow()
                if model.config.gsmOn {
                    Stepper(value: $model.config.gsmBars, in: 0...4) {
                        LabeledContent(L("Bars"), value: "\(model.config.gsmBars)")
                    }
                    .eyeCareRow()
                }
                Toggle(L("Second SIM bars"), isOn: $model.config.secondaryGsmOn).eyeCareRow()
                if model.config.secondaryGsmOn {
                    Stepper(value: $model.config.secondaryGsmBars, in: 0...4) {
                        LabeledContent(L("Bars"), value: "\(model.config.secondaryGsmBars)")
                    }
                    .eyeCareRow()
                }
                Toggle(L("Wi-Fi bars"), isOn: $model.config.wifiOn).eyeCareRow()
                if model.config.wifiOn {
                    Stepper(value: $model.config.wifiBars, in: 0...3) {
                        LabeledContent(L("Bars"), value: "\(model.config.wifiBars)")
                    }
                    .eyeCareRow()
                }
            }

            if model.usesArchive {
                Section(L("Hide Icons")) {
                    Toggle(L("Hide VPN"), isOn: $model.config.hideVPN).eyeCareRow()
                    Toggle(L("Hide Location"), isOn: $model.config.hideLocation).eyeCareRow()
                    Toggle(L("Hide Rotation Lock"), isOn: $model.config.hideRotationLock).eyeCareRow()
                    Toggle(L("Hide Alarm"), isOn: $model.config.hideAlarm).eyeCareRow()
                    Toggle(L("Hide Silent Bell"), isOn: $model.config.hideRingerSilence).eyeCareRow()
                    Toggle(L("Hide Focus"), isOn: $model.config.hideQuietMode).eyeCareRow()
                    Toggle(L("Hide Bluetooth"), isOn: $model.config.hideBluetooth).eyeCareRow()
                }
            }

            Section {
                Button(role: .destructive) {
                    Task { await model.restoreOriginal() }
                } label: {
                    Label(L("Restore original status bar"), systemImage: "arrow.uturn.backward")
                }
                .disabled(model.busy)
                .eyeCareRow()
            }
        }
        .navigationTitle(L("Status Bar"))
        .eyeCareList()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(L("Apply")) { Task { await model.apply() } }
                    .fontWeight(.semibold)
                    .disabled(model.busy || !model.canApply)
            }
        }
        .overlay { if model.busy { BusyOverlay(title: model.busyTitle, log: model.log) } }
        .animation(.easeInOut(duration: 0.18), value: model.busy)
        .alert(Brand.name, isPresented: Binding(
            get: { model.alertMessage != nil },
            set: { if !$0 { model.alertMessage = nil } }
        )) {
            if model.offerRespring {
                Button(L("Refresh SpringBoard")) { model.alertMessage = nil; model.offerRespring = false; app.respring() }
                Button(L("Later"), role: .cancel) { model.alertMessage = nil; model.offerRespring = false }
            } else {
                Button(L("OK")) { model.alertMessage = nil }
            }
        } message: {
            Text(model.alertMessage ?? "")
        }
    }
}
