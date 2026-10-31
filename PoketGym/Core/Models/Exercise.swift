import Foundation

struct Exercise: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let name: String
    let contributions: [MuscleContribution]
    /// Logged `weight` is extra load on top of the lifter's bodyweight (e.g. Pull Up).
    var isBodyweight: Bool = false
    /// Dataset body-part category (e.g. "chest"), shown as 부위.
    var category: String? = nil
    /// Dataset equipment (e.g. "dumbbell"), shown as 장비.
    var equipment: String? = nil

    /// Logged as time and distance (running, bike, rope) instead of weight × reps.
    var isCardio: Bool { category == "cardio" }

    /// Korean name shown in the UI; the English `name` stays for search and the dataset link.
    var displayName: String { ExerciseNamesKo.map[id] ?? name }
}

enum ExerciseNamesKo {
    static let map: [String: String] = {
        guard let url = Bundle.main.url(forResource: "exercise_names_ko", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let map = try? JSONDecoder().decode([String: String].self, from: data) else { return [:] }
        return map
    }()
}
