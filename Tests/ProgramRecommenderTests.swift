import XCTest
import SwiftData
@testable import PoketGym

/// The first-launch program: split by days and experience, scheme by goal, starting weights, and
/// body basics standing in for a measurement.
@MainActor
final class ProgramRecommenderTests: XCTestCase {
    func testEveryExerciseIsInTheLibrary() {
        for place in ProgramAnswers.Place.allCases {
            for day in ProgramRecommender.Day.allCases {
                for id in ProgramRecommender.exerciseIDs(day, place: place) {
                    XCTAssertNotNil(ExerciseLibrary.byID[id], "\(place) \(day) uses unknown \(id)")
                }
            }
        }
    }

    func testSplitFollowsDaysAndExperience() {
        func names(_ days: Set<Int>, _ exp: ProgramAnswers.Experience) -> [String] {
            ProgramRecommender.plan(for: ProgramAnswers(experience: exp, days: days)).days.map(\.routine.name)
        }
        XCTAssertEqual(names([2, 5], .new), ["전신 A", "전신 B"])
        XCTAssertEqual(names([2, 5], .long), ["상체", "하체"])
        XCTAssertEqual(names([2, 4, 6], .new), ["전신 A", "전신 B", "전신 A"])
        XCTAssertEqual(names([2, 4, 6], .regular), ["밀기", "당기기", "하체"])
        XCTAssertEqual(names([2, 3, 5, 6], .regular), ["상체", "하체", "상체", "하체"])
        XCTAssertEqual(names([2, 3, 4, 5, 6, 7], .long), ["밀기", "당기기", "하체", "밀기", "당기기", "하체"])
        // Sunday (1) is the last day of the week, not the first.
        XCTAssertEqual(ProgramRecommender.plan(for: ProgramAnswers(experience: .regular, days: [1, 2, 4])).days.map(\.weekday), [2, 4, 1])
    }

    func testRepeatedDaysShareOneRoutine() {
        let plan = ProgramRecommender.plan(for: ProgramAnswers(experience: .regular, days: [2, 3, 5, 6]))
        XCTAssertEqual(plan.routines.map(\.name), ["상체", "하체"])
        XCTAssertEqual(plan.weekPlan[2], plan.weekPlan[5])
    }

    func testStrongestGoalPicksTheScheme() {
        let strength = ProgramRecommender.plan(for: ProgramAnswers(goals: [.muscle, .strength]))
        XCTAssertEqual(strength.routines.first?.items.first?.reps, 5)
        let health = ProgramRecommender.plan(for: ProgramAnswers(goals: []))
        XCTAssertEqual(health.routines.first?.items.last?.sets, 2)
    }

    func testStartingWeightsAreLightAndRounded() {
        var answers = ProgramAnswers(goals: [.muscle], experience: .regular, days: [2, 4, 6], sex: .male, bodyweightKg: 70)
        // 70 × 0.4 × 0.85 = 23.8 -> 25 kg bench.
        XCTAssertEqual(ProgramRecommender.startingWeight("bench_press", answers: answers), 25)
        answers.sex = nil
        answers.experience = .new
        // 70 × 0.25 × 0.6 = 10.5, but never below the empty bar.
        XCTAssertEqual(ProgramRecommender.startingWeight("bench_press", answers: answers), 20)
        XCTAssertEqual(ProgramRecommender.startingWeight("dumbbell_press", answers: answers), 4)
        XCTAssertNil(ProgramRecommender.startingWeight("lat_pulldown", answers: answers))
        answers.bodyweightKg = nil
        XCTAssertNil(ProgramRecommender.startingWeight("bench_press", answers: answers))
    }

    func testOnlyTheMainLiftsGetAWeight() {
        let plan = ProgramRecommender.plan(for: ProgramAnswers(experience: .regular, days: [2, 4, 6], place: .gym, sex: .female, bodyweightKg: 60))
        let push = try? XCTUnwrap(plan.routines.first { $0.name == "밀기" })
        XCTAssertNotNil(push?.items[0].weightKg)
        XCTAssertNotNil(push?.items[1].weightKg)
        XCTAssertTrue(push?.items.dropFirst(2).allSatisfy { $0.weightKg == nil } ?? false)
        let bodyweight = ProgramRecommender.plan(for: ProgramAnswers(place: .bodyweight, bodyweightKg: 60))
        XCTAssertTrue(bodyweight.routines.flatMap(\.items).allSatisfy { $0.weightKg == nil })
    }

    func testApplyingThePlanReplacesRoutinesAndPinsDays() throws {
        let repo = SwiftDataWorkoutRepository(container: try SwiftDataWorkoutRepository.makeContainer(inMemory: true))
        let store = WorkoutStore(repository: repo)
        let plan = ProgramRecommender.plan(for: ProgramAnswers(goals: [.muscle], experience: .regular, days: [2, 4, 6], sex: .male, bodyweightKg: 70))
        store.applyPlan(plan)
        XCTAssertEqual(store.routines.map(\.name), ["밀기", "당기기", "하체"])
        XCTAssertEqual(store.planMode, .weekday)
        XCTAssertEqual(store.weekPlan.count, 3)
        let again = WorkoutStore(repository: repo)
        XCTAssertEqual(again.routines.first { $0.name == "밀기" }?.items.first?.weightKg, 25, "target weights are saved")
    }

    func testEditingARoutineKeepsTargetWeights() throws {
        let store = WorkoutStore(sessions: [], routines: [Routine(name: "밀기", items: [RoutineItem(exerciseID: "bench_press", sets: 4, reps: 8, weightKg: 25)])])
        let id = try XCTUnwrap(store.routines.first?.id)
        try store.updateRoutine(id: id, name: "가슴")
        XCTAssertEqual(store.routines.first?.items.first?.weightKg, 25)
    }

    func testBodyBasicsStandInForAMeasurement() {
        let store = WorkoutStore(sessions: [], routines: [])
        XCTAssertNil(store.latestBodyweightKg)
        store.setBodyBasics(BodyBasics(sex: .male, heightCm: 175, weightKg: 72, age: 30))
        XCTAssertEqual(store.latestBodyweightKg, 72)
        store.setBodyBasics(BodyBasics(sex: .male, heightCm: 175, weightKg: 20, age: 30))
        XCTAssertEqual(store.bodyBasics?.weightKg, 72, "implausible numbers are not saved")
        try? store.addBodyComposition(BodyComposition(date: .now, sex: .male, heightCm: 175, weightKg: 75, bodyFatPercent: 18, source: .manual))
        XCTAssertEqual(store.latestBodyweightKg, 75, "a measurement wins over typed numbers")
    }

    func testDecimalInputIsCleanedUp() {
        XCTAssertEqual(OnboardingView.sanitize("72.55", decimals: true), "72.5")
        XCTAssertEqual(OnboardingView.sanitize("172cm", decimals: false), "172")
        XCTAssertEqual(OnboardingView.sanitize("70,5", decimals: true), "70.5")
        XCTAssertEqual(OnboardingView.sanitize("1.2.3", decimals: true), "1.2")
    }
}
