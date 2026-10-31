import Foundation

/// Exercise catalog bundled as `exercises.json` (names, categories and equipment from the
/// exercises-dataset-GYM; muscle weights derived from its target and secondary muscles), plus the
/// exercises the user added themselves.
enum ExerciseLibrary {
    static let bundled: [Exercise] = {
        guard let url = Bundle.main.url(forResource: "exercises", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let exercises = try? JSONDecoder().decode([Exercise].self, from: data) else { return [] }
        return exercises
    }()

    // Written only from the main actor when the user adds an exercise; read everywhere.
    nonisolated(unsafe) private(set) static var all: [Exercise] = bundled + CustomExercises.load()
    nonisolated(unsafe) private(set) static var byID: [String: Exercise] =
        Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

    /// Makes a user-made exercise known to every analysis.
    @MainActor
    static func register(_ exercise: Exercise) {
        guard byID[exercise.id] == nil else { return }
        all.append(exercise)
        byID[exercise.id] = exercise
    }
}

/// Exercises the user made because the library did not have them. Small, so kept in UserDefaults.
enum CustomExercises {
    static let storageKey = "customExercises"
    static let idPrefix = "custom_"

    static func load(defaults: UserDefaults = .standard) -> [Exercise] {
        guard let data = defaults.data(forKey: storageKey) else { return [] }
        return (try? JSONDecoder().decode([Exercise].self, from: data)) ?? []
    }

    static func save(_ exercises: [Exercise], defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(exercises) { defaults.set(data, forKey: storageKey) }
    }

    /// Dataset category for a main muscle, so body-part chips and search find it.
    static func category(for muscle: Muscle) -> String {
        switch muscle {
        case .chest: "chest"
        case .back: "back"
        case .shoulder: "shoulders"
        case .biceps, .triceps: "upper arms"
        case .abs: "waist"
        case .glute, .quadriceps, .hamstring: "upper legs"
        case .calf: "lower legs"
        }
    }

    /// Equipment choices offered when adding one, as dataset values with their Korean label.
    static let equipment: [(value: String, label: String)] = [
        ("barbell", "바벨"), ("dumbbell", "덤벨"), ("leverage machine", "머신"), ("cable", "케이블"), ("body weight", "맨몸"), ("", "기타"),
    ]
}
