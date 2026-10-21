import Foundation

/// In-progress workout that has not been saved as a `WorkoutSession` yet.
struct ActiveWorkout: Hashable, Sendable {
    var startDate: Date
    /// Set while the workout is paused; the timer is frozen and resuming moves `startDate` forward.
    var pausedAt: Date?
    var routineName: String?
    /// Exercises in display order (may include exercises with no sets yet).
    var exerciseIDs: [String]
    var sets: [WorkoutSet]

    func sets(for exerciseID: String) -> [WorkoutSet] {
        sets.filter { $0.exerciseID == exerciseID }
    }
}
