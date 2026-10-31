import Foundation

/// What to try next time for one exercise, from its last session and how hard that session felt.
struct ProgressionSuggestion: Sendable, Equatable, Identifiable {
    enum Kind: Sendable, Equatable {
        /// Add weight, keep the reps.
        case increase
        /// Same weight; finish the reps that were missed.
        case hold
        /// Bodyweight work: one more rep per set.
        case moreReps
    }

    let exerciseID: String
    let kind: Kind
    /// Suggested working weight (unchanged for `.hold` and `.moreReps`).
    let weight: Double
    let reps: Int
    /// The weight the suggestion starts from.
    let lastWeight: Double
    /// Short reason in plain Korean, e.g. "8회를 모두 채웠고 적당했다고 답했어요".
    let reason: String

    var id: String { exerciseID }

    /// "72.5kg 해 볼 만해요" / "70kg × 8회를 다 채워 봐요" / "한 세트에 9회 해 볼 만해요".
    var headline: String {
        switch kind {
        case .increase: "\(Self.kg(weight)) 해 볼 만해요"
        case .hold: "\(Self.kg(weight)) × \(reps)회를 다 채워 봐요"
        case .moreReps: "한 세트에 \(reps)회 해 볼 만해요"
        }
    }

    static func kg(_ value: Double) -> String { value.kgText }
}

/// Double progression from the latest session that included the exercise:
/// - every working set (the heaviest weight used) reached its rep target and the session felt
///   light to hard (effort 1-3, or no answer) -> add one step of weight;
/// - reps fell short, or the session was very hard or to the limit (4-5) -> keep the weight;
/// - bodyweight exercises with no added load -> one more rep instead of more weight.
/// The step is 5 kg for lower-body lifts and 2.5 kg otherwise; in pounds, 10 lb and 5 lb on the
/// pound grid, so the suggestion is a weight a pound gym can load.
struct ProgressionAdvisor: Sendable {
    let exercises: [String: Exercise]
    var unit: WeightUnit = .current

    static let upperStepKg = 2.5
    static let lowerStepKg = 5.0
    private static let lowerBody: Set<Muscle> = [.quadriceps, .glute, .hamstring, .calf]

    /// `targetReps`: the routine's reps for the exercise, if it has one.
    func suggestion(for exerciseID: String, sessions: [WorkoutSession], reviews: [UUID: SessionReview],
                    targetReps: Int? = nil) -> ProgressionSuggestion? {
        // Warm-ups and drop sets are not what the next working weight is built on; cardio has no weight to raise.
        guard let last = sessions.filter({ $0.sets.contains { $0.exerciseID == exerciseID && !$0.isWarmup && !$0.isDrop && !$0.isCardio } }).max(by: { $0.date < $1.date })
        else { return nil }
        let sets = last.sets.filter { $0.exerciseID == exerciseID && !$0.isWarmup && !$0.isDrop && !$0.isCardio }
        guard let top = sets.map(\.weight).max() else { return nil }
        let working = sets.filter { $0.weight == top }
        let target = targetReps ?? working.first?.reps ?? 0
        guard target > 0 else { return nil }
        let reached = working.allSatisfy { $0.reps >= target }
        let exercise = exercises[exerciseID]
        // RPE on the working sets says more about this exercise than the whole session's effort,
        // so when it was given it decides: 9.5 or more is treated like "매우 힘들었어요".
        if let rpe = working.compactMap(\.rpe).max() {
            return rpeSuggestion(exerciseID: exerciseID, exercise: exercise, top: top, target: target, reached: reached, rpe: rpe)
        }
        let effort = reviews[last.id]?.survey?.effort

        if exercise?.isBodyweight == true, top == 0 {
            guard reached, (effort ?? 3) <= 3 else {
                return ProgressionSuggestion(exerciseID: exerciseID, kind: .hold, weight: 0, reps: target, lastWeight: 0,
                                             reason: Self.holdReason(reached: reached, effort: effort, target: target))
            }
            return ProgressionSuggestion(exerciseID: exerciseID, kind: .moreReps, weight: 0, reps: target + 1, lastWeight: 0,
                                         reason: Self.increaseReason(effort: effort, target: target))
        }

        guard reached, (effort ?? 3) <= 3 else {
            return ProgressionSuggestion(exerciseID: exerciseID, kind: .hold, weight: top, reps: target, lastWeight: top,
                                         reason: Self.holdReason(reached: reached, effort: effort, target: target))
        }
        return ProgressionSuggestion(exerciseID: exerciseID, kind: .increase, weight: nextWeight(after: top, exercise), reps: target, lastWeight: top,
                                     reason: Self.increaseReason(effort: effort, target: target))
    }

    /// One suggestion per exercise in `session`, in the order they were done.
    func suggestions(after session: WorkoutSession, sessions: [WorkoutSession], reviews: [UUID: SessionReview]) -> [ProgressionSuggestion] {
        var seen = Set<String>()
        let ids = session.sets.map(\.exerciseID).filter { seen.insert($0).inserted }
        return ids.compactMap { suggestion(for: $0, sessions: sessions, reviews: reviews) }
    }

    private func rpeSuggestion(exerciseID: String, exercise: Exercise?, top: Double, target: Int, reached: Bool, rpe: Double) -> ProgressionSuggestion {
        let rpeText = rpe.formatted(.number.precision(.fractionLength(0...1)))
        let bodyweight = exercise?.isBodyweight == true && top == 0
        guard reached, rpe < 9.5 else {
            let reason = reached ? "지난번 RPE \(rpeText)로 한계에 가까웠어요" : "지난번 \(target)회를 다 못 채운 세트가 있었어요"
            return ProgressionSuggestion(exerciseID: exerciseID, kind: .hold, weight: top, reps: target, lastWeight: top, reason: reason)
        }
        let reason = "지난번 \(target)회를 RPE \(rpeText)로 채웠어요"
        if bodyweight {
            return ProgressionSuggestion(exerciseID: exerciseID, kind: .moreReps, weight: 0, reps: target + 1, lastWeight: 0, reason: reason)
        }
        return ProgressionSuggestion(exerciseID: exerciseID, kind: .increase, weight: nextWeight(after: top, exercise), reps: target, lastWeight: top, reason: reason)
    }

    /// One step up from `top` (kg), in the user's unit.
    func nextWeight(after top: Double, _ exercise: Exercise?) -> Double {
        let lower = Self.isLowerBody(exercise)
        guard unit == .lb else { return top + (lower ? Self.lowerStepKg : Self.upperStepKg) }
        let pounds = (unit.display(top) / 2.5).rounded() * 2.5 + (lower ? 10 : 5)
        return unit.kg(from: pounds)
    }

    static func isLowerBody(_ exercise: Exercise?) -> Bool {
        guard let primary = exercise?.contributions.max(by: { $0.weight < $1.weight })?.muscle else { return false }
        return lowerBody.contains(primary)
    }

    private static func increaseReason(effort: Int?, target: Int) -> String {
        switch effort {
        case 1: "\(target)회를 모두 채웠고 가벼웠다고 답했어요"
        case 2: "\(target)회를 모두 채웠고 적당했다고 답했어요"
        case 3: "\(target)회를 모두 채웠고 힘들었지만 해냈어요"
        default: "지난번 \(target)회를 모두 채웠어요"
        }
    }

    private static func holdReason(reached: Bool, effort: Int?, target: Int) -> String {
        if !reached { return "지난번 \(target)회를 다 못 채운 세트가 있었어요" }
        return effort == 5 ? "지난번 한계까지 했다고 답했어요" : "지난번 매우 힘들었다고 답했어요"
    }
}
