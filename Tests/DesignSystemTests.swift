import SwiftUI
import XCTest
@testable import PoketGym

final class DesignSystemTests: XCTestCase {
    func testThemeIDsAreUniqueAndDefaultIsMono() {
        XCTAssertEqual(Set(Theme.all.map(\.id)).count, Theme.all.count)
        XCTAssertEqual(Theme.all.count, 14)
        XCTAssertEqual(Theme.default.id, "MONO")
        XCTAssertEqual(Theme.named("nope").id, "MONO")
        XCTAssertEqual(Set(Theme.all.map(\.name)).count, Theme.all.count)
    }

    /// Text, secondary text and button labels must be readable in every theme.
    func testTextIsReadableOnEveryThemeSurface() {
        for theme in Theme.all {
            for surface in [theme.background, theme.card] {
                let text = theme.textHex(on: surface)
                XCTAssertGreaterThanOrEqual(Theme.contrast(surface, text), 4.5, "\(theme.id) text")
                let muted = Theme.blend(text, over: surface, opacity: Theme.mutedOpacity)
                XCTAssertGreaterThanOrEqual(Theme.contrast(surface, muted), 4.5, "\(theme.id) muted text")
            }
            for accent in [theme.accent, theme.accent2] {
                XCTAssertGreaterThanOrEqual(Theme.contrast(accent, theme.textHex(on: accent)), 4.5, "\(theme.id) text on accent")
            }
        }
    }

    /// Accents sit on cards, so they must stand out from the card.
    func testAccentsStandOutFromTheCard() {
        for theme in Theme.all {
            XCTAssertGreaterThanOrEqual(Theme.contrast(theme.accent, theme.card), 2.9, "\(theme.id) accent 1")
            XCTAssertGreaterThanOrEqual(Theme.contrast(theme.accent2, theme.card), 2.2, "\(theme.id) accent 2")
        }
    }

    func testLightAndDarkBackgroundsAreDetected() {
        XCTAssertFalse(Theme.named("MONO").isLight)
        XCTAssertTrue(Theme.named("KRAFT").isLight)
        XCTAssertTrue(Theme.named("SAND").isLight)
        XCTAssertFalse(Theme.named("LIME").isLight)
    }

    func testActionButtonFallsBackToCardWhenAccentBlendsIntoBackground() {
        let lemon = Theme.named("LEMON")   // black accent on a black background
        XCTAssertLessThan(Theme.contrast(lemon.accent, lemon.background), 3)
        XCTAssertEqual(lemon.actionFill, Color(hex: lemon.card))
        let mono = Theme.named("MONO")
        XCTAssertEqual(mono.actionFill, Color(hex: mono.accent))
    }

    func testBundledBrandArtExists() {
        for name in ["logo", "silhouette", "pose_front", "pose_side", "pose_back"] {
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

    func testTitleProgressReportsFractionAndLabel() {
        let progress = TitleProgress(owned: Set(StickerCatalog.all.prefix(5).map(\.id)), bestWeekKg: 5_000, lifetimeKg: 0)
        let collector = StickerTitles.all().first { $0.name == "수집가" }!
        let p = StickerTitles.progress(of: collector, progress)
        XCTAssertEqual(p.fraction, 0.5, accuracy: 0.001)
        XCTAssertEqual(p.label, "5 / 10")
        let week = StickerTitles.all().first { $0.name == "주간 10톤" }!
        XCTAssertEqual(StickerTitles.progress(of: week, progress).fraction, 0.5, accuracy: 0.001)
        XCTAssertEqual(StickerTitles.progress(of: week, progress).label, "5.0 / 10톤")
    }
}
