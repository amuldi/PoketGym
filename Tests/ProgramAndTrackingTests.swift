import XCTest
import SwiftData
@testable import PoketGym

/// Drop sets, cardio, supersets, programs, exercise history and the widget snapshot.
@MainActor
final class ProgramAndTrackingTests: XCTestCase {
    private func persistentStore() throws -> (WorkoutStore, SwiftDataWorkoutRepository) {
        let repo = SwiftDataWorkoutRepository(container: try SwiftDataWorkoutRepository.makeContainer(inMemory: true))
        return (WorkoutStore(repository: repo), repo)
    }

    func testDropSetsAndCardioAreSavedAndRestored() throws {
        let (store, repo) = try persistentStore()
        try store.startWorkout(exerciseIDs: ["bench_press", "ds_0685"])
        try store.addSet(exerciseID: "bench_press", weight: 80, reps: 8)
        try store.addSet(exerciseID: "bench_press", weight: 60, reps: 10, isDrop: true)
        try store.addSet(exerciseID: "ds_0685", weight: 0, reps: 1, durationSeconds: 1_800, distanceKm: 5)
        let session = try XCTUnwrap(try store.finishWorkout())
        XCTAssertEqual(session.volume, 80 * 8 + 60 * 10, "drop sets count, cardio adds no kg")

        let again = WorkoutStore(repository: repo)
        let sets = try XCTUnwrap(again.sessions.first?.sets)
        XCTAssertEqual(sets.map(\.isDrop), [false, true, false])
        XCTAssertEqual(sets.last?.durationSeconds, 1_800)
        XCTAssertEqual(sets.last?.distanceKm, 5)
        XCTAssertTrue(sets.last?.isCardio == true)
    }

    func testOlderBackupsWithoutTheNewFieldsStillDecode() throws {
        let json = #"{"id":"6F9619FF-8B86-D011-B42D-00CF4FC964FF","exerciseID":"squat","weight":100,"reps":5,"date":0,"isWarmup":false}"#
        let set = try JSONDecoder().decode(WorkoutSet.self, from: Data(json.utf8))
        XCTAssertFalse(set.isDrop)
        XCTAssertNil(set.durationSeconds)
        XCTAssertFalse(set.isCardio)
    }

    func testNextWeightIgnoresDropSetsAndCardio() {
        let sets = (0..<3).map { _ in WorkoutSet(exerciseID: "bench_press", weight: 70, reps: 8, date: .now) }
            + [WorkoutSet(exerciseID: "bench_press", weight: 50, reps: 6, date: .now, isDrop: true)]
        let advice = ProgressionAdvisor(exercises: ExerciseLibrary.byID, unit: .kg)
            .suggestion(for: "bench_press", sessions: [WorkoutSession(date: .now, sets: sets)], reviews: [:])
        XCTAssertEqual(advice?.kind, .increase, "a short drop set does not hold the weight back")
        XCTAssertEqual(advice?.weight, 72.5)

        let run = [WorkoutSet(exerciseID: "ds_0685", weight: 0, reps: 1, date: .now, durationSeconds: 1_200)]
        XCTAssertNil(ProgressionAdvisor(exercises: ExerciseLibrary.byID, unit: .kg)
            .suggestion(for: "ds_0685", sessions: [WorkoutSession(date: .now, sets: run)], reviews: [:]))
    }

    func testSupersetPairsAreMutualAndClearWithTheWorkout() {
        let draft = WorkoutDraft()
        draft.pair("bench_press", "ds_0027")
        XCTAssertEqual(draft.supersets["ds_0027"], "bench_press")
        draft.pair("bench_press", "squat")
        XCTAssertNil(draft.supersets["ds_0027"], "pairing again leaves the old pair")
        XCTAssertEqual(draft.supersets["squat"], "bench_press")
        draft.unpair("squat")
        XCTAssertTrue(draft.supersets.isEmpty)
        draft.pair("a", "b")
        draft.reset()
        XCTAssertTrue(draft.supersets.isEmpty)
    }

    func testEveryProgramUsesKnownExercises() {
        for program in ProgramCatalog.all {
            for day in program.days {
                for item in day.items {
                    XCTAssertNotNil(ExerciseLibrary.byID[item.exerciseID], "\(program.name) \(day.name): \(item.exerciseID)")
                    XCTAssertNotNil(ExerciseNamesKo.map[item.exerciseID], "\(program.name): \(item.exerciseID) has a Korean name")
                }
            }
        }
    }

    func testCatalogHasThirtyDistinctProgramsInEveryList() {
        let all = ProgramCatalog.all
        XCTAssertGreaterThanOrEqual(all.count, 30)
        XCTAssertEqual(Set(all.map(\.id)).count, all.count, "ids are unique")
        XCTAssertEqual(Set(all.map(\.name)).count, all.count, "names are unique")
        XCTAssertEqual(Set(all.map(\.days)).count, all.count, "no two programs have the same days")
        XCTAssertGreaterThanOrEqual(ProgramCatalog.popular.count, 4)
        for category in TrainingProgram.Category.allCases {
            XCTAssertGreaterThanOrEqual(ProgramCatalog.programs(in: category).count, 5, category.title)
        }
        for program in all {
            XCTAssertFalse(program.days.isEmpty, program.name)
            XCTAssertFalse(program.muscleLevels { ExerciseLibrary.byID[$0] }.isEmpty, "\(program.name) shows worked muscles")
            if case .rotation(let rest) = program.schedule { XCTAssertEqual(rest.count, program.days.count, program.name) }
        }
    }

    func testProgramLabels() throws {
        let ppl = try XCTUnwrap(ProgramCatalog.program(id: "muscle-ppl6"))
        XCTAssertEqual(ppl.splitLabel, "3분할")
        XCTAssertEqual(ppl.exerciseCount, 28)
        XCTAssertEqual(ppl.scheduleLabel, "주 6일")
        let fiveByFive = try XCTUnwrap(ProgramCatalog.program(id: "strength-5x5"))
        XCTAssertEqual(fiveByFive.splitLabel, "무분할")
        XCTAssertEqual(fiveByFive.exerciseCount, 5)
        XCTAssertEqual(fiveByFive.scheduleLabel, "하루 운동 하루 휴식")
        XCTAssertEqual(try XCTUnwrap(ProgramCatalog.program(id: "muscle-ppl-rotation")).scheduleLabel, "주 5일")
    }

    func testProgramSearch() {
        let name: (String) -> String? = { ExerciseLibrary.byID[$0]?.displayName }
        let dumbbell = ProgramCatalog.all.filter { $0.matches("덤벨", exerciseName: name) }
        XCTAssertTrue(dumbbell.contains { $0.id == "home-dumbbell-full" })
        XCTAssertTrue(ProgramCatalog.all.filter { $0.matches("3분할", exerciseName: name) }.allSatisfy { $0.split == 3 || $0.keywords.contains("3분할") || $0.name.contains("3분할") })
        XCTAssertTrue(ProgramCatalog.all.contains { $0.matches("케틀벨 스윙", exerciseName: name) }, "exercise names are searched")
        XCTAssertTrue(ProgramCatalog.all.contains { $0.matches("5x5", exerciseName: name) })
        XCTAssertFalse(ProgramCatalog.all.contains { $0.matches("수영", exerciseName: name) })
        let home = try! XCTUnwrap(ProgramCatalog.program(id: "home-dumbbell-full"))
        let barbell = try! XCTUnwrap(ProgramCatalog.program(id: "strength-powerbuilding"))
        XCTAssertEqual(home.searchRank("덤벨", exerciseName: name), 0, "named for it")
        XCTAssertEqual(barbell.searchRank("덤벨", exerciseName: name), 1, "only an exercise matches")
    }

    func testLegFocusedProgramDoesNotMarkTheWholeBody() throws {
        let glute = try XCTUnwrap(ProgramCatalog.program(id: "home-core")).muscleLevels { ExerciseLibrary.byID[$0] }
        XCTAssertEqual(glute[.abs], .high)
        XCTAssertNil(glute[.chest], "a core program leaves the chest unmarked")
        XCTAssertNil(glute[.quadriceps])
    }

    func testFiveByFiveRunsAsAnABRotationWithRestDays() throws {
        let store = WorkoutStore(sessions: [], routines: SampleData.routines)
        let monday = try XCTUnwrap(Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 2, hour: 9)))
        store.applyProgram(try XCTUnwrap(ProgramCatalog.program(id: "strength-5x5")), now: monday)
        XCTAssertEqual(store.planMode, .rotation)
        XCTAssertEqual(store.routines.map(\.name), ["5×5 A", "5×5 B"])
        let days = store.rotationDays(count: 4, now: monday).map { $0?.name }
        XCTAssertEqual(days, ["5×5 A", nil, "5×5 B", nil])
    }

    func testRotationProgramRestsAfterTheLastDayOnly() throws {
        let store = WorkoutStore(sessions: [], routines: [])
        let monday = try XCTUnwrap(Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 2, hour: 9)))
        store.applyProgram(try XCTUnwrap(ProgramCatalog.program(id: "muscle-ppl-rotation")), now: monday)
        let days = store.rotationDays(count: 5, now: monday).map { $0?.name }
        XCTAssertEqual(days, ["밀기", "당기기", "하체", nil, "밀기"])
    }

    func testPowerbuildingPlansFourWeekdays() throws {
        let store = WorkoutStore(sessions: [], routines: [])
        store.applyProgram(try XCTUnwrap(ProgramCatalog.program(id: "strength-powerbuilding")))
        XCTAssertEqual(store.planMode, .weekday)
        XCTAssertEqual(store.plannedRoutine(weekday: 2)?.name, "상체 힘")
        XCTAssertEqual(store.plannedRoutine(weekday: 6)?.name, "하체 크기")
        XCTAssertNil(store.plannedRoutine(weekday: 4))
    }

    func testAddingAProgramKeepsTheRoutinesAndThePlan() throws {
        let store = WorkoutStore(sessions: [], routines: SampleData.routines)
        store.setTrainingDays([2, 4])
        let before = store.routines.map(\.id)
        let plan = store.weekPlan
        let program = try XCTUnwrap(ProgramCatalog.program(id: "home-core"))
        store.addRoutines(from: program)
        store.addRoutines(from: program)
        XCTAssertEqual(Array(store.routines.map(\.id).prefix(before.count)), before)
        XCTAssertEqual(store.routines.count, before.count + 2)
        XCTAssertEqual(Set(store.routines.map(\.id)).count, store.routines.count, "adding twice makes new ids")
        XCTAssertEqual(store.weekPlan, plan)
    }

    func testExerciseHistoryIsOldestFirstPerSession() {
        let early = Date(timeIntervalSince1970: 1_000_000), late = Date(timeIntervalSince1970: 2_000_000)
        let store = WorkoutStore(sessions: [
            WorkoutSession(date: late, sets: [WorkoutSet(exerciseID: "squat", weight: 110, reps: 5, date: late)]),
            WorkoutSession(date: early, sets: [WorkoutSet(exerciseID: "squat", weight: 40, reps: 10, date: early, isWarmup: true),
                                               WorkoutSet(exerciseID: "squat", weight: 100, reps: 5, date: early)]),
        ], routines: [])
        let history = store.exerciseHistory("squat")
        XCTAssertEqual(history.map(\.date), [early, late])
        XCTAssertEqual(history.map(\.topWeight), [100, 110])
        XCTAssertEqual(history.first?.volume, 500, "warm-ups are left out")
        XCTAssertGreaterThan(history.last?.e1RM ?? 0, 110)
    }

    func testSearchPutsTheExactNameFirst() {
        XCTAssertEqual(ExerciseSearch.filter(ExerciseLibrary.bundled, query: "run").first?.displayName, "런", "not 크런치")
        XCTAssertEqual(ExerciseSearch.filter(ExerciseLibrary.bundled, query: "barbell deadlift").first?.id, "ds_0032")
    }

    func testWidgetWeekAndStreakFollowTheClock() throws {
        let calendar = Calendar.current
        let wednesday = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 11, day: 4, hour: 20)))
        let day = { (offset: Int) in calendar.startOfDay(for: calendar.date(byAdding: .day, value: offset, to: wednesday)!) }
        let snapshot = WidgetSnapshot(days: [.init(date: day(-3), kg: 1_000), .init(date: day(-1), kg: 2_000), .init(date: day(0), kg: 3_000)],
                                      lifetimeKg: 6_000, unitSymbol: "kg", unitFactor: 1, latestSticker: nil, todayRoutine: nil)
        XCTAssertEqual(snapshot.week(now: wednesday), [false, true, true, false, false, false, false], "Sunday the 1st is last week")
        XCTAssertEqual(snapshot.weekTotal(now: wednesday), 5_000)
        XCTAssertEqual(snapshot.streak(now: wednesday), 2)
        let thursdayMorning = wednesday.addingTimeInterval(12 * 3600)
        XCTAssertEqual(snapshot.streak(now: thursdayMorning), 2, "today still open keeps yesterday's streak")
        XCTAssertEqual(snapshot.big(5_000), "5.0t")
        XCTAssertEqual(snapshot.big(850), "850kg")
    }
}
