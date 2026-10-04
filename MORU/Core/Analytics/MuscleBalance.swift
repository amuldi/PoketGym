import Foundation

/// Relative distribution of Estimated Muscle Load across muscles, plus a few
/// coarse group comparisons. Derived from heuristic contribution weights;
/// it describes how the logged training volume is spread, not muscle size,
/// strength, or any measured imbalance.
struct MuscleBalance: Sendable, Equatable {
    struct Share: Sendable, Equatable, Identifiable {
        let muscle: Muscle
        let load: Double
        /// Fraction of total estimated load, 0...1.
        let share: Double
        var id: Muscle { muscle }
    }

    let loads: [Muscle: Double]
    let totalLoad: Double
    /// Fraction of total estimated load per muscle (sums to 1). Empty when total is 0.
    let shares: [Muscle: Double]
    /// All muscles with load > 0, highest share first (ties broken by `Muscle.allCases` order).
    let ranked: [Share]
    let comparisons: [MuscleGroupComparison]

    /// - Parameter loads: output of `MuscleLoadCalculator.load(for:)` (typically for a date window).
    init(loads: [Muscle: Double]) {
        let clean = loads.filter { $0.value > 0 }
        let total = clean.values.reduce(0, +)
        self.loads = clean
        self.totalLoad = total
        self.shares = total > 0 ? clean.mapValues { $0 / total } : [:]
        self.ranked = Muscle.allCases.compactMap { m in
            guard let load = clean[m], total > 0 else { return nil }
            return Share(muscle: m, load: load, share: load / total)
        }
        .enumerated()
        .sorted { $0.element.load != $1.element.load ? $0.element.load > $1.element.load : $0.offset < $1.offset }
        .map(\.element)
        self.comparisons = MuscleGroupComparison.Kind.allCases.map { kind in
            MuscleGroupComparison(kind: kind,
                                  lhsLoad: kind.lhsMuscles.reduce(0) { $0 + (clean[$1] ?? 0) },
                                  rhsLoad: kind.rhsMuscles.reduce(0) { $0 + (clean[$1] ?? 0) })
        }
    }

    func comparison(_ kind: MuscleGroupComparison.Kind) -> MuscleGroupComparison? {
        comparisons.first { $0.kind == kind }
    }
}

/// Compares the estimated load of two muscle groups (lhs vs rhs).
struct MuscleGroupComparison: Sendable, Equatable, Identifiable {
    enum Kind: String, CaseIterable, Sendable {
        /// Push (chest, shoulder, triceps) vs pull (back, biceps).
        /// The single `shoulder` muscle is counted as push, although rows also train rear delts.
        case pushPull
        /// Upper (chest, back, shoulder, biceps, triceps) vs lower (glute, quadriceps, hamstring, calf).
        /// `abs` is excluded from both sides.
        case upperLower
        case quadricepsHamstring

        var displayName: String {
            switch self {
            case .pushPull: "밀기 / 당기기"
            case .upperLower: "상체 / 하체"
            case .quadricepsHamstring: "대퇴사두 / 햄스트링"
            }
        }

        var lhsMuscles: [Muscle] {
            switch self {
            case .pushPull: [.chest, .shoulder, .triceps]
            case .upperLower: [.chest, .back, .shoulder, .biceps, .triceps]
            case .quadricepsHamstring: [.quadriceps]
            }
        }

        var rhsMuscles: [Muscle] {
            switch self {
            case .pushPull: [.back, .biceps]
            case .upperLower: [.glute, .quadriceps, .hamstring, .calf]
            case .quadricepsHamstring: [.hamstring]
            }
        }
    }

    let kind: MuscleGroupComparison.Kind
    let lhsLoad: Double
    let rhsLoad: Double

    var id: Kind { kind }

    /// lhs / rhs, or nil when rhs has no load.
    var ratio: Double? { rhsLoad > 0 ? lhsLoad / rhsLoad : nil }

    /// lhs / (lhs + rhs), 0...1 (0.5 = even), or nil when both are 0. Convenient for a split bar.
    var lhsShare: Double? {
        let sum = lhsLoad + rhsLoad
        return sum > 0 ? lhsLoad / sum : nil
    }
}
