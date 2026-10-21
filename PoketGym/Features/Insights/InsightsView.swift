import SwiftUI

/// Analysis tab in three pages: today (readiness, recovery), training (volume, balance), body (muscle map, condition).
struct InsightsView: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    @Environment(AppNavigator.self) private var navigator

    enum Page: Hashable { case today, training, health, body }

    var body: some View {
        NavigationStack {
            PGScreen(title: "INSIGHT") {
                PGSegment(options: [(.today, "오늘"), (.training, "훈련"), (.health, "건강"), (.body, "몸")], selection: Binding(get: { navigator.insightPage }, set: { navigator.insightPage = $0 }))
                    .accessibilityIdentifier("insight.segment")
                switch navigator.insightPage {
                case .today: TodayPage(store: store)
                case .training: TrainingPage(store: store)
                case .health: HealthPage(store: store)
                case .body: BodyPage(store: store)
                }
                Text("추정치이며 의학적 조언이 아닙니다").font(.system(size: 11)).muted()
                    .frame(maxWidth: .infinity).padding(.top, 4)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    static func signedPercent(_ fraction: Double) -> String { WorkoutResultView.signedPercent(fraction) }
}

// MARK: - Today

private struct TodayPage: View {
    let store: WorkoutStore

    /// Newest survey answer set, if any.
    private var latestSurvey: ConditionSurvey? {
        store.reviews.values.filter { $0.survey != nil }.max { $0.date < $1.date }?.survey
    }

    var body: some View {
        ReadinessCard(store: store)
        TodayAdviceCard(store: store)
        recoveryCard
        weekTiles
    }

    private var readinessCard: some View {
        HStack(spacing: 14) {
            if let survey = latestSurvey {
                Text("\(Int(survey.readiness.rounded()))").font(PGFont.display(54)).monospacedDigit()
                VStack(alignment: .leading, spacing: 5) {
                    Text("준비도").font(PGFont.label).muted()
                    Text(Self.sentence(survey.readiness)).font(PGFont.bodyBold)
                    MetaLine(["수면 \(survey.sleepLabel)", "피로 \(survey.fatigueLabel)"])
                }
            } else {
                Image("Brand/silhouette").resizable().scaledToFit().frame(height: 54).opacity(0.2)
                VStack(alignment: .leading, spacing: 5) {
                    Text("준비도").font(PGFont.label).muted()
                    Text("운동 후 설문에 답하면 보여요").font(PGFont.bodyBold)
                }
            }
            Spacer(minLength: 0)
        }
        .pgCard()
        .accessibilityElement(children: .combine)
    }

    static func sentence(_ readiness: Double) -> String {
        if readiness >= ConditionAnalyzer.goodReadiness { return "무게를 올려도 좋은 날" }
        if readiness < ConditionAnalyzer.lowReadiness { return "오늘은 가볍게" }
        return "평소대로 해요"
    }

    @ViewBuilder
    private var recoveryCard: some View {
        let recovering = RecoveryEstimator().estimate(sessions: store.sessions, now: .now)
            .filter { $0.status == .fatigued || $0.status == .recovering }
            .sorted { $0.readiness < $1.readiness }
        VStack(alignment: .leading, spacing: 8) {
            Text("회복 중").font(PGFont.label).muted()
            if recovering.isEmpty {
                Text("모든 부위가 회복됐어요").font(PGFont.bodyBold).frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            } else {
                HStack(spacing: 14) {
                    MuscleFigure(levels: Dictionary(uniqueKeysWithValues: recovering.map { ($0.muscle, $0.status.mapIntensity) }),
                                 height: 118,
                                 colors: Dictionary(uniqueKeysWithValues: recovering.map { ($0.muscle, Color(hex: $0.status.hex)) }))
                    VStack(spacing: 10) {
                        ForEach(recovering.prefix(4)) { r in
                            VStack(spacing: 5) {
                                HStack {
                                    Text(r.muscle.displayName).font(.system(size: 12, weight: .bold)).lineLimit(1)
                                    Spacer(minLength: 6)
                                    Text(RecoveryMapCard.percent(r.readiness)).font(.system(size: 12, weight: .bold)).monospacedDigit().muted()
                                }
                                PGBlockBar(fraction: r.readiness, color: Color(hex: r.status.hex))
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
        .pgCard()
    }

    private var weekTiles: some View {
        let summary = HomeSummary(sessions: store.sessions)
        return HStack(spacing: 8) {
            tile("운동", "\(summary.weekSessionCount)", "회")
            tile("세트", "\(summary.weekSetCount)", nil)
            tile("볼륨", (summary.weekVolume / 1000).formatted(.number.precision(.fractionLength(1))), "t")
        }
    }

    private func tile(_ title: String, _ value: String, _ unit: String?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(PGFont.label).muted()
            PGNumber(value: value, unit: unit, size: 22)
        }
        .pgCard(padding: 12)
    }
}

private extension ConditionSurvey {
    var sleepLabel: String { ["4시간 미만", "4~5시간", "5~6시간", "6~7시간", "7시간 이상"][sleep - 1] }
    var fatigueLabel: String { fatigue <= 2 ? "낮음" : fatigue == 3 ? "보통" : "높음" }
}

// MARK: - Training

private struct TrainingPage: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore

    var body: some View {
        weekVolumeCard
        WeeklyTrendCard(store: store)
        TopLiftsCard(store: store)
        balanceCard
        weakestCard
    }

    private var calendar: Calendar { .current }

    /// Volume of each of the last seven days, oldest first, ending today.
    private var dayVolumes: [(date: Date, volume: Double)] {
        let today = calendar.startOfDay(for: .now)
        return (0..<7).reversed().map { back in
            let day = calendar.date(byAdding: .day, value: -back, to: today) ?? today
            return (day, store.sessions(on: day).reduce(0) { $0 + $1.volume })
        }
    }

    private var lastWeekVolume: Double {
        let today = calendar.startOfDay(for: .now)
        guard let end = calendar.date(byAdding: .day, value: -6, to: today),
              let start = calendar.date(byAdding: .day, value: -13, to: today) else { return 0 }
        return store.sessions.filter { $0.date >= start && $0.date < end }.reduce(0) { $0 + $1.volume }
    }

    private var weekVolumeCard: some View {
        let days = dayVolumes.map(\.volume)
        let total = days.reduce(0, +)
        let top = max(days.max() ?? 0, 1)
        let today = 6
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("최근 7일 볼륨").font(PGFont.label).muted()
                    PGNumber(value: (total / 1000).formatted(.number.precision(.fractionLength(1))), unit: "t", size: 28)
                }
                Spacer()
                if lastWeekVolume > 0 {
                    Text("지난주 \(InsightsView.signedPercent(total / lastWeekVolume - 1))")
                        .font(.system(size: 11, weight: .bold)).padding(.horizontal, 10).padding(.vertical, 5)
                        .background(.primary.opacity(0.12), in: Capsule())
                }
            }
            HStack(alignment: .bottom, spacing: 7) {
                ForEach(0..<7, id: \.self) { i in
                    VStack(spacing: 4) {
                        Spacer(minLength: 0)
                        RoundedRectangle(cornerRadius: 6)
                            .fill(i == today ? theme.cardBar : Color.primary.opacity(0.22))
                            .frame(height: max(92 * days[i] / top, 5))
                        Text(["일", "월", "화", "수", "목", "금", "토"][calendar.component(.weekday, from: dayVolumes[i].date) - 1]).font(.system(size: 10, weight: .bold)).opacity(i == today ? 1 : 0.6)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 112)
        }
        .pgCard()
        .accessibilityElement(children: .combine)
    }

    private var balance: MuscleBalance {
        let now = Date.now
        return MuscleBalance(loads: MuscleLoadCalculator().load(for: store.sessions, in: DateInterval(start: now.addingTimeInterval(-7 * 86_400), end: now)))
    }

    private var balanceCard: some View {
        let comparisons = balance.comparisons.filter { $0.lhsShare != nil }
        return VStack(alignment: .leading, spacing: 12) {
            Text("최근 7일 밸런스").font(PGFont.label).muted()
            if comparisons.isEmpty {
                Text("최근 7일 기록이 없어요").font(PGFont.bodyBold).frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
            }
            ForEach(comparisons) { c in
                let share = c.lhsShare ?? 0.5
                let names = c.kind.displayName.components(separatedBy: " / ")
                VStack(spacing: 5) {
                    HStack {
                        Text(names.first ?? "").font(.system(size: 12, weight: .bold))
                        Spacer()
                        Text("\(Int((share * 100).rounded())) : \(100 - Int((share * 100).rounded()))").font(.system(size: 12)).monospacedDigit().muted()
                        Spacer()
                        Text(names.last ?? "").font(.system(size: 12, weight: .bold))
                    }
                    PGBlockBar(fraction: share, color: theme.cardBar)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .pgCard()
    }

    /// The least-trained side of the most uneven pair, with a matching exercise to even it out.
    @ViewBuilder
    private var weakestCard: some View {
        let uneven = balance.comparisons.compactMap { c -> (MuscleGroupComparison, Double)? in
            c.lhsShare.map { (c, abs($0 - 0.5)) }
        }.max { $0.1 < $1.1 }
        if let (comparison, deviation) = uneven, deviation >= 0.1, let share = comparison.lhsShare {
            let weakMuscles = share < 0.5 ? comparison.kind.lhsMuscles : comparison.kind.rhsMuscles
            let names = comparison.kind.displayName.components(separatedBy: " / ")
            let weakName = (share < 0.5 ? names.first : names.last) ?? ""
            let pick = store.exercises.filter { e in weakMuscles.contains { m in (e.contributions.first?.muscle) == m } }
                .first { $0.equipment == "barbell" || $0.equipment == "body weight" || $0.equipment == "dumbbell" }
            HStack(spacing: 12) {
                MuscleFigure(levels: Dictionary(uniqueKeysWithValues: weakMuscles.map { ($0, MuscleIntensity.moderate) }), sides: [.front, .back], height: 56)
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(weakName) 운동이 부족해요").font(PGFont.bodyBold)
                    if let pick { Text("\(pick.displayName) 추천").font(.system(size: 12)).muted().lineLimit(1) }
                }
                Spacer()
            }
            .pgCard(padding: 12)
        }
    }
}

// MARK: - Body

private struct BodyPage: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    @State private var window: MuscleWindow

    /// Opens on today when there was a workout today, otherwise on the last seven days so the figure is never blank.
    init(store: WorkoutStore) {
        self.store = store
        _window = State(initialValue: store.sessions(on: .now).isEmpty ? .week : .today)
    }

    var body: some View {
        RecoveryMapCard(store: store)
        muscleCard
        BodyTrendCard(store: store)
        conditionCard
    }

    private var muscleCard: some View {
        let loads = store.muscleLoads(window)
        let levels = MuscleIntensity.levels(loads: loads)
        let ranked = RankedMuscleLoad.ranked(loads)
        return VStack(spacing: 12) {
            PGSegment(options: MuscleWindow.allCases.map { ($0, $0.displayName) }, selection: $window, onCard: true)
            MuscleFigure(levels: levels, height: 210).frame(maxWidth: .infinity)
            if ranked.isEmpty {
                Text(window == .today ? "오늘은 아직 운동하지 않았어요" : "최근 7일 기록이 없어요").font(PGFont.caption).muted()
            } else {
                HStack(spacing: 16) {
                    ForEach([MuscleIntensity.low, .moderate, .high], id: \.self) { level in
                        HStack(spacing: 5) {
                            Capsule().fill(theme.heat).opacity(MuscleFigure.opacity(level) + 0.1).frame(width: 22, height: 8)
                            Text(level.displayName).font(.system(size: 11, weight: .bold))
                        }
                    }
                }
                VStack(spacing: 8) {
                    ForEach(ranked.prefix(5)) { item in
                        PGMeter(title: item.muscle.displayName, value: levels[item.muscle]?.displayName ?? "", fraction: item.fraction)
                    }
                }
            }
        }
        .pgCard()
    }

    @ViewBuilder
    private var conditionCard: some View {
        let trends = store.conditionTrends
        VStack(alignment: .leading, spacing: 10) {
            Text("컨디션과 기록").font(PGFont.label).muted()
            if trends.sampleCount >= ConditionAnalyzer.minSamplesForTrends {
                ForEach(trends.buckets) { b in
                    HStack {
                        Text("\(b.label)  \(b.count)회").font(.system(size: 14)).lineLimit(1).minimumScaleFactor(0.85)
                        Spacer()
                        Text(b.meanStrengthChange.map { abs($0) < 0.0005 ? "변화 없음" : InsightsView.signedPercent($0) } ?? "-").font(.system(size: 14, weight: .bold)).monospacedDigit()
                    }
                }
                if let r = trends.readinessCorrelation {
                    Text(Self.correlationText(r)).font(.system(size: 13, weight: .bold)).padding(.top, 4)
                }
            } else {
                Text("설문에 \(trends.sampleCount)번 답했어요. \(ConditionAnalyzer.minSamplesForTrends)번이 되면 컨디션별 기록 변화를 보여 드려요.")
                    .font(.system(size: 13)).muted()
            }
        }
        .pgCard()
    }

    static func correlationText(_ r: Double) -> String {
        if r >= 0.3 { return "컨디션이 좋을수록 기록도 좋아요  강함" }
        if r >= 0.1 { return "컨디션이 좋을 때 기록이 조금 좋아요" }
        if r <= -0.1 { return "컨디션과 기록이 반대로 움직여요  기록이 더 필요해요" }
        return "아직 컨디션과 기록의 관계가 뚜렷하지 않아요"
    }
}
