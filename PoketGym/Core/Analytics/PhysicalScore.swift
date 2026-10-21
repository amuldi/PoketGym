import Foundation

/// Physical level medal grade, by physical score.
enum PhysicalGrade: Int, CaseIterable, Comparable, Sendable {
    case iron, bronze, silver, gold, platinum, diamond, master, grandmaster, legend

    var displayName: String {
        switch self {
        case .iron: "아이언"
        case .bronze: "브론즈"
        case .silver: "실버"
        case .gold: "골드"
        case .platinum: "플래티넘"
        case .diamond: "다이아몬드"
        case .master: "마스터"
        case .grandmaster: "그랜드마스터"
        case .legend: "레전드"
        }
    }

    /// Lowest physical score for this grade.
    var minScore: Int {
        switch self {
        case .iron: 1
        case .bronze: 40
        case .silver: 50
        case .gold: 60
        case .platinum: 70
        case .diamond: 80
        case .master: 88
        case .grandmaster: 94
        case .legend: 99
        }
    }

    init(score: Int) {
        self = Self.allCases.last { score >= $0.minScore } ?? .iron
    }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

    var imageName: String {
        switch self {
        case .iron: "PhysicalGrades/iron"
        case .bronze: "PhysicalGrades/bronze"
        case .silver: "PhysicalGrades/silver"
        case .gold: "PhysicalGrades/gold"
        case .platinum: "PhysicalGrades/platinum"
        case .diamond: "PhysicalGrades/diamond"
        case .master: "PhysicalGrades/master"
        case .grandmaster: "PhysicalGrades/grandmaster"
        case .legend: "PhysicalGrades/legend"
        }
    }
}

struct PhysicalAssessment: Sendable, Equatable {
    let composition: BodyComposition
    /// 0...100 from body fat %.
    let fatScore: Double
    /// 0...100 from FFMI.
    let muscleScore: Double
    /// 1...100; also the physical level.
    let score: Int
    let grade: PhysicalGrade

    var level: Int { score }
}

/// PokétGym physical score: half body fat % (bands after the ACE body-fat categories), half muscle
/// via FFMI (fat-free mass index; ~25 is a commonly cited natural ceiling for men). An in-house
/// motivational score, not a medical assessment. No measurement means level 1 and no medal.
enum PhysicalScorer {
    static let startingLevel = 1

    /// (body fat %, score) anchors, linearly interpolated.
    static func fatAnchors(_ sex: BiologicalSex) -> [(Double, Double)] {
        switch sex {
        case .male: [(5, 90), (8, 100), (13, 100), (17, 85), (24, 55), (30, 25), (35, 0)]
        case .female: [(12, 90), (16, 100), (20, 100), (24, 85), (31, 55), (37, 25), (42, 0)]
        }
    }

    /// (FFMI, score) anchors, linearly interpolated.
    static func muscleAnchors(_ sex: BiologicalSex) -> [(Double, Double)] {
        switch sex {
        case .male: [(15, 0), (17, 25), (19, 50), (21, 75), (23, 90), (25, 100)]
        case .female: [(12, 0), (14, 25), (15.5, 50), (17, 75), (19, 90), (21, 100)]
        }
    }

    static func assess(_ c: BodyComposition) -> PhysicalAssessment? {
        guard c.isPlausible else { return nil }
        let fat = interpolate(c.bodyFatPercent, fatAnchors(c.sex))
        let muscle = interpolate(c.ffmi, muscleAnchors(c.sex))
        let score = min(max(Int(((fat + muscle) / 2).rounded()), 1), 100)
        return PhysicalAssessment(composition: c, fatScore: fat, muscleScore: muscle, score: score, grade: PhysicalGrade(score: score))
    }

    /// Level from the latest measurement, or `startingLevel` without one.
    static func level(latest: BodyComposition?) -> Int {
        latest.flatMap(assess)?.level ?? startingLevel
    }

    /// Medals collected so far: every grade up to the best one ever measured.
    static func earnedGrades(history: [BodyComposition]) -> [PhysicalGrade] {
        guard let best = history.compactMap(assess).map(\.grade).max() else { return [] }
        return PhysicalGrade.allCases.filter { $0 <= best }
    }

    static func interpolate(_ x: Double, _ anchors: [(Double, Double)]) -> Double {
        guard let first = anchors.first, let last = anchors.last else { return 0 }
        if x <= first.0 { return first.1 }
        if x >= last.0 { return last.1 }
        for (a, b) in zip(anchors, anchors.dropFirst()) where x <= b.0 {
            return a.1 + (b.1 - a.1) * (x - a.0) / (b.0 - a.0)
        }
        return last.1
    }
}
