import AppKit

import SwiftUI

import Combine

@MainActor
final class MenuBarController: NSObject {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var settings: AppSettings { AppSettings.shared }
    private var batteryManager: BatteryManager { BatteryManager.shared }
    private var chargingController: ChargingController { ChargingController.shared }
    private var isPopoverShown: Bool = false
    private var eventMonitor: Any?

    override init() {
        super.init()
        setupStatusItem()
        setupPopover()
        setupObservers()
        updateIcon()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem?.button?.action = #selector(togglePopover)
        statusItem?.button?.target = self
        statusItem?.button?.imagePosition = .imageLeft
        statusItem?.button?.imageHugsTitle = true
    }

    private func setupPopover() {
        popover = NSPopover()
        popover.contentSize = NSSize(width: 320, height: 520)
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(
            rootView: MenuBarPopoverView()
                .environmentObject(settings)
        )
    }

    private var cancellables = Set<AnyCancellable>()

    private func setupObservers() {
        batteryManager.$batteryInfo
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateIcon()
                self?.updateTitle()
            }
            .store(in: &cancellables)
    }

    @objc private func togglePopover() {
        if isPopoverShown {
            dismissPopover()
        } else {
            showPopover()
        }
    }

    private func showPopover() {
        guard let button = statusItem?.button, !isPopoverShown else { return }

        popover.contentViewController = NSHostingController(
            rootView: MenuBarPopoverView()
                .environmentObject(settings)
        )

        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        isPopoverShown = true

        if let window = popover.contentViewController?.view.window {
            window.makeKey()
        }

        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self = self, let popoverWindow = self.popover.contentViewController?.view.window else {
                return event
            }
            if event.window != popoverWindow {
                self.dismissPopover()
            }
            return event
        }
    }

    func dismissPopover() {
        guard isPopoverShown else { return }
        popover.performClose(nil)
        isPopoverShown = false

        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }

    private func updateIcon() {
        let info = batteryManager.batteryInfo
        let style = settings.menuBarStyle
        let percentage = info.percentageInt

        let config = NSImage.SymbolConfiguration(pointSize: 18, weight: .regular)
        let symbolName = symbolForState(info: info, style: style)
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Battery \(percentage)%")

        if style == .colored {
            image?.withSymbolConfiguration(config)
        } else if style == .monochrome {
            image?.withSymbolConfiguration(config)
        } else {
            _ = {
                if percentage < 20 { return NSColor.systemRed }
                if percentage < 50 { return NSColor.systemYellow }
                if info.isCharging { return NSColor.systemGreen }
                return NSColor.controlTextColor
            }()
            image?.withSymbolConfiguration(config)
        }

        statusItem?.button?.image = image
    }

    private func updateTitle() {
        guard settings.showPercentageInMenuBar else {
            statusItem?.button?.title = ""
            return
        }

        let info = batteryManager.batteryInfo
        let percentage = info.percentageInt

        if info.isCharging {
            statusItem?.button?.title = "\(percentage)% ⚡"
        } else {
            statusItem?.button?.title = "\(percentage)%"
        }
    }

    private func symbolForState(info: BatteryInfo, style: MenuBarStyle) -> String {
        let pct = info.percentageInt

        if info.isCharging {
            if pct >= 90 { return "battery.100.bolt" }
            if pct >= 50 { return "battery.75.bolt" }
            if pct >= 25 { return "battery.50.bolt" }
            return "battery.25.bolt"
        }

        if pct >= 90 { return "battery.100" }
        if pct >= 50 { return "battery.75" }
        if pct >= 25 { return "battery.50" }
        if pct >= 10 { return "battery.25" }

        return "battery.0"
    }

    func showSettings() {
        dismissPopover()
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
    }
}
