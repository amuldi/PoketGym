import SwiftUI

struct InsightsView: View {
    let sessions: [WorkoutSession]

    private var loads: [RankedMuscleLoad] {
        RankedMuscleLoad.ranked(MuscleLoadCalculator().load(for: sessions))
    }

    private var balance: MuscleBalance {
        let now = Date.now
        let window = DateInterval(start: now.addingTimeInterval(-7 * 24 * 3600), end: now)
        return MuscleBalance(loads: MuscleLoadCalculator().load(for: sessions, in: window))
    }

    private var recovery: [MuscleRecovery] {
        RecoveryEstimator().estimate(sessions: sessions, now: .now)
    }

    private var weeklyVolume: [WeeklyVolume] {
        ProgressAnalyzer.weeklyVolume(sessions: sessions, calendar: .current)
    }

    private static func split(_ lhsShare: Double) -> String {
        let lhs = Int((lhsShare * 100).rounded())
        return "\(lhs) : \(100 - lhs)"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if loads.isEmpty {
                        Text("운동 기록이 없습니다.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(loads) { EstimatedLoadRow(item: $0) }
                    }
                } header: {
                    Text("추정 근육 부하 (Estimated Muscle Load)")
                } footer: {
                    Text(EstimateDisclaimer.muscleLoad)
                }

                Section {
                    let comparisons = balance.comparisons.filter { $0.lhsShare != nil }
                    if comparisons.isEmpty {
                        Text("최근 7일 운동 기록이 없습니다.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(comparisons) { c in
                            LabeledContent(c.kind.displayName,
                                           value: Self.split(c.lhsShare ?? 0))
                        }
                    }
                } header: {
                    Text("근육 밸런스 (최근 7일)")
                } footer: {
                    Text("추정 부하 비율입니다. 50 : 50이 균형입니다.")
                }

                Section {
                    ForEach(recovery.filter { $0.lastStimulus != nil }) { r in
                        LabeledContent(r.muscle.displayName, value: r.status.displayName)
                    }
                    if recovery.allSatisfy({ $0.lastStimulus == nil }) {
                        Text("최근 자극 기록이 없습니다.")
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("추정 회복 상태 (Estimated Recovery)")
                } footer: {
                    Text(EstimateDisclaimer.general)
                }

                Section("주간 볼륨") {
                    if weeklyVolume.isEmpty {
                        Text("운동 기록이 없습니다.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(weeklyVolume.suffix(4).reversed(), id: \.weekStart) { w in
                            LabeledContent(w.weekStart.formatted(date: .abbreviated, time: .omitted) + " 주",
                                           value: "\(w.totalVolume.formatted(.number.precision(.fractionLength(0)))) kg")
                        }
                    }
                }
            }
            .navigationTitle("인사이트")
        }
    }
}

#Preview {
    InsightsView(sessions: MockWorkoutData.sessions())
}
