import Foundation
import UserNotifications

// MARK: - NotificationManager
//
// Local notifications only — no APNs / no server. Sends a friendly daily
// nudge with a random prompt suggestion. Users opt in via Settings.
// Uses UNUserNotificationCenter (no aps-environment entitlement required).

@Observable
final class NotificationManager {

    static let shared = NotificationManager()

    /// Persistent opt-in flag, kept in UserDefaults so it survives cold launches.
    var isDailyReminderEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: dailyReminderKey) }
        set {
            UserDefaults.standard.set(newValue, forKey: dailyReminderKey)
            if newValue {
                scheduleDailyReminder()
            } else {
                cancelDailyReminder()
            }
        }
    }

    private let dailyReminderKey = "notif.dailyReminderEnabled"
    private let dailyReminderID  = "notif.dailyPromptReminder"

    private init() {}

    // MARK: - Permission

    /// Request local-notification authorization. Safe to call multiple times.
    /// Returns whether the user granted permission.
    @discardableResult
    func requestAuthorizationIfNeeded() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let current = await center.notificationSettings()
        switch current.authorizationStatus {
        case .notDetermined:
            do {
                return try await center.requestAuthorization(options: [.alert, .sound, .badge])
            } catch {
                return false
            }
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        @unknown default:
            return false
        }
    }

    // MARK: - Scheduling

    /// Schedule a daily local notification at 10 AM local time.
    /// Idempotent — replaces any existing reminder.
    func scheduleDailyReminder() {
        Task {
            let granted = await requestAuthorizationIfNeeded()
            guard granted else { return }

            let center = UNUserNotificationCenter.current()
            center.removePendingNotificationRequests(withIdentifiers: [dailyReminderID])

            let content = UNMutableNotificationContent()
            content.title = String(localized: "Your daily prompt")
            content.body  = String(localized: "Tap to discover today's featured prompt.")
            content.sound = .default

            var triggerDate = DateComponents()
            triggerDate.hour = 10
            triggerDate.minute = 0

            let trigger = UNCalendarNotificationTrigger(dateMatching: triggerDate, repeats: true)
            let request = UNNotificationRequest(
                identifier: dailyReminderID,
                content: content,
                trigger: trigger
            )
            try? await center.add(request)
        }
    }

    func cancelDailyReminder() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: [dailyReminderID]
        )
    }
}
