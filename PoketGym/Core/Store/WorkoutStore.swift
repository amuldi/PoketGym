import Foundation
import Observation

enum WorkoutLogError: Error, Equatable {
    case workoutAlreadyActive
    case noActiveWorkout
    case unknownExercise
    case invalidReps
    case invalidWeight
    case emptyRoutineName
    case emptyRoutine
    case implausibleBodyComposition
    case emptyExerciseName
    case duplicateExerciseName
    case emptyWorkout
    case futureWorkout
}

/// Result of finishing a workout, shown in the post-workout flow.
struct WorkoutCompletion: Identifiable, Sendable {
    let session: WorkoutSession
    /// Sticker for this session's total (session band); nil when below the band.
    let award: StickerAward?
    /// Sticker for the heaviest single set weight (lift band: guns, swords, small animals).
    let liftAward: StickerAward?
    /// Stickers for weekly tiers (10 t+) that this session pushed the week's total past.
    let weeklyAwards: [StickerAward]
    /// Calendar-week (Mon-Sun) total including this session.
    let weekTotalKg: Double
    /// Extra stickers for lifetime-total milestones crossed by this session.
    let milestoneAwards: [StickerAward]
    let newRecords: [NewRecord]
    /// The routine the workout was started from, if any.
    var routineName: String? = nil

    var id: UUID { session.id }
}

/// Store for workout logging, history and routines.
/// With a `WorkoutRepository` every change is saved immediately and restored on launch;
/// without one (tests, previews) it is purely in-memory.
@MainActor
@Observable
final class WorkoutStore {
    /// Past sessions, newest first.
    private(set) var sessions: [WorkoutSession] { didSet { dataVersion &+= 1 } }
    private(set) var activeWorkout: ActiveWorkout?
    private(set) var routines: [Routine]
    /// Session ID -> post-workout check-in and stickers.
    private(set) var reviews: [UUID: SessionReview] = [:] { didSet { dataVersion &+= 1 } }
    /// Body-composition measurements, newest first.
    private(set) var bodyCompositions: [BodyComposition] = [] { didSet { dataVersion &+= 1 } }
    /// Height, weight and age typed in without a body-fat number (first launch, profile).
    private(set) var bodyBasics: BodyBasics? { didSet { dataVersion &+= 1 } }
    /// Set by `finishWorkout()` until the post-workout flow is dismissed.
    private(set) var pendingCompletion: WorkoutCompletion?
    /// Latest Health app numbers; nil until the user connects Health.
    private(set) var health: HealthMetrics?
    /// Weekday (1 = Sunday ... 7 = Saturday) -> routine. Weekdays missing here are rest days once any day is planned.
    private(set) var weekPlan: [Int: UUID] = [:]
    /// `.weekday` pins a routine to each weekday; `.rotation` trains the routines in order, then rests.
    private(set) var planMode: PlanMode = .weekday
    /// Rest days after each full rotation (3-split + 1 rest).
    private(set) var rotationRestDays = 1
    /// Rest days after a specific routine in the rotation; a routine missing here uses the default
    /// (`rotationRestDays` after the last routine, none after the others).
    private(set) var rotationRest: [UUID: Int] = [:]
    /// Workouts from this day on count toward the rotation.
    private(set) var rotationStart: Date = .distantPast
    let stickerBook: StickerBook
    /// The workout screen's unsaved state (planned rows, rest timer), kept across collapsing and relaunching.
    let draft: WorkoutDraft
    private(set) var exercises: [Exercise]
    private var exercisesByID: [String: Exercise]
    @ObservationIgnored private let repository: (any WorkoutRepository)?
    /// Last repository failure, if any (nil after the next successful save).
    private(set) var persistenceError: Error?
    /// True when the on-disk database could not be opened and everything lives in memory until quit.
    private(set) var storageIsTemporary = false

    func markStorageTemporary() { storageIsTemporary = true }

    /// What the app says, at the top of every screen, while saving is not working.
    var storageWarning: String? {
        if storageIsTemporary { return "기록을 기기에 저장하지 못하고 있어요. 앱을 끄기 전에 설정에서 백업 파일을 만들어 두세요." }
        if persistenceError != nil { return "방금 바꾼 내용을 저장하지 못했어요. 저장 공간이 부족한지 확인해 주세요." }
        return nil
    }
    /// Bumped whenever sessions, reviews or measurements change; cached results older than this are stale.
    @ObservationIgnored private var dataVersion = 0
    @ObservationIgnored private var memo: [String: (version: Int, value: Any)] = [:]

    /// Work that screens ask for on every redraw (records, trends, titles, the calendar), computed
    /// once per change of the data instead of once per frame.
    func memoized<T>(_ key: String, _ make: () -> T) -> T {
        // Read the observed data so a view using the cached value still updates when it changes.
        _ = (sessions.count, reviews.count, bodyCompositions.count)
        if let hit = memo[key], hit.version == dataVersion, let value = hit.value as? T { return value }
        let value = make()
        memo[key] = (dataVersion, value)
        return value
    }

    init(sessions: [WorkoutSession] = SampleData.sessions(),
         routines: [Routine] = SampleData.routines,
         exercises: [Exercise] = ExerciseLibrary.all,
         stickerBook: StickerBook = StickerBook(),
         reviews: [SessionReview] = [],
         bodyCompositions: [BodyComposition] = []) {
        self.stickerBook = stickerBook
        self.reviews = Dictionary(reviews.map { ($0.sessionID, $0) }, uniquingKeysWith: { _, new in new })
        self.bodyCompositions = bodyCompositions.sorted { $0.date > $1.date }
        self.sessions = sessions.sorted { $0.date > $1.date }
        self.routines = routines
        self.exercises = exercises
        self.exercisesByID = Dictionary(exercises.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.repository = nil
        self.draft = WorkoutDraft()
    }

    /// Persistent store: seeds `seedSessions`/`seedRoutines` on first run only, then restores
    /// sessions, routines and any in-progress workout from the repository. A real install starts
    /// with the starter routines and no history: sample workouts would leak into records and stickers.
    init(repository: any WorkoutRepository,
         seedSessions: [WorkoutSession] = [],
         seedRoutines: [Routine] = SampleData.routines,
         exercises: [Exercise] = ExerciseLibrary.all,
         stickerBook: StickerBook = StickerBook()) {
        self.stickerBook = stickerBook
        self.exercises = exercises
        self.exercisesByID = Dictionary(exercises.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.repository = repository
        self.draft = WorkoutDraft(defaults: .standard)
        self.sessions = []
        self.routines = []
        do {
            try repository.seedIfNeeded(sessions: seedSessions, routines: seedRoutines)
            sessions = try repository.loadCompletedSessions().sorted { $0.date > $1.date }
            routines = try repository.loadRoutines()
            activeWorkout = try repository.loadActiveWorkout()
            bodyCompositions = try repository.loadBodyCompositions()
            bodyBasics = BodyBasics.load()
            weekPlan = WeekPlanStorage.load()
            planMode = WeekPlanStorage.loadMode()
            rotationRestDays = WeekPlanStorage.loadRestDays()
            rotationRest = WeekPlanStorage.loadRestPerRoutine()
            rotationStart = WeekPlanStorage.loadRotationStart()
            reviews = Dictionary(try repository.loadReviews().map { ($0.sessionID, $0) }, uniquingKeysWith: { _, new in new })
        } catch {
            persistenceError = error
        }
        if activeWorkout == nil { draft.reset() }
    }

    func exercise(id: String) -> Exercise? { exercisesByID[id] }

    /// Adds an exercise the library does not have. It counts fully toward its one main muscle.
    @discardableResult
    func addCustomExercise(name: String, muscle: Muscle, equipment: String?) throws -> Exercise {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw WorkoutLogError.emptyExerciseName }
        guard !exercises.contains(where: { $0.displayName == trimmed }) else { throw WorkoutLogError.duplicateExerciseName }
        let gear = equipment.flatMap { $0.isEmpty ? nil : $0 }
        let exercise = Exercise(id: CustomExercises.idPrefix + UUID().uuidString.prefix(8).lowercased(), name: trimmed,
                                contributions: [MuscleContribution(muscle, 1)], isBodyweight: gear == "body weight",
                                category: CustomExercises.category(for: muscle), equipment: gear)
        register(exercise)
        if repository != nil { CustomExercises.save(exercises.filter { $0.id.hasPrefix(CustomExercises.idPrefix) }) }
        return exercise
    }

    /// Makes an exercise known here and to the analyses (a new one, or one from a backup).
    func register(_ exercise: Exercise) {
        guard exercisesByID[exercise.id] == nil else { return }
        exercises.append(exercise)
        exercisesByID[exercise.id] = exercise
        ExerciseLibrary.register(exercise)
    }

    var customExercises: [Exercise] { exercises.filter { $0.id.hasPrefix(CustomExercises.idPrefix) } }

    /// Backed by the on-disk store; previews, tests and demo data are not, and leave UserDefaults alone too.
    var isPersistent: Bool { repository != nil }

    // MARK: - Logging

    func startWorkout(exerciseIDs: [String] = [], routineName: String? = nil, now: Date = .now) throws {
        guard activeWorkout == nil else { throw WorkoutLogError.workoutAlreadyActive }
        guard exerciseIDs.allSatisfy({ exercisesByID[$0] != nil }) else { throw WorkoutLogError.unknownExercise }
        draft.reset()
        activeWorkout = ActiveWorkout(startDate: now, routineName: routineName,
                                      exerciseIDs: Self.uniqued(exerciseIDs), sets: [])
        saveActiveWorkout()
    }

    func startWorkout(from routine: Routine, now: Date = .now) throws {
        try startWorkout(exerciseIDs: routine.exerciseIDs, routineName: routine.name, now: now)
    }

    func addExercise(_ exerciseID: String) throws {
        guard var workout = activeWorkout else { throw WorkoutLogError.noActiveWorkout }
        guard exercisesByID[exerciseID] != nil else { throw WorkoutLogError.unknownExercise }
        guard !workout.exerciseIDs.contains(exerciseID) else { return }
        workout.exerciseIDs.append(exerciseID)
        activeWorkout = workout
        saveActiveWorkout()
    }

    func removeExercise(_ exerciseID: String) {
        guard var workout = activeWorkout else { return }
        draft.unpair(exerciseID)
        workout.exerciseIDs.removeAll { $0 == exerciseID }
        workout.sets.removeAll { $0.exerciseID == exerciseID }
        activeWorkout = workout
        saveActiveWorkout()
    }

    @discardableResult
    func addSet(exerciseID: String, weight: Double, reps: Int, isWarmup: Bool = false, isDrop: Bool = false,
                durationSeconds: Double? = nil, distanceKm: Double? = nil, now: Date = .now) throws -> WorkoutSet {
        guard var workout = activeWorkout else { throw WorkoutLogError.noActiveWorkout }
        guard exercisesByID[exerciseID] != nil else { throw WorkoutLogError.unknownExercise }
        guard reps > 0 else { throw WorkoutLogError.invalidReps }
        guard weight >= 0, weight.isFinite else { throw WorkoutLogError.invalidWeight }
        let set = WorkoutSet(exerciseID: exerciseID, weight: weight, reps: reps, date: now, isWarmup: isWarmup, isDrop: isDrop,
                             durationSeconds: durationSeconds.map { max($0, 0) }, distanceKm: distanceKm.map { max($0, 0) })
        // An empty workout's clock starts with its first set, not when the screen opened.
        if workout.routineName == nil, workout.sets.isEmpty, workout.pausedAt == nil { workout.startDate = now }
        if !workout.exerciseIDs.contains(exerciseID) { workout.exerciseIDs.append(exerciseID) }
        workout.sets.append(set)
        activeWorkout = workout
        saveActiveWorkout()
        return set
    }

    func removeSet(id: UUID) {
        activeWorkout?.sets.removeAll { $0.id == id }
        saveActiveWorkout()
    }

    /// How hard a logged set felt, 6...10; nil clears it.
    func setRPE(_ rpe: Double?, forSet id: UUID) {
        guard let index = activeWorkout?.sets.firstIndex(where: { $0.id == id }) else { return }
        activeWorkout?.sets[index].rpe = rpe.map { min(max($0, 6), 10) }
        saveActiveWorkout()
    }

    /// Saves the active workout as a session. A workout with no sets is discarded and returns nil.
    @discardableResult
    func finishWorkout() throws -> WorkoutSession? {
        guard let workout = activeWorkout else { throw WorkoutLogError.noActiveWorkout }
        activeWorkout = nil
        draft.reset()
        guard !workout.sets.isEmpty else {
            persist { try $0.completeActiveWorkout(with: nil) }
            return nil
        }
        let session = WorkoutSession(date: workout.startDate, sets: workout.sets)
        let previousLifetimeKg = sessions.reduce(0) { $0 + $1.volume }
        sessions.append(session)
        sessions.sort { $0.date > $1.date }
        persist { try $0.completeActiveWorkout(with: session) }
        recordCompletion(for: session, previousLifetimeKg: previousLifetimeKg)
        pendingCompletion?.routineName = workout.routineName
        // Today is done: no "time to work out" tonight.
        planDidChange()
        return session
    }

    func pauseWorkout(now: Date = .now) {
        guard activeWorkout != nil, activeWorkout?.pausedAt == nil else { return }
        activeWorkout?.pausedAt = now
        saveActiveWorkout()
    }

    func resumeWorkout(now: Date = .now) {
        guard var workout = activeWorkout, let paused = workout.pausedAt else { return }
        workout.startDate = workout.startDate.addingTimeInterval(now.timeIntervalSince(paused))
        workout.pausedAt = nil
        activeWorkout = workout
        saveActiveWorkout()
    }

    func cancelWorkout() {
        activeWorkout = nil
        draft.reset()
        saveActiveWorkout()
    }

    /// Saves corrections to a finished workout: its time and sets. Stickers stay as they were earned.
    func updateSession(_ session: WorkoutSession, now: Date = .now) throws {
        guard let index = sessions.firstIndex(where: { $0.id == session.id }) else { return }
        try validate(session, now: now)
        sessions[index] = session
        sessions.sort { $0.date > $1.date }
        persist { try $0.saveCompletedSession(session) }
        if var review = reviews[session.id], review.date != session.date {
            review.date = session.date
            reviews[session.id] = review
            persist { try $0.saveReview(review) }
        }
        planDidChange()
    }

    /// A workout written down afterwards (a day the phone stayed in the locker). It counts in every
    /// analysis, but earns no stickers: those are for finishing a workout in the app.
    @discardableResult
    func addPastSession(date: Date, sets: [WorkoutSet], now: Date = .now) throws -> WorkoutSession {
        let session = WorkoutSession(date: date, sets: sets)
        try validate(session, now: now)
        sessions.append(session)
        sessions.sort { $0.date > $1.date }
        persist { try $0.saveCompletedSession(session) }
        planDidChange()
        return session
    }

    private func validate(_ session: WorkoutSession, now: Date) throws {
        guard !session.sets.isEmpty else { throw WorkoutLogError.emptyWorkout }
        guard session.date <= now.addingTimeInterval(60) else { throw WorkoutLogError.futureWorkout }
        for set in session.sets {
            guard exercisesByID[set.exerciseID] != nil else { throw WorkoutLogError.unknownExercise }
            guard set.reps > 0 else { throw WorkoutLogError.invalidReps }
            guard set.weight >= 0, set.weight.isFinite else { throw WorkoutLogError.invalidWeight }
        }
    }

    func deleteSession(id: UUID) {
        sessions.removeAll { $0.id == id }
        reviews[id] = nil
        persist { try $0.deleteSession(id: id) }
    }

    // MARK: - Post-workout

    var ownedStickerIDs: Set<String> { memoized("ownedStickerIDs") { Set(reviews.values.flatMap(\.stickerIDs)) } }

    /// Saves the check-in for a completed session; nil records that it was skipped.
    func submitSurvey(_ survey: ConditionSurvey?, for sessionID: UUID) {
        guard let session = sessions.first(where: { $0.id == sessionID }) else { return }
        var review = reviews[sessionID] ?? SessionReview(sessionID: session.id, date: session.date)
        review.survey = survey
        reviews[sessionID] = review
        persist { try $0.saveReview(review) }
    }

    /// Saves the day sheet's one-line note; blank text clears it.
    func setMemo(_ text: String, for sessionID: UUID) {
        guard let session = sessions.first(where: { $0.id == sessionID }) else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        var review = reviews[sessionID] ?? SessionReview(sessionID: session.id, date: session.date)
        guard review.memo != (trimmed.isEmpty ? nil : trimmed) else { return }
        review.memo = trimmed.isEmpty ? nil : trimmed
        reviews[sessionID] = review
        persist { try $0.saveReview(review) }
    }

    func dismissCompletion() {
        pendingCompletion = nil
    }

    func report(for sessionID: UUID) -> WorkoutReport? {
        guard let session = sessions.first(where: { $0.id == sessionID }) else { return nil }
        return ConditionAnalyzer().report(for: session, survey: reviews[sessionID]?.survey,
                                          sessions: sessions, reviews: Array(reviews.values))
    }

    var conditionTrends: ConditionTrends {
        memoized("conditionTrends") { ConditionAnalyzer().trends(sessions: sessions, reviews: Array(reviews.values)) }
    }

    /// All-time records per exercise, with bodyweight from the latest measurement.
    var personalRecords: [String: ExerciseRecord] {
        memoized("personalRecords") {
            PersonalRecordAnalyzer(exercises: exercisesByID, bodyweightKg: latestBodyweightKg).records(for: sessions)
        }
    }

    /// Monday-first calendar used for weekly sticker totals.
    static var weekCalendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        return calendar
    }

    /// Total of the sessions in the same Mon-Sun week as `date`.
    func weekTotalKg(containing date: Date, excluding excludedID: UUID? = nil) -> Double {
        guard let week = Self.weekCalendar.dateInterval(of: .weekOfYear, for: date) else { return 0 }
        return sessions.filter { $0.id != excludedID && week.contains($0.date) }
            .reduce(0) { $0 + $1.volume }
    }

    private func recordCompletion(for session: WorkoutSession, previousLifetimeKg: Double) {
        var owned = ownedStickerIDs
        var rng = SystemRandomNumberGenerator()
        let total = session.volume
        func give(_ band: StickerBook.Band, _ value: Double) -> StickerAward? {
            let a = stickerBook.award(band, valueKg: value, owned: owned, using: &rng)
            if let a { owned.insert(a.sticker.id) }
            return a
        }
        let award = give(.session, total)
        let heaviestSet = session.sets.map(\.weight).max() ?? 0
        let liftAward = heaviestSet > 0 ? give(.lift, heaviestSet) : nil

        let previousWeek = weekTotalKg(containing: session.date, excluding: session.id)
        let week = previousWeek + total
        let weekly = stickerBook.tiersCrossed(.weekly, from: previousWeek, to: week).compactMap { _ in give(.weekly, week) }
        let lifetime = previousLifetimeKg + total
        let milestones = stickerBook.tiersCrossed(.lifetime, from: previousLifetimeKg, to: lifetime).compactMap { _ in give(.lifetime, lifetime) }

        let review = SessionReview(sessionID: session.id, date: session.date,
                                   stickerIDs: ([award, liftAward].compactMap { $0 } + weekly + milestones).map(\.sticker.id))
        reviews[session.id] = review
        persist { try $0.saveReview(review) }
        pendingCompletion = WorkoutCompletion(
            session: session, award: award, liftAward: liftAward, weeklyAwards: weekly, weekTotalKg: week, milestoneAwards: milestones,
            newRecords: PersonalRecordAnalyzer().newRecords(in: session, history: sessions.filter { $0.id != session.id }))
    }

    // MARK: - Physical level

    /// Assessment of the latest measurement; nil without one (level 1, no medal).
    var physicalAssessment: PhysicalAssessment? { bodyCompositions.first.flatMap(PhysicalScorer.assess) }
    var physicalLevel: Int { physicalAssessment?.level ?? PhysicalScorer.startingLevel }
    var earnedPhysicalGrades: [PhysicalGrade] { PhysicalScorer.earnedGrades(history: bodyCompositions) }

    func addBodyComposition(_ composition: BodyComposition) throws {
        guard composition.isPlausible else { throw WorkoutLogError.implausibleBodyComposition }
        bodyCompositions.removeAll { $0.id == composition.id }
        bodyCompositions.append(composition)
        bodyCompositions.sort { $0.date > $1.date }
        persist { try $0.saveBodyComposition(composition) }
    }

    func deleteBodyComposition(id: UUID) {
        bodyCompositions.removeAll { $0.id == id }
        persist { try $0.deleteBodyComposition(id: id) }
    }

    /// Saves (or with nil, forgets) the typed-in height, weight and age.
    func setBodyBasics(_ basics: BodyBasics?) {
        guard basics?.isPlausible ?? true else { return }
        bodyBasics = basics
        guard repository != nil else { return }
        if let basics { basics.save() } else { UserDefaults.standard.removeObject(forKey: BodyBasics.storageKey) }
    }

    /// Latest measured bodyweight, else the typed-in one.
    var latestBodyweightKg: Double? { bodyCompositions.first?.weightKg ?? bodyBasics?.weightKg }

    // MARK: - Strength & muscle map

    /// Strength level per supported lift from all-time best e1RM, using the latest measured
    /// bodyweight and sex, else the typed-in ones. Empty without either, or when sex was not given.
    var strengthAssessments: [StrengthAssessment] {
        let measured = bodyCompositions.first.map { (weightKg: $0.weightKg, sex: $0.sex) }
        let typed = bodyBasics.flatMap { b in b.sex.map { (weightKg: b.weightKg, sex: $0) } }
        guard let body = measured ?? typed else { return [] }
        let records = personalRecords
        return memoized("strengthAssessments") {
            StrengthStandards.supportedExerciseIDs.compactMap { id in
                records[id]?.bestE1RM.flatMap {
                    StrengthStandards.assess(exerciseID: id, e1RM: $0.value, bodyweightKg: body.weightKg, sex: body.sex)
                }
            }
        }
    }

    /// Best assessment per body part that has any data.
    var strengthByPart: [(part: StrengthPart, assessment: StrengthAssessment)] {
        let all = strengthAssessments
        return StrengthPart.allCases.compactMap { part in part.best(in: all).map { (part, $0) } }
    }

    /// Middle level across the body parts that have data.
    var overallStrengthLevel: StrengthLevel? { StrengthStandards.overallLevel(strengthByPart.map(\.assessment)) }

    func muscleLoads(_ window: MuscleWindow, now: Date = .now) -> [Muscle: Double] {
        MuscleLoadCalculator(exercises: exercisesByID, bodyweightKg: latestBodyweightKg)
            .load(for: sessions, in: window.interval(now: now))
    }

    // MARK: - Totals

    var lifetimeTotalKg: Double { memoized("lifetimeTotalKg") { sessions.reduce(0) { $0 + $1.volume } } }

    /// Best Mon-Sun week total so far.
    var bestWeekTotalKg: Double { memoized("bestWeekTotalKg") { computeBestWeekTotalKg() } }

    private func computeBestWeekTotalKg() -> Double {
        let calendar = Self.weekCalendar
        let byWeek = Dictionary(grouping: sessions) { calendar.dateInterval(of: .weekOfYear, for: $0.date)?.start ?? $0.date }
        return byWeek.values.map { $0.reduce(0) { $0 + $1.volume } }.max() ?? 0
    }

    // MARK: - Routines

    @discardableResult
    func addRoutine(name: String, exerciseIDs: [String]) throws -> Routine {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw WorkoutLogError.emptyRoutineName }
        guard !exerciseIDs.isEmpty else { throw WorkoutLogError.emptyRoutine }
        guard exerciseIDs.allSatisfy({ exercisesByID[$0] != nil }) else { throw WorkoutLogError.unknownExercise }
        let routine = Routine(name: trimmed, exerciseIDs: Self.uniqued(exerciseIDs))
        routines.append(routine)
        persist { try $0.saveRoutine(routine) }
        return routine
    }

    /// Renames a routine or changes its exercises; the id stays, so the week plan keeps pointing at it.
    func updateRoutine(id: UUID, name: String? = nil, exerciseIDs: [String]? = nil) throws {
        guard let current = routines.first(where: { $0.id == id }) else { return }
        let items = exerciseIDs.map { ids in ids.map { current.item(for: $0) ?? RoutineItem(exerciseID: $0) } }
        try updateRoutine(id: id, name: name, items: items)
    }

    /// Renames a routine or changes its exercises, their order and targets. The id stays, so the plan keeps pointing at it.
    func updateRoutine(id: UUID, name: String? = nil, items: [RoutineItem]?) throws {
        guard let index = routines.firstIndex(where: { $0.id == id }) else { return }
        let current = routines[index]
        let newName = (name ?? current.name).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !newName.isEmpty else { throw WorkoutLogError.emptyRoutineName }
        var seen = Set<String>()
        let list = (items ?? current.items).filter { seen.insert($0.exerciseID).inserted }
            .map { RoutineItem(exerciseID: $0.exerciseID, sets: min(max($0.sets, 1), 10), reps: min(max($0.reps, 1), 50), weightKg: $0.weightKg) }
        guard !list.isEmpty else { throw WorkoutLogError.emptyRoutine }
        guard list.allSatisfy({ exercisesByID[$0.exerciseID] != nil }) else { throw WorkoutLogError.unknownExercise }
        let updated = Routine(id: id, name: newName, items: list)
        routines[index] = updated
        persist { try $0.saveRoutine(updated) }
        if newName != current.name { planDidChange() }
    }

    /// Replaces every routine with a ready-made program and plans it: on its weekdays, or as a
    /// rotation starting today with the program's rest days after each workout.
    func applyProgram(_ program: TrainingProgram, now: Date = .now) {
        for routine in routines { persist { try $0.deleteRoutine(id: routine.id) } }
        routines = program.routines
        for routine in routines { persist { try $0.saveRoutine(routine) } }
        switch program.schedule {
        case .rotation(let rest):
            weekPlan = [:]
            planMode = .rotation
            rotationStart = Calendar.current.startOfDay(for: now)
            rotationRest = Dictionary(uniqueKeysWithValues: routines.enumerated().map { index, routine in
                (routine.id, rest.indices.contains(index) ? rest[index] : 0)
            })
            savePlan()
        case .weekdays(let days):
            planMode = .weekday
            rotationRest = [:]
            setTrainingDays(Set(days))
        }
    }

    /// Adds a program's days as new routines after the current ones; the week plan stays as it is.
    @discardableResult
    func addRoutines(from program: TrainingProgram) -> [Routine] {
        let added = program.routines
        routines.append(contentsOf: added)
        for routine in added { persist { try $0.saveRoutine(routine) } }
        return added
    }

    /// Replaces every routine with a recommended program and pins each routine to its weekday.
    func applyPlan(_ plan: ProgramPlan) {
        for routine in routines { persist { try $0.deleteRoutine(id: routine.id) } }
        routines = plan.routines
        for routine in routines { persist { try $0.saveRoutine(routine) } }
        planMode = .weekday
        rotationRest = [:]
        weekPlan = plan.weekPlan
        savePlan()
    }

    func deleteRoutine(id: UUID) {
        routines.removeAll { $0.id == id }
        weekPlan = weekPlan.filter { $0.value != id }
        rotationRest[id] = nil
        savePlan()
        persist { try $0.deleteRoutine(id: id) }
    }

    /// What a routine delete took away, so an undo right after can put all of it back.
    struct DeletedRoutine: Equatable {
        let routine: Routine
        let index: Int
        let planDays: [Int]
        let rotationRest: Int?
    }

    /// Deletes a routine at once and returns what an undo needs.
    @discardableResult
    func deleteRoutineForUndo(id: UUID) -> DeletedRoutine? {
        guard let index = routines.firstIndex(where: { $0.id == id }) else { return nil }
        let removed = DeletedRoutine(routine: routines[index], index: index,
                                     planDays: weekPlan.filter { $0.value == id }.map(\.key).sorted(),
                                     rotationRest: rotationRest[id])
        deleteRoutine(id: id)
        return removed
    }

    /// Puts back a routine deleted a moment ago: same id, same place, same plan days.
    func restoreRoutine(_ deleted: DeletedRoutine) {
        guard !routines.contains(where: { $0.id == deleted.routine.id }) else { return }
        routines.insert(deleted.routine, at: min(deleted.index, routines.count))
        for day in deleted.planDays where weekPlan[day] == nil { weekPlan[day] = deleted.routine.id }
        rotationRest[deleted.routine.id] = deleted.rotationRest
        savePlan()
        persist { try $0.saveRoutine(deleted.routine) }
    }

    // MARK: - Health

    func setHealth(_ metrics: HealthMetrics?) { health = metrics }

    /// Set once the user has connected Health, so later launches load it without asking.
    static let healthConnectedKey = "healthConnected"

    var isHealthConnected: Bool { UserDefaults.standard.bool(forKey: Self.healthConnectedKey) }

    /// Asks for Health access (first time) and loads the last two weeks.
    func loadHealth() async {
        guard HealthMetricsReader.isAvailable else { return }
        guard let metrics = try? await HealthMetricsReader().fetch() else { return }
        // Health never says whether reading was allowed; finishing the request is the "connected" signal.
        UserDefaults.standard.set(true, forKey: Self.healthConnectedKey)
        if !metrics.isEmpty { health = metrics }
    }

    /// On launch and on return to the app: fresh Watch numbers without a tap, once Health is connected.
    func refreshHealthIfConnected() async {
        guard repository != nil, isHealthConnected else { return }
        await loadHealth()
    }

    // MARK: - Week plan

    /// Assigns a routine to a weekday, or marks it as a rest day with `nil`.
    func setPlan(routineID: UUID?, weekday: Int) {
        if let routineID { weekPlan[weekday] = routineID } else { weekPlan[weekday] = nil }
        savePlan()
    }

    /// Weekdays with a routine in the weekday plan.
    var trainingDays: Set<Int> { Set(weekPlan.keys) }

    /// Training days in Monday-first order get the routines in order, repeating: 3 routines on
    /// Mon Wed Fri Sat give A B C A.
    func setTrainingDays(_ days: Set<Int>) {
        let order = [2, 3, 4, 5, 6, 7, 1].filter(days.contains)
        weekPlan = [:]
        if !routines.isEmpty {
            for (index, day) in order.enumerated() { weekPlan[day] = routines[index % routines.count].id }
        }
        savePlan()
    }

    func setPlanMode(_ mode: PlanMode, now: Date = .now) {
        if mode == .rotation, planMode != .rotation { rotationStart = Calendar.current.startOfDay(for: now) }
        planMode = mode
        savePlan()
    }

    func setRotationRestDays(_ days: Int) {
        rotationRestDays = min(max(days, 0), 6)
        savePlan()
    }

    /// Rest days after this routine in the rotation (0...6).
    func restAfter(_ routine: Routine) -> Int {
        if let days = rotationRest[routine.id] { return days }
        return routine.id == routines.last?.id ? rotationRestDays : 0
    }

    func setRestAfter(routineID: UUID, days: Int) {
        rotationRest[routineID] = min(max(days, 0), 6)
        savePlan()
    }

    /// The plan from a backup, taken over as a whole.
    func adoptPlan(_ plan: [Int: UUID], mode: PlanMode, restDays: Int, rest: [UUID: Int], start: Date) {
        let known = Set(routines.map(\.id))
        weekPlan = plan.filter { (1...7).contains($0.key) && known.contains($0.value) }
        planMode = mode
        rotationRestDays = min(max(restDays, 0), 6)
        rotationRest = rest.mapValues { min(max($0, 0), 6) }
        rotationStart = start
        savePlan()
    }

    /// Starts the rotation over from the first routine today.
    func restartRotation(now: Date = .now) {
        rotationStart = Calendar.current.startOfDay(for: now).addingTimeInterval(1)
        if sessions(on: now).isEmpty { rotationStart = Calendar.current.startOfDay(for: now) }
        savePlan()
    }

    private func savePlan() {
        if repository != nil { WeekPlanStorage.save(weekPlan, mode: planMode, restDays: rotationRestDays, rotationStart: rotationStart, restPerRoutine: rotationRest) }
        planDidChange()
    }

    /// Reminders name the planned routine, so they are rebuilt whenever the plan or its routines change.
    func planDidChange() {
        if repository != nil { WorkoutReminder.refresh(store: self) }
    }

    // MARK: - Erase

    /// Settings > 모든 데이터 지우기: back to a first launch, with the starter routines and nothing else.
    /// Profile, notes and other preferences in UserDefaults are cleared by `AppReset`.
    func eraseAllData() {
        if activeWorkout != nil { cancelWorkout() }
        for session in sessions { persist { try $0.deleteSession(id: session.id) } }
        for composition in bodyCompositions { persist { try $0.deleteBodyComposition(id: composition.id) } }
        for routine in routines { persist { try $0.deleteRoutine(id: routine.id) } }
        sessions = []
        reviews = [:]
        bodyCompositions = []
        setBodyBasics(nil)
        health = nil
        routines = SampleData.routines
        for routine in routines { persist { try $0.saveRoutine(routine) } }
        weekPlan = [:]
        planMode = .weekday
        rotationRestDays = 1
        rotationRest = [:]
        rotationStart = .distantPast
        exercises.removeAll { $0.id.hasPrefix(CustomExercises.idPrefix) }
        exercisesByID = exercisesByID.filter { !$0.key.hasPrefix(CustomExercises.idPrefix) }
        draft.reset()
        savePlan()
    }

    // MARK: - Restore

    /// Adds a completed session from a backup (see `restore(_:)`).
    func insertRestored(_ session: WorkoutSession) {
        guard !sessions.contains(where: { $0.id == session.id }) else { return }
        sessions.append(session)
        sessions.sort { $0.date > $1.date }
        persist { try $0.saveCompletedSession(session) }
    }

    func insertRestored(_ review: SessionReview) {
        reviews[review.sessionID] = review
        persist { try $0.saveReview(review) }
    }

    func insertRestored(_ routine: Routine) {
        guard !routines.contains(where: { $0.id == routine.id }) else { return }
        routines.append(routine)
        persist { try $0.saveRoutine(routine) }
    }

    // MARK: - Persistence

    private func saveActiveWorkout() {
        let workout = activeWorkout
        persist { try $0.saveActiveWorkout(workout) }
    }

    private func persist(_ operation: (any WorkoutRepository) throws -> Void) {
        guard let repository else { return }
        do {
            try operation(repository)
            persistenceError = nil
        } catch {
            persistenceError = error
        }
    }

    // MARK: - Helpers

    /// Groups sets by exercise, preserving first-appearance order.
    nonisolated static func groupedByExercise(_ sets: [WorkoutSet]) -> [(exerciseID: String, sets: [WorkoutSet])] {
        var order: [String] = []
        var groups: [String: [WorkoutSet]] = [:]
        for set in sets {
            if groups[set.exerciseID] == nil { order.append(set.exerciseID) }
            groups[set.exerciseID, default: []].append(set)
        }
        return order.map { (exerciseID: $0, sets: groups[$0] ?? []) }
    }

    private static func uniqued(_ ids: [String]) -> [String] {
        var seen = Set<String>()
        return ids.filter { seen.insert($0).inserted }
    }
}

enum PlanMode: String, CaseIterable, Sendable {
    case weekday, rotation
}

/// The weekly plan lives in UserDefaults: it is a small preference, not workout history.
enum WeekPlanStorage {
    private static let planKey = "weekPlan", modeKey = "planMode", restKey = "rotationRestDays", restPerKey = "rotationRestPerRoutine", startKey = "rotationStart"

    static func load() -> [Int: UUID] {
        guard let raw = UserDefaults.standard.dictionary(forKey: planKey) as? [String: String] else { return [:] }
        return raw.reduce(into: [:]) { result, pair in
            if let day = Int(pair.key), let id = UUID(uuidString: pair.value) { result[day] = id }
        }
    }

    static func loadMode() -> PlanMode { PlanMode(rawValue: UserDefaults.standard.string(forKey: modeKey) ?? "") ?? .weekday }

    static func loadRestDays() -> Int {
        UserDefaults.standard.object(forKey: restKey) == nil ? 1 : UserDefaults.standard.integer(forKey: restKey)
    }

    static func loadRestPerRoutine() -> [UUID: Int] {
        guard let raw = UserDefaults.standard.dictionary(forKey: restPerKey) as? [String: Int] else { return [:] }
        return raw.reduce(into: [:]) { result, pair in if let id = UUID(uuidString: pair.key) { result[id] = pair.value } }
    }

    static func loadRotationStart() -> Date {
        (UserDefaults.standard.object(forKey: startKey) as? Date) ?? .distantPast
    }

    static func save(_ plan: [Int: UUID], mode: PlanMode, restDays: Int, rotationStart: Date, restPerRoutine: [UUID: Int] = [:]) {
        UserDefaults.standard.set(plan.reduce(into: [String: String]()) { $0[String($1.key)] = $1.value.uuidString }, forKey: planKey)
        UserDefaults.standard.set(mode.rawValue, forKey: modeKey)
        UserDefaults.standard.set(restDays, forKey: restKey)
        UserDefaults.standard.set(restPerRoutine.reduce(into: [String: Int]()) { $0[$1.key.uuidString] = $1.value }, forKey: restPerKey)
        UserDefaults.standard.set(rotationStart, forKey: startKey)
    }
}
