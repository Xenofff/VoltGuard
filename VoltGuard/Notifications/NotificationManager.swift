import Foundation

import UserNotifications
import SwiftUI

@MainActor
final class NotificationManager: NSObject, ObservableObject {
    static let shared = NotificationManager()

    @Published private(set) var isAuthorized: Bool = false

    private override init() {
        super.init()
        Task { await requestAuthorization() }
    }

    func requestAuthorization() async {
        let center = UNUserNotificationCenter.current()
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            isAuthorized = granted
            if granted {
                center.delegate = self
                VoltGuardLogger.info("Notification authorization granted", category: .notifications)
            } else {
                VoltGuardLogger.info("Notification authorization denied", category: .notifications)
            }
        } catch {
            VoltGuardLogger.logError(error, context: "Failed to request notification authorization", category: .notifications)
        }
    }

    func sendNotification(title: String, body: String, subtitle: String? = nil, sound: Bool = true) {
        let settings = AppSettings.shared
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        if let sub = subtitle { content.subtitle = sub }
        if sound { content.sound = .default }

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                VoltGuardLogger.logError(error, context: "Failed to send notification", category: .notifications)
            }
        }
    }

    func sendBatteryLimitReached(percentage: Int) {
        guard AppSettings.shared.notifyOnLimitReached else { return }
        sendNotification(
            title: "Charge Limit Reached",
            body: "Battery charged to \(percentage)%. Charging has been paused."
        )
    }

    func sendChargingResumed(percentage: Int) {
        guard AppSettings.shared.notifyOnChargingResumed else { return }
        sendNotification(
            title: "Charging Resumed",
            body: "Battery dropped to \(percentage)%. Charging has resumed."
        )
    }

    func sendHighTemperatureWarning(temp: Double) {
        guard AppSettings.shared.notifyOnHighTemperature else { return }
        sendNotification(
            title: "High Battery Temperature",
            body: "Battery temperature is \(temp.formattedTemperature()). Consider pausing charging."
        )
    }

    func sendHealthWarning(health: String, percentage: Int) {
        guard AppSettings.shared.notifyOnHealthWarning else { return }
        sendNotification(
            title: "Battery Health Warning",
            body: "Battery health is \(health) (\(percentage)%). Consider servicing your battery."
        )
    }

    func sendCalibrationReminder() {
        guard AppSettings.shared.notifyOnCalibrationReminder else { return }
        sendNotification(
            title: "Calibration Reminder",
            body: "It's been a while since your last battery calibration. Consider running the Calibration Assistant."
        )
    }
}

// MARK: - UNUserNotificationCenterDelegate
extension NotificationManager: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}
