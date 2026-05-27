import SwiftUI

import ServiceManagement

struct GeneralSettingsView: View {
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
            generalContent
        }
        .formStyle(.grouped)
    }

    private var legacyForm: some View {
        Form {
            generalContent
        }
    }

    private var generalContent: some View {
        Group {
            Section {
                Toggle(isOn: $settings.launchAtLogin) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Launch at Login")
                        Text("Automatically start VoltGuard when you log in")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .onChange(of: settings.launchAtLogin) { newValue in
                    updateLaunchAtLogin(enabled: newValue)
                }
            } header: {
                Label("Startup", systemImage: "power")
            }

            Divider()

            Section {
                Picker("Menu Bar Icon Style", selection: $settings.menuBarStyleRaw) {
                    Text("Adaptive").tag(MenuBarStyle.adaptive.rawValue)
                    Text("Monochrome").tag(MenuBarStyle.monochrome.rawValue)
                    Text("Colored").tag(MenuBarStyle.colored.rawValue)
                }

                Toggle(isOn: $settings.showPercentageInMenuBar) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Show Percentage in Menu Bar")
                        Text("Display battery percentage next to the icon")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            } header: {
                Label("Menu Bar", systemImage: "menubar.rectangle")
            }

            Divider()

            Section {
                Toggle(isOn: $settings.analyticsEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Battery Analytics")
                        Text("Track battery statistics and charging patterns")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            } header: {
                Label("Data & Privacy", systemImage: "hand.raised")
            }
        }
    }

    private func updateLaunchAtLogin(enabled: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                VoltGuardLogger.logError(error, context: "Failed to update launch at login", category: .settings)
            }
        } else {
            VoltGuardLogger.notice("Launch at login requires macOS 13+", category: .settings)
        }
    }
}
