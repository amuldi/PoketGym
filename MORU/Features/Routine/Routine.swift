import Foundation

/// Saved workout template: a name plus an ordered list of exercise IDs.
/// Feature-local for now; may move to Core/Models when persistence lands.
struct Routine: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    let name: String
    let exerciseIDs: [String]

    init(id: UUID = UUID(), name: String, exerciseIDs: [String]) {
        self.id = id
        self.name = name
        self.exerciseIDs = exerciseIDs
    }
}

enum MockRoutines {
    static let all: [Routine] = [
        Routine(name: "가슴 · 삼두", exerciseIDs: ["bench_press", "incline_bench_press", "chest_fly", "triceps_pushdown"]),
        Routine(name: "등 · 이두", exerciseIDs: ["lat_pulldown", "seated_row", "pull_up", "biceps_curl"]),
        Routine(name: "하체", exerciseIDs: ["squat", "leg_press", "leg_curl", "calf_raise"]),
    ]
}
