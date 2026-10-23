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
    /// Inserts or replaces one completed session (used when restoring a backup).
    func saveCompletedSession(_ session: WorkoutSession) throws

    /// Post-workout reviews (check-in + stickers). Deleting a session also deletes its review.
    func loadReviews() throws -> [SessionReview]
    /// Inserts or replaces the review for `review.sessionID`.
    func saveReview(_ review: SessionReview) throws

    /// Body-composition measurements, newest first.
    func loadBodyCompositions() throws -> [BodyComposition]
    func saveBodyComposition(_ composition: BodyComposition) throws
    func deleteBodyComposition(id: UUID) throws

    func saveRoutine(_ routine: Routine) throws
    func deleteRoutine(id: UUID) throws

    /// Inserts the given data only on first run. Returns true if it seeded.
    @discardableResult
    func seedIfNeeded(sessions: [WorkoutSession], routines: [Routine]) throws -> Bool
}
