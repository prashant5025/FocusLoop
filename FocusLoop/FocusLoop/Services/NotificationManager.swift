import Foundation
import UserNotifications

/// Thin wrapper over UserNotifications for gentle, opt-in reminders.
enum NotificationManager {
    static let dailyNudgeID = "focusloop.daily.nudge"
    static let windDownID = "focusloop.focus.winddown"

    @discardableResult
    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Schedule a reminder a number of seconds from now (used for "remind me later" nudges).
    static func scheduleReminder(title: String, body: String, after seconds: TimeInterval) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(1, seconds), repeats: false)
        let request = UNNotificationRequest(
            identifier: UUID().uuidString, content: content, trigger: trigger)
        try? await UNUserNotificationCenter.current().add(request)
    }

    // MARK: - Smart reminders (premium)

    /// A gentle daily nudge to pick one next action, at the chosen time. Repeats daily.
    static func scheduleDailyNudge(hour: Int, minute: Int) async {
        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.title = "Your next tiny action"
        content.body = "Open FocusLoop and pick one small thing. Starting is the win."
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let request = UNNotificationRequest(identifier: dailyNudgeID, content: content, trigger: trigger)
        center.removePendingNotificationRequests(withIdentifiers: [dailyNudgeID])
        try? await center.add(request)
    }

    static func cancelDailyNudge() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [dailyNudgeID])
    }

    /// A one-off "start wrapping up" nudge near the end of a focus session.
    static func scheduleWindDown(after seconds: TimeInterval, taskTitle: String) async {
        guard seconds > 1 else { return }
        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.title = "Almost there"
        content.body = "A couple of minutes left on “\(taskTitle)”. Start wrapping up gently."
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        let request = UNNotificationRequest(identifier: windDownID, content: content, trigger: trigger)
        center.removePendingNotificationRequests(withIdentifiers: [windDownID])
        try? await center.add(request)
    }

    static func cancelWindDown() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [windDownID])
    }

    /// Identifiers of currently-pending notifications (used in QA/verification).
    static func pendingIdentifiers() async -> [String] {
        await UNUserNotificationCenter.current().pendingNotificationRequests().map(\.identifier)
    }

    /// Schedule a reminder at a specific date/time.
    static func scheduleReminder(title: String, body: String, at date: Date) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        let comps = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(
            identifier: UUID().uuidString, content: content, trigger: trigger)
        try? await UNUserNotificationCenter.current().add(request)
    }
}
