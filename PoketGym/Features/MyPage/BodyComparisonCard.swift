import SwiftUI

/// The latest measurement against the one before: what changed in the body, and how much was
/// lifted in between, so the two can be read together.
struct BodyComparisonCard: View {
    let store: WorkoutStore

    var body: some View {
        let entries = store.bodyCompositions
        if entries.count >= 2 {
            let latest = entries[0], previous = entries[1]
            let days = max(Calendar.current.dateComponents([.day], from: previous.date, to: latest.date).day ?? 0, 0)
            let lifted = store.sessions.filter { $0.date > previous.date && $0.date <= latest.date }
            VStack(alignment: .leading, spacing: 10) {
                PGSectionHeader(title: "지난 측정과 비교", detail: "\(days)일 사이")
                row("체중", latest.weightKg - previous.weightKg, format: { $0.kgText })
                row("체지방률", latest.bodyFatPercent - previous.bodyFatPercent, format: { "\($0.formatted(.number.precision(.fractionLength(1))))%p" }, lowerIsBetter: true)
                if let a = latest.skeletalMuscleKg, let b = previous.skeletalMuscleKg {
                    row("골격근량", a - b, format: { $0.kgText }, higherIsBetter: true)
                } else {
                    row("제지방량", latest.leanMassKg - previous.leanMassKg, format: { $0.kgText }, higherIsBetter: true)
                }
                if let a = PhysicalScorer.assess(latest)?.score, let b = PhysicalScorer.assess(previous)?.score {
                    row("피지컬 점수", Double(a - b), format: { "\(Int($0))점" }, higherIsBetter: true)
                }
                Divider().overlay(.primary.opacity(0.12))
                Text("그사이 운동 \(lifted.count)번, 총 \(WeightUnit.current.big(lifted.reduce(0) { $0 + $1.volume }).value)\(WeightUnit.current.big(0).unit)")
                    .font(.pg(size: 12)).muted()
                Text("다음 측정 권장일 \(MeasurementReminder.nextDate(after: latest.date).formatted(.ko.month().day()))")
                    .font(.pg(size: 12)).muted()
            }
            .pgCard()
            .accessibilityElement(children: .combine)
        }
    }

    /// One change: name, signed amount, colored only when the direction is clearly good.
    private func row(_ title: String, _ delta: Double, format: (Double) -> String,
                     lowerIsBetter: Bool = false, higherIsBetter: Bool = false) -> some View {
        let flat = abs(delta) < 0.05
        let good = (higherIsBetter && delta > 0) || (lowerIsBetter && delta < 0)
        return HStack {
            Text(title).font(.pg(size: 14))
            Spacer()
            Text(flat ? "변화 없음" : (delta > 0 ? "+" : "−") + format(abs(delta)))
                .font(.pg(size: 14, weight: .bold)).monospacedDigit()
                .foregroundStyle(!flat && good ? Color(hex: 0x42BE65) : .primary)
        }
    }
}
