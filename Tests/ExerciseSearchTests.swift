import XCTest
@testable import PoketGym

final class ExerciseSearchTests: XCTestCase {
    private func names(_ query: String) -> [String] {
        ExerciseSearch.filter(ExerciseLibrary.bundled, query: query).map(\.name)
    }

    func testChestWordFindsChestExercises() {
        let found = ExerciseSearch.filter(ExerciseLibrary.bundled, query: "가슴")
        XCTAssertGreaterThan(found.count, 100)
        XCTAssertTrue(found.contains { $0.id == "bench_press" })
    }

    func testEnglishNameAndKoreanNameBothWork() {
        XCTAssertTrue(names("bench").contains("barbell bench press"))
        XCTAssertTrue(names("pull-up").contains("pull-up"))
        XCTAssertTrue(names("squat").contains("barbell full squat"))
    }

    func testRelatedWordsAndSynonyms() {
        XCTAssertTrue(names("이두").contains("dumbbell biceps curl"))
        XCTAssertTrue(names("엉덩이").contains("barbell glute bridge"))
        XCTAssertTrue(names("맨몸").contains("pull-up"))
        XCTAssertTrue(names("흉근").contains("barbell bench press"))
    }

    func testWordsAreCombined() {
        let found = ExerciseSearch.filter(ExerciseLibrary.bundled, query: "가슴 덤벨")
        XCTAssertFalse(found.isEmpty)
        XCTAssertTrue(found.allSatisfy { $0.equipment == "dumbbell" && $0.contributions.contains { $0.muscle == .chest } })
    }

    func testEmptyQueryReturnsEverything() {
        XCTAssertEqual(ExerciseSearch.filter(ExerciseLibrary.bundled, query: "   ").count, ExerciseLibrary.bundled.count)
    }

    func testMuscleSummaryAndTypeSummaryAreAutomatic() throws {
        let bench = try XCTUnwrap(ExerciseLibrary.byID["bench_press"])
        XCTAssertEqual(bench.muscleSummary.components(separatedBy: ", ").first, "가슴")
        XCTAssertTrue(bench.typeSummary.contains("가슴") || bench.typeSummary.contains("바벨"))
    }
}
