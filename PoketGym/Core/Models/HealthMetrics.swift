import Foundation

/// One day of numbers from the Health app (Apple Watch and other sources).
struct DailyHealth: Hashable, Sendable {
    let date: Date
    var sleepHours: Double?
    var restingHR: Double?
    /// Heart-rate variability (SDNN, ms).
    var hrv: Double?
    var steps: Double?
    var activeKcal: Double?
}

/// Recent days of health numbers, oldest first.
struct HealthMetrics: Hashable, Sendable {
    var days: [DailyHealth]

    var isEmpty: Bool { days.allSatisfy { $0.sleepHours == nil && $0.restingHR == nil && $0.hrv == nil && $0.steps == nil } }
    var latest: DailyHealth? { days.last }

    func values(_ keyPath: KeyPath<DailyHealth, Double?>) -> [Double] { days.compactMap { $0[keyPath: keyPath] } }

    /// Average of everything before the newest value, the personal baseline to compare against.
    func baseline(_ keyPath: KeyPath<DailyHealth, Double?>) -> Double? {
        let all = values(keyPath)
        guard all.count >= 3 else { return nil }
        let earlier = all.dropLast()
        return earlier.reduce(0, +) / Double(earlier.count)
    }
}
