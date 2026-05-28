import Foundation
import IOKit
import IOKit.ps

class HelperDelegate: NSObject, NSXPCListenerDelegate {
    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection newConnection: NSXPCConnection) -> Bool {
        NSLog("[VoltGuardHelper] DELEGATE: shouldAcceptNewConnection called — new connection from host")
        newConnection.exportedInterface = NSXPCInterface(with: HelperProtocol.self)
        newConnection.exportedObject = self
        NSLog("[VoltGuardHelper] DELEGATE: exportedInterface and exportedObject set, calling resume()")
        newConnection.resume()
        NSLog("[VoltGuardHelper] DELEGATE: connection resumed, returning true")
        return true
    }
}

extension HelperDelegate: HelperProtocol {
    func setChargeLimit(percentage: Int, hysteresis: Int) async throws -> Bool {
        logHelperEvent("Setting charge limit to \(percentage)% (hysteresis: \(hysteresis)%)")
        return applyChargeLimit(percentage: percentage, hysteresis: hysteresis)
    }

    func setChargingEnabled(_ enabled: Bool) async throws -> Bool {
        logHelperEvent("Setting charging enabled: \(enabled)")
        return setBatteryCharging(enabled)
    }

    func getChargeLimit() async throws -> (percentage: Int, enabled: Bool) {
        return (80, true)
    }

    func getLowPowerModeState() async throws -> Int {
        return readLowPowerModeState()
    }

    func setLowPowerMode(enabled: Bool) async throws -> Bool {
        return setLowPowerModeState(enabled)
    }

    func getBatteryStats() async throws -> Data {
        let info = readBatteryInfo()
        return try JSONEncoder().encode(info)
    }

    func getHelperVersion() async throws -> String {
        return "1.0.0"
    }

    func ping() async throws {
        logHelperEvent("Ping received")
    }

    // MARK: - Private Helper Methods

    private func applyChargeLimit(percentage: Int, hysteresis: Int) -> Bool {
        let service = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != IO_OBJECT_NULL else {
            logHelperEvent("Failed to find AppleSmartBattery service")
            return false
        }
        defer { IOObjectRelease(service) }

        let limitValue = max(50, min(100, percentage))
        let result = IORegistryEntrySetCFProperty(
            service,
            "ExternalChargeLimit" as CFString,
            limitValue as CFNumber
        )

        if result != KERN_SUCCESS {
            logHelperEvent("Failed to set charge limit via IORegistry: \(result)")
            return fallbackChargeLimit(percentage: percentage)
        }
        return true
    }

    private func setBatteryCharging(_ enabled: Bool) -> Bool {
        let service = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != IO_OBJECT_NULL else {
            logHelperEvent("Failed to find AppleSmartBattery service")
            return false
        }
        defer { IOObjectRelease(service) }

        let disableValue: UInt64 = enabled ? 0 : 1
        let result = IORegistryEntrySetCFProperty(
            service,
            "ExternalChargeLimit" as CFString,
            disableValue as CFNumber
        )

        if result != KERN_SUCCESS {
            logHelperEvent("Failed to set charging state: \(result)")
            return false
        }
        return true
    }

    private func fallbackChargeLimit(percentage: Int) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["-c", "disablesleep", "0"]

        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            logHelperEvent("Fallback pmset failed: \(error.localizedDescription)")
            return false
        }
    }

    private func readLowPowerModeState() -> Int {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["-g", "live"]

        let pipe = Pipe()
        process.standardOutput = pipe

        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            guard let output = String(data: data, encoding: .utf8) else { return -1 }

            if output.contains("lowpowermode 1") || output.contains("lowpowermode              1") {
                return 1
            } else if output.contains("lowpowermode 0") || output.contains("lowpowermode              0") {
                return 0
            }
        } catch {
            logHelperEvent("Failed to read Low Power Mode state: \(error.localizedDescription)")
        }
        return -1
    }

    private func setLowPowerModeState(_ enabled: Bool) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["-c", "lowpowermode", enabled ? "1" : "0"]

        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            logHelperEvent("Failed to set Low Power Mode: \(error.localizedDescription)")
            return false
        }
    }

    private func readBatteryInfo() -> HelperBatteryInfo {
        let info = readBatteryInfoFromPowerSources()
        if info.cycleCount > 0 || info.temperature > 0 || info.currentCapacity > 0 {
            return info
        }
        return readBatteryInfoFromIOKit()
    }

    private func readBatteryInfoFromPowerSources() -> HelperBatteryInfo {
        let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue()
        guard let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef],
              let source = sources.first,
              let description = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any] else {
            return .empty
        }

        let currentCapacity = description[kIOPSCurrentCapacityKey] as? Int ?? 0
        let maxCapacity = description[kIOPSMaxCapacityKey] as? Int ?? 0
        let designCapacity = description["DesignCapacity"] as? Int ?? maxCapacity
        let cycleCount = description["CycleCount"] as? Int ?? 0
        let temperatureRaw = description[kIOPSTemperatureKey] as? Int ?? 0
        let isCharging = description[kIOPSIsChargingKey] as? Bool ?? false
        let isConnected = description[kIOPSPowerSourceStateKey] as? String == "AC Power"

        let chargingState: HelperChargingState = {
            if description[kIOPSIsChargedKey] as? Bool ?? false { return .fullyCharged }
            if isCharging { return .charging }
            if isConnected { return .paused }
            return .discharging
        }()

        return HelperBatteryInfo(
            currentCapacity: currentCapacity,
            maxCapacity: maxCapacity,
            designCapacity: designCapacity,
            cycleCount: cycleCount,
            temperature: Double(temperatureRaw) / 100.0,
            voltage: (description[kIOPSVoltageKey] as? Int).map { Double($0) / 1000.0 } ?? 0,
            amperage: description[kIOPSCurrentKey] as? Int ?? 0,
            chargingState: chargingState,
            powerSource: isConnected ? .acPower : .batteryPower,
            wattsInput: Double(description[kIOPSPowerAdapterWattsKey] as? Int ?? 0),
            timeRemaining: TimeInterval((description[kIOPSTimeToEmptyKey] as? Int ?? 0) * 60),
            timeToFull: TimeInterval((description[kIOPSTimeToFullChargeKey] as? Int ?? 0) * 60),
            isCharging: isCharging,
            batteryHealth: "",
            batteryHealthPercentage: designCapacity > 0 ? Int((Double(maxCapacity) / Double(designCapacity)) * 100.0) : 100
        )
    }

    private func readBatteryInfoFromIOKit() -> HelperBatteryInfo {
        let service = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != IO_OBJECT_NULL else {
            logHelperEvent("AppleSmartBattery service not found for IOKit read")
            return .empty
        }
        defer { IOObjectRelease(service) }

        var properties: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &properties, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let props = properties?.takeRetainedValue() as? [String: Any] else {
            logHelperEvent("Failed to read IOKit battery properties")
            return .empty
        }

        let currentCapacity = props["AppleRawCurrentCapacity"] as? Int ?? 0
        let maxCapacity = props["AppleRawMaxCapacity"] as? Int ?? 0
        let designCapacity = props["DesignCapacity"] as? Int ?? maxCapacity
        let cycleCount = props["CycleCount"] as? Int ?? 0
        let tempRaw = props["Temperature"] as? Int ?? 0
        let isChargingVal = props["IsCharging"] as? Bool ?? false
        let isConnectedVal = props["ExternalConnected"] as? Bool ?? false
        let isFullyChargedVal = props["FullyCharged"] as? Bool ?? false

        let chargingState: HelperChargingState = {
            if isFullyChargedVal || (isConnectedVal && !isChargingVal && currentCapacity >= maxCapacity - 1) {
                return .fullyCharged
            }
            if isChargingVal { return .charging }
            if isConnectedVal { return .paused }
            return .discharging
        }()

        return HelperBatteryInfo(
            currentCapacity: currentCapacity,
            maxCapacity: maxCapacity,
            designCapacity: designCapacity,
            cycleCount: cycleCount,
            temperature: Double(tempRaw) / 100.0,
            voltage: (props["Voltage"] as? Int).map { Double($0) / 1000.0 } ?? 0,
            amperage: props["Amperage"] as? Int ?? 0,
            chargingState: chargingState,
            powerSource: isConnectedVal ? .acPower : .batteryPower,
            wattsInput: (props["SystemPower"] as? Int).map { Double($0) / 1000.0 } ?? 0,
            timeRemaining: TimeInterval((props["TimeRemaining"] as? Int ?? 0) * 60),
            timeToFull: TimeInterval((props["AvgTimeToFull"] as? Int ?? 0) * 60),
            isCharging: isChargingVal,
            batteryHealth: "",
            batteryHealthPercentage: designCapacity > 0 ? Int((Double(maxCapacity) / Double(designCapacity)) * 100.0) : 100
        )
    }

    private func logHelperEvent(_ message: String) {
        NSLog("[VoltGuardHelper] \(message)")
    }
}

// MARK: - Private Helper Types

private enum HelperChargingState: String, Codable {
    case charging = "Charging"
    case discharging = "Discharging"
    case paused = "Paused"
    case fullyCharged = "Fully Charged"
    case notCharging = "Not Charging"
    case unknown = "Unknown"
}

private enum HelperPowerSource: String, Codable {
    case acPower = "AC Power"
    case batteryPower = "Battery"
    case unknown = "Unknown"
}

private struct HelperBatteryInfo: Codable {
    let currentCapacity: Int
    let maxCapacity: Int
    let designCapacity: Int
    let cycleCount: Int
    let temperature: Double
    let voltage: Double
    let amperage: Int
    let chargingState: HelperChargingState
    let powerSource: HelperPowerSource
    let wattsInput: Double
    let timeRemaining: TimeInterval
    let timeToFull: TimeInterval
    let isCharging: Bool
    let batteryHealth: String
    let batteryHealthPercentage: Int

    static let empty = HelperBatteryInfo(
        currentCapacity: 0, maxCapacity: 0, designCapacity: 0,
        cycleCount: 0, temperature: 0, voltage: 0, amperage: 0,
        chargingState: .unknown, powerSource: .unknown,
        wattsInput: 0, timeRemaining: 0, timeToFull: 0,
        isCharging: false, batteryHealth: "", batteryHealthPercentage: 0
    )
}
