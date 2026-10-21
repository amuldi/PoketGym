import Foundation

/// How hard a muscle worked in a window, relative to the hardest-worked muscle in it.
enum MuscleIntensity: Int, CaseIterable, Comparable, Sendable {
    case none, low, moderate, high

    var displayName: String {
        switch self {
        case .none: "안 함"
        case .low: "낮음"
        case .moderate: "보통"
        case .high: "높음"
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

    /// Share of the top muscle's load: up to 1/3 low, up to 2/3 moderate, above that high.
    static func levels(loads: [Muscle: Double]) -> [Muscle: MuscleIntensity] {
        let top = loads.values.max() ?? 0
        guard top > 0 else { return [:] }
        return loads.compactMapValues { load in
            guard load > 0 else { return nil }
            let share = load / top
            return share > 2.0 / 3 ? .high : (share > 1.0 / 3 ? .moderate : .low)
        }
    }
}

enum MuscleWindow: String, CaseIterable, Sendable {
    case today, week

    var displayName: String {
        switch self {
        case .today: "오늘"
        case .week: "최근 7일"
        }
    }

    func interval(now: Date, calendar: Calendar = .current) -> DateInterval {
        switch self {
        case .today: DateInterval(start: calendar.startOfDay(for: now), end: now)
        case .week: DateInterval(start: calendar.date(byAdding: .day, value: -7, to: now) ?? now, end: now)
        }
    }
}
