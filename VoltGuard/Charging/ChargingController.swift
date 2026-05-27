import Foundation

import IOKit
import IOKit.pwr_mgt
import Combine
import SwiftUI

@MainActor
final class ChargingController: ObservableObject {
    static let shared = ChargingController()

    @Published private(set) var chargeLimitConfig: ChargeLimitConfig
    @Published private(set) var isBypassed: Bool = false
    @Published private(set) var bypassTimerRemaining: TimeInterval = 0

    private var settings: AppSettings { AppSettings.shared }
    private var batteryManager: BatteryManager { BatteryManager.shared }
    private var timerCancellable: AnyCancellable?
    private var bypassTimer: Timer?
    private var chargingPaused = false

    private init() {
        chargeLimitConfig = .default
        setupFromSettings()
    }

    private func setupFromSettings() {
        chargeLimitConfig.enabled = settings.chargeLimitEnabled
        chargeLimitConfig.limitPercentage = settings.chargeLimitPercentage
        chargeLimitConfig.hysteresisPercentage = settings.hysteresisPercentage
    }

    func updateLimit(newLimit: Int) {
        guard newLimit >= 50 && newLimit <= 100 else { return }
        settings.chargeLimitPercentage = newLimit
        chargeLimitConfig.limitPercentage = newLimit
        VoltGuardLogger.logChargingEvent("Charge limit updated to \(newLimit)%")
        applyChargeLimit()
    }

    func toggleChargeLimit(_ enabled: Bool) {
        settings.chargeLimitEnabled = enabled
        chargeLimitConfig.enabled = enabled
        VoltGuardLogger.logChargingEvent("Charge limit \(enabled ? "enabled" : "disabled")")
        if enabled {
            applyChargeLimit()
        } else {
            disableChargeLimit()
        }
    }

    // MARK: - Charge Bypass

    func bypassTemporarily(mode: BypassMode) {
        chargeLimitConfig.isBypassed = true
        chargeLimitConfig.bypassMode = mode
        isBypassed = true
        VoltGuardLogger.logChargingEvent("Charge limit bypassed: \(mode.rawValue)")

        disableChargeLimit()

        switch mode {
        case .forOneHour:
            scheduleBypassTimer(duration: 3600)
        case .untilFull:
            chargeLimitConfig.bypassUntilDate = .distantFuture
        case .untilUnplugged:
            chargeLimitConfig.bypassUntilDate = .distantFuture
        case .manual:
            chargeLimitConfig.bypassUntilDate = nil
        }

        NotificationManager.shared.sendNotification(
            title: "Charge Limit Bypassed",
            body: "Charging will continue to full. Mode: \(mode.rawValue)"
        )
    }

    func resumeChargeLimit() {
        chargeLimitConfig.isBypassed = false
        chargeLimitConfig.bypassUntilDate = nil
        isBypassed = false
        bypassTimer?.invalidate()
        bypassTimer = nil
        VoltGuardLogger.logChargingEvent("Charge limit resumed")

        if chargeLimitConfig.enabled {
            applyChargeLimit()
        }

        NotificationManager.shared.sendNotification(
            title: "Charge Limit Restored",
            body: "Charge limit of \(chargeLimitConfig.limitPercentage)% has been restored."
        )
    }

    private func scheduleBypassTimer(duration: TimeInterval) {
        bypassTimer?.invalidate()
        let endDate = Date().addingTimeInterval(duration)
        chargeLimitConfig.bypassUntilDate = endDate

        bypassTimer = Timer.scheduledTimer(
            timeInterval: 1,
            target: self,
            selector: #selector(bypassTimerFired(_:)),
            userInfo: endDate,
            repeats: true
        )
    }

    @objc private func bypassTimerFired(_ timer: Timer) {
        guard let endDate = timer.userInfo as? Date else { return }
        let remaining = endDate.timeIntervalSince(Date())
        if remaining <= 0 {
            resumeChargeLimit()
            timer.invalidate()
        } else {
            Task { @MainActor in
                self.bypassTimerRemaining = remaining
            }
        }
    }

    // MARK: - Charge Limit Application

    private func applyChargeLimit() {
        guard chargeLimitConfig.enabled else { return }
        let limit = chargeLimitConfig.limitPercentage
        let hysteresis = chargeLimitConfig.hysteresisPercentage
        let resumeAt = limit - hysteresis

        VoltGuardLogger.logChargingEvent("Applying charge limit: stop at \(limit)%, resume at \(resumeAt)%")

        let info = batteryManager.batteryInfo
        if info.percentage >= Double(limit) && info.isCharging {
            pauseCharging()
        } else if info.percentage <= Double(resumeAt) && !info.isCharging && info.powerSource == .acPower {
            resumeCharging()
        }
    }

    private func disableChargeLimit() {
        VoltGuardLogger.logChargingEvent("Charge limit disabled")
        if chargingPaused {
            resumeCharging()
        }
    }

    // MARK: - Low-Level Charging Control

    private func pauseCharging() {
        chargingPaused = true
        VoltGuardLogger.logChargingEvent("Pausing charging")

        let result = setChargingEnabled(false)
        if result {
            NotificationManager.shared.sendNotification(
                title: "Charge Limit Reached",
                body: "Battery at \(chargeLimitConfig.limitPercentage)%. Charging paused."
            )
        }
    }

    private func resumeCharging() {
        chargingPaused = false
        VoltGuardLogger.logChargingEvent("Resuming charging")
        let result = setChargingEnabled(true)
        if result {
            NotificationManager.shared.sendNotification(
                title: "Charging Resumed",
                body: "Battery dropped below \(chargeLimitConfig.limitPercentage - chargeLimitConfig.hysteresisPercentage)%. Charging resumed."
            )
        }
    }

    func setChargingEnabled(_ enabled: Bool) -> Bool {
        let service = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != IO_OBJECT_NULL else {
            VoltGuardLogger.logChargingEvent("Failed to find AppleSmartBattery service")
            return false
        }
        defer { IOObjectRelease(service) }

        let disable: UInt64 = enabled ? 0 : 1
        let ret = IORegistryEntrySetCFProperty(service, "ExternalChargeLimit" as CFString, disable as CFNumber)
        if ret != KERN_SUCCESS {
            VoltGuardLogger.logChargingEvent("Failed to set ExternalChargeLimit: \(ret)")
            return false
        }

        return true
    }

    func setChargeLimitViaPM(_ limitPercent: Int) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["-c", "disablesleep", "0"]

        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            VoltGuardLogger.logError(error, context: "Failed to execute pmset", category: .charging)
            return false
        }
    }

    // MARK: - Sail Mode

    func checkSailMode() {
        guard settings.sailModeEnabled else { return }
        let info = batteryManager.batteryInfo
        let sailLow = settings.sailModeLow
        let sailHigh = settings.sailModeHigh

        if info.percentage >= Double(sailHigh) && info.isCharging {
            pauseCharging()
        } else if info.percentage <= Double(sailLow) && !info.isCharging && info.powerSource == .acPower {
            resumeCharging()
        }
    }

    // MARK: - Heat Protection

    func checkHeatProtection() {
        guard settings.heatProtectionEnabled else { return }
        let info = batteryManager.batteryInfo
        let threshold = settings.heatProtectionThreshold

        if info.temperature >= threshold && info.isCharging {
            pauseCharging()
            NotificationManager.shared.sendNotification(
                title: "Heat Protection Active",
                body: "Battery temperature \(info.temperature.formattedTemperature()) exceeds threshold. Charging paused."
            )
            VoltGuardLogger.logChargingEvent("Heat protection: charging paused at \(info.temperature)°C")
        } else if info.temperature < threshold - 2.0 && chargingPaused && !chargeLimitConfig.isBypassed {
            resumeCharging()
        }
    }

    // MARK: - Update Cycle

    func updateChargingState() {
        if isBypassed {
            checkBypassExpiry()
            return
        }

        if chargeLimitConfig.enabled {
            checkAndApplyLimit()
        }

        if settings.sailModeEnabled {
            checkSailMode()
        }

        if settings.heatProtectionEnabled {
            checkHeatProtection()
        }
    }

    private func checkBypassExpiry() {
        guard let untilDate = chargeLimitConfig.bypassUntilDate,
              untilDate != .distantFuture else { return }
        if Date() >= untilDate {
            resumeChargeLimit()
        }
    }

    private func checkAndApplyLimit() {
        let info = batteryManager.batteryInfo
        let limit = chargeLimitConfig.limitPercentage
        let hysteresis = chargeLimitConfig.hysteresisPercentage
        let resumeAt = limit - hysteresis

        if info.percentage >= Double(limit) && info.isCharging {
            pauseCharging()
        } else if info.percentage <= Double(resumeAt) && chargingPaused && info.powerSource == .acPower {
            resumeCharging()
        }
    }

    func chargeToFull() {
        bypassTemporarily(mode: .untilFull)
    }

    // MARK: - Low Power Mode

    func toggleLowPowerMode() async -> Bool {
        let currentState = getLowPowerModeState()
        let newState = currentState != .on

        if #available(macOS 12, *) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
            process.arguments = ["-c", "lowpowermode", newState ? "1" : "0"]

            do {
                try process.run()
                process.waitUntilExit()
                if process.terminationStatus == 0 {
                    VoltGuardLogger.logChargingEvent("Low Power Mode \(newState ? "enabled" : "disabled")")
                    return true
                }
            } catch {
                VoltGuardLogger.logError(error, context: "Failed to toggle Low Power Mode", category: .powerManagement)
            }
        } else {
            VoltGuardLogger.logChargingEvent("Low Power Mode not available on this macOS version")
        }
        return false
    }

    func getLowPowerModeState() -> LowPowerModeState {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["-g", "live"]

        let pipe = Pipe()
        process.standardOutput = pipe

        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            guard let output = String(data: data, encoding: .utf8) else { return .unavailable }

            if output.contains("lowpowermode 1") || output.contains("lowpowermode              1") {
                return .on
            } else if output.contains("lowpowermode 0") || output.contains("lowpowermode              0") {
                return .off
            }
        } catch {
            VoltGuardLogger.logError(error, context: "Failed to read Low Power Mode state", category: .powerManagement)
        }

        return .unavailable
    }
}
