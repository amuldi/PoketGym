import Foundation
import Observation

enum WorkoutLogError: Error, Equatable {
    case workoutAlreadyActive
    case noActiveWorkout
    case unknownExercise
    case invalidReps
    case invalidWeight
    case emptyRoutineName
    case emptyRoutine
}

/// Store for workout logging, history and routines.
/// With a `WorkoutRepository` every change is saved immediately and restored on launch;
/// without one (tests, previews) it is purely in-memory.
@MainActor
@Observable
final class WorkoutStore {
    /// Past sessions, newest first.
    private(set) var sessions: [WorkoutSession]
    private(set) var activeWorkout: ActiveWorkout?
    private(set) var routines: [Routine]
    let exercises: [Exercise]
    private let exercisesByID: [String: Exercise]
    @ObservationIgnored private let repository: (any WorkoutRepository)?
    /// Last repository failure, if any (nil after the next successful save).
    private(set) var persistenceError: Error?

    init(sessions: [WorkoutSession] = MockWorkoutData.sessions(),
         routines: [Routine] = MockRoutines.all,
         exercises: [Exercise] = MockExercises.all) {
        self.sessions = sessions.sorted { $0.date > $1.date }
        self.routines = routines
        self.exercises = exercises
        self.exercisesByID = Dictionary(exercises.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.repository = nil
    }

    /// Persistent store: seeds `seedSessions`/`seedRoutines` on first run only, then restores
    /// sessions, routines and any in-progress workout from the repository.
    init(repository: any WorkoutRepository,
         seedSessions: [WorkoutSession] = MockWorkoutData.sessions(),
         seedRoutines: [Routine] = MockRoutines.all,
         exercises: [Exercise] = MockExercises.all) {
        self.exercises = exercises
        self.exercisesByID = Dictionary(exercises.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.repository = repository
        self.sessions = []
        self.routines = []
        do {
            try repository.seedIfNeeded(sessions: seedSessions, routines: seedRoutines)
            sessions = try repository.loadCompletedSessions().sorted { $0.date > $1.date }
            routines = try repository.loadRoutines()
            activeWorkout = try repository.loadActiveWorkout()
        } catch {
            persistenceError = error
        }
    }

    func exercise(id: String) -> Exercise? { exercisesByID[id] }

    // MARK: - Logging

    func startWorkout(exerciseIDs: [String] = [], routineName: String? = nil, now: Date = .now) throws {
        guard activeWorkout == nil else { throw WorkoutLogError.workoutAlreadyActive }
        guard exerciseIDs.allSatisfy({ exercisesByID[$0] != nil }) else { throw WorkoutLogError.unknownExercise }
        activeWorkout = ActiveWorkout(startDate: now, routineName: routineName,
                                      exerciseIDs: Self.uniqued(exerciseIDs), sets: [])
        saveActiveWorkout()
    }

    func startWorkout(from routine: Routine, now: Date = .now) throws {
        try startWorkout(exerciseIDs: routine.exerciseIDs, routineName: routine.name, now: now)
    }

    func addExercise(_ exerciseID: String) throws {
        guard var workout = activeWorkout else { throw WorkoutLogError.noActiveWorkout }
        guard exercisesByID[exerciseID] != nil else { throw WorkoutLogError.unknownExercise }
        guard !workout.exerciseIDs.contains(exerciseID) else { return }
        workout.exerciseIDs.append(exerciseID)
        activeWorkout = workout
        saveActiveWorkout()
    }

    func removeExercise(_ exerciseID: String) {
        guard var workout = activeWorkout else { return }
        workout.exerciseIDs.removeAll { $0 == exerciseID }
        workout.sets.removeAll { $0.exerciseID == exerciseID }
        activeWorkout = workout
        saveActiveWorkout()
    }

    @discardableResult
    func addSet(exerciseID: String, weight: Double, reps: Int, now: Date = .now) throws -> WorkoutSet {
        guard var workout = activeWorkout else { throw WorkoutLogError.noActiveWorkout }
        guard exercisesByID[exerciseID] != nil else { throw WorkoutLogError.unknownExercise }
        guard reps > 0 else { throw WorkoutLogError.invalidReps }
        guard weight >= 0, weight.isFinite else { throw WorkoutLogError.invalidWeight }
        let set = WorkoutSet(exerciseID: exerciseID, weight: weight, reps: reps, date: now)
        if !workout.exerciseIDs.contains(exerciseID) { workout.exerciseIDs.append(exerciseID) }
        workout.sets.append(set)
        activeWorkout = workout
        saveActiveWorkout()
        return set
    }

    func removeSet(id: UUID) {
        activeWorkout?.sets.removeAll { $0.id == id }
        saveActiveWorkout()
    }

    /// Saves the active workout as a session. A workout with no sets is discarded and returns nil.
    @discardableResult
    func finishWorkout() throws -> WorkoutSession? {
        guard let workout = activeWorkout else { throw WorkoutLogError.noActiveWorkout }
        activeWorkout = nil
        guard !workout.sets.isEmpty else {
            persist { try $0.completeActiveWorkout(with: nil) }
            return nil
        }
        let session = WorkoutSession(date: workout.startDate, sets: workout.sets)
        sessions.append(session)
        sessions.sort { $0.date > $1.date }
        persist { try $0.completeActiveWorkout(with: session) }
        return session
    }

    func cancelWorkout() {
        activeWorkout = nil
        saveActiveWorkout()
    }

    func deleteSession(id: UUID) {
        sessions.removeAll { $0.id == id }
        persist { try $0.deleteSession(id: id) }
    }

    // MARK: - Routines

    @discardableResult
    func addRoutine(name: String, exerciseIDs: [String]) throws -> Routine {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw WorkoutLogError.emptyRoutineName }
        guard !exerciseIDs.isEmpty else { throw WorkoutLogError.emptyRoutine }
        guard exerciseIDs.allSatisfy({ exercisesByID[$0] != nil }) else { throw WorkoutLogError.unknownExercise }
        let routine = Routine(name: trimmed, exerciseIDs: Self.uniqued(exerciseIDs))
        routines.append(routine)
        persist { try $0.saveRoutine(routine) }
        return routine
    }

    func deleteRoutine(id: UUID) {
        routines.removeAll { $0.id == id }
        persist { try $0.deleteRoutine(id: id) }
    }

    // MARK: - Persistence

    private func saveActiveWorkout() {
        let workout = activeWorkout
        persist { try $0.saveActiveWorkout(workout) }
    }

    private func persist(_ operation: (any WorkoutRepository) throws -> Void) {
        guard let repository else { return }
        do {
            try operation(repository)
            persistenceError = nil
        } catch {
            persistenceError = error
        }
    }

    // MARK: - Helpers

    /// Groups sets by exercise, preserving first-appearance order.
    nonisolated static func groupedByExercise(_ sets: [WorkoutSet]) -> [(exerciseID: String, sets: [WorkoutSet])] {
        var order: [String] = []
        var groups: [String: [WorkoutSet]] = [:]
        for set in sets {
            if groups[set.exerciseID] == nil { order.append(set.exerciseID) }
            groups[set.exerciseID, default: []].append(set)
        }
        return order.map { (exerciseID: $0, sets: groups[$0] ?? []) }
    }

    private static func uniqued(_ ids: [String]) -> [String] {
        var seen = Set<String>()
        return ids.filter { seen.insert($0).inserted }
    }
}
