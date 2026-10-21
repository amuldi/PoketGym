import XCTest
@testable import PoketGym

final class MuscleBalanceTests: XCTestCase {
    private let date = Date(timeIntervalSince1970: 1_767_571_200)

    /// bench 100x10 + squat 100x10:
    /// chest 1000, triceps 500, shoulder 400, quad 1000, glute 800, ham 300, abs 200 (total 4200)
    private func benchAndSquatBalance() -> MuscleBalance {
        let sets = [WorkoutSet(exerciseID: "bench_press", weight: 100, reps: 10, date: date),
                    WorkoutSet(exerciseID: "squat", weight: 100, reps: 10, date: date)]
        return MuscleBalance(loads: MuscleLoadCalculator().load(for: sets))
    }

    func testSharesSumToOneAndMatchHandComputedValues() {
        let b = benchAndSquatBalance()
        XCTAssertEqual(b.totalLoad, 4200, accuracy: 0.001)
        XCTAssertEqual(b.shares[.chest] ?? 0, 1000.0 / 4200, accuracy: 1e-9)
        XCTAssertEqual(b.shares[.abs] ?? 0, 200.0 / 4200, accuracy: 1e-9)
        XCTAssertEqual(b.shares.values.reduce(0, +), 1, accuracy: 1e-9)
        XCTAssertNil(b.shares[.back])
    }

    func testRankedIsDescendingWithStableTieBreak() {
        let ranked = benchAndSquatBalance().ranked.map(\.muscle)
        // chest and quadriceps tie at 1000 -> Muscle.allCases order (chest first)
        XCTAssertEqual(ranked, [.chest, .quadriceps, .glute, .triceps, .shoulder, .hamstring, .abs])
    }

    func testGroupComparisons() throws {
        let b = benchAndSquatBalance()

        let pushPull = try XCTUnwrap(b.comparison(.pushPull))
        XCTAssertEqual(pushPull.lhsLoad, 1900, accuracy: 0.001) // 1000 + 400 + 500
        XCTAssertEqual(pushPull.rhsLoad, 0)
        XCTAssertNil(pushPull.ratio)
        XCTAssertEqual(pushPull.lhsShare ?? -1, 1, accuracy: 1e-9)

        let upperLower = try XCTUnwrap(b.comparison(.upperLower))
        XCTAssertEqual(upperLower.lhsLoad, 1900, accuracy: 0.001)
        XCTAssertEqual(upperLower.rhsLoad, 2100, accuracy: 0.001) // 1000 + 800 + 300 (abs excluded)
        XCTAssertEqual(upperLower.ratio ?? 0, 1900.0 / 2100, accuracy: 1e-9)

        let quadHam = try XCTUnwrap(b.comparison(.quadricepsHamstring))
        XCTAssertEqual(quadHam.ratio ?? 0, 1000.0 / 300, accuracy: 1e-9)
        XCTAssertEqual(quadHam.lhsShare ?? 0, 1000.0 / 1300, accuracy: 1e-9)
    }

    func testEmptyLoads() {
        let b = MuscleBalance(loads: [:])
        XCTAssertEqual(b.totalLoad, 0)
        XCTAssertTrue(b.shares.isEmpty)
        XCTAssertTrue(b.ranked.isEmpty)
        XCTAssertEqual(b.comparisons.count, MuscleGroupComparison.Kind.allCases.count)
        XCTAssertTrue(b.comparisons.allSatisfy { $0.ratio == nil && $0.lhsShare == nil })
    }
}
