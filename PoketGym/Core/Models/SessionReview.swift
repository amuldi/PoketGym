import Foundation

/// Post-workout check-in: four one-tap questions, each answered 1...5.
struct ConditionSurvey: Hashable, Codable, Sendable {
    enum Question: Int, CaseIterable, Sendable {
        case effort, fatigue, condition, sleep

        var title: String {
            switch self {
            case .effort: "오늘 운동, 얼마나 힘들었나요?"
            case .fatigue: "운동 전에 몸은 얼마나 피곤했나요?"
            case .condition: "오늘 컨디션은 어땠나요?"
            case .sleep: "어젯밤 몇 시간 잤나요?"
            }
        }

        /// Answers for values 1...5, in order.
        var options: [String] {
            switch self {
            case .effort: ["가벼웠어요", "적당했어요", "힘들었어요", "매우 힘들었어요", "한계까지 했어요"]
            case .fatigue: ["쌩쌩했어요", "괜찮았어요", "보통이었어요", "피곤했어요", "녹초였어요"]
            case .condition: ["최악", "나쁨", "보통", "좋음", "최고"]
            case .sleep: ["4시간 미만", "4~5시간", "5~6시간", "6~7시간", "7시간 이상"]
            }
        }
    }

    /// 1 = 가벼웠어요 ... 5 = 한계까지.
    let effort: Int
    /// 1 = 쌩쌩 ... 5 = 녹초 (going into the workout).
    let fatigue: Int
    /// 1 = 최악 ... 5 = 최고.
    let condition: Int
    /// 1 = under 4 h ... 5 = 7 h or more.
    let sleep: Int

    init(effort: Int, fatigue: Int, condition: Int, sleep: Int) {
        let clamp = { (v: Int) in min(max(v, 1), 5) }
        self.effort = clamp(effort)
        self.fatigue = clamp(fatigue)
        self.condition = clamp(condition)
        self.sleep = clamp(sleep)
    }

    /// Answers in `Question.allCases` order.
    init?(answers: [Int]) {
        guard answers.count == Question.allCases.count else { return nil }
        self.init(effort: answers[0], fatigue: answers[1], condition: answers[2], sleep: answers[3])
    }

    func value(_ question: Question) -> Int {
        switch question {
        case .effort: effort
        case .fatigue: fatigue
        case .condition: condition
        case .sleep: sleep
        }
    }

    /// 0...100 readiness from fatigue, condition and sleep. Effort is excluded: it describes the
    /// workout itself, not the state the user came in with.
    var readiness: Double { Double((5 - fatigue) + (condition - 1) + (sleep - 1)) / 12 * 100 }
}

/// Per-session extras recorded after a workout: the check-in (nil if skipped) and stickers earned.
struct SessionReview: Identifiable, Hashable, Codable, Sendable {
    let sessionID: UUID
    let date: Date
    var survey: ConditionSurvey?
    var stickerIDs: [String]
    /// One-line diary note written on the calendar day sheet.
    var memo: String?

    var id: UUID { sessionID }

    init(sessionID: UUID, date: Date, survey: ConditionSurvey? = nil, stickerIDs: [String] = [], memo: String? = nil) {
        self.sessionID = sessionID
        self.date = date
        self.survey = survey
        self.stickerIDs = stickerIDs
        self.memo = memo
    }
}
