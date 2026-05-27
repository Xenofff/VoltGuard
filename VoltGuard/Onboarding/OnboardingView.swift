import SwiftUI

import UserNotifications


struct OnboardingView: View {
    @EnvironmentObject var settings: AppSettings
    @State private var currentPage = 0
    @State private var showingBatteryPermission = false
    @State private var showingNotificationsPermission = false

    private let totalPages = 4

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $currentPage) {
                welcomePage.tag(0)
                featuresPage.tag(1)
                permissionsPage.tag(2)
                readyPage.tag(3)
            }
            .modifier(IndexOnlyTabView())
            .frame(height: 350)

            Divider()

            HStack {
                if currentPage > 0 {
                    Button("Back") {
                        withAnimation { currentPage -= 1 }
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                Text("\(currentPage + 1) of \(totalPages)")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Spacer()

                if currentPage < totalPages - 1 {
                    Button("Continue") {
                        withAnimation { currentPage += 1 }
                        if currentPage == 2 {
                            requestPermissions()
                        }
                    }
                    .conditionalBorderedProminent()
                } else {
                    Button("Get Started") {
                        settings.hasCompletedOnboarding = true
                        NSApplication.shared.keyWindow?.close()
                    }
                    .conditionalBorderedProminent()
                }
            }
            .padding()
        }
        .frame(width: 420)
        .background(VisualEffectView(material: .popover, blendingMode: .behindWindow))
    }

    private var welcomePage: some View {
        VStack(spacing: 20) {
            Image(systemName: "bolt.batteryblock.fill")
                .font(.system(size: 60))
                .foregroundColor(.blue)

            Text("Welcome to VoltGuard")
                .font(.title)
                .bold()

            Text("Take control of your MacBook's battery health.\nVoltGuard helps you extend battery lifespan with intelligent charge management.")
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding()
    }

    private var featuresPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("What You Can Do")
                .font(.title2)
                .bold()
                .padding(.bottom, 4)

            FeatureRow(icon: "battery.100.bolt", color: .green, title: "Charge Limiting", description: "Set a max charge percentage to reduce battery wear")
            FeatureRow(icon: "thermometer.sun", color: .orange, title: "Heat Protection", description: "Automatically pause charging when battery gets hot")
            FeatureRow(icon: "chart.line.uptrend.xyaxis", color: .blue, title: "Battery Analytics", description: "Track battery health, cycles, and charging patterns")
            FeatureRow(icon: "moon.fill", color: .purple, title: "Low Power Mode", description: "Toggle Low Power Mode directly from the menu bar")
            FeatureRow(icon: "calendar.badge.clock", color: Color(red: 0, green: 0.5, blue: 0.5), title: "Smart Scheduling", description: "Schedule optimal charging times automatically")
        }
        .padding()
    }

    private var permissionsPage: some View {
        VStack(spacing: 16) {
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 40))
                .foregroundColor(.blue)

            Text("Permissions")
                .font(.title2)
                .bold()

            Text("VoltGuard needs a few permissions to work properly.")
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            VStack(spacing: 12) {
                PermissionRow(
                    icon: "bell.fill",
                    title: "Notifications",
                    description: "Get alerts for charge limits, temperature, and health",
                    isGranted: showingNotificationsPermission
                )

                PermissionRow(
                    icon: "bolt.circle.fill",
                    title: "Battery Access",
                    description: "Monitor battery status and manage charging",
                    isGranted: true
                )
            }
            .padding(.top, 8)
        }
        .padding()
    }

    private var readyPage: some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 60))
                .foregroundColor(.green)

            Text("You're All Set!")
                .font(.title)
                .bold()

            Text("VoltGuard is ready to protect your battery.\nLook for the battery icon in your menu bar.")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)

            Text("Tip: Start by setting a charge limit of 80% for optimal battery lifespan.")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.top, 8)
        }
        .padding()
    }

    private func requestPermissions() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            Task { @MainActor in
                showingNotificationsPermission = granted
            }
        }
    }
}

struct FeatureRow: View {
    let icon: String
    let color: Color
    let title: String
    let description: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(color)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}

struct PermissionRow: View {
    let icon: String
    let title: String
    let description: String
    let isGranted: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(isGranted ? .green : Color.secondary)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            Image(systemName: isGranted ? "checkmark.circle.fill" : "circle")
                .foregroundColor(isGranted ? .green : Color.secondary)
        }
    }
}

struct IndexOnlyTabView: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 13.0, *) {
            content.tabViewStyle(.automatic)
        } else {
            content
        }
    }
}

