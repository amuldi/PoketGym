import UIKit
import XCTest
@testable import PoketGym

final class StickerBookTests: XCTestCase {
    private struct SeededRNG: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return state
        }
    }

    private func sticker(_ id: String, _ kg: Double) -> Sticker {
        Sticker(id: id, nameKo: id, category: .animal, counter: "마리", kg: kg, weightNote: "",
                credit: .init(artist: "", license: "", sourceURL: ""))
    }

    func testCatalogIsValid() {
        let all = StickerCatalog.all
        XCTAssertEqual(all.count, 300)
        XCTAssertEqual(Set(all.map(\.id)).count, all.count)
        XCTAssertTrue(all.allSatisfy { $0.kg > 0 && !$0.nameKo.isEmpty && !$0.counter.isEmpty })
        XCTAssertTrue(all.allSatisfy { $0.credit.isInHouse })
    }

    func testAnimalsAndDinosaursOutnumberNoOneThing() {
        let animals: Set<Sticker.Category> = [.animal, .dinosaur]
        XCTAssertEqual(StickerCatalog.all.filter { animals.contains($0.category) }.count, 130)
        XCTAssertEqual(StickerCatalog.all.filter { !animals.contains($0.category) }.count, 170)
        XCTAssertFalse(StickerCatalog.all.contains { [.weapon, .legendaryWeapon, .missile].contains($0.category) })
    }

    func testEveryWeightBandHasStickers() {
        let book = StickerBook()
        for band in StickerBook.Band.allCases {
            XCTAssertTrue(StickerBook.tiersKg.contains { band.contains(tier: $0) && book.byTier[$0] != nil }, "\(band)")
        }
    }

    func testEveryStickerHasItsImage() {
        for sticker in StickerCatalog.all {
            XCTAssertNotNil(UIImage(named: sticker.imageName), sticker.id)
        }
    }

    func testTierIsNearestOnLogScale() {
        XCTAssertEqual(StickerBook.tier(forKg: 450), 500)
        XCTAssertEqual(StickerBook.tier(forKg: 3.5), 5)
        XCTAssertEqual(StickerBook.tier(forKg: 8600), 7500)
        XCTAssertEqual(StickerBook.band(forTier: 200), .lift)
        XCTAssertEqual(StickerBook.band(forTier: 300), .session)
        XCTAssertEqual(StickerBook.band(forTier: 75_000), .weekly)
        XCTAssertEqual(StickerBook.band(forTier: 100_000), .lifetime)
    }

    func testAwardDrawsFromEveryEligibleTierOfTheBand() {
        let book = StickerBook(stickers: [sticker("a", 500), sticker("b", 1000), sticker("c", 5000), sticker("w", 10_000), sticker("r", 3.5)])
        var rng = SeededRNG(state: 3)
        let picks = Set((0..<60).compactMap { _ in book.award(.session, valueKg: 1200, owned: [], using: &rng)?.sticker.id })
        XCTAssertEqual(picks, ["a", "b"])
        XCTAssertNil(book.award(.session, valueKg: 200, owned: [], using: &rng))
        XCTAssertEqual(book.award(.lift, valueKg: 100, owned: [], using: &rng)?.sticker.id, "r")
        XCTAssertNil(book.award(.weekly, valueKg: 9_000, owned: [], using: &rng))
    }

    func testAwardPrefersUnownedThenDuplicatesFromTopTier() {
        let book = StickerBook(stickers: [sticker("a", 500), sticker("b", 1000)])
        var rng = SeededRNG(state: 7)
        let first = book.award(.session, valueKg: 1100, owned: ["b"], using: &rng)
        XCTAssertEqual(first?.sticker.id, "a")
        XCTAssertEqual(first?.isNew, true)
        let dup = book.award(.session, valueKg: 1100, owned: ["a", "b"], using: &rng)
        XCTAssertEqual(dup?.isNew, false)
        XCTAssertEqual(dup?.sticker.id, "b")
    }

    func testPhraseCountsHowManyTheWeightEquals() {
        let book = StickerBook(stickers: [sticker("곰", 500)])
        var rng = SeededRNG(state: 1)
        XCTAssertEqual(book.award(.session, valueKg: 2_100, owned: [], using: &rng)?.phrase, "곰 4마리")
        XCTAssertEqual(book.award(.session, valueKg: 600, owned: [], using: &rng)?.phrase, "곰 1마리")
        XCTAssertEqual(book.award(.session, valueKg: 990, owned: [], using: &rng)?.count, 1, "rounds down")
    }

    func testRandomPickVariesInRealCatalog() {
        let book = StickerBook()
        var rng = SeededRNG(state: 42)
        let picks = Set((0..<40).compactMap { _ in book.award(.session, valueKg: 2_000, owned: [], using: &rng)?.sticker.id })
        XCTAssertGreaterThan(picks.count, 8)
    }

    func testTiersCrossed() {
        let book = StickerBook()
        XCTAssertEqual(book.tiersCrossed(.weekly, from: 8_000, to: 16_000), [10_000, 15_000])
        XCTAssertTrue(book.tiersCrossed(.weekly, from: 10_000, to: 14_000).isEmpty)
        XCTAssertEqual(book.tiersCrossed(.lifetime, from: 95_000, to: 210_000), [100_000, 200_000])
        XCTAssertEqual(book.nextTier(.weekly, after: 8_750), 10_000)
    }
}
