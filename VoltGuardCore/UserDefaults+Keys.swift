import Foundation

extension UserDefaults {
    public enum Keys {
        public static let chargeLimitEnabled = "chargeLimitEnabled"
        public static let chargeLimitPercentage = "chargeLimitPercentage"
        public static let hysteresisPercentage = "hysteresisPercentage"
        public static let lastBatteryPercentage = "lastBatteryPercentage"
        public static let hasCompletedOnboarding = "hasCompletedOnboarding"
        public static let launchAtLogin = "launchAtLogin"
        public static let menuBarStyle = "menuBarStyle"
        public static let showPercentageInMenuBar = "showPercentageInMenuBar"
        public static let lowPowerModeEnabled = "lowPowerModeEnabled"

        public static let heatProtectionEnabled = "heatProtectionEnabled"
        public static let heatProtectionThreshold = "heatProtectionThreshold"

        public static let sailModeEnabled = "sailModeEnabled"
        public static let sailModeLow = "sailModeLow"
        public static let sailModeHigh = "sailModeHigh"

        public static let smartSchedulingEnabled = "smartSchedulingEnabled"
        public static let smartScheduleNightStart = "smartScheduleNightStart"
        public static let smartScheduleNightEnd = "smartScheduleNightEnd"
        public static let smartScheduleFullBeforeTime = "smartScheduleFullBeforeTime"

        public static let notifyOnLimitReached = "notifyOnLimitReached"
        public static let notifyOnChargingResumed = "notifyOnChargingResumed"
        public static let notifyOnHighTemperature = "notifyOnHighTemperature"
        public static let notifyOnHealthWarning = "notifyOnHealthWarning"
        public static let notifyOnCalibrationReminder = "notifyOnCalibrationReminder"
        public static let lastCalibrationDate = "lastCalibrationDate"

        public static let analyticsEnabled = "analyticsEnabled"
        public static let analyticsSampleInterval = "analyticsSampleInterval"
    }
}

@propertyWrapper
public struct UserDefault<T: Codable> {
    public let key: String
    public let defaultValue: T

    public init(_ key: String, defaultValue: T) {
        self.key = key
        self.defaultValue = defaultValue
    }

    public var wrappedValue: T {
        get {
            guard let data = UserDefaults.standard.data(forKey: key) else {
                return defaultValue
            }
            let value = try? JSONDecoder().decode(T.self, from: data)
            return value ?? defaultValue
        }
        set {
            let data = try? JSONEncoder().encode(newValue)
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

public final class AppSettings: ObservableObject {
    public static let shared = AppSettings()

    @UserDefault(UserDefaults.Keys.chargeLimitEnabled, defaultValue: false)
    public var chargeLimitEnabled: Bool {
        didSet { objectWillChange.send() }
    }

    @UserDefault(UserDefaults.Keys.chargeLimitPercentage, defaultValue: 80)
    public var chargeLimitPercentage: Int {
        didSet { objectWillChange.send() }
    }

    @UserDefault(UserDefaults.Keys.hysteresisPercentage, defaultValue: 5)
    public var hysteresisPercentage: Int {
        didSet { objectWillChange.send() }
    }

    @UserDefault(UserDefaults.Keys.launchAtLogin, defaultValue: false)
    public var launchAtLogin: Bool {
        didSet { objectWillChange.send() }
    }

    @UserDefault(UserDefaults.Keys.menuBarStyle, defaultValue: MenuBarStyle.adaptive.rawValue)
    public var menuBarStyleRaw: String {
        didSet { objectWillChange.send() }
    }

    public var menuBarStyle: MenuBarStyle {
        get { MenuBarStyle(rawValue: menuBarStyleRaw) ?? .adaptive }
        set { menuBarStyleRaw = newValue.rawValue }
    }

    @UserDefault(UserDefaults.Keys.showPercentageInMenuBar, defaultValue: true)
    public var showPercentageInMenuBar: Bool {
        didSet { objectWillChange.send() }
    }

    @UserDefault(UserDefaults.Keys.hasCompletedOnboarding, defaultValue: false)
    public var hasCompletedOnboarding: Bool {
        didSet { objectWillChange.send() }
    }

    @UserDefault(UserDefaults.Keys.heatProtectionEnabled, defaultValue: true)
    public var heatProtectionEnabled: Bool {
        didSet { objectWillChange.send() }
    }

    @UserDefault(UserDefaults.Keys.heatProtectionThreshold, defaultValue: 40.0)
    public var heatProtectionThreshold: Double {
        didSet { objectWillChange.send() }
    }

    @UserDefault(UserDefaults.Keys.sailModeEnabled, defaultValue: false)
    public var sailModeEnabled: Bool {
        didSet { objectWillChange.send() }
    }

    @UserDefault(UserDefaults.Keys.sailModeLow, defaultValue: 75)
    public var sailModeLow: Int {
        didSet { objectWillChange.send() }
    }

    @UserDefault(UserDefaults.Keys.sailModeHigh, defaultValue: 80)
    public var sailModeHigh: Int {
        didSet { objectWillChange.send() }
    }

    @UserDefault(UserDefaults.Keys.notifyOnLimitReached, defaultValue: true)
    public var notifyOnLimitReached: Bool {
        didSet { objectWillChange.send() }
    }

    @UserDefault(UserDefaults.Keys.notifyOnChargingResumed, defaultValue: true)
    public var notifyOnChargingResumed: Bool {
        didSet { objectWillChange.send() }
    }

    @UserDefault(UserDefaults.Keys.notifyOnHighTemperature, defaultValue: true)
    public var notifyOnHighTemperature: Bool {
        didSet { objectWillChange.send() }
    }

    @UserDefault(UserDefaults.Keys.notifyOnHealthWarning, defaultValue: true)
    public var notifyOnHealthWarning: Bool {
        didSet { objectWillChange.send() }
    }

    @UserDefault(UserDefaults.Keys.notifyOnCalibrationReminder, defaultValue: true)
    public var notifyOnCalibrationReminder: Bool {
        didSet { objectWillChange.send() }
    }

    @UserDefault(UserDefaults.Keys.analyticsEnabled, defaultValue: true)
    public var analyticsEnabled: Bool {
        didSet { objectWillChange.send() }
    }

    @UserDefault(UserDefaults.Keys.analyticsSampleInterval, defaultValue: 60)
    public var analyticsSampleInterval: Int {
        didSet { objectWillChange.send() }
    }

    private init() {}
}
