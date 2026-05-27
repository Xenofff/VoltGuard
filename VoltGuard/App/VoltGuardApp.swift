import SwiftUI


@main
struct VoltGuardApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var settings = AppSettings.shared

    var body: some Scene {
        Settings {
            SettingsView()
                .environmentObject(settings)
        }
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About VoltGuard") {
                    NSApplication.shared.orderFrontStandardAboutPanel(nil)
                }
            }
        }
    }
}
