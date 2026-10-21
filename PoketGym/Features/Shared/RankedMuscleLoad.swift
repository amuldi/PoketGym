import Foundation

/// Display model for one muscle's Estimated Muscle Load, ranked for UI lists.
/// `fraction` is relative to the highest load in the same list (0...1),
/// used only for visual comparison — it is an estimate, not measured activation.
struct RankedMuscleLoad: Identifiable, Hashable, Sendable {
    let muscle: Muscle
    let value: Double
    let fraction: Double

    var id: Muscle { muscle }

    /// Sorts loads descending (ties broken by `Muscle.allCases` order for stable output)
    /// and drops non-positive values.
    static func ranked(_ loads: [Muscle: Double]) -> [RankedMuscleLoad] {
        let order = Dictionary(uniqueKeysWithValues: Muscle.allCases.enumerated().map { ($1, $0) })
        let positive = loads.filter { $0.value > 0 }
        let maxValue = positive.values.max() ?? 0
        return positive
            .sorted { lhs, rhs in
                lhs.value != rhs.value ? lhs.value > rhs.value : order[lhs.key, default: 0] < order[rhs.key, default: 0]
            }
            .map { RankedMuscleLoad(muscle: $0.key, value: $0.value, fraction: maxValue > 0 ? $0.value / maxValue : 0) }
    }
}
