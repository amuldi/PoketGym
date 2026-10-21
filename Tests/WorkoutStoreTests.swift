import XCTest
@testable import PoketGym

@MainActor
final class WorkoutStoreTests: XCTestCase {
    private func makeStore(sessions: [WorkoutSession] = []) -> WorkoutStore {
        WorkoutStore(sessions: sessions)
    }

    func testSeededSessionsAreNewestFirst() {
        let store = WorkoutStore(sessions: SampleData.sessions().reversed())
        XCTAssertEqual(store.sessions.count, 3)
        XCTAssertEqual(store.sessions.map(\.date), store.sessions.map(\.date).sorted(by: >))
    }

    func testLogAndFinishWorkoutAddsSessionAtTop() throws {
        let store = WorkoutStore()
        let start = Date.now.addingTimeInterval(60)
        try store.startWorkout(now: start)
        try store.addExercise("squat")
        try store.addSet(exerciseID: "squat", weight: 100, reps: 5)
        try store.addSet(exerciseID: "bench_press", weight: 60, reps: 8)
        XCTAssertEqual(store.activeWorkout?.exerciseIDs, ["squat", "bench_press"])

        let session = try XCTUnwrap(try store.finishWorkout())
        XCTAssertNil(store.activeWorkout)
        XCTAssertEqual(session.sets.count, 2)
        // An empty workout's clock starts at its first set.
        XCTAssertEqual(session.date, session.sets.first?.date)
        XCTAssertNotEqual(session.date, start)
        XCTAssertEqual(store.sessions.first?.id, session.id)
        XCTAssertEqual(store.sessions.count, 4)
    }

    func testValidationRejectsInvalidSets() throws {
        let store = makeStore()
        XCTAssertThrowsError(try store.addSet(exerciseID: "squat", weight: 50, reps: 5)) {
            XCTAssertEqual($0 as? WorkoutLogError, .noActiveWorkout)
        }
        try store.startWorkout()
        XCTAssertThrowsError(try store.addSet(exerciseID: "squat", weight: 50, reps: 0)) {
            XCTAssertEqual($0 as? WorkoutLogError, .invalidReps)
        }
        XCTAssertThrowsError(try store.addSet(exerciseID: "squat", weight: -1, reps: 5)) {
            XCTAssertEqual($0 as? WorkoutLogError, .invalidWeight)
        }
        XCTAssertThrowsError(try store.addSet(exerciseID: "nope", weight: 10, reps: 5)) {
            XCTAssertEqual($0 as? WorkoutLogError, .unknownExercise)
        }
        // Bodyweight (0 kg) is allowed.
        XCTAssertNoThrow(try store.addSet(exerciseID: "pull_up", weight: 0, reps: 10))
        XCTAssertEqual(store.activeWorkout?.sets.count, 1)
    }

    func testCannotStartTwoWorkouts() throws {
        let store = makeStore()
        try store.startWorkout()
        XCTAssertThrowsError(try store.startWorkout()) {
            XCTAssertEqual($0 as? WorkoutLogError, .workoutAlreadyActive)
        }
    }

    func testFinishingEmptyWorkoutDiscardsIt() throws {
        let store = makeStore()
        try store.startWorkout(exerciseIDs: ["squat"])
        XCTAssertNil(try store.finishWorkout())
        XCTAssertNil(store.activeWorkout)
        XCTAssertTrue(store.sessions.isEmpty)
        XCTAssertThrowsError(try store.finishWorkout())
    }

    func testCancelAndRemoveSet() throws {
        let store = makeStore()
        try store.startWorkout()
        let set = try store.addSet(exerciseID: "squat", weight: 80, reps: 5)
        store.removeSet(id: set.id)
        XCTAssertEqual(store.activeWorkout?.sets.isEmpty, true)
        store.cancelWorkout()
        XCTAssertNil(store.activeWorkout)
        XCTAssertTrue(store.sessions.isEmpty)
    }

    func testGroupedByExercisePreservesOrder() {
        let d = Date.now
        let sets = [
            WorkoutSet(exerciseID: "a", weight: 1, reps: 1, date: d),
            WorkoutSet(exerciseID: "b", weight: 1, reps: 1, date: d),
            WorkoutSet(exerciseID: "a", weight: 2, reps: 1, date: d),
        ]
        let groups = WorkoutStore.groupedByExercise(sets)
        XCTAssertEqual(groups.map(\.exerciseID), ["a", "b"])
        XCTAssertEqual(groups[0].sets.map(\.weight), [1, 2])
    }
}
