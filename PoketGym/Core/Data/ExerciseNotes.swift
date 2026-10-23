import Foundation

/// One pinned note per exercise ("벤치 3번 칸, 그립 81cm"), kept on the device. It is a reminder
/// for the gym, not workout history, so it lives outside the workout store.
enum ExerciseNotes {
    private static func key(_ exerciseID: String) -> String { "exerciseNote.\(exerciseID)" }

    static func note(for exerciseID: String, defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: key(exerciseID))
    }

    /// Blank text removes the note.
    static func set(_ text: String, for exerciseID: String, defaults: UserDefaults = .standard) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { defaults.removeObject(forKey: key(exerciseID)) } else { defaults.set(trimmed, forKey: key(exerciseID)) }
    }
}
