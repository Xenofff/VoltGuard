import Foundation

public enum ChargingState: String, Codable, CaseIterable {
    case charging = "Charging"
    case discharging = "Discharging"
    case paused = "Paused"
    case fullyCharged = "Fully Charged"
    case notCharging = "Not Charging"
    case unknown = "Unknown"
}

public enum PowerSource: String, Codable, CaseIterable {
    case acPower = "AC Power"
    case batteryPower = "Battery"
    case unknown = "Unknown"
}

public enum LowPowerModeState: Int, Codable {
    case off = 0
    case on = 1
    case unavailable = -1
}

public struct BatteryInfo: Codable, Equatable {
    public let currentCapacity: Int
    public let maxCapacity: Int
    public let designCapacity: Int
    public let cycleCount: Int
    public let temperature: Double
    public let voltage: Double
    public let amperage: Int
    public let chargingState: ChargingState
    public let powerSource: PowerSource
    public let wattsInput: Double
    public let timeRemaining: TimeInterval
    public let timeToFull: TimeInterval
    public let isCharging: Bool
    public let batteryHealth: String
    public let batteryHealthPercentage: Int

    public var percentage: Double {
        guard maxCapacity > 0 else { return 0 }
        return (Double(currentCapacity) / Double(maxCapacity)) * 100.0
    }

    public var percentageInt: Int {
        Int(round(percentage))
    }

    public var healthPercentage: Double {
        guard designCapacity > 0 else { return 100 }
        return (Double(maxCapacity) / Double(designCapacity)) * 100.0
    }

    public var degradationPercentage: Double {
        100.0 - healthPercentage
    }

    public static let empty = BatteryInfo(
        currentCapacity: 0,
        maxCapacity: 0,
        designCapacity: 0,
        cycleCount: 0,
        temperature: 0,
        voltage: 0,
        amperage: 0,
        chargingState: .unknown,
        powerSource: .unknown,
        wattsInput: 0,
        timeRemaining: 0,
        timeToFull: 0,
        isCharging: false,
        batteryHealth: "Unknown",
        batteryHealthPercentage: 0
    )

    public init(
        currentCapacity: Int,
        maxCapacity: Int,
        designCapacity: Int,
        cycleCount: Int,
        temperature: Double,
        voltage: Double,
        amperage: Int,
        chargingState: ChargingState,
        powerSource: PowerSource,
        wattsInput: Double,
        timeRemaining: TimeInterval,
        timeToFull: TimeInterval,
        isCharging: Bool,
        batteryHealth: String,
        batteryHealthPercentage: Int
    ) {
        self.currentCapacity = currentCapacity
        self.maxCapacity = maxCapacity
        self.designCapacity = designCapacity
        self.cycleCount = cycleCount
        self.temperature = temperature
        self.voltage = voltage
        self.amperage = amperage
        self.chargingState = chargingState
        self.powerSource = powerSource
        self.wattsInput = wattsInput
        self.timeRemaining = timeRemaining
        self.timeToFull = timeToFull
        self.isCharging = isCharging
        self.batteryHealth = batteryHealth
        self.batteryHealthPercentage = batteryHealthPercentage
    }
}

public struct BatterySample: Codable, Identifiable {
    public let id: UUID
    public let timestamp: Date
    public let percentage: Double
    public let temperature: Double
    public let voltage: Double
    public let amperage: Int
    public let chargingState: ChargingState
    public let cycleCount: Int
    public let maxCapacity: Int
    public let designCapacity: Int

    public init(
        percentage: Double,
        temperature: Double,
        voltage: Double,
        amperage: Int,
        chargingState: ChargingState,
        cycleCount: Int,
        maxCapacity: Int,
        designCapacity: Int
    ) {
        self.id = UUID()
        self.timestamp = Date()
        self.percentage = percentage
        self.temperature = temperature
        self.voltage = voltage
        self.amperage = amperage
        self.chargingState = chargingState
        self.cycleCount = cycleCount
        self.maxCapacity = maxCapacity
        self.designCapacity = designCapacity
    }
}

public struct ChargingSession: Codable, Identifiable {
    public let id: UUID
    public let startDate: Date
    public var endDate: Date?
    public let startPercentage: Double
    public var endPercentage: Double?
    public let maxCapacity: Int
    public var duration: TimeInterval? {
        guard let end = endDate else { return nil }
        return end.timeIntervalSince(startDate)
    }

    public init(startPercentage: Double, maxCapacity: Int) {
        self.id = UUID()
        self.startDate = Date()
        self.startPercentage = startPercentage
        self.maxCapacity = maxCapacity
    }
}

public struct ChargeLimitConfig: Codable, Equatable {
    public var enabled: Bool
    public var limitPercentage: Int
    public var hysteresisPercentage: Int
    public var isBypassed: Bool
    public var bypassUntilDate: Date?
    public var bypassMode: BypassMode

    public static let `default` = ChargeLimitConfig(
        enabled: true,
        limitPercentage: 80,
        hysteresisPercentage: 5,
        isBypassed: false,
        bypassUntilDate: nil,
        bypassMode: .manual
    )

    public init(enabled: Bool, limitPercentage: Int, hysteresisPercentage: Int, isBypassed: Bool, bypassUntilDate: Date?, bypassMode: BypassMode) {
        self.enabled = enabled
        self.limitPercentage = limitPercentage
        self.hysteresisPercentage = hysteresisPercentage
        self.isBypassed = isBypassed
        self.bypassUntilDate = bypassUntilDate
        self.bypassMode = bypassMode
    }
}

public enum BypassMode: String, Codable, CaseIterable {
    case untilUnplugged = "Until Unplugged"
    case forOneHour = "For 1 Hour"
    case untilFull = "Until Fully Charged"
    case manual = "Manual"
}

public enum MenuBarStyle: String, Codable, CaseIterable {
    case monochrome = "Monochrome"
    case colored = "Colored"
    case adaptive = "Adaptive"
}

public struct CalibrationState: Codable {
    public enum Phase: String, Codable {
        case notStarted = "Not Started"
        case charging = "Charging to 100%"
        case discharging = "Discharging to 0%"
        case recharging = "Recharging to 100%"
        case completed = "Completed"
    }

    public var phase: Phase = .notStarted
    public var startDate: Date?
    public var chargeStartPercentage: Double = 0
    public var dischageStartPercentage: Double = 0
    public var lastUpdated: Date?

    public init() {}
}
