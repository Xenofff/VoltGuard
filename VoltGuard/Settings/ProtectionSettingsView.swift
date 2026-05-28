import SwiftUI

struct ProtectionSettingsView: View {
    @EnvironmentObject var settings: AppSettings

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
            formContent
        }
        .formStyle(.grouped)
    }

    private var legacyForm: some View {
        Form {
            formContent
        }
    }

    @ViewBuilder
    private var formContent: some View {
        Section {
            Toggle(isOn: $settings.heatProtectionEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Heat Protection")
                    Text("Automatically pause charging when battery temperature is too high")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            if settings.heatProtectionEnabled {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Temperature Threshold")
                        Spacer()
                        Text("\(Int(settings.heatProtectionThreshold))°C")
                            .fontWeight(.bold)
                            .foregroundColor(.orange)
                    }

                    Slider(
                        value: $settings.heatProtectionThreshold,
                        in: 30...50,
                        step: 1
                    )
                    .accentColor(.orange)

                    HStack {
                        Text("30°C")
                        Spacer()
                        Text("50°C")
                    }
                    .font(.caption)
                    .foregroundColor(.secondary)
                }
                .padding(.leading)
            }
        } header: {
            Label("Thermal Management", systemImage: "thermometer.sun")
        }

        Divider()

        Section {
            Toggle(isOn: $settings.chargeLimitEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Overcharge Protection")
                    Text("Prevent charging beyond the set limit")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .onChange(of: settings.chargeLimitEnabled) { newValue in
                DispatchQueue.main.async {
                    ChargingController.shared.toggleChargeLimit(newValue)
                }
            }
        } header: {
            Label("Battery Protection", systemImage: "batteryblock.shield")
        }

        Divider()

        Section {
            VStack(alignment: .leading, spacing: 4) {
                Label("Calibration Assistant", systemImage: "arrow.triangle.2.circlepath")
                    .font(.subheadline.weight(.medium))
                Text("Guide your battery through a full charge/discharge cycle to maintain accuracy")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Button("Start Calibration") {
                    // Launch calibration flow
                }
                .buttonStyle(.bordered)
                .padding(.top, 4)
            }
        } header: {
            Label("Maintenance", systemImage: "wrench")
        }

        Divider()

        Section {
            VStack(alignment: .leading, spacing: 4) {
                Label("Smart Scheduling", systemImage: "calendar.badge.clock")
                    .font(.subheadline.weight(.medium))
                Text("Coming soon: Schedule charging times based on your daily routine")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        } header: {
            Label("Upcoming Features", systemImage: "clock")
        }
    }
}
