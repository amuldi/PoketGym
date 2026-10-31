import Foundation
import SwiftData

@MainActor
final class SwiftDataWorkoutRepository: WorkoutRepository {
    static let schema = Schema([SessionRecord.self, SetRecord.self, RoutineRecord.self, ReviewRecord.self, BodyCompositionRecord.self, StoreMetadata.self])

    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }

    init(container: ModelContainer) {
        self.container = container
    }

    /// `url == nil` uses SwiftData's default on-disk location; `inMemory` is for tests.
    static func makeContainer(inMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
        let config: ModelConfiguration
        if let url {
            config = ModelConfiguration(schema: schema, url: url)
        } else {
            config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        }
        return try ModelContainer(for: schema, configurations: config)
    }

    // MARK: - Load

    func loadCompletedSessions() throws -> [WorkoutSession] {
        let descriptor = FetchDescriptor<SessionRecord>(
            predicate: #Predicate { $0.isCompleted },
            sortBy: [SortDescriptor(\.date, order: .reverse)])
        return try context.fetch(descriptor).map(Self.session)
    }

    func loadActiveWorkout() throws -> ActiveWorkout? {
        let descriptor = FetchDescriptor<SessionRecord>(predicate: #Predicate { !$0.isCompleted })
        guard let record = try context.fetch(descriptor).first else { return nil }
        return ActiveWorkout(startDate: record.date,
                             pausedAt: record.pausedAt,
                             routineName: record.routineName,
                             exerciseIDs: record.exerciseIDs,
                             sets: Self.domainSets(record))
    }

    func loadRoutines() throws -> [Routine] {
        let descriptor = FetchDescriptor<RoutineRecord>(sortBy: [SortDescriptor(\.sortIndex)])
        return try context.fetch(descriptor).map { record in
            Routine(id: record.id, name: record.name, items: record.exerciseIDs.enumerated().map { i, id in
                RoutineItem(exerciseID: id,
                            sets: record.setCounts.indices.contains(i) ? record.setCounts[i] : RoutineItem.defaultSets,
                            reps: record.repCounts.indices.contains(i) ? record.repCounts[i] : RoutineItem.defaultReps,
                            weightKg: record.targetWeights.indices.contains(i) && record.targetWeights[i] >= 0 ? record.targetWeights[i] : nil)
            })
        }
    }

    func loadReviews() throws -> [SessionReview] {
        try context.fetch(FetchDescriptor<ReviewRecord>(sortBy: [SortDescriptor(\.date)])).map { r in
            var survey: ConditionSurvey?
            if let effort = r.effort, let fatigue = r.fatigue, let condition = r.condition, let sleep = r.sleep {
                survey = ConditionSurvey(effort: effort, fatigue: fatigue, condition: condition, sleep: sleep)
            }
            return SessionReview(sessionID: r.sessionID, date: r.date, survey: survey, stickerIDs: r.stickerIDs, memo: r.memo)
        }
    }

    func loadBodyCompositions() throws -> [BodyComposition] {
        try context.fetch(FetchDescriptor<BodyCompositionRecord>(sortBy: [SortDescriptor(\.date, order: .reverse)])).compactMap { r in
            guard let sex = BiologicalSex(rawValue: r.sex), let source = BodyComposition.Source(rawValue: r.source) else { return nil }
            return BodyComposition(id: r.id, date: r.date, sex: sex, heightCm: r.heightCm, weightKg: r.weightKg,
                                   bodyFatPercent: r.bodyFatPercent, skeletalMuscleKg: r.skeletalMuscleKg, source: source)
        }
    }

    // MARK: - Write

    func saveBodyComposition(_ composition: BodyComposition) throws {
        try deleteBodyCompositionRecords(id: composition.id)
        context.insert(BodyCompositionRecord(composition))
        try context.save()
    }

    func deleteBodyComposition(id: UUID) throws {
        try deleteBodyCompositionRecords(id: id)
        try context.save()
    }

    private func deleteBodyCompositionRecords(id: UUID) throws {
        try context.fetch(FetchDescriptor<BodyCompositionRecord>(predicate: #Predicate { $0.id == id })).forEach(context.delete)
    }

    func saveReview(_ review: SessionReview) throws {
        let id = review.sessionID
        let record = try context.fetch(FetchDescriptor<ReviewRecord>(predicate: #Predicate { $0.sessionID == id })).first
            ?? {
                let r = ReviewRecord(sessionID: id, date: review.date, stickerIDs: [])
                context.insert(r)
                return r
            }()
        record.date = review.date
        record.stickerIDs = review.stickerIDs
        record.effort = review.survey?.effort
        record.fatigue = review.survey?.fatigue
        record.condition = review.survey?.condition
        record.sleep = review.survey?.sleep
        record.memo = review.memo
        try context.save()
    }

    /// Updates the in-progress record in place: a logged set adds one row instead of rewriting the
    /// whole workout, which kept getting slower as a long session grew.
    func saveActiveWorkout(_ workout: ActiveWorkout?) throws {
        let active = try context.fetch(FetchDescriptor<SessionRecord>(predicate: #Predicate { !$0.isCompleted }))
        guard let workout else {
            active.forEach(context.delete)
            try context.save()
            return
        }
        let record: SessionRecord
        if let first = active.first {
            record = first
            active.dropFirst().forEach(context.delete)
        } else {
            record = SessionRecord(id: UUID(), date: workout.startDate, isCompleted: false,
                                   routineName: workout.routineName, exerciseIDs: workout.exerciseIDs)
            context.insert(record)
        }
        record.date = workout.startDate
        record.routineName = workout.routineName
        record.exerciseIDs = workout.exerciseIDs
        record.pausedAt = workout.pausedAt
        let keep = Set(workout.sets.map(\.id))
        let gone = record.sets.filter { !keep.contains($0.id) }
        record.sets.removeAll { !keep.contains($0.id) }
        gone.forEach(context.delete)
        let existing = Dictionary(record.sets.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for (index, set) in workout.sets.enumerated() {
            if let row = existing[set.id] {
                row.order = index
                row.weight = set.weight
                row.reps = set.reps
                row.isWarmup = set.isWarmup
                row.rpe = set.rpe
                row.copyExtras(from: set)
            } else {
                let row = SetRecord(id: set.id, exerciseID: set.exerciseID, weight: set.weight, reps: set.reps, date: set.date, order: index)
                row.isWarmup = set.isWarmup
                row.rpe = set.rpe
                row.copyExtras(from: set)
                context.insert(row)
                record.sets.append(row)
            }
        }
        try context.save()
    }

    func completeActiveWorkout(with session: WorkoutSession?) throws {
        try deleteActiveRecords()
        if let session {
            try deleteSessionRecords(id: session.id)
            insertSession(id: session.id, date: session.date, isCompleted: true,
                          routineName: nil,
                          exerciseIDs: Self.orderedUnique(session.sets.map(\.exerciseID)),
                          sets: session.sets)
        }
        try context.save()
    }

    func saveCompletedSession(_ session: WorkoutSession) throws {
        try deleteSessionRecords(id: session.id)
        insertSession(id: session.id, date: session.date, isCompleted: true, routineName: nil,
                      exerciseIDs: Self.orderedUnique(session.sets.map(\.exerciseID)), sets: session.sets)
        try context.save()
    }

    func deleteSession(id: UUID) throws {
        try deleteSessionRecords(id: id)
        try context.fetch(FetchDescriptor<ReviewRecord>(predicate: #Predicate { $0.sessionID == id })).forEach(context.delete)
        try context.save()
    }

    func saveRoutine(_ routine: Routine) throws {
        let id = routine.id
        let existing = try context.fetch(FetchDescriptor<RoutineRecord>(predicate: #Predicate { $0.id == id })).first
        if let existing {
            existing.name = routine.name
            existing.exerciseIDs = routine.exerciseIDs
            existing.setCounts = routine.items.map(\.sets)
            existing.repCounts = routine.items.map(\.reps)
            existing.targetWeights = Self.targetWeights(routine)
        } else {
            let all = try context.fetch(FetchDescriptor<RoutineRecord>())
            let next = (all.map(\.sortIndex).max() ?? -1) + 1
            let record = RoutineRecord(id: id, name: routine.name, exerciseIDs: routine.exerciseIDs, sortIndex: next,
                                       setCounts: routine.items.map(\.sets), repCounts: routine.items.map(\.reps))
            record.targetWeights = Self.targetWeights(routine)
            context.insert(record)
        }
        try context.save()
    }

    func deleteRoutine(id: UUID) throws {
        let records = try context.fetch(FetchDescriptor<RoutineRecord>(predicate: #Predicate { $0.id == id }))
        records.forEach(context.delete)
        try context.save()
    }

    @discardableResult
    func seedIfNeeded(sessions: [WorkoutSession], routines: [Routine]) throws -> Bool {
        let metadata = try context.fetch(FetchDescriptor<StoreMetadata>())
        if metadata.contains(where: \.seeded) { return false }
        for session in sessions {
            insertSession(id: session.id, date: session.date, isCompleted: true, routineName: nil,
                          exerciseIDs: Self.orderedUnique(session.sets.map(\.exerciseID)), sets: session.sets)
        }
        for (index, routine) in routines.enumerated() {
            context.insert(RoutineRecord(id: routine.id, name: routine.name, exerciseIDs: routine.exerciseIDs, sortIndex: index,
                                         setCounts: routine.items.map(\.sets), repCounts: routine.items.map(\.reps)))
        }
        context.insert(StoreMetadata(seeded: true))
        try context.save()
        return true
    }

    // MARK: - Helpers

    private func insertSession(id: UUID, date: Date, isCompleted: Bool, routineName: String?,
                               exerciseIDs: [String], sets: [WorkoutSet]) {
        let record = SessionRecord(id: id, date: date, isCompleted: isCompleted,
                                   routineName: routineName, exerciseIDs: exerciseIDs)
        context.insert(record)
        for (index, set) in sets.enumerated() {
            let setRecord = SetRecord(id: set.id, exerciseID: set.exerciseID, weight: set.weight,
                                      reps: set.reps, date: set.date, order: index)
            setRecord.isWarmup = set.isWarmup
            setRecord.rpe = set.rpe
            setRecord.copyExtras(from: set)
            context.insert(setRecord)
            record.sets.append(setRecord)
        }
    }

    private func deleteActiveRecords() throws {
        let records = try context.fetch(FetchDescriptor<SessionRecord>(predicate: #Predicate { !$0.isCompleted }))
        records.forEach(context.delete)
    }

    private func deleteSessionRecords(id: UUID) throws {
        let records = try context.fetch(FetchDescriptor<SessionRecord>(predicate: #Predicate { $0.id == id }))
        records.forEach(context.delete)
    }

    private static func domainSets(_ record: SessionRecord) -> [WorkoutSet] {
        record.sets.sorted { $0.order < $1.order }.map {
            WorkoutSet(id: $0.id, exerciseID: $0.exerciseID, weight: $0.weight, reps: $0.reps, date: $0.date,
                       isWarmup: $0.isWarmup, rpe: $0.rpe, isDrop: $0.isDrop,
                       durationSeconds: $0.durationSeconds, distanceKm: $0.distanceKm)
        }
    }

    private static func session(_ record: SessionRecord) -> WorkoutSession {
        WorkoutSession(id: record.id, date: record.date, sets: domainSets(record))
    }

    private static func targetWeights(_ routine: Routine) -> [Double] { routine.items.map { $0.weightKg ?? -1 } }

    private static func orderedUnique(_ ids: [String]) -> [String] {
        var seen = Set<String>()
        return ids.filter { seen.insert($0).inserted }
    }
}

private extension SetRecord {
    /// Fields added after warm-ups and RPE.
    func copyExtras(from set: WorkoutSet) {
        isDrop = set.isDrop
        durationSeconds = set.durationSeconds
        distanceKm = set.distanceKm
    }
}
