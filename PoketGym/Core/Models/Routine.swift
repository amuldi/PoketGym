import Foundation

/// One exercise in a routine with its target sets and reps.
struct RoutineItem: Hashable, Codable, Sendable, Identifiable {
    var exerciseID: String
    var sets: Int = RoutineItem.defaultSets
    var reps: Int = RoutineItem.defaultReps
    /// Target working weight in kg; nil means "use last time's weight".
    var weightKg: Double? = nil

    var id: String { exerciseID }

    static let defaultSets = 3
    static let defaultReps = 10
}

/// Saved workout template: a name and its exercises in order, each with target sets and reps.
struct Routine: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    let name: String
    let items: [RoutineItem]

    var exerciseIDs: [String] { items.map(\.exerciseID) }

    init(id: UUID = UUID(), name: String, items: [RoutineItem]) {
        self.id = id
        self.name = name
        self.items = items
    }

    init(id: UUID = UUID(), name: String, exerciseIDs: [String]) {
        self.init(id: id, name: name, items: exerciseIDs.map { RoutineItem(exerciseID: $0) })
    }

    func item(for exerciseID: String) -> RoutineItem? { items.first { $0.exerciseID == exerciseID } }
}

/// A ready-made workout program: its days, how they fall in the week, and where it is listed.
/// Starting one replaces the routines (the history stays) and plans the days; programs progress
/// through the next-weight suggestion (every set of the target reps done = one step heavier).
struct TrainingProgram: Identifiable, Hashable, Sendable {
    enum Category: String, CaseIterable, Sendable {
        case strength, muscle, home, beginner

        var title: String {
            switch self {
            case .strength: "스트렝스 프로그램"
            case .muscle: "근비대 프로그램"
            case .home: "홈트 프로그램"
            case .beginner: "초보자 맞춤 프로그램"
            }
        }
    }

    enum Schedule: Hashable, Sendable {
        /// Weekdays (1 = Sunday); the days cycle through the routines in order.
        case weekdays([Int])
        /// Train the routines in order; rest days after each one (same order as the days).
        case rotation(rest: [Int])
    }

    /// One training day before it becomes a saved routine.
    struct Day: Hashable, Sendable {
        let name: String
        /// Exercise id, sets, reps.
        let items: [Item]

        struct Item: Hashable, Sendable {
            let exerciseID: String
            let sets: Int
            let reps: Int
        }
    }

    let id: String
    let name: String
    /// One short line: who it suits and how it runs.
    let summary: String
    let category: Category
    var isPopular = false
    /// 1 = 무분할 (every day is full body).
    let split: Int
    let schedule: Schedule
    let days: [Day]
    /// Extra search words (equipment, goal, body part).
    var keywords: [String] = []

    /// "무분할", "3분할".
    var splitLabel: String { split <= 1 ? "무분할" : "\(split)분할" }

    /// Different exercises across all days.
    var exerciseCount: Int { Set(days.flatMap { $0.items.map(\.exerciseID) }).count }

    var daysPerWeek: Int {
        switch schedule {
        case .weekdays(let days): return days.count
        case .rotation(let rest):
            let cycle = days.count + rest.reduce(0, +)
            return Int((Double(days.count) * 7 / Double(max(cycle, 1))).rounded())
        }
    }

    /// "주 3일" or "격일" for a rotation with one rest day after every workout.
    var scheduleLabel: String {
        if case .rotation(let rest) = schedule, rest.allSatisfy({ $0 == 1 }) { return "하루 운동 하루 휴식" }
        return "주 \(daysPerWeek)일"
    }

    var usesRotation: Bool { if case .rotation = schedule { true } else { false } }

    /// Fresh routines (new ids) each time, so the same program can be added twice.
    var routines: [Routine] {
        days.map { day in
            Routine(name: day.name, items: day.items.map { RoutineItem(exerciseID: $0.exerciseID, sets: $0.sets, reps: $0.reps) })
        }
    }

    /// The muscles the program mainly works, across one pass of the days. Each set counts fully for
    /// an exercise's main muscle and a quarter for helpers, and muscles under a third of the top load
    /// stay unmarked, so a leg-focused program does not light up the whole body.
    func muscleLevels(_ exercise: (String) -> Exercise?) -> [Muscle: MuscleIntensity] {
        var loads: [Muscle: Double] = [:]
        for item in days.flatMap(\.items) {
            for c in exercise(item.exerciseID)?.contributions ?? [] {
                loads[c.muscle, default: 0] += (c.weight >= 0.9 ? 1 : c.weight * 0.25) * Double(item.sets)
            }
        }
        return MuscleIntensity.levels(loads: loads).filter { $0.value != .low }
    }

    /// 0 when the name, a keyword or the summary matches, 1 when only an exercise in it does, nil when nothing does.
    func searchRank(_ query: String, exerciseName: (String) -> String?) -> Int? {
        guard matches(query, exerciseName: { _ in nil }) == false else { return 0 }
        return matches(query, exerciseName: exerciseName) ? 1 : nil
    }

    /// Matches the name, summary, category, split, day names, keywords and exercise names.
    func matches(_ query: String, exerciseName: (String) -> String?) -> Bool {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return true }
        let haystack = ([name, summary, category.title, splitLabel, scheduleLabel] + keywords + days.map(\.name)
            + days.flatMap { $0.items.compactMap { exerciseName($0.exerciseID) } }).joined(separator: " ").lowercased()
        let compact = haystack.replacingOccurrences(of: " ", with: "")
        return words.allSatisfy { haystack.contains($0) || compact.contains($0) }
    }
}
