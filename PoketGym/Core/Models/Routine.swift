import Foundation

/// One exercise in a routine with its target sets and reps.
struct RoutineItem: Hashable, Codable, Sendable, Identifiable {
    var exerciseID: String
    var sets: Int = RoutineItem.defaultSets
    var reps: Int = RoutineItem.defaultReps
    /// Target working weight in kg; nil means "use last time's weight".
    var weightKg: Double? = nil

    var id: String { exerciseID }

    static let defaultSets = 3
    static let defaultReps = 10
}

/// Saved workout template: a name and its exercises in order, each with target sets and reps.
struct Routine: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    let name: String
    let items: [RoutineItem]

    var exerciseIDs: [String] { items.map(\.exerciseID) }

    init(id: UUID = UUID(), name: String, items: [RoutineItem]) {
        self.id = id
        self.name = name
        self.items = items
    }

    init(id: UUID = UUID(), name: String, exerciseIDs: [String]) {
        self.init(id: id, name: name, items: exerciseIDs.map { RoutineItem(exerciseID: $0) })
    }

    func item(for exerciseID: String) -> RoutineItem? { items.first { $0.exerciseID == exerciseID } }
}

/// Ready-made splits. Picking one replaces the routines with these, and suggests training days.
enum SplitTemplate: String, CaseIterable, Identifiable, Sendable {
    case full = "무분할", two = "2분할", three = "3분할", four = "4분할", five = "5분할"

    var id: String { rawValue }

    /// Weekdays (1 = Sunday) that suit the split.
    var suggestedDays: [Int] {
        switch self {
        case .full, .three: [2, 4, 6]
        case .two, .four: [2, 3, 5, 6]
        case .five: [2, 3, 4, 5, 6]
        }
    }

    var routines: [Routine] {
        func r(_ name: String, _ items: [(String, Int, Int)]) -> Routine {
            Routine(name: name, items: items.map { RoutineItem(exerciseID: $0.0, sets: $0.1, reps: $0.2) })
        }
        switch self {
        case .full:
            return [r("전신", [("squat", 4, 8), ("bench_press", 4, 8), ("seated_row", 3, 10), ("shoulder_press", 3, 10), ("romanian_deadlift", 3, 10)])]
        case .two:
            return [r("상체", [("bench_press", 4, 8), ("lat_pulldown", 4, 10), ("shoulder_press", 3, 10), ("seated_row", 3, 10), ("biceps_curl", 3, 12), ("triceps_pushdown", 3, 12)]),
                    r("하체", [("squat", 4, 8), ("romanian_deadlift", 3, 10), ("leg_press", 3, 12), ("leg_curl", 3, 12), ("calf_raise", 3, 15)])]
        case .three:
            return [r("가슴과 삼두", [("bench_press", 4, 8), ("incline_bench_press", 3, 10), ("chest_fly", 3, 12), ("triceps_pushdown", 3, 12)]),
                    r("등과 이두", [("lat_pulldown", 4, 10), ("seated_row", 3, 10), ("pull_up", 3, 8), ("biceps_curl", 3, 12)]),
                    r("하체와 어깨", [("squat", 4, 8), ("leg_press", 3, 12), ("leg_curl", 3, 12), ("shoulder_press", 3, 10), ("lateral_raise", 3, 15)])]
        case .four:
            return [r("가슴", [("bench_press", 4, 8), ("incline_bench_press", 3, 10), ("dumbbell_press", 3, 10), ("chest_fly", 3, 12)]),
                    r("등", [("pull_up", 4, 8), ("lat_pulldown", 3, 10), ("seated_row", 3, 10), ("romanian_deadlift", 3, 10)]),
                    r("어깨와 팔", [("shoulder_press", 4, 10), ("lateral_raise", 3, 15), ("biceps_curl", 3, 12), ("triceps_pushdown", 3, 12)]),
                    r("하체", [("squat", 4, 8), ("leg_press", 3, 12), ("leg_curl", 3, 12), ("hip_thrust", 3, 10), ("calf_raise", 3, 15)])]
        case .five:
            return [r("가슴", [("bench_press", 4, 8), ("incline_bench_press", 3, 10), ("chest_fly", 3, 12)]),
                    r("등", [("pull_up", 4, 8), ("lat_pulldown", 3, 10), ("seated_row", 3, 10)]),
                    r("어깨", [("shoulder_press", 4, 10), ("lateral_raise", 4, 15)]),
                    r("팔", [("biceps_curl", 4, 12), ("triceps_pushdown", 4, 12)]),
                    r("하체", [("squat", 4, 8), ("leg_press", 3, 12), ("leg_curl", 3, 12), ("calf_raise", 3, 15)])]
        }
    }
}
