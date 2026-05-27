import Foundation

@objc(HelperProtocol)
public protocol HelperProtocol {
    func setChargeLimit(percentage: Int, hysteresis: Int) async throws -> Bool
    func setChargingEnabled(_ enabled: Bool) async throws -> Bool
    func getChargeLimit() async throws -> (percentage: Int, enabled: Bool)
    func getLowPowerModeState() async throws -> Int
    func setLowPowerMode(enabled: Bool) async throws -> Bool
    func getBatteryStats() async throws -> Data
    func getHelperVersion() async throws -> String
    func ping() async throws
}
