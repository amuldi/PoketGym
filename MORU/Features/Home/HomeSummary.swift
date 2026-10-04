import Foundation

/// Pure summary of workout sessions for the Home dashboard.
/// "This week" is the calendar week (per `calendar`) containing `now`.
struct HomeSummary: Sendable {
    let weekSessionCount: Int
    let weekSetCount: Int
    /// Total volume (kg x reps) of this week's sets.
    let weekVolume: Double
    /// Most recent sessions first, at most `recentLimit`.
    let recentSessions: [WorkoutSession]
    /// This week's highest Estimated Muscle Load muscles, at most `topMuscleLimit`.
    let topMuscles: [RankedMuscleLoad]

    init(sessions: [WorkoutSession],
         now: Date = .now,
         calendar: Calendar = .current,
         calculator: MuscleLoadCalculator = MuscleLoadCalculator(),
         recentLimit: Int = 5,
         topMuscleLimit: Int = 3) {
        let week = calendar.dateInterval(of: .weekOfYear, for: now)
        let weekSessions = sessions.filter { week?.contains($0.date) ?? false }
        let weekSets = weekSessions.flatMap(\.sets)

        weekSessionCount = weekSessions.count
        weekSetCount = weekSets.count
        weekVolume = weekSets.reduce(0) { $0 + $1.volume }
        recentSessions = Array(sessions.sorted { $0.date > $1.date }.prefix(max(recentLimit, 0)))
        topMuscles = Array(RankedMuscleLoad.ranked(calculator.load(for: weekSets)).prefix(max(topMuscleLimit, 0)))
    }
}
