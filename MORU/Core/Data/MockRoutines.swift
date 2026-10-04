import Foundation

enum MockRoutines {
    static let all: [Routine] = [
        Routine(name: "가슴 · 삼두", exerciseIDs: ["bench_press", "incline_bench_press", "chest_fly", "triceps_pushdown"]),
        Routine(name: "등 · 이두", exerciseIDs: ["lat_pulldown", "seated_row", "pull_up", "biceps_curl"]),
        Routine(name: "하체", exerciseIDs: ["squat", "leg_press", "leg_curl", "calf_raise"]),
    ]
}
