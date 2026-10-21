import XCTest
@testable import PoketGym

final class InsightsRankedMuscleLoadTests: XCTestCase {
    func testSortedDescendingWithRelativeFraction() {
        let ranked = RankedMuscleLoad.ranked([.triceps: 500, .chest: 1000, .shoulder: 400])
        XCTAssertEqual(ranked.map(\.muscle), [.chest, .triceps, .shoulder])
        XCTAssertEqual(ranked.map(\.fraction), [1.0, 0.5, 0.4])
    }

    func testTiesUseMuscleOrderAndNonPositiveDropped() {
        let ranked = RankedMuscleLoad.ranked([.calf: 100, .chest: 100, .back: 0, .abs: -5])
        XCTAssertEqual(ranked.map(\.muscle), [.chest, .calf])
    }

    func testEmpty() {
        XCTAssertTrue(RankedMuscleLoad.ranked([:]).isEmpty)
    }
}
