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

    var isEmpty: Bool { sessions + routines + measurements == 0 }

    var message: String {
        if isEmpty { return "새로 더할 기록이 없어요. 이미 모두 들어 있어요." }
        let parts = [(sessions, "운동 \(sessions)개"), (routines, "루틴 \(routines)개"), (measurements, "체성분 \(measurements)개")]
            .filter { $0.0 > 0 }.map(\.1)
        return parts.joined(separator: ", ") + "를 복원했어요"
    }
}

extension WorkoutStore {
    func makeBackup(now: Date = .now) -> AppBackup {
        AppBackup(createdAt: now, sessions: sessions, routines: routines,
                  reviews: Array(reviews.values).sorted { $0.date < $1.date }, bodyCompositions: bodyCompositions)
    }

    /// Adds what the backup has and this device does not, matched by id. Nothing here is replaced
    /// or deleted, so restoring the same file twice changes nothing the second time.
    @discardableResult
    func restore(_ backup: AppBackup) -> RestoreSummary {
        var summary = RestoreSummary()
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
            try? addBodyComposition(composition)
            summary.measurements += 1
        }
        return summary
    }

    /// Every logged set as CSV, oldest first, weights in kg: easy to open in Numbers or Excel.
    func setsCSV() -> String {
        let iso = ISO8601DateFormatter()
        var rows = ["date,exercise_id,exercise,weight_kg,reps,warmup,rpe"]
        for session in sessions.sorted(by: { $0.date < $1.date }) {
            for set in session.sets {
                let name = (exercise(id: set.exerciseID)?.displayName ?? set.exerciseID).replacingOccurrences(of: "\"", with: "\"\"")
                let weight = set.weight.formatted(.number.precision(.fractionLength(0...2)).grouping(.never).locale(Locale(identifier: "en_US_POSIX")))
                rows.append("\(iso.string(from: set.date)),\(set.exerciseID),\"\(name)\",\(weight),\(set.reps),\(set.isWarmup ? 1 : 0),\(set.rpe.map { String($0) } ?? "")")
            }
        }
        return rows.joined(separator: "\n") + "\n"
    }
}
