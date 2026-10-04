import Foundation

/// Computes Estimated Muscle Load: sum of (volume x contribution weight).
/// Relative training-stimulus estimate, not measured muscle activation.
struct MuscleLoadCalculator: Sendable {
    let exercises: [String: Exercise]

    init(exercises: [String: Exercise] = MockExercises.byID) {
        self.exercises = exercises
    }

    func load(for sets: [WorkoutSet]) -> [Muscle: Double] {
        var result: [Muscle: Double] = [:]
        for set in sets {
            guard let exercise = exercises[set.exerciseID] else { continue }
            for c in exercise.contributions {
                result[c.muscle, default: 0] += set.volume * c.weight
            }
        }
        return result
    }

    func load(for sessions: [WorkoutSession]) -> [Muscle: Double] {
        load(for: sessions.flatMap(\.sets))
    }
}
