import Foundation

struct WorkoutSet: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    let exerciseID: String
    let weight: Double   // kg
    let reps: Int
    let date: Date
    /// A warm-up set: logged and shown, but left out of volume, stickers and progression.
    var isWarmup: Bool
    /// How hard the set felt, 6...10 (10 = nothing left). nil when not given.
    var rpe: Double?
    /// A drop set: lighter weight straight after the set before, no rest. Counts in volume like a working set.
    var isDrop: Bool
    /// Cardio: how long and how far. `weight` is 0 and `reps` is 1 for these.
    var durationSeconds: Double?
    var distanceKm: Double?

    init(id: UUID = UUID(), exerciseID: String, weight: Double, reps: Int, date: Date,
         isWarmup: Bool = false, rpe: Double? = nil, isDrop: Bool = false,
         durationSeconds: Double? = nil, distanceKm: Double? = nil) {
        self.id = id
        self.exerciseID = exerciseID
        self.weight = weight
        self.reps = reps
        self.date = date
        self.isWarmup = isWarmup
        self.rpe = rpe
        self.isDrop = isDrop
        self.durationSeconds = durationSeconds
        self.distanceKm = distanceKm
    }

    var volume: Double { isWarmup ? 0 : weight * Double(reps) }

    /// A time-or-distance entry rather than weight × reps.
    var isCardio: Bool { durationSeconds != nil || distanceKm != nil }

    private enum CodingKeys: String, CodingKey { case id, exerciseID, weight, reps, date, isWarmup, rpe, isDrop, durationSeconds, distanceKm }

    /// Sets saved before warm-ups, RPE, drop sets and cardio existed decode as plain working sets.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        exerciseID = try c.decode(String.self, forKey: .exerciseID)
        weight = try c.decode(Double.self, forKey: .weight)
        reps = try c.decode(Int.self, forKey: .reps)
        date = try c.decode(Date.self, forKey: .date)
        isWarmup = try c.decodeIfPresent(Bool.self, forKey: .isWarmup) ?? false
        rpe = try c.decodeIfPresent(Double.self, forKey: .rpe)
        isDrop = try c.decodeIfPresent(Bool.self, forKey: .isDrop) ?? false
        durationSeconds = try c.decodeIfPresent(Double.self, forKey: .durationSeconds)
        distanceKm = try c.decodeIfPresent(Double.self, forKey: .distanceKm)
    }
}
