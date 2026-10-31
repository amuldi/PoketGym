import XCTest
import SwiftData
@testable import PoketGym

@MainActor
final class PersistenceTests: XCTestCase {
    private func memoryRepository() throws -> SwiftDataWorkoutRepository {
        SwiftDataWorkoutRepository(container: try SwiftDataWorkoutRepository.makeContainer(inMemory: true))
    }

    private func store(_ repo: SwiftDataWorkoutRepository,
                       seedSessions: [WorkoutSession] = SampleData.sessions(),
                       seedRoutines: [Routine] = SampleData.routines) -> WorkoutStore {
        WorkoutStore(repository: repo, seedSessions: seedSessions, seedRoutines: seedRoutines)
    }

    func testFirstLaunchSeedsSampleData() throws {
        let s = store(try memoryRepository())
        XCTAssertEqual(s.sessions.count, SampleData.sessions().count)
        XCTAssertEqual(s.routines.map(\.name), SampleData.routines.map(\.name))
        XCTAssertNil(s.persistenceError)
    }

    func testRealInstallStartsWithRoutinesButNoWorkouts() throws {
        let s = WorkoutStore(repository: try memoryRepository())
        XCTAssertTrue(s.sessions.isEmpty)
        XCTAssertEqual(s.routines.map(\.name), SampleData.routines.map(\.name))
    }

    func testSeedRunsOnlyOnceEvenIfEverythingIsDeleted() throws {
        let repo = try memoryRepository()
        let first = store(repo)
        first.sessions.map(\.id).forEach(first.deleteSession(id:))
        first.routines.map(\.id).forEach(first.deleteRoutine(id:))

        let second = store(repo)
        XCTAssertTrue(second.sessions.isEmpty)
        XCTAssertTrue(second.routines.isEmpty)
    }

    func testSeedDoesNotDuplicateExistingData() throws {
        let repo = try memoryRepository()
        _ = store(repo)
        let second = store(repo)
        XCTAssertEqual(second.sessions.count, SampleData.sessions().count)
        XCTAssertEqual(second.routines.count, SampleData.routines.count)
    }

    func testFinishedWorkoutSurvivesRestore() throws {
        let repo = try memoryRepository()
        let a = store(repo, seedSessions: [])
        try a.startWorkout(exerciseIDs: ["bench_press"])
        try a.addSet(exerciseID: "bench_press", weight: 60, reps: 8)
        try a.addSet(exerciseID: "bench_press", weight: 62.5, reps: 6)
        let finished = try XCTUnwrap(try a.finishWorkout())

        let b = store(repo, seedSessions: [])
        XCTAssertNil(b.activeWorkout)
        XCTAssertEqual(b.sessions.count, 1)
        XCTAssertEqual(b.sessions[0].id, finished.id)
        XCTAssertEqual(b.sessions[0].sets.map(\.weight), [60, 62.5])
        XCTAssertEqual(b.sessions[0].sets.map(\.reps), [8, 6])
        XCTAssertEqual(b.sessions[0].sets.map(\.id), finished.sets.map(\.id))
    }

    func testActiveWorkoutIsSavedImmediatelyAndRestored() throws {
        let repo = try memoryRepository()
        let a = store(repo, seedSessions: [])
        try a.startWorkout(exerciseIDs: ["squat"], routineName: "하체")
        try a.addSet(exerciseID: "squat", weight: 100, reps: 5)
        try a.addExercise("leg_press")

        let b = store(repo, seedSessions: [])
        let active = try XCTUnwrap(b.activeWorkout)
        XCTAssertEqual(active.routineName, "하체")
        XCTAssertEqual(active.exerciseIDs, ["squat", "leg_press"])
        XCTAssertEqual(active.sets.count, 1)
        XCTAssertTrue(b.sessions.isEmpty)
    }

    func testFinishingClearsActiveWorkoutWithoutDuplicates() throws {
        let repo = try memoryRepository()
        let a = store(repo, seedSessions: [])
        try a.startWorkout()
        try a.addSet(exerciseID: "squat", weight: 100, reps: 5)
        try a.finishWorkout()
        let b = store(repo, seedSessions: [])
        XCTAssertNil(b.activeWorkout)
        XCTAssertEqual(b.sessions.count, 1)
    }

    func testCancelAndRemoveSetArePersisted() throws {
        let repo = try memoryRepository()
        let a = store(repo, seedSessions: [])
        try a.startWorkout()
        let set = try a.addSet(exerciseID: "squat", weight: 100, reps: 5)
        a.removeSet(id: set.id)
        XCTAssertEqual(store(repo, seedSessions: []).activeWorkout?.sets.count, 0)
        a.cancelWorkout()
        XCTAssertNil(store(repo, seedSessions: []).activeWorkout)
    }

    func testRoutinesPersistInOrderAndDelete() throws {
        let repo = try memoryRepository()
        let a = store(repo, seedSessions: [], seedRoutines: [])
        let r1 = try a.addRoutine(name: "A", exerciseIDs: ["squat"])
        _ = try a.addRoutine(name: "B", exerciseIDs: ["bench_press", "chest_fly"])
        XCTAssertEqual(store(repo, seedSessions: [], seedRoutines: []).routines.map(\.name), ["A", "B"])
        a.deleteRoutine(id: r1.id)
        let b = store(repo, seedSessions: [], seedRoutines: [])
        XCTAssertEqual(b.routines.map(\.name), ["B"])
        XCTAssertEqual(b.routines[0].exerciseIDs, ["bench_press", "chest_fly"])
    }

    func testRoutineTargetsAndSplitArePersisted() throws {
        let repo = try memoryRepository()
        let a = store(repo, seedSessions: [], seedRoutines: [])
        a.applyProgram(try XCTUnwrap(ProgramCatalog.program(id: "home-dumbbell-ul")))
        var items = a.routines[1].items
        items[0].sets = 6
        try a.updateRoutine(id: a.routines[1].id, items: items)
        let b = store(repo, seedSessions: [], seedRoutines: [])
        XCTAssertEqual(b.routines.map(\.name), ["덤벨 상체", "덤벨 하체"])
        XCTAssertEqual(b.routines[1].items[0].sets, 6)
        XCTAssertEqual(b.routines[0].items[0].reps, 10)
    }

    func testDeleteSessionIsPersisted() throws {
        let repo = try memoryRepository()
        let a = store(repo)
        let victim = try XCTUnwrap(a.sessions.first)
        a.deleteSession(id: victim.id)
        XCTAssertFalse(store(repo).sessions.contains { $0.id == victim.id })
    }

    func testRestoredSessionsFeedAnalyticsUnchanged() throws {
        let repo = try memoryRepository()
        let seeded = SampleData.sessions()
        let restored = store(repo, seedSessions: seeded).sessions
        let calc = MuscleLoadCalculator(bodyweightKg: 70)
        XCTAssertEqual(calc.load(for: restored), calc.load(for: seeded))
    }

    func testBodyweightFlagComesFromCodeNotStorage() throws {
        // Stored sets only keep exerciseID, so isBodyweight is always the current library value.
        let repo = try memoryRepository()
        let a = store(repo, seedSessions: [])
        try a.startWorkout()
        try a.addSet(exerciseID: "pull_up", weight: 0, reps: 10)
        let restored = try XCTUnwrap(try a.finishWorkout())
        let b = store(repo, seedSessions: [])
        let load = MuscleLoadCalculator(bodyweightKg: 70).load(for: b.sessions)
        XCTAssertEqual(b.sessions.first?.id, restored.id)
        XCTAssertEqual(load[.back] ?? 0, 700, accuracy: 0.001)
    }

    func testDataSurvivesReopeningTheOnDiskDatabase() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("moru.store")

        var finishedID: UUID?
        do {
            let repo = SwiftDataWorkoutRepository(container: try SwiftDataWorkoutRepository.makeContainer(url: url))
            let s = store(repo, seedSessions: [])
            try s.startWorkout()
            try s.addSet(exerciseID: "hip_thrust", weight: 80, reps: 10)
            finishedID = try s.finishWorkout()?.id
            try s.startWorkout()
            try s.addSet(exerciseID: "squat", weight: 90, reps: 5)   // left in progress
        }

        let repo2 = SwiftDataWorkoutRepository(container: try SwiftDataWorkoutRepository.makeContainer(url: url))
        let s2 = store(repo2, seedSessions: [])
        XCTAssertEqual(s2.sessions.map(\.id), [try XCTUnwrap(finishedID)])
        XCTAssertEqual(s2.activeWorkout?.sets.map(\.exerciseID), ["squat"])
    }
}
