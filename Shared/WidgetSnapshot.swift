import Foundation

/// What the home-screen widgets show, written by the app into the shared App Group and read by the
/// widget extension. Days are kept raw (not "this week" totals) so the widget stays right after
/// midnight and on Monday even when the app has not been opened.
struct WidgetSnapshot: Codable, Equatable, Sendable {
    static let appGroup = "group.com.poketgym.app"
    private static let key = "widgetSnapshot"
    static let stickerFile = "widget-sticker.png"

    /// Start of each day with a workout in the last 120 days, and that day's total kg.
    var days: [Day]
    var lifetimeKg: Double
    var unitSymbol: String
    /// kg -> shown unit.
    var unitFactor: Double
    var latestSticker: Sticker?
    var todayRoutine: String?

    struct Day: Codable, Equatable, Sendable {
        let date: Date
        let kg: Double
    }

    struct Sticker: Codable, Equatable, Sendable {
        let name: String
        let kg: Double
        let earned: Date
    }

    static let empty = WidgetSnapshot(days: [], lifetimeKg: 0, unitSymbol: "kg", unitFactor: 1, latestSticker: nil, todayRoutine: nil)

    static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

    static var stickerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?.appendingPathComponent(stickerFile)
    }

    static func load() -> WidgetSnapshot {
        guard let data = defaults?.data(forKey: key), let snapshot = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else { return .empty }
        return snapshot
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) { Self.defaults?.set(data, forKey: Self.key) }
    }

    // MARK: Read by the widget, relative to "now"

    private static var mondayCalendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        return calendar
    }

    /// Monday-to-Sunday of the current week: whether each day had a workout.
    func week(now: Date = .now) -> [Bool] {
        let calendar = Self.mondayCalendar
        guard let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return Array(repeating: false, count: 7) }
        return (0..<7).map { offset in
            let day = calendar.date(byAdding: .day, value: offset, to: start) ?? start
            return days.contains { calendar.isDate($0.date, inSameDayAs: day) }
        }
    }

    /// This week's total in the shown unit.
    func weekTotal(now: Date = .now) -> Double {
        let calendar = Self.mondayCalendar
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return 0 }
        return days.filter { week.contains($0.date) }.reduce(0) { $0 + $1.kg } * unitFactor
    }

    /// Consecutive workout days up to today, or up to yesterday while today is still open (as on the calendar).
    func streak(now: Date = .now) -> Int {
        let calendar = Calendar.current
        let set = Set(days.map { calendar.startOfDay(for: $0.date) })
        var day = calendar.startOfDay(for: now)
        if !set.contains(day) { day = calendar.date(byAdding: .day, value: -1, to: day) ?? day }
        var count = 0
        while set.contains(day) {
            count += 1
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }
        return count
    }

    func workedOutToday(now: Date = .now) -> Bool {
        days.contains { Calendar.current.isDate($0.date, inSameDayAs: now) }
    }

    /// "12.3t" for big numbers, "850kg" below a tonne (k lb in pounds).
    func big(_ value: Double) -> String {
        if value >= 1000 {
            return (value / 1000).formatted(.number.precision(.fractionLength(1))) + (unitSymbol == "kg" ? "t" : "k")
        }
        return value.formatted(.number.precision(.fractionLength(0))) + unitSymbol
    }
}
