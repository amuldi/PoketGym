import XCTest
@testable import PoketGym

final class MuscleLoadCalculatorTests: XCTestCase {
    func testExerciseLibraryCoverAllRequestedAndReferenceValidMuscles() {
        XCTAssertEqual(ExerciseLibrary.bundled.count, 1324)
        XCTAssertEqual(Set(ExerciseLibrary.bundled.map(\.id)).count, 1324)
        XCTAssertGreaterThanOrEqual(ExerciseLibrary.bundled.filter { !$0.contributions.isEmpty }.count, 1300)
    }

    func testMuscleDisplayNamesNonEmpty() {
        XCTAssertEqual(Muscle.allCases.count, 10)
        XCTAssertTrue(Muscle.allCases.allSatisfy { !$0.displayName.isEmpty })
    }

    func testBenchPressLoad() {
        let set = WorkoutSet(exerciseID: "bench_press", weight: 100, reps: 10, date: .now)
        let load = MuscleLoadCalculator().load(for: [set])
        XCTAssertEqual(load[.chest], 1000)
        XCTAssertEqual(load[.triceps], 500)
        XCTAssertEqual(load[.shoulder] ?? 0, 400, accuracy: 0.001)
        XCTAssertNil(load[.calf])
    }

    func testUnknownExerciseIgnored() {
        let set = WorkoutSet(exerciseID: "nope", weight: 100, reps: 10, date: .now)
        XCTAssertTrue(MuscleLoadCalculator().load(for: [set]).isEmpty)
    }

    func testSampleSessionsProduceLoad() {
        XCTAssertFalse(MuscleLoadCalculator().load(for: SampleData.sessions()).isEmpty)
    }
}

final class MuscleLoadCalculatorExtensionTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_767_571_200) // 2026-01-05 00:00 UTC

    func testBodyweightExerciseWithoutKnownBodyweightKeepsLegacyBehavior() {
        let set = WorkoutSet(exerciseID: "pull_up", weight: 0, reps: 10, date: t0)
        let load = MuscleLoadCalculator().load(for: [set])
        XCTAssertEqual(load[.back] ?? 0, 0)
    }

    func testBodyweightExerciseUsesBodyweightPlusAddedWeight() {
        let calc = MuscleLoadCalculator(bodyweightKg: 70)
        let unweighted = calc.load(for: [WorkoutSet(exerciseID: "pull_up", weight: 0, reps: 10, date: t0)])
        XCTAssertEqual(unweighted[.back] ?? 0, 700, accuracy: 0.001)   // 70 x 10 x 1.0
        XCTAssertEqual(unweighted[.biceps] ?? 0, 350, accuracy: 0.001) // 700 x 0.5
        XCTAssertEqual(unweighted[.abs] ?? 0, 70, accuracy: 0.001)     // 700 x 0.1

        let weighted = calc.load(for: [WorkoutSet(exerciseID: "pull_up", weight: 10, reps: 10, date: t0)])
        XCTAssertEqual(weighted[.back] ?? 0, 800, accuracy: 0.001)     // (70 + 10) x 10
    }

    func testBodyweightDoesNotAffectNonBodyweightExercises() {
        let set = WorkoutSet(exerciseID: "bench_press", weight: 100, reps: 10, date: t0)
        XCTAssertEqual(MuscleLoadCalculator(bodyweightKg: 70).load(for: [set])[.chest], 1000)
    }

    func testNegativeInputsProduceNoNegativeLoad() {
        let set = WorkoutSet(exerciseID: "bench_press", weight: -50, reps: 10, date: t0)
        XCTAssertEqual(MuscleLoadCalculator().load(for: [set])[.chest] ?? 0, 0)
    }

    func testDateIntervalFilterIsInclusive() {
        let inside = WorkoutSet(exerciseID: "biceps_curl", weight: 10, reps: 10, date: t0)
        let edge = WorkoutSet(exerciseID: "biceps_curl", weight: 20, reps: 10, date: t0.addingTimeInterval(86_400))
        let outside = WorkoutSet(exerciseID: "biceps_curl", weight: 30, reps: 10, date: t0.addingTimeInterval(-1))
        let interval = DateInterval(start: t0, duration: 86_400)
        let calc = MuscleLoadCalculator()
        XCTAssertEqual(calc.load(for: [inside, edge, outside], in: interval)[.biceps], 300)

        let session = WorkoutSession(date: t0, sets: [inside, edge, outside])
        XCTAssertEqual(calc.load(for: [session], in: interval)[.biceps], 300)
    }
}

final class ExerciseMappingTests: XCTestCase {
    private func weights(_ id: String) -> [Muscle: Double] {
        Dictionary(uniqueKeysWithValues: ExerciseLibrary.byID[id]!.contributions.map { ($0.muscle, $0.weight) })
    }

    func testAdjustedMappings() {
        XCTAssertEqual(weights("pull_up"), [.back: 1.0, .biceps: 0.5, .abs: 0.1])
        XCTAssertEqual(weights("shoulder_press"), [.shoulder: 1.0, .triceps: 0.4, .chest: 0.1])
        XCTAssertEqual(weights("squat")[.hamstring], 0.3)
        XCTAssertEqual(weights("leg_press")[.hamstring], 0.2)
    }

    func testNewExercisesAreEstimatedMappings() {
        XCTAssertEqual(ExerciseLibrary.byID["romanian_deadlift"]?.name, "barbell romanian deadlift")
        XCTAssertEqual(weights("romanian_deadlift"), [.hamstring: 1.0, .glute: 0.7, .back: 0.3])
        XCTAssertEqual(ExerciseLibrary.byID["hip_thrust"]?.name, "barbell glute bridge")
        XCTAssertEqual(weights("hip_thrust"), [.glute: 1.0, .hamstring: 0.4])
    }

    func testPullUpIsBodyweightAndBodyweightDatasetEntriesToo() {
        XCTAssertTrue(ExerciseLibrary.byID["pull_up"]?.isBodyweight ?? false)
        XCTAssertFalse(ExerciseLibrary.byID["bench_press"]?.isBodyweight ?? true)
        XCTAssertTrue(ExerciseLibrary.bundled.filter(\.isBodyweight).count > 100)
    }

    func testRomanianDeadliftLoad() {
        let rdl = WorkoutSet(exerciseID: "romanian_deadlift", weight: 100, reps: 10, date: .now)
        let load = MuscleLoadCalculator().load(for: [rdl])
        XCTAssertEqual(load[.hamstring] ?? 0, 1000, accuracy: 0.001)
        XCTAssertEqual(load[.glute] ?? 0, 700, accuracy: 0.001)
        XCTAssertEqual(load[.back] ?? 0, 300, accuracy: 0.001)
    }
}
