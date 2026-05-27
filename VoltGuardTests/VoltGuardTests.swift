import XCTest
import SwiftUI
@testable import VoltGuard

final class VoltGuardTests: XCTestCase {
    var batteryManager: BatteryManager!
    var chargingController: ChargingController!
    var settings: AppSettings!

    @MainActor override func setUp() {
        super.setUp()
        batteryManager = BatteryManager.shared
        chargingController = ChargingController.shared
        settings = AppSettings.shared
    }

    override func tearDown() {
        batteryManager = nil
        chargingController = nil
        settings = nil
        super.tearDown()
    }

    func testBatteryModelInitialization() {
        let info = BatteryInfo(
            currentCapacity: 4000,
            maxCapacity: 5000,
            designCapacity: 5000,
            cycleCount: 150,
            temperature: 30.5,
            voltage: 12.3,
            amperage: 1000,
            chargingState: .charging,
            powerSource: .acPower,
            wattsInput: 60.0,
            timeRemaining: 0,
            timeToFull: 3600,
            isCharging: true,
            batteryHealth: "Normal",
            batteryHealthPercentage: 100
        )

        XCTAssertEqual(info.percentage, 80.0, accuracy: 0.01)
        XCTAssertEqual(info.percentageInt, 80)
        XCTAssertEqual(info.healthPercentage, 100, accuracy: 0.01)
        XCTAssertEqual(info.degradationPercentage, 0, accuracy: 0.01)
    }

    func testBatteryDegradationCalculation() {
        let info = BatteryInfo(
            currentCapacity: 3500,
            maxCapacity: 3500,
            designCapacity: 5000,
            cycleCount: 500,
            temperature: 25,
            voltage: 11.5,
            amperage: -500,
            chargingState: .discharging,
            powerSource: .batteryPower,
            wattsInput: 0,
            timeRemaining: 7200,
            timeToFull: 0,
            isCharging: false,
            batteryHealth: "Fair",
            batteryHealthPercentage: 70
        )

        XCTAssertEqual(info.healthPercentage, 70, accuracy: 0.01)
        XCTAssertEqual(info.degradationPercentage, 30, accuracy: 0.01)
    }

    func testChargingStateEnum() {
        XCTAssertEqual(ChargingState.allCases.count, 6)
        XCTAssertEqual(ChargingState.charging.rawValue, "Charging")
        XCTAssertEqual(ChargingState.paused.rawValue, "Paused")
        XCTAssertEqual(ChargingState.fullyCharged.rawValue, "Fully Charged")
    }

    func testPowerSourceEnum() {
        XCTAssertEqual(PowerSource.acPower.rawValue, "AC Power")
        XCTAssertEqual(PowerSource.batteryPower.rawValue, "Battery")
    }

    func testChargeLimitConfig() {
        let config = ChargeLimitConfig.default
        XCTAssertEqual(config.limitPercentage, 80)
        XCTAssertEqual(config.hysteresisPercentage, 5)
        XCTAssertFalse(config.isBypassed)
        XCTAssertTrue(config.enabled)
    }

    func testUserDefaultsStorage() {
        let defaults = UserDefaults.standard
        let testKey = "com.voltguard.test"

        defaults.set(80, forKey: testKey)
        XCTAssertEqual(defaults.integer(forKey: testKey), 80)

        defaults.removeObject(forKey: testKey)
    }

    @MainActor func testSettingsPersistence() {
        settings.chargeLimitPercentage = 75
        let saved = settings.chargeLimitPercentage
        XCTAssertEqual(saved, 75)

        settings.chargeLimitPercentage = 80
        XCTAssertEqual(settings.chargeLimitPercentage, 80)
    }

    func testPercentageFormatting() {
        let pct = 75.5
        XCTAssertEqual(pct.formattedPercentage(), "75.5%")
    }

    func testWattsFormatting() {
        let watts = 60.0
        XCTAssertEqual(watts.formattedWatts(), "60.0 W")
    }

    func testTemperatureFormatting() {
        let temp = 35.5
        XCTAssertEqual(temp.formattedTemperature(), "35.5°C")
    }

    func testTimeRemainingFormatting() {
        let time1: TimeInterval = 3660
        XCTAssertEqual(time1.formattedTimeRemaining(), "1h 1m")

        let time2: TimeInterval = 1800
        XCTAssertEqual(time2.formattedTimeRemaining(), "30m")

        let time3: TimeInterval = 0
        XCTAssertEqual(time3.formattedTimeRemaining(), "--")
    }

    func testBatteryColorMapping() {
        let lowColor = Color.batteryColor(for: 15)
        let midColor = Color.batteryColor(for: 35)
        let highColor = Color.batteryColor(for: 80)

        // Colors should be different
        XCTAssertNotEqual(lowColor, midColor)
        XCTAssertNotEqual(midColor, highColor)
    }

    func testHealthColorMapping() {
        let poor = Color.healthColor(for: 70)
        let fair = Color.healthColor(for: 85)
        let good = Color.healthColor(for: 95)

        XCTAssertNotEqual(poor, fair)
        XCTAssertNotEqual(fair, good)
    }

    func testAnalyticsPeriod() {
        XCTAssertEqual(AnalyticsPeriod.allCases.count, 3)
        XCTAssertEqual(AnalyticsPeriod.day.rawValue, "Day")
        XCTAssertEqual(AnalyticsPeriod.week.rawValue, "Week")
        XCTAssertEqual(AnalyticsPeriod.month.rawValue, "Month")
    }

    func testBypassMode() {
        XCTAssertEqual(BypassMode.allCases.count, 4)
        XCTAssertEqual(BypassMode.untilUnplugged.rawValue, "Until Unplugged")
        XCTAssertEqual(BypassMode.untilFull.rawValue, "Until Fully Charged")
    }

    func testMenuBarStyle() {
        XCTAssertEqual(MenuBarStyle.allCases.count, 3)
        XCTAssertEqual(MenuBarStyle.monochrome.rawValue, "Monochrome")
        XCTAssertEqual(MenuBarStyle.colored.rawValue, "Colored")
        XCTAssertEqual(MenuBarStyle.adaptive.rawValue, "Adaptive")
    }

    func testCalibrationState() {
        var state = CalibrationState()
        XCTAssertEqual(state.phase, .notStarted)

        state.phase = .charging
        XCTAssertEqual(state.phase, .charging)

        state.phase = .completed
        XCTAssertEqual(state.phase, .completed)
    }
}
