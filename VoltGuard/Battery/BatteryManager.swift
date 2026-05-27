import Foundation

import IOKit
import IOKit.ps
import Combine
import SwiftUI

@MainActor
final class BatteryManager: ObservableObject {
    static let shared = BatteryManager()

    @Published private(set) var batteryInfo: BatteryInfo = .empty
    @Published private(set) var isLowPowerModeAvailable: Bool = true

    private var powerSourceRunLoopSource: CFRunLoopSource?
    private var timerTask: Task<Void, Never>?
    private let notificationCenter = NotificationCenter.default
    private var notificationObserver: NSObjectProtocol?

    private init() {
        startMonitoring()
    }

    deinit {
        Task { @MainActor in
            stopMonitoring()
        }
    }

    // MARK: - Public Monitoring Control

    func startMonitoring() {
        VoltGuardLogger.info("Starting battery monitoring", category: .battery)
        setupPowerSourceNotifications()
        startPeriodicUpdates()
    }

    func stopMonitoring() {
        VoltGuardLogger.info("Stopping battery monitoring", category: .battery)
        if let source = powerSourceRunLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
        }
        timerTask?.cancel()
        timerTask = nil
        if let observer = notificationObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    func refreshBatteryInfo() {
        batteryInfo = readBatteryInfo()
    }

    // MARK: - Battery Info Reading

    private func readBatteryInfo() -> BatteryInfo {
        let info = readBatteryInfoFromIOPowerSources()
        if info != .empty { return info }
        return readBatteryInfoFromIOKit()
    }

    private func readBatteryInfoFromIOPowerSources() -> BatteryInfo {
        let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue()
        guard let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] else {
            return .empty
        }

        for source in sources {
            if let description = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any] {
                let info = parsePowerSourceDescription(description)
                if info != BatteryInfo.empty { return info }
            }
        }
        return .empty
    }

    private func parsePowerSourceDescription(_ dict: [String: Any]) -> BatteryInfo {
        let currentCapacity = dict[kIOPSCurrentCapacityKey] as? Int ?? 0
        let maxCapacity = dict[kIOPSMaxCapacityKey] as? Int ?? 0
        let designCapacity = dict["DesignCapacity"] as? Int ?? maxCapacity
        let cycleCount = dict["CycleCount"] as? Int ?? 0
        let temperatureRaw = dict[kIOPSTemperatureKey] as? Int ?? 0
        let temperatureCelsius = Double(temperatureRaw) / 100.0

        let isCharging = dict[kIOPSIsChargingKey] as? Bool ?? false
        let isConnected = dict[kIOPSPowerSourceStateKey] as? String == "AC Power"
        let isCharged = dict[kIOPSIsChargedKey] as? Bool ?? false
        let isFinished = dict["IsFinishedCharging"] as? Bool ?? false

        let chargingState: ChargingState = {
            if isCharged || isFinished { return .fullyCharged }
            if isCharging { return .charging }
            if isConnected { return .paused }
            return .discharging
        }()

        let powerSource: PowerSource = isConnected ? .acPower : .batteryPower
        let wattsInput = (dict[kIOPSPowerAdapterWattsKey] as? Int).map { Double($0) } ?? 0
        let voltage = (dict[kIOPSVoltageKey] as? Int).map { Double($0) / 1000.0 } ?? 0
        let amperage = dict[kIOPSCurrentKey] as? Int ?? 0
        let timeRemaining = dict[kIOPSTimeToEmptyKey] as? Int ?? 0
        let timeToFull = dict[kIOPSTimeToFullChargeKey] as? Int ?? 0
        let health = calculateHealth(current: maxCapacity, design: designCapacity)
        let healthPct = designCapacity > 0 ? Int((Double(maxCapacity) / Double(designCapacity)) * 100.0) : 100

        return BatteryInfo(
            currentCapacity: currentCapacity,
            maxCapacity: maxCapacity,
            designCapacity: designCapacity,
            cycleCount: cycleCount,
            temperature: temperatureCelsius,
            voltage: voltage,
            amperage: amperage,
            chargingState: chargingState,
            powerSource: powerSource,
            wattsInput: wattsInput,
            timeRemaining: TimeInterval(timeRemaining * 60),
            timeToFull: TimeInterval(timeToFull * 60),
            isCharging: isCharging,
            batteryHealth: health,
            batteryHealthPercentage: healthPct
        )
    }

    private func readBatteryInfoFromIOKit() -> BatteryInfo {
        let service = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != IO_OBJECT_NULL else {
            VoltGuardLogger.debug("AppleSmartBattery service not found", category: .battery)
            return BatteryInfo.empty
        }
        defer { IOObjectRelease(service) }

        var properties: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &properties, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let props = properties?.takeRetainedValue() as? [String: Any] else {
            return BatteryInfo.empty
        }

        let currentCapacity = props["AppleRawCurrentCapacity"] as? Int ?? 0
        let maxCapacity = props["AppleRawMaxCapacity"] as? Int ?? 0
        let designCapacity = props["DesignCapacity"] as? Int ?? maxCapacity
        let cycleCount = props["CycleCount"] as? Int ?? 0

        let tempRaw = props["Temperature"] as? Int ?? 0
        let temperature = Double(tempRaw) / 100.0
        let voltage = (props["Voltage"] as? Int).map { Double($0) / 1000.0 } ?? 0
        let amperage = props["Amperage"] as? Int ?? 0

        let isChargingVal = props["IsCharging"] as? Bool ?? false
        let isConnectedVal = props["ExternalConnected"] as? Bool ?? false
        let isFullyChargedVal = props["FullyCharged"] as? Bool ?? false

        let chargingState: ChargingState
        if isFullyChargedVal || (isConnectedVal && !isChargingVal && currentCapacity >= maxCapacity - 1) {
            chargingState = .fullyCharged
        } else if isChargingVal {
            chargingState = .charging
        } else if isConnectedVal {
            chargingState = .paused
        } else {
            chargingState = .discharging
        }

        let powerSource: PowerSource = isConnectedVal ? .acPower : .batteryPower
        let wattsIn = (props["SystemPower"] as? Int).map { Double($0) / 1000.0 } ?? 0
        let timeRemaining = TimeInterval((props["TimeRemaining"] as? Int ?? 0) * 60)
        let timeToFull = TimeInterval((props["AvgTimeToFull"] as? Int ?? 0) * 60)

        let health = calculateHealth(current: maxCapacity, design: designCapacity)
        let healthPct = designCapacity > 0 ? Int((Double(maxCapacity) / Double(designCapacity)) * 100.0) : 100

        return BatteryInfo(
            currentCapacity: currentCapacity,
            maxCapacity: maxCapacity,
            designCapacity: designCapacity,
            cycleCount: cycleCount,
            temperature: temperature,
            voltage: voltage,
            amperage: amperage,
            chargingState: chargingState,
            powerSource: powerSource,
            wattsInput: wattsIn,
            timeRemaining: timeRemaining,
            timeToFull: timeToFull,
            isCharging: isChargingVal,
            batteryHealth: health,
            batteryHealthPercentage: healthPct
        )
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

        var sourceContext = CFRunLoopSourceContext()
        sourceContext.info = context
        sourceContext.perform = { _ in
            Task { @MainActor in
                BatteryManager.shared.refreshBatteryInfo()
            }
        }

        powerSourceRunLoopSource = CFRunLoopSourceCreate(kCFAllocatorDefault, 0, &sourceContext)
        if let source = powerSourceRunLoopSource {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        }

        notificationObserver = NotificationCenter.default.addObserver(
            forName: Notification.Name("NSProcessInfoPowerStateDidChangeNotification"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshBatteryInfo()
        }
    }

    private func startPeriodicUpdates() {
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                await MainActor.run {
                    self?.refreshBatteryInfo()
                }
                try? await Task.sleep(nanoseconds: 5_000_000_000)
            }
        }
    }
}

extension NSNotification.Name {
    static let batteryStateChanged = NSNotification.Name("BatteryStateChanged")
}
