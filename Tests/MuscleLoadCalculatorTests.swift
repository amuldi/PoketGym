import XCTest
@testable import MORU

final class MuscleLoadCalculatorTests: XCTestCase {
    func testMockExercisesCoverAllRequestedAndReferenceValidMuscles() {
        XCTAssertEqual(MockExercises.all.count, 15)
        XCTAssertEqual(Set(MockExercises.all.map(\.id)).count, 15)
        XCTAssertTrue(MockExercises.all.allSatisfy { !$0.contributions.isEmpty })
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

    func testMockSessionsNonEmpty() {
        XCTAssertFalse(MuscleLoadCalculator().load(for: MockWorkoutData.sessions()).isEmpty)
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
        XCTAssertEqual(unweighted[.biceps] ?? 0, 420, accuracy: 0.001) // 700 x 0.6
        XCTAssertEqual(unweighted[.abs] ?? 0, 140, accuracy: 0.001)    // 700 x 0.2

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
