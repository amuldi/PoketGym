import Foundation

/// Starter data: routines seeded on first launch, and recent sessions for first-run, previews and tests.
enum SampleData {
    static let routines: [Routine] = [
        Routine(name: "가슴과 삼두", exerciseIDs: ["bench_press", "incline_bench_press", "chest_fly", "triceps_pushdown"]),
        Routine(name: "등과 이두", exerciseIDs: ["lat_pulldown", "seated_row", "pull_up", "biceps_curl"]),
        Routine(name: "하체", exerciseIDs: ["squat", "leg_press", "leg_curl", "calf_raise"]),
    ]

    static func sessions(now: Date = .now, calendar: Calendar = .current) -> [WorkoutSession] {
        func session(daysAgo: Int, _ entries: [(exerciseID: String, weight: Double, reps: Int, sets: Int)]) -> WorkoutSession {
            let date = calendar.date(byAdding: .day, value: -daysAgo, to: now) ?? now
            let sets = entries.flatMap { entry in
                (0..<entry.sets).map { _ in
                    WorkoutSet(exerciseID: entry.exerciseID, weight: entry.weight, reps: entry.reps, date: date)
                }
            }
            return WorkoutSession(date: date, sets: sets)
        }
        return [
            session(daysAgo: 1, [("bench_press", 60, 8, 4), ("incline_bench_press", 40, 10, 3), ("triceps_pushdown", 25, 12, 3)]),
            session(daysAgo: 3, [("lat_pulldown", 50, 10, 4), ("seated_row", 45, 10, 3), ("biceps_curl", 12, 12, 3)]),
            session(daysAgo: 5, [("squat", 80, 6, 4), ("leg_press", 120, 10, 3), ("calf_raise", 60, 15, 3)]),
        ]
    }
}
