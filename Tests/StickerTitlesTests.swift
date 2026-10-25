import XCTest
@testable import PoketGym

final class StickerTitlesTests: XCTestCase {
    func testCollectionsCoverEveryStickerExactlyOnce() {
        let ids = StickerCollections.all.flatMap(\.stickerIDs)
        XCTAssertEqual(Set(ids), Set(StickerCatalog.all.map(\.id)))
        XCTAssertEqual(ids.count, Set(ids).count)
        XCTAssertEqual(Set(StickerCollections.all.map(\.title)).count, StickerCollections.all.count)
    }

    func testTitleIDsAreUnique() {
        let all = StickerTitles.all()
        XCTAssertEqual(Set(all.map(\.id)).count, all.count)
        let halves = StickerCollections.all.filter { $0.halfTitle != nil }.count
        XCTAssertEqual(all.filter { $0.kind == .collection }.count, StickerCollections.all.count + halves)
        XCTAssertEqual(halves, 0)
    }

    func testEarnedTitles() {
        let predators = StickerCollections.all.first { $0.id == "predators" }!
        let owned = Set(predators.stickerIDs + StickerCatalog.all.prefix(10).map(\.id))
        let names = Set(StickerTitles.earned(owned: owned, bestWeekKg: 21_000, lifetimeKg: 150_000).map(\.name))
        XCTAssertTrue(names.isSuperset(of: ["레인저", "수집가", "주간 10톤", "주간 20톤", "누적 100톤"]))
        XCTAssertFalse(names.contains("주간 30톤"))
        XCTAssertFalse(names.contains("누적 200톤"))
        XCTAssertFalse(names.contains("완전 소장"))
    }

    func testHalfTitleNeedsHalfTheCollection() {
        let ocean = StickerCollections.all.first { $0.id == "ocean" }!
        let almost = Set(ocean.stickerIDs.dropLast())
        let names = StickerTitles.earned(owned: almost, bestWeekKg: 0, lifetimeKg: 0).map(\.name)
        XCTAssertFalse(names.contains("해양학자"))
        XCTAssertTrue(StickerTitles.earned(owned: Set(ocean.stickerIDs), bestWeekKg: 0, lifetimeKg: 0).map(\.name).contains("해양학자"))
    }

    func testNothingEarnedAtStart() {
        XCTAssertTrue(StickerTitles.earned(owned: [], bestWeekKg: 0, lifetimeKg: 0).isEmpty)
    }

    func testCompletingEverythingEarnsCompleteTitle() {
        let all = Set(StickerCatalog.all.map(\.id))
        let names = StickerTitles.earned(owned: all, bestWeekKg: 0, lifetimeKg: 0).map(\.name)
        XCTAssertTrue(names.contains("완전 소장"))
        XCTAssertEqual(names.filter { name in StickerCollections.all.contains { $0.title == name } }.count, StickerCollections.all.count)
    }

    func testTitleNamesAreUniqueAndPlain() {
        let names = StickerTitles.all().map(\.name)
        XCTAssertEqual(Set(names).count, names.count)
        XCTAssertFalse(names.contains { $0.contains("클럽") || $0.hasSuffix("급") })
    }

    func testAnimalsAndDinosaursComeFirst() {
        let first = StickerCollections.all.prefix(5).map(\.id)
        XCTAssertEqual(first, ["predators", "giants", "friends", "skyancient", "ocean"])
        let book = StickerBook()
        for stickers in book.byTier.values {
            let ranks = stickers.map(\.category.bookRank)
            XCTAssertEqual(ranks, ranks.sorted())
        }
    }

    func testWeightLabel() {
        XCTAssertEqual(StickerTitles.weightLabel(10_000), "10톤")
        XCTAssertEqual(StickerTitles.weightLabel(2_000_000), "2,000톤")
        XCTAssertEqual(StickerTitles.weightLabel(750), "750kg")
    }
}
