import Foundation

/// In-progress workout that has not been saved as a `WorkoutSession` yet.
struct ActiveWorkout: Hashable, Sendable {
    let startDate: Date
    var routineName: String?
    /// Exercises in display order (may include exercises with no sets yet).
    var exerciseIDs: [String]
    var sets: [WorkoutSet]

    func sets(for exerciseID: String) -> [WorkoutSet] {
        sets.filter { $0.exerciseID == exerciseID }
    }
}
