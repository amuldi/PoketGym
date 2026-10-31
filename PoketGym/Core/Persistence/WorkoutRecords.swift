import Foundation
import SwiftData

// SwiftData persistence models. Only the repository touches these;
// the rest of the app (and Analytics) works with the plain domain structs.
// Exercises are not persisted: sets store an `exerciseID` into the code-defined library,
// so changes to `Exercise` (e.g. `isBodyweight`) never affect stored data.

@Model
final class SessionRecord {
    @Attribute(.unique) var id: UUID
    var date: Date
    /// false = the single in-progress (active) workout.
    var isCompleted: Bool
    var routineName: String?
    var exerciseIDs: [String]
    /// Set while the in-progress workout is paused. Added later; older stores read nil.
    var pausedAt: Date?
    @Relationship(deleteRule: .cascade, inverse: \SetRecord.session)
    var sets: [SetRecord] = []

    init(id: UUID, date: Date, isCompleted: Bool, routineName: String?, exerciseIDs: [String]) {
        self.id = id
        self.date = date
        self.isCompleted = isCompleted
        self.routineName = routineName
        self.exerciseIDs = exerciseIDs
    }
}

@Model
final class SetRecord {
    @Attribute(.unique) var id: UUID
    var exerciseID: String
    var weight: Double
    var reps: Int
    var date: Date
    /// Position within the session (relationship order is not guaranteed).
    var order: Int
    /// Added later; stores saved before default to a working set without RPE.
    var isWarmup: Bool = false
    var rpe: Double?
    /// Added later still: drop sets and cardio time/distance. Older stores read false and nil.
    var isDrop: Bool = false
    var durationSeconds: Double?
    var distanceKm: Double?
    var session: SessionRecord?

    init(id: UUID, exerciseID: String, weight: Double, reps: Int, date: Date, order: Int) {
        self.id = id
        self.exerciseID = exerciseID
        self.weight = weight
        self.reps = reps
        self.date = date
        self.order = order
    }
}

@Model
final class RoutineRecord {
    @Attribute(.unique) var id: UUID
    var name: String
    var exerciseIDs: [String]
    var sortIndex: Int
    /// Target sets and reps, parallel to `exerciseIDs`. Empty in routines saved before targets existed.
    var setCounts: [Int] = []
    var repCounts: [Int] = []
    /// Target weights in kg, parallel to `exerciseIDs`; -1 = none. Empty before targets had weights.
    var targetWeights: [Double] = []

    init(id: UUID, name: String, exerciseIDs: [String], sortIndex: Int, setCounts: [Int] = [], repCounts: [Int] = []) {
        self.id = id
        self.name = name
        self.exerciseIDs = exerciseIDs
        self.sortIndex = sortIndex
        self.setCounts = setCounts
        self.repCounts = repCounts
    }
}

/// Post-workout check-in and stickers for one completed session. Survey fields are all set or all nil.
@Model
final class ReviewRecord {
    @Attribute(.unique) var sessionID: UUID
    var date: Date
    var effort: Int?
    var fatigue: Int?
    var condition: Int?
    var sleep: Int?
    var stickerIDs: [String]
    var memo: String?

    init(sessionID: UUID, date: Date, stickerIDs: [String]) {
        self.sessionID = sessionID
        self.date = date
        self.stickerIDs = stickerIDs
    }
}

@Model
final class BodyCompositionRecord {
    @Attribute(.unique) var id: UUID
    var date: Date
    var sex: String
    var heightCm: Double
    var weightKg: Double
    var bodyFatPercent: Double
    var skeletalMuscleKg: Double?
    var source: String

    init(_ c: BodyComposition) {
        id = c.id
        date = c.date
        sex = c.sex.rawValue
        heightCm = c.heightCm
        weightKg = c.weightKg
        bodyFatPercent = c.bodyFatPercent
        skeletalMuscleKg = c.skeletalMuscleKg
        source = c.source.rawValue
    }
}

/// Single-row marker so mock data is seeded once, even if the user later deletes everything.
@Model
final class StoreMetadata {
    var seeded: Bool

    init(seeded: Bool = false) { self.seeded = seeded }
}
