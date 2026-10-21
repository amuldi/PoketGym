import Foundation

/// Exercise catalog bundled as `exercises.json` (names, categories and equipment from the
/// exercises-dataset-GYM; muscle weights derived from its target and secondary muscles).
enum ExerciseLibrary {
    static let all: [Exercise] = {
        guard let url = Bundle.main.url(forResource: "exercises", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let exercises = try? JSONDecoder().decode([Exercise].self, from: data) else { return [] }
        return exercises
    }()

    static let byID: [String: Exercise] = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
}
