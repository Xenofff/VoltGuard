import Foundation

import IOKit
import IOKit.ps
import Combine
import SwiftUI

// MARK: - BatteryHardwareReader

/// Reads advanced battery metrics directly from the `AppleSmartBattery` IORegistry node.
/// This is the most reliable source for cycle count, temperature, amperage, and capacity data.
private struct BatteryHardwareReader {
    struct Snapshot: Equatable {
        var cycleCount: Int?
        var temperatureCelsius: Double?
        var designCapacity: Int?
        var maxCapacity: Int?
        var currentCapacity: Int?
        var voltageVolts: Double?
        var amperageMilliamps: Int?
    }

    func readSnapshot() -> Snapshot? {
        let service = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != IO_OBJECT_NULL else {
            VoltGuardLogger.debug("AppleSmartBattery service not found", category: .battery)
            return nil
        }
        defer { IOObjectRelease(service) }

        var properties: Unmanaged<CFMutableDictionary>?
        let kr = IORegistryEntryCreateCFProperties(service, &properties, kCFAllocatorDefault, 0)
        guard kr == KERN_SUCCESS,
              let dict = properties?.takeRetainedValue() as? [String: Any] else {
            VoltGuardLogger.debug("Failed to read AppleSmartBattery properties (kern_return_t=\(kr))", category: .battery)
            return nil
        }

        func intValue(_ key: String) -> Int? {
            if let n = dict[key] as? Int { return n }
            if let n = dict[key] as? Int64 { return Int(n) }
            if let n = dict[key] as? UInt64 { return Int(clamping: n) }
            if let n = dict[key] as? NSNumber { return n.intValue }
            return nil
        }

        func doubleValue(_ key: String) -> Double? {
            if let d = dict[key] as? Double { return d }
            if let n = dict[key] as? NSNumber { return n.doubleValue }
            return nil
        }

        let cycleCount = intValue("CycleCount")

        // Temperature is reported in centi-degrees Celsius.
        let temperatureC = intValue("Temperature").map { Double($0) / 100.0 }

        let designCapacity = intValue("DesignCapacity")
        let maxCapacity = intValue("MaxCapacity")
        let currentCapacity = intValue("CurrentCapacity")

        // Voltage is typically reported in millivolts.
        let voltageV = intValue("Voltage").map { Double($0) / 1000.0 } ?? doubleValue("Voltage")

        let amperage = intValue("Amperage")

        return Snapshot(
            cycleCount: cycleCount,
            temperatureCelsius: temperatureC,
            designCapacity: designCapacity,
            maxCapacity: maxCapacity,
            currentCapacity: currentCapacity,
            voltageVolts: voltageV,
            amperageMilliamps: amperage
        )
    }
}

@MainActor
final class BatteryManager: ObservableObject {
    static let shared = BatteryManager()

    @Published private(set) var batteryInfo: BatteryInfo = .empty
    @Published private(set) var isLowPowerModeAvailable: Bool = true

    private var powerSourceRunLoopSource: CFRunLoopSource?
    private let notificationCenter = NotificationCenter.default
    private var notificationObserver: NSObjectProtocol?
    private let hardwareReader = BatteryHardwareReader()
    private var isMonitoring = false

    private init() {
        // Monitoring is started by the app lifecycle (AppDelegate).
    }

    // Singleton; no deinit cleanup needed in practice.

    // MARK: - Public Monitoring Control

    func startMonitoring() {
        guard !isMonitoring else { return }
        isMonitoring = true
        VoltGuardLogger.info("Starting battery monitoring", category: .battery)
        setupPowerSourceNotifications()
        refreshBatteryInfo()
    }

    func stopMonitoring() {
        guard isMonitoring else { return }
        isMonitoring = false
        VoltGuardLogger.info("Stopping battery monitoring", category: .battery)
        if let source = powerSourceRunLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
            powerSourceRunLoopSource = nil
        }
        if let observer = notificationObserver {
            NotificationCenter.default.removeObserver(observer)
            notificationObserver = nil
        }
    }

    func refreshBatteryInfo() {
        let info = readBatteryInfo()
        if info != batteryInfo {
            batteryInfo = info
        }
    }

    // MARK: - Battery Info Reading

    private func readBatteryInfo() -> BatteryInfo {
        let hw = hardwareReader.readSnapshot()
        let ps = readPowerSourceSnapshot()

        let currentCapacity = hw?.currentCapacity ?? ps.currentCapacity ?? 0
        let maxCapacity = hw?.maxCapacity ?? ps.maxCapacity ?? 0
        let designCapacity = hw?.designCapacity ?? ps.designCapacity ?? maxCapacity
        let cycleCount = hw?.cycleCount ?? 0

        let temperatureC = hw?.temperatureCelsius ?? 0
        let voltageV = hw?.voltageVolts ?? 0
        let amperage = hw?.amperageMilliamps ?? 0

        let isCharging = ps.isCharging ?? false
        let isConnected = ps.isConnectedToAC ?? false
        let isCharged = ps.isCharged ?? false
        let isFinished = ps.isFinishedCharging ?? false

        let chargingState: ChargingState = {
            if isCharged || isFinished { return .fullyCharged }
            if isCharging { return .charging }
            if isConnected { return .paused }
            return .discharging
        }()

        let powerSource: PowerSource = isConnected ? .acPower : .batteryPower
        let wattsInput = ps.wattsInput ?? 0
        let timeRemaining = TimeInterval((ps.timeToEmptyMinutes ?? 0) * 60)
        let timeToFull = TimeInterval((ps.timeToFullMinutes ?? 0) * 60)
        let health = calculateHealth(current: maxCapacity, design: designCapacity)
        let healthPct = designCapacity > 0 ? Int((Double(maxCapacity) / Double(designCapacity)) * 100.0) : 100

        return BatteryInfo(
            currentCapacity: currentCapacity,
            maxCapacity: maxCapacity,
            designCapacity: designCapacity,
            cycleCount: cycleCount,
            temperature: temperatureC,
            voltage: voltageV,
            amperage: amperage,
            chargingState: chargingState,
            powerSource: powerSource,
            wattsInput: wattsInput,
            timeRemaining: timeRemaining,
            timeToFull: timeToFull,
            isCharging: isCharging,
            batteryHealth: health,
            batteryHealthPercentage: healthPct
        )
    }

    private struct PowerSourceSnapshot {
        var currentCapacity: Int?
        var maxCapacity: Int?
        var designCapacity: Int?
        var isCharging: Bool?
        var isConnectedToAC: Bool?
        var isCharged: Bool?
        var isFinishedCharging: Bool?
        var wattsInput: Double?
        var timeToEmptyMinutes: Int?
        var timeToFullMinutes: Int?
    }

    private func readPowerSourceSnapshot() -> PowerSourceSnapshot {
        let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue()
        guard let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] else {
            return PowerSourceSnapshot()
        }

        for source in sources {
            guard let description = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }

            let isPresent = (description[kIOPSIsPresentKey as String] as? Bool) ?? true
            if !isPresent { continue }

            let isCharging = description[kIOPSIsChargingKey as String] as? Bool
            let isConnected = (description[kIOPSPowerSourceStateKey as String] as? String) == "AC Power"
            let isCharged = description[kIOPSIsChargedKey as String] as? Bool

            return PowerSourceSnapshot(
                currentCapacity: description[kIOPSCurrentCapacityKey as String] as? Int,
                maxCapacity: description[kIOPSMaxCapacityKey as String] as? Int,
                designCapacity: description["DesignCapacity"] as? Int,
                isCharging: isCharging,
                isConnectedToAC: isConnected,
                isCharged: isCharged,
                isFinishedCharging: description["IsFinishedCharging"] as? Bool,
                wattsInput: (description[kIOPSPowerAdapterWattsKey as String] as? Int).map { Double($0) },
                timeToEmptyMinutes: description[kIOPSTimeToEmptyKey as String] as? Int,
                timeToFullMinutes: description[kIOPSTimeToFullChargeKey as String] as? Int
            )
        }

        return PowerSourceSnapshot()
    }

    private func calculateHealth(current: Int, design: Int) -> String {
        guard design > 0 else { return "Unknown" }
        let ratio = Double(current) / Double(design)
        switch ratio {
        case ..<0.7: return "Poor"
        case ..<0.8: return "Fair"
        case ..<0.9: return "Good"
        default: return "Normal"
        }
    }

    // MARK: - Notifications

    private func setupPowerSourceNotifications() {
        let context = Unmanaged.passUnretained(self).toOpaque()
        powerSourceRunLoopSource = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let manager = Unmanaged<BatteryManager>.fromOpaque(context).takeUnretainedValue()
            Task { @MainActor in
                manager.refreshBatteryInfo()
            }
        }, context)?.takeRetainedValue()

        if let source = powerSourceRunLoopSource {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        } else {
            VoltGuardLogger.debug("Failed to create IOPS run loop notification source", category: .battery)
        }

        notificationObserver = NotificationCenter.default.addObserver(
            forName: Notification.Name("NSProcessInfoPowerStateDidChangeNotification"),
            object: nil,
            queue: nil
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshBatteryInfo()
            }
        }
    }
}

extension NSNotification.Name {
    static let batteryStateChanged = NSNotification.Name("BatteryStateChanged")
}
