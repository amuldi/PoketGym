import Foundation

/// Computes Estimated Muscle Load: sum of (effective volume x contribution weight).
/// Relative training-stimulus estimate, not measured muscle activation.
///
/// Effective volume is `weight x reps`, except for bodyweight exercises
/// (`Exercise.isBodyweight`): when `bodyweightKg` is known, the lifted mass is
/// `bodyweightKg + weight` (logged weight is treated as added load), so e.g. a
/// Pull Up logged with weight 0 still produces load. Without a known bodyweight,
/// such sets fall back to `weight x reps` (which is 0 for unweighted reps).
struct MuscleLoadCalculator: Sendable {
    let exercises: [String: Exercise]
    /// Injected by the caller (e.g. from HealthKit later); never defaulted here.
    let bodyweightKg: Double?

    init(exercises: [String: Exercise] = ExerciseLibrary.byID,
         bodyweightKg: Double? = nil) {
        self.exercises = exercises
        self.bodyweightKg = bodyweightKg
    }

    /// Lifted mass: logged weight, plus bodyweight for bodyweight exercises when known. Never negative.
    func effectiveMass(of set: WorkoutSet) -> Double {
        var mass = set.weight
        if let bodyweightKg, exercises[set.exerciseID]?.isBodyweight == true {
            mass += bodyweightKg
        }
        return max(0, mass)
    }

    /// Mass x reps used for the load estimate. Never negative.
    func effectiveVolume(of set: WorkoutSet) -> Double {
        effectiveMass(of: set) * Double(max(0, set.reps))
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
