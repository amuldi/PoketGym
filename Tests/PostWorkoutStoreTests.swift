import XCTest
@testable import PoketGym

@MainActor
final class PostWorkoutStoreTests: XCTestCase {
    private func finish(_ store: WorkoutStore, weight: Double, reps: Int = 10) throws -> WorkoutSession {
        try store.startWorkout()
        try store.addSet(exerciseID: "squat", weight: weight, reps: reps)
        return try XCTUnwrap(try store.finishWorkout())
    }

    func testFinishingAwardsStickerFromReachedTierAndRecordsIt() throws {
        let store = WorkoutStore(sessions: [])
        let session = try finish(store, weight: 52, reps: 10) // 520 kg
        let completion = try XCTUnwrap(store.pendingCompletion)
        XCTAssertEqual(completion.session.id, session.id)
        XCTAssertEqual(completion.award?.band, .session)
        XCTAssertLessThanOrEqual(completion.award?.tierKg ?? .infinity, 500)
        XCTAssertEqual(completion.liftAward?.band, .lift)
        XCTAssertLessThanOrEqual(completion.liftAward?.tierKg ?? .infinity, 50)
        XCTAssertEqual(completion.award?.isNew, true)
        XCTAssertEqual(store.ownedStickerIDs, Set([completion.award!.sticker.id, completion.liftAward!.sticker.id]))
        XCTAssertFalse(completion.newRecords.isEmpty)

        store.dismissCompletion()
        XCTAssertNil(store.pendingCompletion)
    }

    func testWeeklyTotalAwardsTenTonneSticker() throws {
        let store = WorkoutStore(sessions: [])
        _ = try finish(store, weight: 100, reps: 60) // 6,000 kg
        XCTAssertTrue(store.pendingCompletion?.weeklyAwards.isEmpty ?? false)
        XCTAssertEqual(store.pendingCompletion?.weekTotalKg, 6_000)
        _ = try finish(store, weight: 100, reps: 50) // +5,000 kg -> 11,000 kg this week
        let completion = try XCTUnwrap(store.pendingCompletion)
        XCTAssertEqual(completion.award?.band, .session)
        XCTAssertEqual(completion.weeklyAwards.map(\.band), [.weekly])
        XCTAssertEqual(completion.weeklyAwards.first?.tierKg, 10_000)
        XCTAssertEqual(completion.weekTotalKg, 11_000)
        XCTAssertTrue(store.ownedStickerIDs.contains(completion.weeklyAwards[0].sticker.id))
    }

    func testBigSingleSessionGetsSessionCapPlusWeeklySticker() throws {
        let store = WorkoutStore(sessions: [])
        _ = try finish(store, weight: 200, reps: 60) // 12,000 kg in one go
        let completion = try XCTUnwrap(store.pendingCompletion)
        XCTAssertLessThanOrEqual(completion.award?.tierKg ?? .infinity, 7_500)
        XCTAssertEqual(completion.weeklyAwards.map(\.tierKg), [10_000])
    }

    func testSurveyIsStoredAndUsedInReport() throws {
        let store = WorkoutStore(sessions: [])
        let session = try finish(store, weight: 100)
        let survey = ConditionSurvey(effort: 4, fatigue: 2, condition: 4, sleep: 2)
        store.submitSurvey(survey, for: session.id)
        XCTAssertEqual(store.reviews[session.id]?.survey, survey)
        XCTAssertEqual(store.report(for: session.id)?.survey, survey)
        store.submitSurvey(nil, for: session.id)
        XCTAssertNil(store.reviews[session.id]?.survey)
        XCTAssertFalse(store.reviews[session.id]?.stickerIDs.isEmpty ?? true)
    }

    func testLifetimeMilestoneAwardsExtraSticker() throws {
        let old = WorkoutSession(date: .now.addingTimeInterval(-86_400),
                                 sets: [WorkoutSet(exerciseID: "leg_press", weight: 1000, reps: 99, date: .now.addingTimeInterval(-86_400))])
        let store = WorkoutStore(sessions: [old]) // 99,000 kg lifetime
        _ = try finish(store, weight: 100, reps: 20) // +2,000 kg crosses 100 t
        XCTAssertEqual(store.pendingCompletion?.milestoneAwards.map(\.tierKg), [100_000])
        XCTAssertEqual(store.pendingCompletion?.milestoneAwards.first?.band, .lifetime)
    }

    func testDeletingSessionDropsItsReview() throws {
        let store = WorkoutStore(sessions: [])
        let session = try finish(store, weight: 100)
        store.deleteSession(id: session.id)
        XCTAssertNil(store.reviews[session.id])
        XCTAssertTrue(store.ownedStickerIDs.isEmpty)
    }

    func testReviewsPersistAcrossLaunches() throws {
        let repo = SwiftDataWorkoutRepository(container: try SwiftDataWorkoutRepository.makeContainer(inMemory: true))
        let a = WorkoutStore(repository: repo, seedSessions: [], seedRoutines: [])
        let session = try finish(a, weight: 100)
        let survey = ConditionSurvey(effort: 3, fatigue: 3, condition: 5, sleep: 4)
        a.submitSurvey(survey, for: session.id)

        let b = WorkoutStore(repository: repo, seedSessions: [], seedRoutines: [])
        XCTAssertEqual(b.reviews[session.id]?.survey, survey)
        XCTAssertEqual(b.ownedStickerIDs, a.ownedStickerIDs)
        XCTAssertNil(b.pendingCompletion)

        b.deleteSession(id: session.id)
        let c = WorkoutStore(repository: repo, seedSessions: [], seedRoutines: [])
        XCTAssertTrue(c.reviews.isEmpty)
        XCTAssertNil(c.persistenceError)
    }
}
