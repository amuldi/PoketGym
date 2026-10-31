import Foundation

/// Korean labels for dataset values, plus search over names, body parts, equipment and related words.
enum ExerciseLabels {
    static func category(_ raw: String?) -> String? {
        guard let raw else { return nil }
        return categories[raw] ?? raw
    }

    static func equipment(_ raw: String?) -> String? {
        guard let raw else { return nil }
        return equipments[raw] ?? raw
    }

    static let categories: [String: String] = [
        "upper arms": "팔", "upper legs": "하체", "back": "등", "waist": "복근", "chest": "가슴",
        "shoulders": "어깨", "lower legs": "종아리", "lower arms": "전완", "cardio": "유산소", "neck": "목",
    ]

    static let equipments: [String: String] = [
        "body weight": "맨몸", "dumbbell": "덤벨", "barbell": "바벨", "cable": "케이블", "leverage machine": "머신",
        "kettlebell": "케틀벨", "band": "밴드", "resistance band": "밴드", "smith machine": "스미스 머신",
        "ez barbell": "EZ바", "assisted": "보조 머신", "sled machine": "썰매 머신", "medicine ball": "메디신볼",
        "rope": "로프", "roller": "롤러", "stability ball": "짐볼", "bosu ball": "보수볼", "weighted": "추가 중량",
        "olympic barbell": "올림픽 바벨", "trap bar": "트랩바", "wheel roller": "휠 롤러", "stationary bike": "실내 자전거",
        "elliptical machine": "일립티컬", "stepmill machine": "스텝밀", "skierg machine": "스키에르그", "tire": "타이어",
        "hammer": "해머", "upper body ergometer": "상체 에르고미터",
    ]

    /// Words people type that should find a group of exercises.
    static let synonyms: [String: [String]] = [
        "흉근": ["가슴", "chest"],
        "광배": ["등", "back"],
        "날개뼈": ["등", "back"],
        "상체": ["가슴", "등", "어깨", "팔", "chest", "back", "shoulder"],
        "하체": ["하체", "upper legs"],
        "허벅지": ["대퇴사두", "햄스트링", "하체", "quadriceps", "hamstring"],
        "엉덩이": ["둔근", "glute"],
        "배": ["복근", "abs", "허리"],
        "코어": ["복근", "허리", "abs"],
        "맨몸": ["맨몸", "body weight"],
        "웨이트": ["바벨", "덤벨", "머신", "케이블"],
    ]
}

enum ExerciseSearch {
    /// Each whitespace-separated word must match (AND). Matches the exercise name, its body part,
    /// equipment, muscles (Korean or English), and synonyms.
    static func matches(_ exercise: Exercise, query: String) -> Bool {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return true }
        let name = exercise.name.lowercased()
        let nameKo = exercise.displayName.lowercased().replacingOccurrences(of: " ", with: "")
        let tags = tags(for: exercise)
        return words.allSatisfy { word in
            if name.contains(word) || nameKo.contains(word) { return true }
            if tags.contains(where: { $0.contains(word) }) { return true }
            return (ExerciseLabels.synonyms[word] ?? []).contains { synonym in
                tags.contains { $0.contains(synonym.lowercased()) }
            }
        }
    }

    /// Matches, best first: the exact name, then names that start with the query or have it as a whole
    /// word ("run" finds 런 before 크런치), then everything else in library order.
    static func filter(_ exercises: [Exercise], query: String) -> [Exercise] {
        let found = exercises.filter { matches($0, query: query) }
        let q = query.lowercased().trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return found }
        let compact = q.replacingOccurrences(of: " ", with: "")
        func rank(_ e: Exercise) -> Int {
            let name = e.name.lowercased(), ko = e.displayName.lowercased().replacingOccurrences(of: " ", with: "")
            if name == q || ko == compact { return 0 }
            if name.hasPrefix(q) || ko.hasPrefix(compact) { return 1 }
            if name.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).contains(where: { $0 == Substring(q) }) { return 2 }
            return 3
        }
        return found.enumerated().sorted { a, b in
            let (ra, rb) = (rank(a.element), rank(b.element))
            return ra != rb ? ra < rb : a.offset < b.offset
        }.map(\.element)
    }

    static func tags(for exercise: Exercise) -> [String] {
        var out: [String] = []
        if let c = exercise.category { out += [c.lowercased(), ExerciseLabels.category(c) ?? c] }
        if let e = exercise.equipment { out += [e.lowercased(), ExerciseLabels.equipment(e) ?? e] }
        if exercise.isBodyweight { out += ["맨몸", "body weight"] }
        for c in exercise.contributions {
            out += [c.muscle.rawValue, c.muscle.displayName.lowercased(), c.muscle.displayName]
        }
        return out.map { $0.lowercased() }
    }
}

/// Body-part filter for the exercise lists, grouped from the dataset categories.
enum BodyPart: String, CaseIterable, Identifiable, Sendable {
    case all = "전체", chest = "가슴", back = "등", shoulders = "어깨", arms = "팔", legs = "하체", calves = "종아리", abs = "복근", cardio = "유산소"

    var id: String { rawValue }

    private var categories: Set<String> {
        switch self {
        case .all: []
        case .chest: ["chest"]
        case .back: ["back"]
        case .shoulders: ["shoulders"]
        case .arms: ["upper arms", "lower arms"]
        case .legs: ["upper legs"]
        case .calves: ["lower legs"]
        case .abs: ["waist"]
        case .cardio: ["cardio"]
        }
    }

    func contains(_ exercise: Exercise) -> Bool {
        self == .all || categories.contains(exercise.category ?? "")
    }
}
