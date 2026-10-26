import SwiftUI

/// Analysis tab in three pages: today (readiness, what to do, health signals), training (volume,
/// balance), body (recovery map, muscle map, condition).
struct InsightsView: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    @Environment(AppNavigator.self) private var navigator
    @AppStorage(NutritionSettings.enabledKey) private var nutritionEnabled = true

    /// The switcher's pages; the nutrition page goes away with the feature.
    static func pages(nutrition: Bool) -> [(Page, String)] {
        [(.today, "Today"), (.training, "Training"), (.body, "Body")] + (nutrition ? [(Page.nutrition, "Meal")] : [])
    }

    enum Page: Hashable { case today, training, body, nutrition }

    var body: some View {
        NavigationStack {
            // The page switcher stays under the small title once scrolled, so another page is one tap away.
            PGScreen(title: "INSIGHT", pinned: {
                PGSegment(options: Self.pages(nutrition: nutritionEnabled), selection: Binding(get: { navigator.insightPage }, set: { navigator.insightPage = $0 }))
                    .accessibilityIdentifier("insight.segment")
            }) {
                switch navigator.insightPage {
                case .today: TodayPage(store: store)
                case .training: TrainingPage(store: store)
                case .body: BodyPage(store: store)
                case .nutrition: NutritionPage(store: store)
                }
                Text("추정치이며 의학적 조언이 아닙니다").font(.pg(size: 11)).muted()
                    .frame(maxWidth: .infinity).padding(.top, 4)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    static func signedPercent(_ fraction: Double) -> String { WorkoutResultView.signedPercent(fraction) }
}

// MARK: - Today

/// Today answers one question: how hard to go. Readiness and its signals, the routine that fits,
/// one line about recovery (the full map lives on the body page), and the week of health data.
private struct TodayPage: View {
    let store: WorkoutStore
    @Environment(AppNavigator.self) private var navigator

    var body: some View {
        ReadinessCard(store: store)
        TodayAdviceCard(store: store)
        recoveryLine
        HealthPage(store: store)
    }

    /// The recovering muscles in one line, with the way to the full map.
    @ViewBuilder
    private var recoveryLine: some View {
        let recovering = RecoveryEstimator().estimate(sessions: store.sessions, now: .now)
            .filter { $0.status == .fatigued || $0.status == .recovering }
            .sorted { $0.readiness < $1.readiness }
        Button { navigator.insightPage = .body } label: {
            HStack(spacing: 8) {
                Circle().fill(Color(hex: recovering.first?.status.hex ?? RecoveryStatus.recovered.hex)).frame(width: 8, height: 8)
                if let lowest = recovering.first {
                    Text("\(recovering.prefix(3).map(\.muscle.displayName).joined(separator: ", "))\(recovering.count > 3 ? " 외" : "") 회복 중")
                        .font(.pg(size: 13, weight: .bold)).lineLimit(1)
                    Text(RecoveryMapCard.percent(lowest.readiness)).font(.pg(size: 13, weight: .bold)).monospacedDigit().muted()
                } else {
                    Text("모든 부위가 회복됐어요").font(.pg(size: 13, weight: .bold))
                }
                Spacer(minLength: 6)
                Text("몸에서 보기").font(.pg(size: 12, weight: .semibold)).muted()
                PGChevron()
            }
            .pgCard(padding: 14)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("insight.recoveryLine")
    }
}

// MARK: - Training

private struct TrainingPage: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    @State private var range: VolumeRange = .week

    enum VolumeRange: Hashable { case week, eightWeeks }

    /// Workouts needed before the trend, lift and balance cards have something to say.
    static let workoutsForTrends = 3

    var body: some View {
        if store.sessions.count < Self.workoutsForTrends {
            if !store.sessions.isEmpty { weekVolumeCard }
            trendsComing
        } else {
            weekVolumeCard
            TopLiftsCard(store: store)
            balanceCard
            weakestCard
        }
    }

    /// Before the third workout: faint example bars, what appears and how many workouts are left.
    private var trendsComing: some View {
        let done = store.sessions.count
        return PGEmptyCard(message: "운동 \(Self.workoutsForTrends)번이면 8주 추이와 종목별 기록이 생겨요") {
            VStack(spacing: 10) {
                HStack(alignment: .bottom, spacing: 7) {
                    ForEach(Array([0.35, 0.5, 0.42, 0.62, 0.55, 0.8, 0.7, 1].enumerated()), id: \.offset) { _, h in
                        RoundedRectangle(cornerRadius: 5).fill(.primary.opacity(0.15)).frame(height: 70 * h)
                    }
                }
                .frame(height: 70)
                Text("\(done) / \(Self.workoutsForTrends)").font(.pg(size: 12, weight: .black)).monospacedDigit()
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(.primary.opacity(0.12), in: Capsule())
            }
        }
        .accessibilityIdentifier("insight.trendsComing")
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
        // Only one peak label, the most recent, when two days tie for the most.
        let peak = days.lastIndex(of: days.max() ?? 0)
        let weekChange: Double? = lastWeekVolume > 0 && total > 0 ? total / lastWeekVolume - 1 : nil
        return VStack(alignment: .leading, spacing: 12) {
            Text("최근 7일 볼륨").font(PGFont.section)
            HStack(alignment: .center) {
                let big = WeightUnit.current.big(total)
                PGNumber(value: big.value, unit: big.unit, size: 64)
                Spacer(minLength: 8)
                if range == .week, let change = weekChange {
                    chip(abs(change) < 0.005 ? "직전 7일과 비슷해요" : "직전 7일 대비 \(InsightsView.signedPercent(change))")
                } else if range == .eightWeeks, let change = WeeklyTrendChart.lastWeekChange(store) {
                    chip("지난주 \(InsightsView.signedPercent(change))")
                }
            }
            PGMiniSegment(options: [(VolumeRange.week, "7일"), (.eightWeeks, "8주")], selection: $range)
                .accessibilityIdentifier("insight.volumeRange")
            if range == .eightWeeks {
                WeeklyTrendChart(store: store)
            } else {
                HStack(alignment: .bottom, spacing: 7) {
                    ForEach(0..<7, id: \.self) { i in
                        // Today stands out only once it has a workout; the biggest day shows its value too.
                        let lit = i == today && days[i] > 0
                        VStack(spacing: 4) {
                            Spacer(minLength: 0)
                            if days[i] > 0, lit || i == peak {
                                Text(WeightUnit.current.big(days[i]).value + (WeightUnit.current == .kg ? "t" : "k"))
                                    .font(.pg(size: 10, weight: .bold)).monospacedDigit().lineLimit(1).fixedSize()
                                    .opacity(lit ? 1 : 0.6)
                            }
                            RoundedRectangle(cornerRadius: 6)
                                .fill(lit ? theme.cardBar : Color.primary.opacity(0.22))
                                .frame(height: max(80 * days[i] / top, 5))
                            Text(["일", "월", "화", "수", "목", "금", "토"][calendar.component(.weekday, from: dayVolumes[i].date) - 1]).font(.pg(size: 10, weight: .bold)).opacity(i == today ? 1 : 0.6)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 112)
            }
        }
        .pgCard()
        .accessibilityElement(children: .contain)
    }

    private func chip(_ text: String) -> some View {
        Text(text).font(.pg(size: 11, weight: .bold)).padding(.horizontal, 10).padding(.vertical, 5)
            .background(.primary.opacity(0.12), in: Capsule())
    }

    private var balance: MuscleBalance {
        let now = Date.now
        return MuscleBalance(loads: MuscleLoadCalculator().load(for: store.sessions, in: DateInterval(start: now.addingTimeInterval(-7 * 86_400), end: now)))
    }

    private var balanceCard: some View {
        let comparisons = balance.comparisons.filter { $0.lhsShare != nil }
        return VStack(alignment: .leading, spacing: 12) {
            Text("최근 7일 밸런스").font(PGFont.section)
            if comparisons.isEmpty {
                Text("최근 7일 기록이 없어요").font(PGFont.bodyBold).frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
            }
            ForEach(comparisons) { c in
                let share = c.lhsShare ?? 0.5
                let names = c.kind.displayName.components(separatedBy: " / ")
                VStack(spacing: 5) {
                    HStack {
                        Text(names.first ?? "").font(.pg(size: 12, weight: .bold))
                        Spacer()
                        Text("\(Int((share * 100).rounded())) : \(100 - Int((share * 100).rounded()))").font(.pg(size: 12)).monospacedDigit().muted()
                        Spacer()
                        Text(names.last ?? "").font(.pg(size: 12, weight: .bold))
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
                    if let pick { Text("\(pick.displayName) 추천").font(.pg(size: 12)).muted().lineLimit(1) }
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
            // The period is a setting of this card, so it is a small switch beside its title, unlike
            // the page switcher at the top.
            HStack {
                Text("사용한 근육").font(PGFont.section)
                Spacer()
                PGMiniSegment(options: MuscleWindow.allCases.map { ($0, $0 == .week ? "7일" : $0.displayName) }, selection: $window)
                    .accessibilityIdentifier("muscle.window")
            }
            MuscleFigure(levels: levels, height: 210).frame(maxWidth: .infinity)
            if ranked.isEmpty {
                Text(window == .today ? "오늘은 아직 운동하지 않았어요" : "최근 7일 기록이 없어요").font(PGFont.caption).muted()
            } else {
                HStack(spacing: 16) {
                    ForEach([MuscleIntensity.low, .moderate, .high], id: \.self) { level in
                        HStack(spacing: 5) {
                            Capsule().fill(theme.heat).opacity(MuscleFigure.opacity(level) + 0.1).frame(width: 22, height: 8)
                            Text(level.displayName).font(.pg(size: 11, weight: .bold))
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
            Text("컨디션과 기록").font(PGFont.section)
            if trends.sampleCount >= ConditionAnalyzer.minSamplesForTrends {
                ForEach(trends.buckets) { b in
                    HStack {
                        Text("\(b.label)  \(b.count)회").font(.pg(size: 14)).lineLimit(1).minimumScaleFactor(0.85)
                        Spacer()
                        Text(b.meanStrengthChange.map { abs($0) < 0.0005 ? "변화 없음" : InsightsView.signedPercent($0) } ?? "-").font(.pg(size: 14, weight: .bold)).monospacedDigit()
                    }
                }
                if let r = trends.readinessCorrelation {
                    Text(Self.correlationText(r)).font(.pg(size: 13, weight: .bold)).padding(.top, 4)
                }
            } else {
                Text("설문에 \(trends.sampleCount)번 답했어요. \(ConditionAnalyzer.minSamplesForTrends)번이 되면 컨디션별 기록 변화를 보여 드려요.")
                    .font(.pg(size: 13)).muted()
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
