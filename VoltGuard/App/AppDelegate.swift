import AppKit

import SwiftUI
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menuBarController: MenuBarController?
    private var settingsWindowController: NSWindowController?
    private var batteryManager = BatteryManager.shared
    private var chargingController = ChargingController.shared
    private var analyticsManager = BatteryAnalyticsManager.shared
    private var sleepObserver = SleepWakeObserver.shared
    private var notificationManager = NotificationManager.shared
    private var helperManager = HelperManager.shared
    private let settings = AppSettings.shared

    private var chargingUpdateTask: Task<Void, Never>?
    private var hardwareCompatChecked = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        VoltGuardLogger.info("VoltGuard starting up", category: .general)
        NSApp.setActivationPolicy(.accessory)

        setupMainMenu()
        setupMenuBar()
        setupServices()
        setupSleepWakeHandlers()
        checkHardwareCompatibility()
        checkFirstLaunch()
        startChargingMonitor()

        VoltGuardLogger.info("VoltGuard startup complete", category: .general)
    }

    func applicationWillTerminate(_ notification: Notification) {
        chargingUpdateTask?.cancel()
        VoltGuardLogger.info("VoltGuard shutting down", category: .general)
    }

    // MARK: - Setup

    private func setupMenuBar() {
        menuBarController = MenuBarController()
    }

    private func setupServices() {
        batteryManager.startMonitoring()
    }

    private func setupSleepWakeHandlers() {
        sleepObserver.onSleep = {
            VoltGuardLogger.info("Sleep detected, saving analytics state", category: .powerManagement)
        }

        sleepObserver.onWake = { [weak self] in
            VoltGuardLogger.info("Wake detected, refreshing state", category: .powerManagement)
            self?.batteryManager.refreshBatteryInfo()
            self?.chargingController.updateChargingState()
        }
    }

    private func checkHardwareCompatibility() {
        guard !hardwareCompatChecked else { return }
        hardwareCompatChecked = true

        if !isBatteryPresent() {
            VoltGuardLogger.notice("No battery detected. Some features will be limited.", category: .battery)
        }
    }

    private func isBatteryPresent() -> Bool {
        let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue()
        guard let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] else {
            return false
        }
        return !sources.isEmpty
    }

    private func checkFirstLaunch() {
        guard !settings.hasCompletedOnboarding else { return }
        showOnboarding()
    }

    private func showOnboarding() {
        let hostingController = NSHostingController(rootView: OnboardingView().environmentObject(settings))
        let window = NSWindow(contentViewController: hostingController)
        window.title = "Welcome to VoltGuard"
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        settingsWindowController = NSWindowController(window: window)
    }

    private func startChargingMonitor() {
        chargingUpdateTask = Task { [weak self] in
            while !Task.isCancelled {
                await MainActor.run {
                    self?.chargingController.updateChargingState()
                }
                try? await Task.sleep(nanoseconds: 10_000_000_000)
            }
        }
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu

        appMenu.addItem(NSMenuItem(title: "About VoltGuard", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: ""))
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(NSMenuItem(title: "Settings...", action: #selector(showSettings), keyEquivalent: ","))
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        NSApp.mainMenu = mainMenu
    }

    @objc private func showSettings() {
        if let existing = NSApp.windows.first(where: { $0.title == "Settings" }) {
            existing.makeKeyAndOrderFront(nil)
            return
        }

        let hostingController = NSHostingController(rootView: SettingsView().environmentObject(settings))
        let window = NSWindow(contentViewController: hostingController)
        window.title = "Settings"
        window.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 600, height: 450))
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
