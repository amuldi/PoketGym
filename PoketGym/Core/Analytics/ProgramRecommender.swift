import Foundation

/// First-launch answers that shape the recommended program.
struct ProgramAnswers: Hashable, Sendable {
    enum Goal: String, CaseIterable, Sendable {
        case muscle, strength, leaner, health

        var title: String {
            switch self {
            case .muscle: "근육 키우기"
            case .strength: "힘 기르기"
            case .leaner: "체중 줄이기"
            case .health: "건강 관리"
            }
        }

        var detail: String {
            switch self {
            case .muscle: "8~12회 중심"
            case .strength: "5회 안팎, 큰 운동"
            case .leaner: "12~15회, 쉬는 시간 짧게"
            case .health: "무리 없이 꾸준히"
            }
        }
    }

    enum Experience: Int, CaseIterable, Sendable {
        case new, regular, long

        var title: String { ["처음이에요", "꾸준히 했어요", "오래 했어요"][rawValue] }
        var detail: String { ["1년 미만", "1~3년", "3년 이상"][rawValue] }
        /// Share of the bodyweight ratio a starting weight uses: newcomers start lighter.
        var weightFactor: Double { [0.6, 0.85, 1.0][rawValue] }
    }

    enum Place: String, CaseIterable, Sendable {
        case gym, dumbbell, bodyweight

        var title: String {
            switch self {
            case .gym: "헬스장"
            case .dumbbell: "집에서 덤벨로"
            case .bodyweight: "장비 없이"
            }
        }

        var detail: String {
            switch self {
            case .gym: "바벨과 머신"
            case .dumbbell: "덤벨 한 쌍"
            case .bodyweight: "맨몸 운동"
            }
        }
    }

    var goals: Set<Goal> = []
    var experience: Experience = .new
    /// Weekdays, 1 = Sunday.
    var days: Set<Int> = [2, 4, 6]
    var place: Place = .gym
    var sex: BiologicalSex?
    var bodyweightKg: Double?
}

/// A program built from the answers: routines, the weekday each falls on, and the set and rep scheme.
struct ProgramPlan: Hashable, Sendable {
    let name: String
    let routines: [Routine]
    /// Weekday (1 = Sunday) -> routine id, in the order the week is trained.
    let weekPlan: [Int: UUID]
    /// "8~12회 × 3~4세트".
    let scheme: String

    /// The trained weekdays Monday first, each with its routine.
    var days: [(weekday: Int, routine: Routine)] {
        [2, 3, 4, 5, 6, 7, 1].compactMap { day in
            weekPlan[day].flatMap { id in routines.first { $0.id == id } }.map { (day, $0) }
        }
    }
}

/// Rules, not a model: the split follows the number of days and experience, sets and reps follow the
/// goal, and the first two lifts of each day get a conservative starting weight from bodyweight.
/// Every result is an estimate the first logged workouts correct through the next-weight suggestion.
enum ProgramRecommender {
    enum Day: String, CaseIterable, Sendable {
        case fullA = "전신 A", fullB = "전신 B", upper = "상체", lower = "하체", push = "밀기", pull = "당기기"
    }

    static func plan(for answers: ProgramAnswers) -> ProgramPlan {
        let order = [2, 3, 4, 5, 6, 7, 1].filter(answers.days.contains)
        let split = split(days: order.count, experience: answers.experience)
        let scheme = Scheme(goals: answers.goals)
        var routines: [Day: Routine] = [:]
        var weekPlan: [Int: UUID] = [:]
        for (index, weekday) in order.enumerated() {
            let day = split[index % split.count]
            let made = routines[day] ?? routine(day, answers: answers, scheme: scheme)
            routines[day] = made
            weekPlan[weekday] = made.id
        }
        let ordered = split.reduce(into: [Day]()) { if !$0.contains($1) { $0.append($1) } }.compactMap { routines[$0] }
        return ProgramPlan(name: name(days: order.count, experience: answers.experience), routines: ordered,
                           weekPlan: weekPlan, scheme: scheme.label)
    }

    static func split(days: Int, experience: ProgramAnswers.Experience) -> [Day] {
        switch days {
        case ...2: experience == .long ? [.upper, .lower] : [.fullA, .fullB]
        case 3: experience == .new ? [.fullA, .fullB, .fullA] : [.push, .pull, .lower]
        case 4: [.upper, .lower, .upper, .lower]
        case 5: [.upper, .lower, .push, .pull, .lower]
        default: [.push, .pull, .lower, .push, .pull, .lower]
        }
    }

    static func name(days: Int, experience: ProgramAnswers.Experience) -> String {
        switch days {
        case ...2: experience == .long ? "상하체 2분할" : "전신 2일"
        case 3: experience == .new ? "전신 3일" : "PPL 3분할"
        case 4: "상하체 4분할"
        case 5: "상하체 + PPL"
        default: "PPL 2회전"
        }
    }

    /// Sets and reps for the main lifts (the first two of a day) and the rest.
    struct Scheme: Sendable {
        let main: (sets: Int, reps: Int)
        let accessory: (sets: Int, reps: Int)
        let label: String

        /// Strength wins over size, size over leaning out, when more than one goal is picked.
        init(goals: Set<ProgramAnswers.Goal>) {
            let pick: ((Int, Int), (Int, Int), String)
            if goals.contains(.strength) {
                pick = ((4, 5), (3, 8), "큰 운동 5회 × 4세트")
            } else if goals.contains(.muscle) {
                pick = ((4, 8), (3, 12), "8~12회 × 3~4세트")
            } else if goals.contains(.leaner) {
                pick = ((3, 12), (3, 15), "12~15회 × 3세트")
            } else {
                pick = ((3, 10), (2, 12), "10~12회 × 2~3세트")
            }
            main = pick.0
            accessory = pick.1
            label = pick.2
        }
    }

    /// Exercises per day and place, main lifts first. Every id is in the bundled library.
    static func exerciseIDs(_ day: Day, place: ProgramAnswers.Place) -> [String] {
        switch (place, day) {
        case (.gym, .fullA): ["squat", "bench_press", "ds_0027", "ds_0872"]
        case (.gym, .fullB): ["romanian_deadlift", "ds_0091", "lat_pulldown", "biceps_curl", "triceps_pushdown"]
        case (.gym, .upper): ["bench_press", "ds_0027", "ds_0091", "lat_pulldown", "biceps_curl", "triceps_pushdown"]
        case (.gym, .lower): ["squat", "romanian_deadlift", "leg_press", "leg_curl", "calf_raise"]
        case (.gym, .push): ["bench_press", "ds_0091", "ds_0314", "lateral_raise", "triceps_pushdown"]
        case (.gym, .pull): ["ds_0032", "lat_pulldown", "ds_0027", "seated_row", "biceps_curl"]
        case (.dumbbell, .fullA): ["ds_1760", "dumbbell_press", "ds_0293", "ds_0872"]
        case (.dumbbell, .fullB): ["ds_1459", "shoulder_press", "ds_0336", "biceps_curl", "ds_0330"]
        case (.dumbbell, .upper): ["dumbbell_press", "ds_0293", "shoulder_press", "lateral_raise", "biceps_curl", "ds_0330"]
        case (.dumbbell, .lower): ["ds_1760", "ds_1459", "ds_0336", "ds_2368"]
        case (.dumbbell, .push): ["dumbbell_press", "shoulder_press", "ds_0314", "lateral_raise", "ds_0330"]
        case (.dumbbell, .pull): ["ds_0293", "ds_1459", "ds_0292", "biceps_curl", "ds_0313"]
        case (.bodyweight, .fullA): ["ds_0662", "ds_2368", "ds_3166", "ds_0872"]
        case (.bodyweight, .fullB): ["ds_3470", "ds_0259", "ds_3561", "ds_1373", "ds_0872"]
        case (.bodyweight, .upper): ["ds_0662", "ds_3166", "ds_0259", "ds_1771", "ds_0872"]
        case (.bodyweight, .lower): ["ds_2368", "ds_3470", "ds_3561", "ds_1373"]
        case (.bodyweight, .push): ["ds_0662", "ds_0259", "ds_1771", "ds_1160"]
        case (.bodyweight, .pull): ["ds_3166", "ds_3162", "ds_3561", "ds_0872"]
        }
    }

    /// Starting weight as a share of bodyweight (women or unstated, men) for the lifts that get one.
    /// Deliberately light; dumbbell values are per hand.
    static let startRatios: [String: (low: Double, male: Double)] = [
        "bench_press": (0.25, 0.4), "squat": (0.35, 0.5), "ds_0032": (0.4, 0.6), "ds_0091": (0.15, 0.25),
        "ds_0027": (0.25, 0.35), "romanian_deadlift": (0.3, 0.45),
        "dumbbell_press": (0.1, 0.16), "ds_1760": (0.15, 0.22), "ds_1459": (0.12, 0.18), "shoulder_press": (0.06, 0.1),
        "ds_0293": (0.1, 0.15),
    ]
    static let barbellIDs: Set<String> = ["bench_press", "squat", "ds_0032", "ds_0091", "ds_0027", "romanian_deadlift"]

    /// Starting weight in kg, or nil when the lift has no ratio or bodyweight is unknown. Barbell lifts
    /// start at least at the empty 20 kg bar and step by 2.5 kg; dumbbells by 1 kg from 2 kg.
    static func startingWeight(_ id: String, answers: ProgramAnswers) -> Double? {
        guard let ratio = startRatios[id], let bodyweight = answers.bodyweightKg, bodyweight > 0 else { return nil }
        let raw = bodyweight * (answers.sex == .male ? ratio.male : ratio.low) * answers.experience.weightFactor
        if barbellIDs.contains(id) { return max((raw / 2.5).rounded() * 2.5, 20) }
        return max(raw.rounded(), 2)
    }

    private static func routine(_ day: Day, answers: ProgramAnswers, scheme: Scheme) -> Routine {
        let items = exerciseIDs(day, place: answers.place).enumerated().map { index, id in
            let target = index < 2 ? scheme.main : scheme.accessory
            return RoutineItem(exerciseID: id, sets: target.sets, reps: target.reps,
                               weightKg: index < 2 ? startingWeight(id, answers: answers) : nil)
        }
        return Routine(name: day.rawValue, items: items)
    }
}
