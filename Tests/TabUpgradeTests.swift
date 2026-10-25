import XCTest
@testable import PoketGym

/// The Insights and My Page pass: recovery details, the sticker board, the profile grid.
@MainActor
final class TabUpgradeTests: XCTestCase {
    func testHoursUntilRecovered() {
        let estimator = RecoveryEstimator()
        XCTAssertEqual(estimator.hoursUntilRecovered(from: 0.9), 0)
        XCTAssertEqual(estimator.hoursUntilRecovered(from: 0.8), 0)
        // 37% residual decays to the 20% line in 24 * ln(0.37 / 0.2) hours.
        XCTAssertEqual(estimator.hoursUntilRecovered(from: 0.63), 24 * log(0.37 / 0.2), accuracy: 0.001)
        XCTAssertGreaterThan(estimator.hoursUntilRecovered(from: 0.2), estimator.hoursUntilRecovered(from: 0.5))
    }

    func testRecoverySheetCountsSetsOnMainMuscles() throws {
        let now = Date.now
        let bench = WorkoutSet(exerciseID: "bench_press", weight: 70, reps: 6, date: now.addingTimeInterval(-3_600))
        let warmup = WorkoutSet(exerciseID: "bench_press", weight: 40, reps: 10, date: now.addingTimeInterval(-3_700), isWarmup: true)
        let squat = WorkoutSet(exerciseID: "squat", weight: 100, reps: 5, date: now.addingTimeInterval(-3_600))
        let old = WorkoutSet(exerciseID: "bench_press", weight: 60, reps: 8, date: now.addingTimeInterval(-10 * 86_400))
        let sessions = [
            WorkoutSession(date: now.addingTimeInterval(-4_000), sets: [warmup, bench, squat]),
            WorkoutSession(date: now.addingTimeInterval(-10 * 86_400), sets: [old]),
        ]
        let chest = try XCTUnwrap(ExerciseLibrary.byID["bench_press"]).mainMuscles(1)
        XCTAssertEqual(MuscleRecoverySheet.setCount(using: Set(chest), sessions: sessions, now: now), 1)
        let used = MuscleRecoverySheet.recentExercises(using: Set(chest), sessions: sessions, now: now)
        XCTAssertEqual(used.map(\.exerciseID), ["bench_press"])
        XCTAssertEqual(used.first?.top.weight, 70)
    }

    func testStickerBoardShapes() {
        for sticker in StickerCatalog.all.prefix(200) {
            let ratio = StickerMasonry.heightRatio(sticker)
            XCTAssertTrue((0.6...1.6).contains(ratio), "\(sticker.id) \(ratio)")
        }
        // Same sticker, same card every time, so the board does not reshuffle on redraw.
        if let first = StickerCatalog.all.first {
            XCTAssertEqual(StickerMasonry.heightRatio(first), StickerMasonry.heightRatio(first))
        }
    }

    func testEveryCollectionHasAKind() {
        for collection in StickerCollections.all {
            XCTAssertNotNil(StickerBookView.kind(of: collection), collection.id)
        }
    }

    func testShortDate() {
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 5))!
        XCTAssertEqual(MyPageView.shortDate(date), "10.5")
    }
}
