import Foundation

/// Estimated one-rep max (e1RM). Formula estimates, less reliable as reps grow.
enum OneRepMax {
    /// Sets above this rep count are not used for e1RM.
    static let maxReliableReps = 12

    /// Epley: `w x (1 + reps / 30)`; a single rep returns `w` itself.
    static func epley(weight: Double, reps: Int) -> Double? {
        guard weight > 0, (1...maxReliableReps).contains(reps) else { return nil }
        return reps == 1 ? weight : weight * (1 + Double(reps) / 30)
    }
}

/// Best performances for one exercise.
struct ExerciseRecord: Sendable, Equatable {
    struct Entry: Sendable, Equatable {
        let value: Double
        let set: WorkoutSet
    }

    let exerciseID: String
    /// Highest e1RM (Epley), using bodyweight + added load for bodyweight exercises when known.
    var bestE1RM: Entry?
    /// Heaviest logged `weight` (any reps).
    var heaviestWeight: Entry?
    /// Highest single-set `weight x reps`.
    var bestSetVolume: Entry?
}

/// A record broken by a set in the session being checked.
struct NewRecord: Sendable, Equatable, Identifiable {
    enum Kind: String, CaseIterable, Sendable {
        case e1RM, heaviestWeight, setVolume

        var displayName: String {
            switch self {
            case .e1RM: "추정 1RM"
            case .heaviestWeight: "최고 중량"
            case .setVolume: "세트 볼륨"
            }
        }
    }

    let exerciseID: String
    let kind: Kind
    let previous: Double?
    let current: Double
    let set: WorkoutSet

    var id: String { "\(exerciseID)-\(kind.rawValue)" }
}

struct PersonalRecordAnalyzer: Sendable {
    let exercises: [String: Exercise]
    let bodyweightKg: Double?

    init(exercises: [String: Exercise] = ExerciseLibrary.byID, bodyweightKg: Double? = nil) {
        self.exercises = exercises
        self.bodyweightKg = bodyweightKg
    }

    func e1RM(of set: WorkoutSet) -> Double? {
        e1RM(of: set, using: MuscleLoadCalculator(exercises: exercises, bodyweightKg: bodyweightKg))
    }

    /// One calculator for a whole run of sets; building it per set made a two-year history take 20 ms.
    private func e1RM(of set: WorkoutSet, using calculator: MuscleLoadCalculator) -> Double? {
        OneRepMax.epley(weight: calculator.effectiveMass(of: set), reps: set.reps)
    }

    /// Per-exercise bests. Ties keep the earliest set.
    func records(for sets: [WorkoutSet]) -> [String: ExerciseRecord] {
        var result: [String: ExerciseRecord] = [:]
        let calculator = MuscleLoadCalculator(exercises: exercises, bodyweightKg: bodyweightKg)
        for set in Self.oldestFirst(sets) where exercises[set.exerciseID] != nil {
            var r = result[set.exerciseID] ?? ExerciseRecord(exerciseID: set.exerciseID)
            if let e = e1RM(of: set, using: calculator), e > (r.bestE1RM?.value ?? 0) { r.bestE1RM = .init(value: e, set: set) }
            if set.weight > 0, set.reps > 0, set.weight > (r.heaviestWeight?.value ?? 0) {
                r.heaviestWeight = .init(value: set.weight, set: set)
            }
            if set.volume > (r.bestSetVolume?.value ?? 0) { r.bestSetVolume = .init(value: set.volume, set: set) }
            result[set.exerciseID] = r
        }
        return result
    }

    func records(for sessions: [WorkoutSession]) -> [String: ExerciseRecord] {
        // Oldest session first puts the sets in date order already, so `records(for:)` need not sort them.
        records(for: sessions.sorted { $0.date < $1.date }.flatMap(\.sets))
    }

    /// The sets by date, oldest first. Sorting thousands of these structs took 20+ ms, so the order is
    /// only fixed when a single pass finds it wrong.
    private static func oldestFirst(_ sets: [WorkoutSet]) -> [WorkoutSet] {
        var previous = Date.distantPast
        for set in sets {
            if set.date < previous { return sets.sorted { $0.date < $1.date } }
            previous = set.date
        }
        return sets
    }

    /// Records in `session` that beat everything in `history` (sessions dated before it).
    /// First-ever performances of an exercise count as records with `previous == nil`.
    func newRecords(in session: WorkoutSession, history: [WorkoutSession]) -> [NewRecord] {
        let before = records(for: history.filter { $0.id != session.id && $0.date < session.date })
        let now = records(for: session.sets)
        var result: [NewRecord] = []
        for id in now.keys.sorted() {
            guard let cur = now[id] else { continue }
            let prev = before[id]
            func check(_ kind: NewRecord.Kind, _ c: ExerciseRecord.Entry?, _ p: ExerciseRecord.Entry?) {
                guard let c, c.value > (p?.value ?? 0) else { return }
                result.append(NewRecord(exerciseID: id, kind: kind, previous: p?.value, current: c.value, set: c.set))
            }
            check(.e1RM, cur.bestE1RM, prev?.bestE1RM)
            check(.heaviestWeight, cur.heaviestWeight, prev?.heaviestWeight)
            check(.setVolume, cur.bestSetVolume, prev?.bestSetVolume)
        }
        return result
    }
}
