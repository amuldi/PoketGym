import Foundation

/// How one session compared with the user's own recent sessions.
struct SessionPerformance: Sendable, Equatable {
    let sessionID: UUID
    let date: Date
    let volume: Double
    /// Exercise ID -> today's best e1RM relative to its recent baseline (0.05 = 5% stronger).
    let exerciseChanges: [String: Double]
    /// Mean of `exerciseChanges`; nil when no exercise has a baseline yet.
    let strengthChange: Double?
    /// Volume relative to the median of recent sessions; nil without history.
    let volumeChange: Double?
}

struct Insight: Sendable, Equatable, Identifiable {
    enum Tone: Sendable { case positive, caution, info }
    let tone: Tone
    let text: String
    var id: String { text }
}

/// Today's post-workout analysis.
struct WorkoutReport: Sendable, Equatable {
    let performance: SessionPerformance
    let survey: ConditionSurvey?
    let insights: [Insight]
}

/// Condition level used to group past sessions.
enum ConditionLevel: Int, CaseIterable, Sendable, Comparable {
    case low, mid, high

    init(answer: Int) { self = answer <= 2 ? .low : (answer == 3 ? .mid : .high) }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

struct ConditionBucket: Sendable, Equatable, Identifiable {
    let factor: ConditionSurvey.Question
    let level: ConditionLevel
    let count: Int
    let meanStrengthChange: Double?
    let meanVolumeChange: Double?

    var id: String { "\(factor.rawValue)-\(level.rawValue)" }

    var label: String {
        switch (factor, level) {
        case (.condition, .low): "컨디션 나쁜 날"
        case (.condition, .mid): "컨디션 보통인 날"
        case (.condition, .high): "컨디션 좋은 날"
        case (.fatigue, .low): "몸이 가벼운 날"
        case (.fatigue, .mid): "피로 보통인 날"
        case (.fatigue, .high): "피곤한 날"
        case (.sleep, .low): "5시간 미만 잔 날"
        case (.sleep, .mid): "5~6시간 잔 날"
        case (.sleep, .high): "6시간 이상 잔 날"
        case (.effort, .low): "가볍게 한 날"
        case (.effort, .mid): "힘들었던 날"
        case (.effort, .high): "고강도로 한 날"
        }
    }
}

/// Same exercise on good-readiness vs low-readiness days.
struct ExerciseConditionComparison: Sendable, Equatable, Identifiable {
    let exerciseID: String
    let goodDays: Int
    let badDays: Int
    /// Mean heaviest set weight on each kind of day.
    let goodTopWeight: Double
    let badTopWeight: Double
    /// Mean e1RM change vs baseline on each kind of day (nil without baselines).
    let goodChange: Double?
    let badChange: Double?

    var id: String { exerciseID }
}

struct ConditionTrends: Sendable, Equatable {
    /// Sessions that have both a survey and a session record.
    let sampleCount: Int
    let buckets: [ConditionBucket]
    /// Pearson r between readiness and strength change, when there are enough samples.
    let readinessCorrelation: Double?
    let exercises: [ExerciseConditionComparison]

    func bucket(_ factor: ConditionSurvey.Question, _ level: ConditionLevel) -> ConditionBucket? {
        buckets.first { $0.factor == factor && $0.level == level }
    }
}

/// Relates check-in answers to performance. Comparisons are against the user's own recent
/// sessions, so steady long-term progress is not mistaken for a condition effect.
struct ConditionAnalyzer: Sendable {
    static let goodReadiness: Double = 60
    static let lowReadiness: Double = 40
    static let minSamplesForTrends = 3
    static let minSamplesForCorrelation = 8
    /// Changes beyond ±50% are more likely typos than a condition effect.
    static let implausibleChange = 0.5

    let records: PersonalRecordAnalyzer
    /// Earlier sessions containing an exercise that form its baseline.
    let strengthBaselineSessions = 3
    let volumeBaselineSessions = 8

    init(records: PersonalRecordAnalyzer = PersonalRecordAnalyzer()) {
        self.records = records
    }

    // MARK: - Per session

    func performance(of session: WorkoutSession, history: [WorkoutSession]) -> SessionPerformance {
        let prior = history.filter { $0.id != session.id && $0.date < session.date }.sorted { $0.date > $1.date }
        let today = bestE1RM(in: session)
        var changes: [String: Double] = [:]
        for (exerciseID, value) in today {
            let previous = Array(prior.lazy.compactMap { self.bestE1RM(in: $0)[exerciseID] }.prefix(strengthBaselineSessions))
            guard !previous.isEmpty else { continue }
            let baseline = previous.reduce(0, +) / Double(previous.count)
            if baseline > 0 { changes[exerciseID] = value / baseline - 1 }
        }
        let volume = session.volume
        let recentVolumes = prior.prefix(volumeBaselineSessions).map(\.volume)
        let median = Self.median(recentVolumes)
        return SessionPerformance(sessionID: session.id, date: session.date, volume: volume,
                                  exerciseChanges: changes,
                                  strengthChange: changes.isEmpty ? nil : changes.values.reduce(0, +) / Double(changes.count),
                                  volumeChange: median.flatMap { $0 > 0 ? volume / $0 - 1 : nil })
    }

    /// `performance(of:history:)` for `sorted[index]` (newest first), reusing precomputed e1RMs.
    private func performance(at index: Int, in sorted: [WorkoutSession], best: [UUID: [String: Double]]) -> SessionPerformance {
        let session = sorted[index]
        // Lazy: only the few sessions the baselines need are looked at, not a copy of the whole older history per sample.
        let prior = sorted[(index + 1)...].lazy.filter { $0.date < session.date }
        let today = best[session.id] ?? [:]
        var changes: [String: Double] = [:]
        for (exerciseID, value) in today {
            let previous = Array(prior.lazy.compactMap { best[$0.id]?[exerciseID] }.prefix(strengthBaselineSessions))
            guard !previous.isEmpty else { continue }
            let baseline = previous.reduce(0, +) / Double(previous.count)
            if baseline > 0 { changes[exerciseID] = value / baseline - 1 }
        }
        let volume = session.volume
        let median = Self.median(prior.prefix(volumeBaselineSessions).map(\.volume))
        return SessionPerformance(sessionID: session.id, date: session.date, volume: volume,
                                  exerciseChanges: changes,
                                  strengthChange: changes.isEmpty ? nil : changes.values.reduce(0, +) / Double(changes.count),
                                  volumeChange: median.flatMap { $0 > 0 ? volume / $0 - 1 : nil })
    }

    func report(for session: WorkoutSession, survey: ConditionSurvey?,
                sessions: [WorkoutSession], reviews: [SessionReview]) -> WorkoutReport {
        let perf = performance(of: session, history: sessions)
        guard let survey else { return WorkoutReport(performance: perf, survey: nil, insights: []) }

        var insights: [Insight] = []
        let change = perf.strengthChange ?? perf.volumeChange
        let readiness = survey.readiness
        if let change {
            let pct = Self.percent(abs(change))
            if abs(change) > Self.implausibleChange {
                insights.append(Insight(tone: .info, text: "평소 기록과 \(pct) 차이가 나요. 무게와 횟수를 맞게 입력했는지 확인해 주세요."))
            } else if readiness < Self.lowReadiness {
                insights.append(change >= -0.02
                    ? Insight(tone: .positive, text: "컨디션이 좋지 않았는데도 평소만큼 해냈어요.")
                    : Insight(tone: .caution, text: "피로한 상태라 기록이 평소보다 \(pct) 낮았어요. 오늘은 푹 쉬어주세요."))
            } else if readiness >= Self.goodReadiness {
                if change > 0.02 {
                    insights.append(Insight(tone: .positive, text: "컨디션 좋은 날답게 평소보다 \(pct) 더 들었어요."))
                } else if change < -0.05 {
                    insights.append(Insight(tone: .info, text: "컨디션은 좋았는데 기록이 평소보다 \(pct) 낮았어요. 식사나 워밍업을 점검해 보세요."))
                }
            }
        }

        let earlier = reviews.filter { $0.sessionID != session.id && $0.date < session.date }.sorted { $0.date > $1.date }
        let recentEfforts = earlier.compactMap(\.survey?.effort).prefix(2)
        if survey.effort >= 4, recentEfforts.count == 2, recentEfforts.allSatisfy({ $0 >= 4 }) {
            insights.append(Insight(tone: .caution, text: "3회 연속 고강도 운동이에요. 다음 운동은 강도를 조금 낮춰보는 것도 좋아요."))
        }

        if survey.sleep <= 2 {
            let trends = self.trends(sessions: sessions.filter { $0.id != session.id },
                                     reviews: reviews.filter { $0.sessionID != session.id })
            if let low = trends.bucket(.sleep, .low)?.meanStrengthChange,
               let high = trends.bucket(.sleep, .high)?.meanStrengthChange, high - low > 0.01 {
                insights.append(Insight(tone: .info, text: "잠이 부족했어요. 지난 기록을 보면 5시간 미만 잔 날은 6시간 이상 잔 날보다 기록이 평균 \(Self.percent(high - low)) 낮았어요."))
            } else {
                insights.append(Insight(tone: .info, text: "잠이 부족했어요. 오늘 밤은 일찍 자는 게 회복에 가장 좋아요."))
            }
        }
        return WorkoutReport(performance: perf, survey: survey, insights: insights)
    }

    // MARK: - History

    func trends(sessions: [WorkoutSession], reviews: [SessionReview]) -> ConditionTrends {
        // History sorted once and each session's best e1RMs computed once, instead of per sample:
        // with two years of data this goes from about 270 ms to a few ms.
        let sorted = sessions.sorted { $0.date > $1.date }
        let best = Dictionary(sorted.map { ($0.id, bestE1RM(in: $0)) }, uniquingKeysWith: { a, _ in a })
        let position = Dictionary(sorted.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { a, _ in a })
        // Samples point at their session by index: carrying the WorkoutSession itself copied its sets on every filter.
        let samples: [(survey: ConditionSurvey, index: Int, perf: SessionPerformance)] =
            reviews.compactMap { review in
                guard let survey = review.survey, let index = position[review.sessionID] else { return nil }
                return (survey, index, performance(at: index, in: sorted, best: best))
            }

        var buckets: [ConditionBucket] = []
        for factor in [ConditionSurvey.Question.condition, .fatigue, .sleep] {
            for level in ConditionLevel.allCases {
                let group = samples.filter { ConditionLevel(answer: $0.survey.value(factor)) == level }
                guard !group.isEmpty else { continue }
                buckets.append(ConditionBucket(factor: factor, level: level, count: group.count,
                                               meanStrengthChange: Self.mean(group.compactMap(\.perf.strengthChange)),
                                               meanVolumeChange: Self.mean(group.compactMap(\.perf.volumeChange))))
            }
        }

        let paired = samples.compactMap { s in s.perf.strengthChange.map { (s.survey.readiness, $0) } }
        let correlation = paired.count >= Self.minSamplesForCorrelation
            ? Self.pearson(paired.map(\.0), paired.map(\.1)) : nil

        let good = samples.filter { $0.survey.readiness >= Self.goodReadiness }
        let bad = samples.filter { $0.survey.readiness < Self.lowReadiness }
        let exerciseIDs = Set(good.flatMap { sorted[$0.index].sets.map(\.exerciseID) })
            .intersection(bad.flatMap { sorted[$0.index].sets.map(\.exerciseID) })
        let exercises = exerciseIDs.sorted().compactMap { id -> ExerciseConditionComparison? in
            func tops(_ group: [(survey: ConditionSurvey, index: Int, perf: SessionPerformance)]) -> [Double] {
                group.compactMap { sorted[$0.index].sets.lazy.filter { $0.exerciseID == id }.map(\.weight).max() }
            }
            let g = tops(good), b = tops(bad)
            guard let gm = Self.mean(g), let bm = Self.mean(b) else { return nil }
            return ExerciseConditionComparison(exerciseID: id, goodDays: g.count, badDays: b.count,
                                               goodTopWeight: gm, badTopWeight: bm,
                                               goodChange: Self.mean(good.compactMap { $0.perf.exerciseChanges[id] }),
                                               badChange: Self.mean(bad.compactMap { $0.perf.exerciseChanges[id] }))
        }
        return ConditionTrends(sampleCount: samples.count, buckets: buckets,
                               readinessCorrelation: correlation, exercises: exercises)
    }

    // MARK: - Helpers

    private func bestE1RM(in session: WorkoutSession) -> [String: Double] {
        var best: [String: Double] = [:]
        for set in session.sets {
            guard let e = records.e1RM(of: set) else { continue }
            best[set.exerciseID] = max(best[set.exerciseID] ?? 0, e)
        }
        return best
    }

    static func percent(_ fraction: Double) -> String {
        "\((fraction * 100).formatted(.number.precision(.fractionLength(1))))%"
    }

    static func mean(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let s = values.sorted(), mid = s.count / 2
        return s.count.isMultiple(of: 2) ? (s[mid - 1] + s[mid]) / 2 : s[mid]
    }

    static func pearson(_ x: [Double], _ y: [Double]) -> Double? {
        guard x.count == y.count, x.count > 1, let mx = mean(x), let my = mean(y) else { return nil }
        var sxy = 0.0, sxx = 0.0, syy = 0.0
        for (a, b) in zip(x, y) {
            sxy += (a - mx) * (b - my); sxx += (a - mx) * (a - mx); syy += (b - my) * (b - my)
        }
        guard sxx > 0, syy > 0 else { return nil }
        return sxy / (sxx * syy).squareRoot()
    }
}
