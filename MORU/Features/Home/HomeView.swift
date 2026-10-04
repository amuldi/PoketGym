import SwiftUI

struct HomeView: View {
    let sessions: [WorkoutSession]

    var body: some View {
        let summary = HomeSummary(sessions: sessions)
        NavigationStack {
            List {
                Section("최근 7일 요약") {
                    LabeledContent("운동 세션", value: "\(summary.weekSessionCount)회")
                    LabeledContent("총 세트", value: "\(summary.weekSetCount)세트")
                    LabeledContent("총 볼륨",
                                   value: "\(summary.weekVolume.formatted(.number.precision(.fractionLength(0)))) kg")
                }

                Section {
                    if summary.topMuscles.isEmpty {
                        Text("최근 7일 운동 기록이 없습니다.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(summary.topMuscles) { EstimatedLoadRow(item: $0) }
                    }
                } header: {
                    Text("최근 7일 추정 부하 상위 근육")
                } footer: {
                    Text(EstimateDisclaimer.muscleLoad)
                }

                Section("최근 세션") {
                    if summary.recentSessions.isEmpty {
                        Text("기록된 세션이 없습니다.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(summary.recentSessions) { s in
                            LabeledContent(s.date.formatted(date: .abbreviated, time: .omitted),
                                           value: "\(s.sets.count) 세트")
                        }
                    }
                }
            }
            .navigationTitle("MORU")
        }
    }
}

#Preview {
    HomeView(sessions: MockWorkoutData.sessions())
}
