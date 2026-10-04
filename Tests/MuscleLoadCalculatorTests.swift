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
