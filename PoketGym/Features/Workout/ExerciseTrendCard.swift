import Charts
import SwiftUI

/// How one exercise has gone over time: heaviest set, estimated 1RM or volume per session (time and
/// distance for cardio), with the best and the average marked, so progressive overload can be read off.
struct ExerciseTrendCard: View {
    @Environment(\.theme) private var theme
    let store: WorkoutStore
    let exerciseID: String
    @State private var metric: Metric = .top
    @State private var recentOnly = true

    enum Metric: String, CaseIterable, Identifiable {
        case top, e1RM, volume, minutes, km
        var id: String { rawValue }

        var title: String {
            switch self {
            case .top: "최고 무게"
            case .e1RM: "추정 1RM"
            case .volume: "볼륨"
            case .minutes: "시간"
            case .km: "거리"
            }
        }
    }

    private var points: [ExerciseSessionPoint] {
        let all = store.exerciseHistory(exerciseID)
        guard recentOnly, let cutoff = Calendar.current.date(byAdding: .month, value: -3, to: .now) else { return all }
        let recent = all.filter { $0.date >= cutoff }
        // Fewer than two recent sessions draws no line; fall back to everything.
        return recent.count >= 2 ? recent : all
    }

    private var isCardio: Bool { store.exercise(id: exerciseID)?.isCardio == true }
    private var metrics: [Metric] { isCardio ? [.minutes, .km] : [.top, .e1RM, .volume] }

    private func value(_ p: ExerciseSessionPoint) -> Double? {
        switch metric {
        case .top: p.topWeight > 0 ? WeightUnit.current.display(p.topWeight) : nil
        case .e1RM: p.e1RM.map { WeightUnit.current.display($0) }
        case .volume: p.volume > 0 ? WeightUnit.current.display(p.volume) : nil
        case .minutes: p.minutes
        case .km: p.km
        }
    }

    private var unit: String {
        switch metric {
        case .top, .e1RM, .volume: WeightUnit.current.symbol
        case .minutes: "분"
        case .km: "km"
        }
    }

    var body: some View {
        let shown = points.compactMap { p in value(p).map { (p.date, $0) } }
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("기록 추이").font(PGFont.section)
                Spacer()
                PGMiniSegment(options: [(true, "3개월"), (false, "전체")], selection: $recentOnly)
                    .accessibilityIdentifier("trend.range")
            }
            PGMiniSegment(options: metrics.map { ($0, $0.title) }, selection: $metric)
                .accessibilityIdentifier("trend.metric")
            if shown.isEmpty {
                Text("아직 기록이 없어요. 이 종목을 한 번 하면 여기에 쌓여요.").font(PGFont.caption).muted()
                    .frame(maxWidth: .infinity, minHeight: 80)
            } else {
                summary(shown)
                chart(shown)
            }
        }
        .pgCard()
        .onAppear { if isCardio, !metrics.contains(metric) { metric = .minutes } }
        .accessibilityIdentifier("exercise.trend")
    }

    private func summary(_ shown: [(Date, Double)]) -> some View {
        let values = shown.map(\.1)
        let best = values.max() ?? 0
        let change = (values.last ?? 0) - (values.first ?? 0)
        return HStack(alignment: .firstTextBaseline, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("최고").font(.pg(size: 11, weight: .bold)).muted()
                PGNumber(value: Self.format(best), unit: unit, size: 24)
            }
            if shown.count >= 2 {
                VStack(alignment: .leading, spacing: 2) {
                    Text("처음보다").font(.pg(size: 11, weight: .bold)).muted()
                    Text((change >= 0 ? "+" : "−") + Self.format(abs(change)) + unit)
                        .font(PGFont.display(18)).monospacedDigit()
                        .foregroundStyle(change > 0 ? Color.green : change < 0 ? Color.red.opacity(0.9) : theme.text)
                }
            }
            Spacer()
            Text("\(shown.count)회").font(.pg(size: 12, weight: .bold)).muted()
        }
        .accessibilityElement(children: .combine)
    }

    private func chart(_ shown: [(Date, Double)]) -> some View {
        let values = shown.map(\.1)
        let average = values.reduce(0, +) / Double(max(values.count, 1))
        let best = shown.max { $0.1 < $1.1 }
        return Chart {
            RuleMark(y: .value("평균", average))
                .foregroundStyle(.primary.opacity(0.35))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                .annotation(position: .top, alignment: .leading) {
                    Text("평균 \(Self.format(average))").font(.pg(size: 10, weight: .bold)).foregroundStyle(.secondary)
                }
            ForEach(shown, id: \.0) { date, value in
                LineMark(x: .value("날짜", date), y: .value(metric.title, value))
                    .foregroundStyle(theme.bgBar)
                    .interpolationMethod(.monotone)
                PointMark(x: .value("날짜", date), y: .value(metric.title, value))
                    .foregroundStyle(theme.bgBar)
                    .symbolSize(date == best?.0 ? 80 : 24)
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel(format: .dateTime.month(.defaultDigits).day()) } }
        .frame(height: 170)
        .accessibilityLabel("\(metric.title) 추이, \(shown.count)회, 최고 \(Self.format(best?.1 ?? 0))\(unit)")
    }

    static func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(value >= 100 ? 0...0 : 0...1)))
    }
}
