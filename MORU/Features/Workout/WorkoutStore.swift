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

/// In-progress workout that has not been saved as a `WorkoutSession` yet.
struct ActiveWorkout: Hashable, Sendable {
    let startDate: Date
    var routineName: String?
    /// Exercises in display order (may include exercises with no sets yet).
    var exerciseIDs: [String]
    var sets: [WorkoutSet]

    func sets(for exerciseID: String) -> [WorkoutSet] {
        sets.filter { $0.exerciseID == exerciseID }
    }
}

/// Single in-memory store for workout logging, history and routines. No persistence yet.
@MainActor
@Observable
final class WorkoutStore {
    /// Past sessions, newest first.
    private(set) var sessions: [WorkoutSession]
    private(set) var activeWorkout: ActiveWorkout?
    private(set) var routines: [Routine]
    let exercises: [Exercise]
    private let exercisesByID: [String: Exercise]

    init(sessions: [WorkoutSession] = MockWorkoutData.sessions(),
         routines: [Routine] = MockRoutines.all,
         exercises: [Exercise] = MockExercises.all) {
        self.sessions = sessions.sorted { $0.date > $1.date }
        self.routines = routines
        self.exercises = exercises
        self.exercisesByID = Dictionary(exercises.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    func exercise(id: String) -> Exercise? { exercisesByID[id] }

    // MARK: - Logging

    func startWorkout(exerciseIDs: [String] = [], routineName: String? = nil, now: Date = .now) throws {
        guard activeWorkout == nil else { throw WorkoutLogError.workoutAlreadyActive }
        guard exerciseIDs.allSatisfy({ exercisesByID[$0] != nil }) else { throw WorkoutLogError.unknownExercise }
        activeWorkout = ActiveWorkout(startDate: now, routineName: routineName,
                                      exerciseIDs: Self.uniqued(exerciseIDs), sets: [])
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
    }

    func removeExercise(_ exerciseID: String) {
        guard var workout = activeWorkout else { return }
        workout.exerciseIDs.removeAll { $0 == exerciseID }
        workout.sets.removeAll { $0.exerciseID == exerciseID }
        activeWorkout = workout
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
        return set
    }

    func removeSet(id: UUID) {
        activeWorkout?.sets.removeAll { $0.id == id }
    }

    /// Saves the active workout as a session. A workout with no sets is discarded and returns nil.
    @discardableResult
    func finishWorkout() throws -> WorkoutSession? {
        guard let workout = activeWorkout else { throw WorkoutLogError.noActiveWorkout }
        activeWorkout = nil
        guard !workout.sets.isEmpty else { return nil }
        let session = WorkoutSession(date: workout.startDate, sets: workout.sets)
        sessions.append(session)
        sessions.sort { $0.date > $1.date }
        return session
    }

    func cancelWorkout() {
        activeWorkout = nil
    }

    func deleteSession(id: UUID) {
        sessions.removeAll { $0.id == id }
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
        return routine
    }

    func deleteRoutine(id: UUID) {
        routines.removeAll { $0.id == id }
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
