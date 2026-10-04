import Foundation

enum MockWorkoutData {
    static func sessions(now: Date = .now, calendar: Calendar = .current) -> [WorkoutSession] {
        func session(daysAgo: Int, _ entries: [(String, Double, Int, Int)]) -> WorkoutSession {
            let date = calendar.date(byAdding: .day, value: -daysAgo, to: now) ?? now
            let sets = entries.flatMap { id, weight, reps, count in
                (0..<count).map { _ in WorkoutSet(exerciseID: id, weight: weight, reps: reps, date: date) }
            }
            return WorkoutSession(date: date, sets: sets)
        }
        return [
            session(daysAgo: 1, [("bench_press", 60, 8, 4), ("incline_bench_press", 40, 10, 3),
                                 ("triceps_pushdown", 25, 12, 3)]),
            session(daysAgo: 3, [("lat_pulldown", 50, 10, 4), ("seated_row", 45, 10, 3),
                                 ("biceps_curl", 12, 12, 3)]),
            session(daysAgo: 5, [("squat", 80, 6, 4), ("leg_press", 120, 10, 3), ("calf_raise", 60, 15, 3)]),
        ]
    }
}
