import SwiftUI


struct ChargingSettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @StateObject private var chargingController = ChargingController.shared

    var body: some View {
        if #available(macOS 13.0, *) {
            modernForm
        } else {
            legacyForm
        }
    }

    @available(macOS 13.0, *)
    private var modernForm: some View {
        Form {
            chargingContent
        }
        .formStyle(.grouped)
    }

    private var legacyForm: some View {
        Form {
            chargingContent
        }
    }

    private var chargingContent: some View {
        Group {
            Section {
                Toggle(isOn: Binding(
                    get: { settings.chargeLimitEnabled },
                    set: { chargingController.toggleChargeLimit($0) }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Enable Charge Limit")
                        Text("Stop charging at a configurable percentage")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                if settings.chargeLimitEnabled {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Charge Limit")
                            Spacer()
                            Text("\(settings.chargeLimitPercentage)%")
                                .bold()
                                .foregroundColor(.blue)
                        }

                        Slider(
                            value: Binding(
                                get: { Double(settings.chargeLimitPercentage) },
                                set: {
                                    settings.chargeLimitPercentage = Int($0)
                                    chargingController.updateLimit(newLimit: Int($0))
                                }
                            ),
                            in: 50...100,
                            step: 1
                        )
                        .accentColor(.blue)

                        HStack {
                            Text("50%")
                            Spacer()
                            Text("100%")
                        }
                        .font(.caption)
                        .foregroundColor(.secondary)
                    }
                    .padding(.leading)

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Hysteresis")
                            Spacer()
                            Text("\(settings.hysteresisPercentage)%")
                                .bold()
                                .foregroundColor(.blue)
                        }
                        Text("Charging resumes when battery drops this amount below the limit")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Slider(
                            value: Binding(
                                get: { Double(settings.hysteresisPercentage) },
                                set: {
                                    settings.hysteresisPercentage = Int($0)
                                    chargingController.updateLimit(newLimit: settings.chargeLimitPercentage)
                                }
                            ),
                            in: 1...15,
                            step: 1
                        )
                        .accentColor(.blue)
                    }
                    .padding(.leading)
                }
            } header: {
                Label("Charge Limiting", systemImage: "slider.horizontal.below.square.filled.and.square")
            }

            Divider()

            Section {
                Toggle(isOn: $settings.sailModeEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sail Mode")
                        Text("Keep battery oscillating between two values to reduce micro-cycling")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                if settings.sailModeEnabled {
                    HStack {
                        VStack(alignment: .leading) {
                            Text("Low")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Picker("", selection: $settings.sailModeLow) {
                                ForEach(50..<100) { i in
                                    Text("\(i)%").tag(i)
                                }
                            }
                            .labelsHidden()
                        }

                        Text("to")
                            .foregroundColor(.secondary)

                        VStack(alignment: .leading) {
                            Text("High")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Picker("", selection: $settings.sailModeHigh) {
                                ForEach(50..<100) { i in
                                    Text("\(i)%").tag(i)
                                }
                            }
                            .labelsHidden()
                        }
                    }
                }
            } header: {
                Label("Advanced Modes", systemImage: "figure.sailing")
            }

            Divider()

            Section {
                Button("Charge to Full Now") {
                    chargingController.chargeToFull()
                }
                .conditionalBorderedProminent()

                if chargingController.isBypassed {
                    Button("Restore Charge Limit") {
                        chargingController.resumeChargeLimit()
                    }
                }
            } header: {
                Label("Quick Actions", systemImage: "forward.fill")
            }
        }
    }
}

