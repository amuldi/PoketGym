#if DEBUG
import Foundation

/// Filled-in sample history for screenshots and design review. Enabled with the `PG_DEMO=1`
/// environment variable; never touches the on-disk store.
enum DemoData {
    @MainActor
    static func store(now: Date = .now, calendar: Calendar = .current) -> WorkoutStore {
        var sessions: [WorkoutSession] = []
        var reviews: [SessionReview] = []
        let plan: [[(String, Double, Int, Int)]] = [
            [("squat", 100, 5, 5), ("leg_press", 160, 10, 3), ("leg_curl", 45, 12, 2), ("calf_raise", 60, 15, 2)],
            [("bench_press", 70, 6, 5), ("incline_bench_press", 50, 8, 3), ("triceps_pushdown", 30, 12, 3)],
            [("lat_pulldown", 55, 10, 4), ("seated_row", 50, 10, 3), ("pull_up", 0, 8, 3), ("biceps_curl", 14, 12, 3)],
        ]
        // Stickers by animal-first book order so the calendar looks like a real collection.
        let pool = StickerBook().stickers.filter { ["animal", "dinosaur", "mythical", "vehicle"].contains($0.category.rawValue) }
        var rng = SeededGenerator(seed: 11)
        for daysAgo in stride(from: 40, through: 0, by: -1) where (daysAgo * 7 + 3) % 5 < 3 {
            guard let date = calendar.date(byAdding: .day, value: -daysAgo, to: now) else { continue }
            let entries = plan[(daysAgo / 2) % plan.count]
            let sets = entries.flatMap { id, weight, reps, count in
                (0..<count).map { _ in WorkoutSet(exerciseID: id, weight: weight, reps: reps, date: date) }
            }
            let session = WorkoutSession(date: date, sets: sets)
            sessions.append(session)
            let count = Int.random(in: 1...3, using: &rng)
            let ids = (0..<count).compactMap { _ in pool.randomElement(using: &rng)?.id }
            reviews.append(SessionReview(sessionID: session.id, date: date,
                                         survey: ConditionSurvey(effort: 3, fatigue: 2, condition: 4, sleep: 4), stickerIDs: ids))
        }
        let body = BodyComposition(date: now.addingTimeInterval(-9 * 86_400), sex: .male, heightCm: 175, weightKg: 72.4,
                                   bodyFatPercent: 17.7, skeletalMuscleKg: 33, source: .manual)
        // An earlier measurement four weeks before, so the comparison card has something to compare.
        let earlier = BodyComposition(date: now.addingTimeInterval(-37 * 86_400), sex: .male, heightCm: 175, weightKg: 73.6,
                                      bodyFatPercent: 19.2, skeletalMuscleKg: 32.2, source: .scan)
        let store = WorkoutStore(sessions: sessions, routines: SampleData.routines, reviews: reviews, bodyCompositions: [body, earlier])
        let sleep = [6.4, 7.2, 5.8, 7.6, 6.9, 7.4, 6.1, 7.8, 7.0, 6.6, 7.3, 5.9, 7.1, 7.5]
        let rhr = [58, 57, 60, 56, 57, 56, 59, 55, 56, 57, 56, 60, 56, 55].map(Double.init)
        let hrv = [48, 52, 41, 55, 50, 53, 44, 58, 51, 49, 54, 42, 52, 56].map(Double.init)
        let steps = [8200, 10400, 6100, 12300, 9000, 7600, 11200, 5400, 9800, 13100, 8800, 7200, 10100, 9300]
        // Calories follow workouts as much as walking, so they get their own run instead of a copy of steps.
        let kcal = [410, 620, 350, 540, 690, 380, 600, 330, 640, 520, 710, 360, 580, 538]
        store.setHealth(HealthMetrics(days: (0..<14).compactMap { i in
            guard let date = calendar.date(byAdding: .day, value: i - 13, to: calendar.startOfDay(for: now)) else { return nil }
            return DailyHealth(date: date, sleepHours: sleep[i], restingHR: rhr[i], hrv: hrv[i], steps: Double(steps[i]), activeKcal: Double(kcal[i]))
        }))
        if ProcessInfo.processInfo.environment["PG_PLAN"] == "rotation" {
            store.setPlanMode(.rotation, now: calendar.date(byAdding: .day, value: -5, to: now) ?? now)
        }
        return store
    }
}

private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed &* 6364136223846793005 &+ 1 }
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state ^ (state >> 29)
    }
}
#endif
