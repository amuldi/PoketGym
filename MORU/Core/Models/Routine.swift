import Foundation

/// Saved workout template: a name plus an ordered list of exercise IDs.
struct Routine: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    let name: String
    let exerciseIDs: [String]

    init(id: UUID = UUID(), name: String, exerciseIDs: [String]) {
        self.id = id
        self.name = name
        self.exerciseIDs = exerciseIDs
    }
}
