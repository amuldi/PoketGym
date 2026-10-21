import Foundation

enum BiologicalSex: String, CaseIterable, Codable, Sendable {
    case male, female
}

enum StrengthLevel: Int, CaseIterable, Comparable, Sendable {
    case beginner, novice, intermediate, advanced, elite

    var displayName: String {
        switch self {
        case .beginner: "입문"
        case .novice: "초급"
        case .intermediate: "중급"
        case .advanced: "상급"
        case .elite: "엘리트"
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

    /// Bumper-plate medal image (LEVEL1 green ... LEVEL5 black).
    var plateImageName: String { "Plates/strength_level\(rawValue + 1)" }
}

struct StrengthAssessment: Sendable, Equatable {
    let exerciseID: String
    let e1RM: Double
    let bodyweightRatio: Double
    let level: StrengthLevel
    /// Next level and the e1RM needed to reach it; nil at elite.
    let next: (level: StrengthLevel, e1RM: Double)?
    /// 0...1 progress from the current level's threshold to the next one (1 at elite).
    let progressToNext: Double

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.exerciseID == rhs.exerciseID && lhs.e1RM == rhs.e1RM && lhs.level == rhs.level
            && lhs.next?.level == rhs.next?.level && lhs.next?.e1RM == rhs.next?.e1RM
    }
}

/// Strength level from e1RM / bodyweight.
/// Thresholds are rough bodyweight multiples simplified from commonly cited public strength
/// standards; they ignore age and bodyweight class and are a motivational guide, not normed data.
enum StrengthStandards {
    /// Male thresholds: e1RM / bodyweight needed for [beginner, novice, intermediate, advanced, elite].
    private static let maleThresholds: [String: [Double]] = [
        "bench_press": [0.50, 0.75, 1.25, 1.75, 2.00],
        "lat_pulldown": [0.50, 0.75, 1.00, 1.40, 1.75],
        "seated_row": [0.50, 0.75, 1.00, 1.40, 1.75],
        "shoulder_press": [0.35, 0.55, 0.80, 1.05, 1.35],
        "biceps_curl": [0.10, 0.20, 0.30, 0.40, 0.55],
        "triceps_pushdown": [0.30, 0.50, 0.75, 1.00, 1.30],
        "squat": [0.75, 1.25, 1.50, 2.25, 2.75],
        "leg_press": [1.00, 1.75, 2.50, 3.50, 4.50],
        "romanian_deadlift": [0.75, 1.25, 1.75, 2.25, 2.75],
        "hip_thrust": [0.75, 1.25, 2.00, 2.75, 3.50],
    ]

    private static let femaleThresholds: [String: [Double]] = [
        "bench_press": [0.25, 0.50, 0.75, 1.00, 1.50],
        "squat": [0.50, 0.75, 1.25, 1.50, 2.00],
        "shoulder_press": [0.20, 0.35, 0.50, 0.75, 1.00],
    ]

    /// Lifts without their own female table use 65 percent of the male multiples.
    static func thresholds(exerciseID: String, sex: BiologicalSex) -> [Double]? {
        if sex == .female, let own = femaleThresholds[exerciseID] { return own }
        guard let male = maleThresholds[exerciseID] else { return nil }
        return sex == .male ? male : male.map { $0 * 0.65 }
    }

    static var supportedExerciseIDs: [String] { StrengthPart.allCases.flatMap(\.exerciseIDs) }

    static func displayName(exerciseID: String) -> String {
        switch exerciseID {
        case "squat": "스쿼트"
        case "bench_press": "벤치프레스"
        case "shoulder_press": "숄더프레스"
        case "lat_pulldown": "랫 풀다운"
        case "seated_row": "시티드 로우"
        case "biceps_curl": "바이셉스 컬"
        case "triceps_pushdown": "푸시다운"
        case "leg_press": "레그 프레스"
        case "romanian_deadlift": "루마니안 데드리프트"
        case "hip_thrust": "힙 쓰러스트"
        default: exerciseID
        }
    }

    /// One- or two-syllable label for tight spaces.
    static func shortName(exerciseID: String) -> String {
        switch exerciseID {
        case "bench_press": "벤치"
        case "shoulder_press": "숄더"
        default: displayName(exerciseID: exerciseID)
        }
    }

    /// Middle level of the given lifts (the lower middle for an even count); nil when empty.
    static func overallLevel(_ assessments: [StrengthAssessment]) -> StrengthLevel? {
        let levels = assessments.map(\.level).sorted()
        return levels.isEmpty ? nil : levels[(levels.count - 1) / 2]
    }

    /// Below the beginner threshold still reports `.beginner`.
    static func assess(exerciseID: String, e1RM: Double, bodyweightKg: Double, sex: BiologicalSex) -> StrengthAssessment? {
        guard bodyweightKg > 0, e1RM > 0, let t = thresholds(exerciseID: exerciseID, sex: sex) else { return nil }
        let ratio = e1RM / bodyweightKg
        let index = t.lastIndex { ratio >= $0 } ?? 0
        let level = StrengthLevel(rawValue: index) ?? .beginner
        guard index + 1 < t.count, let nextLevel = StrengthLevel(rawValue: index + 1) else {
            return StrengthAssessment(exerciseID: exerciseID, e1RM: e1RM, bodyweightRatio: ratio,
                                      level: level, next: nil, progressToNext: 1)
        }
        let floor = ratio >= t[0] ? t[index] : 0
        let progress = min(max((ratio - floor) / (t[index + 1] - floor), 0), 1)
        return StrengthAssessment(exerciseID: exerciseID, e1RM: e1RM, bodyweightRatio: ratio, level: level,
                                  next: (nextLevel, t[index + 1] * bodyweightKg), progressToNext: progress)
    }
}

/// Body regions that each get a strength level from their best lift.
enum StrengthPart: String, CaseIterable, Identifiable, Sendable {
    case chest, back, shoulder, arms, legs

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .chest: "가슴"
        case .back: "등"
        case .shoulder: "어깨"
        case .arms: "팔"
        case .legs: "하체"
        }
    }

    var exerciseIDs: [String] {
        switch self {
        case .chest: ["bench_press"]
        case .back: ["lat_pulldown", "seated_row"]
        case .shoulder: ["shoulder_press"]
        case .arms: ["biceps_curl", "triceps_pushdown"]
        case .legs: ["squat", "leg_press"]
        }
    }

    var muscles: [Muscle] {
        switch self {
        case .chest: [.chest]
        case .back: [.back]
        case .shoulder: [.shoulder]
        case .arms: [.biceps, .triceps]
        case .legs: [.quadriceps, .calf]
        }
    }

    /// The strongest assessment among this part's lifts.
    func best(in assessments: [StrengthAssessment]) -> StrengthAssessment? {
        assessments.filter { exerciseIDs.contains($0.exerciseID) }.max { $0.level == $1.level ? $0.progressToNext < $1.progressToNext : $0.level < $1.level }
    }
}
