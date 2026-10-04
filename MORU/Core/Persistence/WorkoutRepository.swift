import Foundation

/// Storage boundary for workout data. Speaks only domain types.
@MainActor
protocol WorkoutRepository {
    /// Completed sessions, newest first.
    func loadCompletedSessions() throws -> [WorkoutSession]
    func loadActiveWorkout() throws -> ActiveWorkout?
    func loadRoutines() throws -> [Routine]

    /// Replaces the stored in-progress workout (nil clears it).
    func saveActiveWorkout(_ workout: ActiveWorkout?) throws
    /// Atomically clears the in-progress workout and stores `session` (nil = just discard).
    func completeActiveWorkout(with session: WorkoutSession?) throws
    func deleteSession(id: UUID) throws

    func saveRoutine(_ routine: Routine) throws
    func deleteRoutine(id: UUID) throws

    /// Inserts the given data only on first run. Returns true if it seeded.
    @discardableResult
    func seedIfNeeded(sessions: [WorkoutSession], routines: [Routine]) throws -> Bool
}
