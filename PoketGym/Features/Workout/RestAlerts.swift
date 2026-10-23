import ActivityKit
import Foundation
import UserNotifications

/// What happens outside the app while resting: a local notification when the rest is over, and
/// the countdown as a Live Activity. Both follow the in-app timer (start, ±15, skip, finish).
@MainActor
enum RestAlerts {
    private static let notificationID = "rest.end"
    static let enabledKey = "restAlertEnabled"
    private static var activity: Activity<RestActivityAttributes>?

    /// Starts or moves the outside timer to `end`.
    static func show(end: Date, exerciseName: String, nextLabel: String, routineName: String) {
        scheduleNotification(at: end, exerciseName: exerciseName)
        let state = RestActivityAttributes.ContentState(end: end, exerciseName: exerciseName, nextLabel: nextLabel)
        let content = ActivityContent(state: state, staleDate: end.addingTimeInterval(60))
        if let activity {
            // Activity is not Sendable; it is only touched from here and the system serializes updates.
            nonisolated(unsafe) let current = activity
            Task { await current.update(content) }
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            activity = try? Activity.request(attributes: RestActivityAttributes(routineName: routineName), content: content)
        }
    }

    /// Rest skipped, finished or the workout closed.
    static func clear() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [notificationID])
        guard let ending = activity else { return }
        activity = nil
        nonisolated(unsafe) let current = ending
        Task { await current.end(nil, dismissalPolicy: .immediate) }
    }

    private static func scheduleNotification(at end: Date, exerciseName: String) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [notificationID])
        let seconds = end.timeIntervalSinceNow
        guard seconds > 1 else { return }
        Task {
            // Never a permission alert between sets: without a decision yet, ask for provisional
            // permission, which shows no prompt and delivers quietly to Notification Center. Sound
            // and banners are turned on from Settings > 알림 > 휴식 끝 알림.
            if await center.notificationSettings().authorizationStatus == .notDetermined {
                _ = try? await center.requestAuthorization(options: [.alert, .sound, .provisional])
            }
            guard UserDefaults.standard.object(forKey: RestAlerts.enabledKey) as? Bool ?? true else { return }
            let content = UNMutableNotificationContent()
            content.title = "휴식 끝"
            content.body = "\(exerciseName) 다음 세트를 시작할 시간이에요"
            content.sound = .default
            content.interruptionLevel = .timeSensitive
            let request = UNNotificationRequest(identifier: notificationID, content: content,
                                                trigger: UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false))
            try? await center.add(request)
        }
    }
}
