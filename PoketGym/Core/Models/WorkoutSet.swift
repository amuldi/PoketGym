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

    init(id: UUID = UUID(), exerciseID: String, weight: Double, reps: Int, date: Date,
         isWarmup: Bool = false, rpe: Double? = nil) {
        self.id = id
        self.exerciseID = exerciseID
        self.weight = weight
        self.reps = reps
        self.date = date
        self.isWarmup = isWarmup
        self.rpe = rpe
    }

    var volume: Double { isWarmup ? 0 : weight * Double(reps) }

    private enum CodingKeys: String, CodingKey { case id, exerciseID, weight, reps, date, isWarmup, rpe }

    /// Sets saved before warm-ups and RPE existed decode as working sets without RPE.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        exerciseID = try c.decode(String.self, forKey: .exerciseID)
        weight = try c.decode(Double.self, forKey: .weight)
        reps = try c.decode(Int.self, forKey: .reps)
        date = try c.decode(Date.self, forKey: .date)
        isWarmup = try c.decodeIfPresent(Bool.self, forKey: .isWarmup) ?? false
        rpe = try c.decodeIfPresent(Double.self, forKey: .rpe)
    }
}
