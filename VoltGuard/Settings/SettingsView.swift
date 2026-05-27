import SwiftUI


struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @State private var selectedTab: SettingsTab = .general

    enum SettingsTab: String, CaseIterable {
        case general = "General"
        case charging = "Charging"
        case protection = "Protection"
        case notifications = "Notifications"
        case analytics = "Analytics"
        case advanced = "Advanced"

        var icon: String {
            switch self {
            case .general: return "gearshape"
            case .charging: return "bolt"
            case .protection: return "shield"
            case .notifications: return "bell"
            case .analytics: return "chart.xyaxis"
            case .advanced: return "wrench.and.screwdriver"
            }
        }
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            GeneralSettingsView()
                .tabItem {
                    Label("General", systemImage: "gearshape")
                }
                .tag(SettingsTab.general)

            ChargingSettingsView()
                .tabItem {
                    Label("Charging", systemImage: "bolt")
                }
                .tag(SettingsTab.charging)

            ProtectionSettingsView()
                .tabItem {
                    Label("Protection", systemImage: "shield")
                }
                .tag(SettingsTab.protection)

            NotificationSettingsView()
                .tabItem {
                    Label("Notifications", systemImage: "bell")
                }
                .tag(SettingsTab.notifications)

            AnalyticsSettingsView()
                .tabItem {
                    Label("Analytics", systemImage: "chart.xyaxis")
                }
                .tag(SettingsTab.analytics)

            AdvancedSettingsView()
                .tabItem {
                    Label("Advanced", systemImage: "wrench.and.screwdriver")
                }
                .tag(SettingsTab.advanced)
        }
        .padding()
        .frame(minWidth: 500, minHeight: 400)
        .background(VisualEffectView(material: .popover, blendingMode: .behindWindow))
    }
}
