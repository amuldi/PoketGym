import Foundation

/// Everything the user made, in one file: workouts, routines, check-ins with stickers, and body
/// measurements. Exercises are not included (they are code-defined and referenced by id).
struct AppBackup: Codable, Sendable {
    static let currentVersion = 1

    var version = AppBackup.currentVersion
    var createdAt: Date
    var sessions: [WorkoutSession]
    var routines: [Routine]
    var reviews: [SessionReview]
    var bodyCompositions: [BodyComposition]
    /// Plan and settings. Added later in version 1; older files decode it as nil.
    var preferences: BackupPreferences?
    /// Exercises the user made; sets refer to them by id. Added later, nil in older files.
    var customExercises: [Exercise]?

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    static func decode(_ data: Data) throws -> AppBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let backup = try decoder.decode(AppBackup.self, from: data)
        guard backup.version <= currentVersion else { throw BackupError.newerVersion }
        return backup
    }
}

/// What a new phone needs besides the history to feel like the old one.
struct BackupPreferences: Codable, Sendable, Equatable {
    /// Weekday (1 = Sunday) -> routine id.
    var weekPlan: [Int: UUID] = [:]
    var planMode: String = PlanMode.weekday.rawValue
    var rotationRestDays = 1
    var rotationRest: [UUID: Int] = [:]
    var rotationStart: Date?
    var pinnedRoutineIDs: [UUID] = []
    /// Exercise id -> pinned note.
    var exerciseNotes: [String: String] = [:]
    var profileName: String?
    var weightUnit: String?
    var restSeconds: Int?
}

enum BackupError: LocalizedError {
    case newerVersion

    var errorDescription: String? {
        switch self {
        case .newerVersion: "앱을 업데이트한 뒤 다시 복원해 주세요. 더 새 버전에서 만든 백업이에요."
        }
    }
}

/// What a restore added; anything already here is kept as it is.
struct RestoreSummary: Equatable, Sendable {
    var sessions = 0
    var routines = 0
    var measurements = 0
    /// The week plan, notes or settings were taken over from the backup.
    var settings = false

    var isEmpty: Bool { sessions + routines + measurements == 0 && !settings }

    var message: String {
        if isEmpty { return "새로 더할 기록이 없어요. 이미 모두 들어 있어요." }
        var parts = [(sessions, "운동 \(sessions)개"), (routines, "루틴 \(routines)개"), (measurements, "체성분 \(measurements)개")]
            .filter { $0.0 > 0 }.map(\.1)
        if settings { parts.append("계획과 설정") }
        return parts.joined(separator: ", ") + "을 복원했어요"
    }
}

extension WorkoutStore {
    func makeBackup(now: Date = .now, defaults: UserDefaults = .standard) -> AppBackup {
        AppBackup(createdAt: now, sessions: sessions, routines: routines,
                  reviews: Array(reviews.values).sorted { $0.date < $1.date }, bodyCompositions: bodyCompositions,
                  preferences: currentPreferences(defaults: defaults), customExercises: customExercises)
    }

    func currentPreferences(defaults: UserDefaults = .standard) -> BackupPreferences {
        var notes: [String: String] = [:]
        for exercise in exercises { if let note = ExerciseNotes.note(for: exercise.id, defaults: defaults) { notes[exercise.id] = note } }
        return BackupPreferences(
            weekPlan: weekPlan, planMode: planMode.rawValue, rotationRestDays: rotationRestDays, rotationRest: rotationRest,
            rotationStart: rotationStart == .distantPast ? nil : rotationStart,
            pinnedRoutineIDs: (defaults.string(forKey: "pinnedRoutines") ?? "").split(separator: ",").compactMap { UUID(uuidString: String($0)) },
            exerciseNotes: notes, profileName: defaults.string(forKey: "profileName"),
            weightUnit: defaults.string(forKey: WeightUnit.storageKey),
            restSeconds: defaults.object(forKey: "restSeconds") as? Int)
    }

    /// Takes over the plan and settings this device has not set yet. Routines are matched by id, or
    /// by name when the device already had a routine of that name. Returns whether anything changed.
    func restorePreferences(_ prefs: BackupPreferences, backupRoutines: [Routine], defaults: UserDefaults = .standard) -> Bool {
        var changed = false
        var routineID: [UUID: UUID] = [:]
        for routine in backupRoutines {
            if let local = routines.first(where: { $0.id == routine.id }) ?? routines.first(where: { $0.name == routine.name }) {
                routineID[routine.id] = local.id
            }
        }
        if !hasWeekPlan {
            let plan = prefs.weekPlan.compactMapValues { routineID[$0] }
            let mode = PlanMode(rawValue: prefs.planMode) ?? .weekday
            if !plan.isEmpty || mode == .rotation {
                adoptPlan(plan, mode: mode, restDays: prefs.rotationRestDays,
                          rest: Dictionary(prefs.rotationRest.compactMap { key, days in routineID[key].map { ($0, days) } }, uniquingKeysWith: { a, _ in a }),
                          start: prefs.rotationStart ?? .distantPast)
                changed = true
            }
        }
        let pinned = Set((defaults.string(forKey: "pinnedRoutines") ?? "").split(separator: ",").map(String.init))
        let merged = pinned.union(prefs.pinnedRoutineIDs.compactMap { routineID[$0]?.uuidString })
        if merged != pinned { defaults.set(merged.sorted().joined(separator: ","), forKey: "pinnedRoutines"); changed = true }
        for (id, note) in prefs.exerciseNotes where exercise(id: id) != nil && ExerciseNotes.note(for: id, defaults: defaults) == nil {
            ExerciseNotes.set(note, for: id, defaults: defaults)
            changed = true
        }
        if let unit = prefs.weightUnit, defaults.object(forKey: WeightUnit.storageKey) == nil { defaults.set(unit, forKey: WeightUnit.storageKey); changed = true }
        if let rest = prefs.restSeconds, defaults.object(forKey: "restSeconds") == nil { defaults.set(rest, forKey: "restSeconds"); changed = true }
        return changed
    }

    /// Adds what the backup has and this device does not, matched by id. Nothing here is replaced
    /// or deleted, so restoring the same file twice changes nothing the second time.
    @discardableResult
    func restore(_ backup: AppBackup) -> RestoreSummary {
        var summary = RestoreSummary()
        let customBefore = customExercises.count
        for exercise in backup.customExercises ?? [] where exercise.id.hasPrefix(CustomExercises.idPrefix) { register(exercise) }
        if isPersistent, customExercises.count != customBefore { CustomExercises.save(customExercises) }
        let known = Set(exercises.map(\.id))
        let sessionIDs = Set(sessions.map(\.id))
        for session in backup.sessions where !sessionIDs.contains(session.id) {
            // Sets of exercises this version does not know would break the analysis; leave them out.
            let sets = session.sets.filter { known.contains($0.exerciseID) }
            guard !sets.isEmpty else { continue }
            insertRestored(WorkoutSession(id: session.id, date: session.date, sets: sets))
            summary.sessions += 1
        }
        for review in backup.reviews where reviews[review.sessionID] == nil && sessions.contains(where: { $0.id == review.sessionID }) {
            insertRestored(review)
        }
        let routineIDs = Set(routines.map(\.id)), routineNames = Set(routines.map(\.name))
        for routine in backup.routines where !routineIDs.contains(routine.id) && !routineNames.contains(routine.name) {
            insertRestored(routine)
            summary.routines += 1
        }
        let measurementIDs = Set(bodyCompositions.map(\.id))
        for composition in backup.bodyCompositions where !measurementIDs.contains(composition.id) {
            if (try? addBodyComposition(composition)) != nil { summary.measurements += 1 }
        }
        if let prefs = backup.preferences {
            summary.settings = restorePreferences(prefs, backupRoutines: backup.routines)
        }
        return summary
    }

    /// Every logged set as CSV, oldest first, weights in kg: easy to open in Numbers or Excel.
    func setsCSV() -> String {
        let iso = ISO8601DateFormatter()
        var rows = ["date,exercise_id,exercise,weight_kg,reps,warmup,rpe,drop,minutes,km"]
        for session in sessions.sorted(by: { $0.date < $1.date }) {
            for set in session.sets {
                let name = (exercise(id: set.exerciseID)?.displayName ?? set.exerciseID).replacingOccurrences(of: "\"", with: "\"\"")
                let weight = set.weight.formatted(.number.precision(.fractionLength(0...2)).grouping(.never).locale(Locale(identifier: "en_US_POSIX")))
                let minutes = set.durationSeconds.map { String($0 / 60) } ?? "", km = set.distanceKm.map { String($0) } ?? ""
                rows.append("\(iso.string(from: set.date)),\(set.exerciseID),\"\(name)\",\(weight),\(set.reps),\(set.isWarmup ? 1 : 0),\(set.rpe.map { String($0) } ?? ""),\(set.isDrop ? 1 : 0),\(minutes),\(km)")
            }
        }
        return rows.joined(separator: "\n") + "\n"
    }
}
