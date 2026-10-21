import XCTest
@testable import PoketGym

@MainActor
final class RoutineTests: XCTestCase {
    func testSampleRoutinesReferenceKnownExercises() {
        XCTAssertFalse(SampleData.routines.isEmpty)
        for routine in SampleData.routines {
            XCTAssertFalse(routine.exerciseIDs.isEmpty)
            XCTAssertTrue(routine.exerciseIDs.allSatisfy { ExerciseLibrary.byID[$0] != nil }, routine.name)
        }
    }

    func testStartWorkoutFromRoutineUsesOrderedExercises() throws {
        let store = WorkoutStore(sessions: [])
        let routine = try XCTUnwrap(store.routines.first)
        try store.startWorkout(from: routine)
        XCTAssertEqual(store.activeWorkout?.exerciseIDs, routine.exerciseIDs)
        XCTAssertEqual(store.activeWorkout?.routineName, routine.name)
        XCTAssertEqual(store.activeWorkout?.sets.isEmpty, true)
    }

    func testAddRoutineValidatesAndDedupes() throws {
        let store = WorkoutStore(sessions: [], routines: [])
        XCTAssertThrowsError(try store.addRoutine(name: "  ", exerciseIDs: ["squat"])) {
            XCTAssertEqual($0 as? WorkoutLogError, .emptyRoutineName)
        }
        XCTAssertThrowsError(try store.addRoutine(name: "Legs", exerciseIDs: [])) {
            XCTAssertEqual($0 as? WorkoutLogError, .emptyRoutine)
        }
        XCTAssertThrowsError(try store.addRoutine(name: "Legs", exerciseIDs: ["nope"])) {
            XCTAssertEqual($0 as? WorkoutLogError, .unknownExercise)
        }
        let routine = try store.addRoutine(name: " Legs ", exerciseIDs: ["squat", "leg_press", "squat"])
        XCTAssertEqual(routine.name, "Legs")
        XCTAssertEqual(routine.exerciseIDs, ["squat", "leg_press"])
        XCTAssertEqual(store.routines.count, 1)
        store.deleteRoutine(id: routine.id)
        XCTAssertTrue(store.routines.isEmpty)
    }
}
