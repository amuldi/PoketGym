import XCTest
@testable import PoketGym

@MainActor
final class FeatureAdditionsTests: XCTestCase {
    func testReadinessCombinesAvailableSignals() {
        let health = DailyHealth(date: .now, sleepHours: 7.5, restingHR: 55, hrv: 60, steps: nil, activeKcal: nil)
        let score = ReadinessScore(survey: nil, health: health, restingBaseline: 57, hrvBaseline: 50, muscleRecovery: 0.8)
        XCTAssertEqual(score.parts.map(\.id), ["sleep", "rhr", "hrv", "muscle"])
        XCTAssertGreaterThan(score.value ?? 0, 75)
        XCTAssertNil(ReadinessScore(survey: nil, health: nil, restingBaseline: nil, hrvBaseline: nil, muscleRecovery: nil).value)
    }

    func testShortSleepAndHighHeartRateLowerReadiness() {
        let tired = DailyHealth(date: .now, sleepHours: 4.5, restingHR: 66, hrv: 35, steps: nil, activeKcal: nil)
        let score = ReadinessScore(survey: nil, health: tired, restingBaseline: 57, hrvBaseline: 50, muscleRecovery: nil)
        XCTAssertLessThan(score.value ?? 100, 40)
    }

    func testWeekPlanDecidesTodayAndRestDays() {
        let routines = SampleData.routines
        let store = WorkoutStore(sessions: [], routines: routines)
        XCTAssertFalse(store.hasWeekPlan)
        XCTAssertNotNil(store.todayRoutine)
        let today = Calendar.current.component(.weekday, from: .now)
        let other = today % 7 + 1
        store.setPlan(routineID: routines[0].id, weekday: other)
        XCTAssertTrue(store.hasWeekPlan)
        XCTAssertNil(store.todayRoutine)
        XCTAssertTrue(store.isRestDay)
        store.setPlan(routineID: routines[1].id, weekday: today)
        XCTAssertEqual(store.todayRoutine?.id, routines[1].id)
    }

    func testEmptyWorkoutIsNotSaved() throws {
        let store = WorkoutStore(sessions: [], routines: [])
        try store.startWorkout()
        XCTAssertNil(try store.finishWorkout())
        XCTAssertTrue(store.sessions.isEmpty)
    }

    func testPauseAndResumeMoveStartDateForward() throws {
        let store = WorkoutStore(sessions: [], routines: [])
        let start = Date(timeIntervalSince1970: 1_000)
        try store.startWorkout(now: start)
        store.pauseWorkout(now: start.addingTimeInterval(60))
        store.resumeWorkout(now: start.addingTimeInterval(160))
        XCTAssertEqual(store.activeWorkout?.startDate, start.addingTimeInterval(100))
        XCTAssertNil(store.activeWorkout?.pausedAt)
    }

    func testStrengthPartsPickBestLiftAndKoreanNamesExist() {
        let a = StrengthStandards.assess(exerciseID: "lat_pulldown", e1RM: 60, bodyweightKg: 80, sex: .male)!
        let b = StrengthStandards.assess(exerciseID: "seated_row", e1RM: 90, bodyweightKg: 80, sex: .male)!
        XCTAssertEqual(StrengthPart.back.best(in: [a, b])?.exerciseID, "seated_row")
        XCTAssertEqual(ExerciseLibrary.byID["squat"]?.displayName, "바벨 스쿼트")
        XCTAssertEqual(ExerciseLibrary.byID["leg_press"]?.displayName, "45도 레그프레스")
        XCTAssertFalse(ExerciseLibrary.all.contains { $0.displayName.range(of: "[가-힣]", options: .regularExpression) == nil })
    }
}

@MainActor
final class RoutinePlanTests: XCTestCase {
    func testRotationTrainsEachRoutineThenRests() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: today)! }
        let plan = RotationPlan(routineCount: 3, restDays: 1)
        // Nothing done yet: A B C rest A B C.
        XCTAssertEqual(plan.days(workoutDays: [], count: 7, today: today),
                       [.train(0), .train(1), .train(2), .rest, .train(0), .train(1), .train(2)])
        // A, B, C done on the last three days: today is the rest day.
        XCTAssertEqual(plan.days(workoutDays: [day(-3), day(-2), day(-1)], count: 3, today: today), [.rest, .train(0), .train(1)])
        // Rested yesterday already: back to A today.
        XCTAssertEqual(plan.days(workoutDays: [day(-4), day(-3), day(-2)], count: 1, today: today), [.train(0)])
        // A missed day does not skip a routine: after A only, B is next.
        XCTAssertEqual(plan.days(workoutDays: [day(-3)], count: 1, today: today), [.train(1)])
    }

    func testRotationModeDrivesTodayRoutine() {
        let routines = SampleData.routines
        let store = WorkoutStore(sessions: [], routines: routines)
        store.setPlanMode(.rotation)
        XCTAssertEqual(store.todayRoutine?.id, routines[0].id)
        XCTAssertEqual(store.rotationDays(count: 4).map { $0?.id }, [routines[0].id, routines[1].id, routines[2].id, nil])
        store.setRotationRestDays(2)
        XCTAssertEqual(store.rotationDays(count: 6).compactMap { $0 }.count, 4)
    }

    func testWeightTitlesNameTheWeight() {
        let names = Set(StickerTitles.all().map(\.name))
        XCTAssertTrue(names.isSuperset(of: ["주간 30톤", "누적 2천 톤", "주간 75톤"]))
        XCTAssertFalse(names.contains { $0.contains("사나이") })
    }
}

final class BodyPartFilterTests: XCTestCase {
    func testBodyPartFilterKeepsOnlyThatPart() {
        let chest = ExerciseLibrary.all.filter(BodyPart.chest.contains)
        XCTAssertTrue(chest.contains { $0.id == "bench_press" })
        XCTAssertFalse(chest.contains { $0.id == "squat" })
        XCTAssertEqual(ExerciseLibrary.all.filter(BodyPart.all.contains).count, ExerciseLibrary.all.count)
        XCTAssertTrue(ExerciseLibrary.all.filter(BodyPart.arms.contains).contains { $0.id == "triceps_pushdown" })
    }
}

@MainActor
final class SplitPlanTests: XCTestCase {
    func testApplyingASplitReplacesRoutinesAndPlansItsDays() {
        let store = WorkoutStore(sessions: [], routines: SampleData.routines)
        store.applySplit(.four)
        XCTAssertEqual(store.routines.map(\.name), ["가슴", "등", "어깨와 팔", "하체"])
        XCTAssertEqual(store.trainingDays, [2, 3, 5, 6])
        XCTAssertEqual(store.plannedRoutine(weekday: 2)?.name, "가슴")
        XCTAssertEqual(store.plannedRoutine(weekday: 6)?.name, "하체")
        XCTAssertTrue(SplitTemplate.allCases.flatMap(\.routines).flatMap(\.exerciseIDs).allSatisfy { ExerciseLibrary.byID[$0] != nil })
    }

    func testTrainingDaysFillWithRoutinesInOrder() {
        let store = WorkoutStore(sessions: [], routines: SampleData.routines)
        store.setTrainingDays([2, 3])
        XCTAssertEqual(store.plannedRoutine(weekday: 2)?.id, SampleData.routines[0].id)
        XCTAssertEqual(store.plannedRoutine(weekday: 3)?.id, SampleData.routines[1].id)
        store.toggleTrainingDay(7)
        XCTAssertEqual(store.plannedRoutine(weekday: 7)?.id, SampleData.routines[2].id)
        store.toggleTrainingDay(2)
        XCTAssertNil(store.plannedRoutine(weekday: 2))
        XCTAssertEqual(store.plannedRoutine(weekday: 3)?.id, SampleData.routines[0].id)
    }

    func testRoutineTargetsAndOrderAreKept() throws {
        let store = WorkoutStore(sessions: [], routines: SampleData.routines)
        let id = store.routines[0].id
        var items = store.routines[0].items
        items.swapAt(0, 1)
        items[0].sets = 5
        items[0].reps = 6
        try store.updateRoutine(id: id, items: items)
        XCTAssertEqual(store.routines[0].items.first?.exerciseID, "incline_bench_press")
        XCTAssertEqual(store.routines[0].items.first?.sets, 5)
        XCTAssertEqual(store.routines[0].items.first?.reps, 6)
    }
}
