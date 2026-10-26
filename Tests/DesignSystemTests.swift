import SwiftUI
import XCTest
@testable import PoketGym

final class DesignSystemTests: XCTestCase {
    func testTheCoreLookIsMono() {
        XCTAssertEqual(Theme.default.id, "MONO")
        XCTAssertFalse(Theme.default.isLight)
    }

    /// Text, secondary text and button labels must be readable on the theme's surfaces.
    func testTextIsReadableOnEveryThemeSurface() {
        let theme = Theme.default
        for surface in [theme.background, theme.card] {
            let text = theme.textHex(on: surface)
            XCTAssertGreaterThanOrEqual(Theme.contrast(surface, text), 4.5, "text")
            let muted = Theme.blend(text, over: surface, opacity: Theme.mutedOpacity)
            XCTAssertGreaterThanOrEqual(Theme.contrast(surface, muted), 4.5, "muted text")
        }
        for accent in [theme.accent, theme.accent2] {
            XCTAssertGreaterThanOrEqual(Theme.contrast(accent, theme.textHex(on: accent)), 4.5, "text on accent")
        }
    }

    /// Accents sit on cards, so they must stand out from the card.
    func testAccentsStandOutFromTheCard() {
        let theme = Theme.default
        XCTAssertGreaterThanOrEqual(Theme.contrast(theme.accent, theme.card), 2.9, "accent 1")
        XCTAssertGreaterThanOrEqual(Theme.contrast(theme.accent2, theme.card), 2.2, "accent 2")
    }

    func testActionButtonUsesTheAccent() {
        let mono = Theme.default
        XCTAssertEqual(mono.actionFill, Color(hex: mono.accent))
    }

    func testBundledBrandArtExists() {
        for name in ["logo", "mm_apose", "mm_victory"] {
            XCTAssertNotNil(UIImage(named: "Brand/\(name)"), name)
        }
    }

    func testThumbnailLevelsRankTheStrongestMuscleHighest() {
        let exercise = Exercise(id: "x", name: "x", contributions: [MuscleContribution(.chest, 1), MuscleContribution(.triceps, 0.5), MuscleContribution(.shoulder, 0.1)])
        let levels = exercise.thumbnailLevels
        XCTAssertEqual(levels[.chest], .high)
        XCTAssertEqual(levels[.triceps], .moderate)
        XCTAssertEqual(levels[.shoulder], .low)
    }

    func testMuscleOpacityGrowsWithIntensity() {
        XCTAssertLessThan(MuscleFigure.opacity(.low), MuscleFigure.opacity(.moderate))
        XCTAssertLessThan(MuscleFigure.opacity(.moderate), MuscleFigure.opacity(.high))
        XCTAssertEqual(MuscleFigure.opacity(.none), 0)
    }
}

@MainActor
final class HomeStoreTests: XCTestCase {
    func testTodayRoutineRotatesWithSessionCount() {
        let routines = SampleData.routines
        let none = WorkoutStore(sessions: [], routines: routines)
        XCTAssertEqual(none.todayRoutine?.id, routines[0].id)
        let one = WorkoutStore(sessions: [WorkoutSession(date: .now, sets: [])], routines: routines)
        XCTAssertEqual(one.todayRoutine?.id, routines[1].id)
        XCTAssertNil(WorkoutStore(sessions: [], routines: []).todayRoutine)
    }

    func testStickersOnADayAreDeduplicatedAndOrdered() throws {
        let day = Date(timeIntervalSince1970: 1_760_000_000)
        let a = WorkoutSession(date: day, sets: [])
        let b = WorkoutSession(date: day.addingTimeInterval(60), sets: [])
        let reviews = [SessionReview(sessionID: a.id, date: a.date, stickerIDs: ["lion", "tiger"]),
                       SessionReview(sessionID: b.id, date: b.date, stickerIDs: ["tiger", "bison"])]
        let store = WorkoutStore(sessions: [a, b], reviews: reviews)
        XCTAssertEqual(store.stickers(on: day).map(\.id).sorted(), ["bison", "lion", "tiger"])
        XCTAssertEqual(Set(store.stickers(on: day).map(\.id)).count, 3)
        XCTAssertTrue(store.stickers(on: day.addingTimeInterval(3 * 86_400)).isEmpty)
        XCTAssertNotNil(store.firstEarnedDate(of: "lion"))
        XCTAssertNil(store.firstEarnedDate(of: "dragon"))
    }

    func testRoutineMuscleLevelsFollowItsExercises() {
        let store = WorkoutStore()
        let legs = store.routines.first { $0.name == "하체" }!
        let levels = store.muscleLevels(for: legs)
        XCTAssertNotNil(levels[.quadriceps])
        XCTAssertNil(levels[.chest])
    }

}
