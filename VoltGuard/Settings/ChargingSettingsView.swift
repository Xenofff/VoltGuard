import SwiftUI


struct ChargingSettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @ObservedObject private var chargingController = ChargingController.shared

    @State private var limitDraft: Double = 80
    @State private var hysteresisDraft: Double = 5
    @State private var limitUpdateTask: Task<Void, Never>?
    @State private var hysteresisUpdateTask: Task<Void, Never>?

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
                            Text("\(Int(limitDraft))%")
                                .bold()
                                .foregroundColor(.blue)
                        }

                        Slider(
                            value: $limitDraft,
                            in: 50...100,
                            step: 1
                        )
                        .accentColor(.blue)
                        .onChange(of: limitDraft) { newValue in
                            limitUpdateTask?.cancel()
                            limitUpdateTask = Task { @MainActor in
                                try? await Task.sleep(nanoseconds: 200_000_000)
                                let value = Int(newValue.rounded())
                                if value != settings.chargeLimitPercentage {
                                    settings.chargeLimitPercentage = value
                                }
                                chargingController.updateLimit(newLimit: value)
                            }
                        }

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
                            Text("\(Int(hysteresisDraft))%")
                                .bold()
                                .foregroundColor(.blue)
                        }
                        Text("Charging resumes when battery drops this amount below the limit")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Slider(
                            value: $hysteresisDraft,
                            in: 1...15,
                            step: 1
                        )
                        .accentColor(.blue)
                        .onChange(of: hysteresisDraft) { newValue in
                            hysteresisUpdateTask?.cancel()
                            hysteresisUpdateTask = Task { @MainActor in
                                try? await Task.sleep(nanoseconds: 200_000_000)
                                let value = Int(newValue.rounded())
                                if value != settings.hysteresisPercentage {
                                    settings.hysteresisPercentage = value
                                }
                                chargingController.updateLimit(newLimit: settings.chargeLimitPercentage)
                            }
                        }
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
        .onAppear {
            limitDraft = Double(settings.chargeLimitPercentage)
            hysteresisDraft = Double(settings.hysteresisPercentage)
        }
        .onChange(of: settings.chargeLimitPercentage) { newValue in
            if Int(limitDraft) != newValue {
                limitDraft = Double(newValue)
            }
        }
        .onChange(of: settings.hysteresisPercentage) { newValue in
            if Int(hysteresisDraft) != newValue {
                hysteresisDraft = Double(newValue)
            }
        }
    }
}

