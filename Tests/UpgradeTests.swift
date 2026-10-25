import XCTest
@testable import PoketGym

/// The upgrade pass: warm-up sets, RPE-driven suggestions, card stickers, copy helpers.
@MainActor
final class UpgradeTests: XCTestCase {
    // MARK: Warm-ups and RPE

    func testWarmupSetsAreLeftOutOfVolume() throws {
        let store = WorkoutStore(sessions: [], routines: [])
        try store.startWorkout()
        try store.addSet(exerciseID: "bench_press", weight: 40, reps: 10, isWarmup: true)
        try store.addSet(exerciseID: "bench_press", weight: 70, reps: 8)
        let session = try XCTUnwrap(store.finishWorkout())
        XCTAssertEqual(session.volume, 560)
        XCTAssertEqual(session.sets.count, 2)
    }

    func testRPEIsClampedAndCleared() throws {
        let store = WorkoutStore(sessions: [], routines: [])
        try store.startWorkout()
        let set = try store.addSet(exerciseID: "bench_press", weight: 70, reps: 8)
        store.setRPE(12, forSet: set.id)
        XCTAssertEqual(store.activeWorkout?.sets.first?.rpe, 10)
        store.setRPE(nil, forSet: set.id)
        XCTAssertNil(store.activeWorkout?.sets.first?.rpe)
    }

    func testOldSetJSONDecodesAsWorkingSet() throws {
        let json = #"{"id":"6F9619FF-8B86-D011-B42D-00CF4FC964FF","exerciseID":"squat","weight":100,"reps":5,"date":0}"#
        let set = try JSONDecoder().decode(WorkoutSet.self, from: Data(json.utf8))
        XCTAssertFalse(set.isWarmup)
        XCTAssertNil(set.rpe)
        XCTAssertEqual(set.volume, 500)
    }

    private func session(_ sets: [WorkoutSet]) -> WorkoutSession {
        WorkoutSession(date: Date(timeIntervalSince1970: 1_000), sets: sets)
    }

    func testLowRPEWithAllRepsSuggestsMoreWeight() {
        let sets = (0..<3).map { _ in WorkoutSet(exerciseID: "bench_press", weight: 70, reps: 8, date: .now, rpe: 8) }
        let advice = ProgressionAdvisor(exercises: ExerciseLibrary.byID).suggestion(for: "bench_press", sessions: [session(sets)], reviews: [:])
        XCTAssertEqual(advice?.kind, .increase)
        XCTAssertEqual(advice?.weight, 72.5)
        XCTAssertEqual(advice?.reason, "지난번 8회를 RPE 8로 채웠어요")
    }

    func testRPENearLimitHoldsTheWeight() {
        let sets = (0..<3).map { _ in WorkoutSet(exerciseID: "bench_press", weight: 70, reps: 8, date: .now, rpe: 10) }
        let advice = ProgressionAdvisor(exercises: ExerciseLibrary.byID).suggestion(for: "bench_press", sessions: [session(sets)], reviews: [:])
        XCTAssertEqual(advice?.kind, .hold)
        XCTAssertEqual(advice?.weight, 70)
    }

    func testWarmupsDoNotCountAsWorkingSets() {
        let sets = [WorkoutSet(exerciseID: "bench_press", weight: 100, reps: 2, date: .now, isWarmup: true)]
            + (0..<3).map { _ in WorkoutSet(exerciseID: "bench_press", weight: 70, reps: 8, date: .now) }
        let advice = ProgressionAdvisor(exercises: ExerciseLibrary.byID).suggestion(for: "bench_press", sessions: [session(sets)], reviews: [:])
        XCTAssertEqual(advice?.lastWeight, 70)
    }

    // MARK: Share cards

    func testCardStickersKeepTheComparisonReadable() throws {
        let porsche = try XCTUnwrap(StickerCatalog.byID["porsche_911"])
        let elephant = try XCTUnwrap(StickerCatalog.byID["african_elephant"])
        let bear = try XCTUnwrap(StickerCatalog.byID["polar_bear"])
        let picked = ShareContent.cardStickers(preferred: [], fallback: [porsche, bear, elephant], kg: 10_180)
        // Brand cars are never shared, the bear would be 22 (over 20), so the elephant is the one.
        XCTAssertEqual(picked.map(\.imageName), [elephant.imageName])
        XCTAssertEqual(picked.first?.caption, "아프리카코끼리 1마리만큼 들었어요")
    }

    func testAwardsPreferAReadableCount() {
        let book = StickerBook()
        for _ in 0..<50 {
            let award = book.award(.lift, valueKg: 110, owned: [])
            XCTAssertLessThanOrEqual(award?.count ?? 0, 20, award?.phrase ?? "")
        }
    }

    func testBrandCarsStayOffShareCards() throws {
        let car = try XCTUnwrap(StickerCatalog.all.first { $0.category == .vehicle })
        XCTAssertFalse(car.isShareable)
    }

    // MARK: Copy helpers

    func testKoreanParticles() {
        XCTAssertEqual(Korean.subject("수면"), "이")
        XCTAssertEqual(Korean.subject("HRV"), "가")
        XCTAssertEqual(Korean.and(["수면", "HRV"]), "수면과 HRV")
        XCTAssertEqual(Korean.and(["HRV", "수면"]), "HRV와 수면")
    }

    func testCollectionGoalLineNamesTheNextTitle() throws {
        let predators = try XCTUnwrap(StickerCollections.all.first { $0.id == "predators" })
        XCTAssertEqual(predators.goalLine([]), "\(predators.stickerIDs.count)종 모두 모으면 칭호 \(predators.title)")
        XCTAssertEqual(predators.goalLine(Set(predators.stickerIDs)), "칭호 \(predators.title) 받음")
        let big = try XCTUnwrap(StickerCollections.all.first { $0.halfTitle != nil })
        XCTAssertEqual(big.nextGoal([]), big.halfCount)
    }

    func testRecoveryGroupsMergeEqualValues() {
        let date = Date.now
        let rows = [Muscle.abs, .glute, .quadriceps].map { MuscleRecovery(muscle: $0, readiness: 0.63, status: .recovering, lastStimulus: date) }
            + [MuscleRecovery(muscle: .chest, readiness: 0.86, status: .recovered, lastStimulus: date)]
        let groups = RecoveryMapCard.groups(rows)
        XCTAssertEqual(groups.count, 2)
        XCTAssertEqual(groups.first?.names, "복근, 둔근, 대퇴사두")
    }

    func testExerciseNotesTrimAndClear() {
        let defaults = UserDefaults(suiteName: "UpgradeTests")!
        ExerciseNotes.set("  벤치 3번 칸 ", for: "bench_press", defaults: defaults)
        XCTAssertEqual(ExerciseNotes.note(for: "bench_press", defaults: defaults), "벤치 3번 칸")
        ExerciseNotes.set(" ", for: "bench_press", defaults: defaults)
        XCTAssertNil(ExerciseNotes.note(for: "bench_press", defaults: defaults))
    }
}

/// Units, backup, routine targets and measurement reminders.
@MainActor
final class CompletionPassTests: XCTestCase {
    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: WeightUnit.storageKey)
        super.tearDown()
    }

    func testPoundsConvertForDisplayButStayKgInStorage() {
        XCTAssertEqual(WeightUnit.lb.display(100), 220.462, accuracy: 0.01)
        XCTAssertEqual(WeightUnit.lb.kg(from: 225), 102.06, accuracy: 0.01)
        UserDefaults.standard.set("lb", forKey: WeightUnit.storageKey)
        XCTAssertEqual(WeightUnit.current, .lb)
        XCTAssertEqual(WeightUnit.lb.kg(from: 100).kgText, "100lb")
        UserDefaults.standard.set("kg", forKey: WeightUnit.storageKey)
        XCTAssertEqual(72.5.kgText, "72.5kg")
    }

    func testPoundPlatesLoadAStandardBar() {
        let loading = WeightUnit.lb.plateCalculator.loading(for: 225)
        XCTAssertEqual(loading?.perSide, [45, 45])
        XCTAssertEqual(WeightUnit.kg.plateCalculator.loading(for: 100)?.perSide, [25, 15])
    }

    func testBackupRoundTripsAndRestoreOnlyAdds() throws {
        let source = WorkoutStore(routines: SampleData.routines,
                                  bodyCompositions: [BodyComposition(date: .now, sex: .female, heightCm: 165, weightKg: 58, bodyFatPercent: 24, source: .manual)])
        let data = try source.makeBackup().encoded()
        let backup = try AppBackup.decode(data)
        XCTAssertEqual(backup.sessions.count, source.sessions.count)

        let target = WorkoutStore(sessions: [], routines: [])
        let summary = target.restore(backup)
        XCTAssertEqual(summary.sessions, source.sessions.count)
        XCTAssertEqual(summary.routines, SampleData.routines.count)
        XCTAssertEqual(summary.measurements, 1)
        XCTAssertTrue(target.restore(backup).isEmpty, "restoring twice adds nothing")
    }

    func testBackupFromANewerVersionIsRefused() throws {
        var backup = WorkoutStore(sessions: [], routines: []).makeBackup()
        backup.version = AppBackup.currentVersion + 1
        XCTAssertThrowsError(try AppBackup.decode(backup.encoded()))
    }

    func testCSVHasOneRowPerSet() {
        let store = WorkoutStore()
        let lines = store.setsCSV().split(separator: "\n")
        XCTAssertEqual(lines.first, "date,exercise_id,exercise,weight_kg,reps,warmup,rpe")
        XCTAssertEqual(lines.count - 1, store.sessions.reduce(0) { $0 + $1.sets.count })
    }

    func testRoutineTargetWeightSurvivesCoding() throws {
        let routine = Routine(name: "가슴", items: [RoutineItem(exerciseID: "bench_press", sets: 3, reps: 8, weightKg: 72.5)])
        let decoded = try JSONDecoder().decode(Routine.self, from: JSONEncoder().encode(routine))
        XCTAssertEqual(decoded.items.first?.weightKg, 72.5)
        let old = #"{"exerciseID":"squat","sets":3,"reps":5}"#
        XCTAssertNil(try JSONDecoder().decode(RoutineItem.self, from: Data(old.utf8)).weightKg)
    }

    func testNextMeasurementIsFourWeeksLaterInTheMorning() {
        let calendar = Calendar.current
        let measured = calendar.date(from: DateComponents(year: 2026, month: 10, day: 14, hour: 19))!
        let next = MeasurementReminder.nextDate(after: measured)
        XCTAssertEqual(calendar.dateComponents([.month, .day, .hour], from: next), DateComponents(month: 11, day: 11, hour: 9))
    }
}

/// The last UX pass: lift stickers people can picture, pound labels on titles, and chips in lists.
final class UXPassTests: XCTestCase {
    private func sticker(_ id: String, _ category: Sticker.Category, kg: Double) -> Sticker {
        Sticker(id: id, nameKo: id, category: category, counter: "마리", kg: kg, weightNote: "", credit: .inHouse)
    }

    func testLiftBandPrefersFamiliarWeights() {
        let book = StickerBook(stickers: [sticker("durandal", .legendaryWeapon, kg: 20), sticker("raptor", .dinosaur, kg: 20),
                                          sticker("dog", .animal, kg: 20)])
        for _ in 0..<20 {
            XCTAssertEqual(book.award(.lift, valueKg: 100, owned: [])?.sticker.id, "dog")
        }
        // Once the familiar one is owned, the others are still collectible.
        XCTAssertNotEqual(book.award(.lift, valueKg: 100, owned: ["dog"])?.sticker.id, "dog")
    }

    func testTitleProgressInPounds() {
        let week = StickerTitles.all().first { $0.name == "주간 10톤" }!
        let progress = TitleProgress(owned: [], bestWeekKg: 5_000, lifetimeKg: 0)
        XCTAssertEqual(StickerTitles.progress(of: week, progress, unit: .lb).label, "11.0 / 22.0k lb")
        XCTAssertEqual(StickerTitles.progress(of: week, progress, unit: .kg).label, "5.0 / 10톤")
        XCTAssertEqual(StickerTitles.weightLabel(700, unit: .lb), "1,543lb")
    }

    func testMainMusclesStrongestFirst() {
        let levels: [Muscle: MuscleIntensity] = [.triceps: .moderate, .chest: .high, .shoulder: .low, .back: .none]
        XCTAssertEqual(levels.mainMuscles(), [.chest, .triceps])
    }
}
