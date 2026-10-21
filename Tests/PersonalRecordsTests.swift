import XCTest
@testable import PoketGym

final class PersonalRecordsTests: XCTestCase {
    private let day: TimeInterval = 24 * 3600
    private let t0 = Date(timeIntervalSince1970: 1_700_000_000)

    func testEpley() {
        XCTAssertEqual(OneRepMax.epley(weight: 100, reps: 1), 100)
        XCTAssertEqual(OneRepMax.epley(weight: 100, reps: 10)!, 133.333, accuracy: 0.001)
    }

    func testOneRepMaxRejectsUnreliableInput() {
        XCTAssertNil(OneRepMax.epley(weight: 100, reps: 13))
        XCTAssertNil(OneRepMax.epley(weight: 100, reps: 0))
        XCTAssertNil(OneRepMax.epley(weight: 0, reps: 5))
    }

    func testRecordsPickBestPerCategory() {
        let sets = [
            WorkoutSet(exerciseID: "bench_press", weight: 100, reps: 5, date: t0),
            WorkoutSet(exerciseID: "bench_press", weight: 110, reps: 1, date: t0),
            WorkoutSet(exerciseID: "bench_press", weight: 60, reps: 15, date: t0),
        ]
        let r = PersonalRecordAnalyzer().records(for: sets)["bench_press"]
        XCTAssertEqual(r?.bestE1RM?.value ?? 0, 116.667, accuracy: 0.001)
        XCTAssertEqual(r?.heaviestWeight?.value, 110)
        XCTAssertEqual(r?.bestSetVolume?.value, 900)
    }

    func testBodyweightExerciseUsesBodyweightForE1RM() {
        let set = WorkoutSet(exerciseID: "pull_up", weight: 0, reps: 10, date: t0)
        XCTAssertNil(PersonalRecordAnalyzer().records(for: [set])["pull_up"]?.bestE1RM)
        XCTAssertEqual(PersonalRecordAnalyzer(bodyweightKg: 75).e1RM(of: set)!, 100, accuracy: 0.001)
    }

    func testNewRecordsComparedOnlyWithEarlierSessions() {
        let old = WorkoutSession(date: t0, sets: [WorkoutSet(exerciseID: "squat", weight: 100, reps: 5, date: t0)])
        let today = WorkoutSession(date: t0 + day, sets: [
            WorkoutSet(exerciseID: "squat", weight: 105, reps: 3, date: t0 + day),
            WorkoutSet(exerciseID: "leg_curl", weight: 40, reps: 10, date: t0 + day),
        ])
        let future = WorkoutSession(date: t0 + 2 * day, sets: [WorkoutSet(exerciseID: "squat", weight: 200, reps: 5, date: t0 + 2 * day)])

        let records = PersonalRecordAnalyzer().newRecords(in: today, history: [old, today, future])
        let squat = records.filter { $0.exerciseID == "squat" }
        XCTAssertEqual(Set(squat.map(\.kind)), [.heaviestWeight])
        XCTAssertEqual(squat.first?.previous, 100)
        XCTAssertEqual(squat.first?.current, 105)
        XCTAssertEqual(Set(records.filter { $0.exerciseID == "leg_curl" }.map(\.kind)), Set(NewRecord.Kind.allCases))
        XCTAssertTrue(records.filter { $0.exerciseID == "leg_curl" }.allSatisfy { $0.previous == nil })
    }
}
