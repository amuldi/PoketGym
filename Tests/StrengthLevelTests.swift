import XCTest
@testable import PoketGym

final class StrengthLevelTests: XCTestCase {
    func testLevelAndNextTarget() {
        let a = StrengthStandards.assess(exerciseID: "bench_press", e1RM: 80, bodyweightKg: 80, sex: .male)
        XCTAssertEqual(a?.level, .novice)
        XCTAssertEqual(a?.bodyweightRatio, 1.0)
        XCTAssertEqual(a?.next?.level, .intermediate)
        XCTAssertEqual(a?.next?.e1RM, 100)
        XCTAssertEqual(a?.progressToNext ?? 0, 0.5, accuracy: 0.0001)
    }

    func testBelowBeginnerThresholdIsBeginner() {
        let a = StrengthStandards.assess(exerciseID: "squat", e1RM: 30, bodyweightKg: 80, sex: .male)
        XCTAssertEqual(a?.level, .beginner)
        XCTAssertEqual(a?.next?.level, .novice)
    }

    func testEliteHasNoNext() {
        let a = StrengthStandards.assess(exerciseID: "squat", e1RM: 250, bodyweightKg: 80, sex: .male)
        XCTAssertEqual(a?.level, .elite)
        XCTAssertNil(a?.next)
        XCTAssertEqual(a?.progressToNext, 1)
    }

    func testSexSpecificThresholds() {
        let m = StrengthStandards.assess(exerciseID: "bench_press", e1RM: 60, bodyweightKg: 60, sex: .male)
        let f = StrengthStandards.assess(exerciseID: "bench_press", e1RM: 60, bodyweightKg: 60, sex: .female)
        XCTAssertEqual(m?.level, .novice)
        XCTAssertEqual(f?.level, .advanced)
    }

    func testUnsupportedOrInvalidInput() {
        XCTAssertNil(StrengthStandards.assess(exerciseID: "calf_raise", e1RM: 50, bodyweightKg: 80, sex: .male))
        XCTAssertNil(StrengthStandards.assess(exerciseID: "squat", e1RM: 100, bodyweightKg: 0, sex: .male))
    }

    func testThresholdsAscend() {
        for id in StrengthStandards.supportedExerciseIDs {
            for sex in BiologicalSex.allCases {
                let t = StrengthStandards.thresholds(exerciseID: id, sex: sex)!
                XCTAssertEqual(t.count, StrengthLevel.allCases.count)
                XCTAssertEqual(t, t.sorted())
            }
        }
    }
}
