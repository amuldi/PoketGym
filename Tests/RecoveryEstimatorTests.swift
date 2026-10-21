import XCTest
@testable import PoketGym

final class RecoveryEstimatorTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_767_571_200)
    private let hour: TimeInterval = 3_600

    private func session(hoursAgo: Double, _ id: String, weight: Double, reps: Int = 10) -> WorkoutSession {
        let date = now.addingTimeInterval(-hoursAgo * hour)
        return WorkoutSession(date: date, sets: [WorkoutSet(exerciseID: id, weight: weight, reps: reps, date: date)])
    }

    private func recovery(_ muscle: Muscle, _ sessions: [WorkoutSession]) throws -> MuscleRecovery {
        try XCTUnwrap(RecoveryEstimator().estimate(sessions: sessions, now: now).first { $0.muscle == muscle })
    }

    func testReturnsEveryMuscleInOrder() {
        let result = RecoveryEstimator().estimate(sessions: [], now: now)
        XCTAssertEqual(result.map(\.muscle), Muscle.allCases)
        XCTAssertTrue(result.allSatisfy { $0.status == .noRecentStimulus && $0.readiness == 1 && $0.lastStimulus == nil })
    }

    func testSingleSessionDecay() throws {
        // readiness = 1 - exp(-h / 24)
        let justNow = try recovery(.chest, [session(hoursAgo: 0, "bench_press", weight: 100)])
        XCTAssertEqual(justNow.readiness, 0, accuracy: 1e-9)
        XCTAssertEqual(justNow.status, .fatigued)

        let oneDay = try recovery(.chest, [session(hoursAgo: 24, "bench_press", weight: 100)])
        XCTAssertEqual(oneDay.readiness, 0.632121, accuracy: 1e-5)
        XCTAssertEqual(oneDay.status, .recovering)
        XCTAssertEqual(oneDay.lastStimulus, now.addingTimeInterval(-24 * hour))

        let twoDays = try recovery(.chest, [session(hoursAgo: 48, "bench_press", weight: 100)])
        XCTAssertEqual(twoDays.readiness, 0.864665, accuracy: 1e-5)
        XCTAssertEqual(twoDays.status, .recovered)
    }

    func testResidualAccumulatesAcrossSessionsRelativeToHeaviestSession() throws {
        // ref = 1000 (bench 100x10); residual = 1000 e^-2 + 500 e^-1 = 319.275
        let r = try recovery(.chest, [session(hoursAgo: 48, "bench_press", weight: 100),
                                      session(hoursAgo: 24, "bench_press", weight: 50)])
        XCTAssertEqual(r.readiness, 0.680725, accuracy: 1e-5)
        XCTAssertEqual(r.lastStimulus, now.addingTimeInterval(-24 * hour))
    }

    func testUntrainedMuscleAndOutOfWindowSetsIgnored() throws {
        let sessions = [session(hoursAgo: 0, "bench_press", weight: 100),
                        session(hoursAgo: 29 * 24, "squat", weight: 100),   // older than 28-day lookback
                        session(hoursAgo: -24, "biceps_curl", weight: 20)]   // future
        XCTAssertEqual(try recovery(.back, sessions).status, .noRecentStimulus)
        XCTAssertEqual(try recovery(.quadriceps, sessions).status, .noRecentStimulus)
        XCTAssertEqual(try recovery(.biceps, sessions).status, .noRecentStimulus)
    }

    func testStatusThresholds() {
        let e = RecoveryEstimator()
        XCTAssertEqual(e.status(for: 0.49), .fatigued)
        XCTAssertEqual(e.status(for: 0.5), .recovering)
        XCTAssertEqual(e.status(for: 0.8), .recovered)
        XCTAssertTrue(RecoveryStatus.allCases.allSatisfy { !$0.displayName.isEmpty })
    }
}
