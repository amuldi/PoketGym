import Foundation

struct Exercise: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let name: String
    let contributions: [MuscleContribution]
    /// Logged `weight` is extra load on top of the lifter's bodyweight (e.g. Pull Up).
    var isBodyweight: Bool = false
}
