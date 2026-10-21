import Foundation

struct WorkoutSet: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    let exerciseID: String
    let weight: Double   // kg
    let reps: Int
    let date: Date

    init(id: UUID = UUID(), exerciseID: String, weight: Double, reps: Int, date: Date) {
        self.id = id
        self.exerciseID = exerciseID
        self.weight = weight
        self.reps = reps
        self.date = date
    }

    var volume: Double { weight * Double(reps) }
}
