import XCTest
@testable import PoketGym

/// Progression suggestions, plate loading and the recovery conclusion.
final class ReferenceBoardTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_700_000_000)
    private let exercises: [String: Exercise] = [
        "bench": Exercise(id: "bench", name: "Bench", contributions: [MuscleContribution(.chest, 1), MuscleContribution(.triceps, 0.5)]),
        "squat": Exercise(id: "squat", name: "Squat", contributions: [MuscleContribution(.quadriceps, 1), MuscleContribution(.glute, 0.7)]),
        "pullup": Exercise(id: "pullup", name: "Pull Up", contributions: [MuscleContribution(.back, 1)], isBodyweight: true),
    ]

    private func session(_ id: String, weight: Double, reps: [Int], daysAgo: Double = 1) -> WorkoutSession {
        let date = t0.addingTimeInterval(-daysAgo * 86_400)
        return WorkoutSession(date: date, sets: reps.map { WorkoutSet(exerciseID: id, weight: weight, reps: $0, date: date) })
    }

    private func review(_ s: WorkoutSession, effort: Int?) -> [UUID: SessionReview] {
        let survey = effort.map { ConditionSurvey(effort: $0, fatigue: 2, condition: 4, sleep: 4) }
        return [s.id: SessionReview(sessionID: s.id, date: s.date, survey: survey)]
    }

    // MARK: Progression

    func testAllRepsAndModerateEffortAddsUpperBodyStep() {
        let s = session("bench", weight: 70, reps: [8, 8, 8])
        let advice = ProgressionAdvisor(exercises: exercises).suggestion(for: "bench", sessions: [s], reviews: review(s, effort: 2))
        XCTAssertEqual(advice?.kind, .increase)
        XCTAssertEqual(advice?.weight, 72.5)
        XCTAssertEqual(advice?.headline, "72.5kg 해 볼 만해요")
    }

    func testLowerBodyStepIsFiveKilos() {
        let s = session("squat", weight: 100, reps: [5, 5, 5])
        let advice = ProgressionAdvisor(exercises: exercises).suggestion(for: "squat", sessions: [s], reviews: review(s, effort: 3))
        XCTAssertEqual(advice?.weight, 105)
    }

    func testMissedRepsHoldsTheWeight() {
        let s = session("bench", weight: 80, reps: [8, 7, 6])
        let advice = ProgressionAdvisor(exercises: exercises).suggestion(for: "bench", sessions: [s], reviews: review(s, effort: 2))
        XCTAssertEqual(advice?.kind, .hold)
        XCTAssertEqual(advice?.weight, 80)
        XCTAssertEqual(advice?.reps, 8)
    }

    func testLimitEffortHoldsEvenWhenRepsWereMet() {
        let s = session("bench", weight: 80, reps: [8, 8])
        let advice = ProgressionAdvisor(exercises: exercises).suggestion(for: "bench", sessions: [s], reviews: review(s, effort: 5))
        XCTAssertEqual(advice?.kind, .hold)
        XCTAssertEqual(advice?.reason, "지난번 한계까지 했다고 답했어요")
    }

    func testUsesOnlyTheLatestSessionAndItsHeaviestSets() {
        let old = session("bench", weight: 60, reps: [10, 10], daysAgo: 8)
        let latest = WorkoutSession(date: t0, sets: [
            WorkoutSet(exerciseID: "bench", weight: 50, reps: 12, date: t0),   // warm-up
            WorkoutSet(exerciseID: "bench", weight: 70, reps: 6, date: t0),
            WorkoutSet(exerciseID: "bench", weight: 70, reps: 6, date: t0),
        ])
        let advice = ProgressionAdvisor(exercises: exercises).suggestion(for: "bench", sessions: [old, latest], reviews: [:])
        XCTAssertEqual(advice?.lastWeight, 70)
        XCTAssertEqual(advice?.weight, 72.5)
    }

    func testRoutineTargetDecidesWhetherRepsWereMet() {
        let s = session("bench", weight: 70, reps: [8, 8])
        let advice = ProgressionAdvisor(exercises: exercises).suggestion(for: "bench", sessions: [s], reviews: [:], targetReps: 10)
        XCTAssertEqual(advice?.kind, .hold)
    }

    func testBodyweightAddsARep() {
        let s = session("pullup", weight: 0, reps: [8, 8])
        let advice = ProgressionAdvisor(exercises: exercises).suggestion(for: "pullup", sessions: [s], reviews: review(s, effort: 2))
        XCTAssertEqual(advice?.kind, .moreReps)
        XCTAssertEqual(advice?.reps, 9)
    }

    func testNoHistoryNoSuggestion() {
        XCTAssertNil(ProgressionAdvisor(exercises: exercises).suggestion(for: "bench", sessions: [], reviews: [:]))
    }

    // MARK: Plates

    func testPlatesPerSide() {
        let loading = PlateCalculator().loading(for: 72.5)
        XCTAssertEqual(loading?.perSide, [25, 1.25])
        XCTAssertEqual(loading?.isExact, true)
        XCTAssertEqual(PlateCalculator().loading(for: 100)?.perSide, [25, 15])
        XCTAssertEqual(PlateCalculator().loading(for: 20)?.perSide, [])
    }

    func testPlatesReportWhatCannotBeLoaded() {
        let loading = PlateCalculator().loading(for: 71)
        XCTAssertEqual(loading?.totalKg, 70)
        XCTAssertEqual(loading?.shortKg ?? 0, 1, accuracy: 0.001)
        XCTAssertNil(PlateCalculator().loading(for: 15))
    }

    // MARK: Recovery

    func testRecoverySummaryNamesTheMostTiredMuscle() {
        let recoveries = [
            MuscleRecovery(muscle: .chest, readiness: 0.6, status: .recovering, lastStimulus: t0),
            MuscleRecovery(muscle: .triceps, readiness: 0.31, status: .fatigued, lastStimulus: t0),
            MuscleRecovery(muscle: .back, readiness: 1, status: .noRecentStimulus, lastStimulus: nil),
        ]
        let summary = RecoverySummary(recoveries)
        XCTAssertEqual(summary.headline, "삼두가 가장 지쳐 있어요")
        XCTAssertEqual(summary.overall ?? 0, 0.455, accuracy: 0.001)
        XCTAssertEqual(summary.trained.map(\.muscle), [.triceps, .chest])
    }

    func testRecoverySummaryParticleAndEmptyStates() {
        let chest = RecoverySummary([MuscleRecovery(muscle: .chest, readiness: 0.4, status: .fatigued, lastStimulus: t0)])
        XCTAssertEqual(chest.headline, "가슴이 가장 지쳐 있어요")
        let rested = RecoverySummary([MuscleRecovery(muscle: .chest, readiness: 0.9, status: .recovered, lastStimulus: t0)])
        XCTAssertEqual(rested.headline, "모든 부위가 회복됐어요")
        XCTAssertNil(RecoverySummary([]).overall)
    }

    // MARK: Memo

    @MainActor
    func testMemoIsSavedTrimmedAndClearedWhenBlank() throws {
        let s = session("bench", weight: 70, reps: [8])
        let store = WorkoutStore(sessions: [s], routines: [], reviews: [], bodyCompositions: [])
        store.setMemo("  어깨 컨디션 좋았음 ", for: s.id)
        XCTAssertEqual(store.reviews[s.id]?.memo, "어깨 컨디션 좋았음")
        store.setMemo("   ", for: s.id)
        XCTAssertNil(store.reviews[s.id]?.memo)
    }
}
