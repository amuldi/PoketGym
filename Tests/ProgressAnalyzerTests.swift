import XCTest
@testable import PoketGym

final class ProgressAnalyzerTests: XCTestCase {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        c.firstWeekday = 2 // Monday
        return c
    }
    private let monday = Date(timeIntervalSince1970: 1_767_571_200) // Mon 2026-01-05 00:00 UTC
    private let day: TimeInterval = 86_400

    func testEpley() {
        XCTAssertEqual(ProgressAnalyzer.estimatedOneRepMax(weight: 100, reps: 1), 100)
        XCTAssertEqual(ProgressAnalyzer.estimatedOneRepMax(weight: 90, reps: 10) ?? 0, 120, accuracy: 1e-9)
        XCTAssertEqual(ProgressAnalyzer.estimatedOneRepMax(weight: 100, reps: 5) ?? 0, 116.666667, accuracy: 1e-5)
        XCTAssertNil(ProgressAnalyzer.estimatedOneRepMax(weight: 0, reps: 10))
        XCTAssertNil(ProgressAnalyzer.estimatedOneRepMax(weight: 100, reps: 0))
    }

    func testPerSessionProgressSortedAndFiltered() {
        let d1 = monday, d2 = monday.addingTimeInterval(3 * day)
        let s2 = WorkoutSession(date: d2, sets: [
            WorkoutSet(exerciseID: "bench_press", weight: 100, reps: 5, date: d2), // 116.67
            WorkoutSet(exerciseID: "bench_press", weight: 90, reps: 10, date: d2), // 120
            WorkoutSet(exerciseID: "squat", weight: 140, reps: 5, date: d2),
        ])
        let s1 = WorkoutSession(date: d1, sets: [
            WorkoutSet(exerciseID: "bench_press", weight: 80, reps: 8, date: d1),
        ])
        let legs = WorkoutSession(date: d1.addingTimeInterval(day), sets: [
            WorkoutSet(exerciseID: "squat", weight: 100, reps: 5, date: d1.addingTimeInterval(day)),
        ])

        let p = ProgressAnalyzer.progress(for: "bench_press", sessions: [s2, legs, s1])
        XCTAssertEqual(p.map(\.sessionID), [s1.id, s2.id])
        XCTAssertEqual(p[0].bestEstimatedOneRepMax ?? 0, 80 * (1 + 8.0 / 30), accuracy: 1e-9)
        XCTAssertEqual(p[0].totalVolume, 640)
        XCTAssertEqual(p[1].bestEstimatedOneRepMax ?? 0, 120, accuracy: 1e-9)
        XCTAssertEqual(p[1].totalVolume, 1400)
        XCTAssertEqual(p[1].setCount, 2)
    }

    func testBodyweightOnlySessionHasNoOneRepMax() {
        let s = WorkoutSession(date: monday, sets: [WorkoutSet(exerciseID: "pull_up", weight: 0, reps: 10, date: monday)])
        let p = ProgressAnalyzer.progress(for: "pull_up", sessions: [s])
        XCTAssertEqual(p.count, 1)
        XCTAssertNil(p[0].bestEstimatedOneRepMax)
    }

    func testWeeklyVolumeFillsEmptyWeeks() {
        let mon = monday
        let sun = monday.addingTimeInterval(6 * day + 23 * 3_600)
        let wed2 = monday.addingTimeInterval(16 * day)
        let sessions = [
            WorkoutSession(date: wed2, sets: [WorkoutSet(exerciseID: "squat", weight: 30, reps: 10, date: wed2)]),
            WorkoutSession(date: mon, sets: [WorkoutSet(exerciseID: "bench_press", weight: 100, reps: 10, date: mon)]),
            WorkoutSession(date: sun, sets: [WorkoutSet(exerciseID: "bench_press", weight: 50, reps: 10, date: sun)]),
        ]
        let weeks = ProgressAnalyzer.weeklyVolume(sessions: sessions, calendar: calendar)
        XCTAssertEqual(weeks.map(\.weekStart),
                       [monday, monday.addingTimeInterval(7 * day), monday.addingTimeInterval(14 * day)])
        XCTAssertEqual(weeks.map(\.totalVolume), [1500, 0, 300])

        let benchOnly = ProgressAnalyzer.weeklyVolume(sessions: sessions, exerciseID: "bench_press", calendar: calendar)
        XCTAssertEqual(benchOnly.map(\.totalVolume), [1500])
        XCTAssertTrue(ProgressAnalyzer.weeklyVolume(sessions: [], calendar: calendar).isEmpty)
    }
}
