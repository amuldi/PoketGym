import XCTest
import SwiftData
@testable import PoketGym

/// Fixes from the pre-release review: editing history, own exercises, the workout draft, reminders.
@MainActor
final class ReleasePrepTests: XCTestCase {
    override func setUp() {
        // Own exercises from an older run of the host app would leak into the library counts.
        UserDefaults.standard.removeObject(forKey: CustomExercises.storageKey)
    }

    private func persistentStore() throws -> (WorkoutStore, SwiftDataWorkoutRepository) {
        let repo = SwiftDataWorkoutRepository(container: try SwiftDataWorkoutRepository.makeContainer(inMemory: true))
        return (WorkoutStore(repository: repo), repo)
    }

    func testEditingAWorkoutKeepsItsStickersAndMovesItsDate() throws {
        let store = WorkoutStore(sessions: [])
        try store.startWorkout(exerciseIDs: ["bench_press"])
        try store.addSet(exerciseID: "bench_press", weight: 60, reps: 8)
        let session = try XCTUnwrap(try store.finishWorkout())
        let stickers = store.reviews[session.id]?.stickerIDs

        let earlier = session.date.addingTimeInterval(-86_400)
        let fixed = WorkoutSet(id: session.sets[0].id, exerciseID: "bench_press", weight: 62.5, reps: 8, date: earlier)
        try store.updateSession(WorkoutSession(id: session.id, date: earlier, sets: [fixed]))

        XCTAssertEqual(store.sessions.first?.sets.first?.weight, 62.5)
        XCTAssertEqual(store.sessions.first?.date, earlier)
        XCTAssertEqual(store.reviews[session.id]?.stickerIDs, stickers)
        XCTAssertEqual(store.reviews[session.id]?.date, earlier)
    }

    func testAPastWorkoutCountsButEarnsNoStickers() throws {
        let store = WorkoutStore(sessions: [])
        let yesterday = Date.now.addingTimeInterval(-86_400)
        let set = WorkoutSet(exerciseID: "squat", weight: 100, reps: 5, date: yesterday)
        let session = try store.addPastSession(date: yesterday, sets: [set])
        XCTAssertEqual(store.sessions.map(\.id), [session.id])
        XCTAssertNil(store.reviews[session.id])
        XCTAssertEqual(store.lifetimeTotalKg, 500)
    }

    func testPastWorkoutsCannotBeEmptyOrInTheFuture() {
        let store = WorkoutStore(sessions: [])
        XCTAssertThrowsError(try store.addPastSession(date: .now, sets: []))
        let tomorrow = Date.now.addingTimeInterval(86_400)
        XCTAssertThrowsError(try store.addPastSession(date: tomorrow, sets: [WorkoutSet(exerciseID: "squat", weight: 100, reps: 5, date: tomorrow)]))
    }

    func testOwnExerciseCanBeLoggedAndAnalysed() throws {
        let store = WorkoutStore(sessions: [], exercises: ExerciseLibrary.bundled)
        let exercise = try store.addCustomExercise(name: "해머 인클라인", muscle: .chest, equipment: "leverage machine")
        XCTAssertTrue(exercise.id.hasPrefix(CustomExercises.idPrefix))
        XCTAssertEqual(exercise.category, "chest")
        XCTAssertNotNil(ExerciseLibrary.byID[exercise.id], "analyses that read the library find it")
        try store.startWorkout(exerciseIDs: [exercise.id])
        try store.addSet(exerciseID: exercise.id, weight: 40, reps: 10)
        XCTAssertNotNil(try store.finishWorkout())
        XCTAssertGreaterThan(store.muscleLoads(.today)[.chest] ?? 0, 0)
        XCTAssertThrowsError(try store.addCustomExercise(name: "해머 인클라인", muscle: .chest, equipment: nil), "no duplicate names")
        XCTAssertThrowsError(try store.addCustomExercise(name: "  ", muscle: .chest, equipment: nil))
    }

    func testBackupBringsOwnExercisesSoTheirSetsRestore() throws {
        let source = WorkoutStore(sessions: [], routines: [], exercises: ExerciseLibrary.bundled)
        let exercise = try source.addCustomExercise(name: "랜드마인 프레스 \(UUID().uuidString.prefix(4))", muscle: .shoulder, equipment: "barbell")
        _ = try source.addPastSession(date: .now.addingTimeInterval(-3600), sets: [WorkoutSet(exerciseID: exercise.id, weight: 30, reps: 10, date: .now)])
        let backup = try AppBackup.decode(source.makeBackup().encoded())
        XCTAssertEqual(backup.customExercises?.map(\.id), [exercise.id])

        let target = WorkoutStore(sessions: [], routines: [], exercises: ExerciseLibrary.bundled)
        XCTAssertEqual(target.restore(backup).sessions, 1)
        XCTAssertNotNil(target.exercise(id: exercise.id))
    }

    func testWorkoutDraftSurvivesARelaunchAndClearsWithTheWorkout() throws {
        let suite = "draft.test"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let draft = WorkoutDraft(defaults: defaults)
        draft.plans["squat"] = [WorkoutDraft.Row(weight: 100, reps: 5)]
        draft.rest = WorkoutDraft.Rest(end: .now.addingTimeInterval(60), length: 90)

        let relaunched = WorkoutDraft(defaults: defaults)
        XCTAssertEqual(relaunched.plans["squat"]?.first?.weight, 100)
        XCTAssertNotNil(relaunched.rest)

        let later = WorkoutDraft(defaults: defaults, now: .now.addingTimeInterval(120))
        XCTAssertNil(later.rest, "a rest that ran out while closed is over")

        relaunched.reset()
        XCTAssertTrue(WorkoutDraft(defaults: defaults).plans.isEmpty)
    }

    func testPauseIsSavedAndRestored() throws {
        let (store, repo) = try persistentStore()
        try store.startWorkout(exerciseIDs: ["bench_press"])
        try store.addSet(exerciseID: "bench_press", weight: 60, reps: 8)
        let paused = Date.now
        store.pauseWorkout(now: paused)
        let again = WorkoutStore(repository: repo)
        XCTAssertEqual(try XCTUnwrap(again.activeWorkout?.pausedAt).timeIntervalSince1970, paused.timeIntervalSince1970, accuracy: 0.001)
        XCTAssertEqual(again.activeWorkout?.sets.count, 1)
        store.cancelWorkout()
    }

    func testActiveWorkoutSavesInPlace() throws {
        let (store, repo) = try persistentStore()
        try store.startWorkout(exerciseIDs: ["bench_press", "squat"])
        let first = try store.addSet(exerciseID: "bench_press", weight: 60, reps: 8)
        try store.addSet(exerciseID: "squat", weight: 100, reps: 5)
        store.setRPE(8, forSet: first.id)
        store.removeSet(id: first.id)
        let again = WorkoutStore(repository: repo)
        XCTAssertEqual(again.activeWorkout?.sets.map(\.exerciseID), ["squat"])
        XCTAssertEqual(again.activeWorkout?.exerciseIDs, ["bench_press", "squat"])
        store.cancelWorkout()
        XCTAssertNil(WorkoutStore(repository: repo).activeWorkout)
    }

    func testRemindersFollowThePlanAndSkipADayAlreadyDone() throws {
        let store = WorkoutStore(sessions: [], routines: SampleData.routines)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let monday = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 10, day: 26, hour: 8)))
        store.setPlan(routineID: SampleData.routines[0].id, weekday: 2)   // Monday
        store.setPlan(routineID: SampleData.routines[1].id, weekday: 4)   // Wednesday
        let days = WorkoutReminder.days(store: store, minutes: 19 * 60, now: monday, calendar: calendar)
        XCTAssertEqual(days.first?.body, "오늘은 \(SampleData.routines[0].name) 하는 날이에요")
        XCTAssertTrue(days.allSatisfy { [2, 4].contains(calendar.component(.weekday, from: $0.date)) })

        _ = try store.addPastSession(date: monday, sets: [WorkoutSet(exerciseID: "bench_press", weight: 60, reps: 8, date: monday)], now: monday)
        let afterWorkout = WorkoutReminder.days(store: store, minutes: 19 * 60, now: monday, calendar: calendar)
        XCTAssertFalse(afterWorkout.contains { calendar.isDate($0.date, inSameDayAs: monday) })
    }
}
