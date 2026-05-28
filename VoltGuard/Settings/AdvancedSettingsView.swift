import SwiftUI


struct AdvancedSettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @ObservedObject private var helperManager = HelperManager.shared

    @State private var showingHelperInstallAlert = false
    @State private var showingResetAlert = false
    @State private var helperInstallMessage = ""

    var body: some View {
        Group {
            if #available(macOS 13.0, *) {
                modernForm
            } else {
                legacyForm
            }
        }
        .modifier(HelperInstallAlert(showing: $showingHelperInstallAlert, message: helperInstallMessage))
        .onAppear {
            Task { @MainActor in
                await helperManager.checkHelperStatus()
            }
        }
    }

    @available(macOS 13.0, *)
    private var modernForm: some View {
        Form {
            advancedContent
        }
        .formStyle(.grouped)
    }

    private var legacyForm: some View {
        Form {
            advancedContent
        }
    }

    private var advancedContent: some View {
        Group {
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Privileged Helper Tool")
                        Text("Required for advanced charging control")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    if helperManager.isHelperInstalled {
                        Label("Installed", systemImage: "checkmark.seal.fill")
                            .foregroundColor(.green)
                            .font(.caption)
                    } else {
                        Label("Not Installed", systemImage: "exclamationmark.triangle.fill")
                            .foregroundColor(.orange)
                            .font(.caption)
                    }
                }

                HStack {
                    Text("Version:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(helperManager.helperVersion.isEmpty ? "--" : helperManager.helperVersion)
                        .font(.caption)
                }

                Button(helperManager.isHelperInstalled ? "Reinstall Helper" : "Install Helper") {
                    Task { @MainActor in
                        let success = await helperManager.installHelper()
                        helperInstallMessage = success ? "Helper installed successfully" : "Helper installation failed"
                        showingHelperInstallAlert = true
                    }
                }
                .buttonStyle(.bordered)

                if helperManager.isHelperInstalled {
                    destructiveButton("Uninstall Helper") {
                        Task { @MainActor in
                            await helperManager.uninstallHelper()
                        }
                    }
                }
            } header: {
                Label("System Integration", systemImage: "gearshape.2")
            }

            Divider()

            Section {
                HStack {
                    Text("Logging Level")
                    Spacer()
                    Picker("", selection: .constant("Info")) {
                        Text("Debug").tag("Debug")
                        Text("Info").tag("Info")
                        Text("Error").tag("Error")
                    }
                    .labelsHidden()
                    .frame(width: 100)
                }

                Button("Export Logs") {
                    exportLogs()
                }
                .buttonStyle(.bordered)

                Button("Open Log Directory") {
                    openLogDirectory()
                }
                .buttonStyle(.bordered)
            } header: {
                Label("Diagnostics", systemImage: "stethoscope")
            }

            Divider()

            Section {
                destructiveButton("Reset All Settings") {
                    showingResetAlert = true
                }
                .modifier(ResetAlert(showing: $showingResetAlert, onReset: resetSettings))
            } header: {
                Label("Reset", systemImage: "arrow.counterclockwise")
            }

            Divider()

            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text("App Info")
                        .font(.subheadline)
                    labeledContent("Version", value: "1.0.0")
                    labeledContent("Build", value: "1")
                    labeledContent("macOS", value: ProcessInfo.processInfo.operatingSystemVersionString)
                    labeledContent("Architecture", value: hostArchitecture())
                }
                .font(.caption)
            } header: {
                Label("About", systemImage: "info.circle")
            }
        }
    }

    private func labeledContent(_ label: String, value: String) -> some View {
        HStack {
            Text(label + ":")
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
        }
    }

    private func destructiveButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .foregroundColor(.red)
        }
        .buttonStyle(.bordered)
    }

    private func hostArchitecture() -> String {
        var sysinfo = utsname()
        uname(&sysinfo)
        let machine = withUnsafePointer(to: &sysinfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: Int(_SYS_NAMELEN)) {
                String(cString: $0)
            }
        }
        return machine
    }

    private func exportLogs() {
        let logURL = FileManager.default.temporaryDirectory.appendingPathComponent("voltguard_logs.txt")
        var logContent = "VoltGuard Diagnostics\n"
        logContent += "===================\n"
        logContent += "Date: \(Date())\n"
        logContent += "macOS: \(ProcessInfo.processInfo.operatingSystemVersionString)\n"
        logContent += "Architecture: \(hostArchitecture())\n\n"
        logContent += "Settings:\n"
        logContent += "- Charge Limit: \(settings.chargeLimitPercentage)%\n"
        logContent += "- Hysteresis: \(settings.hysteresisPercentage)%\n"
        logContent += "- Heat Protection: \(settings.heatProtectionEnabled)\n"
        logContent += "- Sail Mode: \(settings.sailModeEnabled)\n"
        logContent += "- Analytics: \(settings.analyticsEnabled)\n"

        do {
            try logContent.write(to: logURL, atomically: true, encoding: .utf8)
            NSWorkspace.shared.activateFileViewerSelecting([logURL])
        } catch {
            VoltGuardLogger.logError(error, context: "Failed to export logs", category: .settings)
        }
    }

    private func openLogDirectory() {
        let paths = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)
        guard let lib = paths.first else { return }
        let logsDir = lib.appendingPathComponent("Logs").appendingPathComponent("VoltGuard")
        if FileManager.default.fileExists(atPath: logsDir.path) {
            NSWorkspace.shared.open(logsDir)
        }
    }

    private func resetSettings() {
        UserDefaults.standard.dictionaryRepresentation().keys.forEach { key in
            if key.hasPrefix("com.voltguard") || key.contains("voltguard") {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
        UserDefaults.standard.synchronize()
    }
}

struct HelperInstallAlert: ViewModifier {
    @Binding var showing: Bool
    let message: String

    func body(content: Content) -> some View {
        if #available(macOS 12.0, *) {
            content
                .alert("Helper Tool", isPresented: $showing) {
                    Button("OK") {}
                } message: {
                    Text(message)
                }
        } else {
            content
                .alert(isPresented: $showing) {
                    Alert(
                        title: Text("Helper Tool"),
                        message: Text(message),
                        dismissButton: .default(Text("OK"))
                    )
                }
        }
    }
}

struct ResetAlert: ViewModifier {
    @Binding var showing: Bool
    let onReset: () -> Void

    func body(content: Content) -> some View {
        if #available(macOS 12.0, *) {
            content
                .alert("Reset Settings", isPresented: $showing) {
                    Button("Cancel", role: .cancel) {}
                    Button("Reset", role: .destructive, action: onReset)
                } message: {
                    Text("This will reset all VoltGuard settings to their defaults. This action cannot be undone.")
                }
        } else {
            content
                .alert(isPresented: $showing) {
                    Alert(
                        title: Text("Reset Settings"),
                        message: Text("This will reset all VoltGuard settings to their defaults. This action cannot be undone."),
                        primaryButton: .destructive(Text("Reset"), action: onReset),
                        secondaryButton: .cancel()
                    )
                }
        }
    }
}
