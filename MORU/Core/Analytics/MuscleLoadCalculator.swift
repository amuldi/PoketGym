import Foundation

/// Computes Estimated Muscle Load: sum of (effective volume x contribution weight).
/// Relative training-stimulus estimate, not measured muscle activation.
///
/// Effective volume is `weight x reps`, except for bodyweight exercises (see
/// `bodyweightExerciseIDs`): when `bodyweightKg` is known, the lifted mass is
/// `bodyweightKg + weight` (logged weight is treated as added load), so e.g. a
/// Pull Up logged with weight 0 still produces load. Without a known bodyweight,
/// such sets fall back to `weight x reps` (which is 0 for unweighted reps).
struct MuscleLoadCalculator: Sendable {
    /// Exercises whose logged `weight` is extra load on top of the lifter's bodyweight.
    /// Kept here (not on `Exercise`) until the model gets an explicit flag.
    static let defaultBodyweightExerciseIDs: Set<String> = ["pull_up"]

    let exercises: [String: Exercise]
    let bodyweightKg: Double?
    let bodyweightExerciseIDs: Set<String>

    init(exercises: [String: Exercise] = MockExercises.byID,
         bodyweightKg: Double? = nil,
         bodyweightExerciseIDs: Set<String> = MuscleLoadCalculator.defaultBodyweightExerciseIDs) {
        self.exercises = exercises
        self.bodyweightKg = bodyweightKg
        self.bodyweightExerciseIDs = bodyweightExerciseIDs
    }

    /// Mass x reps used for the load estimate. Never negative.
    func effectiveVolume(of set: WorkoutSet) -> Double {
        var mass = set.weight
        if let bodyweightKg, bodyweightExerciseIDs.contains(set.exerciseID) {
            mass += bodyweightKg
        }
        return max(0, mass) * Double(max(0, set.reps))
    }

    func load(for sets: [WorkoutSet]) -> [Muscle: Double] {
        var result: [Muscle: Double] = [:]
        for set in sets {
            guard let exercise = exercises[set.exerciseID] else { continue }
            let volume = effectiveVolume(of: set)
            for c in exercise.contributions {
                result[c.muscle, default: 0] += volume * c.weight
            }
        }
        return result
    }

    func load(for sessions: [WorkoutSession]) -> [Muscle: Double] {
        load(for: sessions.flatMap(\.sets))
    }

    /// Load from sets whose `date` lies within `interval` (inclusive at both ends).
    func load(for sets: [WorkoutSet], in interval: DateInterval) -> [Muscle: Double] {
        load(for: sets.filter { interval.contains($0.date) })
    }

    func load(for sessions: [WorkoutSession], in interval: DateInterval) -> [Muscle: Double] {
        load(for: sessions.flatMap(\.sets), in: interval)
    }
}
