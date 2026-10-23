import Foundation
import UserNotifications

/// One reminder four weeks after the latest body measurement, at 9 in the morning, so the next
/// measurement lands on a comparable interval. Rescheduled whenever a measurement is added.
enum MeasurementReminder {
    static let interval = 28
    private static let id = "measurement.next"

    static func nextDate(after measured: Date, calendar: Calendar = .current) -> Date {
        let day = calendar.date(byAdding: .day, value: interval, to: calendar.startOfDay(for: measured)) ?? measured
        return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day
    }

    static func schedule(after measured: Date) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        let date = nextDate(after: measured)
        guard date > .now, (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
        let content = UNMutableNotificationContent()
        content.title = "체성분을 잰 지 4주가 지났어요"
        content.body = "같은 시간대에 다시 재면 지난번과 정확히 비교할 수 있어요"
        content.sound = .default
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        try? await center.add(UNNotificationRequest(identifier: id, content: content,
                                                    trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
    }
}
