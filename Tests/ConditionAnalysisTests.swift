import XCTest
@testable import PoketGym

final class ConditionAnalysisTests: XCTestCase {
    private let day: TimeInterval = 24 * 3600
    private let t0 = Date(timeIntervalSince1970: 1_700_000_000)

    private func session(_ daysFromStart: Int, bench: Double, reps: Int = 1, sets: Int = 1) -> WorkoutSession {
        let date = t0 + Double(daysFromStart) * day
        return WorkoutSession(date: date, sets: (0..<sets).map { _ in
            WorkoutSet(exerciseID: "bench_press", weight: bench, reps: reps, date: date)
        })
    }

    private func survey(condition: Int, fatigue: Int = 3, sleep: Int = 3, effort: Int = 3) -> ConditionSurvey {
        ConditionSurvey(effort: effort, fatigue: fatigue, condition: condition, sleep: sleep)
    }

    func testSurveyReadinessAndClamping() {
        XCTAssertEqual(ConditionSurvey(effort: 3, fatigue: 1, condition: 5, sleep: 5).readiness, 100)
        XCTAssertEqual(ConditionSurvey(effort: 3, fatigue: 5, condition: 1, sleep: 1).readiness, 0)
        XCTAssertEqual(ConditionSurvey(effort: 9, fatigue: 0, condition: 3, sleep: 3).effort, 5)
        XCTAssertNil(ConditionSurvey(answers: [1, 2, 3]))
        XCTAssertEqual(ConditionSurvey(answers: [4, 2, 4, 5])?.sleep, 5)
    }

    func testPerformanceAgainstRecentBaseline() {
        let history = [session(0, bench: 100), session(2, bench: 100), session(4, bench: 100)]
        let today = session(6, bench: 110)
        let perf = ConditionAnalyzer().performance(of: today, history: history + [today])
        XCTAssertEqual(perf.strengthChange ?? 0, 0.10, accuracy: 0.0001)
        XCTAssertEqual(perf.volumeChange ?? 0, 0.10, accuracy: 0.0001)
    }

    func testFirstSessionHasNoBaseline() {
        let only = session(0, bench: 100)
        let perf = ConditionAnalyzer().performance(of: only, history: [only])
        XCTAssertNil(perf.strengthChange)
        XCTAssertNil(perf.volumeChange)
    }

    func testReportInsightsForLowAndHighReadiness() {
        let history = [session(0, bench: 100), session(2, bench: 100)]
        let weak = session(4, bench: 90)
        let tired = survey(condition: 1, fatigue: 5, sleep: 3)
        let low = ConditionAnalyzer().report(for: weak, survey: tired, sessions: history + [weak], reviews: [])
        XCTAssertEqual(low.insights.first?.tone, .caution)

        let strong = session(4, bench: 105)
        let fresh = survey(condition: 5, fatigue: 1, sleep: 5)
        let high = ConditionAnalyzer().report(for: strong, survey: fresh, sessions: history + [strong], reviews: [])
        XCTAssertEqual(high.insights.first?.tone, .positive)
        XCTAssertTrue(high.insights.first?.text.contains("5.0%") ?? false)

        XCTAssertTrue(ConditionAnalyzer().report(for: strong, survey: nil, sessions: history + [strong], reviews: []).insights.isEmpty)
    }

    func testImplausibleJumpAsksToCheckInput() {
        let history = [session(0, bench: 100), session(2, bench: 100)]
        let typo = session(4, bench: 1000)
        let report = ConditionAnalyzer().report(for: typo, survey: survey(condition: 5, fatigue: 1, sleep: 5),
                                                sessions: history + [typo], reviews: [])
        XCTAssertEqual(report.insights.map(\.tone), [.info])
        XCTAssertTrue(report.insights[0].text.contains("확인"))
    }

    func testThreeHardSessionsInARowWarns() {
        let s = (0..<3).map { session($0 * 2, bench: 100) }
        let reviews = s.prefix(2).map { SessionReview(sessionID: $0.id, date: $0.date, survey: survey(condition: 3, effort: 5)) }
        let report = ConditionAnalyzer().report(for: s[2], survey: survey(condition: 3, effort: 4), sessions: s, reviews: reviews)
        XCTAssertTrue(report.insights.contains { $0.text.contains("3회 연속") })
    }

    func testTrendsGroupByConditionAndCompareExercises() {
        // Baseline 100 kg, then alternate good days (110) and bad days (90).
        var sessions = [session(0, bench: 100), session(1, bench: 100), session(2, bench: 100)]
        var reviews: [SessionReview] = []
        for i in 0..<6 {
            let good = i.isMultiple(of: 2)
            let s = session(3 + i * 7, bench: good ? 110 : 90)
            sessions.append(s)
            reviews.append(SessionReview(sessionID: s.id, date: s.date,
                                         survey: good ? survey(condition: 5, fatigue: 1, sleep: 5) : survey(condition: 1, fatigue: 5, sleep: 1)))
        }
        let trends = ConditionAnalyzer().trends(sessions: sessions, reviews: reviews)
        XCTAssertEqual(trends.sampleCount, 6)
        let good = try? XCTUnwrap(trends.bucket(.condition, .high)?.meanStrengthChange)
        let bad = try? XCTUnwrap(trends.bucket(.condition, .low)?.meanStrengthChange)
        XCTAssertGreaterThan(good ?? 0, 0)
        XCTAssertLessThan(bad ?? 0, 0)
        XCTAssertGreaterThan(trends.readinessCorrelation ?? 0, 0.5)
        XCTAssertEqual(trends.exercises.first?.goodTopWeight, 110)
        XCTAssertEqual(trends.exercises.first?.badTopWeight, 90)
    }

    func testTrendsIgnoreSkippedSurveysAndMissingSessions() {
        let s = session(0, bench: 100)
        let trends = ConditionAnalyzer().trends(sessions: [s], reviews: [
            SessionReview(sessionID: s.id, date: s.date, survey: nil),
            SessionReview(sessionID: UUID(), date: s.date, survey: survey(condition: 5)),
        ])
        XCTAssertEqual(trends.sampleCount, 0)
        XCTAssertNil(trends.readinessCorrelation)
    }
}
