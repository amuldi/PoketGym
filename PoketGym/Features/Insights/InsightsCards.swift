import Charts
import SwiftUI

// MARK: - Readiness (today)

/// One score from the check-in survey, sleep, heart rate, HRV and muscle recovery, with each part shown.
struct ReadinessCard: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore

    private var survey: ConditionSurvey? {
        store.reviews.values.filter { $0.survey != nil }.max { $0.date < $1.date }?.survey
    }

    private var score: ReadinessScore {
        // The same number the recovery map on the Body page calls "전체 회복".
        let recovery = RecoverySummary(RecoveryEstimator().estimate(sessions: store.sessions, now: .now)).overall
        return ReadinessScore(survey: survey, health: store.health?.latest,
                              restingBaseline: store.health?.baseline(\.restingHR), hrvBaseline: store.health?.baseline(\.hrv),
                              muscleRecovery: recovery)
    }

    var body: some View {
        let score = score
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                ZStack {
                    Circle().stroke(.primary.opacity(0.14), lineWidth: 9)
                    Circle().trim(from: 0, to: (score.value ?? 0) / 100)
                        .stroke(theme.cardBar, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        Text(score.value.map { "\(Int($0.rounded()))" } ?? "-").font(PGFont.display(34)).monospacedDigit()
                        Text("준비도").font(.pg(size: 10)).muted()
                    }
                }
                .frame(width: 94, height: 94)
                VStack(alignment: .leading, spacing: 6) {
                    Text(score.value == nil ? "데이터를 모으는 중" : score.label).font(PGFont.title)
                    Text(score.parts.isEmpty ? "설문에 답하거나 건강 앱을 연결하세요" : Self.reason(score.parts))
                        .font(.pg(size: 12)).muted()
                }
                Spacer(minLength: 0)
            }
            if !score.parts.isEmpty {
                // Each signal as value and verdict on one line, so what is good or bad reads without bars.
                VStack(spacing: 0) {
                    ForEach(score.parts) { part in
                        HStack(spacing: 10) {
                            Text(part.title).font(.pg(size: 13))
                            Spacer(minLength: 8)
                            Text(part.id == "survey" ? Self.verdict(part.score, part.id).word : part.detail)
                                .font(.pg(size: 13, weight: .bold)).monospacedDigit()
                            Text(part.id == "survey" ? "설문" : Self.verdict(part.score, part.id).word)
                                .font(.pg(size: 11, weight: .bold))
                                .foregroundStyle(part.id == "survey" ? AnyShapeStyle(.primary.opacity(0.5)) : AnyShapeStyle(Self.verdict(part.score, part.id).color))
                                .frame(width: 34, alignment: .trailing)
                        }
                        .frame(minHeight: 34)
                        .overlay(alignment: .top) { if part.id != score.parts.first?.id { Divider().overlay(.primary.opacity(0.1)) } }
                    }
                }
            }
        }
        .pgCard()
        .accessibilityElement(children: .combine)
    }

    static func verdict(_ score: Double, _ id: String = "") -> (word: String, color: Color) {
        // Muscle recovery under 85% means something is still recovering (the line below says so),
        // so it is never called 좋음.
        let good = id == "muscle" ? 85.0 : 70.0
        if score >= good { return ("좋음", Color(hex: 0x42BE65)) }
        if score >= 40 { return ("보통", .primary.opacity(0.5)) }
        return ("낮음", PGBlockBar.coral)
    }

    /// Why the score is what it is, from the signals that move it most: "수면과 HRV가 좋아요".
    static func reason(_ parts: [ReadinessScore.Part]) -> String {
        let good = parts.filter { $0.score >= 70 }.sorted { $0.score > $1.score }.prefix(2).map(\.title)
        let low = parts.filter { $0.score < 40 }.sorted { $0.score < $1.score }.prefix(2).map(\.title)
        if !low.isEmpty { return "\(Korean.and(low))\(Korean.subject(low.last ?? "")) 평소보다 낮아요" }
        if !good.isEmpty { return "\(Korean.and(good))\(Korean.subject(good.last ?? "")) 좋아요" }
        return "신호가 모두 평소 수준이에요"
    }
}

/// Small helpers for Korean particles, which depend on whether the last syllable ends in a consonant.
enum Korean {
    static func hasFinalConsonant(_ word: String) -> Bool {
        guard let scalar = word.unicodeScalars.last else { return false }
        if (0xAC00...0xD7A3).contains(scalar.value) { return (scalar.value - 0xAC00) % 28 != 0 }
        // Latin letters and digits: read as Korean speakers say them (HRV "에이치알브이" ends in a vowel).
        return "LMNRlmnr013678".contains(Character(scalar))
    }

    /// 이 / 가
    static func subject(_ word: String) -> String { hasFinalConsonant(word) ? "이" : "가" }

    /// "수면과 HRV", "심박과 수면"
    static func and(_ words: [String]) -> String {
        guard words.count > 1, let first = words.first else { return words.first ?? "" }
        return first + (hasFinalConsonant(first) ? "과 " : "와 ") + words.dropFirst().joined(separator: ", ")
    }
}

/// Today's best routine given which muscles are still recovering.
struct TodayAdviceCard: View {
    let store: WorkoutStore

    var body: some View {
        let recoveries = RecoveryEstimator().estimate(sessions: store.sessions, now: .now)
        // Recovering muscles count too; otherwise this card says "all recovered" next to a list of recovering muscles.
        let tired = Set(recoveries.filter { $0.status == .fatigued || $0.status == .recovering }.map(\.muscle))
        let ranked = store.routines.map { routine -> (Routine, Int) in
            (routine, store.muscleLevels(for: routine).keys.filter { tired.contains($0) }.count)
        }.sorted { $0.1 < $1.1 }
        if let (routine, overlap) = ranked.first {
            HStack(spacing: 12) {
                let levels = store.muscleLevels(for: routine)
                MuscleFigure(levels: levels, sides: MuscleFigure.mainSide(levels), height: 64)
                VStack(alignment: .leading, spacing: 4) {
                    Text("오늘 추천").font(PGFont.label).muted()
                    Text(routine.name).font(PGFont.title)
                    Text(tired.isEmpty ? "모든 부위가 회복됐어요" : overlap == 0 ? "회복 중인 부위와 겹치지 않아요" : "회복 중인 부위가 \(overlap)곳 겹쳐요")
                        .font(.pg(size: 12)).muted()
                }
                Spacer(minLength: 0)
            }
            .pgCard()
        }
    }
}

// MARK: - Training

/// Weekly volume of the last eight weeks as bars, this week highlighted.
struct WeeklyTrendChart: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore

    struct Week: Identifiable { let start: Date; let tons: Double; var id: Date { start } }

    static func weeks(_ store: WorkoutStore) -> [Week] {
        let calendar = Calendar.current
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        let all: [Week] = (0..<8).reversed().compactMap { back in
            guard let start = calendar.date(byAdding: .weekOfYear, value: -back, to: thisWeek),
                  let end = calendar.date(byAdding: .day, value: 7, to: start) else { return nil }
            let kg = store.sessions.filter { $0.date >= start && $0.date < end }.reduce(0) { $0 + $1.volume }
            return Week(start: start, tons: kg / 1000)
        }
        // The axis starts at the first week with a workout, not with empty slots.
        return Array(all.drop { $0.tons == 0 && $0.id != all.last?.id })
    }

    /// Last full week against the one before it, when both have a workout.
    static func lastWeekChange(_ store: WorkoutStore) -> Double? {
        let weeks = weeks(store)
        guard weeks.count >= 3, weeks[weeks.count - 3].tons > 0 else { return nil }
        return weeks[weeks.count - 2].tons / weeks[weeks.count - 3].tons - 1
    }

    var body: some View {
        let weeks = Self.weeks(store)
        Chart(weeks) { week in
            BarMark(x: .value("주", week.start, unit: .weekOfYear), y: .value("톤", week.tons))
                .foregroundStyle(week.id == weeks.last?.id ? theme.cardBar : Color.primary.opacity(0.28))
                .cornerRadius(5)
        }
        .chartXAxis { AxisMarks(values: .stride(by: .weekOfYear, count: 2)) { _ in AxisValueLabel(format: .ko.month(.defaultDigits).day(), centered: true) } }
        .chartYAxis { AxisMarks(position: .leading) { _ in AxisGridLine().foregroundStyle(.primary.opacity(0.1)); AxisValueLabel() } }
        .frame(height: 112)
    }
}

/// The three best barbell lifts as big numbers side by side.
struct TopLiftsCard: View {
    let store: WorkoutStore

    var body: some View {
        let records = store.personalRecords
        let all = records.compactMap { id, record in record.bestE1RM.map { (id, $0.value) } }.sorted { $0.1 > $1.1 }
        // Barbell lifts compare with each other; a leg press 1RM on top of them says little.
        let barbell = all.filter { store.exercise(id: $0.0)?.equipment == "barbell" }
        let top = (barbell.isEmpty ? all : barbell).prefix(3)
        if !top.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(barbell.isEmpty ? "종목별 최고 추정 1RM" : "바벨 종목 추정 1RM").font(PGFont.section)
                HStack(spacing: 8) {
                    ForEach(Array(top), id: \.0) { id, value in
                        NavigationLink {
                            if let exercise = store.exercise(id: id) { ExerciseDetailView(exercise: exercise, store: store) }
                        } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text((store.exercise(id: id)?.displayName ?? id).replacingOccurrences(of: "바벨 ", with: ""))
                                .font(.pg(size: 11, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7).muted()
                            Text(value.kgText).font(PGFont.display(21)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10).padding(.vertical, 10)
                        .background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: PGMetric.tileRadius, style: .continuous))
                        .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityHint("눌러서 기록 추이 보기")
                    }
                }
            }
        }
    }
}

// MARK: - Health

/// The week of watch data. The readiness card above already turns it into today's verdict, so the
/// graphs start folded behind one line and open on request.
struct HealthPage: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    @State private var loading = false
    @AppStorage("insightHealthExpanded") private var expanded = false

    var body: some View {
        if let health = store.health, !health.isEmpty {
            Button { withAnimation(.snappy) { expanded.toggle() } } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("최근 7일 건강").font(PGFont.section)
                        Text(Self.summary(health)).font(.pg(size: 12)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8).muted()
                    }
                    Spacer(minLength: 6)
                    Text(expanded ? "접기" : "그래프 보기").font(.pg(size: 12, weight: .semibold)).muted()
                    Image(systemName: "chevron.down").font(.pg(size: 11, weight: .bold)).muted()
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                }
                .pgCard(padding: 14)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("insight.health")
            if expanded {
                sleepCard(health)
                HStack(spacing: 8) {
                    trendTile("안정 심박", health, \.restingHR, unit: "bpm", color: theme.cardBar)
                    trendTile("HRV", health, \.hrv, unit: "ms", color: theme.cardBar)
                }
                HStack(spacing: 8) {
                    trendTile("걸음", health, \.steps, unit: "", color: theme.cardBar, whole: true)
                    trendTile("활동 칼로리", health, \.activeKcal, unit: "kcal", color: theme.cardBar, whole: true)
                }
                sleepVolumeCard(health)
            }
        } else {
            VStack(spacing: 12) {
                Image("Brand/mm_victory").resizable().scaledToFit().frame(height: 100)
                Text("건강 앱을 연결하면 워치로 잰 수면, 심박, 걸음이 보여요").font(PGFont.bodyBold).multilineTextAlignment(.center)
                Button {
                    loading = true
                    Task { await store.loadHealth(); loading = false }
                } label: { Label(loading ? "불러오는 중" : "건강 앱 연결", systemImage: "heart.fill") }
                    .buttonStyle(PGButtonStyle())
                    .disabled(loading)
            }
            .frame(maxWidth: .infinity)
            .pgCard()
        }
    }

    /// "수면 7.1시간  심박 58  HRV 45": the 7-night sleep average and the latest heart signals.
    static func summary(_ health: HealthMetrics) -> String {
        let sleep = health.values(\.sleepHours).suffix(7)
        var parts: [String] = []
        if !sleep.isEmpty { parts.append("수면 " + String(format: "%.1f", sleep.reduce(0, +) / Double(sleep.count)) + "시간") }
        if let hr = health.values(\.restingHR).last { parts.append("안정 심박 \(Int(hr.rounded()))") }
        if let hrv = health.values(\.hrv).last { parts.append("HRV \(Int(hrv.rounded()))") }
        return parts.isEmpty ? "걸음과 활동 칼로리" : parts.joined(separator: "  ")
    }

    private func sleepCard(_ health: HealthMetrics) -> some View {
        let average = health.values(\.sleepHours).suffix(7)
        let mean = average.isEmpty ? 0 : average.reduce(0, +) / Double(average.count)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("최근 7일 수면").font(PGFont.section)
                Spacer()
                PGNumber(value: String(format: "%.1f", mean), unit: "시간 평균", size: 18)
            }
            Chart(health.days.suffix(7), id: \.date) { day in
                BarMark(x: .value("날", day.date, unit: .day), y: .value("시간", day.sleepHours ?? 0))
                    .foregroundStyle((day.sleepHours ?? 0) >= 7 ? theme.cardBar : Color.primary.opacity(0.3))
                    .cornerRadius(5)
                RuleMark(y: .value("목표", 7)).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3])).foregroundStyle(.primary.opacity(0.4))
            }
            .chartXAxis { AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: Date.FormatStyle().weekday(.narrow).locale(Locale(identifier: "ko_KR")), centered: true) } }
            .chartYAxis { AxisMarks(position: .leading, values: [0, 4, 8]) { _ in AxisGridLine().foregroundStyle(.primary.opacity(0.1)); AxisValueLabel() } }
            .frame(height: 130)
            Text("점선은 7시간, 그보다 짧은 날은 흐리게 표시해요").font(.pg(size: 11)).muted()
        }
        .pgCard()
    }

    private func trendTile(_ title: String, _ health: HealthMetrics, _ keyPath: KeyPath<DailyHealth, Double?>,
                           unit: String, color: Color, whole: Bool = false) -> some View {
        let values = health.days.suffix(7).map { ($0.date, $0[keyPath: keyPath]) }
        let latest = values.last?.1
        return VStack(alignment: .leading, spacing: 6) {
            Text(title).font(PGFont.label).muted()
            PGNumber(value: latest.map { whole ? Int($0).formatted() : String(Int($0.rounded())) } ?? "-", unit: unit.isEmpty ? nil : unit, size: 22)
            Chart(values, id: \.0) { date, value in
                if let value {
                    LineMark(x: .value("날", date, unit: .day), y: .value(title, value)).foregroundStyle(color).interpolationMethod(.catmullRom)
                }
            }
            .chartXAxis(.hidden).chartYAxis(.hidden).chartYScale(domain: .automatic(includesZero: false))
            .frame(height: 38)
            Text("최근 7일").font(.pg(size: 10)).muted()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pgCard(padding: 12)
    }

    /// Volume on days after a night of 7+ hours of sleep versus shorter nights.
    @ViewBuilder
    private func sleepVolumeCard(_ health: HealthMetrics) -> some View {
        let calendar = Calendar.current
        let pairs: [(sleep: Double, volume: Double)] = health.days.compactMap { day in
            guard let sleep = day.sleepHours else { return nil }
            let volume = store.sessions(on: day.date).reduce(0) { $0 + $1.volume }
            return volume > 0 ? (sleep, volume) : nil
        }
        let good = pairs.filter { $0.sleep >= 7 }.map(\.volume), short = pairs.filter { $0.sleep < 7 }.map(\.volume)
        // A handful of workouts says nothing about sleep; wait for enough nights on each side.
        let minPairs = 10, minPerSide = 3
        if pairs.count < minPairs || good.count < minPerSide || short.count < minPerSide {
            if !pairs.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("수면과 운동").font(PGFont.section)
                    Text("데이터를 모으는 중").font(PGFont.bodyBold)
                    Text("운동을 \(max(minPairs - pairs.count, 1))번 더 하면 수면과 운동량의 관계를 보여 드려요")
                        .font(.pg(size: 12)).muted()
                }
                .pgCard()
            }
        } else {
            let a = good.reduce(0, +) / Double(good.count), b = short.reduce(0, +) / Double(short.count)
            VStack(alignment: .leading, spacing: 8) {
                Text("수면과 운동").font(PGFont.section)
                Text(a >= b ? "7시간 이상 잔 날 볼륨이 \(InsightsView.signedPercent(a / b - 1)) 높았어요"
                            : "수면이 짧은 날에도 볼륨은 비슷했어요")
                    .font(PGFont.bodyBold)
                Text("최근 \(calendar.dateComponents([.day], from: health.days.first?.date ?? .now, to: .now).day ?? 14)일 기준  \(pairs.count)회 운동")
                    .font(.pg(size: 12)).muted()
            }
            .pgCard()
        }
    }
}

// MARK: - Body composition

struct BodyTrendCard: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore

    var body: some View {
        let entries = store.bodyCompositions.sorted { $0.date < $1.date }
        if let latest = entries.last {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("체성분").font(PGFont.section)
                    Spacer()
                    Text(latest.date.formatted(.ko.month().day())).font(.pg(size: 11)).muted()
                }
                HStack(spacing: 18) {
                    PGNumber(value: latest.weightKg.weightNumber, unit: WeightUnit.current.symbol, size: 24)
                    PGNumber(value: latest.bodyFatPercent.formatted(.number.precision(.fractionLength(1))), unit: "% 체지방", size: 24)
                }
                if entries.count >= 2 {
                    Chart(entries) { entry in
                        LineMark(x: .value("날짜", entry.date), y: .value("체중", entry.weightKg)).foregroundStyle(theme.cardBar)
                        PointMark(x: .value("날짜", entry.date), y: .value("체중", entry.weightKg)).foregroundStyle(theme.cardBar)
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 90)
                }
            }
            .pgCard()
        }
    }
}

/// Conclusion first: the most tired muscle and overall recovery in one line, then the body colored
/// by recovery state (coral, amber, blue; never the heat color), then each trained muscle as blocks.
struct RecoveryMapCard: View {
    let store: WorkoutStore
    @State private var opened: Group?

    var body: some View {
        let summary = RecoverySummary(RecoveryEstimator().estimate(sessions: store.sessions, now: .now))
        VStack(alignment: .leading, spacing: 12) {
            Text("회복 지도").font(PGFont.section)
            VStack(alignment: .leading, spacing: 3) {
                Text(summary.headline).font(PGFont.question)
                    .accessibilityIdentifier("recovery.headline")
                if let overall = summary.overall {
                    Text("전체 회복 \(Self.percent(overall))").font(.pg(size: 13, weight: .bold)).monospacedDigit().muted()
                }
            }
            if !summary.trained.isEmpty {
                RecoveryCalloutFigure(trained: summary.trained)
                // Only the states that are on the figure get a legend entry.
                HStack(spacing: 14) {
                    ForEach([RecoveryStatus.fatigued, .recovering, .recovered].filter { s in summary.trained.contains { $0.status == s } }, id: \.self) { status in
                        HStack(spacing: 5) {
                            Circle().fill(Color(hex: status.hex)).frame(width: 9, height: 9)
                            Text(status.displayName).font(.pg(size: 11, weight: .bold))
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                // Muscles trained together recover together; one row per shared value instead of
                // the same 63% five times.
                // Each row opens the details for those muscles.
                VStack(spacing: 12) {
                    ForEach(Self.groups(summary.trained), id: \.label) { group in
                        Button { opened = group } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(spacing: 6) {
                                    Text(group.names).font(.pg(size: 12, weight: .bold)).lineLimit(2)
                                    Spacer(minLength: 8)
                                    Text(group.label).font(.pg(size: 12, weight: .bold)).monospacedDigit()
                                    PGChevron()
                                }
                                PGBlockBar(fraction: group.readiness, color: Color(hex: group.status.hex))
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("recovery.row")
                    }
                }
                .transaction { $0.animation = nil }
            }
        }
        .pgCard()
        .sheet(item: $opened) { MuscleRecoverySheet(group: $0, store: store) }
    }

    static func percent(_ fraction: Double) -> String { "\(Int((fraction * 100).rounded()))%" }

    struct Group: Identifiable {
        let names: String; let label: String; let readiness: Double; let status: RecoveryStatus
        var members: [MuscleRecovery] = []
        var id: String { label }
    }

    /// Trained muscles grouped by the percentage shown, in the order they come (most tired first).
    static func groups(_ trained: [MuscleRecovery]) -> [Group] {
        var order: [String] = []
        var members: [String: [MuscleRecovery]] = [:]
        for r in trained {
            let label = percent(r.readiness)
            if members[label] == nil { order.append(label) }
            members[label, default: []].append(r)
        }
        return order.compactMap { label in
            guard let rs = members[label], let first = rs.first else { return nil }
            return Group(names: rs.map(\.muscle.displayName).joined(separator: ", "), label: label, readiness: first.readiness, status: first.status, members: rs)
        }
    }
}


/// The recovery map as one big body with a label on each trained muscle; front and back switch above it.
private struct RecoveryCalloutFigure: View {
    let trained: [MuscleRecovery]
    @State private var side: MuscleFigure.Side = .front

    private static let height: CGFloat = 330

    /// Where each muscle's label sits: vertical position as a fraction of the figure, and which edge it hugs.
    private static func anchor(_ muscle: Muscle, side: MuscleFigure.Side) -> (y: CGFloat, leading: Bool) {
        switch (side, muscle) {
        case (.front, .chest): (0.20, true)
        case (.front, .shoulder): (0.15, false)
        case (.front, .biceps): (0.31, false)
        case (.front, .abs): (0.36, true)
        case (.front, .quadriceps): (0.58, false)
        case (.front, .calf): (0.80, true)
        case (.back, .back): (0.24, true)
        case (.back, .shoulder): (0.15, false)
        case (.back, .triceps): (0.31, false)
        case (.back, .glute): (0.46, true)
        case (.back, .hamstring): (0.60, false)
        case (.back, .calf): (0.80, true)
        default: (0.5, true)
        }
    }

    var body: some View {
        let muscles = side == .front ? MuscleFigure.frontMuscles : MuscleFigure.backMuscles
        let shown = trained.filter { muscles.contains($0.muscle) }
        VStack(spacing: 10) {
            PGMiniSegment(options: [(MuscleFigure.Side.front, "앞"), (.back, "뒤")], selection: $side)
                .frame(maxWidth: .infinity)
            ZStack(alignment: .topLeading) {
                MuscleFigure(levels: Dictionary(uniqueKeysWithValues: trained.map { ($0.muscle, $0.status.mapIntensity) }),
                             sides: [side], height: Self.height,
                             colors: Dictionary(uniqueKeysWithValues: trained.map { ($0.muscle, Color(hex: $0.status.hex)) }))
                    .frame(maxWidth: .infinity)
                ForEach(shown, id: \.muscle) { item in
                    let spot = Self.anchor(item.muscle, side: side)
                    HStack(spacing: 4) {
                        if !spot.leading { leader }
                        label(item)
                        if spot.leading { leader }
                    }
                        .frame(maxWidth: .infinity, alignment: spot.leading ? .leading : .trailing)
                        .padding(.top, spot.y * Self.height)
                }
            }
            .frame(height: Self.height)
        }
        .accessibilityIdentifier("recovery.figure")
    }

    /// A hairline from the label toward the body, so the label reads as pointing at it.
    private var leader: some View {
        Rectangle().fill(.primary.opacity(0.3)).frame(width: 34, height: 1)
    }

    private func label(_ item: MuscleRecovery) -> some View {
        HStack(spacing: 5) {
            Circle().fill(Color(hex: item.status.hex)).frame(width: 8, height: 8)
            Text(item.muscle.displayName).font(.pg(size: 12, weight: .bold))
            Text(RecoveryMapCard.percent(item.readiness)).font(.pg(size: 11, weight: .bold)).monospacedDigit().muted()
        }
        .padding(.horizontal, 9).padding(.vertical, 5)
        .background(.primary.opacity(0.1), in: Capsule())
    }
}
