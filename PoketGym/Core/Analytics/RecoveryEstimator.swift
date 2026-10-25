import Foundation

/// Coarse Estimated Recovery bucket. Heuristic only, not a medical or physiological assessment;
/// UI should present labels as estimates (e.g. under an "예상 회복도" header).
enum RecoveryStatus: String, CaseIterable, Sendable {
    case fatigued
    case recovering
    case recovered
    case noRecentStimulus

    var displayName: String {
        switch self {
        case .fatigued: "피로"
        case .recovering: "회복 중"
        case .recovered: "회복됨"
        case .noRecentStimulus: "최근 자극 없음"
        }
    }

    /// Hue on the recovery map, kept apart from the heat color used for training intensity:
    /// coral when tired, amber while recovering, blue once recovered.
    var hex: UInt32 {
        switch self {
        case .fatigued: 0xEB5D56
        case .recovering: 0xD9A441
        case .recovered, .noRecentStimulus: 0x708CB2
        }
    }

    /// How strongly the map paints the muscle: tired muscles loudest, recovered ones faint.
    var mapIntensity: MuscleIntensity {
        switch self {
        case .fatigued: .high
        case .recovering: .moderate
        case .recovered, .noRecentStimulus: .low
        }
    }
}

/// Estimated Recovery for one muscle.
struct MuscleRecovery: Sendable, Equatable, Identifiable {
    let muscle: Muscle
    /// 0 = just trained as hard as the heaviest recent session, 1 = no residual estimated load.
    let readiness: Double
    let status: RecoveryStatus
    /// Date of the most recent set (within the lookback window) that put estimated load on this muscle.
    let lastStimulus: Date?

    var id: Muscle { muscle }
}

/// Estimates per-muscle recovery from recent Estimated Muscle Load.
///
/// Heuristic:
/// - Only sets with `now - lookback <= date <= now` are considered.
/// - Residual load: each set's estimated load decays as `exp(-hoursAgo / timeConstantHours)`.
/// - Reference: the muscle's largest single-session estimated load in the window, so readiness is
///   relative to the user's own recent training rather than an absolute capacity.
/// - `readiness = clamp(1 - residual / reference, 0, 1)`.
///   With the default 24 h time constant, a single max session reads ~0.63 after 24 h and ~0.86 after 48 h.
struct RecoveryEstimator: Sendable {
    let calculator: MuscleLoadCalculator
    let timeConstantHours: Double
    let lookbackDays: Double
    /// readiness >= this -> `.recovered`
    let recoveredThreshold: Double
    /// readiness >= this (and below `recoveredThreshold`) -> `.recovering`, else `.fatigued`
    let recoveringThreshold: Double

    init(calculator: MuscleLoadCalculator = MuscleLoadCalculator(),
         timeConstantHours: Double = 24,
         lookbackDays: Double = 28,
         recoveredThreshold: Double = 0.8,
         recoveringThreshold: Double = 0.5) {
        self.calculator = calculator
        self.timeConstantHours = timeConstantHours
        self.lookbackDays = lookbackDays
        self.recoveredThreshold = recoveredThreshold
        self.recoveringThreshold = recoveringThreshold
    }

    /// One entry per `Muscle.allCases`, in that order.
    func estimate(sessions: [WorkoutSession], now: Date) -> [MuscleRecovery] {
        let window = DateInterval(start: now.addingTimeInterval(-lookbackDays * 86_400), end: now)

        var reference: [Muscle: Double] = [:]
        var residual: [Muscle: Double] = [:]
        var lastStimulus: [Muscle: Date] = [:]

        for session in sessions {
            let sets = session.sets.filter { window.contains($0.date) }
            for (muscle, load) in calculator.load(for: sets) {
                reference[muscle] = max(reference[muscle] ?? 0, load)
            }
            for set in sets {
                let hoursAgo = now.timeIntervalSince(set.date) / 3_600
                let decay = exp(-hoursAgo / timeConstantHours)
                for (muscle, load) in calculator.load(for: [set]) where load > 0 {
                    residual[muscle, default: 0] += load * decay
                    if lastStimulus[muscle].map({ set.date > $0 }) ?? true {
                        lastStimulus[muscle] = set.date
                    }
                }
            }
        }

        return Muscle.allCases.map { muscle in
            guard let ref = reference[muscle], ref > 0 else {
                return MuscleRecovery(muscle: muscle, readiness: 1, status: .noRecentStimulus, lastStimulus: nil)
            }
            let readiness = min(max(1 - (residual[muscle] ?? 0) / ref, 0), 1)
            return MuscleRecovery(muscle: muscle, readiness: readiness,
                                  status: status(for: readiness), lastStimulus: lastStimulus[muscle])
        }
    }

    func status(for readiness: Double) -> RecoveryStatus {
        if readiness >= recoveredThreshold { return .recovered }
        if readiness >= recoveringThreshold { return .recovering }
        return .fatigued
    }

    /// Hours until `readiness` reaches `recoveredThreshold` with no more training: the residual load
    /// keeps decaying by exp(-hours / timeConstantHours). 0 once recovered.
    func hoursUntilRecovered(from readiness: Double) -> Double {
        let residual = 1 - readiness, target = 1 - recoveredThreshold
        guard residual > target, target > 0 else { return 0 }
        return timeConstantHours * log(residual / target)
    }
}

/// One-line conclusion for the recovery map: the most tired muscle and the overall recovery.
struct RecoverySummary: Sendable, Equatable {
    /// Muscles trained within the lookback window, most tired first. Ties at the displayed percent keep
    /// `Muscle.allCases` order, so rows don't swap places as readiness creeps up between renders.
    let trained: [MuscleRecovery]

    init(_ recoveries: [MuscleRecovery]) {
        let order = Dictionary(uniqueKeysWithValues: Muscle.allCases.enumerated().map { ($1, $0) })
        trained = recoveries.filter { $0.status != .noRecentStimulus }.sorted {
            let (a, b) = (Int(($0.readiness * 100).rounded()), Int(($1.readiness * 100).rounded()))
            return a != b ? a < b : order[$0.muscle, default: 0] < order[$1.muscle, default: 0]
        }
    }

    /// Mean readiness of the trained muscles; nil with nothing trained.
    var overall: Double? {
        trained.isEmpty ? nil : trained.map(\.readiness).reduce(0, +) / Double(trained.count)
    }

    var mostTired: MuscleRecovery? { trained.first.flatMap { $0.status == .recovered ? nil : $0 } }

    /// "삼두가 가장 지쳐 있어요" / "모든 부위가 회복됐어요" / "최근 4주 운동 기록이 없어요".
    var headline: String {
        guard !trained.isEmpty else { return "최근 4주 운동 기록이 없어요" }
        guard let muscle = mostTired?.muscle else { return "모든 부위가 회복됐어요" }
        return "\(muscle.displayName)\(Self.subjectParticle(muscle.displayName)) 가장 지쳐 있어요"
    }

    /// 이/가 after a Korean word, by whether its last syllable has a final consonant.
    static func subjectParticle(_ word: String) -> String {
        guard let scalar = word.unicodeScalars.last, (0xAC00...0xD7A3).contains(scalar.value) else { return "이" }
        return (scalar.value - 0xAC00) % 28 == 0 ? "가" : "이"
    }
}
