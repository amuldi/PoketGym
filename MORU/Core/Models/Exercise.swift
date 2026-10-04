import Foundation

struct Exercise: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let name: String
    let contributions: [MuscleContribution]
}
