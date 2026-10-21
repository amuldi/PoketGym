import UIKit
import XCTest
@testable import PoketGym

final class MuscleIntensityTests: XCTestCase {
    func testLevelsAreRelativeToTopMuscle() {
        let levels = MuscleIntensity.levels(loads: [.quadriceps: 1000, .glute: 800, .hamstring: 300, .abs: 200, .chest: 0])
        XCTAssertEqual(levels[.quadriceps], .high)
        XCTAssertEqual(levels[.glute], .high)
        XCTAssertEqual(levels[.hamstring], .low)
        XCTAssertEqual(levels[.abs], .low)
        XCTAssertNil(levels[.chest])
        XCTAssertEqual(MuscleIntensity.levels(loads: [.back: 100, .biceps: 50])[.biceps], .moderate)
        XCTAssertTrue(MuscleIntensity.levels(loads: [:]).isEmpty)
    }

    func testTodayWindowStartsAtMidnight() {
        let cal = Calendar(identifier: .gregorian)
        let now = cal.date(from: DateComponents(year: 2026, month: 10, day: 12, hour: 15))!
        XCTAssertEqual(MuscleWindow.today.interval(now: now, calendar: cal).start, cal.date(from: DateComponents(year: 2026, month: 10, day: 12)))
        XCTAssertEqual(MuscleWindow.week.interval(now: now, calendar: cal).duration, 7 * 86_400, accuracy: 3_600)
    }

    func testBundledArtworkExists() {
        for level in StrengthLevel.allCases {
            XCTAssertNotNil(UIImage(named: level.plateImageName), level.plateImageName)
        }
        for name in ["front", "back"] {
            XCTAssertNotNil(UIImage(named: "Body/body_\(name)"))
        }
        for m in MuscleFigure.frontMuscles { XCTAssertNotNil(UIImage(named: "Body/mask_front_\(m.rawValue)"), m.rawValue) }
        for m in MuscleFigure.backMuscles { XCTAssertNotNil(UIImage(named: "Body/mask_back_\(m.rawValue)"), m.rawValue) }
    }
}

@MainActor
final class StrengthStoreTests: XCTestCase {
    private let body = BodyComposition(date: .now, sex: .male, heightCm: 175, weightKg: 75, bodyFatPercent: 18, source: .manual)

    private func session(_ sets: [(String, Double, Int)]) -> WorkoutSession {
        WorkoutSession(date: .now, sets: sets.map { WorkoutSet(exerciseID: $0.0, weight: $0.1, reps: $0.2, date: .now) })
    }

    func testNeedsBodyCompositionForStrengthLevels() throws {
        let store = WorkoutStore(sessions: [session([("squat", 100, 5)])])
        XCTAssertTrue(store.strengthAssessments.isEmpty)
        XCTAssertNil(store.overallStrengthLevel)
        try store.addBodyComposition(body)
        XCTAssertEqual(store.strengthAssessments.map(\.exerciseID), ["squat"])
    }

    func testLevelsPerLiftAndOverallMedian() throws {
        // e1RM: squat 120 (1.6x, intermediate), bench 95 (1.27x, intermediate), shoulder press 50 (0.67x, novice)
        let store = WorkoutStore(sessions: [session([("squat", 120, 1), ("bench_press", 95, 1), ("shoulder_press", 50, 1)])])
        try store.addBodyComposition(body)
        let levels = Dictionary(uniqueKeysWithValues: store.strengthAssessments.map { ($0.exerciseID, $0.level) })
        XCTAssertEqual(levels, ["squat": .intermediate, "bench_press": .intermediate, "shoulder_press": .novice])
        XCTAssertEqual(store.overallStrengthLevel, .intermediate)
        XCTAssertEqual(StrengthLevel.intermediate.plateImageName, "Plates/strength_level3")
    }

    func testTodayMuscleLoadsIgnoreOlderSessions() {
        let old = WorkoutSession(date: .now.addingTimeInterval(-3 * 86_400),
                                 sets: [WorkoutSet(exerciseID: "bench_press", weight: 100, reps: 10, date: .now.addingTimeInterval(-3 * 86_400))])
        let store = WorkoutStore(sessions: [old, session([("squat", 100, 10)])])
        let today = store.muscleLoads(.today)
        XCTAssertNil(today[.chest])
        XCTAssertEqual(today[.quadriceps], 1000)
        XCTAssertNotNil(store.muscleLoads(.week)[.chest])
    }
}
