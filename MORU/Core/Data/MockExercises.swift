import Foundation

enum MockExercises {
    static let all: [Exercise] = [
        // Chest
        Exercise(id: "bench_press", name: "Bench Press",
                 contributions: [.init(.chest, 1.0), .init(.triceps, 0.5), .init(.shoulder, 0.4)]),
        Exercise(id: "incline_bench_press", name: "Incline Bench Press",
                 contributions: [.init(.chest, 0.9), .init(.shoulder, 0.6), .init(.triceps, 0.4)]),
        Exercise(id: "dumbbell_press", name: "Dumbbell Press",
                 contributions: [.init(.chest, 1.0), .init(.triceps, 0.4), .init(.shoulder, 0.4)]),
        Exercise(id: "chest_fly", name: "Chest Fly",
                 contributions: [.init(.chest, 1.0), .init(.shoulder, 0.2)]),
        // Back
        Exercise(id: "lat_pulldown", name: "Lat Pulldown",
                 contributions: [.init(.back, 1.0), .init(.biceps, 0.5), .init(.shoulder, 0.2)]),
        Exercise(id: "seated_row", name: "Seated Row",
                 contributions: [.init(.back, 1.0), .init(.biceps, 0.4), .init(.shoulder, 0.3)]),
        Exercise(id: "pull_up", name: "Pull Up",
                 contributions: [.init(.back, 1.0), .init(.biceps, 0.5), .init(.abs, 0.1)],
                 isBodyweight: true),
        // Shoulder
        Exercise(id: "shoulder_press", name: "Shoulder Press",
                 contributions: [.init(.shoulder, 1.0), .init(.triceps, 0.4), .init(.chest, 0.1)]),
        Exercise(id: "lateral_raise", name: "Lateral Raise",
                 contributions: [.init(.shoulder, 1.0)]),
        // Arms
        Exercise(id: "biceps_curl", name: "Biceps Curl",
                 contributions: [.init(.biceps, 1.0)]),
        Exercise(id: "triceps_pushdown", name: "Triceps Pushdown",
                 contributions: [.init(.triceps, 1.0)]),
        // Legs
        Exercise(id: "squat", name: "Squat",
                 contributions: [.init(.quadriceps, 1.0), .init(.glute, 0.8), .init(.hamstring, 0.3), .init(.abs, 0.2)]),
        Exercise(id: "leg_press", name: "Leg Press",
                 contributions: [.init(.quadriceps, 1.0), .init(.glute, 0.6), .init(.hamstring, 0.2)]),
        Exercise(id: "leg_curl", name: "Leg Curl",
                 contributions: [.init(.hamstring, 1.0), .init(.calf, 0.2)]),
        Exercise(id: "romanian_deadlift", name: "Romanian Deadlift",
                 contributions: [.init(.hamstring, 1.0), .init(.glute, 0.7), .init(.back, 0.3)]),
        Exercise(id: "hip_thrust", name: "Hip Thrust",
                 contributions: [.init(.glute, 1.0), .init(.hamstring, 0.4)]),
        Exercise(id: "calf_raise", name: "Calf Raise",
                 contributions: [.init(.calf, 1.0)]),
    ]

    static let byID: [String: Exercise] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
}
