import UIKit
import XCTest
@testable import PoketGym

final class PhysicalLevelTests: XCTestCase {
    private func male(weight: Double = 72.4, fat: Double = 17.7, height: Double = 175) -> BodyComposition {
        BodyComposition(date: .now, sex: .male, heightCm: height, weightKg: weight, bodyFatPercent: fat, source: .manual)
    }

    func testNoMeasurementStartsAtLevelOneWithoutMedal() {
        XCTAssertEqual(PhysicalScorer.level(latest: nil), 1)
        XCTAssertTrue(PhysicalScorer.earnedGrades(history: []).isEmpty)
    }

    func testTypicalMaleScore() throws {
        let a = try XCTUnwrap(PhysicalScorer.assess(male()))
        XCTAssertEqual(a.fatScore, 82, accuracy: 0.01)
        XCTAssertEqual(a.composition.ffmi, 19.45, accuracy: 0.01)
        XCTAssertEqual(a.score, 69)
        XCTAssertEqual(a.level, 69)
        XCTAssertEqual(a.grade, .gold)
    }

    func testLeanMuscularMaleScoresHigh() throws {
        let a = try XCTUnwrap(PhysicalScorer.assess(male(weight: 80, fat: 10)))
        XCTAssertEqual(a.score, 96)
        XCTAssertEqual(a.grade, .grandmaster)
    }

    func testFemaleUsesFemaleBands() throws {
        let c = BodyComposition(date: .now, sex: .female, heightCm: 163, weightKg: 58, bodyFatPercent: 24, source: .manual)
        let a = try XCTUnwrap(PhysicalScorer.assess(c))
        XCTAssertEqual(a.fatScore, 85, accuracy: 0.01)
        XCTAssertEqual(a.score, 77)
        XCTAssertEqual(a.grade, .platinum)
    }

    func testImplausibleMeasurementIsIgnored() {
        XCTAssertNil(PhysicalScorer.assess(male(fat: 80)))
        XCTAssertEqual(PhysicalScorer.level(latest: male(weight: 500)), 1)
    }

    func testMedalsKeepBestGradeEverMeasured() {
        let grades = PhysicalScorer.earnedGrades(history: [male(fat: 30), male()])
        XCTAssertEqual(grades, [.iron, .bronze, .silver, .gold])
    }

    func testGradeBands() {
        XCTAssertEqual(PhysicalGrade(score: 1), .iron)
        XCTAssertEqual(PhysicalGrade(score: 39), .iron)
        XCTAssertEqual(PhysicalGrade(score: 40), .bronze)
        XCTAssertEqual(PhysicalGrade(score: 99), .legend)
    }

    func testDraftResolvesFatPercentFromFatMass() {
        var d = BodyCompositionDraft(sex: .female, heightCm: 168, weightKg: 61.3, bodyFatMassKg: 18.2)
        XCTAssertEqual(d.resolvedBodyFatPercent, 29.7)
        XCTAssertNotNil(d.composition())
        d.heightCm = nil
        XCTAssertNil(d.composition())
    }

    // MARK: - Result sheet parsing

    private let koreanSheet = """
    체성분 결과지
    신장 175.2cm 연령 30 성별 남성
    체성분분석
    체중
    72.4
    골격근량 33.1
    체지방량 12.8
    비만분석
    BMI 23.6
    체지방률 17.7
    """

    func testParsesKoreanSheet() {
        let d = BodyCompositionSheetParser.parse(koreanSheet)
        XCTAssertEqual(d.heightCm, 175.2)
        XCTAssertEqual(d.weightKg, 72.4)
        XCTAssertEqual(d.skeletalMuscleKg, 33.1)
        XCTAssertEqual(d.bodyFatMassKg, 12.8)
        XCTAssertEqual(d.bodyFatPercent, 17.7)
        XCTAssertEqual(d.sex, .male)
        XCTAssertEqual(d.source, .scan)
    }

    func testParsesEnglishSheetAndDerivesFatPercent() {
        let d = BodyCompositionSheetParser.parse("Height 168.0 cm  Gender F\nWeight 61.3 kg\nSkeletal Muscle Mass 23.4\nBody Fat Mass 18.2")
        XCTAssertEqual(d.sex, .female)
        XCTAssertEqual(d.heightCm, 168)
        XCTAssertEqual(d.resolvedBodyFatPercent, 29.7)
    }

    func testOutOfRangeNumbersAreSkipped() {
        XCTAssertEqual(BodyCompositionSheetParser.parse("체중 표준범위 5 체중 70.1").weightKg, 70.1)
        XCTAssertTrue(BodyCompositionSheetParser.parse("영수증 합계 12,000원").isEmpty)
    }

    /// Real on-device OCR on a rendered sheet image.
    func testRecognizesRenderedSheetImage() throws {
        let lines = ["신장 175.2cm   성별 남성", "체중 72.4 kg", "골격근량 33.1 kg", "체지방량 12.8 kg", "체지방률 17.7 %"]
        let size = CGSize(width: 1200, height: 900)
        let image = UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            for (i, line) in lines.enumerated() {
                (line as NSString).draw(at: CGPoint(x: 80, y: 80 + i * 150),
                                        withAttributes: [.font: UIFont.systemFont(ofSize: 64, weight: .medium), .foregroundColor: UIColor.black])
            }
        }
        let draft = try SheetTextRecognizer.draft(fromImageData: try XCTUnwrap(image.pngData()))
        XCTAssertEqual(draft.weightKg, 72.4)
        XCTAssertEqual(draft.bodyFatPercent, 17.7)
        XCTAssertEqual(draft.heightCm, 175.2)
        XCTAssertEqual(draft.sex, .male)
    }
}

@MainActor
final class PhysicalStoreTests: XCTestCase {
    private let sample = BodyComposition(date: .now, sex: .male, heightCm: 175, weightKg: 72.4, bodyFatPercent: 17.7, source: .scan)

    func testStoreLevelFollowsLatestMeasurement() throws {
        let store = WorkoutStore(sessions: [])
        XCTAssertEqual(store.physicalLevel, 1)
        XCTAssertNil(store.physicalAssessment)
        try store.addBodyComposition(sample)
        XCTAssertEqual(store.physicalLevel, 69)
        XCTAssertEqual(store.earnedPhysicalGrades.last, .gold)
        XCTAssertThrowsError(try store.addBodyComposition(
            BodyComposition(date: .now, sex: .male, heightCm: 175, weightKg: 72, bodyFatPercent: 90, source: .manual)))
        store.deleteBodyComposition(id: sample.id)
        XCTAssertEqual(store.physicalLevel, 1)
    }

    func testMeasurementsPersist() throws {
        let repo = SwiftDataWorkoutRepository(container: try SwiftDataWorkoutRepository.makeContainer(inMemory: true))
        let a = WorkoutStore(repository: repo, seedSessions: [], seedRoutines: [])
        try a.addBodyComposition(sample)
        let b = WorkoutStore(repository: repo, seedSessions: [], seedRoutines: [])
        XCTAssertEqual(b.bodyCompositions, [sample])
        XCTAssertEqual(b.physicalLevel, 69)
        XCTAssertNil(b.persistenceError)
    }

    func testTitlesFromStore() throws {
        let store = WorkoutStore(sessions: [])
        try store.startWorkout()
        try store.addSet(exerciseID: "leg_press", weight: 200, reps: 60)
        try store.finishWorkout()
        XCTAssertEqual(store.bestWeekTotalKg, 12_000)
        XCTAssertTrue(store.earnedTitles.contains { $0.name == "10톤의 사나이" })
    }
}
