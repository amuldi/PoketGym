import ActivityKit
import Foundation
import UserNotifications

/// What happens outside the app during a workout: the Live Activity (Lock Screen and Dynamic Island)
/// with the workout clock and, while resting, the countdown, plus a local notification when the rest
/// is over. Both follow the in-app state (sets, rest start, ±15, skip, pause, finish).
@MainActor
enum RestAlerts {
    private static let notificationID = "rest.end"
    static let enabledKey = "restAlertEnabled"
    private static var activity: Activity<RestActivityAttributes>?

    /// Moves the outside view to `state`. `restEnd` in the future means a rest is running.
    static func sync(_ state: RestActivityAttributes.ContentState, routineName: String) {
        if let end = state.restEnd, end > .now {
            scheduleNotification(at: end, exerciseName: state.exerciseName)
        } else {
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [notificationID])
        }
        let content = ActivityContent(state: state, staleDate: state.restEnd.flatMap { $0 > .now ? $0 : nil })
        // After a relaunch the system may still hold the activity from before.
        if activity == nil { activity = Activity<RestActivityAttributes>.activities.first }
        if let activity {
            // Activity is not Sendable; it is only touched from here and the system serializes updates.
            nonisolated(unsafe) let current = activity
            Task { await current.update(content) }
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            activity = try? Activity.request(attributes: RestActivityAttributes(routineName: routineName), content: content)
        }
    }

    /// The workout was finished or discarded.
    static func clear() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [notificationID])
        let ending = activity.map { [$0] } ?? Activity<RestActivityAttributes>.activities
        activity = nil
        for item in ending {
            nonisolated(unsafe) let current = item
            Task { await current.end(nil, dismissalPolicy: .immediate) }
        }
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
