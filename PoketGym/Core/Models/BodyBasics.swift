import Foundation

/// Height, weight and age typed in on the first launch or in the profile. Unlike a `BodyComposition`
/// it needs no body-fat number, so it is enough for starting weights and strength levels.
struct BodyBasics: Codable, Hashable, Sendable {
    /// nil when the user chose not to say.
    var sex: BiologicalSex?
    var heightCm: Double
    var weightKg: Double
    /// Age in full years (만 나이) when entered.
    var age: Int

    /// Same bounds as `BodyComposition.isPlausible`; the age range is the app's own choice.
    static let heightRange: ClosedRange<Double> = 120...230
    static let weightRange: ClosedRange<Double> = 30...250
    static let ageRange: ClosedRange<Int> = 14...90

    var isPlausible: Bool {
        Self.heightRange.contains(heightCm) && Self.weightRange.contains(weightKg) && Self.ageRange.contains(age)
    }

    static let storageKey = "bodyBasics"

    static func load(_ defaults: UserDefaults = .standard) -> BodyBasics? {
        defaults.data(forKey: storageKey).flatMap { try? JSONDecoder().decode(BodyBasics.self, from: $0) }
    }

    func save(_ defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: Self.storageKey) }
    }
}
