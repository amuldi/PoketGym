import Foundation
import UserNotifications

/// Local notifications for protein and creatine. Rescheduled whenever a meal or creatine check changes
/// and whenever the app opens, so "단백질 58g 남음" always reflects what has been logged.
enum NutritionReminder {
    private static let prefix = "nutrition.reminder."
    private static let daysAhead = 3

    static func defaultMinutes(_ key: String) -> Int {
        key == NutritionSettings.creatineMinutesKey ? 9 * 60 : 20 * 60
    }

    @MainActor
    static func reschedule(nutrition: NutritionStore, store: WorkoutStore, now: Date = .now, calendar: Calendar = .current) {
        let defaults = UserDefaults.standard
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["protein", "creatine"].flatMap { kind in (0..<daysAhead).map { "\(prefix)\(kind).\($0)" } })
        guard defaults.object(forKey: NutritionSettings.enabledKey) as? Bool ?? true, nutrition.profile != nil else { return }

        let today = calendar.startOfDay(for: now)
        if defaults.bool(forKey: NutritionSettings.proteinAlertKey) {
            let minutes = defaults.object(forKey: NutritionSettings.proteinMinutesKey) as? Int ?? defaultMinutes(NutritionSettings.proteinMinutesKey)
            for offset in 0..<daysAhead {
                guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
                let body: String
                if offset == 0 {
                    guard let goal = nutrition.targets(trained: !store.sessions(on: day).isEmpty) else { continue }
                    let left = goal.protein - nutrition.totals(on: day).protein
                    guard left > 0 else { continue }
                    body = "오늘 단백질이 \(left)g 남았어요"
                } else {
                    body = "오늘 단백질 챙기셨나요? 식사를 기록해 보세요"
                }
                add(id: "\(prefix)protein.\(offset)", day: day, minutes: minutes, body: body, now: now, calendar: calendar)
            }
        }
        if defaults.bool(forKey: NutritionSettings.creatineAlertKey) {
            let minutes = defaults.object(forKey: NutritionSettings.creatineMinutesKey) as? Int ?? defaultMinutes(NutritionSettings.creatineMinutesKey)
            for offset in 0..<daysAhead {
                guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
                if offset == 0, nutrition.creatineTaken(on: day) { continue }
                add(id: "\(prefix)creatine.\(offset)", day: day, minutes: minutes, body: "크레아틴 먹을 시간이에요", now: now, calendar: calendar)
            }
        }
    }

    private static func add(id: String, day: Date, minutes: Int, body: String, now: Date, calendar: Calendar) {
        guard let fire = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day), fire > now else { return }
        let content = UNMutableNotificationContent()
        content.title = AppInfo.displayName
        content.body = body
        content.sound = .default
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content,
                                                                     trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
    }
}
