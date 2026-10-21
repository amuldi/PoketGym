import Foundation

struct WorkoutSession: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    let date: Date
    let sets: [WorkoutSet]

    init(id: UUID = UUID(), date: Date, sets: [WorkoutSet]) {
        self.id = id
        self.date = date
        self.sets = sets
    }

    /// Total of `weight x reps` over every set.
    var volume: Double { sets.reduce(0) { $0 + $1.volume } }
}
