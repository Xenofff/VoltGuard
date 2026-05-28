import Foundation
import OSLog

enum LogCategory: String {
    case general = "General"
    case battery = "Battery"
    case charging = "Charging"
    case ui = "UI"
    case xpc = "XPC"
    case helper = "Helper"
    case menuBar = "MenuBar"
    case analytics = "Analytics"
    case notifications = "Notifications"
    case powerManagement = "PowerManagement"
    case settings = "Settings"
}

final class VoltGuardLogger {
    private static let subsystem = "com.voltguard.app"

    private static func logger(for category: LogCategory) -> Logger {
        Logger(subsystem: subsystem, category: category.rawValue)
    }

    static func debug(_ message: String, category: LogCategory = .general) {
        logger(for: category).debug("\(message, privacy: .public)")
    }

    static func info(_ message: String, category: LogCategory = .general) {
        logger(for: category).info("\(message, privacy: .public)")
    }

    static func notice(_ message: String, category: LogCategory = .general) {
        logger(for: category).notice("\(message, privacy: .public)")
    }

    static func error(_ message: String, category: LogCategory = .general) {
        logger(for: category).error("\(message, privacy: .public)")
    }

    static func fault(_ message: String, category: LogCategory = .general) {
        logger(for: category).fault("\(message, privacy: .public)")
    }

    static func logBatteryEvent(_ event: String) {
        info("[Battery] \(event)", category: .battery)
    }

    static func logChargingEvent(_ event: String) {
        info("[Charging] \(event)", category: .charging)
    }

    static func logHelperEvent(_ event: String) {
        info("[Helper] \(event)", category: .helper)
    }

    static func logError(_ error: Error, context: String, category: LogCategory = .general) {
        logger(for: category).error("\(context): \(error.localizedDescription, privacy: .public)")
    }
}
