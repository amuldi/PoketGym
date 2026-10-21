import Foundation

/// Estimated share of an exercise's training stimulus that lands on a muscle.
/// Heuristic weight (0...1), NOT a measured physiological muscle activation.
struct MuscleContribution: Hashable, Codable, Sendable {
    let muscle: Muscle
    let weight: Double

    init(_ muscle: Muscle, _ weight: Double) {
        self.muscle = muscle
        self.weight = min(max(weight, 0), 1)
    }
}
