import SwiftUI

import Charts

struct MenuBarPopoverView: View {
    @EnvironmentObject var settings: AppSettings
    @ObservedObject private var batteryManager = BatteryManager.shared
    @ObservedObject private var chargingController = ChargingController.shared
    @ObservedObject private var helperManager = HelperManager.shared

    @State private var showingSettings = false
    @State private var showingCalibration = false
    @State private var showingAnalytics = false
    @State private var limitDraft: Double = 80
    @State private var limitUpdateTask: Task<Void, Never>?
    @State private var lowPowerModeState: LowPowerModeState = .unavailable

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                headerSection
                Divider()
                batteryStatusSection
                Divider()
                chargeLimitSection
                Divider()
                actionButtonsSection
                Divider()
                footerSection
            }
        }
        .frame(width: 320)
        .background(
            VisualEffectView(material: .popover, blendingMode: .behindWindow)
        )
        .onAppear {
            limitDraft = Double(settings.chargeLimitPercentage)
            lowPowerModeState = chargingController.getLowPowerModeState()
        }
        .onChange(of: settings.chargeLimitPercentage) { newValue in
            if Int(limitDraft) != newValue {
                limitDraft = Double(newValue)
            }
        }
    }

    private var headerSection: some View {
        HStack {
            Image(systemName: "bolt.batteryblock.fill")
                .font(.title2)
                .foregroundColor(.blue)
            Text("VoltGuard")
                .font(.headline)
            Spacer()
            Text("v1.0.0")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var batteryStatusSection: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Battery")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Spacer()
                Text(batteryManager.batteryInfo.chargingState.rawValue)
                    .font(.caption)
                    .foregroundColor(chargingStateColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(chargingStateColor.opacity(0.1))
                    .clipShape(Capsule())
            }

            // Battery percentage circle
            HStack {
                ZStack {
                    Circle()
                        .stroke(Color.gray.opacity(0.2), lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: CGFloat(batteryManager.batteryInfo.percentage / 100.0))
                        .stroke(
                            AngularGradient(
                                colors: [.batteryGreen, .batteryBlue],
                                center: .center
                            ),
                            style: StrokeStyle(lineWidth: 6, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.easeInOut(duration: 0.5), value: batteryManager.batteryInfo.percentage)

                    VStack(spacing: 0) {
                        Text("\(batteryManager.batteryInfo.percentageInt)")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                        Text("%")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .frame(width: 80, height: 80)

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    statRow(label: "Health", value: batteryManager.batteryInfo.batteryHealth, color: healthColor)
                    statRow(label: "Cycles", value: "\(batteryManager.batteryInfo.cycleCount)", color: .secondary)
                    statRow(label: "Temp", value: batteryManager.batteryInfo.temperature.formattedTemperature(), color: tempColor)
                    statRow(label: "Power", value: batteryManager.batteryInfo.powerSource.rawValue, color: .secondary)
                    if batteryManager.batteryInfo.wattsInput > 0 {
                        statRow(label: "Input", value: batteryManager.batteryInfo.wattsInput.formattedWatts(), color: .secondary)
                    }
                }
            }
            .padding(.vertical, 4)

            if batteryManager.batteryInfo.timeRemaining > 0 && batteryManager.batteryInfo.powerSource == .batteryPower {
                HStack {
                    Image(systemName: "clock")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("\(batteryManager.batteryInfo.timeRemaining.formattedTimeRemaining()) remaining")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                }
            }

            if batteryManager.batteryInfo.timeToFull > 0 && batteryManager.batteryInfo.isCharging {
                HStack {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("\(batteryManager.batteryInfo.timeToFull.formattedTimeRemaining()) until full")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var chargeLimitSection: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "slider.horizontal.below.square.filled.and.square")
                    .font(.caption)
                    .foregroundColor(.blue)
                Text("Charge Limit")
                    .font(.subheadline.weight(.medium))
                Spacer()

                if chargingController.isBypassed {
                    Label("Bypassed", systemImage: "forward.fill")
                        .font(.caption)
                        .foregroundColor(.orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Color.orange.opacity(0.1))
                        .clipShape(Capsule())
                }
            }

            VStack(spacing: 4) {
                HStack {
                    Text("\(Int(limitDraft))%")
                        .font(.title2)
                        .bold()
                        .foregroundColor(.blue)
                    Spacer()
                    Text("Hysteresis: \(settings.hysteresisPercentage)%")
                        .font(.caption)
                        .foregroundColor(.secondary)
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
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var actionButtonsSection: some View {
        VStack(spacing: 6) {
            if chargingController.isBypassed {
                menuButton(
                    title: "Restore Charge Limit",
                    subtitle: "Resume normal charge limiting",
                    icon: "arrow.counterclockwise.circle.fill",
                    color: .blue
                ) {
                    chargingController.resumeChargeLimit()
                }
            } else {
                menuButton(
                    title: "Charge to Full",
                    subtitle: "Temporarily bypass charge limit",
                    icon: "forward.fill",
                    color: .orange
                ) {
                    chargingController.chargeToFull()
                }
            }

            if settings.chargeLimitEnabled {
                menuButton(
                    title: "Disable Battery Protection",
                    subtitle: "Charge without limits",
                    icon: "shield.slash.fill",
                    color: .gray
                ) {
                    chargingController.toggleChargeLimit(false)
                }
            } else {
                menuButton(
                    title: "Enable Battery Protection",
                    subtitle: "Limit charging to \(settings.chargeLimitPercentage)%",
                    icon: "shield.checkered",
                    color: .green
                ) {
                    chargingController.toggleChargeLimit(true)
                }
            }

            menuButton(
                title: lowPowerModeState == .on ? "Disable Low Power Mode" : "Enable Low Power Mode",
                subtitle: lowPowerModeState == .on ? "Restore normal performance" : "Reduce power consumption",
                icon: lowPowerModeState == .on ? "sun.max.fill" : "moon.fill",
                color: lowPowerModeState == .on ? .orange : .purple
            ) {
                Task {
                    _ = await chargingController.toggleLowPowerMode()
                    await MainActor.run {
                        lowPowerModeState = chargingController.getLowPowerModeState()
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private var footerSection: some View {
        HStack(spacing: 0) {
            Toggle(isOn: $settings.launchAtLogin) {
                Label("Launch at Login", systemImage: "power")
                    .font(.caption)
            }
            .toggleStyle(.switch)
            .controlSize(.small)

            Spacer()

            Button(action: { showingSettings = true }) {
                Image(systemName: "gearshape.fill")
                    .font(.body)
                    .foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
            .help("Settings")
            .popover(isPresented: $showingSettings) {
                SettingsView()
                    .environmentObject(settings)
                    .frame(width: 600, height: 450)
            }

            Button(action: { NSApplication.shared.terminate(nil) }) {
                Image(systemName: "power")
                    .font(.body)
                    .foregroundColor(.red)
            }
            .buttonStyle(.plain)
            .help("Quit")
            .padding(.leading, 8)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // MARK: - Helpers

    private func statRow(label: String, value: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
            Text(value)
                .font(.caption)
                .foregroundColor(color)
        }
    }

    private var chargingStateColor: Color {
        switch batteryManager.batteryInfo.chargingState {
        case .charging: return .batteryGreen
        case .discharging: return .secondary
        case .paused: return .batteryYellow
        case .fullyCharged: return .batteryGreen
        case .notCharging: return .secondary
        case .unknown: return .secondary
        }
    }

    private var healthColor: Color {
        switch batteryManager.batteryInfo.batteryHealth {
        case "Normal": return .batteryGreen
        case "Good": return .batteryGreen
        case "Fair": return .batteryYellow
        case "Poor": return .batteryRed
        default: return .secondary
        }
    }

    private var tempColor: Color {
        let temp = batteryManager.batteryInfo.temperature
        if temp > 45 { return .batteryRed }
        if temp > 38 { return .batteryYellow }
        return .secondary
    }

    private func menuButton(title: String, subtitle: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundColor(color)
                    .frame(width: 24)

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.subheadline.weight(.medium))
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.03))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.primary.opacity(0.05), lineWidth: 0.5)
        )
    }
}

// MARK: - Visual Effect View

struct VisualEffectView: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.isEmphasized = true
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}
