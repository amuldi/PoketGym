import Foundation

/// One exercise's numbers within one session.
struct ExerciseSessionProgress: Sendable, Equatable, Identifiable {
    let sessionID: UUID
    let date: Date
    /// Best Epley estimated 1RM among the session's sets; nil if no set had weight > 0 and reps > 0.
    let bestEstimatedOneRepMax: Double?
    /// Sum of `weight x reps` (logged weight only).
    let totalVolume: Double
    let setCount: Int

    var id: UUID { sessionID }
}

/// Total logged volume for one calendar week.
struct WeeklyVolume: Sendable, Equatable, Identifiable {
    /// Start of the week per the injected calendar (respects `firstWeekday` / time zone).
    let weekStart: Date
    let totalVolume: Double

    var id: Date { weekStart }
}

/// Per-exercise progress and weekly volume. Pure functions over logged sessions.
enum ProgressAnalyzer {
    /// Epley estimate: `weight x (1 + reps / 30)`; a 1-rep set returns `weight`.
    /// It is an estimate that becomes unreliable at high reps (roughly > 10-12).
    static func estimatedOneRepMax(weight: Double, reps: Int) -> Double? {
        guard weight > 0, reps > 0 else { return nil }
        return reps == 1 ? weight : weight * (1 + Double(reps) / 30)
    }

    /// Sessions containing `exerciseID`, oldest first.
    static func progress(for exerciseID: String, sessions: [WorkoutSession]) -> [ExerciseSessionProgress] {
        sessions
            .sorted { $0.date < $1.date }
            .compactMap { session in
                let sets = session.sets.filter { $0.exerciseID == exerciseID }
                guard !sets.isEmpty else { return nil }
                return ExerciseSessionProgress(
                    sessionID: session.id,
                    date: session.date,
                    bestEstimatedOneRepMax: sets.compactMap { estimatedOneRepMax(weight: $0.weight, reps: $0.reps) }.max(),
                    totalVolume: sets.reduce(0) { $0 + $1.volume },
                    setCount: sets.count)
            }
    }

    /// Weekly total volume (by set date), oldest first. Weeks between the first and last
    /// logged week with no sets are included with 0 so charts show gaps.
    /// - Parameter exerciseID: restrict to one exercise; nil = all exercises.
    static func weeklyVolume(sessions: [WorkoutSession],
                             exerciseID: String? = nil,
                             calendar: Calendar) -> [WeeklyVolume] {
        var totals: [Date: Double] = [:]
        for set in sessions.flatMap(\.sets) where exerciseID == nil || set.exerciseID == exerciseID {
            guard let week = calendar.dateInterval(of: .weekOfYear, for: set.date)?.start else { continue }
            totals[week, default: 0] += set.volume
        }
        guard let first = totals.keys.min(), let last = totals.keys.max() else { return [] }

        var result: [WeeklyVolume] = []
        var week = first
        while week <= last {
            result.append(WeeklyVolume(weekStart: week, totalVolume: totals[week] ?? 0))
            guard let next = calendar.date(byAdding: .weekOfYear, value: 1, to: week),
                  let nextStart = calendar.dateInterval(of: .weekOfYear, for: next)?.start,
                  nextStart > week else { break }
            week = nextStart
        }
        return result
    }
}
