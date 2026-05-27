import Foundation
import IOKit
import Combine

@MainActor
final class SleepWakeObserver: ObservableObject {
    static let shared = SleepWakeObserver()

    @Published private(set) var isSleeping: Bool = false
    @Published private(set) var isClamshellMode: Bool = false
    @Published private(set) var lastWakeDate: Date?

    private var notificationPort: IONotificationPortRef?
    private var sleepNotify: io_object_t = 0
    private var wakeNotify: io_object_t = 0
    private var clamshellNotify: io_object_t = 0

    var onSleep: (() -> Void)?
    var onWake: (() -> Void)?

    private init() {
        setupSleepWakeNotifications()
        detectClamshellMode()
    }

    private func setupSleepWakeNotifications() {
        let notifyPort = IONotificationPortCreate(kIOMasterPortDefault)
        notificationPort = notifyPort
        guard let port = notifyPort else { return }

        let runLoopSource = IONotificationPortGetRunLoopSource(port)?.takeUnretainedValue()
        if let source = runLoopSource {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        }

        let sleepCallback: IOServiceInterestCallback = { _, _, _, _ in
            Task { @MainActor in
                SleepWakeObserver.shared.isSleeping = true
                SleepWakeObserver.shared.onSleep?()
                VoltGuardLogger.info("System entering sleep", category: .powerManagement)
            }
        }

        let wakeCallback: IOServiceInterestCallback = { _, _, _, _ in
            Task { @MainActor in
                SleepWakeObserver.shared.isSleeping = false
                SleepWakeObserver.shared.lastWakeDate = Date()
                SleepWakeObserver.shared.onWake?()
                VoltGuardLogger.info("System woke from sleep", category: .powerManagement)
            }
        }

        let sleepEntry = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("IOPMrootDomain"))
        if sleepEntry != IO_OBJECT_NULL {
            var sleepNotifyRef: io_object_t = 0
            var sleepNotifyOut: io_object_t = 0
            var wakeNotifyRef: io_object_t = 0
            var wakeNotifyOut: io_object_t = 0
            IOServiceAddInterestNotification(port, sleepEntry, kIOGeneralInterest, sleepCallback, &sleepNotifyRef, &sleepNotifyOut)
            IOServiceAddInterestNotification(port, sleepEntry, "IOGeneralInterest", wakeCallback, &wakeNotifyRef, &wakeNotifyOut)
            sleepNotify = sleepNotifyOut
            wakeNotify = wakeNotifyOut
            IOObjectRelease(sleepEntry)
        }
    }

    private func detectClamshellMode() {
        let clamshellEntry = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("AppleClamshellState"))
        if clamshellEntry != IO_OBJECT_NULL {
            defer { IOObjectRelease(clamshellEntry) }
            var properties: Unmanaged<CFMutableDictionary>?
            if IORegistryEntryCreateCFProperties(clamshellEntry, &properties, kCFAllocatorDefault, 0) == KERN_SUCCESS,
               let props = properties?.takeRetainedValue() as? [String: Any] {
                let clamshellState = props["ClamshellState"] as? Bool ?? false
                let clamshellClosed = props["ClamshellClosed"] as? Bool ?? false
                isClamshellMode = clamshellState || clamshellClosed
            }
        }

        let clamshellCallback: IOServiceMatchingCallback = { _, iterator in
            Task { @MainActor in
                SleepWakeObserver.shared.detectClamshellMode()
                VoltGuardLogger.info("Clamshell state changed", category: .powerManagement)
            }
        }

        let notifyPort = IONotificationPortCreate(kIOMasterPortDefault)
        if let port = notifyPort {
            let notification = IOServiceAddMatchingNotification(port, kIOFirstMatchNotification,
                IOServiceMatching("AppleClamshellState"), clamshellCallback, nil, &clamshellNotify)
            if notification == KERN_SUCCESS {
                let runLoopSource = IONotificationPortGetRunLoopSource(port)?.takeUnretainedValue()
                if let source = runLoopSource {
                    CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
                }
            }
        }
    }

    deinit {
        if sleepNotify != 0 { IOObjectRelease(sleepNotify) }
        if wakeNotify != 0 { IOObjectRelease(wakeNotify) }
        if clamshellNotify != 0 { IOObjectRelease(clamshellNotify) }
        if let port = notificationPort {
            IONotificationPortDestroy(port)
        }
    }
}
