import XCTest
@testable import PoketGym

final class HomeSummaryTests: XCTestCase {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        c.firstWeekday = 2 // Monday
        return c
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!
    }

    // Wednesday 2026-09-30 12:00 → window is 2026-09-23 12:00 ... 2026-09-30 12:00.
    private var now: Date { date(2026, 9, 30) }

    private func session(_ date: Date, _ entries: [(String, Double, Int)]) -> WorkoutSession {
        WorkoutSession(date: date, sets: entries.map {
            WorkoutSet(exerciseID: $0.0, weight: $0.1, reps: $0.2, date: date)
        })
    }

    func testWeeklyTotalsOnlyIncludeLast7Days() {
        let sessions = [
            session(date(2026, 9, 23, hour: 13), [("bench_press", 100, 10), ("bench_press", 100, 10)]), // in
            session(date(2026, 9, 30), [("squat", 50, 10)]),                                           // now, in
            session(date(2026, 9, 23, hour: 11), [("squat", 200, 10)]),                                // >7 days, out
        ]
        let summary = HomeSummary(sessions: sessions, now: now, calendar: calendar)
        XCTAssertEqual(summary.weekSessionCount, 2)
        XCTAssertEqual(summary.weekSetCount, 3)
        XCTAssertEqual(summary.weekVolume, 2500, accuracy: 0.001)
    }

    func testRecentSessionsSortedDescendingAndLimited() {
        let dates = (1...7).map { date(2026, 9, $0) }
        let sessions = dates.map { session($0, [("squat", 50, 5)]) }
        let summary = HomeSummary(sessions: sessions, now: now, calendar: calendar, recentLimit: 5)
        XCTAssertEqual(summary.recentSessions.map(\.date), Array(dates.reversed().prefix(5)))
    }

    func testTopMusclesUseWeeklyEstimatedLoad() {
        let sessions = [
            session(date(2026, 9, 29), [("bench_press", 100, 10)]),   // chest 1000, triceps 500, shoulder 400
            session(date(2026, 9, 20), [("squat", 500, 10)]),         // outside week
        ]
        let summary = HomeSummary(sessions: sessions, now: now, calendar: calendar, topMuscleLimit: 2)
        XCTAssertEqual(summary.topMuscles.map(\.muscle), [.chest, .triceps])
        XCTAssertEqual(summary.topMuscles.first?.fraction ?? 0, 1, accuracy: 0.001)
        XCTAssertEqual(summary.topMuscles.last?.fraction ?? 0, 0.5, accuracy: 0.001)
    }

    func testEmptySessions() {
        let summary = HomeSummary(sessions: [], now: now, calendar: calendar)
        XCTAssertEqual(summary.weekSessionCount, 0)
        XCTAssertEqual(summary.weekSetCount, 0)
        XCTAssertEqual(summary.weekVolume, 0)
        XCTAssertTrue(summary.recentSessions.isEmpty)
        XCTAssertTrue(summary.topMuscles.isEmpty)
    }
}
