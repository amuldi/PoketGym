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
        let recoveries = RecoveryEstimator().estimate(sessions: store.sessions, now: .now)
        let trained = recoveries.filter { $0.lastStimulus != nil }
        let recovery = trained.isEmpty ? nil : trained.map(\.readiness).reduce(0, +) / Double(trained.count)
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
                        Text("준비도").font(.system(size: 10)).muted()
                    }
                }
                .frame(width: 94, height: 94)
                VStack(alignment: .leading, spacing: 6) {
                    Text(score.value == nil ? "데이터를 모으는 중" : score.label).font(PGFont.title)
                    Text(score.parts.isEmpty ? "설문에 답하거나 건강 앱을 연결하세요" : "\(score.parts.count)가지 신호를 합쳤어요")
                        .font(.system(size: 12)).muted()
                }
                Spacer(minLength: 0)
            }
            if !score.parts.isEmpty {
                VStack(spacing: 9) {
                    ForEach(score.parts) { part in PGMeter(title: part.title, value: part.detail, fraction: part.score / 100) }
                }
            }
        }
        .pgCard()
        .accessibilityElement(children: .combine)
    }
}

/// Today's best routine given which muscles are still recovering.
struct TodayAdviceCard: View {
    let store: WorkoutStore

    var body: some View {
        let recoveries = RecoveryEstimator().estimate(sessions: store.sessions, now: .now)
        let tired = Set(recoveries.filter { $0.status == .fatigued }.map(\.muscle))
        let ranked = store.routines.map { routine -> (Routine, Int) in
            (routine, store.muscleLevels(for: routine).keys.filter { tired.contains($0) }.count)
        }.sorted { $0.1 < $1.1 }
        if let (routine, overlap) = ranked.first {
            HStack(spacing: 12) {
                MuscleFigure(levels: store.muscleLevels(for: routine), height: 64)
                VStack(alignment: .leading, spacing: 4) {
                    Text("오늘 추천").font(PGFont.label).muted()
                    Text(routine.name).font(PGFont.title)
                    Text(tired.isEmpty ? "모든 부위가 회복됐어요" : overlap == 0 ? "회복 중인 부위와 겹치지 않아요" : "회복 중인 부위가 \(overlap)곳 겹쳐요")
                        .font(.system(size: 12)).muted()
                }
                Spacer(minLength: 0)
            }
            .pgCard()
        }
    }
}

// MARK: - Training

struct WeeklyTrendCard: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore

    private struct Week: Identifiable { let start: Date; let tons: Double; var id: Date { start } }

    private var weeks: [Week] {
        let calendar = Calendar.current
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        return (0..<8).reversed().compactMap { back in
            guard let start = calendar.date(byAdding: .weekOfYear, value: -back, to: thisWeek),
                  let end = calendar.date(byAdding: .day, value: 7, to: start) else { return nil }
            let kg = store.sessions.filter { $0.date >= start && $0.date < end }.reduce(0) { $0 + $1.volume }
            return Week(start: start, tons: kg / 1000)
        }
    }

    var body: some View {
        let weeks = weeks
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("최근 8주 볼륨").font(PGFont.section)
                Spacer()
                if weeks.count >= 3, weeks[weeks.count - 3].tons > 0 {
                    let full = weeks[weeks.count - 2].tons, before = weeks[weeks.count - 3].tons
                    Text("지난주 \(InsightsView.signedPercent(full / before - 1))").font(.system(size: 11, weight: .bold))
                }
            }
            Chart(weeks) { week in
                BarMark(x: .value("주", week.start, unit: .weekOfYear), y: .value("톤", week.tons))
                    .foregroundStyle(week.id == weeks.last?.id ? theme.cardBar : Color.primary.opacity(0.28))
                    .cornerRadius(5)
            }
            .chartXAxis { AxisMarks(values: .stride(by: .weekOfYear, count: 2)) { _ in AxisValueLabel(format: .ko.month(.defaultDigits).day(), centered: true) } }
            .chartYAxis { AxisMarks(position: .leading) { _ in AxisGridLine().foregroundStyle(.primary.opacity(0.1)); AxisValueLabel() } }
            .frame(height: 140)
        }
        .pgCard()
    }
}

struct TopLiftsCard: View {
    let store: WorkoutStore

    var body: some View {
        let analyzer = PersonalRecordAnalyzer(exercises: Dictionary(uniqueKeysWithValues: store.exercises.map { ($0.id, $0) }),
                                              bodyweightKg: store.bodyCompositions.first?.weightKg)
        let records = analyzer.records(for: store.sessions)
        let top = records.compactMap { id, record in record.bestE1RM.map { (id, $0.value) } }.sorted { $0.1 > $1.1 }.prefix(4)
        if !top.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("종목별 최고 추정 1RM").font(PGFont.section)
                let maxValue = top.first?.1 ?? 1
                ForEach(Array(top), id: \.0) { id, value in
                    PGMeter(title: store.exercise(id: id)?.displayName ?? id, value: value.kgText, fraction: value / maxValue)
                }
            }
            .pgCard()
        }
    }
}

// MARK: - Health

struct HealthPage: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    @State private var loading = false

    var body: some View {
        if let health = store.health, !health.isEmpty {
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
        } else {
            VStack(spacing: 12) {
                Image("Brand/silhouette").resizable().scaledToFit().frame(height: 90).opacity(0.18)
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
        if !good.isEmpty, !short.isEmpty {
            let a = good.reduce(0, +) / Double(good.count), b = short.reduce(0, +) / Double(short.count)
            VStack(alignment: .leading, spacing: 8) {
                Text("수면과 운동").font(PGFont.section)
                Text(a >= b ? "7시간 이상 잔 날 볼륨이 \(InsightsView.signedPercent(a / b - 1)) 높았어요"
                            : "수면이 짧은 날에도 볼륨은 비슷했어요")
                    .font(PGFont.bodyBold)
                Text("최근 \(calendar.dateComponents([.day], from: health.days.first?.date ?? .now, to: .now).day ?? 14)일 기준  \(pairs.count)회 운동")
                    .font(.system(size: 12)).muted()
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
                    Text(latest.date.formatted(.ko.month().day())).font(.system(size: 11)).muted()
                }
                HStack(spacing: 18) {
                    PGNumber(value: latest.weightKg.formatted(.number.precision(.fractionLength(1))), unit: "kg", size: 24)
                    PGNumber(value: latest.bodyFatPercent.formatted(.number.precision(.fractionLength(1))), unit: "퍼센트 체지방", size: 24)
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let store: WorkoutStore
    /// Muscles still recovering glow slowly on a four-second breath; recovered ones stay still.
    @State private var breathe = false

    var body: some View {
        let summary = RecoverySummary(RecoveryEstimator().estimate(sessions: store.sessions, now: .now))
        VStack(alignment: .leading, spacing: 12) {
            Text("회복 지도").font(PGFont.section)
            VStack(alignment: .leading, spacing: 3) {
                Text(summary.headline).font(PGFont.question)
                    .accessibilityIdentifier("recovery.headline")
                if let overall = summary.overall {
                    Text("전체 회복 \(Self.percent(overall))").font(.system(size: 13, weight: .bold)).monospacedDigit().muted()
                }
            }
            if !summary.trained.isEmpty {
                let tired = summary.trained.filter { $0.status != .recovered }
                ZStack {
                    MuscleFigure(levels: Dictionary(uniqueKeysWithValues: summary.trained.map { ($0.muscle, $0.status.mapIntensity) }),
                                 height: 170,
                                 colors: Dictionary(uniqueKeysWithValues: summary.trained.map { ($0.muscle, Color(hex: $0.status.hex)) }))
                    if !tired.isEmpty, !reduceMotion {
                        MuscleFigure(levels: Dictionary(uniqueKeysWithValues: tired.map { ($0.muscle, MuscleIntensity.high) }),
                                     height: 170,
                                     colors: Dictionary(uniqueKeysWithValues: tired.map { ($0.muscle, Color(hex: $0.status.hex)) }))
                            .opacity(breathe ? 0.7 : 0)
                            .accessibilityHidden(true)
                            .onAppear { withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true)) { breathe = true } }
                    }
                }
                .frame(maxWidth: .infinity)
                HStack(spacing: 14) {
                    ForEach([RecoveryStatus.fatigued, .recovering, .recovered], id: \.self) { status in
                        HStack(spacing: 5) {
                            Circle().fill(Color(hex: status.hex)).frame(width: 9, height: 9)
                            Text(status.displayName).font(.system(size: 11, weight: .bold))
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                VStack(spacing: 9) {
                    ForEach(summary.trained) { r in
                        HStack(spacing: 10) {
                            Text(r.muscle.displayName).font(.system(size: 12, weight: .bold)).lineLimit(1)
                                .frame(width: 58, alignment: .leading)
                            PGBlockBar(fraction: r.readiness, color: Color(hex: r.status.hex))
                            Text(Self.percent(r.readiness)).font(.system(size: 12, weight: .bold)).monospacedDigit()
                                .frame(width: 38, alignment: .trailing)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .pgCard()
    }

    static func percent(_ fraction: Double) -> String { "\(Int((fraction * 100).rounded()))%" }
}
