import SwiftUI


struct NotificationSettingsView: View {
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
            notificationContent
        }
        .formStyle(.grouped)
    }

    private var legacyForm: some View {
        Form {
            notificationContent
        }
    }

    private var notificationContent: some View {
        Group {
            Section {
                Toggle(isOn: $settings.notifyOnLimitReached) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Charge Limit Reached")
                        Text("Notify when battery reaches the set charge limit")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                Toggle(isOn: $settings.notifyOnChargingResumed) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Charging Resumed")
                        Text("Notify when charging resumes after hysteresis threshold")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            } header: {
                Label("Charging Events", systemImage: "bolt.fill")
            }

            Divider()

            Section {
                Toggle(isOn: $settings.notifyOnHighTemperature) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("High Temperature Warning")
                        Text("Alert when battery temperature exceeds threshold")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                Toggle(isOn: $settings.notifyOnHealthWarning) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Battery Health Warning")
                        Text("Alert when battery health significantly degrades")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            } header: {
                Label("Health & Safety", systemImage: "heart.text.square")
            }

            Divider()

            Section {
                Toggle(isOn: $settings.notifyOnCalibrationReminder) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Calibration Reminder")
                        Text("Remind you to calibrate the battery periodically")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            } header: {
                Label("Maintenance", systemImage: "bell.badge")
            }

            Divider()

            Section {
                Button("Send Test Notification") {
                    NotificationManager.shared.sendNotification(
                        title: "Test Notification",
                        body: "VoltGuard notifications are working correctly!"
                    )
                }
                .buttonStyle(.bordered)
            } header: {
                Label("Test", systemImage: "antenna.radiowaves.left.and.right")
            }
        }
    }
}
